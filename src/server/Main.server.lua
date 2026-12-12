--[[
	Main (server entry point)
	Wires remotes to services, handles rewards and player lifecycle.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ShopCatalog = require(Shared.ShopCatalog)
local Remotes = require(Shared.Remotes)

Remotes.Init()

local PlayerData = require(script.Parent.PlayerData)
local CasualManager = require(script.Parent.CasualManager)
local CompetitiveManager = require(script.Parent.CompetitiveManager)
local ShopService = require(script.Parent.ShopService)

Players.CharacterAutoLoads = false -- this is a pure-UI game

-- ===================================================================
-- Helpers
-- ===================================================================
local function currentTable(player: Player)
	return CasualManager.GetTable(player) or CompetitiveManager.GetTable(player)
end

local function isBusy(player: Player)
	return currentTable(player) ~= nil or CompetitiveManager.IsQueued(player)
end

PlayerData.ExtraSnapshot = function(player)
	local t = currentTable(player)
	return {
		AtTable = t ~= nil,
		TableMode = t and t.Mode or nil,
		InQueue = CompetitiveManager.IsQueued(player),
	}
end

PlayerData.BeforeShutdown = function()
	CasualManager.CashOutAll()
	CompetitiveManager.RefundAllQueued()
end

ShopService.OnEquip = function(player)
	CasualManager.RefreshCosmetics(player)
end

PlayerData.LevelUp:Connect(function(player, level, reward)
	PlayerData.Notify(player, string.format("LEVEL UP! You reached level %d  (+%s chips)", level, Format.Commas(reward)), "levelup")
end)

-- Simple per-player, per-remote rate limiter.
local buckets = {}
local function allow(player: Player, name: string, perSecond: number)
	local key = player.UserId .. ":" .. name
	local b = buckets[key]
	local now = os.clock()
	if not b then
		b = { Tokens = math.max(1, perSecond * 2), Last = now }
		buckets[key] = b
	end
	b.Tokens = math.min(math.max(1, perSecond * 2), b.Tokens + (now - b.Last) * perSecond)
	b.Last = now
	if b.Tokens < 1 then
		return false
	end
	b.Tokens -= 1
	return true
end

local function bindFunction(name: string, rate: number, handler)
	Remotes.Function(name).OnServerInvoke = function(player, ...)
		if not allow(player, name, rate) then
			return { Ok = false, Error = "Slow down!" }
		end
		if not PlayerData.IsLoaded(player) then
			return { Ok = false, Error = "Still loading your profile..." }
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn("[Main] " .. name .. " failed:", result)
			return { Ok = false, Error = "Something went wrong." }
		end
		return result
	end
end

-- ===================================================================
-- Remote handlers
-- ===================================================================
bindFunction("GetData", 4, function(player)
	return PlayerData.Snapshot(player)
end)

bindFunction("GetLobby", 2, function()
	return { Casual = CasualManager.GetLobby(), Competitive = CompetitiveManager.QueueInfo(), Online = #Players:GetPlayers() }
end)

bindFunction("JoinCasual", 1, function(player, stakeId, buyIn)
	if isBusy(player) then
		return { Ok = false, Error = "Leave your current game or queue first." }
	end
	if typeof(stakeId) ~= "string" then
		return { Ok = false, Error = "Invalid table." }
	end
	return CasualManager.Join(player, stakeId, buyIn)
end)

bindFunction("LeaveTable", 1, function(player)
	if CasualManager.GetTable(player) then
		CasualManager.Leave(player)
		return { Ok = true }
	elseif CompetitiveManager.GetTable(player) then
		CompetitiveManager.Forfeit(player)
		Remotes.Event("LeftTable"):FireClient(player, { Reason = "forfeit" })
		return { Ok = true }
	end
	return { Ok = true }
end)

bindFunction("Rebuy", 2, function(player, amount)
	return CasualManager.Rebuy(player, amount)
end)

bindFunction("SitIn", 2, function(player, sitOut)
	if sitOut == true then
		return { Ok = CasualManager.SitOut(player) }
	end
	return { Ok = CasualManager.SitIn(player) }
end)

bindFunction("QueueCompetitive", 1, function(player)
	if isBusy(player) then
		return { Ok = false, Error = "You're already in a game or queue." }
	end
	return CompetitiveManager.Queue(player)
end)

bindFunction("CancelQueue", 2, function(player)
	return { Ok = CompetitiveManager.Cancel(player) }
end)

bindFunction("BuyItem", 3, function(player, itemId)
	if typeof(itemId) ~= "string" then
		return { Ok = false, Error = "Invalid item." }
	end
	return ShopService.Buy(player, itemId)
end)

bindFunction("EquipItem", 4, function(player, itemId)
	if typeof(itemId) ~= "string" then
		return { Ok = false, Error = "Invalid item." }
	end
	return ShopService.Equip(player, itemId)
end)

bindFunction("PromptBundle", 2, function(player, index)
	return ShopService.PromptBundle(player, index)
end)

bindFunction("ClaimDaily", 1, function(player)
	local data = PlayerData.Get(player)
	local day = ShopCatalog.DayNumber()
	if data.Daily.LastDay == day then
		return { Ok = false, Error = "Come back tomorrow for your next reward!" }
	end
	if data.Daily.LastDay == day - 1 then
		data.Daily.Streak = data.Daily.Streak % #Config.DailyRewards + 1
	else
		data.Daily.Streak = 1
	end
	data.Daily.LastDay = day
	local reward = Config.DailyRewards[data.Daily.Streak]
	PlayerData.AddChips(player, reward, "daily")
	PlayerData.Push(player)
	return { Ok = true, Amount = reward, Streak = data.Daily.Streak }
end)

bindFunction("ClaimBailout", 1, function(player)
	local data = PlayerData.Get(player)
	if isBusy(player) then
		return { Ok = false, Error = "Leave your table first." }
	end
	if data.Chips >= Config.Bailout.Threshold then
		return { Ok = false, Error = "Free chips are only for players running low." }
	end
	local wait = data.LastBailout + Config.Bailout.Cooldown - os.time()
	if wait > 0 then
		return { Ok = false, Error = "Free chips available in " .. Format.Time(wait) }
	end
	data.LastBailout = os.time()
	PlayerData.AddChips(player, Config.Bailout.Amount, "bailout")
	PlayerData.Push(player)
	return { Ok = true, Amount = Config.Bailout.Amount }
end)

bindFunction("GetLeaderboard", 0.5, function()
	return PlayerData.GetLeaderboard()
end)

local SETTING_KEYS = { Sound = true, FourColor = true, HandHelper = true, FastAnimations = true, ConfirmAllIn = true }
bindFunction("UpdateSettings", 4, function(player, settings)
	local data = PlayerData.Get(player)
	if typeof(settings) ~= "table" then
		return { Ok = false }
	end
	for k, v in settings do
		if SETTING_KEYS[k] and typeof(v) == "boolean" then
			data.Settings[k] = v
		end
	end
	PlayerData.MarkDirty(player)
	return { Ok = true }
end)

Remotes.Event("Action").OnServerEvent:Connect(function(player, action)
	if not allow(player, "Action", 6) then
		return
	end
	local t = currentTable(player)
	if t then
		t:SubmitAction(player, action)
	end
end)

Remotes.Event("Emote").OnServerEvent:Connect(function(player, emoteId)
	if not allow(player, "Emote", 0.4) then
		return
	end
	local data = PlayerData.Get(player)
	local item = typeof(emoteId) == "string" and ShopCatalog.Get(emoteId)
	if not data or not item or item.Category ~= "Emote" or not data.Owned[emoteId] then
		return
	end
	local t = currentTable(player)
	if t then
		t:Emote(player, emoteId)
	end
end)

-- ===================================================================
-- Lifecycle
-- ===================================================================
Players.PlayerRemoving:Connect(function(player)
	-- Return chips / refunds BEFORE the final save.
	CompetitiveManager.Cancel(player, true)
	if CasualManager.GetTable(player) then
		CasualManager.Leave(player)
	end
	if CompetitiveManager.GetTable(player) then
		CompetitiveManager.Forfeit(player)
	end
	PlayerData.Release(player)
	for key in buckets do
		if string.find(key, "^" .. player.UserId .. ":") then
			buckets[key] = nil
		end
	end
end)

PlayerData.Start()
ShopService.Start()
CompetitiveManager.Start()

print(string.format("[%s] server ready", Config.GameName))
