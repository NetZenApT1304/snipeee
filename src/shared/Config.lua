--[[
	Config
	Central tuning for the whole game. Everything balance-related lives here so
	the economy, blinds and progression can be tweaked without touching logic.
]]

local Config = {}

Config.GameName = "ACES HIGH"
Config.GameSubtitle = "POKER CLUB"

-- ===================================================================
-- Currency
-- ===================================================================
Config.CurrencyName = "Chips"
Config.CurrencyIcon = "◆"
Config.StartingChips = 5000

-- Free chips for players who go broke, so nobody is ever locked out.
Config.Bailout = {
	Threshold = 250, -- wallet must be below this (and not seated at a table)
	Amount = 1500,
	Cooldown = 60 * 60, -- seconds between bailouts
}

-- 7-day login streak. Missing a day resets the streak.
Config.DailyRewards = { 500, 750, 1000, 1500, 2000, 3000, 6000 }

-- Robux bundles (Developer Products). Put real product ids from the Creator
-- Dashboard here; bundles with ProductId = 0 are shown as "unavailable".
Config.ChipBundles = {
	{ ProductId = 0, Chips = 10000, Name = "Pocket Change", Robux = 49, Bonus = nil },
	{ ProductId = 0, Chips = 30000, Name = "Short Stack", Robux = 129, Bonus = "+15%" },
	{ ProductId = 0, Chips = 75000, Name = "Big Stack", Robux = 299, Bonus = "+25%" },
	{ ProductId = 0, Chips = 200000, Name = "Whale Vault", Robux = 699, Bonus = "+45%" },
}

-- ===================================================================
-- Table / turn rules
-- ===================================================================
Config.MaxSeats = 6
Config.TurnTime = 20 -- seconds a human has to act
Config.TimeoutsBeforeSitOut = 2 -- consecutive timeouts before auto sit-out (casual)
Config.SitOutKickTime = 90 -- seconds a busted/sitting-out human may idle before being stood up
Config.BetweenHandsDelay = 4.5
Config.ShowdownDelay = 5

-- ===================================================================
-- Casual stakes (cash games)
-- ===================================================================
Config.CasualStakes = {
	{
		Id = "alley",
		Name = "Back Alley",
		Description = "Low risk tables for learning the ropes.",
		SmallBlind = 5,
		BigBlind = 10,
		MinBuyIn = 200,
		MaxBuyIn = 1000,
		UnlockLevel = 1,
		Color = Color3.fromRGB(86, 180, 120),
		Icon = "♣",
	},
	{
		Id = "riverboat",
		Name = "Riverboat",
		Description = "A friendly game on the old paddle steamer.",
		SmallBlind = 25,
		BigBlind = 50,
		MinBuyIn = 1000,
		MaxBuyIn = 5000,
		UnlockLevel = 1,
		Color = Color3.fromRGB(80, 150, 230),
		Icon = "♦",
	},
	{
		Id = "downtown",
		Name = "Downtown Club",
		Description = "Smoky rooms and serious regulars.",
		SmallBlind = 100,
		BigBlind = 200,
		MinBuyIn = 4000,
		MaxBuyIn = 20000,
		UnlockLevel = 5,
		Color = Color3.fromRGB(170, 110, 240),
		Icon = "♥",
	},
	{
		Id = "highroller",
		Name = "High Roller Lounge",
		Description = "Velvet ropes. Big pots. Bigger egos.",
		SmallBlind = 500,
		BigBlind = 1000,
		MinBuyIn = 20000,
		MaxBuyIn = 100000,
		UnlockLevel = 10,
		Color = Color3.fromRGB(240, 170, 60),
		Icon = "♠",
	},
	{
		Id = "vault",
		Name = "The Royal Vault",
		Description = "Invitation only. Legends are made here.",
		SmallBlind = 2500,
		BigBlind = 5000,
		MinBuyIn = 100000,
		MaxBuyIn = 500000,
		UnlockLevel = 20,
		Color = Color3.fromRGB(235, 70, 90),
		Icon = "♛",
	},
}

-- Casual tables are topped up with bots so a game is always running.
Config.CasualTargetOccupancy = 4

-- ===================================================================
-- Competitive (ranked sit & go)
-- ===================================================================
Config.Competitive = {
	EntryFee = 1000,
	StartingStack = 1500,
	Seats = 6,
	TurnTime = 15,
	QueueFillTime = 15, -- seconds before empty seats are filled with ranked bots
	LevelDuration = 75, -- seconds per blind level
	BlindLevels = {
		{ 10, 20 },
		{ 15, 30 },
		{ 25, 50 },
		{ 40, 80 },
		{ 60, 120 },
		{ 100, 200 },
		{ 150, 300 },
		{ 200, 400 },
		{ 300, 600 },
		{ 500, 1000 },
		{ 750, 1500 },
		{ 1000, 2000 },
		{ 1500, 3000 },
	},
	-- Payout multipliers of the entry fee by finishing place.
	Payouts = { 3.0, 1.8, 1.2 },
	-- Base RP change by finishing place (6 players).
	RatingByPlace = { 45, 28, 12, -8, -18, -28 },
}

-- ===================================================================
-- Progression
-- ===================================================================
Config.XP = {
	PerHandPlayed = 4,
	PerHandWon = 12,
	PerShowdownWon = 8,
	PerTournament = 40,
	TournamentWin = 120,
}

function Config.XPForLevel(level: number): number
	return 150 + (level - 1) * 75
end

function Config.LevelUpReward(level: number): number
	return 200 + level * 100
end

return Config
