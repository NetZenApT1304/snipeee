--[[
	ChipView
	Casino chip drawn with UI (edge stripes, inset ring, centre inlay),
	styled by a ChipSet cosmetic. Also builds "bet stacks": a few stacked
	chips with an amount label.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopCatalog = require(Shared.ShopCatalog)
local Format = require(Shared.Format)

local Theme = require(script.Parent.Theme)
local Util = require(script.Parent.Util)

local New = Util.New

local ChipView = {}

function ChipView.Chip(parent: Instance?, size: number, chipSetId: string?, z: number?)
	local item = ShopCatalog.Get(chipSetId or "") or ShopCatalog.Get(ShopCatalog.Defaults.ChipSet)
	local d = item.Data
	z = z or 5
	local chip = New("Frame", {
		Name = "Chip",
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = d.Main,
		ZIndex = z,
		Parent = parent,
	})
	Util.Round(chip)
	Util.Stroke(Util.Shade(d.Main, -0.45), math.max(1, size * 0.06), 0, chip)
	-- edge stripes at 8 positions
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local stripe = New("Frame", {
			Size = UDim2.fromOffset(size * 0.14, size * 0.24),
			Position = UDim2.fromScale(0.5 + math.sin(a) * 0.4, 0.5 - math.cos(a) * 0.4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = i * 45,
			BackgroundColor3 = d.Stripe,
			BorderSizePixel = 0,
			ZIndex = z + 1,
			Parent = chip,
		})
		Util.Corner(2, stripe)
	end
	local inlay = New("Frame", {
		Size = UDim2.fromScale(0.56, 0.56),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = d.Center,
		ZIndex = z + 2,
		Parent = chip,
	})
	Util.Round(inlay)
	Util.Stroke(d.Stripe, math.max(1, size * 0.05), 0.2, inlay)
	if d.Glow then
		local glow = Util.Stroke(d.Stripe, math.max(1, size * 0.08), 0.4, chip)
		glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	-- top highlight for a bit of depth
	local hl = New("Frame", {
		Size = UDim2.fromScale(0.9, 0.9),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.82,
		ZIndex = z + 3,
		Parent = chip,
	})
	Util.Round(hl)
	Util.Gradient(
		{ Color3.new(1, 1, 1), Color3.new(1, 1, 1) },
		90,
		hl,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) })
	)
	return chip
end

-- A small stack of chips with the bet amount beside it.
function ChipView.BetStack(parent: Instance, chipSetId: string?, amount: number, z: number?)
	z = z or 20
	local holder = New("Frame", {
		Name = "BetStack",
		Size = UDim2.fromOffset(120, 34),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z,
		Parent = parent,
	})
	local count = math.clamp(math.floor(math.log10(math.max(1, amount))) , 1, 4)
	local chipsFrame = New("Frame", {
		Name = "Chips",
		Size = UDim2.fromOffset(30, 34),
		BackgroundTransparency = 1,
		ZIndex = z,
		Parent = holder,
	})
	for i = 1, count do
		local c = ChipView.Chip(chipsFrame, 26, chipSetId, z + i * 5)
		c.Position = UDim2.new(0.5, 0, 1, -13 - (i - 1) * 4)
	end
	local pill = Util.Label({
		Name = "Amount",
		Text = Format.Short(amount),
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(0, 32, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 0.2,
		BackgroundColor3 = Color3.fromRGB(8, 10, 16),
		TextSize = 15,
		Font = Theme.Fonts.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = z + 30,
		Parent = holder,
	})
	Util.Round(pill)
	New("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = pill })
	return holder, pill
end

return ChipView
