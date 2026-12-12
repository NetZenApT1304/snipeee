--[[
	Modals
	Daily reward calendar, settings, ranked results and the loading overlay.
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
local Effects = require(UI.Effects)
local Sound = require(UI.Sound)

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
	local modal = Components.Modal(ctx.Layers.Overlay, { Title = "🎁 DAILY REWARDS", Size = Vector2.new(980, 470), Accent = Colors.Green })
	Util.Label({
		Text = "Log in every day to grow your streak. Miss a day and it resets to Day 1.",
		Size = UDim2.new(1, 0, 0, 22), TextSize = 16, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 210, Parent = modal.Body,
	})
	local row = New("Frame", { Size = UDim2.new(1, 0, 0, 200), Position = UDim2.fromOffset(0, 40), BackgroundTransparency = 1, ZIndex = 210, Parent = modal.Body })
	Util.List(Enum.FillDirection.Horizontal, 10, row, Enum.HorizontalAlignment.Center)
	local daily = data.Daily
	local nextDay = daily.CanClaim and daily.NextStreak or (daily.Streak % #Config.DailyRewards + 1)
	local cells = {}
	for day, amount in Config.DailyRewards do
		local claimed = (daily.CanClaim and day < nextDay) or (not daily.CanClaim and day <= daily.Streak)
		local isNext = daily.CanClaim and day == nextDay
		local big = day == #Config.DailyRewards
		local cell = Components.Panel({
			Size = UDim2.fromOffset(big and 150 or 116, 190),
			Color = isNext and Color3.fromRGB(30, 90, 60) or Colors.Panel2,
			StrokeColor = isNext and Colors.Green or (big and Colors.Gold or Colors.Stroke),
			StrokeThickness = isNext and 3 or 1.5,
			LayoutOrder = day,
			ZIndex = 211,
			Parent = row,
		})
		Util.Label({ Text = "DAY " .. day, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 12), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Black, TextColor3 = Colors.TextDim, ZIndex = 212, Parent = cell })
		Util.Label({ Text = big and "💰" or Config.CurrencyIcon, Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 42), TextXAlignment = Enum.TextXAlignment.Center, TextSize = big and 48 or 40, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 212, Parent = cell })
		Util.Label({ Text = Format.Commas(amount), Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 110), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = Fonts.Black, ZIndex = 212, Parent = cell })
		if claimed then
			local check = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 215, Parent = cell })
			Util.Corner(16, check)
			Util.Label({ Text = "✔", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 54, Font = Fonts.Black, TextColor3 = Colors.Green, ZIndex = 216, Parent = check })
		end
		cells[day] = cell
	end
	local claimBtn
	claimBtn = Components.Button({
		Text = daily.CanClaim and ("CLAIM DAY " .. nextDay .. "  •  " .. Config.CurrencyIcon .. " " .. Format.Commas(Config.DailyRewards[nextDay])) or "COME BACK TOMORROW",
		Size = UDim2.new(1, 0, 0, 70), Position = UDim2.new(0, 0, 1, -74), Color = daily.CanClaim and Colors.Green or Colors.Panel3, TextSize = 24, ZIndex = 212, Parent = modal.Body,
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
	if not daily.CanClaim then
		claimBtn.SetEnabled(false)
	end
end

-- =================================================================== Settings
function Modals.Settings(ctx)
	local State = ctx.State
	local modal = Components.Modal(ctx.Layers.Overlay, { Title = "⚙ SETTINGS", Size = Vector2.new(600, 500), Accent = Colors.Blue })
	local list = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 210, Parent = modal.Body })
	Util.List(Enum.FillDirection.Vertical, 10, list)
	local rows = {
		{ "Sound", "Sound effects", "Chips, cards and UI sounds." },
		{ "FourColor", "Four-colour deck", "Gives each suit its own colour (♦ blue, ♣ green)." },
		{ "HandHelper", "Hand strength helper", "Shows what you're holding at the table." },
		{ "ConfirmAllIn", "Confirm all-in", "Click twice before shoving your whole stack." },
	}
	for i, r in rows do
		local row = Components.Panel({ Size = UDim2.new(1, 0, 0, 80), Color = Colors.Panel2, LayoutOrder = i, ZIndex = 211, Parent = list })
		Util.Label({ Text = r[2], Size = UDim2.new(1, -110, 0, 26), Position = UDim2.fromOffset(18, 14), TextSize = 19, Font = Fonts.Black, ZIndex = 212, Parent = row })
		Util.Label({ Text = r[3], Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(18, 42), TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextDim, ZIndex = 212, Parent = row })
		Components.Toggle({
			Value = State.Setting(r[1]) ~= false,
			Position = UDim2.new(1, -18, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			ZIndex = 212,
			Parent = row,
			OnChanged = function(v)
				State.SetSetting(r[1], v)
				if r[1] == "Sound" then
					Sound.Enabled = v
				end
			end,
		})
	end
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
