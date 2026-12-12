--[[
	Table
	The poker table itself.

	Layout (1600x900 canvas)
		- Felt (your equipped felt cosmetic) with community cards and pot
		- 6 seats; the local player is always rotated to the bottom centre
		- Each seat: avatar + cosmetic frame, name/title/rank, stack,
		  action badge, turn timer, hole cards (their own card back cosmetic)
		- Bet stacks (each player's chip set), dealer / blind buttons
		- Action bar: fold / check-call / raise with slider, pot presets,
		  manual amount entry, keyboard shortcuts (F / C / R) and pre-actions
		- Hand log, emote picker, hand strength helper, winner banners,
		  win effects, rebuy / sit-in panels, ranked blind-level HUD
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ShopCatalog = require(Shared.ShopCatalog)
local HandEvaluator = require(Shared.HandEvaluator)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local CardView = require(UI.CardView)
local ChipView = require(UI.ChipView)
local AvatarView = require(UI.AvatarView)
local Effects = require(UI.Effects)
local Sound = require(UI.Sound)

local ScreenBase = require(script.Parent.ScreenBase)
local Previews = require(script.Parent.Previews)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local TableScreen = {}

local CENTER = Vector2.new(800, 410)
local SLOTS = {
	Vector2.new(800, 800), -- you
	Vector2.new(285, 612),
	Vector2.new(262, 250),
	Vector2.new(800, 108),
	Vector2.new(1338, 250),
	Vector2.new(1315, 612),
}
-- where opponents' hole cards sit relative to their seat
local CARD_OFFSET = {
	Vector2.new(0, -160),
	Vector2.new(0, -94), -- above the panel
	Vector2.new(0, 88), -- below
	Vector2.new(178, 0), -- beside the top seat, clear of its bet and the pot
	Vector2.new(0, 88),
	Vector2.new(0, -94),
}
local MY_CARDS = Vector2.new(800, 636)
local COMMUNITY_SIZE = Vector2.new(92, 128)
local MY_CARD_SIZE = Vector2.new(112, 156)
local OPP_CARD_SIZE = Vector2.new(56, 78)

local ACTION_COLORS = {
	Fold = Colors.TextMuted,
	Check = Colors.Blue,
	Call = Colors.Green,
	Bet = Colors.Orange,
	Raise = Colors.Orange,
	["All In"] = Colors.Red,
	["Small Blind"] = Colors.Purple,
	["Big Blind"] = Colors.Purple,
	Left = Colors.TextMuted,
}

local function v2u(v: Vector2)
	return UDim2.fromOffset(v.X, v.Y)
end

local function betPosition(slot: number): Vector2
	if slot == 1 then
		return Vector2.new(800, 512)
	end
	local s = SLOTS[slot]
	return s:Lerp(CENTER, 0.43)
end

local function buttonPosition(slot: number): Vector2
	local s = SLOTS[slot]
	local dir = (CENTER - s).Unit
	local perp = Vector2.new(-dir.Y, dir.X)
	if slot == 1 then
		return Vector2.new(985, 724)
	end
	return s + dir * 78 + perp * 120
end

function TableScreen.new(ctx)
	local screen = ScreenBase.new(ctx, "Table", true)
	local frame = screen.Frame
	local State = ctx.State
	local localPlayer = Players.LocalPlayer

	local current = nil -- last snapshot
	local seatViews = {} -- server index -> view
	local betViews = {} -- server index -> {Holder, Pill, Amount}
	local myCards = {}
	local community = {}
	local winnersShown = false
	local preAction = nil -- "checkfold" | "check" | "callany"
	local lastTurnDeadline = nil
	local lastTickSecond = -1

	local function slotOf(index: number): number
		local you = current and current.You
		if not you then
			return index
		end
		return ((index - you) % 6) + 1
	end

	-- =============================================================== Felt
	local feltHolder = New("Frame", { Name = "Felt", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = frame })
	local feltItemId = nil
	local feltCenterText
	local function buildFelt(itemId)
		if feltItemId == itemId then
			return
		end
		feltItemId = itemId
		Util.Clear(feltHolder)
		local item = ShopCatalog.Get(itemId or "") or ShopCatalog.Get(ShopCatalog.Defaults.Felt)
		local rail, felt = Previews.Felt(feltHolder, Vector2.new(1240, 640), item, 2)
		rail.Position = UDim2.fromOffset(800, 420)
		-- table shadow
		local shadow = New("Frame", {
			Size = UDim2.fromOffset(1260, 660), Position = UDim2.fromOffset(806, 440), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 1, Parent = feltHolder,
		})
		Util.Round(shadow)
		-- lighting: a soft pool of light in the middle and darker edges (vignette)
		local spot = New("Frame", {
			Size = UDim2.fromScale(0.62, 0.58), Position = UDim2.fromScale(0.5, 0.48), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.94, ZIndex = 3, Parent = felt,
		})
		Util.Round(spot)
		for _, rot in { 90, 0 } do
			local edge = rot == 90 and 0.22 or 0.14
			local veil = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 3, Parent = felt })
			Util.Round(veil)
			Util.Gradient({ Color3.new(0, 0, 0), Color3.new(0, 0, 0) }, rot, veil, NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(edge, 1),
				NumberSequenceKeypoint.new(1 - edge, 1),
				NumberSequenceKeypoint.new(1, 0.45),
			}))
		end
		feltCenterText = Util.Label({
			Text = Config.GameName, Size = UDim2.fromOffset(600, 50), Position = UDim2.fromScale(0.5, 0.68), AnchorPoint = Vector2.new(0.5, 0.5),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 40, Font = Fonts.Black, TextColor3 = Color3.new(1, 1, 1),
			TextTransparency = 0.82, ZIndex = 4, Parent = felt,
		})
	end

	-- =============================================================== Layers
	local tableLayer = New("Frame", { Name = "TableLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = frame })
	local seatLayer = New("Frame", { Name = "Seats", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = frame })
	local hudLayer = New("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 60, Parent = frame })
	local fx = ctx.Layers.Effects

	-- community card slot outlines (drawn once, under the cards)
	for i = 1, 5 do
		local slotFrame = New("Frame", {
			Size = UDim2.fromOffset(COMMUNITY_SIZE.X + 6, COMMUNITY_SIZE.Y + 6),
			Position = UDim2.fromOffset(CENTER.X + (i - 3) * 104, CENTER.Y),
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.82, ZIndex = 12, Parent = tableLayer,
		})
		Util.Corner(10, slotFrame)
		Util.Stroke(Color3.new(1, 1, 1), 1.5, 0.82, slotFrame)
	end

	-- =============================================================== Pot
	local potPill = New("Frame", {
		Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(CENTER.X, 300),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(8, 10, 16), BackgroundTransparency = 0.25,
		Visible = false, ZIndex = 30, Parent = tableLayer,
	})
	Util.Round(potPill)
	Util.Stroke(Colors.Gold, 1.5, 0.4, potPill)
	New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 16), Parent = potPill })
	Util.List(Enum.FillDirection.Horizontal, 8, potPill, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local potChip = ChipView.Chip(potPill, 26, nil, 31)
	potChip.LayoutOrder = 1
	local potLabel = Util.Label({ Text = "POT 0", Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, TextSize = 20, Font = Fonts.Black, LayoutOrder = 2, ZIndex = 32, Parent = potPill })
	local sidePots = Util.Label({
		Text = "", Size = UDim2.fromOffset(600, 22), Position = UDim2.fromOffset(CENTER.X, 330), AnchorPoint = Vector2.new(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.GoldLight, ZIndex = 30, Parent = tableLayer,
	})

	-- community card views
	for i = 1, 5 do
		local cv = CardView.new(tableLayer, COMMUNITY_SIZE, {
			Position = UDim2.fromOffset(CENTER.X + (i - 3) * 104, CENTER.Y),
			ZIndex = 25,
		})
		cv.Frame.Visible = false
		community[i] = cv
	end

	-- dealer / blind buttons
	local function discButton(text, color, size)
		local b = New("Frame", {
			Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color, Visible = false, ZIndex = 35, Parent = tableLayer,
		})
		Util.Round(b)
		Util.Stroke(Color3.fromRGB(40, 40, 40), 2, 0.2, b)
		Util.Gradient({ Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200) }, 90, b)
		Util.Label({ Text = text, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = math.floor(size * 0.5), Font = Fonts.Black, TextColor3 = Color3.fromRGB(30, 30, 30), ZIndex = 36, Parent = b })
		return b
	end
	local dealerBtn = discButton("D", Color3.fromRGB(250, 250, 250), 36)

	-- banner in the middle of the table
	local banner = New("Frame", {
		Size = UDim2.fromOffset(760, 70), Position = UDim2.fromOffset(CENTER.X, 520), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(10, 10, 16), BackgroundTransparency = 0.15, Visible = false, ZIndex = 70, Parent = hudLayer,
	})
	Util.Round(banner)
	local bannerStroke = Util.Stroke(Colors.Gold, 2, 0.1, banner)
	local bannerText = Util.Label({
		Text = "", Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(15, 0), TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 24, Font = Fonts.Black, RichText = true, TextWrapped = true, ZIndex = 71, Parent = banner,
	})
	local bannerScale = New("UIScale", { Parent = banner })
	local bannerToken = 0
	local function showBanner(text, color, duration)
		bannerToken += 1
		local token = bannerToken
		bannerText.Text = text
		bannerStroke.Color = color or Colors.Gold
		banner.Visible = true
		bannerScale.Scale = 0.6
		Tween(bannerScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(duration or 3, function()
			if token == bannerToken then
				Tween(bannerScale, 0.2, { Scale = 0.8 })
				task.wait(0.2)
				if token == bannerToken then
					banner.Visible = false
				end
			end
		end)
	end

	local waitingLabel = Util.Label({
		Text = "Waiting for players...", Size = UDim2.fromOffset(600, 40), Position = UDim2.fromOffset(CENTER.X, CENTER.Y), AnchorPoint = Vector2.new(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center, TextSize = 26, Font = Fonts.Black, TextColor3 = Colors.TextDim, Visible = false, ZIndex = 30, Parent = tableLayer,
	})

	-- =============================================================== Seat views
	local function createSeatView(index)
		local view = { Index = index, Cards = {}, LastHole = 0, LastAction = nil, LastBet = 0, LastStack = nil }
		local root = New("Frame", { Name = "Seat" .. index, Size = UDim2.fromOffset(250, 92), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 20, Parent = seatLayer })
		view.Root = root
		local panel = New("Frame", {
			Name = "Panel", Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 6), BackgroundColor3 = Color3.fromRGB(14, 16, 26),
			BackgroundTransparency = 0.08, ZIndex = 21, Parent = root,
		})
		Util.Corner(18, panel)
		Util.Gradient({ Color3.fromRGB(40, 44, 64), Color3.fromRGB(16, 18, 28) }, 90, panel)
		view.Panel = panel
		view.Stroke = Util.Stroke(Colors.Stroke, 2, 0.2, panel)
		view.Avatar = AvatarView.new(root, 84, { Position = UDim2.fromOffset(-18, 4), ZIndex = 24 })
		-- dark veils used to grey out folded / sitting-out players
		view.PanelVeil = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 7, 12), BackgroundTransparency = 1, ZIndex = 26, Parent = panel })
		Util.Corner(18, view.PanelVeil)
		view.AvatarVeil = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 7, 12), BackgroundTransparency = 1, ZIndex = 29, Parent = view.Avatar.Instance })
		Util.Round(view.AvatarVeil)
		view.Name = Util.Label({ Text = "", Size = UDim2.fromOffset(160, 22), Position = UDim2.fromOffset(78, 12), TextSize = 17, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 23, Parent = panel })
		view.Title = Util.Label({ Text = "", Size = UDim2.fromOffset(160, 14), Position = UDim2.fromOffset(78, 32), TextSize = 12, Font = Fonts.Bold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 23, Parent = panel })
		view.Stack = Util.Label({ Text = "", Size = UDim2.fromOffset(160, 24), Position = UDim2.fromOffset(78, 46), TextSize = 20, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 23, Parent = panel })
		-- timer
		local timerBack = New("Frame", { Size = UDim2.new(1, -96, 0, 5), Position = UDim2.new(0, 78, 1, -9), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.4, Visible = false, ZIndex = 23, Parent = panel })
		Util.Round(timerBack)
		view.TimerBack = timerBack
		view.TimerFill = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Colors.Green, BorderSizePixel = 0, ZIndex = 24, Parent = timerBack })
		Util.Round(view.TimerFill)
		-- action badge
		local badge = Util.Label({
			Text = "", Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(0.5, 30, 0, 0), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0, BackgroundColor3 = Colors.Blue, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Font = Fonts.Black, Visible = false, ZIndex = 27, Parent = root,
		})
		Util.Round(badge)
		New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = badge })
		view.Badge = badge
		view.BadgeScale = New("UIScale", { Parent = badge })
		-- hand description (showdown)
		local desc = Util.Label({
			Text = "", Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(0.5, 30, 1, 6), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.1, BackgroundColor3 = Color3.fromRGB(10, 10, 16), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black,
			TextColor3 = Colors.GoldLight, Visible = false, ZIndex = 27, Parent = root,
		})
		Util.Round(desc)
		New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = desc })
		view.Desc = desc
		-- status overlay (sitting out / all in)
		view.Status = Util.Label({
			Text = "", Size = UDim2.fromOffset(160, 20), Position = UDim2.new(1, -10, 0, 12), AnchorPoint = Vector2.new(1, 0), TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.Red, ZIndex = 25, Parent = panel,
		})
		-- emote bubble
		local bubble = New("Frame", { Size = UDim2.fromOffset(150, 64), Position = UDim2.new(0, -30, 0, -40), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(250, 250, 255), Visible = false, ZIndex = 90, Parent = root })
		Util.Corner(16, bubble)
		view.BubbleIcon = Util.Label({ Text = "", Size = UDim2.fromOffset(50, 64), Position = UDim2.fromOffset(6, 0), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 34, ZIndex = 91, Parent = bubble })
		view.BubbleText = Util.Label({ Text = "", Size = UDim2.new(1, -62, 1, 0), Position = UDim2.fromOffset(56, 0), TextSize = 15, TextWrapped = true, Font = Fonts.Black, TextColor3 = Color3.fromRGB(30, 30, 40), ZIndex = 91, Parent = bubble })
		view.Bubble = bubble
		view.BubbleScale = New("UIScale", { Parent = bubble })
		-- winner crown
		view.WinTag = Util.Label({
			Text = "WINNER", Size = UDim2.fromOffset(110, 26), Position = UDim2.new(0, 10, 0, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 0,
			BackgroundColor3 = Colors.Gold, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black, TextColor3 = Color3.fromRGB(40, 25, 0), Visible = false, ZIndex = 28, Parent = root,
		})
		Util.Round(view.WinTag)
		view.RootScale = New("UIScale", { Parent = root })
		seatViews[index] = view
		return view
	end

	local emptyViews = {}
	local function emptySeat(index)
		local v = emptyViews[index]
		if v then
			return v
		end
		v = New("Frame", { Size = UDim2.fromOffset(170, 64), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, ZIndex = 20, Parent = seatLayer })
		Util.Round(v)
		Util.Stroke(Color3.new(1, 1, 1), 1.5, 0.8, v)
		Util.Label({ Text = "OPEN SEAT", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 21, Parent = v })
		emptyViews[index] = v
		return v
	end

	local function popBadge(view, text, color)
		view.Badge.Text = string.upper(text)
		view.Badge.BackgroundColor3 = color or Colors.Blue
		view.Badge.Visible = true
		view.BadgeScale.Scale = 0.3
		Tween(view.BadgeScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end

	local function clearSeatCards(view)
		for _, cv in view.Cards do
			cv:Destroy()
		end
		view.Cards = {}
		view.LastHole = 0
	end

	-- Fly a card from the dealer (centre) to its resting place.
	local function dealAnimate(cv, target: Vector2, rotation: number, delay: number)
		cv.Frame.Position = v2u(CENTER)
		cv.Frame.Rotation = 180
		cv.Frame.Visible = false
		task.delay(delay, function()
			if not cv.Frame.Parent then
				return
			end
			cv.Frame.Visible = true
			Sound.Play("Deal", 0.2)
			Tween(cv.Frame, 0.35, { Position = v2u(target), Rotation = rotation }, Enum.EasingStyle.Quint)
		end)
	end

	local function updateMyCards(seat, dealOrder)
		local holeCount = seat and seat.HoleCount or 0
		if holeCount == 0 or (seat and seat.Folded and #myCards == 0) then
			for _, cv in myCards do
				cv:Destroy()
			end
			myCards = {}
			return
		end
		if #myCards == 0 and seat.Cards then
			for i = 1, 2 do
				local cv = CardView.new(tableLayer, MY_CARD_SIZE, { Back = seat.Cosmetics and seat.Cosmetics.CardBack, ZIndex = 40 + i * 12 })
				cv:SetCard(seat.Cards[i])
				cv:ShowBack()
				local target = MY_CARDS + Vector2.new((i - 1.5) * 70, 0)
				local delay = (dealOrder or 0) * 0.12 + (i - 1) * 0.35
				dealAnimate(cv, target, (i - 1.5) * 10, delay)
				task.delay(delay + 0.4, function()
					cv:Flip(true)
					Sound.Play("Flip")
				end)
				myCards[i] = cv
			end
		end
		for _, cv in myCards do
			cv:SetDim(seat.Folded)
		end
	end

	local function updateOppCards(view, seat, slot, dealOrder)
		if not seat.InHand or seat.HoleCount == 0 then
			clearSeatCards(view)
			view.Mucked = false
			return
		end
		local base = SLOTS[slot] + CARD_OFFSET[slot]
		if seat.Folded and not seat.Cards then
			-- muck once: slide cards toward centre and fade
			if not view.Mucked then
				view.Mucked = true
				for _, cv in view.Cards do
					Tween(cv.Frame, 0.35, { Position = v2u(base:Lerp(CENTER, 0.35)), Rotation = math.random(-60, 60) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					task.delay(0.36, function()
						cv:Destroy()
					end)
				end
				view.Cards = {}
			end
			return
		end
		if #view.Cards == 0 then
			for i = 1, 2 do
				local cv = CardView.new(tableLayer, OPP_CARD_SIZE, { Back = seat.Cosmetics and seat.Cosmetics.CardBack, ZIndex = 26 + i * 12 })
				cv:ShowBack()
				dealAnimate(cv, base + Vector2.new((i - 1.5) * 30, 0), (i - 1.5) * 12, (dealOrder or 0) * 0.12 + (i - 1) * 0.35)
				view.Cards[i] = cv
			end
		end
		if seat.Cards then
			for i, cv in view.Cards do
				if cv.CardId ~= seat.Cards[i] then
					cv:SetCard(seat.Cards[i])
				end
				if not cv.FaceUp then
					task.delay((i - 1) * 0.15, function()
						cv:Flip(true)
						Sound.Play("Flip")
					end)
				end
			end
		end
	end

	local function updateBet(seat, slot)
		local existing = betViews[seat.Index]
		local amount = seat.Bet or 0
		if amount <= 0 then
			if existing then
				existing.Holder:Destroy()
				betViews[seat.Index] = nil
			end
			return
		end
		local pos = betPosition(slot)
		if not existing then
			local holder, pill = ChipView.BetStack(tableLayer, seat.Cosmetics and seat.Cosmetics.ChipSet, amount, 40)
			holder.Position = v2u(pos)
			existing = { Holder = holder, Pill = pill, Amount = amount }
			betViews[seat.Index] = existing
			Effects.ChipFly(fx, SLOTS[slot], pos, seat.Cosmetics and seat.Cosmetics.ChipSet, 3, 0.35)
			local s = New("UIScale", { Scale = 0.4, Parent = holder })
			Tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		elseif existing.Amount ~= amount then
			if amount > existing.Amount then
				Effects.ChipFly(fx, SLOTS[slot], pos, seat.Cosmetics and seat.Cosmetics.ChipSet, 3, 0.35)
			end
			existing.Amount = amount
			existing.Pill.Text = Format.Short(amount)
		end
		existing.Holder.Position = v2u(pos)
	end

	local function updateSeat(seat, state)
		local view = seatViews[seat.Index] or createSeatView(seat.Index)
		local slot = slotOf(seat.Index)
		local pos = SLOTS[slot]
		local isMe = seat.Index == state.You
		view.Root.Position = v2u(pos)
		view.Root.Size = isMe and UDim2.fromOffset(300, 92) or UDim2.fromOffset(250, 92)
		view.Name.Text = seat.Name .. (seat.IsBot and "" or "")
		view.Avatar.SetUser(seat.UserId, seat.Name, seat.Color)
		view.Avatar.SetFrame(seat.Cosmetics and seat.Cosmetics.Frame)
		if state.Mode == "Competitive" and seat.RankName then
			view.Title.Text = seat.RankName .. "  •  Lv " .. (seat.Level or 1)
			view.Title.TextColor3 = Colors.TextDim
		else
			local title = ShopCatalog.Get(seat.Cosmetics and seat.Cosmetics.Title or "")
			view.Title.Text = (title and title.Data.Text or "") .. "  •  Lv " .. (seat.Level or 1)
			view.Title.TextColor3 = title and title.Data.Color1 or Colors.TextDim
		end
		-- stack (animate changes)
		if view.LastStack ~= nil and view.LastStack ~= seat.Stack then
			Util.CountTo(view.Stack, view.LastStack, seat.Stack, 0.5, function(n)
				return Config.CurrencyIcon .. " " .. Format.Commas(n)
			end)
		else
			view.Stack.Text = Config.CurrencyIcon .. " " .. Format.Commas(seat.Stack)
		end
		view.LastStack = seat.Stack
		-- status
		local status = ""
		if seat.Left then
			status = "LEFT"
		elseif seat.Busted then
			status = "BUSTED"
		elseif seat.SittingOut then
			status = "SITTING OUT"
		elseif seat.AllIn then
			status = "ALL IN"
		end
		view.Status.Text = status
		-- dim folded / sitting out
		local dim = seat.Folded or seat.SittingOut or not seat.InHand
		Tween(view.PanelVeil, 0.2, { BackgroundTransparency = dim and 0.45 or 1 })
		Tween(view.AvatarVeil, 0.2, { BackgroundTransparency = dim and 0.5 or 1 })
		-- action badge
		if seat.LastAction ~= view.LastAction then
			view.LastAction = seat.LastAction
			if seat.LastAction then
				popBadge(view, seat.LastAction, ACTION_COLORS[seat.LastAction])
			else
				view.Badge.Visible = false
			end
		end
		-- turn highlight
		local myTurn = state.TurnIndex == seat.Index
		view.Stroke.Color = myTurn and Colors.Gold or (isMe and Colors.Blue or Colors.Stroke)
		view.Stroke.Thickness = myTurn and 3 or 2
		view.TimerBack.Visible = myTurn
		if myTurn and not view.WasTurn then
			Tween(view.RootScale, 0.25, { Scale = 1.06 }, Enum.EasingStyle.Back)
		elseif not myTurn and view.WasTurn then
			Tween(view.RootScale, 0.2, { Scale = 1 })
		end
		view.WasTurn = myTurn
		-- hand description at showdown
		if seat.HandDescription and seat.InHand and not seat.Folded then
			view.Desc.Text = seat.HandDescription
			view.Desc.Visible = true
		else
			view.Desc.Visible = false
		end
		-- cards
		local dealOrder = 0
		if state.SBIndex then
			dealOrder = (seat.Index - state.SBIndex) % 6
		end
		if isMe then
			updateMyCards(seat, dealOrder)
		else
			updateOppCards(view, seat, slot, dealOrder)
		end
		updateBet(seat, slot)
	end

	-- =============================================================== Header
	local header = New("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Color3.fromRGB(8, 9, 14), BackgroundTransparency = 0.2, ZIndex = 80, Parent = hudLayer })
	Util.Gradient({ Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 180) }, 90, header)
	local leaveBtn = Components.Button({
		Text = "LEAVE", Icon = "←", Size = UDim2.fromOffset(140, 42), Position = UDim2.fromOffset(14, 6), Color = Colors.Red, TextSize = 17, Depth = 3, ZIndex = 81, Parent = header,
	})
	local tableName = Util.Label({ Text = "", Size = UDim2.fromOffset(400, 24), Position = UDim2.fromOffset(170, 6), TextSize = 19, Font = Fonts.Black, ZIndex = 81, Parent = header })
	local tableSub = Util.Label({ Text = "", Size = UDim2.fromOffset(400, 18), Position = UDim2.fromOffset(170, 30), TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 81, Parent = header })
	local levelHud = Util.Label({
		Text = "", Size = UDim2.fromOffset(620, 58), Position = UDim2.fromOffset(800, 0), AnchorPoint = Vector2.new(0.5, 0), TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 17, Font = Fonts.Black, RichText = true, ZIndex = 81, Parent = header,
	})
	local walletPill, walletValue = Components.Pill({ Size = UDim2.fromOffset(220, 42), Position = UDim2.new(1, -140, 0, 8), AnchorPoint = Vector2.new(1, 0), TextSize = 18, ZIndex = 81, Parent = header })
	local topUp = Components.IconButton({
		Icon = "+", Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -4, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Color = Colors.Green, TextSize = 22, Corner = 17, ZIndex = 83, Parent = walletPill,
	})
	local sitOutBtn = Components.IconButton({ Icon = "☕", Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -72, 0, 8), AnchorPoint = Vector2.new(1, 0), TextSize = 20, ZIndex = 81, Parent = header })
	Components.IconButton({
		Icon = "⚙", Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -16, 0, 8), AnchorPoint = Vector2.new(1, 0), TextSize = 22, ZIndex = 81, Parent = header,
		OnClick = function()
			ctx.OpenSettings()
		end,
	})

	-- =============================================================== Hand log
	local logPanel = Components.Panel({ Size = UDim2.fromOffset(400, 140), Position = UDim2.fromOffset(12, 752), Color = Color3.fromRGB(10, 12, 20), Transparency = 0.2, ZIndex = 62, Parent = hudLayer })
	Util.Label({ Text = "HAND HISTORY", Size = UDim2.fromOffset(200, 18), Position = UDim2.fromOffset(14, 6), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 63, Parent = logPanel })
	local logList = New("ScrollingFrame", {
		Size = UDim2.new(1, -16, 1, -30), Position = UDim2.fromOffset(10, 26), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 63, Parent = logPanel,
	})
	Util.List(Enum.FillDirection.Vertical, 2, logList)
	local logOrder = 0
	local function log(text, color)
		logOrder += 1
		Util.Label({
			Text = text, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 13, Font = Fonts.Medium,
			TextColor3 = color or Colors.TextDim, RichText = true, LayoutOrder = logOrder, ZIndex = 64, Parent = logList,
		})
		local labels = {}
		for _, c in logList:GetChildren() do
			if c:IsA("TextLabel") then
				table.insert(labels, c)
			end
		end
		if #labels > 60 then
			table.sort(labels, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			labels[1]:Destroy()
		end
		task.defer(function()
			logList.CanvasPosition = Vector2.new(0, math.max(0, logList.AbsoluteCanvasSize.Y - logList.AbsoluteWindowSize.Y))
		end)
	end
	-- =============================================================== Strength helper
	local strength = Util.Label({
		Text = "", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(800, 730), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 0.15, BackgroundColor3 = Color3.fromRGB(8, 10, 16), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Black,
		TextColor3 = Colors.GoldLight, Visible = false, ZIndex = 61, Parent = hudLayer,
	})
	Util.Round(strength)
	New("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), Parent = strength })

	-- =============================================================== Emotes
	local emoteBtn = Components.IconButton({ Icon = "☺", Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(430, 840), TextSize = 28, ZIndex = 62, Parent = hudLayer })
	local emotePicker = Components.Panel({ Size = UDim2.fromOffset(330, 210), Position = UDim2.fromOffset(430, 830), AnchorPoint = Vector2.new(0, 1), Color = Colors.Panel, Visible = false, ZIndex = 95, Parent = hudLayer })
	local emoteGrid = New("Frame", { Size = UDim2.new(1, -20, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 96, Parent = emotePicker })
	New("UIGridLayout", { CellSize = UDim2.fromOffset(96, 58), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = emoteGrid })
	local lastEmote = 0
	local function buildEmotes()
		Util.Clear(emoteGrid)
		for i, item in ShopCatalog.ByCategory.Emote do
			if State.Owns(item.Id) then
				local b = New("TextButton", { BackgroundColor3 = Colors.Panel2, Text = "", AutoButtonColor = true, LayoutOrder = i, ZIndex = 97, Parent = emoteGrid })
				Util.Corner(10, b)
				Util.Label({ Text = item.Data.Icon, Size = UDim2.new(1, 0, 0, 34), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 26, ZIndex = 98, Parent = b })
				Util.Label({ Text = item.Data.Text, Size = UDim2.new(1, -4, 0, 18), Position = UDim2.fromOffset(2, 36), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, Font = Fonts.Bold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 98, Parent = b })
				b.Activated:Connect(function()
					if os.clock() - lastEmote < 2.5 then
						return
					end
					lastEmote = os.clock()
					State.Fire("Emote", item.Id)
					emotePicker.Visible = false
				end)
			end
		end
	end
	emoteBtn.Activated:Connect(function()
		emotePicker.Visible = not emotePicker.Visible
		if emotePicker.Visible then
			buildEmotes()
		end
	end)
	-- close the picker when clicking / tapping anywhere outside it
	local function inside(gui: GuiObject, p: Vector2)
		local a, s = gui.AbsolutePosition, gui.AbsoluteSize
		return p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y
	end
	UserInputService.InputBegan:Connect(function(input)
		if not emotePicker.Visible then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local p = Vector2.new(input.Position.X, input.Position.Y)
		if not inside(emotePicker, p) and not inside(emoteBtn, p) then
			emotePicker.Visible = false
		end
	end)

	-- =============================================================== Action bar
	local bar = Components.Panel({ Size = UDim2.fromOffset(600, 150), Position = UDim2.fromOffset(990, 744), Color = Color3.fromRGB(12, 14, 22), Transparency = 0.1, ZIndex = 62, Parent = hudLayer })
	local actionArea = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 63, Parent = bar })
	local preArea = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 63, Parent = bar })
	local sitArea = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 63, Parent = bar })
	local idleLabel = Util.Label({ Text = "", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 63, Parent = bar })
	-- Only show the bar when it has something in it (otherwise it is an empty dark box,
	-- e.g. during showdown or before the first table state arrives).
	bar.Visible = false
	local function syncBarVisible()
		bar.Visible = actionArea.Visible or preArea.Visible or sitArea.Visible or idleLabel.Text ~= ""
	end
	for _, inst in { actionArea, preArea, sitArea } do
		inst:GetPropertyChangedSignal("Visible"):Connect(syncBarVisible)
	end
	idleLabel:GetPropertyChangedSignal("Text"):Connect(syncBarVisible)

	-- raise controls row
	local raiseAmount = 0
	local legal = nil
	local bigBlind = 1
	local amountBox = New("TextBox", {
		Size = UDim2.fromOffset(160, 36), Position = UDim2.new(1, -56, 0, 10), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(6, 8, 14),
		Text = "0", TextColor3 = Colors.Gold, TextSize = 18, Font = Fonts.Black, ClearTextOnFocus = true, ZIndex = 64, Parent = actionArea,
	})
	Util.Corner(8, amountBox)
	Util.Stroke(Colors.GoldDark, 1.5, 0.2, amountBox)
	local sliderTrack, slider
	local raiseBtn, callBtn
	local doRaise
	local confirmAllIn = false

	local function setRaise(v, fromSlider)
		if not legal then
			return
		end
		raiseAmount = math.clamp(math.floor(v), legal.MinRaiseTo, legal.MaxRaiseTo)
		amountBox.Text = Format.Commas(raiseAmount)
		if not fromSlider then
			slider.Set(raiseAmount)
		end
		confirmAllIn = false
		local allIn = raiseAmount >= legal.MaxRaiseTo
		if allIn then
			raiseBtn.SetText("ALL IN " .. Format.Short(raiseAmount))
			raiseBtn.SetColor(Colors.Red)
		else
			raiseBtn.SetText((legal.IsBet and "BET " or "RAISE TO ") .. Format.Short(raiseAmount))
			raiseBtn.SetColor(Colors.Orange)
		end
	end
	-- full-width slider; Curve gives finer control over small raises, the end snaps to all in
	sliderTrack, slider = Components.Slider({
		Size = UDim2.new(1, -40, 0, 10), Position = UDim2.fromOffset(20, 58), Min = 0, Max = 100, Step = 1, Curve = 2, Color = Colors.Orange, ZIndex = 64, Parent = actionArea,
		OnChanged = function(v)
			setRaise(v, true)
		end,
	})
	-- -/+ buttons either side of the amount box nudge by one big blind
	local function nudgeButton(text, x, dir)
		local b = New("TextButton", {
			Size = UDim2.fromOffset(36, 36), Position = UDim2.new(1, x, 0, 10), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Colors.Panel3,
			Text = text, TextColor3 = Colors.Text, TextSize = 22, Font = Fonts.Black, AutoButtonColor = true, ZIndex = 65, Parent = actionArea,
		})
		Util.Corner(8, b)
		b.Activated:Connect(function()
			if not legal then
				return
			end
			Sound.Play("Click")
			setRaise(raiseAmount + dir * bigBlind)
		end)
		return b
	end
	local minusBtn = nudgeButton("−", -220, -1)
	local plusBtn = nudgeButton("+", -14, 1)
	local presetRow = New("Frame", { Size = UDim2.fromOffset(300, 36), Position = UDim2.fromOffset(14, 10), BackgroundTransparency = 1, ZIndex = 64, Parent = actionArea })
	Util.List(Enum.FillDirection.Horizontal, 6, presetRow)
	local presets = { { "MIN", 0 }, { "½", 0.5 }, { "¾", 0.75 }, { "POT", 1 }, { "MAX", -1 } }
	for i, p in presets do
		local b = New("TextButton", { Size = UDim2.fromOffset(i == 1 and 58 or (i == 4 and 58 or (i == 5 and 58 or 44)), 36), BackgroundColor3 = Colors.Panel3, Text = p[1], TextColor3 = Colors.Text, TextSize = 15, Font = Fonts.Black, AutoButtonColor = true, LayoutOrder = i, ZIndex = 65, Parent = presetRow })
		Util.Corner(8, b)
		b.Activated:Connect(function()
			if not legal then
				return
			end
			Sound.Play("Click")
			if p[2] == 0 then
				setRaise(legal.MinRaiseTo)
			elseif p[2] < 0 then
				setRaise(legal.MaxRaiseTo)
			else
				setRaise(legal.CurrentBet + (legal.Pot + legal.ToCall) * p[2])
			end
		end)
	end
	amountBox.FocusLost:Connect(function()
		local n = tonumber((amountBox.Text:gsub("[^%d]", "")))
		setRaise(n or raiseAmount)
	end)

	local function send(kind, amount)
		if not legal then
			return
		end
		State.Fire("Action", { Type = kind, Amount = amount })
		legal = nil
		actionArea.Visible = false
		idleLabel.Text = "..."
		if kind == "fold" then
			Sound.Play("Fold")
		elseif kind == "check" then
			Sound.Play("Check")
		else
			Sound.Play("Chip")
		end
	end

	local _fold = Components.Button({
		Text = "FOLD", Size = UDim2.fromOffset(150, 58), Position = UDim2.fromOffset(14, 82), Color = Colors.Red, TextSize = 22, ZIndex = 64, Parent = actionArea,
		OnClick = function()
			send("fold")
		end,
	})
	callBtn = Components.Button({
		Text = "CHECK", Size = UDim2.fromOffset(200, 58), Position = UDim2.fromOffset(174, 82), Color = Colors.Blue, TextSize = 22, ZIndex = 64, Parent = actionArea,
		OnClick = function()
			if not legal then
				return
			end
			send(legal.CanCheck and "check" or "call")
		end,
	})
	function doRaise()
		if not legal or not legal.CanRaise then
			return
		end
		if raiseAmount >= legal.MaxRaiseTo and State.Setting("ConfirmAllIn") and not confirmAllIn then
			confirmAllIn = true
			raiseBtn.SetText("CONFIRM ALL IN?")
			return
		end
		send("raise", raiseAmount)
	end
	raiseBtn = Components.Button({
		Text = "RAISE", Size = UDim2.fromOffset(200, 58), Position = UDim2.fromOffset(384, 82), Color = Colors.Orange, TextSize = 20, ZIndex = 64, Parent = actionArea,
		OnClick = function()
			doRaise()
		end,
	})
	local raiseControls = { presetRow, sliderTrack, amountBox, minusBtn, plusBtn }

	-- pre-action toggles
	Util.Label({ Text = "PRE-ACTION", Size = UDim2.fromOffset(200, 18), Position = UDim2.fromOffset(16, 12), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 64, Parent = preArea })
	local preButtons = {}
	local function stylePre()
		for id, b in preButtons do
			local on = preAction == id
			b.BackgroundColor3 = on and Colors.Gold or Colors.Panel2
			b.TextColor3 = on and Color3.fromRGB(40, 25, 0) or Colors.Text
		end
	end
	for i, p in { { "checkfold", "CHECK / FOLD" }, { "check", "CHECK" }, { "callany", "CALL ANY" } } do
		local b = New("TextButton", {
			Size = UDim2.fromOffset(180, 80), Position = UDim2.fromOffset(14 + (i - 1) * 192, 40), BackgroundColor3 = Colors.Panel2, Text = p[2], TextColor3 = Colors.Text,
			TextSize = 17, Font = Fonts.Black, AutoButtonColor = false, ZIndex = 64, Parent = preArea,
		})
		Util.Corner(12, b)
		Util.Stroke(Colors.Stroke, 1.5, 0.2, b)
		b.Activated:Connect(function()
			Sound.Play("Click")
			preAction = if preAction == p[1] then nil else p[1]
			stylePre()
		end)
		preButtons[p[1]] = b
	end

	-- sit out / rebuy panel
	local sitTitle = Util.Label({ Text = "", Size = UDim2.new(1, -28, 0, 30), Position = UDim2.fromOffset(14, 10), TextSize = 20, Font = Fonts.Black, ZIndex = 64, Parent = sitArea })
	local sitSub = Util.Label({ Text = "", Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 40), TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 64, Parent = sitArea })
	local sitBtn = Components.Button({ Text = "I'M BACK", Size = UDim2.fromOffset(260, 62), Position = UDim2.fromOffset(14, 74), Color = Colors.Green, TextSize = 20, ZIndex = 64, Parent = sitArea })
	local rebuyBtn = Components.Button({ Text = "REBUY", Icon = "+", Size = UDim2.fromOffset(290, 62), Position = UDim2.fromOffset(296, 74), Color = Colors.Gold, TextColor = Color3.fromRGB(40, 25, 0), TextSize = 20, ZIndex = 64, Parent = sitArea })

	local function stakeInfo()
		if not current or current.Mode ~= "Casual" then
			return nil
		end
		for _, s in Config.CasualStakes do
			if s.Id == current.StakeId then
				return s
			end
		end
		return nil
	end

	local function openRebuy()
		local stake = stakeInfo()
		local data = State.Data
		if not stake or not data then
			return
		end
		local me
		for _, s in current.Seats do
			if s.Index == current.You then
				me = s
			end
		end
		local have = me and (me.Stack + (me.PendingRebuy or 0) + (me.Bet or 0)) or 0
		local room = stake.MaxBuyIn - have
		local maxAdd = math.min(room, data.Chips)
		if maxAdd <= 0 then
			ctx.Toast.Show(room <= 0 and "You're already at the maximum buy-in." or "Not enough chips in your wallet.", "warning")
			return
		end
		local minAdd = math.min(maxAdd, math.max(stake.BigBlind, stake.MinBuyIn - have))
		local modal = Components.Modal(ctx.Layers.Overlay, { Title = "ADD CHIPS", Size = Vector2.new(560, 360), Accent = Colors.Gold })
		local value = math.min(maxAdd, math.max(minAdd, stake.MinBuyIn))
		local label = Util.Label({ Text = "", Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 10), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 50, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 210, Parent = modal.Body })
		local hint = Util.Label({ Text = "", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 74), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 210, Parent = modal.Body })
		local function upd(v)
			value = math.floor(v)
			label.Text = "+ " .. Format.Commas(value)
			hint.Text = string.format("New stack: %s   •   Max buy-in %s", Format.Commas(have + value), Format.Commas(stake.MaxBuyIn))
		end
		Components.Slider({ Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 120), Min = minAdd, Max = maxAdd, Step = stake.BigBlind, Value = value, ZIndex = 210, Parent = modal.Body, OnChanged = upd })
		upd(value)
		Components.Button({
			Text = "ADD CHIPS", Size = UDim2.new(1, 0, 0, 62), Position = UDim2.new(0, 0, 1, -66), Color = Colors.Green, TextSize = 22, ZIndex = 211, Parent = modal.Body,
			OnClick = function()
				modal.Close()
				local res = State.Invoke("Rebuy", value)
				if res and res.Ok then
					ctx.Toast.Show(string.format("Added %s chips%s.", Format.Commas(res.Amount), (me and me.InHand) and " (after this hand)" or ""), "success")
				else
					ctx.Toast.Show(res and res.Error or "Rebuy failed.", "error")
				end
			end,
		})
	end
	rebuyBtn.Face.Activated:Connect(openRebuy)
	topUp.Activated:Connect(openRebuy)
	sitBtn.Face.Activated:Connect(function()
		State.Invoke("SitIn")
	end)
	sitOutBtn.Activated:Connect(function()
		if current and current.Mode == "Casual" then
			State.Invoke("SitIn", true)
			ctx.Toast.Show("You'll sit out after this hand.", "info")
		end
	end)

	leaveBtn.Face.Activated:Connect(function()
		local ranked = current and current.Mode == "Competitive"
		local modal = Components.Modal(ctx.Layers.Overlay, { Title = ranked and "FORFEIT MATCH?" or "LEAVE TABLE?", Size = Vector2.new(520, 300), Accent = Colors.Red })
		Util.Label({
			Text = ranked and "Leaving now counts as busting out in your current position. You'll lose RP and any chance at the prize." or "Your remaining stack will be cashed out to your wallet. Chips already in the pot are lost.",
			Size = UDim2.new(1, 0, 0, 90), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextSize = 18, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 210, Parent = modal.Body,
		})
		Components.Button({ Text = "STAY", Size = UDim2.new(0.48, 0, 0, 60), Position = UDim2.new(0, 0, 1, -64), Color = Colors.Panel3, TextSize = 20, ZIndex = 211, Parent = modal.Body, OnClick = modal.Close })
		Components.Button({
			Text = ranked and "FORFEIT" or "CASH OUT", Size = UDim2.new(0.48, 0, 0, 60), Position = UDim2.new(1, 0, 1, -64), AnchorPoint = Vector2.new(1, 0), Color = Colors.Red, TextSize = 20, ZIndex = 211, Parent = modal.Body,
			OnClick = function()
				modal.Close()
				State.Invoke("LeaveTable")
				if ranked then
					ctx.Router.Go("Competitive")
				end
			end,
		})
	end)

	-- =============================================================== Action bar state
	local function refreshBar(state)
		local me
		for _, s in state.Seats do
			if s.Index == state.You then
				me = s
			end
		end
		actionArea.Visible, preArea.Visible, sitArea.Visible = false, false, false
		idleLabel.Text = ""
		legal = state.Legal
		local freshTurn = legal ~= nil and state.TurnDeadline ~= lastTurnDeadline
		if legal then
			lastTurnDeadline = state.TurnDeadline
		end
		if legal and not freshTurn then
			-- same turn re-broadcast (someone joined, etc): keep the player's slider
			actionArea.Visible = true
			return
		end
		if legal then
			-- apply pre-action if one is armed
			if preAction then
				local pa = preAction
				preAction = nil
				stylePre()
				if pa == "checkfold" then
					send(legal.CanCheck and "check" or "fold")
					return
				elseif pa == "check" and legal.CanCheck then
					send("check")
					return
				elseif pa == "callany" then
					send(legal.CanCheck and "check" or "call")
					return
				end
			end
			actionArea.Visible = true
			if legal.CanCheck then
				callBtn.SetText("CHECK")
				callBtn.SetColor(Colors.Blue)
			else
				local allInCall = me and legal.ToCall >= me.Stack
				callBtn.SetText((allInCall and "CALL ALL IN " or "CALL ") .. Format.Short(legal.ToCall))
				callBtn.SetColor(Colors.Green)
			end
			for _, c in raiseControls do
				c.Visible = legal.CanRaise
			end
			raiseBtn.SetVisible(legal.CanRaise)
			if legal.CanRaise then
				bigBlind = math.max(1, state.BigBlind or 1)
				slider.SetRange(legal.MinRaiseTo, legal.MaxRaiseTo, math.max(1, state.SmallBlind))
				setRaise(legal.MinRaiseTo)
			end
			Sound.Play("Turn")
			Tween(bar, 0.12, { Position = UDim2.fromOffset(990, 736) }).Completed:Connect(function()
				Tween(bar, 0.2, { Position = UDim2.fromOffset(990, 744) }, Enum.EasingStyle.Back)
			end)
			return
		end
		if not me then
			idleLabel.Text = "Spectating"
			return
		end
		if (me.SittingOut or me.Busted) and state.Mode == "Casual" then
			sitArea.Visible = true
			if me.Busted or me.Stack <= 0 then
				sitTitle.Text = "You're out of chips!"
				sitSub.Text = "Rebuy to get back in the action, or leave to cash out."
				sitBtn.SetVisible(false)
			else
				sitTitle.Text = "You're sitting out"
				sitSub.Text = "You'll be dealt in again when you come back."
				sitBtn.SetVisible(true)
			end
			return
		end
		if me.InHand and not me.Folded and not me.AllIn and state.Phase ~= "Showdown" then
			preArea.Visible = true
			stylePre()
			return
		end
		if state.Phase == "Waiting" then
			idleLabel.Text = "Waiting for more players..."
		elseif not me.InHand then
			idleLabel.Text = "You'll be dealt in next hand"
		elseif me.Folded then
			idleLabel.Text = "Folded  •  waiting for next hand"
		elseif me.AllIn then
			idleLabel.Text = "You're ALL IN!"
		end
	end

	-- keyboard shortcuts
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not screen.Visible or not legal then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			send("fold")
		elseif input.KeyCode == Enum.KeyCode.C then
			send(legal.CanCheck and "check" or "call")
		elseif input.KeyCode == Enum.KeyCode.R and legal.CanRaise then
			doRaise()
		elseif (input.KeyCode == Enum.KeyCode.Up or input.KeyCode == Enum.KeyCode.Right) and legal.CanRaise then
			setRaise(raiseAmount + bigBlind)
		elseif (input.KeyCode == Enum.KeyCode.Down or input.KeyCode == Enum.KeyCode.Left) and legal.CanRaise then
			setRaise(raiseAmount - bigBlind)
		end
	end)

	-- =============================================================== Render
	local function clearWinners()
		winnersShown = false
		for _, v in seatViews do
			v.WinTag.Visible = false
			v.Desc.Visible = false
		end
		for _, cv in community do
			cv:SetHighlight(false)
			cv:SetDim(false)
		end
		for _, cv in myCards do
			cv:SetHighlight(false)
		end
	end

	local function render(state)
		current = state
		buildFelt(State.Equipped("Felt"))
		CardView.FourColor = State.Setting("FourColor") == true

		-- header
		tableName.Text = state.Name
		tableSub.Text = string.format("Blinds %s / %s   •   Hand #%d", Format.Commas(state.SmallBlind), Format.Commas(state.BigBlind), state.HandNumber)
		local casual = state.Mode == "Casual"
		walletPill.Visible = casual
		sitOutBtn.Visible = casual
		emptyViews = emptyViews
		leaveBtn.SetText(casual and "LEAVE" or "FORFEIT")
		if not casual and state.Extra and state.Extra.Level then
			local e = state.Extra
			levelHud.Text = string.format(
				'<font color="#FFCA4A">LEVEL %d</font>   %s/%s   <font color="#8A90A8">next %s/%s</font>   •   <font color="#5AC8FA">%d/%d LEFT</font>',
				e.Level, Format.Short(state.SmallBlind), Format.Short(state.BigBlind), Format.Short(e.NextSmall), Format.Short(e.NextBig), e.PlayersLeft, e.Entrants
			)
		else
			levelHud.Text = ""
		end

		-- seats
		local present = {}
		for _, seat in state.Seats do
			present[seat.Index] = true
			updateSeat(seat, state)
		end
		for index, view in seatViews do
			if not present[index] then
				clearSeatCards(view)
				view.Root:Destroy()
				seatViews[index] = nil
				local bv = betViews[index]
				if bv then
					bv.Holder:Destroy()
					betViews[index] = nil
				end
			end
		end
		for i = 1, state.MaxSeats do
			local slot = slotOf(i)
			if not present[i] and casual then
				local e = emptySeat(i)
				e.Visible = true
				e.Position = v2u(SLOTS[slot])
			elseif emptyViews[i] then
				emptyViews[i].Visible = false
			end
		end
		if not state.You then
			-- no own seat: drop my cards
			updateMyCards(nil)
		end

		-- community
		for i, cv in community do
			local id = state.Community[i]
			if id == nil then
				cv.Frame.Visible = false
				cv.CardId = nil
				cv:ShowBack()
			elseif cv.CardId ~= id then
				cv:SetCard(id)
				cv:ShowBack()
				cv.Frame.Visible = true
				local base = UDim2.fromOffset(CENTER.X + (i - 3) * 104, CENTER.Y)
				local newIndex = i - (#state.Community - (state.Phase == "Flop" and 3 or 1))
				local delay = math.max(0, newIndex - 1) * 0.18
				cv.Frame.Position = UDim2.fromOffset(CENTER.X - 400, CENTER.Y - 60)
				cv.Frame.Rotation = -30
				task.delay(delay, function()
					Tween(cv.Frame, 0.3, { Position = base, Rotation = 0 }, Enum.EasingStyle.Quint)
					task.wait(0.25)
					cv:Flip(true)
					Sound.Play("Flip", 0.15)
				end)
			end
		end

		-- pot
		local pot = state.Pot or 0
		potPill.Visible = pot > 0 or (state.TotalPot or 0) > 0
		potLabel.Text = "POT " .. Format.Commas(state.TotalPot or pot)
		if state.Pots and #state.Pots > 1 then
			local parts = {}
			for i, p in state.Pots do
				table.insert(parts, (i == 1 and "Main " or ("Side " .. (i - 1) .. " ")) .. Format.Short(p))
			end
			sidePots.Text = table.concat(parts, "   •   ")
		else
			sidePots.Text = ""
		end

		-- dealer button
		if state.Dealer and state.Dealer > 0 and state.Phase ~= "Waiting" then
			dealerBtn.Visible = true
			Tween(dealerBtn, 0.4, { Position = v2u(buttonPosition(slotOf(state.Dealer))) }, Enum.EasingStyle.Quint)
		else
			dealerBtn.Visible = false
		end

		waitingLabel.Visible = state.Phase == "Waiting"
		if feltCenterText then
			feltCenterText.Visible = state.Phase == "Waiting" or state.Phase == "Between" or #state.Community == 0
		end

		-- strength helper
		local me
		for _, s in state.Seats do
			if s.Index == state.You then
				me = s
			end
		end
		if State.Setting("HandHelper") ~= false and me and me.Cards and me.InHand and not me.Folded and state.Phase ~= "Showdown" then
			local all = table.clone(me.Cards)
			for _, c in state.Community do
				table.insert(all, c)
			end
			strength.Text = "You have: " .. HandEvaluator.Describe(all)
			strength.Visible = true
		else
			strength.Visible = false
		end

		-- wallet
		if State.Data then
			walletValue.Text = Format.Commas(State.Data.Chips)
		end

		refreshBar(state)
	end

	-- timer loop
	RunService.RenderStepped:Connect(function()
		if not screen.Visible or not current or not current.TurnIndex then
			return
		end
		local view = seatViews[current.TurnIndex]
		if not view then
			return
		end
		local remaining = (current.TurnDeadline or 0) - workspace:GetServerTimeNow()
		local frac = math.clamp(remaining / math.max(1, current.TurnTime or 20), 0, 1)
		view.TimerFill.Size = UDim2.fromScale(frac, 1)
		view.TimerFill.BackgroundColor3 = frac > 0.5 and Colors.Green:Lerp(Colors.Gold, (1 - frac) * 2) or Colors.Gold:Lerp(Colors.Red, (0.5 - frac) * 2)
		if current.TurnIndex == current.You and remaining <= 5 and remaining > 0 then
			local sec = math.ceil(remaining)
			if sec ~= lastTickSecond then
				lastTickSecond = sec
				Sound.Play("Tick")
				Tween(view.RootScale, 0.08, { Scale = 1.09 }).Completed:Connect(function()
					Tween(view.RootScale, 0.12, { Scale = 1.06 })
				end)
			end
		end
	end)

	-- =============================================================== Events
	local function seatScreenPos(index)
		return SLOTS[slotOf(index)]
	end

	State.TableEvent:Connect(function(name, data)
		if not screen.Visible then
			return
		end
		if name == "HandStart" then
			clearWinners()
			preAction = nil
			log(string.format('<font color="#FFCA4A"><b>— Hand #%d —</b></font>  blinds %s/%s', data.Hand, Format.Commas(data.SmallBlind), Format.Commas(data.BigBlind)), Colors.Text)
		elseif name == "Action" then
			local col = data.Type == "fold" and "#8A90A8" or (data.Type == "raise" and "#FF9632" or "#E6EBF5")
			log(string.format('<b>%s</b> <font color="%s">%s</font>', data.Name or "?", col, data.Text or ""))
			if data.AllIn then
				Sound.Play("AllIn")
				Effects.FloatText(fx, seatScreenPos(data.Index) - Vector2.new(0, 70), "ALL IN!", Colors.Red, 30)
			elseif data.Type == "call" or data.Type == "raise" or data.Type == "blind" then
				Sound.Play("Chip", 0.2)
			elseif data.Type == "check" then
				Sound.Play("Check")
			elseif data.Type == "fold" then
				Sound.Play("Fold")
			end
		elseif name == "Street" then
			local cards = {}
			for _, c in data.Cards do
				table.insert(cards, require(Shared.Cards).ToString(c))
			end
			log(string.format('<font color="#5AC8FA"><b>%s</b></font>  %s', string.upper(data.Phase), table.concat(cards, " ")))
		elseif name == "CollectBets" then
			for index, bv in betViews do
				local from = bv.Holder.Position
				Tween(bv.Holder, 0.35, { Position = UDim2.fromOffset(CENTER.X, 300) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local holder = bv.Holder
				task.delay(0.36, function()
					holder:Destroy()
				end)
				betViews[index] = nil
				local _f = from
			end
			Sound.Play("Chip")
		elseif name == "Refund" then
			log(string.format("Uncalled %s returned to <b>%s</b>", Format.Commas(data.Amount), data.Name))
		elseif name == "Win" then
			winnersShown = true
			-- highlight best cards of the main pot winner
			local best = data.Pots and data.Pots[1] and data.Pots[1].Best
			if best then
				local set = {}
				for _, c in best do
					set[c] = true
				end
				for _, cv in community do
					if cv.CardId then
						cv:SetHighlight(set[cv.CardId] == true)
						cv:SetDim(not set[cv.CardId])
					end
				end
				for _, cv in myCards do
					cv:SetHighlight(set[cv.CardId] == true)
				end
				for _, v in seatViews do
					for _, cv in v.Cards do
						if cv.CardId and set[cv.CardId] then
							cv:SetHighlight(true)
						end
					end
				end
			end
			local iWon = false
			local lines = {}
			for _, w in data.Winners or {} do
				local view = seatViews[w.Index]
				if view then
					view.Badge.Visible = false
					view.WinTag.Visible = true
					local s = New("UIScale", { Scale = 0.3, Parent = view.WinTag })
					Tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
				end
				Effects.ChipFly(fx, Vector2.new(CENTER.X, 300), seatScreenPos(w.Index), nil, 7, 0.6)
				if current and w.Index == current.You then
					iWon = true
				end
				table.insert(lines, string.format('<font color="#FFCA4A">%s</font> wins %s%s', w.Name, Format.Commas(w.Amount), w.Description and ("  •  " .. w.Description) or ""))
				log(string.format('<font color="#3AC876"><b>%s wins %s</b></font>%s', w.Name, Format.Commas(w.Amount), w.Description and (" with " .. w.Description) or ""))
			end
			showBanner(table.concat(lines, "\n"), iWon and Colors.Gold or Colors.StrokeLight, data.Uncontested and 2 or 4)
			if iWon then
				local amount = 0
				for _, w in data.Winners do
					if w.Index == current.You then
						amount += w.Amount
					end
				end
				task.delay(0.5, function()
					Sound.Play("Win")
					Effects.Burst(fx, seatScreenPos(current.You) - Vector2.new(0, 60), State.Equipped("WinEffect"), data.Uncontested and 0.6 or 1)
					Effects.FloatText(fx, seatScreenPos(current.You) - Vector2.new(0, 120), "+" .. Format.Commas(amount), Colors.Gold, 36)
				end)
			end
		elseif name == "Emote" then
			local view = seatViews[data.Index]
			local item = ShopCatalog.Get(data.EmoteId)
			if view and item then
				view.BubbleIcon.Text = item.Data.Icon
				view.BubbleText.Text = item.Data.Text
				view.Bubble.Visible = true
				view.BubbleScale.Scale = 0.2
				Tween(view.BubbleScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
				Sound.Play("Notify")
				local token = os.clock()
				view.BubbleToken = token
				task.delay(3, function()
					if view.BubbleToken == token then
						Tween(view.BubbleScale, 0.2, { Scale = 0 })
						task.wait(0.2)
						view.Bubble.Visible = false
					end
				end)
			end
		elseif name == "Timeout" then
			log(string.format("<b>%s</b> ran out of time", data.Name), Colors.Orange)
		elseif name == "SeatJoined" then
			log(string.format("<b>%s</b> sat down", data.Name), Colors.TextMuted)
		elseif name == "SeatLeft" then
			log(string.format("<b>%s</b> left the table", data.Name), Colors.TextMuted)
		elseif name == "Eliminated" then
			log(string.format('<font color="#EC4852"><b>%s</b> is eliminated in %s place</font>', data.Name, Format.Ordinal(data.Place)))
			if current and data.Index ~= current.You then
				showBanner(string.format("%s eliminated  •  %s place", data.Name, Format.Ordinal(data.Place)), Colors.Red, 2.5)
			end
		elseif name == "BlindsUp" then
			showBanner(string.format('⏫ BLINDS UP!  Level %d  •  %s / %s', data.Level, Format.Commas(data.SmallBlind), Format.Commas(data.BigBlind)), Colors.Orange, 2.5)
			log(string.format('<font color="#FF9632"><b>Blinds are now %s/%s</b></font>', Format.Commas(data.SmallBlind), Format.Commas(data.BigBlind)))
		elseif name == "TournamentStart" then
			showBanner("⚔ RANKED SIT & GO  •  GOOD LUCK!", Colors.Purple, 3)
		elseif name == "HandAborted" then
			log("Hand cancelled, bets returned.", Colors.Orange)
		end
	end)

	State.TableChanged:Connect(function(state)
		if screen.Visible then
			render(state)
		end
	end)
	State.DataChanged:Connect(function(data)
		if screen.Visible and data then
			walletValue.Text = Format.Commas(data.Chips)
			if current then
				buildFelt(data.Equipped.Felt)
			end
		end
	end)

	function screen.OnShow()
		ctx.Background.SetMood("table")
		Util.Clear(logList)
		log('<font color="#FFCA4A"><b>Welcome to the table!</b></font>  Shortcuts: F fold • C check/call • R raise', Colors.Text)
		if State.Table then
			render(State.Table)
		end
	end
	function screen.OnHide()
		ctx.Background.SetMood("menu")
		emotePicker.Visible = false
		for _, v in seatViews do
			clearSeatCards(v)
			v.Root:Destroy()
		end
		seatViews = {}
		for _, b in betViews do
			b.Holder:Destroy()
		end
		betViews = {}
		for _, cv in myCards do
			cv:Destroy()
		end
		myCards = {}
		for _, cv in community do
			cv.Frame.Visible = false
			cv.CardId = nil
		end
		for _, e in emptyViews do
			e.Visible = false
		end
		current = nil
		legal = nil
		preAction = nil
		banner.Visible = false
	end
	local _ = { localPlayer, winnersShown }
	return screen
end

return TableScreen
