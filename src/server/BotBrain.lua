--[[
	BotBrain
	AI opponents. Each bot has a personality (tightness / aggression / bluff
	frequency) and a skill value that controls how accurately it estimates its
	equity. Equity comes from a quick Monte Carlo simulation against random
	opponent holdings, then gets compared with pot odds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HandEvaluator = require(Shared.HandEvaluator)
local ShopCatalog = require(Shared.ShopCatalog)

local BotBrain = {}
BotBrain.__index = BotBrain

BotBrain.Names = {
	"Ace_Ventura", "LuckyLuna", "RiverRat", "NutsOrBust", "ChipChaser", "FoldEmFrank", "BluffBaron",
	"PocketRockets", "SlowRollSally", "TiltedTom", "QueenOfDiamonds", "DeuceBigalow", "AllInAlice",
	"CheckRaiseKai", "SharkBait", "KickerKing", "FlopHouse", "TurnTurner", "Maverick", "DonkLord",
	"NitNancy", "LAGlord", "FishTank", "Gutshot_Gus", "BoatBuilder", "SuitedSam", "MuckMaster",
	"StraightShooter", "TheDealer", "PaintedJack", "RoyalRiley", "HighCardHank", "BigBlindBetty",
	"SnapCaller", "TankTina", "OverpairOllie", "BellyBuster", "WheelWendy", "RunnerRunner",
}

BotBrain.Colors = {
	Color3.fromRGB(235, 87, 87), Color3.fromRGB(242, 153, 74), Color3.fromRGB(242, 201, 76),
	Color3.fromRGB(111, 207, 151), Color3.fromRGB(86, 204, 242), Color3.fromRGB(47, 128, 237),
	Color3.fromRGB(155, 81, 224), Color3.fromRGB(187, 107, 217), Color3.fromRGB(255, 120, 180),
}

local STYLES = {
	{ Label = "Rock", Tightness = 0.75, Aggression = 0.25, Bluff = 0.02 },
	{ Label = "TAG", Tightness = 0.6, Aggression = 0.65, Bluff = 0.07 },
	{ Label = "LAG", Tightness = 0.35, Aggression = 0.8, Bluff = 0.14 },
	{ Label = "Station", Tightness = 0.3, Aggression = 0.2, Bluff = 0.03 },
	{ Label = "Maniac", Tightness = 0.2, Aggression = 0.95, Bluff = 0.22 },
	{ Label = "Solid", Tightness = 0.5, Aggression = 0.5, Bluff = 0.06 },
}

function BotBrain.new(skill: number, rng: Random?)
	local self = setmetatable({}, BotBrain)
	self.Rng = rng or Random.new()
	self.Skill = math.clamp(skill, 0, 1)
	local style = STYLES[self.Rng:NextInteger(1, #STYLES)]
	-- Skilled bots drift toward balanced play.
	local pull = self.Skill * 0.5
	self.Style = style.Label
	self.Tightness = style.Tightness * (1 - pull) + 0.55 * pull
	self.Aggression = style.Aggression * (1 - pull) + 0.6 * pull
	self.Bluff = style.Bluff * (1 - pull) + 0.07 * pull
	return self
end

-- Random cosmetic loadout; skilled bots tend to flex rarer items.
function BotBrain.RandomCosmetics(rng: Random, skill: number)
	local out = {}
	for _, category in { "CardBack", "ChipSet", "Frame", "Title" } do
		local list = {}
		for _, item in ShopCatalog.ByCategory[category] do
			if not item.Exclusive then
				table.insert(list, item)
			end
		end
		local maxIndex = math.clamp(math.floor(#list * (0.35 + skill * 0.75)), 1, #list)
		out[category] = list[rng:NextInteger(1, maxIndex)].Id
	end
	return out
end

function BotBrain:ThinkTime(bigDecision: boolean?): number
	local r = self.Rng:NextNumber()
	if bigDecision and r < 0.25 then
		return 2.5 + self.Rng:NextNumber() * 2.5 -- tanking
	end
	return 0.7 + self.Rng:NextNumber() * 1.5
end

-- Monte Carlo equity of `hole` vs `opponents` random hands.
function BotBrain:Equity(hole: { number }, community: { number }, opponents: number, sims: number): number
	local known = {}
	for _, c in hole do
		known[c] = true
	end
	for _, c in community do
		known[c] = true
	end
	local deck = {}
	for i = 0, 51 do
		if not known[i] then
			table.insert(deck, i)
		end
	end
	local needBoard = 5 - #community
	local need = needBoard + opponents * 2
	local rng = self.Rng
	local total = 0
	local n = #deck
	for _ = 1, sims do
		-- partial Fisher-Yates: the first `need` slots become our draw
		for i = 1, need do
			local j = rng:NextInteger(i, n)
			deck[i], deck[j] = deck[j], deck[i]
		end
		local board = table.clone(community)
		for i = 1, needBoard do
			table.insert(board, deck[i])
		end
		local mine = table.clone(board)
		table.insert(mine, hole[1])
		table.insert(mine, hole[2])
		local myScore = HandEvaluator.Evaluate(mine).Score
		local beaten, ties = false, 0
		for o = 1, opponents do
			local opp = table.clone(board)
			table.insert(opp, deck[needBoard + o * 2 - 1])
			table.insert(opp, deck[needBoard + o * 2])
			local s = HandEvaluator.Evaluate(opp).Score
			if s > myScore then
				beaten = true
				break
			elseif s == myScore then
				ties += 1
			end
		end
		if not beaten then
			total += 1 / (ties + 1)
		end
	end
	return total / sims
end

local function roundTo(x: number, step: number): number
	if step <= 0 then
		return math.floor(x)
	end
	return math.floor(x / step + 0.5) * step
end

--[[
	ctx = {
		Hole, Community, Street, ToCall, Pot, Stack, Bet, CurrentBet,
		MinRaiseTo, MaxRaiseTo, CanCheck, CanRaise, Opponents, BigBlind, SmallBlind
	}
	returns { Type = "fold"|"check"|"call"|"raise", Amount = raiseTo }
]]
function BotBrain:Decide(ctx)
	local rng = self.Rng
	local opponents = math.max(1, ctx.Opponents)
	local sims = math.floor(70 + 150 * self.Skill)
	local equity = self:Equity(ctx.Hole, ctx.Community, math.min(opponents, 4), sims)
	local noise = (rng:NextNumber() - 0.5) * 0.22 * (1 - self.Skill)
	equity = math.clamp(equity + noise, 0, 1)
	local relative = equity * (math.min(opponents, 4) + 1) -- 1.0 == average hand
	local toCall = ctx.ToCall
	local pot = ctx.Pot
	local potOdds = toCall / math.max(1, pot + toCall)
	local r = rng:NextNumber()
	local step = ctx.SmallBlind

	local function raiseTo(fraction: number)
		local target
		if ctx.Street == "PreFlop" then
			target = math.max(ctx.CurrentBet, ctx.BigBlind) * (2.4 + fraction)
		else
			target = ctx.CurrentBet + (pot + toCall) * fraction
		end
		target = roundTo(target, step)
		target = math.clamp(target, ctx.MinRaiseTo, ctx.MaxRaiseTo)
		-- If the raise would commit most of our stack anyway, just shove.
		if target >= ctx.MaxRaiseTo * 0.8 then
			target = ctx.MaxRaiseTo
		end
		return { Type = "raise", Amount = target }
	end

	if toCall <= 0 then
		local valueLine = 1.75 - self.Aggression * 0.45
		if ctx.CanRaise and relative > valueLine and r < 0.55 + self.Aggression * 0.4 then
			if relative > 2.8 and r < 0.08 then
				return { Type = "raise", Amount = ctx.MaxRaiseTo }
			end
			return raiseTo(0.45 + rng:NextNumber() * 0.5)
		end
		if ctx.CanRaise and ctx.Street ~= "PreFlop" and r < self.Bluff then
			return raiseTo(0.35 + rng:NextNumber() * 0.3)
		end
		return { Type = "check" }
	end

	local commit = toCall / math.max(1, ctx.Stack + ctx.Bet)
	local raiseLine = 2.25 - self.Aggression * 0.35
	if ctx.CanRaise and relative > raiseLine and r < 0.45 + self.Aggression * 0.35 then
		if relative > 2.9 and commit > 0.25 then
			return { Type = "raise", Amount = ctx.MaxRaiseTo }
		end
		return raiseTo(0.6 + rng:NextNumber() * 0.6)
	end

	local threshold = potOdds + (self.Tightness - 0.5) * 0.14 + commit * 0.12
	-- Cheap calls (e.g. completing the small blind) are made more loosely.
	if toCall <= ctx.BigBlind and ctx.Street == "PreFlop" then
		threshold -= 0.06 * (1 - self.Tightness)
	end
	if equity >= threshold then
		return { Type = "call" }
	end
	if ctx.CanRaise and commit < 0.25 and r < self.Bluff * 0.6 then
		return raiseTo(0.7 + rng:NextNumber() * 0.4)
	end
	return { Type = "fold" }
end

return BotBrain
