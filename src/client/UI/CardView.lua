--[[
	CardView
	A playing card drawn entirely with UI objects: face (rank/suit pips) and a
	cosmetic back (from ShopCatalog CardBack items). Supports flip animation,
	highlight (winning cards) and dimming.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cards = require(Shared.Cards)
local ShopCatalog = require(Shared.ShopCatalog)

local Theme = require(script.Parent.Theme)
local Util = require(script.Parent.Util)

local New, Tween = Util.New, Util.Tween

local CardView = {}
CardView.__index = CardView

CardView.FourColor = false

local shimmerCards = setmetatable({}, { __mode = "k" })

local function buildBack(parent: Instance, w: number, h: number, itemId: string?, z: number)
	local item = ShopCatalog.Get(itemId or "") or ShopCatalog.Get(ShopCatalog.Defaults.CardBack)
	local d = item.Data
	local back = New("Frame", {
		Name = "Back",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
		ZIndex = z,
		Parent = parent,
	})
	Util.Corner(math.floor(w * 0.1), back)
	Util.Gradient({ d.Color1, d.Color2 }, 125, back)
	Util.Stroke(Color3.fromRGB(255, 255, 255), math.max(2, w * 0.035), 0.05, back)
	-- inner border
	local inner = New("Frame", {
		Size = UDim2.new(1, -w * 0.16, 1, -w * 0.16),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z + 1,
		Parent = back,
	})
	Util.Corner(math.floor(w * 0.06), inner)
	Util.Stroke(d.Accent, math.max(1, w * 0.02), 0.25, inner)
	-- pattern grid
	local cols, rows = 3, 4
	for r = 1, rows do
		for c = 1, cols do
			Util.Label({
				Text = d.Pattern,
				Size = UDim2.fromScale(1 / cols, 1 / rows),
				Position = UDim2.fromScale((c - 1) / cols, (r - 1) / rows),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = d.PatternColor,
				TextTransparency = 0.55,
				TextSize = math.floor(w * 0.22),
				Font = Theme.Fonts.Black,
				Rotation = ((r + c) % 2 == 0) and 0 or 180,
				ZIndex = z + 1,
				Parent = inner,
			})
		end
	end
	-- centre emblem
	local emblem = New("Frame", {
		Size = UDim2.fromOffset(w * 0.5, w * 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = d.Color2,
		ZIndex = z + 2,
		Parent = back,
	})
	Util.Round(emblem)
	Util.Stroke(d.Accent, math.max(1.5, w * 0.03), 0, emblem)
	Util.Label({
		Text = d.Pattern,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = d.Accent,
		TextSize = math.floor(w * 0.3),
		Font = Theme.Fonts.Black,
		ZIndex = z + 3,
		Parent = emblem,
	})
	if d.Shimmer then
		local sheen = New("Frame", {
			Name = "Sheen",
			Size = UDim2.new(0.6, 0, 1.6, 0),
			Position = UDim2.new(-0.8, 0, -0.3, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.2,
			Rotation = 20,
			BorderSizePixel = 0,
			ZIndex = z + 4,
			Parent = back,
		})
		Util.Gradient(
			{ Color3.new(1, 1, 1), Color3.new(1, 1, 1) },
			0,
			sheen,
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
		)
		shimmerCards[sheen] = true
		task.spawn(function()
			while sheen.Parent do
				sheen.Position = UDim2.new(-0.8, 0, -0.3, 0)
				Tween(sheen, 1.1, { Position = UDim2.new(1.3, 0, -0.3, 0) }, Enum.EasingStyle.Sine)
				task.wait(2.6 + math.random() * 2)
			end
		end)
	end
	return back
end

local function buildFace(parent: Instance, w: number, h: number, z: number)
	local face = New("Frame", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z,
		Visible = false,
		Parent = parent,
	})
	Util.Corner(math.floor(w * 0.1), face)
	Util.Gradient({ Color3.fromRGB(255, 255, 255), Color3.fromRGB(232, 230, 222) }, 90, face)
	Util.Stroke(Color3.fromRGB(180, 180, 190), math.max(1, w * 0.02), 0.2, face)
	local rank = Util.Label({
		Name = "Rank",
		Size = UDim2.fromOffset(w * 0.42, h * 0.24),
		Position = UDim2.fromOffset(w * 0.06, h * 0.03),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.24),
		Font = Theme.Fonts.Card,
		ZIndex = z + 1,
		Parent = face,
	})
	local suitSmall = Util.Label({
		Name = "SuitSmall",
		Size = UDim2.fromOffset(w * 0.42, h * 0.18),
		Position = UDim2.fromOffset(w * 0.06, h * 0.25),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.17),
		Font = Theme.Fonts.Card,
		ZIndex = z + 1,
		Parent = face,
	})
	local center = Util.Label({
		Name = "Center",
		Size = UDim2.fromScale(1, 0.6),
		Position = UDim2.fromScale(0.08, 0.36),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.48),
		Font = Theme.Fonts.Card,
		ZIndex = z + 1,
		Parent = face,
	})
	local corner = Util.Label({
		Name = "Corner",
		Size = UDim2.fromOffset(w * 0.42, h * 0.2),
		Position = UDim2.new(1, -w * 0.46, 1, -h * 0.22),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.18),
		Font = Theme.Fonts.Card,
		Rotation = 180,
		ZIndex = z + 1,
		Parent = face,
	})
	return face, rank, suitSmall, center, corner
