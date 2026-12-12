--[[
	Casual
	Stake selection for cash games: one row per stake with blinds, buy-in
	range, live player counts and level locks, plus a buy-in modal with a
	slider and a Quick Play shortcut.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local Sound = require(UI.Sound)
local ChipView = require(UI.ChipView)

local ScreenBase = require(script.Parent.ScreenBase)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Casual = {}

function Casual.new(ctx)
	local screen = ScreenBase.new(ctx, "Casual")
	local frame = screen.Frame
	local State = ctx.State
	screen.AddHeader("CASUAL TABLES", "No-Limit Texas Hold'em cash games  •  6-max  •  cash out any time")

	local joining = false
	local function join(stake, amount)
		if joining then
			return
		end
		joining = true
		ctx.ShowLoading("Finding you a seat...")
		local res = State.Invoke("JoinCasual", stake.Id, amount)
		ctx.HideLoading()
		joining = false
		if not res or not res.Ok then
			ctx.Toast.Show(res and res.Error or "Could not join.", "error")
		end
		-- the TableState event routes us to the table screen
	end

	local function openBuyIn(stake)
		local data = State.Data
		if not data then
			return
		end
		local maxAffordable = math.min(stake.MaxBuyIn, data.Chips)
		if maxAffordable < stake.MinBuyIn then
			ctx.Toast.Show(string.format("You need at least %s chips for %s.", Format.Commas(stake.MinBuyIn), stake.Name), "error")
			return
		end
		local accent = stake.Color
		local modal = Components.Modal(ctx.Layers.Overlay, { Size = Vector2.new(760, 572), Accent = accent })
		local panel, body = modal.Frame, modal.Body

		-- Header: stake identity --------------------------------------------------------------
		local band = New("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = accent, BackgroundTransparency = 0.7, ZIndex = 202, Parent = panel })
		Util.Corner(16, band)
		Util.Gradient({ Colors.White, Colors.White }, 90, band, NumberSequence.new(0, 1))
		Util.Label({
			Text = stake.Icon, Size = UDim2.fromOffset(200, 200), Position = UDim2.new(1, -40, 0, -40), AnchorPoint = Vector2.new(1, 0), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 190, Font = Fonts.Black, TextColor3 = Colors.White, TextTransparency = 0.93, Rotation = 12, ZIndex = 202, Parent = panel,
		})
		local icon = New("Frame", { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(28, 28), BackgroundColor3 = Colors.White, ZIndex = 203, Parent = panel })
		Util.Corner(16, icon)
		Util.Gradient({ Util.Shade(accent, 0.2), Util.Shade(accent, -0.4) }, 90, icon)
		Util.Stroke(Util.Shade(accent, 0.4), 2, 0.2, icon)
		Util.Label({ Text = stake.Icon, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 34, Font = Fonts.Black, ZIndex = 204, Parent = icon })
		Util.Label({ Text = "BUY IN", Size = UDim2.fromOffset(400, 16), Position = UDim2.fromOffset(108, 30), TextSize = 13, Font = Fonts.Black, TextColor3 = Util.Shade(accent, 0.45), ZIndex = 203, Parent = panel })
		Util.Label({ Text = string.upper(stake.Name), Size = UDim2.fromOffset(480, 40), Position = UDim2.fromOffset(106, 46), TextSize = 34, Font = Fonts.Black, ZIndex = 203, Parent = panel })
		local facts = New("Frame", { Size = UDim2.fromOffset(600, 26), Position = UDim2.fromOffset(28, 104), BackgroundTransparency = 1, ZIndex = 203, Parent = panel })
		Util.List(Enum.FillDirection.Horizontal, 8, facts)
		for i, f in {
			"Blinds " .. Format.Commas(stake.SmallBlind) .. " / " .. Format.Commas(stake.BigBlind),
			"Buy-in " .. Format.Short(stake.MinBuyIn) .. " – " .. Format.Short(stake.MaxBuyIn),
			"No-Limit  •  6-max",
		} do
			local pill = Util.Label({
				Text = f, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.4, BackgroundColor3 = Color3.new(0, 0, 0),
				TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextDim, LayoutOrder = i, ZIndex = 204, Parent = facts,
			})
			Util.Round(pill)
			New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = pill })
		end

		-- Stage: felt oval with a chip stack and the amount ---------------------------------------
		local stage = New("Frame", { Size = UDim2.new(1, 0, 0, 170), Position = UDim2.fromOffset(0, 126), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = 210, Parent = body })
		Util.Corner(18, stage)
		Util.Gradient({ Color3.fromRGB(28, 110, 70), Color3.fromRGB(10, 46, 32) }, 90, stage)
		Util.Stroke(Color3.fromRGB(90, 60, 30), 3, 0.2, stage)
		local spot = New("Frame", { Size = UDim2.fromOffset(520, 220), Position = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Colors.White, BackgroundTransparency = 0.92, ZIndex = 210, Parent = stage })
		Util.Round(spot)
		local stackArea = New("Frame", { Size = UDim2.fromOffset(180, 150), Position = UDim2.fromOffset(20, 10), BackgroundTransparency = 1, ZIndex = 211, Parent = stage })
		local amountLabel = Util.Label({
			Text = "", Size = UDim2.fromOffset(440, 64), Position = UDim2.fromOffset(210, 30), TextSize = 56, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 212, Parent = stage,
		})
		New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.5, Parent = amountLabel })
		local depthRow = New("Frame", { Size = UDim2.fromOffset(440, 28), Position = UDim2.fromOffset(212, 102), BackgroundTransparency = 1, ZIndex = 212, Parent = stage })
		Util.List(Enum.FillDirection.Horizontal, 8, depthRow)
		local bbPill = Util.Label({
			Text = "", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.35, BackgroundColor3 = Color3.new(0, 0, 0),
			TextSize = 14, Font = Fonts.Black, LayoutOrder = 1, ZIndex = 213, Parent = depthRow,
		})
		Util.Round(bbPill)
		New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = bbPill })
		local depthPill = Util.Label({
			Text = "", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.2,
			TextSize = 13, Font = Fonts.Black, TextColor3 = Color3.fromRGB(16, 20, 14), LayoutOrder = 2, ZIndex = 213, Parent = depthRow,
		})
		Util.Round(depthPill)
		New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = depthPill })

		local shownChips = -1
		local function drawStack(fraction)
			-- 1 to 3 columns, up to 10 chips each, scaled by how much of the max you're bringing
			local total = math.clamp(math.floor(fraction * 24 + 3), 3, 27)
			if total == shownChips then
				return
			end
			shownChips = total
			Util.Clear(stackArea)
			local cols = math.min(3, math.ceil(total / 9))
			local left = total
			for c = 1, cols do
				local n = math.min(9, math.ceil(left / (cols - c + 1)))
				left -= n
				local cx = 90 + (c - (cols + 1) / 2) * 46
				local cy = (c == 2) and 118 or 128
				for k = 1, n do
					local chip = ChipView.Chip(stackArea, 42, data.Equipped and data.Equipped.ChipSet, 212 + k + (c == 2 and 0 or 10))
					chip.Position = UDim2.fromOffset(cx, cy - (k - 1) * 7)
				end
			end
		end

		-- Slider + presets ------------------------------------------------------------------------
		local default = math.min(maxAffordable, math.max(stake.MinBuyIn, math.floor(stake.MaxBuyIn * 0.5)))
		local amount = default
		local presetButtons = {}
		local presets = {
			{ "MIN", stake.MinBuyIn },
			{ "50 BB", stake.BigBlind * 50 },
			{ "100 BB", stake.BigBlind * 100 },
			{ "MAX", maxAffordable },
		}
		for _, pr in presets do
			pr[2] = math.clamp(pr[2], stake.MinBuyIn, maxAffordable)
		end
		local walletLabel, sitBtn
		local function update(v)
			amount = math.floor(v)
			local bb = amount // stake.BigBlind
			amountLabel.Text = Config.CurrencyIcon .. " " .. Format.Commas(amount)
			bbPill.Text = bb .. " BIG BLINDS"
			bbPill.TextColor3 = Util.Shade(accent, 0.5)
			local depth, dColor
			if bb < 40 then
				depth, dColor = "SHORT STACK", Colors.Orange
			elseif bb <= 110 then
				depth, dColor = "STANDARD", Colors.Green
			else
				depth, dColor = "DEEP STACK", Colors.Cyan
			end
			depthPill.Text = depth
			depthPill.BackgroundColor3 = dColor
			drawStack((amount - stake.MinBuyIn) / math.max(1, stake.MaxBuyIn - stake.MinBuyIn))
			for i, b in presetButtons do
				local on = presets[i][2] == amount
				b.SetColor(on and accent or Colors.Panel3)
			end
			if walletLabel then
				walletLabel.Text = string.format('Wallet  %s %s   →   <font color="#%s">%s %s after buy-in</font>', Config.CurrencyIcon, Format.Commas(data.Chips), Util.Hex(Colors.Text), Config.CurrencyIcon, Format.Commas(data.Chips - amount))
			end
			if sitBtn then
				sitBtn.SetText("SIT DOWN  •  " .. Config.CurrencyIcon .. " " .. Format.Commas(amount))
			end
		end
		local _, sliderApi = Components.Slider({
			Size = UDim2.new(1, -20, 0, 16),
			Position = UDim2.fromOffset(10, 318),
			Min = stake.MinBuyIn,
			Max = maxAffordable,
			Step = stake.BigBlind,
			Value = default,
			Color = accent,
			ZIndex = 210,
			Parent = body,
			OnChanged = update,
		})
		for _, side in { { "MIN  " .. Format.Commas(stake.MinBuyIn), 0, Enum.TextXAlignment.Left }, { "MAX  " .. Format.Commas(maxAffordable), 1, Enum.TextXAlignment.Right } } do
			Util.Label({
				Text = side[1], Size = UDim2.new(0.5, -10, 0, 16), Position = UDim2.new(side[2], side[2] == 0 and 10 or -10, 0, 342),
				AnchorPoint = Vector2.new(side[2], 0), TextXAlignment = side[3], TextSize = 12, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 210, Parent = body,
			})
		end
		local presetRow = New("Frame", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 370), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
		Util.List(Enum.FillDirection.Horizontal, 10, presetRow)
		for i, pr in presets do
			presetButtons[i] = Components.Button({
				Text = pr[1], Size = UDim2.new(0.25, -8, 0, 40), Color = Colors.Panel3, TextSize = 15, Depth = 3, LayoutOrder = i, ZIndex = 211, Parent = presetRow,
				OnClick = function()
					sliderApi.Set(pr[2], true)
				end,
			})
		end
		walletLabel = Util.Label({
			Text = "", RichText = true, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 422), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 210, Parent = body,
		})
		sitBtn = Components.Button({
			Text = "SIT DOWN",
			Icon = "♠",
			Size = UDim2.new(1, 0, 0, 64),
			Position = UDim2.new(0, 0, 1, -68),
			Color = Colors.Green,
			TextSize = 24,
			ZIndex = 211,
			Parent = body,
			OnClick = function()
				modal.Close()
				join(stake, amount)
			end,
		})
		update(default)
	end

	-- Stake rows -------------------------------------------------------------------
	local list = New("ScrollingFrame", {
		Size = UDim2.fromOffset(1520, 660),
		Position = UDim2.fromOffset(40, 192),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Colors.Stroke,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = frame,
	})
	Util.List(Enum.FillDirection.Vertical, 12, list)
	New("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingRight = UDim.new(0, 14), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), Parent = list })

	-- The stake Quick Play would choose: highest unlocked stake you can buy into twice.
	local function pickStake()
		local data = State.Data
		if not data then
			return nil
		end
		local pick
		for _, stake in Config.CasualStakes do
			if data.Level >= stake.UnlockLevel and data.Chips >= stake.MinBuyIn * 2 then
				pick = stake
			end
		end
		if not pick then
			local first = Config.CasualStakes[1]
			if data.Chips >= first.MinBuyIn then
				pick = first
			end
		end
		return pick
	end

	local ROW_H = 118
	local rows = {}
	for i, stake in Config.CasualStakes do
		local row = New("Frame", {
			Name = stake.Id,
			Size = UDim2.new(1, -10, 0, ROW_H),
			BackgroundColor3 = Color3.new(1, 1, 1),
			LayoutOrder = i,
			ClipsDescendants = true,
			Parent = list,
		})
		Util.Corner(18, row)
		Util.Gradient({ Util.Shade(stake.Color, -0.62), Color3.fromRGB(22, 25, 40), Color3.fromRGB(18, 20, 32) }, 0, row)
		local stroke = Util.Stroke(Util.Shade(stake.Color, -0.25), 1.5, 0.45, row)
		New("Frame", { Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = stake.Color, BorderSizePixel = 0, ZIndex = 2, Parent = row })
		-- big faint suit watermark on the right
		Util.Label({
			Text = stake.Icon, Size = UDim2.fromOffset(260, 260), Position = UDim2.new(1, -250, 0.5, 10), AnchorPoint = Vector2.new(0.5, 0.5),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 240, Font = Fonts.Black, TextColor3 = stake.Color,
			TextTransparency = 0.9, Rotation = -14, ZIndex = 1, Parent = row,
		})

		local iconBg = New("Frame", {
			Size = UDim2.fromOffset(82, 82), Position = UDim2.new(0, 26, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = stake.Color, ZIndex = 2, Parent = row,
		})
		Util.Corner(20, iconBg)
		Util.Gradient({ Util.Shade(stake.Color, 0.3), Util.Shade(stake.Color, -0.35) }, 90, iconBg)
		Util.Stroke(Color3.new(1, 1, 1), 2, 0.55, iconBg)
		Util.Label({ Text = stake.Icon, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 46, Font = Fonts.Black, ZIndex = 3, Parent = iconBg })

		-- name + tags
		local titleRow = New("Frame", { Size = UDim2.fromOffset(560, 34), Position = UDim2.fromOffset(128, 18), BackgroundTransparency = 1, ZIndex = 2, Parent = row })
		Util.List(Enum.FillDirection.Horizontal, 10, titleRow, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		Util.Label({ Text = string.upper(stake.Name), Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, TextSize = 27, Font = Fonts.Black, LayoutOrder = 1, ZIndex = 3, Parent = titleRow })
		local recTag = Util.Label({
			Text = "★ RECOMMENDED", Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0,
			BackgroundColor3 = Colors.Gold, TextColor3 = Color3.fromRGB(45, 28, 0), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 11, Font = Fonts.Black, LayoutOrder = 2, Visible = false, ZIndex = 3, Parent = titleRow,
		})
		Util.Round(recTag)
		New("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), Parent = recTag })
		Util.Label({
			Text = stake.Description, Size = UDim2.fromOffset(480, 22), Position = UDim2.fromOffset(128, 54),
			TextSize = 16, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 2, Parent = row,
		})
		local status = Util.Label({
			Text = "", Size = UDim2.fromOffset(480, 20), Position = UDim2.fromOffset(128, 80),
			TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, RichText = true, ZIndex = 2, Parent = row,
		})

		-- stat boxes
		local function statBox(x, w, title)
			local box = New("Frame", {
				Size = UDim2.fromOffset(w, 76), Position = UDim2.new(0, x, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.fromRGB(8, 10, 18), BackgroundTransparency = 0.35, ZIndex = 2, Parent = row,
			})
			Util.Corner(12, box)
			Util.Stroke(Colors.Stroke, 1, 0.6, box)
			Util.Label({ Text = title, Size = UDim2.new(1, -28, 0, 16), Position = UDim2.fromOffset(14, 12), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = box })
			local value = Util.Label({ Text = "", Size = UDim2.new(1, -28, 0, 32), Position = UDim2.fromOffset(14, 32), TextSize = 23, Font = Fonts.Black, ZIndex = 3, Parent = box })
			return box, value
		end
		local _, blinds = statBox(636, 184, "BLINDS")
		blinds.Text = Format.Short(stake.SmallBlind) .. " / " .. Format.Short(stake.BigBlind)
		local _, buyin = statBox(832, 232, "BUY-IN")
		buyin.Text = Config.CurrencyIcon .. " " .. Format.Short(stake.MinBuyIn) .. " – " .. Format.Short(stake.MaxBuyIn)
		buyin.TextColor3 = Colors.GoldLight
		local seatsBox, seatsValue = statBox(1076, 172, "NEXT TABLE")
		seatsValue.Visible = false
		local dots = New("Frame", { Size = UDim2.new(1, -28, 0, 22), Position = UDim2.fromOffset(14, 38), BackgroundTransparency = 1, ZIndex = 3, Parent = seatsBox })
		Util.List(Enum.FillDirection.Horizontal, 6, dots, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		local dotViews = {}
		for d = 1, Config.MaxSeats do
			local dot = New("Frame", { Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(40, 46, 70), LayoutOrder = d, ZIndex = 4, Parent = dots })
			Util.Round(dot)
			dotViews[d] = dot
		end
		local seatsText = Util.Label({ Text = "", Size = UDim2.fromOffset(60, 22), LayoutOrder = 99, TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 4, Parent = dots })

		local joinBtn = Components.Button({
			Text = "JOIN",
			Icon = "▶",
			Size = UDim2.fromOffset(210, 64),
			Position = UDim2.new(1, -28, 0.5, -3),
			AnchorPoint = Vector2.new(1, 0.5),
			Color = stake.Color,
			TextSize = 24,
			ZIndex = 4,
			Parent = row,
			OnClick = function()
				openBuyIn(stake)
			end,
		})

		-- locked state: dim the row and swap the join button for a level requirement
		local veil = New("Frame", {
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 5, 10), BackgroundTransparency = 0.4, Visible = false, ZIndex = 10, Parent = row,
		})
		local lockPill = New("Frame", {
			Size = UDim2.fromOffset(210, 64), Position = UDim2.new(1, -28, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			BackgroundColor3 = Color3.fromRGB(14, 16, 26), Visible = false, ZIndex = 11, Parent = row,
		})
		Util.Corner(12, lockPill)
		Util.Stroke(stake.Color, 1.5, 0.4, lockPill)
		Util.Label({
			Text = "🔒 LEVEL " .. stake.UnlockLevel, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 8),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = Fonts.Black, ZIndex = 12, Parent = lockPill,
		})
		local lockSub = Util.Label({
			Text = "", Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 38),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 12, Parent = lockPill,
		})

		row.MouseEnter:Connect(function()
			Tween(stroke, 0.15, { Transparency = 0, Color = stake.Color })
		end)
		row.MouseLeave:Connect(function()
			Tween(stroke, 0.15, { Transparency = 0.45, Color = Util.Shade(stake.Color, -0.25) })
		end)
		rows[stake.Id] = {
			Row = row, Status = status, Veil = veil, LockPill = lockPill, LockSub = lockSub, Join = joinBtn, Stake = stake,
			Rec = recTag, Dots = dotViews, SeatsText = seatsText, Info = nil,
		}
	end

	-- Paints a row from the player's data and the last lobby info.
	local function paintRow(r)
		local data = State.Data
		local stake = r.Stake
		local locked = data ~= nil and data.Level < stake.UnlockLevel
		local broke = data ~= nil and data.Chips < stake.MinBuyIn
		r.Veil.Visible = locked
		r.LockPill.Visible = locked
		r.Join.SetVisible(not locked)
		r.Join.SetEnabled(not broke)
		if locked then
			r.LockSub.Text = string.format("You're level %d", data.Level)
		end
		local info = r.Info
		local players = info and info.Players or 0
		local tables = info and #info.Tables or 0
		if broke and not locked then
			r.Status.Text = string.format('<font color="#FF7A7A">Need %s %s more to buy in</font>', Config.CurrencyIcon, Format.Commas(stake.MinBuyIn - data.Chips))
		elseif players > 0 then
			r.Status.Text = string.format('<font color="#3AC876">●</font> %d playing  •  %d table%s', players, tables, tables == 1 and "" or "s")
		else
			r.Status.Text = "● Quiet right now - bots are ready to play"
		end
		-- seats at the table you'd most likely join (fullest one with room)
		local best
		for _, t in info and info.Tables or {} do
			if t.Seated < t.Max and (not best or t.Seated > best.Seated) then
				best = t
			end
		end
		local seated = best and best.Seated or 0
		for d, dot in r.Dots do
			dot.BackgroundColor3 = d <= seated and stake.Color or Color3.fromRGB(40, 46, 70)
		end
		r.SeatsText.Text = best and string.format("%d/%d", seated, best.Max) or "new"
	end

	local function paintAll()
		local pick = pickStake()
		for _, r in rows do
			r.Rec.Visible = pick ~= nil and pick.Id == r.Stake.Id
			paintRow(r)
		end
	end

	-- Quick play ------------------------------------------------------------------------
	Components.Button({
		Text = "QUICK PLAY",
		Icon = "⚡",
		Size = UDim2.fromOffset(260, 60),
		Position = UDim2.fromOffset(1560, 108),
		AnchorPoint = Vector2.new(1, 0),
		Color = Colors.Gold,
		TextColor = Color3.fromRGB(40, 25, 0),
		TextSize = 22,
		Parent = frame,
		OnClick = function()
			local data = State.Data
			if not data then
				return
			end
			local pick = pickStake()
			if not pick then
				ctx.Toast.Show("You're out of chips! Claim free chips on the home screen.", "warning")
				return
			end
			Sound.Play("Click")
			join(pick, math.clamp(math.floor(data.Chips * 0.4 / pick.BigBlind) * pick.BigBlind, pick.MinBuyIn, pick.MaxBuyIn))
		end,
	})

	local function refresh()
		paintAll()
		task.spawn(function()
			local lobby = State.Invoke("GetLobby")
			if not lobby or not lobby.Casual then
				return
			end
			for id, info in lobby.Casual do
				local r = rows[id]
				if r then
					r.Info = info
				end
			end
			paintAll()
		end)
	end

	local alive = false
	function screen.OnShow()
		alive = true
		refresh()
		for i, stake in Config.CasualStakes do
			local row = rows[stake.Id].Row
			row.Size = UDim2.new(0.8, -10, 0, ROW_H)
			Tween(row, 0.45, { Size = UDim2.new(1, -10, 0, ROW_H) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, i * 0.05)
		end
		task.spawn(function()
			while alive do
				task.wait(5)
				if alive then
					refresh()
				end
			end
		end)
	end
	function screen.OnHide()
		alive = false
	end
	State.DataChanged:Connect(function()
		if alive then
			paintAll()
		end
	end)
	return screen
end

return Casual
