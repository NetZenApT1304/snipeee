--[[
	CasualManager
	Cash-game tables for every stake level. Players buy in with wallet chips
	and cash out whatever is in front of them when they leave. Tables are
	kept lively with bots that make room as more humans sit down.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local PlayerData = require(script.Parent.PlayerData)
local PokerTable = require(script.Parent.PokerTable)
local BotBrain = require(script.Parent.BotBrain)
local HandStats = require(script.Parent.HandStats)

local CasualManager = {}

local tables = {} -- id -> PokerTable
local playerTable: { [Player]: any } = {}
local counter = 0
local rng = Random.new()

local stakesById = {}
for _, stake in Config.CasualStakes do
	stakesById[stake.Id] = stake
end

local function usedNames(t)
	local used = {}
	for i = 1, t.MaxSeats do
		local s = t.Seats[i]
		if s then
			used[s.Name] = true
		end
	end
	return used
end

local function addBot(t, stake)
	local used = usedNames(t)
	local name
	for _ = 1, 20 do
		name = BotBrain.Names[rng:NextInteger(1, #BotBrain.Names)]
		if not used[name] then
			break
		end
	end
	local skill = rng:NextNumber(0.15, 0.75)
	local brain = BotBrain.new(skill, Random.new())
	local buyIn = math.floor(rng:NextNumber(stake.MinBuyIn, stake.MaxBuyIn) / stake.BigBlind) * stake.BigBlind
	t:AddSeat({
		Bot = brain,
		Name = name,
		UserId = 0,
		Stack = buyIn,
		Cosmetics = BotBrain.RandomCosmetics(rng, skill),
		Level = rng:NextInteger(1, 40),
		Color = BotBrain.Colors[rng:NextInteger(1, #BotBrain.Colors)],
		Meta = { LeaveAfter = rng:NextInteger(25, 70) },
	})
end

local function maintain(t)
	local stake = stakesById[t.StakeId]
	if t:CountHumans() == 0 then
		t:Stop()
		return
	end
	-- Stand up idle humans.
	for i = 1, t.MaxSeats do
		local s = t.Seats[i]
		if s and s.Player and s.SittingOut and s.SitOutSince and os.clock() - s.SitOutSince > Config.SitOutKickTime then
			CasualManager.Leave(s.Player, "You were stood up for being away too long.")
		end
	end
	-- Rotate bots occasionally so the table feels alive.
	for i = 1, t.MaxSeats do
		local s = t.Seats[i]
		if s and s.Bot and s.HandsPlayed >= (s.Meta.LeaveAfter or 50) then
			t.Seats[i] = nil
			t:FireEvent("SeatLeft", { Index = i, Name = s.Name })
		end
	end
	local humans = t:CountHumans()
	local desiredBots = math.max(0, Config.CasualTargetOccupancy - humans)
	-- At least one bot when a lone human sits so the game can start.
	if humans == 1 then
		desiredBots = math.max(desiredBots, 1)
	end
	local bots = t:CountBots()
	if bots > desiredBots then
		t:RequestBotLeave()
	else
		local toAdd = desiredBots - bots
		for _ = 1, toAdd do
			if not t:HasFreeSeat() then
				break
			end
			addBot(t, stake)
		end
	end
end

local function afterHand(t, summary)
	HandStats.Record(t, summary)
	-- Bots occasionally react to big pots.
	for i, amount in summary.Winners do
		local s = t.Seats[i]
		if s and s.Bot and amount >= t.BigBlind * 30 and rng:NextNumber() < 0.35 then
			local emotes = { "emote_gg", "emote_cool", "emote_lol", "emote_fire", "emote_money" }
			task.delay(rng:NextNumber(0.3, 1.2), function()
				t:BotEmote(i, emotes[rng:NextInteger(1, #emotes)])
			end)
		end
	end
	for i, result in summary.Results do
		local s = t.Seats[i]
		if s and s.Bot and result.Won == 0 and result.Contributed >= t.BigBlind * 40 and rng:NextNumber() < 0.3 then
			task.delay(rng:NextNumber(0.5, 1.5), function()
				t:BotEmote(i, "emote_cry")
			end)
		end
	end
end

local function onBusted(t, index, seat)
	if seat.Bot then
		t.Seats[index] = nil
		t:FireEvent("SeatLeft", { Index = index, Name = seat.Name })
	elseif seat.Player then
		PlayerData.Notify(seat.Player, "You're out of chips! Rebuy to keep playing.", "warning")
	end
end

local function createTable(stake)
	counter += 1
	local number = 0
	for _, t in tables do
		if t.StakeId == stake.Id then
			number += 1
		end
	end
	local t
	t = PokerTable.new({
		Id = "casual_" .. counter,
		Mode = "Casual",
		Name = string.format("%s #%d", stake.Name, number + 1),
		StakeId = stake.Id,
		SmallBlind = stake.SmallBlind,
		BigBlind = stake.BigBlind,
		TurnTime = Config.TurnTime,
		MaxSeats = Config.MaxSeats,
		Hooks = {
			Maintain = maintain,
			AfterHand = afterHand,
			OnBusted = onBusted,
			Stopped = function(tbl)
				-- cash out anyone still attached (safety)
				for i = 1, tbl.MaxSeats do
					local s = tbl.Seats[i]
					if s and s.Player then
						CasualManager.Leave(s.Player, "The table closed.")
					end
				end
				tables[tbl.Id] = nil
			end,
		},
	})
	t.Extra = {
		StakeName = stake.Name,
		MinBuyIn = stake.MinBuyIn,
		MaxBuyIn = stake.MaxBuyIn,
		Icon = stake.Icon,
	}
	tables[t.Id] = t
	return t
end

local function findTable(stake)
	local best, bestScore = nil, -1
	for _, t in tables do
		if t.StakeId == stake.Id and t.Running and t:HasFreeSeat() then
			-- prefer tables with other humans, but not full ones
			local humans = t:CountHumans()
			local score = humans * 10 + t:CountOccupied()
			if humans < t.MaxSeats - 1 and score > bestScore then
				best, bestScore = t, score
			end
		end
	end
	return best or createTable(stake)
end

function CasualManager.GetTable(player: Player)
	return playerTable[player]
end

function CasualManager.Join(player: Player, stakeId: string, buyIn: number)
	local stake = stakesById[stakeId]
	local data = PlayerData.Get(player)
	if not stake or not data then
		return { Ok = false, Error = "Invalid table." }
	end
	if playerTable[player] then
		return { Ok = false, Error = "You're already seated." }
	end
	if data.Level < stake.UnlockLevel then
		return { Ok = false, Error = string.format("Reach level %d to unlock %s.", stake.UnlockLevel, stake.Name) }
	end
	buyIn = math.floor(tonumber(buyIn) or 0)
	if buyIn ~= buyIn then
		return { Ok = false, Error = "Invalid buy-in." }
	end
	buyIn = math.clamp(buyIn, stake.MinBuyIn, stake.MaxBuyIn)
	if data.Chips < buyIn then
		return { Ok = false, Error = string.format("You need at least %s chips.", Format.Commas(buyIn)) }
	end
	if not PlayerData.SpendChips(player, buyIn) then
		return { Ok = false, Error = "Not enough chips." }
	end
	local t = findTable(stake)
	local index = t:AddSeat({
		Player = player,
		Name = player.DisplayName,
		UserId = player.UserId,
		Stack = buyIn,
		Cosmetics = HandStats.CosmeticsFor(player),
		Level = data.Level,
	})
	if not index then
		PlayerData.AddChips(player, buyIn)
		return { Ok = false, Error = "Table is full, try again." }
	end
	playerTable[player] = t
	if t:CountOccupied() > Config.CasualTargetOccupancy then
		t:RequestBotLeave()
	end
	t:Start()
	t:SendTo(player)
	PlayerData.Push(player)
	return { Ok = true, TableId = t.Id }
end

function CasualManager.Leave(player: Player, reason: string?)
	local t = playerTable[player]
	if not t then
		return false
	end
	playerTable[player] = nil
	local cash = t:Leave(player)
	if cash > 0 then
		PlayerData.AddChips(player, cash, "cashout")
	end
	if player.Parent then
		Remotes.Event("LeftTable"):FireClient(player, { Reason = reason, CashOut = cash })
		if cash > 0 then
			PlayerData.Notify(player, string.format("Cashed out %s chips.", Format.Commas(cash)), "success")
		end
		PlayerData.Push(player)
	end
	return true
end

function CasualManager.Rebuy(player: Player, amount: number)
	local t = playerTable[player]
	if not t then
		return { Ok = false, Error = "Not at a table." }
	end
	local i = t:FindPlayer(player)
	local s = i and t.Seats[i]
	local stake = stakesById[t.StakeId]
	if not s then
		return { Ok = false, Error = "Not seated." }
	end
	amount = math.floor(tonumber(amount) or 0)
	local current = s.Stack + s.PendingRebuy + (s.InHand and s.Contributed or 0)
	local room = stake.MaxBuyIn - current
	if amount ~= amount or amount <= 0 or room <= 0 then
		return { Ok = false, Error = "You're already at the max buy-in." }
	end
	amount = math.min(amount, room)
	if not PlayerData.SpendChips(player, amount) then
		return { Ok = false, Error = "Not enough chips." }
	end
	if s.InHand then
		s.PendingRebuy += amount
	else
		s.Stack += amount
	end
	s.Busted = false
	s.SittingOut = false
	s.SitOutSince = nil
	s.Timeouts = 0
	t:Broadcast()
	PlayerData.Push(player)
	return { Ok = true, Amount = amount }
end

function CasualManager.SitIn(player: Player)
	local t = playerTable[player]
	if not t then
		return false
	end
	local i = t:FindPlayer(player)
	local s = i and t.Seats[i]
	if s and (s.Stack + s.PendingRebuy) > 0 then
		s.SittingOut = false
		s.SitOutNext = nil
		s.SitOutSince = nil
		s.Timeouts = 0
		t:Broadcast()
		return true
	end
	return false
end

function CasualManager.SitOut(player: Player)
	local t = playerTable[player]
	local i = t and t:FindPlayer(player)
	if i then
		t.Seats[i].SitOutNext = true
		return true
	end
	return false
end

function CasualManager.RefreshCosmetics(player: Player)
	local t = playerTable[player]
	local i = t and t:FindPlayer(player)
	if i then
		t.Seats[i].Cosmetics = HandStats.CosmeticsFor(player)
		t:Broadcast()
	end
end

function CasualManager.GetLobby()
	local out = {}
	for _, stake in Config.CasualStakes do
		local list = {}
		local players = 0
		for _, t in tables do
			if t.StakeId == stake.Id and t.Running then
				local occ = t:CountOccupied()
				players += t:CountHumans()
				table.insert(list, { Id = t.Id, Name = t.Name, Seated = occ, Humans = t:CountHumans(), Max = t.MaxSeats })
			end
		end
		out[stake.Id] = { Tables = list, Players = players }
	end
	return out
end

function CasualManager.CashOutAll()
	for player in table.clone(playerTable) do
		local t = playerTable[player]
		local cash = t:Leave(player)
		playerTable[player] = nil
		if cash > 0 then
			PlayerData.AddChips(player, cash, "shutdown")
		end
	end
end

local _ = Players
return CasualManager
