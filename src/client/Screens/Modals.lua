--[[
	Modals
	Daily reward calendar, settings, ranked results and the loading overlay.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Ranks = require(Shared.Ranks)
local Cards = require(Shared.Cards)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local Effects = require(UI.Effects)
local Sound = require(UI.Sound)
local CardView = require(UI.CardView)
local ChipView = require(UI.ChipView)

local Competitive = require(script.Parent.Competitive)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Modals = {}

-- =================================================================== Daily
function Modals.Daily(ctx)
	local State = ctx.State
	local data = State.Data
	if not data then
		return
	end
	local rewards = Config.DailyRewards
	local daily = data.Daily
	local nextDay = daily.CanClaim and daily.NextStreak or (daily.Streak % #rewards + 1)
	-- the streak you'd be on after claiming today (or the one you already hold)
	local streakNow = daily.CanClaim and (daily.NextStreak - 1) or daily.Streak
	-- after Day 7 the cycle wraps back to Day 1 without losing anything
	local newWeek = daily.CanClaim and daily.NextStreak == 1 and daily.Streak >= #rewards
	local lostStreak = daily.CanClaim and daily.NextStreak == 1 and daily.Streak > 1 and not newWeek

	local modal = Components.Modal(ctx.Layers.Overlay, { Title = "🎁  DAILY REWARDS", Size = Vector2.new(1040, 570), Accent = Colors.Green })
	Util.Label({
		Text = "Log in every day to grow your streak. Miss a day and it resets to Day 1.", Size = UDim2.fromOffset(700, 18), Position = UDim2.fromOffset(30, 58),
		TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, ZIndex = 203, Parent = modal.Frame,
	})
	local body = modal.Body

	-- Streak header -------------------------------------------------------------------------
	local head = New("Frame", { Size = UDim2.new(1, 0, 0, 84), Position = UDim2.fromOffset(0, 18), BackgroundColor3 = Color3.fromRGB(12, 14, 24), BackgroundTransparency = 0.2, ZIndex = 210, Parent = body })
	Util.Corner(16, head)
	Util.Stroke(Colors.Stroke, 1.5, 0.5, head)
	local flame = Util.Label({
		Text = "🔥", Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(14, 14), BackgroundTransparency = 0.8, BackgroundColor3 = Colors.Orange,
		TextXAlignment = Enum.TextXAlignment.Center, TextSize = 30, Font = Fonts.Black, ZIndex = 211, Parent = head,
	})
	Util.Corner(14, flame)
	Util.Stroke(Colors.Orange, 1.5, 0.5, flame)
	Util.Label({
		Text = lostStreak and "STREAK RESET" or (newWeek and "NEW WEEK!" or (streakNow .. "-DAY STREAK")), Size = UDim2.fromOffset(300, 30), Position = UDim2.fromOffset(84, 14),
		TextSize = 24, Font = Fonts.Black, TextColor3 = lostStreak and Colors.Red or (newWeek and Colors.Green or Colors.Orange), ZIndex = 211, Parent = head,
	})
	Util.Label({
		Text = lostStreak and ("You missed a day. Your " .. daily.Streak .. "-day streak starts over.")
			or (newWeek and "You finished a full week. A fresh cycle starts today!")
			or (daily.CanClaim and "Claim today to keep it going!" or "Today's reward is in the bag."),
		Size = UDim2.fromOffset(360, 18), Position = UDim2.fromOffset(84, 46), TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 211, Parent = head,
	})
	-- weekly total
	local total, earned = 0, 0
	for day, amount in rewards do
		total += amount
		if day <= streakNow then
			earned += amount
		end
	end
	Util.Label({
		Text = "THIS WEEK", Size = UDim2.fromOffset(220, 16), Position = UDim2.new(1, -20, 0, 16), AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 211, Parent = head,
	})
	Util.Label({
		Text = string.format('%s %s <font color="#%s">/ %s</font>', Config.CurrencyIcon, Format.Commas(earned), Util.Hex(Colors.TextMuted), Format.Commas(total)),
		RichText = true, Size = UDim2.fromOffset(300, 28), Position = UDim2.new(1, -20, 0, 34), AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 22, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 211, Parent = head,
	})

	-- Day track -----------------------------------------------------------------------------
	local track = New("Frame", { Size = UDim2.new(1, 0, 0, 250), Position = UDim2.fromOffset(0, 122), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
	local n = #rewards
	local gap, bigW = 12, 180
	local smallW = math.floor((984 - bigW - gap * (n - 1)) / (n - 1))
	-- progress rail behind the cells
	local rail = New("Frame", { Size = UDim2.new(1, -60, 0, 6), Position = UDim2.new(0, 30, 0, 236), BackgroundColor3 = Color3.fromRGB(12, 14, 24), ZIndex = 210, Parent = track })
	Util.Round(rail)
	local fill = New("Frame", { Size = UDim2.fromScale(math.clamp((streakNow - 0.5) / (n - 0.5), 0, 1), 1), BackgroundColor3 = Colors.Green, ZIndex = 211, Parent = rail })
	Util.Round(fill)
	Util.Gradient({ Colors.Green, Colors.Gold }, 0, fill)
	local x = 0
	for day, amount in rewards do
		local claimed = day <= streakNow and not (daily.CanClaim and day == nextDay)
		local isToday = daily.CanClaim and day == nextDay
		local isTomorrow = not daily.CanClaim and day == nextDay
		local big = day == n
		local w = big and bigW or smallW
		local accent = big and Colors.Gold or (isToday and Colors.Green or Colors.Stroke)
		local cell = Components.Panel({
			Size = UDim2.fromOffset(w, 218), Position = UDim2.fromOffset(x, isToday and 0 or 8), Color = isToday and Color3.fromRGB(26, 70, 50) or Colors.Panel2,
			StrokeColor = accent, StrokeThickness = isToday and 3 or 1.5, StrokeTransparency = (isToday or big) and 0 or 0.4, Clip = true, ZIndex = 211, Parent = track,
		})
		x += w + gap
		if big or isToday then
			local glow = New("Frame", {
				Size = UDim2.fromOffset(150, 150), Position = UDim2.fromScale(0.5, 0.45), AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = big and Colors.Gold or Colors.Green, BackgroundTransparency = 0.85, ZIndex = 211, Parent = cell,
			})
			Util.Round(glow)
		end
		-- header strip
		local headText = isToday and "TODAY" or (isTomorrow and "TOMORROW" or ("DAY " .. day))
		Util.Label({
			Text = big and (isTomorrow and "TOMORROW  ★" or ((isToday and "TODAY" or ("DAY " .. day)) .. "  •  JACKPOT")) or headText, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = (isToday or big) and 0 or 1,
			BackgroundColor3 = big and Colors.Gold or Colors.Green, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Font = Fonts.Black,
			TextColor3 = (isToday or big) and Color3.fromRGB(16, 20, 14) or (isTomorrow and Colors.Text or Colors.TextDim), ZIndex = 213, Parent = cell,
		})
		-- reward visual: a chip stack that grows with the day, or a money bag for the jackpot
		if big then
			Util.Label({ Text = "💰", Size = UDim2.new(1, 0, 0, 90), Position = UDim2.fromOffset(0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 72, Font = Fonts.Black, ZIndex = 213, Parent = cell })
		else
			local stacks = math.min(3, math.ceil(day / 2))
			local height = 2 + day
			for k = 1, stacks do
				local cx = w / 2 + (k - (stacks + 1) / 2) * 30
				for c = 1, math.max(2, height - (k - 1) * 2) do
					local chip = ChipView.Chip(cell, 34, nil, 213 + c)
					chip.Position = UDim2.fromOffset(cx, 116 - (c - 1) * 6)
				end
			end
		end
		Util.Label({
			Text = Config.CurrencyIcon .. " " .. Format.Commas(amount), Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 144), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = big and 26 or 21, Font = Fonts.Black, TextColor3 = (big or isToday) and Colors.Gold or Colors.Text, ZIndex = 213, Parent = cell,
		})
		Util.Label({
			Text = claimed and "CLAIMED" or (isToday and "READY!" or (big and "Biggest reward" or "")), Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 176),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12, Font = Fonts.Black, TextColor3 = claimed and Colors.Green or (isToday and Colors.Green or Colors.GoldLight), ZIndex = 213, Parent = cell,
		})
		if claimed then
			local veil = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 230, Parent = cell })
			Util.Corner(16, veil)
			local check = Util.Label({
				Text = "✔", Size = UDim2.fromOffset(50, 50), Position = UDim2.fromScale(0.5, 0.45), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0,
				BackgroundColor3 = Colors.Green, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 26, Font = Fonts.Black, ZIndex = 231, Parent = cell,
			})
			Util.Round(check)
			Util.Stroke(Color3.new(1, 1, 1), 3, 0.1, check)
		end
		-- node on the rail
		local node = New("Frame", {
			Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(x - gap - w / 2, 239), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = (claimed or isToday) and Colors.Green or Colors.Panel3, ZIndex = 212, Parent = track,
		})
		Util.Round(node)
		Util.Stroke(Colors.Panel, 3, 0, node)
	end

	-- Claim ---------------------------------------------------------------------------------
	local claimBtn
	claimBtn = Components.Button({
		Text = daily.CanClaim and ("CLAIM DAY " .. nextDay .. "  •  " .. Config.CurrencyIcon .. " " .. Format.Commas(rewards[nextDay])) or "COME BACK TOMORROW",
		Icon = daily.CanClaim and "🎁" or nil,
		Size = UDim2.new(1, 0, 0, 66), Position = UDim2.new(0, 0, 1, -70), Color = daily.CanClaim and Colors.Green or Colors.Panel3, TextSize = 24, ZIndex = 212, Parent = body,
		OnClick = function()
			local res = State.Invoke("ClaimDaily")
			if res and res.Ok then
				Sound.Play("Purchase")
				Effects.Burst(ctx.Layers.Effects, Vector2.new(800, 450), "effect_money", 0.7)
				ctx.Toast.Show(string.format("Day %d reward: +%s chips!", res.Streak, Format.Commas(res.Amount)), "success")
				modal.Close()
			else
				ctx.Toast.Show(res and res.Error or "Unavailable", "warning")
			end
		end,
	})
	local note = Util.Label({
		Text = "", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -96), TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextDim, RichText = true, ZIndex = 212, Parent = body,
	})
	if daily.CanClaim then
		note.Text = nextDay == n and "🎉 Jackpot day! Claim the biggest reward of the week." or string.format("Tomorrow: Day %d  •  %s %s", nextDay + 1, Config.CurrencyIcon, Format.Commas(rewards[nextDay + 1]))
	else
		claimBtn.SetEnabled(false)
		task.spawn(function()
			while modal.Dim.Parent do
				local left = 86400 - os.time() % 86400
				note.Text = string.format('Next reward (Day %d  •  %s %s) unlocks in <font color="#%s">%s</font>', nextDay, Config.CurrencyIcon, Format.Commas(rewards[nextDay]), Util.Hex(Colors.Green), Format.Time(left))
				task.wait(1)
			end
		end)
	end
end

-- =================================================================== Settings
local SETTING_GROUPS = {
	{
		Title = "AUDIO",
		Rows = {
			{ Key = "Sound", Icon = "🔊", Color = Colors.Cyan, Title = "Sound effects", Desc = "Chips, cards, dealer and button sounds." },
		},
	},
	{
		Title = "TABLE",
		Rows = {
			{ Key = "FourColor", Icon = "♦", Color = Colors.Blue, Title = "Four-colour deck", Desc = "Each suit gets its own colour so ♦ and ♣ stand out.", Preview = true },
			{ Key = "HandHelper", Icon = "💡", Color = Colors.Gold, Title = "Hand strength helper", Desc = "Shows the hand you're holding while you play." },
			{ Key = "ConfirmAllIn", Icon = "⚠", Color = Colors.Red, Title = "Confirm all-in", Desc = "Click twice before shoving your whole stack." },
		},
	},
	{
		Title = "INTERFACE",
		Rows = {
			{ Key = "FastAnimations", Icon = "⚡", Color = Colors.Purple, Title = "Faster animations", Desc = "Speeds up menu and table transitions.", Default = false },
		},
	},
}

function Modals.Settings(ctx)
	local State = ctx.State
	local modal = Components.Modal(ctx.Layers.Overlay, { Title = "⚙  SETTINGS", Size = Vector2.new(720, 716), Accent = Colors.Blue })
	Util.Label({
		Text = "Tune the table to the way you play.", Size = UDim2.fromOffset(500, 18), Position = UDim2.fromOffset(30, 58),
		TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, ZIndex = 203, Parent = modal.Frame,
	})
	local body = modal.Body
	local y = 18
	for _, group in SETTING_GROUPS do
		Util.Label({ Text = group.Title, Size = UDim2.fromOffset(300, 18), Position = UDim2.fromOffset(4, y), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = body })
		y += 24
		for _, r in group.Rows do
			local h = r.Preview and 92 or 78
			local value = State.Setting(r.Key)
			if value == nil then
				value = r.Default ~= false
			end
			local row = Components.Panel({ Size = UDim2.new(1, 0, 0, h), Position = UDim2.fromOffset(0, y), Color = Colors.Panel2, StrokeTransparency = 0.5, ZIndex = 211, Parent = body })
			local tile = Util.Label({
				Text = r.Icon, Size = UDim2.fromOffset(48, 48), Position = UDim2.new(0, 16, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 0.8, BackgroundColor3 = r.Color, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 24, Font = Fonts.Black,
				TextColor3 = r.Color, ZIndex = 212, Parent = row,
			})
			Util.Corner(13, tile)
			local tileStroke = Util.Stroke(r.Color, 1.5, 0.55, tile)
			local textW = r.Preview and -390 or -190
			Util.Label({ Text = r.Title, Size = UDim2.new(1, textW, 0, 24), Position = UDim2.new(0, 80, 0.5, -22), TextSize = 18, Font = Fonts.Black, ZIndex = 212, Parent = row })
			Util.Label({
				Text = r.Desc, Size = UDim2.new(1, textW, 0, 34), Position = UDim2.new(0, 80, 0.5, 2), TextSize = 13, Font = Fonts.Medium, TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Colors.TextDim, ZIndex = 212, Parent = row,
			})
			local state = Util.Label({
				Text = "", Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -96, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
				TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12, Font = Fonts.Black, ZIndex = 212, Parent = row,
			})
			-- live preview of the deck colours
			local preview
			if r.Preview then
				preview = {}
				local holder = New("Frame", { Size = UDim2.fromOffset(130, 76), Position = UDim2.new(1, -150, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, ZIndex = 212, Parent = row })
				for i, card in { Cards.Make(14, 3), Cards.Make(13, 4), Cards.Make(12, 2), Cards.Make(11, 1) } do
					local cv = CardView.new(holder, Vector2.new(44, 62), { Position = UDim2.fromOffset(22 + (i - 1) * 29, 38), Rotation = (i - 2.5) * 5, ZIndex = 213 + i })
					preview[i] = { View = cv, Card = card }
				end
			end
			local function paint(on)
				state.Text = on and "ON" or "OFF"
				state.TextColor3 = on and Colors.Green or Colors.TextMuted
				tile.TextTransparency = on and 0 or 0.45
				tileStroke.Transparency = on and 0.4 or 0.8
				if preview then
					local old = CardView.FourColor
					CardView.FourColor = on
					for _, pv in preview do
						pv.View:SetCard(pv.Card)
						pv.View:ShowFace()
					end
					CardView.FourColor = old
				end
			end
			paint(value)
			Components.Toggle({
				Value = value,
				Position = UDim2.new(1, -18, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				ZIndex = 212,
				Parent = row,
				OnChanged = function(v)
					paint(v)
					State.SetSetting(r.Key, v)
					if r.Key == "Sound" then
						Sound.Enabled = v
					elseif r.Key == "FourColor" then
						CardView.FourColor = v
					elseif r.Key == "FastAnimations" then
						Util.TimeScale = v and 0.6 or 1
					end
				end,
			})
			y += h + 10
		end
		y += 8
	end
	-- footer
	local footer = New("Frame", { Size = UDim2.new(1, 0, 0, 52), Position = UDim2.new(0, 0, 1, -52), BackgroundTransparency = 1, ZIndex = 211, Parent = body })
	Util.Label({
		Text = "✔  Changes save automatically", Size = UDim2.fromOffset(320, 52), TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.Green, ZIndex = 212, Parent = footer,
	})
	Components.Button({
		Text = "DONE", Size = UDim2.fromOffset(160, 50), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), Color = Colors.Blue, TextSize = 18, ZIndex = 212, Parent = footer,
		OnClick = modal.Close,
	})
end

-- =================================================================== Results
local PLACE_COLORS = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(210, 220, 235), Color3.fromRGB(215, 140, 80) }
local HEADLINES = { "CHAMPION!", "RUNNER-UP", "THIRD PLACE" }

function Modals.Results(ctx, result)
	local place = result.Place
	local top3 = place <= 3
	local color = PLACE_COLORS[place] or Color3.fromRGB(150, 160, 185)
	local modal = Components.Modal(ctx.Layers.Overlay, { Size = Vector2.new(1040, 610), Accent = color, Closable = false })
	local panel, body = modal.Frame, modal.Body
	if top3 then
		Effects.Confetti(ctx.Layers.Effects, place == 1 and 140 or 70)
		Sound.Play("Win")
	end

	-- Hero band -------------------------------------------------------------------------------
	local band = New("Frame", { Size = UDim2.new(1, 0, 0, 210), BackgroundColor3 = color, BackgroundTransparency = 0.82, ZIndex = 202, Parent = panel })
	Util.Corner(16, band)
	Util.Gradient({ Colors.White, Colors.White }, 90, band, NumberSequence.new(0, 1))
	-- light rays behind the medal
	for i = 0, 5 do
		local ray = New("Frame", {
			Size = UDim2.fromOffset(18, 260), Position = UDim2.fromOffset(170, 122), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = i * 30,
			BackgroundColor3 = color, BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 202, Parent = panel,
		})
		Util.Gradient({ Colors.White, Colors.White }, 90, ray, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }))
	end
	local medal = New("Frame", {
		Size = UDim2.fromOffset(150, 150), Position = UDim2.fromOffset(170, 122), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 204, Parent = panel,
	})
	Util.Round(medal)
	Util.Gradient({ Util.Shade(color, 0.3), Util.Shade(color, -0.45) }, 90, medal)
	Util.Stroke(Util.Shade(color, 0.4), 4, 0, medal)
	local inner = New("Frame", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Util.Shade(color, -0.6), BackgroundTransparency = 0.3, ZIndex = 205, Parent = medal })
	Util.Round(inner)
	local placeLabel = Util.Label({
		Text = Format.Ordinal(place), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = place >= 10 and 44 or 56, Font = Fonts.Black, ZIndex = 206, Parent = medal,
	})
	Util.Gradient({ Color3.new(1, 1, 1), Util.Shade(color, 0.2) }, 90, placeLabel)
	New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.5, Parent = placeLabel })
	if place == 1 then
		Util.Label({ Text = "♛", Size = UDim2.fromOffset(80, 50), Position = UDim2.fromOffset(170, 58), AnchorPoint = Vector2.new(0.5, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 46, Font = Fonts.Black, TextColor3 = color, ZIndex = 207, Parent = panel })
	end
	local ms = New("UIScale", { Scale = 0.3, Parent = medal })
	Tween(ms, 0.6, { Scale = 1 }, Enum.EasingStyle.Elastic)

	Util.Label({
		Text = top3 and "RANKED SIT & GO  •  IN THE MONEY" or "RANKED SIT & GO", Size = UDim2.fromOffset(600, 18), Position = UDim2.fromOffset(280, 44),
		TextSize = 13, Font = Fonts.Black, TextColor3 = top3 and color or Colors.TextMuted, ZIndex = 204, Parent = panel,
	})
	local headline = Util.Label({
		Text = HEADLINES[place] or "ELIMINATED", Size = UDim2.fromOffset(640, 64), Position = UDim2.fromOffset(276, 64), TextSize = 58, Font = Fonts.Black, ZIndex = 204, Parent = panel,
	})
	Util.Gradient({ Color3.new(1, 1, 1), top3 and color or Color3.fromRGB(190, 195, 210) }, 90, headline)
	New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.6, Parent = headline })
	Util.Label({
		Text = string.format('Finished <b>%s</b> of %d players   •   %d hands   •   %s', Format.Ordinal(place), result.Entrants, result.Hands or 0, Format.Time(result.Duration or 0)),
		RichText = true, Size = UDim2.fromOffset(700, 22), Position = UDim2.fromOffset(280, 134), TextSize = 16, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 204, Parent = panel,
	})

	-- Reward tiles ------------------------------------------------------------------------------
	local hasStandings = result.Standings and #result.Standings > 0
	local leftW = hasStandings and 590 or 984
	local tiles = New("Frame", { Size = UDim2.fromOffset(leftW, 118), Position = UDim2.fromOffset(0, 196), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
	local entry = result.EntryFee or Config.Competitive.EntryFee
	local net = result.Payout - entry
	local tileData = {
		{ "PRIZE", Config.CurrencyIcon, result.Payout, result.Payout > 0 and Colors.Gold or Colors.TextMuted, function(n)
			return (result.Payout > 0 and "+" or "") .. Format.Commas(n)
		end, string.format("Net %s%s after entry", net >= 0 and "+" or "−", Format.Commas(math.abs(net))) },
		{ "RANK POINTS", result.Delta >= 0 and "▲" or "▼", result.Delta, result.Delta >= 0 and Colors.Green or Colors.Red, function(n)
			local v = math.round(n)
			return (v >= 0 and "+" or "") .. v .. " RP"
		end, Format.Commas(result.RatingBefore) .. " → " .. Format.Commas(result.RatingAfter) },
		{ "EXPERIENCE", "★", result.XP or 0, Colors.Purple, function(n)
			return "+" .. Format.Commas(math.round(n)) .. " XP"
		end, "Towards your next level" },
	}
	local tw = (leftW - 24) / 3
	for i, t in tileData do
		local tile = Components.Panel({ Size = UDim2.fromOffset(tw, 118), Position = UDim2.fromOffset((i - 1) * (tw + 12), 0), Color = Colors.Panel2, StrokeColor = t[4], StrokeTransparency = 0.45, ZIndex = 211, Parent = tiles })
		local icon = Util.Label({
			Text = t[2], Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(14, 14), BackgroundTransparency = 0.8, BackgroundColor3 = t[4],
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Black, TextColor3 = t[4], ZIndex = 212, Parent = tile,
		})
		Util.Corner(9, icon)
		Util.Label({ Text = t[1], Size = UDim2.new(1, -60, 0, 30), Position = UDim2.fromOffset(52, 14), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = tile })
		local value = Util.Label({ Text = "", Size = UDim2.new(1, -28, 0, 36), Position = UDim2.fromOffset(14, 50), TextSize = 30, Font = Fonts.Black, TextColor3 = t[4], ZIndex = 212, Parent = tile })
		Util.CountTo(value, 0, t[3], 1.2, t[5])
		Util.Label({ Text = t[6], Size = UDim2.new(1, -28, 0, 16), Position = UDim2.fromOffset(14, 90), TextSize = 12, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 212, Parent = tile })
	end

	-- Rank progress -----------------------------------------------------------------------------
	local after = Ranks.Get(result.RatingAfter)
	local before = Ranks.Get(result.RatingBefore)
	local rankCard = Components.Panel({ Size = UDim2.fromOffset(leftW, 140), Position = UDim2.fromOffset(0, 328), Color = Colors.Panel2, ZIndex = 211, Clip = true, Parent = body })
	local tint = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = after.Color, BackgroundTransparency = 0.88, ZIndex = 211, Parent = rankCard })
	Util.Gradient({ Colors.White, Colors.White }, 0, tint, NumberSequence.new(0, 1))
	local emblemSlot = New("Frame", { Size = UDim2.fromOffset(116, 116), Position = UDim2.fromOffset(12, 12), BackgroundTransparency = 1, ZIndex = 212, Parent = rankCard })
	Competitive.Emblem(emblemSlot, 116, result.RatingAfter, 213)
	Util.Label({ Text = "COMPETITIVE RANK", Size = UDim2.fromOffset(300, 16), Position = UDim2.fromOffset(140, 20), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = rankCard })
	Util.Label({ Text = after.Display, Size = UDim2.fromOffset(300, 32), Position = UDim2.fromOffset(140, 38), TextSize = 28, Font = Fonts.Black, TextColor3 = after.Color, ZIndex = 212, Parent = rankCard })
	local _, bar = Components.ProgressBar({
		Size = UDim2.new(1, -164, 0, 12), Position = UDim2.fromOffset(140, 84), Colors = { after.Color, Util.Shade(after.Color2, 0.2) },
		Value = (before.TierIndex == after.TierIndex and before.Division == after.Division) and before.Progress or 0, ZIndex = 212, Parent = rankCard,
	})
	task.delay(0.5, function()
		bar.Set(after.Progress, true)
	end)
	Util.Label({
		Text = after.NextRP and string.format("%d RP to next division", after.NextRP - result.RatingAfter) or "Top tier reached",
		Size = UDim2.fromOffset(300, 16), Position = UDim2.fromOffset(140, 104), TextSize = 12, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = rankCard,
	})
	if result.TierChanged then
		local tag = Util.Label({
			Text = result.Promoted and ("⬆ PROMOTED TO " .. string.upper(after.Tier)) or ("⬇ DEMOTED TO " .. string.upper(after.Tier)),
			Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(1, -16, 0, 18), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 0,
			BackgroundColor3 = result.Promoted and Colors.Green or Colors.Red, TextSize = 13, Font = Fonts.Black, ZIndex = 213, Parent = rankCard,
		})
		Util.Round(tag)
		New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = tag })
		if result.Promoted then
			task.delay(0.8, function()
				Effects.Burst(ctx.Layers.Effects, Vector2.new(800, 520), "effect_stars", 1)
			end)
		end
	end

	-- Final standings ---------------------------------------------------------------------------
	if hasStandings then
		local list = table.clone(result.Standings)
		table.sort(list, function(x, y)
			if (x.Place == nil) ~= (y.Place == nil) then
				return x.Place == nil -- still playing ranks above everyone already out
			end
			if x.Place == nil then
				return (x.Stack or 0) > (y.Stack or 0)
			end
			return x.Place < y.Place
		end)
		local box = Components.Panel({ Size = UDim2.fromOffset(380, 272), Position = UDim2.new(1, 0, 0, 196), AnchorPoint = Vector2.new(1, 0), Color = Colors.Panel2, ZIndex = 211, Parent = body })
		Util.Label({ Text = "TABLE STANDINGS", Size = UDim2.fromOffset(300, 16), Position = UDim2.fromOffset(16, 14), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = box })
		local rowsFrame = New("Frame", { Size = UDim2.new(1, -24, 1, -44), Position = UDim2.fromOffset(12, 38), BackgroundTransparency = 1, ZIndex = 212, Parent = box })
		Util.List(Enum.FillDirection.Vertical, 4, rowsFrame)
		local rowH = math.min(34, math.floor((228 - 4 * (#list - 1)) / #list))
		for i, e in list do
			local pc = e.Place and PLACE_COLORS[e.Place]
			local row = New("Frame", {
				Size = UDim2.new(1, 0, 0, rowH), BackgroundColor3 = e.You and Color3.fromRGB(30, 42, 80) or Color3.fromRGB(14, 16, 26),
				BackgroundTransparency = e.You and 0 or 0.3, LayoutOrder = i, ZIndex = 213, Parent = rowsFrame,
			})
			Util.Corner(8, row)
			if e.You then
				Util.Stroke(Color3.fromRGB(72, 142, 255), 1.5, 0.1, row)
			end
			local badge = Util.Label({
				Text = e.Place and tostring(e.Place) or "•", Size = UDim2.fromOffset(rowH - 8, rowH - 8), Position = UDim2.fromOffset(4, 4),
				BackgroundTransparency = pc and 0 or 0.6, BackgroundColor3 = pc or Colors.Panel3, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Font = Fonts.Black,
				TextColor3 = pc and Color3.fromRGB(30, 22, 10) or (e.Place and Colors.TextDim or Colors.Green), ZIndex = 214, Parent = row,
			})
			Util.Round(badge)
			Util.Label({
				Text = e.Name .. (e.You and "  (you)" or ""), Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(rowH + 4, 0), TextSize = 14, Font = Fonts.Black,
				TextColor3 = e.Place and not e.You and Colors.TextDim or Colors.Text, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 214, Parent = row,
			})
			local right
			if not e.Place then
				right = '<font color="#' .. Util.Hex(Colors.Green) .. '">Still in</font>  ' .. Format.Short(e.Stack or 0)
			elseif e.Place <= 3 then
				right = '<font color="#' .. Util.Hex(Colors.Gold) .. '">' .. Config.CurrencyIcon .. " " .. Format.Commas(math.floor(entry * (Config.Competitive.Payouts[e.Place] or 0))) .. "</font>"
			else
				right = Format.Ordinal(e.Place)
			end
			Util.Label({
				Text = right, RichText = true, Size = UDim2.fromOffset(130, rowH), Position = UDim2.new(1, -10, 0, 0), AnchorPoint = Vector2.new(1, 0),
				TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 214, Parent = row,
			})
		end
	end

	-- Buttons -----------------------------------------------------------------------------------
	Components.Button({
		Text = "MAIN MENU", Icon = "⌂", Size = UDim2.new(0.38, 0, 0, 62), Position = UDim2.new(0, 0, 1, -64), Color = Colors.Panel3, TextSize = 20, ZIndex = 212, Parent = body,
		OnClick = function()
			modal.Close()
			ctx.Router.Go("Home")
		end,
	})
	Components.Button({
		Text = "PLAY AGAIN  •  " .. Config.CurrencyIcon .. " " .. Format.Commas(entry), Icon = "⚔", Size = UDim2.new(0.6, 0, 0, 62), Position = UDim2.new(1, 0, 1, -64), AnchorPoint = Vector2.new(1, 0),
		Color = Colors.Gold, TextColor = Color3.fromRGB(45, 25, 0), TextSize = 20, ZIndex = 212, Parent = body,
		OnClick = function()
			modal.Close()
			ctx.Router.Go("Competitive")
			local res = ctx.State.Invoke("QueueCompetitive")
			if not res or not res.Ok then
				ctx.Toast.Show(res and res.Error or "Could not queue.", "error")
			end
		end,
	})
end

-- =================================================================== Loading
function Modals.Loading(layer: Instance)
	local dim = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 8, 14), BackgroundTransparency = 0.04, Visible = false, ZIndex = 600, Parent = layer })
	-- a faint felt-green glow behind the cards
	-- (stacked rings fake a soft radial falloff)
	for _, size in { 620, 500, 380, 260 } do
		local ring = New("Frame", {
			Size = UDim2.fromOffset(size, size), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(40, 150, 95),
			BackgroundTransparency = 0.965, ZIndex = 600, Parent = dim,
		})
		Util.Round(ring)
	end
	local holder = New("Frame", { Size = UDim2.fromOffset(600, 400), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 601, Parent = dim })
	local holderScale = New("UIScale", { Parent = holder })
	local logo = Util.Label({
		Text = Config.GameName, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 20), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 46,
		Font = Fonts.Black, ZIndex = 602, Parent = holder,
	})
	Util.Gradient({ Color3.fromRGB(255, 248, 210), Colors.Gold, Colors.GoldDark }, 90, logo)
	New("UIStroke", { Color = Color3.fromRGB(60, 30, 0), Thickness = 2, Parent = logo })
	Util.Label({
		Text = "♠  " .. string.upper(Config.GameSubtitle or "Poker Club") .. "  ♥", Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 72), TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 13, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 602, Parent = holder,
	})

	-- four face-up suit cards that take turns jumping, like they're being dealt
	local suits = { { "♠", Color3.fromRGB(25, 25, 32) }, { "♥", Color3.fromRGB(214, 32, 48) }, { "♣", Color3.fromRGB(25, 25, 32) }, { "♦", Color3.fromRGB(214, 32, 48) } }
	local cards = {}
	for i, suit in suits do
		local x = 300 + (i - 2.5) * 86
		local card = New("Frame", {
			Size = UDim2.fromOffset(70, 98), Position = UDim2.fromOffset(x, 180), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = (i - 2.5) * 6,
			BackgroundColor3 = Color3.fromRGB(250, 250, 245), ZIndex = 603, Parent = holder,
		})
		Util.Corner(9, card)
		Util.Stroke(Color3.fromRGB(0, 0, 0), 1.5, 0.6, card)
		Util.Label({ Text = suit[1], Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 46, Font = Fonts.Black, TextColor3 = suit[2], ZIndex = 604, Parent = card })
		Util.Label({ Text = suit[1], Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(4, 2), TextSize = 15, Font = Fonts.Black, TextColor3 = suit[2], ZIndex = 604, Parent = card })
		local shadow = New("Frame", {
			Size = UDim2.fromOffset(60, 10), Position = UDim2.fromOffset(x, 240), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.75, ZIndex = 602, Parent = holder,
		})
		Util.Round(shadow)
		cards[i] = { Frame = card, Shadow = shadow, X = x, Rot = (i - 2.5) * 6 }
	end

	local label = Util.Label({
		Text = "", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 272), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = Fonts.Black, ZIndex = 602, Parent = holder,
	})
	-- three dots that light up in turn
	local dots = {}
	for i = 1, 3 do
		local d = New("Frame", {
			Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(300 + (i - 2) * 18, 318), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Colors.Gold,
			BackgroundTransparency = 0.7, ZIndex = 602, Parent = holder,
		})
		Util.Round(d)
		dots[i] = d
	end
	local tipBox = New("Frame", { Size = UDim2.fromOffset(720, 40), Position = UDim2.new(0.5, 0, 1, -70), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(16, 19, 31), BackgroundTransparency = 0.25, ZIndex = 601, Parent = dim })
	Util.Round(tipBox)
	Util.Stroke(Colors.Stroke, 1.5, 0.5, tipBox)
	local tip = Util.Label({
		Text = "", RichText = true, Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(20, 0), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Medium,
		TextColor3 = Colors.TextDim, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 602, Parent = tipBox,
	})

	local api = {}
	local token = 0
	function api.Show(text)
		token += 1
		local t = token
		label.Text = text or "Loading..."
		tip.Text = string.format('<font color="#%s"><b>TIP</b></font>   %s', Util.Hex(Colors.Gold), Theme.Tips[math.random(1, #Theme.Tips)])
		if not dim.Visible then
			dim.Visible = true
			dim.BackgroundTransparency = 1
			holderScale.Scale = 0.92
		end
		-- (also recovers if Show lands while a Hide fade is still running)
		Tween(dim, 0.25, { BackgroundTransparency = 0.04 })
		Tween(holderScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		task.spawn(function()
			local i = 0
			while dim.Visible and t == token do
				i += 1
				local cur = (i - 1) % #cards + 1
				for k, c in cards do
					local up = k == cur
					Tween(c.Frame, 0.22, { Position = UDim2.fromOffset(c.X, up and 160 or 180), Rotation = up and 0 or c.Rot }, Enum.EasingStyle.Back)
					Tween(c.Shadow, 0.22, { Size = UDim2.fromOffset(up and 44 or 60, 10), BackgroundTransparency = up and 0.88 or 0.75 })
				end
				for k, d in dots do
					Tween(d, 0.2, { BackgroundTransparency = k == (i - 1) % 3 + 1 and 0 or 0.7 })
				end
				task.wait(0.3)
			end
		end)
	end
	function api.Hide()
		token += 1
		if not dim.Visible then
			return
		end
		local t = token
		Tween(dim, 0.2, { BackgroundTransparency = 1 })
		Tween(holderScale, 0.2, { Scale = 1.05 })
		task.delay(0.2, function()
			if t == token then
				dim.Visible = false
			end
		end)
	end
	return api
end

return Modals
