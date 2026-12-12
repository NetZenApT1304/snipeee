--[[
	PlayerData
	Session-cached DataStore profiles with retrying saves, autosave and a
	shutdown flush. Works offline in Studio (falls back to memory only).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ShopCatalog = require(Shared.ShopCatalog)
local Ranks = require(Shared.Ranks)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Signal)

local PlayerData = {}

local STORE_NAME = "AcesHigh_PlayerData_v1"
local AUTOSAVE_INTERVAL = 120

local store
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("[PlayerData] DataStore unavailable - running in memory-only mode. Enable Studio API access to persist data.")
end

local profiles: { [Player]: any } = {}
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}

PlayerData.Loaded = Signal.new() -- (player, data)
PlayerData.Changed = Signal.new() -- (player, data)
PlayerData.LevelUp = Signal.new() -- (player, newLevel, reward)

-- External modules register a function that returns extra snapshot fields
-- (e.g. current table / queue state) - avoids circular requires.
PlayerData.ExtraSnapshot = nil :: ((Player) -> { [string]: any })?
-- Called (synchronously) before the shutdown flush so seated chips get cashed out.
PlayerData.BeforeShutdown = nil :: (() -> ())?

local function makeTemplate()
	local owned = {}
	local equipped = {}
	for _, item in ShopCatalog.List do
		if item.Default then
			owned[item.Id] = true
		end
	end
	for category, id in ShopCatalog.Defaults do
		equipped[category] = id
	end
	return {
		Version = 1,
		Chips = Config.StartingChips,
		XP = 0,
		Level = 1,
		Rating = 0,
		PeakRating = 0,
		Owned = owned,
		Equipped = equipped,
		Stats = {
			HandsPlayed = 0,
			HandsWon = 0,
			ShowdownsWon = 0,
			BiggestPot = 0,
			BestHandScore = 0,
			BestHandName = "",
			TotalWinnings = 0,
			TotalLosses = 0,
			AllInsWon = 0,
			Folds = 0,
			TournamentsPlayed = 0,
			TournamentsWon = 0,
			Top3 = 0,
			ChipsEarnedInShop = 0,
			ItemsBought = 0,
		},
		Daily = { LastDay = -1, Streak = 0 },
		LastBailout = 0,
		Settings = {
			Sound = true,
			FourColor = false,
			HandHelper = true,
			FastAnimations = false,
			ConfirmAllIn = true,
		},
		MatchHistory = {},
		JoinedAt = os.time(),
		PurchaseIds = {}, -- processed receipt ids (dev products)
	}
end

