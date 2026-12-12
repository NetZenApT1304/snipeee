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
function Modals.Results(ctx, result)
	local place = result.Place
	local top3 = place <= 3
	local placeColors = { Colors.Gold, Color3.fromRGB(210, 220, 235), Color3.fromRGB(215, 140, 80) }
	local color = placeColors[place] or Colors.TextDim
	local modal = Components.Modal(ctx.Layers.Overlay, { Size = Vector2.new(760, 600), Accent = color, Closable = false })
	local body = modal.Body
	if top3 then
		Effects.Confetti(ctx.Layers.Effects, place == 1 and 140 or 70)
		Sound.Play("Win")
	end
	local headline = place == 1 and "CHAMPION!" or (top3 and "IN THE MONEY!" or "ELIMINATED")
	Util.Label({ Text = headline, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 10), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 32, Font = Fonts.Black, TextColor3 = color, ZIndex = 210, Parent = body })
	local placeLabel = Util.Label({
		Text = Format.Ordinal(place), Size = UDim2.new(1, 0, 0, 130), Position = UDim2.fromOffset(0, 50), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 130, Font = Fonts.Black, ZIndex = 210, Parent = body,
	})
	Util.Gradient({ Color3.new(1, 1, 1), color }, 90, placeLabel)
	New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 3, Transparency = 0.4, Parent = placeLabel })
	local s = New("UIScale", { Scale = 0.3, Parent = placeLabel })
	Tween(s, 0.6, { Scale = 1 }, Enum.EasingStyle.Elastic)
	Util.Label({
		Text = string.format("of %d players  •  %d hands  •  %s", result.Entrants, result.Hands or 0, Format.Time(result.Duration or 0)),
		Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 184), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 210, Parent = body,
	})
	-- payout & RP
	local stats = New("Frame", { Size = UDim2.new(1, 0, 0, 110), Position = UDim2.fromOffset(0, 224), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
	local payout = Components.Panel({ Size = UDim2.new(0.48, 0, 1, 0), Color = Colors.Panel2, StrokeColor = result.Payout > 0 and Colors.Gold or Colors.Stroke, ZIndex = 211, Parent = stats })
	Util.Label({ Text = "PRIZE", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 14), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = payout })
	local payLabel = Util.Label({
		Text = "0", Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 40, Font = Fonts.Black,
		TextColor3 = result.Payout > 0 and Colors.Gold or Colors.TextMuted, ZIndex = 212, Parent = payout,
	})
	Util.CountTo(payLabel, 0, result.Payout, 1.2, function(n)
		return (result.Payout > 0 and "+" or "") .. Config.CurrencyIcon .. " " .. Format.Commas(n)
	end)
	local rpPanel = Components.Panel({ Size = UDim2.new(0.48, 0, 1, 0), Position = UDim2.fromScale(0.52, 0), Color = Colors.Panel2, StrokeColor = result.Delta >= 0 and Colors.Green or Colors.Red, ZIndex = 211, Parent = stats })
	Util.Label({ Text = "RANK POINTS", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 14), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 212, Parent = rpPanel })
	local rpLabel = Util.Label({
		Text = "", Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 40, Font = Fonts.Black,
		TextColor3 = result.Delta >= 0 and Colors.Green or Colors.Red, ZIndex = 212, Parent = rpPanel,
	})
	Util.CountTo(rpLabel, 0, result.Delta, 1.2, function(n)
		local v = math.floor(n + (n >= 0 and 0.5 or -0.5))
		return (v >= 0 and "+" or "") .. v .. " RP"
	end)
	-- rank progress
	local rankRow = New("Frame", { Size = UDim2.new(1, 0, 0, 110), Position = UDim2.fromOffset(0, 346), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
	local emblemSlot = New("Frame", { Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, ZIndex = 211, Parent = rankRow })
	Competitive.Emblem(emblemSlot, 100, result.RatingAfter, 212)
	local after = Ranks.Get(result.RatingAfter)
	Util.Label({ Text = after.Display, Size = UDim2.fromOffset(500, 34), Position = UDim2.fromOffset(120, 10), TextSize = 28, Font = Fonts.Black, TextColor3 = after.Color, ZIndex = 211, Parent = rankRow })
	Util.Label({
		Text = string.format("%s → %s RP", Format.Commas(result.RatingBefore), Format.Commas(result.RatingAfter)), Size = UDim2.fromOffset(500, 20), Position = UDim2.fromOffset(120, 44),
		TextSize = 15, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 211, Parent = rankRow,
	})
	local before = Ranks.Get(result.RatingBefore)
	local _, bar = Components.ProgressBar({ Size = UDim2.new(1, -130, 0, 14), Position = UDim2.fromOffset(120, 74), Colors = { after.Color, after.Color2 }, Value = before.TierIndex == after.TierIndex and before.Progress or 0, ZIndex = 211, Parent = rankRow })
	task.delay(0.5, function()
		bar.Set(after.Progress, true)
	end)
	if result.TierChanged then
		local tag = Util.Label({
			Text = result.Promoted and ("⬆ PROMOTED TO " .. string.upper(after.Tier)) or ("⬇ DEMOTED TO " .. string.upper(after.Tier)),
			Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(1, 0, 0, 10), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 0,
			BackgroundColor3 = result.Promoted and Colors.Green or Colors.Red, TextSize = 14, Font = Fonts.Black, ZIndex = 213, Parent = rankRow,
		})
		Util.Round(tag)
		New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = tag })
		if result.Promoted then
			task.delay(0.8, function()
				Effects.Burst(ctx.Layers.Effects, Vector2.new(800, 520), "effect_stars", 1)
			end)
		end
	end
	Components.Button({
		Text = "MAIN MENU", Size = UDim2.new(0.48, 0, 0, 62), Position = UDim2.new(0, 0, 1, -64), Color = Colors.Panel3, TextSize = 20, ZIndex = 212, Parent = body,
		OnClick = function()
			modal.Close()
			ctx.Router.Go("Home")
		end,
	})
	Components.Button({
		Text = "PLAY AGAIN", Icon = "⚔", Size = UDim2.new(0.48, 0, 0, 62), Position = UDim2.new(1, 0, 1, -64), AnchorPoint = Vector2.new(1, 0), Color = Colors.Gold, TextColor = Color3.fromRGB(45, 25, 0), TextSize = 20, ZIndex = 212, Parent = body,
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
	local dim = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, Visible = false, ZIndex = 600, Parent = layer })
	local label = Util.Label({ Text = "", Size = UDim2.fromOffset(800, 40), Position = UDim2.fromScale(0.5, 0.58), AnchorPoint = Vector2.new(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 24, Font = Fonts.Black, ZIndex = 601, Parent = dim })
	local spinner = Util.Label({ Text = "♠", Size = UDim2.fromOffset(80, 80), Position = UDim2.fromScale(0.5, 0.47), AnchorPoint = Vector2.new(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 64, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 601, Parent = dim })
	local api = {}
	local token = 0
	function api.Show(text)
		token += 1
		local t = token
		label.Text = text or "Loading..."
		dim.Visible = true
		task.spawn(function()
			local suits = { "♠", "♥", "♦", "♣" }
			local i = 0
			while dim.Visible and t == token do
				i += 1
				spinner.Text = suits[i % 4 + 1]
				spinner.TextColor3 = (i % 4 == 0 or i % 4 == 1) and Colors.Red or Colors.Gold
				Tween(spinner, 0.25, { Rotation = spinner.Rotation + 90 })
				task.wait(0.25)
			end
		end)
	end
	function api.Hide()
		token += 1
		dim.Visible = false
	end
	return api
end

return Modals
