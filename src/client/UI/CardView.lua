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
	-- soft gloss so the back reads as lacquered card stock
	local backGloss = New("Frame", {
		Name = "Gloss",
		Size = UDim2.fromScale(1, 0.55),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = z + 3,
		Parent = back,
	})
	Util.Gradient(
		{ Color3.new(1, 1, 1), Color3.new(1, 1, 1) },
		90,
		backGloss,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(1, 1) })
	)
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

local WHITE = Color3.new(1, 1, 1)

-- One corner index: rank stacked over a small suit pip.
local function buildIndex(face: Instance, w: number, h: number, z: number, bottom: boolean)
	local holder = New("Frame", {
		Name = bottom and "IndexBR" or "IndexTL",
		Size = UDim2.fromOffset(w * 0.22, h * 0.3),
		Position = bottom and UDim2.new(1, -w * 0.03, 1, -h * 0.02) or UDim2.fromOffset(w * 0.03, h * 0.02),
		AnchorPoint = bottom and Vector2.new(1, 1) or Vector2.zero,
		BackgroundTransparency = 1,
		Rotation = bottom and 180 or 0,
		ZIndex = z,
		Parent = face,
	})
	local rank = Util.Label({
		Name = "Rank",
		Size = UDim2.fromScale(1, 0.6),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.2),
		Font = Theme.Fonts.Card,
		ZIndex = z,
		Parent = holder,
	})
	local suit = Util.Label({
		Name = "Suit",
		Size = UDim2.fromScale(1, 0.4),
		Position = UDim2.fromScale(0, 0.56),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.135),
		Font = Theme.Fonts.Card,
		ZIndex = z,
		Parent = holder,
	})
	return holder, rank, suit
end

