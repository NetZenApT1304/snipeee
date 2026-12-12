--[[
	PokerTable
	Authoritative No-Limit Texas Hold'em table.

	Handles: dealer button & blinds (incl. heads-up rules), dealing, betting
	rounds with min-raise / short all-in rules, uncalled bet refunds, side pots,
	showdown with split pots and odd-chip distribution, turn timers, bots, and
	per-viewer state replication (you only ever receive your own hole cards
	until a showdown reveals the others).

	Mode-specific behaviour (casual cash game vs. ranked sit & go) is injected
	via `Hooks`:
		BeforeHand(table)            - adjust blinds, etc.
		AfterHand(table, summary)    - stats, eliminations
		Maintain(table)              - add/remove bots between hands
		OnBusted(table, index, seat) - a seat ran out of chips
		Stopped(table)               - main loop exited
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cards = require(Shared.Cards)
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local HandEvaluator = require(Shared.HandEvaluator)
local Remotes = require(Shared.Remotes)

local PokerTable = {}
PokerTable.__index = PokerTable

local STREETS = {
	{ Phase = "Flop", Count = 3 },
	{ Phase = "Turn", Count = 1 },
	{ Phase = "River", Count = 1 },
}

local function now()
	return workspace:GetServerTimeNow()
end

function PokerTable.new(opts)
	local self = setmetatable({}, PokerTable)
	self.Id = opts.Id
	self.Mode = opts.Mode or "Casual"
	self.Name = opts.Name or "Table"
	self.StakeId = opts.StakeId
	self.MaxSeats = opts.MaxSeats or Config.MaxSeats
	self.SmallBlind = opts.SmallBlind or 5
	self.BigBlind = opts.BigBlind or 10
	self.TurnTime = opts.TurnTime or Config.TurnTime
	self.Hooks = opts.Hooks or {}
	self.Seats = {}
	self.Community = {}
	self.Deck = {}
	self.Phase = "Waiting"
	self.Dealer = 0
	self.SBIndex = nil
	self.BBIndex = nil
	self.HandNumber = 0
	self.CurrentBet = 0
	self.MinRaise = self.BigBlind
	self.TurnIndex = nil
	self.TurnDeadline = 0
	self.Running = false
	self.Rng = Random.new()
	self.Reveal = {}
	self.DisplayPots = {}
	self.Spectators = {}
	self.Extra = {}
	self.LastSummary = nil
	self.CreatedAt = os.clock()
	return self
end

-- ===================================================================
-- Seat management
-- ===================================================================
local function resetHandFields(s)
	s.Hole = {}
	s.Bet = 0
	s.Contributed = 0
	s.Folded = false
	s.AllIn = false
	s.Acted = false
	s.InHand = false
	s.LastAction = nil
	s.HandDescription = nil
	s.Won = 0
end

--[[ info = { Player?, Bot?, Name, UserId, Stack, Cosmetics, Level, RankName, Color } ]]
function PokerTable:AddSeat(info, preferredIndex: number?)
	local index = preferredIndex
	if index and self.Seats[index] then
		index = nil
	end
	if not index then
		local empty = {}
		for i = 1, self.MaxSeats do
			if not self.Seats[i] then
				table.insert(empty, i)
			end
		end
		if #empty == 0 then
			return nil
		end
		index = empty[self.Rng:NextInteger(1, #empty)]
	end
	local seat = {
		Player = info.Player,
		Bot = info.Bot,
		Name = info.Name,
		UserId = info.UserId or 0,
		Stack = math.floor(info.Stack or 0),
		Cosmetics = info.Cosmetics or {},
		Level = info.Level or 1,
		RankName = info.RankName,
		Rating = info.Rating,
		Color = info.Color,
		SittingOut = false,
		Busted = false,
		SitOutSince = nil,
		LeaveRequested = false,
		PendingRebuy = 0,
		Timeouts = 0,
		PendingAction = nil,
		JoinedAt = os.clock(),
		HandsPlayed = 0,
		Meta = info.Meta or {},
	}
	resetHandFields(seat)
	self.Seats[index] = seat
	self:FireEvent("SeatJoined", { Index = index, Name = seat.Name })
	self:Broadcast()
	return index
end

function PokerTable:FindPlayer(player: Player): number?
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.Player == player then
			return i
		end
	end
	return nil
end

function PokerTable:CountHumans(): number
	local n = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.Player and not s.LeaveRequested then
			n += 1
		end
	end
	return n
end

function PokerTable:CountBots(): number
	local n = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.Bot and not s.LeaveRequested then
			n += 1
		end
	end
	return n
end

function PokerTable:CountOccupied(): number
	local n = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and not s.LeaveRequested then
			n += 1
		end
	end
	return n
end

function PokerTable:HasFreeSeat(): boolean
	for i = 1, self.MaxSeats do
		if not self.Seats[i] then
			return true
		end
	end
	return false
end

-- Immediately detaches a player. Returns the chips that should go back to
-- their wallet (chips already committed to the current pot are forfeited).
function PokerTable:Leave(player: Player): number
	local i = self:FindPlayer(player)
	if not i then
		return 0
	end
	local s = self.Seats[i]
	local cash = s.Stack + s.PendingRebuy
	s.Stack = 0
	s.PendingRebuy = 0
	s.LeaveRequested = true
	s.Player = nil
	if s.InHand and not s.Folded then
		s.Folded = true
		s.LastAction = "Left"
		self:FireEvent("Action", { Index = i, Type = "fold", Text = "Left the table", Name = s.Name })
	end
	if not s.InHand then
		self.Seats[i] = nil
	end
	self:FireEvent("SeatLeft", { Index = i, Name = s.Name })
	self:Broadcast()
	return cash
end

-- Bots are flagged and removed between hands.
function PokerTable:RequestBotLeave(): boolean
	-- Prefer a bot that is not currently in the hand.
	local candidate
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.Bot and not s.LeaveRequested then
			if not s.InHand then
				self.Seats[i] = nil
				self:FireEvent("SeatLeft", { Index = i, Name = s.Name })
				self:Broadcast()
				return true
			end
			candidate = candidate or s
		end
	end
	if candidate then
		candidate.LeaveRequested = true
		return true
	end
	return false
end

function PokerTable:ProcessLeavers()
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.LeaveRequested and not s.InHand then
			self.Seats[i] = nil
			self:FireEvent("SeatLeft", { Index = i, Name = s.Name })
		end
	end
end

-- ===================================================================
-- Iteration helpers
-- ===================================================================
local function inHand(s)
	return s.InHand
end

local function canAct(s)
	return s.InHand and not s.Folded and not s.AllIn
end

local function notFolded(s)
	return s.InHand and not s.Folded
end

local function anySeat(_s)
	return true
end

function PokerTable:NextIndex(from: number, pred): number?
	for k = 1, self.MaxSeats do
		local j = (from + k - 1) % self.MaxSeats + 1
		local s = self.Seats[j]
		if s and pred(s) then
			return j
		end
	end
	return nil
end

function PokerTable:Count(pred): number
	local n = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and pred(s) then
			n += 1
		end
	end
	return n
end

function PokerTable:CountReady(): number
	local n = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and (s.Stack + s.PendingRebuy) > 0 and not s.SittingOut and not s.LeaveRequested then
			n += 1
		end
	end
	return n
end

function PokerTable:TotalPot(): number
	local total = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand then
			total += s.Contributed
		end
	end
	return total
end

function PokerTable:CurrentBets(): number
	local total = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand then
			total += s.Bet
		end
	end
	return total
end

function PokerTable:Wait(t: number)
	task.wait(t)
end

-- ===================================================================
-- Networking
-- ===================================================================
function PokerTable:Viewers()
	local list = {}
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.Player and s.Player.Parent then
			table.insert(list, { Player = s.Player, Index = i })
		end
	end
	for _, p in self.Spectators do
		if p.Parent then
			table.insert(list, { Player = p, Index = nil })
		end
	end
	return list
end

function PokerTable:FireEvent(name: string, data)
	local remote = Remotes.Event("TableEvent")
	for _, v in self:Viewers() do
		remote:FireClient(v.Player, name, data)
	end
end

function PokerTable:Legal(index: number)
	local s = self.Seats[index]
	if not s then
		return nil
	end
	local toCall = math.max(0, self.CurrentBet - s.Bet)
	local maxTo = s.Bet + s.Stack
	local minTo = math.min(self.CurrentBet + self.MinRaise, maxTo)
	local othersCanAct = 0
	for i = 1, self.MaxSeats do
		local o = self.Seats[i]
		if o and i ~= index and canAct(o) then
			othersCanAct += 1
		end
	end
	return {
		ToCall = math.min(toCall, s.Stack),
		CanCheck = toCall == 0,
		CanRaise = (not s.Acted) and s.Stack > toCall and othersCanAct > 0,
		MinRaiseTo = minTo,
		MaxRaiseTo = maxTo,
		CurrentBet = self.CurrentBet,
		Pot = self:TotalPot(),
		IsBet = self.CurrentBet == 0,
	}
end

function PokerTable:Snapshot(viewer: number?)
	local seats = {}
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s then
			local show = (i == viewer) or self.Reveal[i]
			table.insert(seats, {
				Index = i,
				Name = s.Name,
				UserId = s.UserId,
				IsBot = s.Bot ~= nil,
				Color = s.Color,
				Stack = s.Stack,
				Bet = s.Bet,
				Folded = s.Folded,
				AllIn = s.AllIn,
				InHand = s.InHand,
				SittingOut = s.SittingOut,
				Busted = s.Busted,
				Left = s.LeaveRequested,
				LastAction = s.LastAction,
				HoleCount = s.InHand and #s.Hole or 0,
				Cards = (show and s.InHand) and s.Hole or nil,
				HandDescription = (show and s.InHand) and s.HandDescription or nil,
				Cosmetics = s.Cosmetics,
				Level = s.Level,
				RankName = s.RankName,
				PendingRebuy = s.PendingRebuy,
				Won = s.Won,
			})
		end
	end
	return {
		Id = self.Id,
		Mode = self.Mode,
		Name = self.Name,
		StakeId = self.StakeId,
		MaxSeats = self.MaxSeats,
		SmallBlind = self.SmallBlind,
		BigBlind = self.BigBlind,
		Phase = self.Phase,
		HandNumber = self.HandNumber,
		Community = self.Community,
		Pot = self:TotalPot() - self:CurrentBets(),
		TotalPot = self:TotalPot(),
		Pots = self.DisplayPots,
		Dealer = self.Dealer,
		SBIndex = self.SBIndex,
		BBIndex = self.BBIndex,
		TurnIndex = self.TurnIndex,
		TurnDeadline = self.TurnDeadline,
		TurnTime = self.TurnTime,
		CurrentBet = self.CurrentBet,
		Seats = seats,
		You = viewer,
		Legal = (viewer and self.TurnIndex == viewer) and self:Legal(viewer) or nil,
		Extra = self.Extra,
		ServerNow = now(),
	}
end

function PokerTable:Broadcast()
	local remote = Remotes.Event("TableState")
	for _, v in self:Viewers() do
		remote:FireClient(v.Player, self:Snapshot(v.Index))
	end
end

function PokerTable:SendTo(player: Player)
	Remotes.Event("TableState"):FireClient(player, self:Snapshot(self:FindPlayer(player)))
end

-- ===================================================================
-- Betting
-- ===================================================================
function PokerTable:Commit(s, amount: number): number
	amount = math.clamp(math.floor(amount), 0, s.Stack)
	s.Stack -= amount
	s.Bet += amount
	s.Contributed += amount
	if s.Stack == 0 then
		s.AllIn = true
	end
	return amount
end

function PokerTable:PostBlind(index: number, amount: number, label: string)
	local s = self.Seats[index]
	local paid = self:Commit(s, amount)
	s.LastAction = s.AllIn and "All In" or label
	self:FireEvent("Action", {
		Index = index,
		Type = "blind",
		Amount = paid,
		Text = string.format("posts %s %s", label:lower(), Format.Commas(paid)),
		Name = s.Name,
	})
end

function PokerTable:IsRoundComplete(): boolean
	local actors = 0
	local pending = false
	local lone
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and canAct(s) then
			actors += 1
			lone = s
			if not s.Acted or s.Bet < self.CurrentBet then
				pending = true
			end
		end
	end
	if not pending then
		return true
	end
	-- A single player who can still act but owes nothing has nobody to bet against.
	if actors == 1 and lone and lone.Bet >= self.CurrentBet then
		return true
	end
	return false
end

function PokerTable:ApplyAction(index: number, action)
	local s = self.Seats[index]
	local legal = self:Legal(index)
	local kind = action and action.Type or "fold"
	local toCall = math.max(0, self.CurrentBet - s.Bet)
	local text

	if kind == "allin" then
		if legal.CanRaise and s.Bet + s.Stack > self.CurrentBet then
			kind = "raise"
			action = { Type = "raise", Amount = s.Bet + s.Stack }
		else
			kind = "call"
		end
	end
	if kind == "check" and toCall > 0 then
		kind = "fold"
	end
	if kind == "call" and toCall == 0 then
		kind = "check"
	end
	if kind == "raise" and not legal.CanRaise then
		kind = toCall > 0 and "call" or "check"
	end

	if kind == "fold" then
		s.Folded = true
		s.LastAction = "Fold"
		text = "folds"
	elseif kind == "check" then
		s.LastAction = "Check"
		text = "checks"
	elseif kind == "call" then
		local paid = self:Commit(s, toCall)
		s.LastAction = s.AllIn and "All In" or ("Call")
		text = s.AllIn and string.format("calls %s and is all in", Format.Commas(paid))
			or string.format("calls %s", Format.Commas(paid))
	elseif kind == "raise" then
		local raiseTo = math.floor(tonumber(action.Amount) or 0)
		raiseTo = math.clamp(raiseTo, legal.MinRaiseTo, legal.MaxRaiseTo)
		if raiseTo <= self.CurrentBet then
			-- can't actually raise (short stack) -> treat as call
			local paid = self:Commit(s, toCall)
			s.LastAction = s.AllIn and "All In" or "Call"
			text = string.format("calls %s", Format.Commas(paid))
			kind = "call"
		else
			local wasBet = self.CurrentBet == 0
			local raiseSize = raiseTo - self.CurrentBet
			self:Commit(s, raiseTo - s.Bet)
			if raiseSize >= self.MinRaise then
				self.MinRaise = raiseSize
				-- full raise re-opens the action for everyone else
				for i = 1, self.MaxSeats do
					local o = self.Seats[i]
					if o and i ~= index and canAct(o) then
						o.Acted = false
					end
				end
			end
			self.CurrentBet = raiseTo
			if s.AllIn then
				s.LastAction = "All In"
				text = string.format("goes all in for %s", Format.Commas(raiseTo))
			elseif wasBet then
				s.LastAction = "Bet"
				text = string.format("bets %s", Format.Commas(raiseTo))
			else
				s.LastAction = "Raise"
				text = string.format("raises to %s", Format.Commas(raiseTo))
			end
		end
	end
	s.Acted = true
	self:FireEvent("Action", {
		Index = index,
		Type = kind,
		Amount = s.Bet,
		AllIn = s.AllIn,
		Text = text,
		Name = s.Name,
	})
	return kind
end

function PokerTable:BotContext(index: number)
	local s = self.Seats[index]
	local legal = self:Legal(index)
	return {
		Hole = s.Hole,
		Community = self.Community,
		Street = self.Phase,
		ToCall = legal.ToCall,
		Pot = legal.Pot,
		Stack = s.Stack,
		Bet = s.Bet,
		CurrentBet = self.CurrentBet,
		MinRaiseTo = legal.MinRaiseTo,
		MaxRaiseTo = legal.MaxRaiseTo,
		CanCheck = legal.CanCheck,
		CanRaise = legal.CanRaise,
		Opponents = self:Count(notFolded) - 1,
		BigBlind = self.BigBlind,
		SmallBlind = self.SmallBlind,
	}
end

function PokerTable:RequestAction(index: number)
	local s = self.Seats[index]
	self.TurnIndex = index
	s.PendingAction = nil
	local turnTime = self.TurnTime
	self.TurnDeadline = now() + turnTime
	self:Broadcast()
	self:FireEvent("Turn", { Index = index, Deadline = self.TurnDeadline, Duration = turnTime })

	local action
	if s.Bot then
		local ctx = self:BotContext(index)
		local big = ctx.ToCall > ctx.Pot * 0.4
		local think = s.Bot:ThinkTime(big)
		local ok, decision = pcall(s.Bot.Decide, s.Bot, ctx)
		if not ok then
			warn("[PokerTable] Bot decision failed:", decision)
			decision = { Type = ctx.CanCheck and "check" or "fold" }
		end
		local deadline = os.clock() + think
		while os.clock() < deadline and self.Running do
			task.wait(0.1)
		end
		action = decision
	else
		while self.Running do
			if s.PendingAction then
				action = s.PendingAction
				s.Timeouts = 0
				break
			end
			if s.LeaveRequested or not s.Player or not s.Player.Parent then
				action = { Type = "fold" }
				break
			end
			if now() >= self.TurnDeadline then
				local legal = self:Legal(index)
				action = { Type = legal.CanCheck and "check" or "fold" }
				s.Timeouts += 1
				if s.Player then
					self:FireEvent("Timeout", { Index = index, Name = s.Name })
				end
				if self.Mode == "Casual" and s.Timeouts >= Config.TimeoutsBeforeSitOut then
					s.SitOutNext = true
				end
				break
			end
			task.wait(0.05)
		end
	end
	s.PendingAction = nil
	self.TurnIndex = nil
	if not self.Running then
		return
	end
	self:ApplyAction(index, action)
	self:Broadcast()
end

-- Called by the remote handler.
function PokerTable:SubmitAction(player: Player, action)
	local index = self:FindPlayer(player)
	if not index or index ~= self.TurnIndex then
		return false
	end
	if typeof(action) ~= "table" then
		return false
	end
	local kind = action.Type
	if kind ~= "fold" and kind ~= "check" and kind ~= "call" and kind ~= "raise" and kind ~= "allin" then
		return false
	end
	local amount = tonumber(action.Amount)
	if amount and (amount ~= amount or amount == math.huge) then
		return false
	end
	self.Seats[index].PendingAction = { Type = kind, Amount = amount }
	return true
end

function PokerTable:BettingRound(startIndex: number)
	local idx = startIndex
	local guard = 0
	while self.Running do
		guard += 1
		if guard > 400 then
			warn("[PokerTable] betting round guard hit")
			return
		end
		if self:Count(notFolded) <= 1 then
			return
		end
		if self:IsRoundComplete() then
			return
		end
		local s = self.Seats[idx]
		if s and canAct(s) and (not s.Acted or s.Bet < self.CurrentBet) then
			self:RequestAction(idx)
		end
		idx = idx % self.MaxSeats + 1
	end
end

-- Return any uncalled portion of the top bet, then sweep bets into the pot.
function PokerTable:EndStreet()
	local top, topSeat, second = 0, nil, 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand then
			if s.Bet > top then
				second = top
				top = s.Bet
				topSeat = i
			elseif s.Bet > second then
				second = s.Bet
			end
		end
	end
	if topSeat and top > second then
		local s = self.Seats[topSeat]
		local refund = top - second
		s.Bet -= refund
		s.Contributed -= refund
		s.Stack += refund
		if s.Stack > 0 then
			s.AllIn = false
		end
		self:FireEvent("Refund", { Index = topSeat, Amount = refund, Name = s.Name })
	end
	local hadBets = false
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand then
			if s.Bet > 0 then
				hadBets = true
			end
			s.Bet = 0
			s.Acted = false
			if not s.Folded and not s.AllIn then
				s.LastAction = nil
			end
		end
	end
	self.CurrentBet = 0
	self.MinRaise = self.BigBlind
	local pots = {}
	for _, p in self:BuildPots() do
		table.insert(pots, p.Amount)
	end
	self.DisplayPots = pots
	if hadBets then
		self:FireEvent("CollectBets", { Pots = pots })
	end
end

function PokerTable:BuildPots()
	local levels = {}
	local seen = {}
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and notFolded(s) and s.Contributed > 0 and not seen[s.Contributed] then
			seen[s.Contributed] = true
			table.insert(levels, s.Contributed)
		end
	end
	table.sort(levels)
	local pots = {}
	local prev = 0
	for _, level in levels do
		local amount = 0
		local eligible = {}
		for i = 1, self.MaxSeats do
			local s = self.Seats[i]
			if s and s.InHand then
				amount += math.clamp(s.Contributed - prev, 0, level - prev)
				if not s.Folded and s.Contributed >= level then
					table.insert(eligible, i)
				end
			end
		end
		if amount > 0 then
			table.insert(pots, { Amount = amount, Eligible = eligible })
		end
		prev = level
	end
	-- Dead money from folded players above the top live level.
	local extra = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand and s.Contributed > prev then
			extra += s.Contributed - prev
		end
	end
	if extra > 0 then
		if #pots > 0 then
			pots[#pots].Amount += extra
		else
			table.insert(pots, { Amount = extra, Eligible = {} })
		end
	end
	return pots
end

-- Seats in order starting left of the dealer (for odd chips).
function PokerTable:PositionOrder(): { number }
	local order = {}
	for k = 1, self.MaxSeats do
		table.insert(order, (self.Dealer + k - 1) % self.MaxSeats + 1)
	end
	return order
end

function PokerTable:RevealAll()
	local any = false
	local hands = {}
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and notFolded(s) and not self.Reveal[i] then
			self.Reveal[i] = true
			any = true
			table.insert(hands, { Index = i, Cards = s.Hole })
		end
	end
	if any then
		self:FireEvent("Reveal", { Hands = hands })
	end
end

function PokerTable:Draw(): number
	return table.remove(self.Deck)
end

function PokerTable:Showdown()
	local contenders = {}
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and notFolded(s) then
			table.insert(contenders, i)
		end
	end
	local summary = {
		HandNumber = self.HandNumber,
		Results = {},
		PotTotal = self:TotalPot(),
		Showdown = #contenders > 1,
		Winners = {},
	}
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand then
			summary.Results[i] = {
				Seat = s,
				Contributed = s.Contributed,
				Won = 0,
				Folded = s.Folded,
				ShowedDown = false,
			}
		end
	end

	if #contenders == 1 then
		local i = contenders[1]
		local s = self.Seats[i]
		local amount = summary.PotTotal
		s.Stack += amount
		s.Won = amount
		summary.Results[i].Won = amount
		summary.Winners[i] = amount
		self.Phase = "Showdown"
		self:FireEvent("Win", {
			Uncontested = true,
			Pots = { { Amount = amount, Winners = { i }, Description = nil } },
			Winners = { { Index = i, Amount = amount, Name = s.Name } },
		})
	else
		self.Phase = "Showdown"
		self:RevealAll()
		local evals = {}
		for _, i in contenders do
			local s = self.Seats[i]
			local all = table.clone(s.Hole)
			for _, c in self.Community do
				table.insert(all, c)
			end
			local e = HandEvaluator.Evaluate(all)
			evals[i] = e
			s.HandDescription = e.Description
			summary.Results[i].ShowedDown = true
			summary.Results[i].Eval = e
		end
		local potResults = {}
		local order = self:PositionOrder()
		for _, pot in self:BuildPots() do
			local bestScore = -1
			local winners = {}
			for _, i in pot.Eligible do
				local score = evals[i] and evals[i].Score or -1
				if score > bestScore then
					bestScore = score
					winners = { i }
				elseif score == bestScore then
					table.insert(winners, i)
				end
			end
			if #winners == 0 then
				-- nobody eligible (shouldn't happen) - give to best overall
				for _, i in contenders do
					table.insert(winners, i)
				end
			end
			table.sort(winners, function(a, b)
				return table.find(order, a) < table.find(order, b)
			end)
			local share = pot.Amount // #winners
			local remainder = pot.Amount - share * #winners
			for k, i in winners do
				local amount = share + (k <= remainder and 1 or 0)
				local s = self.Seats[i]
				s.Stack += amount
				s.Won += amount
				summary.Results[i].Won += amount
				summary.Winners[i] = (summary.Winners[i] or 0) + amount
			end
			table.insert(potResults, {
				Amount = pot.Amount,
				Winners = winners,
				Description = evals[winners[1]] and evals[winners[1]].Description,
				Best = evals[winners[1]] and evals[winners[1]].Best,
			})
		end
		local hands = {}
		for _, i in contenders do
			table.insert(hands, {
				Index = i,
				Cards = self.Seats[i].Hole,
				Description = evals[i].Description,
				Best = evals[i].Best,
				Category = evals[i].Category,
			})
		end
		local winnersList = {}
		for i, amount in summary.Winners do
			table.insert(winnersList, { Index = i, Amount = amount, Name = self.Seats[i].Name, Description = evals[i].Description })
		end
		self:FireEvent("Win", { Uncontested = false, Pots = potResults, Hands = hands, Winners = winnersList })
	end
	self.DisplayPots = {}
	self.LastSummary = summary
	self:Broadcast()
	return summary
end

-- Puts every chip committed this hand back (used if a hand is aborted).
function PokerTable:RefundHand()
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.InHand then
			if s.LeaveRequested and not s.Player then
				-- already gone; their stack was cashed out on leave
				s.Contributed = 0
			end
			s.Stack += s.Contributed
			s.Contributed = 0
			s.Bet = 0
		end
	end
	self:FireEvent("HandAborted", {})
end

function PokerTable:ResetHandState()
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s then
			resetHandFields(s)
		end
	end
	self.Community = {}
	self.Reveal = {}
	self.DisplayPots = {}
	self.CurrentBet = 0
	self.TurnIndex = nil
	if self.Phase ~= "Waiting" then
		self.Phase = "Between"
	end
end

function PokerTable:PlayHand(): boolean
	if self.Hooks.BeforeHand then
		self.Hooks.BeforeHand(self)
	end
	local count = 0
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s then
			resetHandFields(s)
			if s.PendingRebuy > 0 then
				s.Stack += s.PendingRebuy
				s.PendingRebuy = 0
			end
			if s.Stack > 0 and not s.SittingOut and not s.LeaveRequested then
				s.InHand = true
				s.HandsPlayed += 1
				count += 1
			end
		end
	end
	if count < 2 then
		for i = 1, self.MaxSeats do
			local s = self.Seats[i]
			if s then
				s.InHand = false
			end
		end
		return false
	end

	self.HandNumber += 1
	self.Community = {}
	self.Reveal = {}
	self.DisplayPots = {}
	self.LastSummary = nil
	self.Deck = Cards.NewDeck(self.Rng)
	self.Dealer = self:NextIndex(self.Dealer, inHand)
	local sbI, bbI
	if count == 2 then
		sbI = self.Dealer
		bbI = self:NextIndex(sbI, inHand)
	else
		sbI = self:NextIndex(self.Dealer, inHand)
		bbI = self:NextIndex(sbI, inHand)
	end
	self.SBIndex, self.BBIndex = sbI, bbI
	self.Phase = "PreFlop"
	self.CurrentBet = 0
	self.MinRaise = self.BigBlind

	self:FireEvent("HandStart", { Hand = self.HandNumber, Dealer = self.Dealer, SmallBlind = self.SmallBlind, BigBlind = self.BigBlind })
	self:PostBlind(sbI, self.SmallBlind, "Small Blind")
	self:PostBlind(bbI, self.BigBlind, "Big Blind")
	self.CurrentBet = self.BigBlind

	-- Deal two cards each, one at a time, starting with the small blind.
	local order = {}
	local idx = sbI
	for _ = 1, count do
		table.insert(order, idx)
		idx = self:NextIndex(idx, inHand)
	end
	for _ = 1, 2 do
		for _, i in order do
			table.insert(self.Seats[i].Hole, self:Draw())
		end
	end
	self:FireEvent("Deal", { Order = order })
	self:Broadcast()
	self:Wait(0.35 * #order + 0.4)

	self:BettingRound(bbI % self.MaxSeats + 1)
	if not self.Running then
		self:RefundHand()
		return false
	end

	for _, street in STREETS do
		if self:Count(notFolded) <= 1 then
			break
		end
		self:EndStreet()
		-- Nobody (or only one player) left who can bet: show the hands and run it out.
		if self:Count(canAct) <= 1 then
			self:RevealAll()
			self:Broadcast()
			self:Wait(1.2)
		end
		self:Draw() -- burn
		local dealt = {}
		for _ = 1, street.Count do
			local c = self:Draw()
			table.insert(self.Community, c)
			table.insert(dealt, c)
		end
		self.Phase = street.Phase
		self:FireEvent("Street", { Phase = street.Phase, Cards = dealt })
		self:Broadcast()
		self:Wait(street.Count == 3 and 1.3 or 0.9)
		self:BettingRound(self.Dealer % self.MaxSeats + 1)
		if not self.Running then
			self:RefundHand()
			return false
		end
	end
	self:EndStreet()
	local summary = self:Showdown()
	self:Wait(summary.Showdown and Config.ShowdownDelay or 2.5)

	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.SitOutNext then
			s.SitOutNext = nil
			s.SittingOut = true
			s.SitOutSince = os.clock()
		end
	end
	if self.Hooks.AfterHand then
		self.Hooks.AfterHand(self, summary)
	end
	for i = 1, self.MaxSeats do
		local s = self.Seats[i]
		if s and s.Stack <= 0 and s.PendingRebuy <= 0 and not s.LeaveRequested and not s.Busted then
			s.Busted = true
			s.SittingOut = true
			s.SitOutSince = os.clock()
			if self.Hooks.OnBusted then
				self.Hooks.OnBusted(self, i, s)
			end
		end
	end
	return true
end

-- ===================================================================
-- Main loop
-- ===================================================================
function PokerTable:Start()
	if self.Running then
		return
	end
	self.Running = true
	task.spawn(function()
		while self.Running do
			self:ProcessLeavers()
			if self.Hooks.Maintain then
				self.Hooks.Maintain(self)
			end
			if not self.Running then
				break
			end
			if self:CountReady() >= 2 then
				local ok, err = pcall(self.PlayHand, self)
				if not ok then
					warn("[PokerTable] hand error:", err)
					pcall(self.RefundHand, self)
				end
				self:ResetHandState()
				self:ProcessLeavers()
				self:Broadcast()
				if self.Running then
					self:Wait(1.4)
				end
			else
				if self.Phase ~= "Waiting" then
					self.Phase = "Waiting"
					self:ResetHandState()
					self:Broadcast()
				end
				task.wait(1)
			end
		end
		if self.Hooks.Stopped then
			self.Hooks.Stopped(self)
		end
	end)
end

function PokerTable:Stop()
	self.Running = false
end

function PokerTable:Emote(player: Player, emoteId: string)
	local i = self:FindPlayer(player)
	if not i then
		return
	end
	self:FireEvent("Emote", { Index = i, EmoteId = emoteId })
end

function PokerTable:BotEmote(index: number, emoteId: string)
	self:FireEvent("Emote", { Index = index, EmoteId = emoteId })
end

function PokerTable:AddSpectator(player: Player)
	if not table.find(self.Spectators, player) then
		table.insert(self.Spectators, player)
	end
end

function PokerTable:RemoveSpectator(player: Player)
	local i = table.find(self.Spectators, player)
	if i then
		table.remove(self.Spectators, i)
	end
end

local _ = Players
return PokerTable
