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
		local modal = Components.Modal(ctx.Layers.Overlay, {
			Title = "BUY IN  •  " .. string.upper(stake.Name),
			Size = Vector2.new(620, 440),
			Accent = stake.Color,
		})
		local body = modal.Body
		Util.Label({
			Text = string.format("Blinds %s / %s   •   Buy-in %s – %s", Format.Commas(stake.SmallBlind), Format.Commas(stake.BigBlind), Format.Short(stake.MinBuyIn), Format.Short(stake.MaxBuyIn)),
			Size = UDim2.new(1, 0, 0, 24),
			TextSize = 17,
			Font = Fonts.Medium,
			TextColor3 = Colors.TextDim,
			ZIndex = 210,
			Parent = body,
		})
		local amountLabel = Util.Label({
			Text = "",
			Size = UDim2.new(1, 0, 0, 70),
			Position = UDim2.fromOffset(0, 40),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 60,
			Font = Fonts.Black,
			TextColor3 = Colors.Gold,
			ZIndex = 210,
			Parent = body,
		})
		local bbLabel = Util.Label({
			Text = "",
			Size = UDim2.new(1, 0, 0, 22),
			Position = UDim2.fromOffset(0, 108),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 16,
			Font = Fonts.Bold,
			TextColor3 = Colors.TextDim,
			ZIndex = 210,
			Parent = body,
		})
		local default = math.min(maxAffordable, math.max(stake.MinBuyIn, math.floor(stake.MaxBuyIn * 0.5)))
		local amount = default
		local slider, sliderApi
		local function update(v)
			amount = math.floor(v)
			amountLabel.Text = Config.CurrencyIcon .. " " .. Format.Commas(amount)
			bbLabel.Text = string.format("%d big blinds   •   wallet after: %s", amount // stake.BigBlind, Format.Commas(data.Chips - amount))
		end
		slider, sliderApi = Components.Slider({
			Size = UDim2.new(1, -20, 0, 16),
			Position = UDim2.fromOffset(10, 160),
			Min = stake.MinBuyIn,
			Max = maxAffordable,
			Step = stake.BigBlind,
			Value = default,
			Color = stake.Color,
			ZIndex = 210,
			Parent = body,
			OnChanged = update,
		})
		local _s = slider
		update(default)
		local presets = New("Frame", {
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.fromOffset(0, 196),
			BackgroundTransparency = 1,
			ZIndex = 210,
			Parent = body,
		})
		Util.List(Enum.FillDirection.Horizontal, 10, presets, Enum.HorizontalAlignment.Center)
		for i, p in { { "MIN", stake.MinBuyIn }, { "HALF", (stake.MinBuyIn + maxAffordable) / 2 }, { "MAX", maxAffordable } } do
			Components.Button({
				Text = p[1],
				Size = UDim2.fromOffset(150, 40),
				Color = Colors.Panel3,
				TextSize = 16,
				Depth = 3,
				LayoutOrder = i,
				ZIndex = 211,
				Parent = presets,
				OnClick = function()
					sliderApi.Set(p[2], true)
				end,
			})
		end
		Components.Button({
			Text = "SIT DOWN",
			Icon = "♠",
			Size = UDim2.new(1, 0, 0, 64),
			Position = UDim2.new(0, 0, 1, -70),
			Color = Colors.Green,
			TextSize = 26,
			ZIndex = 211,
			Parent = body,
			OnClick = function()
				modal.Close()
				join(stake, amount)
			end,
		})
	end

	-- Stake rows -------------------------------------------------------------------
	local list = New("ScrollingFrame", {
		Size = UDim2.fromOffset(1520, 650),
		Position = UDim2.fromOffset(40, 196),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Colors.Stroke,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = frame,
	})
	Util.List(Enum.FillDirection.Vertical, 14, list)
	New("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 14), PaddingLeft = UDim.new(0, 4), Parent = list })

	local rows = {}
	for i, stake in Config.CasualStakes do
		local row = New("Frame", {
			Name = stake.Id,
			Size = UDim2.new(1, -10, 0, 112),
			BackgroundColor3 = Colors.Panel,
			LayoutOrder = i,
			ClipsDescendants = true,
			Parent = list,
		})
		Util.Corner(18, row)
		Util.Gradient({ Util.Shade(stake.Color, -0.55), Colors.Panel, Colors.Panel }, 0, row)
		local stroke = Util.Stroke(Util.Shade(stake.Color, -0.3), 1.5, 0.4, row)
		local accent = New("Frame", {
			Size = UDim2.new(0, 8, 1, 0),
			BackgroundColor3 = stake.Color,
			BorderSizePixel = 0,
			Parent = row,
		})
		local _a = accent
		local iconBg = New("Frame", {
			Size = UDim2.fromOffset(80, 80),
			Position = UDim2.new(0, 28, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = stake.Color,
			Parent = row,
		})
		Util.Corner(20, iconBg)
		Util.Gradient({ Util.Shade(stake.Color, 0.3), Util.Shade(stake.Color, -0.35) }, 90, iconBg)
		Util.Stroke(Color3.new(1, 1, 1), 2, 0.6, iconBg)
		Util.Label({
			Text = stake.Icon,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 46,
			Font = Fonts.Black,
			Parent = iconBg,
		})
		Util.Label({
			Text = string.upper(stake.Name),
			Size = UDim2.fromOffset(460, 34),
			Position = UDim2.fromOffset(130, 20),
			TextSize = 28,
			Font = Fonts.Black,
			Parent = row,
		})
		Util.Label({
			Text = stake.Description,
			Size = UDim2.fromOffset(460, 22),
			Position = UDim2.fromOffset(130, 56),
			TextSize = 16,
			Font = Fonts.Medium,
			TextColor3 = Colors.TextDim,
			Parent = row,
		})
		local players = Util.Label({
			Text = "● 0 playing",
			Size = UDim2.fromOffset(300, 20),
			Position = UDim2.fromOffset(130, 80),
			TextSize = 14,
			Font = Fonts.Bold,
			TextColor3 = Colors.Green,
			Parent = row,
		})
		local function stat(x, title, value)
			Util.Label({
				Text = title,
				Size = UDim2.fromOffset(200, 18),
				Position = UDim2.fromOffset(x, 28),
				TextSize = 13,
				Font = Fonts.Bold,
				TextColor3 = Colors.TextMuted,
				Parent = row,
			})
			Util.Label({
				Text = value,
				Size = UDim2.fromOffset(200, 32),
				Position = UDim2.fromOffset(x, 48),
				TextSize = 26,
				Font = Fonts.Black,
				Parent = row,
			})
		end
		stat(640, "BLINDS", Format.Short(stake.SmallBlind) .. " / " .. Format.Short(stake.BigBlind))
		stat(860, "BUY-IN", Format.Short(stake.MinBuyIn) .. " – " .. Format.Short(stake.MaxBuyIn))
		local joinBtn = Components.Button({
			Text = "JOIN",
			Icon = "▶",
			Size = UDim2.fromOffset(220, 62),
			Position = UDim2.new(1, -30, 0.5, -3),
			AnchorPoint = Vector2.new(1, 0.5),
			Color = stake.Color,
			TextSize = 24,
			Parent = row,
			OnClick = function()
				openBuyIn(stake)
			end,
		})
		local lock = New("Frame", {
			Name = "Lock",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.35,
			Visible = false,
			ZIndex = 10,
			Parent = row,
		})
		Util.Label({
			Text = "🔒  UNLOCKS AT LEVEL " .. stake.UnlockLevel,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 26,
			Font = Fonts.Black,
			TextColor3 = Colors.TextDim,
			ZIndex = 11,
			Parent = lock,
		})
		row.MouseEnter:Connect(function()
			Tween(stroke, 0.15, { Transparency = 0, Color = stake.Color })
		end)
		row.MouseLeave:Connect(function()
			Tween(stroke, 0.15, { Transparency = 0.4, Color = Util.Shade(stake.Color, -0.3) })
		end)
		rows[stake.Id] = { Row = row, Players = players, Lock = lock, Join = joinBtn, Stake = stake }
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
			-- Highest unlocked stake where the player can comfortably buy in.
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
			if not pick then
				ctx.Toast.Show("You're out of chips! Claim free chips on the home screen.", "warning")
				return
			end
			Sound.Play("Click")
			join(pick, math.min(pick.MaxBuyIn, math.floor(data.Chips * 0.4 / pick.BigBlind) * pick.BigBlind))
		end,
	})

	local function refresh()
		local data = State.Data
		for _, r in rows do
			local locked = data and data.Level < r.Stake.UnlockLevel
			r.Lock.Visible = locked == true
		end
		task.spawn(function()
			local lobby = State.Invoke("GetLobby")
			if not lobby or not lobby.Casual then
				return
			end
			for id, info in lobby.Casual do
				local r = rows[id]
				if r then
					r.Players.Text = string.format("● %d playing  •  %d table%s open", info.Players, #info.Tables, #info.Tables == 1 and "" or "s")
				end
			end
		end)
	end

	local alive = false
	function screen.OnShow()
		alive = true
		refresh()
		for i, stake in Config.CasualStakes do
			local row = rows[stake.Id].Row
			row.Size = UDim2.new(0.8, -10, 0, 112)
			Tween(row, 0.45, { Size = UDim2.new(1, -10, 0, 112) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, i * 0.05)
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
			for _, r in rows do
				r.Lock.Visible = State.Data.Level < r.Stake.UnlockLevel
			end
		end
	end)
	return screen
end

return Casual