local function buildFace(parent: Instance, w: number, h: number, z: number)
	local parts = {}
	local radius = math.floor(w * 0.1)
	local face = New("Frame", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		ClipsDescendants = true,
		ZIndex = z,
		Visible = false,
		Parent = parent,
	})
	Util.Corner(radius, face)
	Util.Gradient({ Color3.fromRGB(255, 254, 250), Color3.fromRGB(236, 231, 219) }, 90, face)
	Util.Stroke(Color3.fromRGB(196, 190, 178), math.max(1, w * 0.012), 0, face)
	parts.Face = face

	-- faint inner keyline that frames the whole face
	local keyline = New("Frame", {
		Name = "Keyline",
		Size = UDim2.new(1, -math.max(4, w * 0.05), 1, -math.max(4, w * 0.05)),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z + 1,
		Parent = face,
	})
	Util.Corner(math.max(2, radius - 3), keyline)
	parts.KeyStroke = Util.Stroke(Color3.new(0, 0, 0), 1, 0.85, keyline)

	-- centre area between the two indices
	local area = New("Frame", {
		Name = "Area",
		Size = UDim2.fromOffset(w * 0.52, h * 0.64),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z + 1,
		Parent = face,
	})
	parts.Area = area

	-- ace medallion: soft tinted disc + ring behind the big pip
	local ring = New("Frame", {
		Name = "AceRing",
		Size = UDim2.fromOffset(w * 0.62, w * 0.62),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0.9,
		Visible = false,
		ZIndex = z + 1,
		Parent = area,
	})
	Util.Round(ring)
	parts.RingStroke = Util.Stroke(Color3.new(0, 0, 0), math.max(1, w * 0.018), 0.55, ring)
	parts.Ring = ring

	local pip = Util.Label({
		Name = "Pip",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, -0.02),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.42),
		Font = Theme.Fonts.Card,
		ZIndex = z + 3,
		Parent = area,
	})
	parts.Pip = pip

	-- court panel for J / Q / K: tinted frame, big letter, pips above and below
	local court = New("Frame", {
		Name = "Court",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		Visible = false,
		ZIndex = z + 1,
		Parent = area,
	})
	Util.Corner(math.max(3, math.floor(w * 0.05)), court)
	parts.CourtGrad = Util.Gradient({ WHITE, WHITE }, 90, court)
	parts.CourtStroke = Util.Stroke(Color3.new(0, 0, 0), math.max(1, w * 0.018), 0.35, court)
	local courtInner = New("Frame", {
		Size = UDim2.new(1, -math.max(4, w * 0.06), 1, -math.max(4, w * 0.06)),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z + 2,
		Parent = court,
	})
	Util.Corner(math.max(2, math.floor(w * 0.035)), courtInner)
	parts.CourtInnerStroke = Util.Stroke(Color3.new(0, 0, 0), 1, 0.6, courtInner)
	parts.CourtLetter = Util.Label({
		Name = "Letter",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.36),
		Font = Theme.Fonts.Black,
		ZIndex = z + 3,
		Parent = court,
	})
	parts.CourtTop = Util.Label({
		Name = "PipTop",
		Size = UDim2.fromScale(1, 0.24),
		Position = UDim2.fromScale(0, 0.02),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.1),
		Font = Theme.Fonts.Card,
		ZIndex = z + 3,
		Parent = court,
	})
	parts.CourtBottom = Util.Label({
		Name = "PipBottom",
		Size = UDim2.fromScale(1, 0.24),
		Position = UDim2.fromScale(0, 0.74),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(h * 0.1),
		Font = Theme.Fonts.Card,
		Rotation = 180,
		ZIndex = z + 3,
		Parent = court,
	})
	parts.Court = court

	local _, rankTL, suitTL = buildIndex(face, w, h, z + 4, false)
	local idxBR, rankBR, suitBR = buildIndex(face, w, h, z + 4, true)
	-- tiny cards (seat hole cards) keep one clean index and a plain court letter
	local tiny = w < 70
	idxBR.Visible = not tiny
	if tiny then
		area.Size = UDim2.fromOffset(w * 0.7, h * 0.6)
		area.Position = UDim2.fromScale(0.55, 0.58)
		court.BackgroundTransparency = 1
		parts.CourtStroke.Enabled = false
		parts.CourtInnerStroke.Enabled = false
		parts.CourtTop.Visible = false
		parts.CourtBottom.Visible = false
		parts.CourtLetter.TextSize = math.floor(h * 0.42)
		ring.Size = UDim2.fromOffset(w * 0.56, w * 0.56)
	end
	parts.Indices = { rankTL, suitTL, rankBR, suitBR }
	parts.Ranks = { rankTL, rankBR }
	parts.Suits = { suitTL, suitBR }

	-- glossy sheen across the top half
	local gloss = New("Frame", {
		Name = "Gloss",
		Size = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = face,
	})
	Util.Gradient(
		{ WHITE, WHITE },
		90,
		gloss,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	)
	return face, parts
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
		Position = UDim2.fromOffset(math.max(1, size.X * 0.02), math.max(2, size.X * 0.04)),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6,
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
	self.Face, self.Parts = buildFace(self.Inner, size.X, size.Y, z + 1)
	self.BackId = opts.Back
	self.Back = buildBack(self.Inner, size.X, size.Y, opts.Back, z + 1)
	Util.Corner(math.floor(size.X * 0.1), self.Inner)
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
	local p = self.Parts
	local h = self.Size.Y
	for _, l in p.Ranks do
		l.Text = r
		l.TextSize = math.floor(h * (r == "10" and 0.17 or 0.2))
	end
	for _, l in p.Suits do
		l.Text = s
	end
	for _, l in p.Indices do
		l.TextColor3 = color
	end
	local isCourt = rank >= 11 and rank <= 13
	local isAce = rank == 14
	p.Court.Visible = isCourt
	p.Pip.Visible = not isCourt
	p.Ring.Visible = isAce
	p.KeyStroke.Color = color
	if isCourt then
		-- Face cards show their rank letter: chess-piece glyphs such as the
		-- knight are missing from Roblox fonts and render as a crossed-out box.
		p.CourtLetter.Text = r
		p.CourtLetter.TextColor3 = color
		p.CourtTop.Text = s
		p.CourtBottom.Text = s
		p.CourtTop.TextColor3 = color
		p.CourtBottom.TextColor3 = color
		p.CourtGrad.Color = ColorSequence.new(WHITE:Lerp(color, 0.07), WHITE:Lerp(color, 0.2))
		p.CourtStroke.Color = color
		p.CourtInnerStroke.Color = color
	else
		p.Pip.Text = s
		p.Pip.TextColor3 = color
		p.Pip.TextSize = math.floor(h * (isAce and 0.4 or 0.44))
		if isAce then
			p.Ring.BackgroundColor3 = color
			p.RingStroke.Color = color
		end
	end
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