end

--[[
	CardView.new(parent, size: Vector2, { ZIndex, Back, Position, AnchorPoint })
]]
function CardView.new(parent: Instance, size: Vector2, opts)
	opts = opts or {}
	local self = setmetatable({}, CardView)
	local z = opts.ZIndex or 5
	self.Size = size
	self.ZIndex = z
	self.Frame = New("Frame", {
		Name = "Card",
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Rotation = opts.Rotation or 0,
		ZIndex = z,
		Parent = parent,
	})
	-- drop shadow
	self.Shadow = New("Frame", {
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(3, 5),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		ZIndex = z,
		Parent = self.Frame,
	})
	Util.Corner(math.floor(size.X * 0.1), self.Shadow)
	self.Inner = New("Frame", {
		Name = "Inner",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z + 1,
		Parent = self.Frame,
	})
	self.Face, self.RankLabel, self.SuitLabel, self.CenterLabel, self.CornerLabel = buildFace(self.Inner, size.X, size.Y, z + 1)
	self.BackId = opts.Back
	self.Back = buildBack(self.Inner, size.X, size.Y, opts.Back, z + 1)
	self.Glow = Util.Stroke(Theme.Colors.Gold, 0, 0, self.Inner)
	self.Glow.Thickness = 0
	self.DimOverlay = New("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = z + 8,
		Parent = self.Inner,
	})
	Util.Corner(math.floor(size.X * 0.1), self.DimOverlay)
	self.CardId = nil
	self.FaceUp = false
	return self
end

function CardView:SetBack(itemId: string?)
	if itemId == self.BackId then
		return
	end
	self.BackId = itemId
	local visible = self.Back.Visible
	self.Back:Destroy()
	self.Back = buildBack(self.Inner, self.Size.X, self.Size.Y, itemId, self.ZIndex + 1)
	self.Back.Visible = visible
end

function CardView:SetCard(id: number?)
	self.CardId = id
	if id == nil then
		return
	end
	local rank, suit = Cards.Rank(id), Cards.Suit(id)
	local palette = CardView.FourColor and Theme.SuitColors.Four or Theme.SuitColors.Two
	local color = palette[suit]
	local r = Cards.RankChars[rank]
	local s = Cards.SuitChars[suit]
	self.RankLabel.Text = r
	self.SuitLabel.Text = s
	self.CornerLabel.Text = r .. s
	if rank >= 11 and rank <= 13 then
		-- Face cards show their rank letter: chess-piece glyphs such as the
		-- knight are missing from Roblox fonts and render as a crossed-out box.
		self.CenterLabel.Text = r
	else
		self.CenterLabel.Text = s
	end
	for _, l in { self.RankLabel, self.SuitLabel, self.CenterLabel, self.CornerLabel } do
		l.TextColor3 = color
	end
	self.RankLabel.TextSize = math.floor(self.Size.Y * (r == "10" and 0.2 or 0.24))
end

function CardView:ShowFace()
	self.FaceUp = true
	self.Face.Visible = true
	self.Back.Visible = false
end

function CardView:ShowBack()
	self.FaceUp = false
	self.Face.Visible = false
	self.Back.Visible = true
end

function CardView:Flip(toFace: boolean, duration: number?)
	duration = duration or 0.32
	if toFace == self.FaceUp then
		return
	end
	local half = duration / 2
	Tween(self.Inner, half, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Tween(self.Shadow, half, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(half, function()
		if toFace then
			self:ShowFace()
		else
			self:ShowBack()
		end
		Tween(self.Inner, half, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		Tween(self.Shadow, half, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
	end)
end

function CardView:SetHighlight(on: boolean)
	Tween(self.Glow, 0.2, { Thickness = on and 4 or 0 })
	Tween(self.Inner, 0.25, { Position = on and UDim2.new(0.5, 0, 0.5, -12) or UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
end

function CardView:SetDim(on: boolean)
	Tween(self.DimOverlay, 0.25, { BackgroundTransparency = on and 0.45 or 1 })
end

function CardView:Destroy()
	self.Frame:Destroy()
end

return CardView
