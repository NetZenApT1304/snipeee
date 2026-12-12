--[[
	Competitive
	Ranked hub: big rank emblem with RP progress, the tier ladder, format &
	prize breakdown, RP-by-place table, recent match history, and the
	matchmaking queue overlay (search timer, players found, cancel).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Ranks = require(Shared.Ranks)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)

local ScreenBase = require(script.Parent.ScreenBase)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts
local C = Config.Competitive

local Competitive = {}

-- Rank emblem: layered diamond with tier colours. Reused by Results/Profile.
function Competitive.Emblem(parent: Instance, size: number, rating: number, z: number?)
	z = z or 5
	local rank = Ranks.Get(rating)
	local holder = New("Frame", {
		Name = "Emblem",
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = z,
		Parent = parent,
	})
	local outer = New("Frame", {
		Size = UDim2.fromScale(0.72, 0.72),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z,
		Parent = holder,
	})
	Util.Corner(math.floor(size * 0.12), outer)
	Util.Gradient({ rank.Color, rank.Color2 }, 90, outer)
	Util.Stroke(Util.Shade(rank.Color, 0.5), math.max(2, size * 0.03), 0, outer)
	local inner = New("Frame", {
		Size = UDim2.fromScale(0.72, 0.72),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Util.Shade(rank.Color2, -0.4),
		ZIndex = z + 1,
		Parent = outer,
	})
	Util.Corner(math.floor(size * 0.08), inner)
	Util.Stroke(rank.Color, math.max(1, size * 0.015), 0.3, inner)
	local icon = Util.Label({
		Text = rank.Icon,
		Size = UDim2.fromScale(0.6, 0.6),
		Position = UDim2.fromScale(0.5, 0.46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(size * 0.34),
		Font = Fonts.Black,
		TextColor3 = rank.Color,
		ZIndex = z + 3,
		Parent = holder,
	})
	New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Thickness = 2, Parent = icon })
	if rank.Division then
		local div = Util.Label({
			Text = rank.Division,
			Size = UDim2.fromOffset(size * 0.5, size * 0.2),
			Position = UDim2.fromScale(0.5, 0.92),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0,
			BackgroundColor3 = Util.Shade(rank.Color2, -0.5),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = math.floor(size * 0.13),
			Font = Fonts.Black,
			TextColor3 = rank.Color,
			ZIndex = z + 4,
			Parent = holder,
		})
		Util.Round(div)
		Util.Stroke(rank.Color, 2, 0.2, div)
	end
	return holder, rank
end

