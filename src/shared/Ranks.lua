--[[
	Ranks
	Competitive rating (RP) -> tier/division. Each tier spans 300 RP split into
	three divisions of 100 RP. Legend is open-ended.
]]

local Ranks = {}

Ranks.Tiers = {
	{ Name = "Bronze", Min = 0, Color = Color3.fromRGB(205, 127, 70), Color2 = Color3.fromRGB(120, 66, 30), Icon = "◈" },
	{ Name = "Silver", Min = 300, Color = Color3.fromRGB(200, 210, 225), Color2 = Color3.fromRGB(110, 120, 140), Icon = "◈" },
	{ Name = "Gold", Min = 600, Color = Color3.fromRGB(255, 205, 70), Color2 = Color3.fromRGB(170, 110, 20), Icon = "✦" },
	{ Name = "Platinum", Min = 900, Color = Color3.fromRGB(90, 230, 210), Color2 = Color3.fromRGB(30, 120, 130), Icon = "✦" },
	{ Name = "Diamond", Min = 1200, Color = Color3.fromRGB(120, 170, 255), Color2 = Color3.fromRGB(60, 60, 200), Icon = "♦" },
	{ Name = "Master", Min = 1500, Color = Color3.fromRGB(200, 110, 255), Color2 = Color3.fromRGB(100, 30, 160), Icon = "♛" },
	{ Name = "Legend", Min = 1800, Color = Color3.fromRGB(255, 90, 90), Color2 = Color3.fromRGB(255, 200, 60), Icon = "♛" },
}

local DIVISIONS = { "III", "II", "I" }

export type RankInfo = {
	TierIndex: number,
	Tier: string,
	Division: string?,
	Display: string,
	Color: Color3,
	Color2: Color3,
	Icon: string,
	Progress: number, -- 0..1 toward next division
	FloorRP: number,
	NextRP: number?,
}

function Ranks.Get(rating: number): RankInfo
	rating = math.max(0, math.floor(rating or 0))
	local tierIndex = 1
	for i, tier in Ranks.Tiers do
		if rating >= tier.Min then
			tierIndex = i
		end
	end
	local tier = Ranks.Tiers[tierIndex]
	local info: any = {
		TierIndex = tierIndex,
		Tier = tier.Name,
		Color = tier.Color,
		Color2 = tier.Color2,
		Icon = tier.Icon,
	}
	if tierIndex == #Ranks.Tiers then
		info.Division = nil
		info.Display = tier.Name
		info.FloorRP = tier.Min
		info.NextRP = nil
		info.Progress = 1
	else
		local into = rating - tier.Min
		local div = math.clamp(into // 100 + 1, 1, 3)
		info.Division = DIVISIONS[div]
		info.Display = tier.Name .. " " .. DIVISIONS[div]
		info.FloorRP = tier.Min + (div - 1) * 100
		info.NextRP = info.FloorRP + 100
		info.Progress = math.clamp((rating - info.FloorRP) / 100, 0, 1)
	end
	return info
end

-- RP change for a finishing place. Higher tiers gain less and lose more.
function Ranks.RatingDelta(rating: number, place: number, basePerPlace: { number }): number
	local base = basePerPlace[place] or basePerPlace[#basePerPlace]
	local tierIndex = Ranks.Get(rating).TierIndex
	if base >= 0 then
		return math.max(1, math.floor(base * (1 - (tierIndex - 1) * 0.06) + 0.5))
	else
		local mult = 1 + (tierIndex - 1) * 0.12
		if tierIndex == 1 then
			mult = 0.5 -- Bronze loss protection
		end
		return -math.max(1, math.floor(-base * mult + 0.5))
	end
end

return Ranks