-- Fill any keys missing from `data` with template defaults (recursively).
local function reconcile(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = typeof(v) == "table" and table.clone(v) or v
		elseif typeof(v) == "table" and typeof(data[k]) == "table" and k ~= "MatchHistory" and k ~= "PurchaseIds" then
			reconcile(data[k], v)
		end
	end
	return data
end

local function withRetries(fn, attempts)
	attempts = attempts or 4
	local lastErr
	for i = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(1.5 * i)
	end
	return false, lastErr
end

function PlayerData.Get(player: Player)
	return profiles[player]
end

function PlayerData.IsLoaded(player: Player): boolean
	return loaded[player] == true
end

function PlayerData.WaitFor(player: Player, timeout: number?)
	local start = os.clock()
	while not loaded[player] and player.Parent do
		if timeout and os.clock() - start > timeout then
			break
		end
		task.wait(0.1)
	end
	return profiles[player]
end

local function key(player: Player)
	return "u_" .. player.UserId
end

function PlayerData.Load(player: Player)
	local template = makeTemplate()
	local data
	if store then
		local ok, result = withRetries(function()
			return store:GetAsync(key(player))
		end, 3)
		if ok then
			data = result
		else
			warn("[PlayerData] Failed to load", player.Name, result)
		end
	end
	if typeof(data) ~= "table" then
		data = template
	else
		reconcile(data, template)
	end
	-- Make sure default items are always owned (new defaults added later).
	for _, item in ShopCatalog.List do
		if item.Default then
			data.Owned[item.Id] = true
		end
	end
	for category, id in ShopCatalog.Defaults do
		if not data.Equipped[category] or not data.Owned[data.Equipped[category]] then
			data.Equipped[category] = id
		end
	end
	if not player.Parent then
		return
	end
	profiles[player] = data
	loaded[player] = true
	PlayerData.Loaded:Fire(player, data)
	PlayerData.Push(player)
end

function PlayerData.Save(player: Player, releasing: boolean?)
	local data = profiles[player]
	if not data or not store then
		return
	end
	local ok, err = withRetries(function()
		store:UpdateAsync(key(player), function()
			return data
		end)
	end, releasing and 3 or 2)
	if ok then
		dirty[player] = nil
	else
		warn("[PlayerData] Failed to save", player.Name, err)
	end
	PlayerData.SaveLeaderboard(player)
end

-- ===================================================================
-- Leaderboards (OrderedDataStore)
-- ===================================================================
local ratingBoard, chipsBoard
pcall(function()
	ratingBoard = DataStoreService:GetOrderedDataStore("AcesHigh_Rating_v1")
	chipsBoard = DataStoreService:GetOrderedDataStore("AcesHigh_Chips_v1")
end)

function PlayerData.SaveLeaderboard(player: Player)
	local data = profiles[player]
	if not data or not ratingBoard then
		return
	end
	pcall(function()
		ratingBoard:SetAsync(key(player), math.floor(data.Rating))
		chipsBoard:SetAsync(key(player), math.floor(data.Chips))
	end)
end

local leaderboardCache = { Rating = {}, Chips = {}, Updated = 0 }
local nameCache = {}

local function nameFor(userId: number)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	nameCache[userId] = ok and name or ("Player" .. userId)
	return nameCache[userId]
end

local function readBoard(board)
	local out = {}
	if not board then
		return out
	end
	local ok, pages = pcall(function()
		return board:GetSortedAsync(false, 50)
	end)
	if not ok then
		return out
	end
	for rank, entry in pages:GetCurrentPage() do
		local userId = tonumber(string.sub(entry.key, 3))
		if userId then
			table.insert(out, { Rank = rank, UserId = userId, Name = nameFor(userId), Value = entry.value })
		end
	end
	return out
end

-- Live players overlay so the board is useful even without DataStores.
local function mergeLive(list, field)
	local byId = {}
	for _, e in list do
		byId[e.UserId] = e
	end
	for player, data in profiles do
		local e = byId[player.UserId]
		if e then
			e.Value = math.floor(data[field])
		else
			table.insert(list, { UserId = player.UserId, Name = player.DisplayName, Value = math.floor(data[field]) })
		end
	end
	table.sort(list, function(a, b)
		return a.Value > b.Value
	end)
	for i, e in list do
		e.Rank = i
	end
	while #list > 50 do
		table.remove(list)
	end
	return list
end

function PlayerData.GetLeaderboard()
	if os.clock() - leaderboardCache.Updated > 60 or leaderboardCache.Updated == 0 then
		leaderboardCache.Updated = os.clock()
		leaderboardCache.Rating = readBoard(ratingBoard)
		leaderboardCache.Chips = readBoard(chipsBoard)
	end
	local rating = mergeLive(table.clone(leaderboardCache.Rating), "Rating")
	for _, e in rating do
		e.RankName = Ranks.Get(e.Value).Display
	end
	return {
		Rating = rating,
		Chips = mergeLive(table.clone(leaderboardCache.Chips), "Chips"),
	}
end

-- ===================================================================
-- Snapshot & mutation helpers
-- ===================================================================
function PlayerData.Snapshot(player: Player)
	local data = profiles[player]
	if not data then
		return nil
	end
	local day = ShopCatalog.DayNumber()
	local snap = {
		Chips = data.Chips,
		XP = data.XP,
		Level = data.Level,
		XPNeeded = Config.XPForLevel(data.Level),
		Rating = data.Rating,
		PeakRating = data.PeakRating,
		Owned = data.Owned,
		Equipped = data.Equipped,
		Stats = data.Stats,
		Settings = data.Settings,
		MatchHistory = data.MatchHistory,
		Daily = {
			Streak = data.Daily.Streak,
			CanClaim = data.Daily.LastDay ~= day,
			NextStreak = (data.Daily.LastDay == day - 1) and (data.Daily.Streak % #Config.DailyRewards) + 1 or 1,
		},
		Featured = ShopCatalog.GetFeatured(day),
		FeaturedEndsIn = (day + 1) * 86400 - os.time(),
		BailoutReadyIn = math.max(0, data.LastBailout + Config.Bailout.Cooldown - os.time()),
		ServerTime = os.time(),
	}
	if PlayerData.ExtraSnapshot then
		for k, v in PlayerData.ExtraSnapshot(player) do
			snap[k] = v
		end
	end
	return snap
end

function PlayerData.Push(player: Player)
	if not loaded[player] then
		return
	end
	local snap = PlayerData.Snapshot(player)
	if snap then
		Remotes.Event("DataUpdate"):FireClient(player, snap)
		PlayerData.Changed:Fire(player, profiles[player])
	end
end

function PlayerData.MarkDirty(player: Player)
	dirty[player] = true
end

function PlayerData.AddChips(player: Player, amount: number, _reason: string?)
	local data = profiles[player]
	if not data then
		return false
	end
	amount = math.floor(amount)
	data.Chips = math.max(0, data.Chips + amount)
	dirty[player] = true
	return true
end

function PlayerData.SpendChips(player: Player, amount: number): boolean
	local data = profiles[player]
	amount = math.floor(amount)
	if not data or amount < 0 or data.Chips < amount then
		return false
	end
	data.Chips -= amount
	dirty[player] = true
	return true
end

function PlayerData.AddXP(player: Player, amount: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.XP += math.floor(amount)
	while data.XP >= Config.XPForLevel(data.Level) do
		data.XP -= Config.XPForLevel(data.Level)
		data.Level += 1
		local reward = Config.LevelUpReward(data.Level)
		data.Chips += reward
		PlayerData.LevelUp:Fire(player, data.Level, reward)
	end
	dirty[player] = true
end

function PlayerData.SetRating(player: Player, rating: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.Rating = math.max(0, math.floor(rating))
	data.PeakRating = math.max(data.PeakRating, data.Rating)
	dirty[player] = true
end

function PlayerData.Notify(player: Player, text: string, kind: string?)
	Remotes.Event("Notify"):FireClient(player, { Text = text, Kind = kind or "info" })
end

-- ===================================================================
-- Lifecycle
-- ===================================================================
function PlayerData.Release(player: Player)
	PlayerData.Save(player, true)
	profiles[player] = nil
	loaded[player] = nil
	dirty[player] = nil
end

function PlayerData.Start()
	Players.PlayerAdded:Connect(function(player)
		PlayerData.Load(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(PlayerData.Load, player)
	end

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in profiles do
				if dirty[player] then
					task.spawn(PlayerData.Save, player)
				end
			end
		end
	end)

	game:BindToClose(function()
		if PlayerData.BeforeShutdown then
			pcall(PlayerData.BeforeShutdown)
		end
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				PlayerData.Save(player, true)
				pending -= 1
			end)
		end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 25 do
			task.wait(0.1)
		end
	end)
end

return PlayerData