function Competitive.new(ctx)
	local screen = ScreenBase.new(ctx, "Competitive")
	local frame = screen.Frame
	local State = ctx.State
	screen.AddHeader("COMPETITIVE", "Ranked Sit & Go  •  6 players  •  climb the ladder")

	-- Left: rank panel -----------------------------------------------------------------
	local rankPanel = Components.Panel({
		Size = UDim2.fromOffset(480, 660),
		Position = UDim2.fromOffset(40, 196),
		Color = Colors.Panel,
		Parent = frame,
	})
	local rankGlow = New("Frame", {
		Size = UDim2.fromOffset(270, 270), Position = UDim2.fromOffset(240, 148), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Colors.White, BackgroundTransparency = 0.88, Parent = rankPanel,
	})
	Util.Round(rankGlow)
	local rankTint = New("Frame", {
		Size = UDim2.new(1, 0, 0, 380), BackgroundColor3 = Colors.White, BackgroundTransparency = 0.82, Parent = rankPanel,
	})
	Util.Corner(16, rankTint)
	local rankTintGrad = Util.Gradient({ Colors.White, Colors.White }, 90, rankTint, NumberSequence.new(0.4, 1))
	local _rtg = rankTintGrad
	local emblemSlot = New("Frame", {
		Size = UDim2.fromOffset(220, 220),
		Position = UDim2.fromOffset(240, 30),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = rankPanel,
	})
	local rankTitle = Util.Label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 256),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 38,
		Font = Fonts.Black,
		Parent = rankPanel,
	})
	local rpLabel = Util.Label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 300),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 18,
		Font = Fonts.Bold,
		TextColor3 = Colors.TextDim,
		Parent = rankPanel,
	})
	local _, rpBar = Components.ProgressBar({
		Size = UDim2.fromOffset(380, 14),
		Position = UDim2.fromOffset(50, 336),
		Parent = rankPanel,
	})
	local nextLabel = Util.Label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 356),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 14,
		Font = Fonts.Medium,
		TextColor3 = Colors.TextMuted,
		Parent = rankPanel,
	})
	-- Ladder
	local ladder = New("Frame", {
		Size = UDim2.new(1, -40, 0, 250),
		Position = UDim2.fromOffset(20, 392),
		BackgroundTransparency = 1,
		Parent = rankPanel,
	})
	Util.List(Enum.FillDirection.Vertical, 4, ladder)
	local ladderRows = {}
	for i = #Ranks.Tiers, 1, -1 do
		local tier = Ranks.Tiers[i]
		local row = New("Frame", {
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundColor3 = Colors.Panel2,
			BackgroundTransparency = 0.4,
			LayoutOrder = #Ranks.Tiers - i,
			Parent = ladder,
		})
		Util.Corner(8, row)
		local stroke = Util.Stroke(tier.Color, 2, 1, row)
		Util.Label({
			Text = tier.Icon .. "  " .. string.upper(tier.Name),
			Size = UDim2.new(0.6, 0, 1, 0),
			Position = UDim2.fromOffset(14, 0),
			TextSize = 15,
			Font = Fonts.Black,
			TextColor3 = tier.Color,
			Parent = row,
		})
		Util.Label({
			Text = Format.Commas(tier.Min) .. "+ RP",
			Size = UDim2.new(0.4, -14, 1, 0),
			Position = UDim2.new(0.6, 0, 0, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 13,
			Font = Fonts.Bold,
			TextColor3 = Colors.TextDim,
			Parent = row,
		})
		local you = Util.Label({
			Text = "YOU", Size = UDim2.fromOffset(44, 20), Position = UDim2.new(0.5, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 0, BackgroundColor3 = tier.Color, TextColor3 = Color3.fromRGB(16, 16, 24), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 11, Font = Fonts.Black, Visible = false, Parent = row,
		})
		Util.Round(you)
		ladderRows[i] = { Row = row, Stroke = stroke, You = you }
	end

	-- Right: format / prizes ---------------------------------------------------------------
	local info = Components.Panel({
		Size = UDim2.fromOffset(1000, 420),
		Position = UDim2.fromOffset(560, 196),
		Parent = frame,
	})
	Util.Label({
		Text = "RANKED SIT & GO",
		Size = UDim2.fromOffset(600, 40),
		Position = UDim2.fromOffset(32, 24),
		TextSize = 32,
		Font = Fonts.Black,
		Parent = info,
	})
	local facts = {
		{ "👥", "6 PLAYERS", "Bots fill empty seats after " .. C.QueueFillTime .. "s" },
		{ "◆", Format.Commas(C.StartingStack) .. " CHIPS", "Same starting stack for all" },
		{ "⏱", "BLINDS UP", "Every " .. C.LevelDuration .. " seconds" },
		{ "⌛", C.TurnTime .. "s TURNS", "Think fast - the clock is ticking" },
	}
	for i, f in facts do
		local card = Components.Panel({
			Size = UDim2.fromOffset(222, 112),
			Position = UDim2.fromOffset(32 + (i - 1) * 236, 80),
			Color = Colors.Panel2,
			Parent = info,
		})
		local tile = New("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(14, 12), BackgroundColor3 = Util.Shade(Colors.Gold, -0.7), Parent = card })
		Util.Corner(10, tile)
		Util.Stroke(Colors.Gold, 1.5, 0.5, tile)
		Util.Label({ Text = f[1], Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = Fonts.Black, TextColor3 = Colors.Gold, Parent = tile })
		Util.Label({ Text = f[2], Size = UDim2.fromOffset(200, 24), Position = UDim2.fromOffset(14, 54), TextSize = 18, Font = Fonts.Black, Parent = card })
		Util.Label({ Text = f[3], Size = UDim2.fromOffset(200, 32), Position = UDim2.fromOffset(14, 76), TextSize = 13, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Font = Fonts.Medium, TextColor3 = Colors.TextDim, Parent = card })
	end
	-- prizes
	Util.Label({ Text = "PRIZES", Size = UDim2.fromOffset(300, 24), Position = UDim2.fromOffset(32, 212), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = info })
	local placeColors = { Colors.Gold, Color3.fromRGB(210, 220, 235), Color3.fromRGB(215, 140, 80) }
	for i = 1, 3 do
		local p = Components.Panel({
			Size = UDim2.fromOffset(140, 120),
			Position = UDim2.fromOffset(32 + (i - 1) * 152, 244),
			Color = Util.Shade(placeColors[i], -0.75),
			StrokeColor = placeColors[i],
			Parent = info,
		})
		Util.Label({ Text = Format.Ordinal(i), Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 10), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 38, Font = Fonts.Black, TextColor3 = placeColors[i], Parent = p })
		Util.Label({ Text = Config.CurrencyIcon .. " " .. Format.Commas(C.EntryFee * C.Payouts[i]), Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 60), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 19, Font = Fonts.Black, Parent = p })
		Util.Label({ Text = "+" .. C.RatingByPlace[i] .. " RP", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 88), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Bold, TextColor3 = Colors.Green, Parent = p })
	end
	-- RP table for the rest
	Util.Label({ Text = "RP BY FINISH", Size = UDim2.fromOffset(300, 24), Position = UDim2.fromOffset(520, 212), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = info })
	local rpTable = New("Frame", { Size = UDim2.fromOffset(440, 120), Position = UDim2.fromOffset(520, 244), BackgroundTransparency = 1, Parent = info })
	local grid = New("UIGridLayout", { CellSize = UDim2.fromOffset(140, 36), CellPadding = UDim2.fromOffset(10, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = rpTable })
	local _g = grid
	for place, delta in C.RatingByPlace do
		local cell = New("Frame", { BackgroundColor3 = Colors.Panel2, LayoutOrder = place, Parent = rpTable })
		Util.Corner(8, cell)
		Util.Label({ Text = Format.Ordinal(place), Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(12, 0), TextSize = 16, Font = Fonts.Black, Parent = cell })
		Util.Label({
			Text = (delta > 0 and "+" or "") .. delta,
			Size = UDim2.new(0.5, -12, 1, 0),
			Position = UDim2.fromScale(0.5, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 16,
			Font = Fonts.Black,
			TextColor3 = delta > 0 and Colors.Green or Colors.Red,
			Parent = cell,
		})
	end
	Util.Label({
		Text = "Higher ranks gain a little less and lose a little more. Bronze has loss protection.",
		Size = UDim2.fromOffset(440, 36),
		Position = UDim2.fromOffset(520, 340),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 13,
		Font = Fonts.Medium,
		TextColor3 = Colors.TextMuted,
		Parent = info,
	})

	-- Find match panel ----------------------------------------------------------------------
	local playPanel = Components.Panel({
		Size = UDim2.fromOffset(480, 224),
		Position = UDim2.fromOffset(1080, 632),
		Color = Color3.fromRGB(46, 26, 80),
		StrokeColor = Colors.Gold,
		Parent = frame,
	})
	Util.Label({ Text = "ENTRY FEE", Size = UDim2.fromOffset(200, 20), Position = UDim2.fromOffset(28, 22), TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = playPanel })
	Util.Label({
		Text = Config.CurrencyIcon .. " " .. Format.Commas(C.EntryFee),
		Size = UDim2.fromOffset(300, 40),
		Position = UDim2.fromOffset(28, 44),
		TextSize = 34,
		Font = Fonts.Black,
		TextColor3 = Colors.Gold,
		Parent = playPanel,
	})
	Util.Label({
		Text = "1ST PRIZE", Size = UDim2.fromOffset(200, 20), Position = UDim2.new(1, -28, 0, 22), AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = playPanel,
	})
	Util.Label({
		Text = Config.CurrencyIcon .. " " .. Format.Commas(C.EntryFee * C.Payouts[1]), Size = UDim2.fromOffset(220, 40), Position = UDim2.new(1, -28, 0, 44), AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 34, Font = Fonts.Black, TextColor3 = Color3.fromRGB(110, 235, 160), Parent = playPanel,
	})
	local queueInfo = Util.Label({
		Text = "Top 3 paid  •  +" .. C.RatingByPlace[1] .. " RP for the win",
		Size = UDim2.new(1, -56, 0, 20),
		Position = UDim2.fromOffset(28, 90),
		TextSize = 14,
		Font = Fonts.Bold,
		TextColor3 = Color3.fromRGB(200, 180, 240),
		RichText = true,
		Parent = playPanel,
	})
	local findBtn = Components.Button({
		Text = "FIND MATCH",
		Icon = "⚔",
		Size = UDim2.new(1, -56, 0, 72),
		Position = UDim2.new(0, 28, 1, -92),
		Color = Colors.Gold,
		TextColor = Color3.fromRGB(45, 25, 0),
		TextSize = 28,
		Parent = playPanel,
	})

	-- Recent matches ------------------------------------------------------------------------
	local history = Components.Panel({
		Size = UDim2.fromOffset(504, 224),
		Position = UDim2.fromOffset(560, 632),
		Parent = frame,
	})
	Util.Label({ Text = "RECENT MATCHES", Size = UDim2.fromOffset(300, 24), Position = UDim2.fromOffset(22, 14), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = history })
	local historyList = New("ScrollingFrame", {
		Size = UDim2.new(1, -30, 1, -52),
		Position = UDim2.fromOffset(16, 44),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = history,
	})
	Util.List(Enum.FillDirection.Vertical, 6, historyList)

	-- Queue overlay -------------------------------------------------------------------------
	local overlay = New("Frame", {
		Name = "Queue",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Visible = false,
		ZIndex = 100,
		Parent = frame,
	})
	local qCard = Components.Panel({
		Size = UDim2.fromOffset(560, 420),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = Colors.Panel,
		StrokeColor = Colors.Gold,
		StrokeThickness = 2,
		ZIndex = 101,
		Parent = overlay,
	})
	local spinner = New("Frame", {
		Size = UDim2.fromOffset(110, 110),
		Position = UDim2.fromOffset(280, 34),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		ZIndex = 102,
		Parent = qCard,
	})
	local spinRing = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 102, Parent = spinner })
	Util.Round(spinRing)
	local spinStroke = New("UIStroke", { Thickness = 6, Color = Color3.new(1, 1, 1), Parent = spinRing })
	local spinGrad = Util.Gradient(
		{ Colors.Gold, Colors.Purple },
		0,
		spinStroke,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) })
	)
	Util.Label({ Text = "♠", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 52, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 103, Parent = spinner })
	Util.Label({ Text = "SEARCHING FOR PLAYERS", Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 160), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 28, Font = Fonts.Black, ZIndex = 102, Parent = qCard })
	local qTime = Util.Label({ Text = "0:00", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 198), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 24, Font = Fonts.Bold, TextColor3 = Colors.Gold, ZIndex = 102, Parent = qCard })
	local qStatus = Util.Label({ Text = "", Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 232), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, TextWrapped = true, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 102, Parent = qCard })
	local seatsRow = New("Frame", { Size = UDim2.fromOffset(6 * 46, 36), Position = UDim2.fromOffset(280, 268), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 102, Parent = qCard })
	Util.List(Enum.FillDirection.Horizontal, 10, seatsRow, Enum.HorizontalAlignment.Center)
	local seatDots = {}
	for i = 1, C.Seats do
		local d = New("Frame", { Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Colors.Panel3, LayoutOrder = i, ZIndex = 102, Parent = seatsRow })
		Util.Round(d)
		Util.Stroke(Colors.Stroke, 2, 0, d)
		seatDots[i] = d
	end
	local cancelBtn = Components.Button({
		Text = "CANCEL",
		Size = UDim2.fromOffset(240, 52),
		Position = UDim2.new(0.5, 0, 1, -24),
		AnchorPoint = Vector2.new(0.5, 1),
		Color = Colors.Red,
		TextSize = 20,
		ZIndex = 103,
		Parent = qCard,
		OnClick = function()
			local res = State.Invoke("CancelQueue")
			if res and res.Ok then
				ctx.Toast.Show("Left the queue. Entry fee refunded.", "info")
			end
		end,
	})
	local _c = cancelBtn

	local alive = false
	local function setQueue(q)
		local inQueue = q and q.InQueue
		if inQueue and not overlay.Visible then
			overlay.Visible = true
			qCard.Position = UDim2.fromScale(0.5, 0.6)
			Tween(qCard, 0.35, { Position = UDim2.fromScale(0.5, 0.52) }, Enum.EasingStyle.Back)
		elseif not inQueue then
			overlay.Visible = false
		end
		if inQueue then
			qTime.Text = Format.Time(q.Elapsed or 0)
			for i, d in seatDots do
				local filled = i <= (q.Count or 1)
				d.BackgroundColor3 = filled and Colors.Gold or Colors.Panel3
			end
			if (q.FillIn or 0) > 0 then
				qStatus.Text = string.format("%d / %d players found  •  bots join in %ds", q.Count or 1, q.Needed or 6, math.ceil(q.FillIn))
			else
				qStatus.Text = "Filling empty seats with ranked bots..."
			end
		end
	end
	State.QueueChanged:Connect(setQueue)

	findBtn.Face.Activated:Connect(function()
		local res = State.Invoke("QueueCompetitive")
		if not res or not res.Ok then
			ctx.Toast.Show(res and res.Error or "Could not queue.", "error")
		end
	end)

	local emblem
	local function render(data)
		if not data then
			return
		end
		if emblem then
			emblem:Destroy()
		end
		local rank
		emblem, rank = Competitive.Emblem(emblemSlot, 220, data.Rating, 3)
		rankTitle.Text = string.upper(rank.Display)
		rankTitle.TextColor3 = rank.Color
		rankGlow.BackgroundColor3 = rank.Color
		rankTint.BackgroundColor3 = rank.Color
		rpLabel.Text = string.format("%s RP   •   Peak %s", Format.Commas(data.Rating), Format.Commas(data.PeakRating))
		rpBar.Set(rank.Progress, true)
		rpBar.SetColors({ rank.Color, Util.Shade(rank.Color2, 0.2) })
		if rank.NextRP then
			nextLabel.Text = string.format("%d RP to next division", rank.NextRP - data.Rating)
		else
			nextLabel.Text = "You've reached the top tier. Legendary."
		end
		for i, r in ladderRows do
			local on = i == rank.TierIndex
			r.Stroke.Transparency = on and 0 or 1
			r.Row.BackgroundTransparency = on and 0 or 0.4
			r.You.Visible = on
		end
		Util.Clear(historyList)
		if #data.MatchHistory == 0 then
			local empty = New("Frame", { Size = UDim2.new(1, -8, 0, 150), BackgroundTransparency = 1, Parent = historyList })
			Util.Label({ Text = "⚔", Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 10), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 44, Font = Fonts.Black, TextColor3 = Colors.Stroke, Parent = empty })
			Util.Label({ Text = "No ranked matches yet", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 72), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = empty })
			Util.Label({ Text = "Your results and RP changes will show up here.", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 98), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, Parent = empty })
		end
		for i, m in data.MatchHistory do
			local row = New("Frame", { Size = UDim2.new(1, -8, 0, 38), BackgroundColor3 = Colors.Panel2, BackgroundTransparency = 0.2, LayoutOrder = i, Parent = historyList })
			Util.Corner(10, row)
			local col = m.Place == 1 and Colors.Gold or (m.Place == 2 and Color3.fromRGB(210, 220, 235) or (m.Place == 3 and Color3.fromRGB(215, 140, 80) or Colors.TextMuted))
			local badge = Util.Label({
				Text = Format.Ordinal(m.Place), Size = UDim2.fromOffset(48, 26), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 0, BackgroundColor3 = Util.Shade(col, -0.6), TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 14, Font = Fonts.Black, Parent = row,
			})
			Util.Round(badge)
			Util.Stroke(col, 1.5, 0.3, badge)
			Util.Label({ Text = "of " .. m.Entrants .. (m.Hands and ("  •  " .. m.Hands .. " hands") or ""), Size = UDim2.fromOffset(150, 38), Position = UDim2.fromOffset(66, 0), TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, Parent = row })
			Util.Label({
				Text = m.Payout > 0 and (Config.CurrencyIcon .. " +" .. Format.Commas(m.Payout)) or "",
				Size = UDim2.fromOffset(130, 38), Position = UDim2.fromOffset(220, 0), TextSize = 15, Font = Fonts.Black, TextColor3 = Colors.GoldLight, Parent = row,
			})
			local delta = Util.Label({
				Text = (m.Delta >= 0 and "+" or "") .. m.Delta .. " RP",
				Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X,
				Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 0,
				BackgroundColor3 = m.Delta >= 0 and Util.Shade(Colors.Green, -0.65) or Util.Shade(Colors.Red, -0.65),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 14,
				Font = Fonts.Black,
				TextColor3 = m.Delta >= 0 and Colors.Green or Colors.Red,
				Parent = row,
			})
			Util.Round(delta)
			New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = delta })
		end
		findBtn.SetEnabled(data.Chips >= C.EntryFee)
	end
	State.DataChanged:Connect(function(data)
		if alive then
			render(data)
		end
	end)

	function screen.OnShow()
		alive = true
		render(State.Data)
		setQueue(State.Queue)
		task.spawn(function()
			local lobby = State.Invoke("GetLobby")
			if lobby and lobby.Competitive then
				queueInfo.Text = string.format('Top 3 paid  •  <font color="#3AC876">●</font> %d in queue  •  %d live', lobby.Competitive.Queued or 0, lobby.Competitive.LiveMatches or 0)
			end
		end)
		task.spawn(function()
			while alive do
				spinGrad.Rotation = (spinGrad.Rotation + 6) % 360
				task.wait()
			end
		end)
	end
	function screen.OnHide()
		alive = false
	end
	return screen
end

return Competitive
