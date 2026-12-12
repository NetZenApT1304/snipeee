--[[
	TopBar
	Persistent header on menu screens: profile chip (avatar, name, level, XP),
	rank badge, chip wallet with animated counter and quick buttons.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Format)
local Ranks = require(Shared.Ranks)
local ShopCatalog = require(Shared.ShopCatalog)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local AvatarView = require(UI.AvatarView)
local Effects = require(UI.Effects)

local Competitive = require(script.Parent.Competitive)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local TopBar = {}

function TopBar.new(ctx)
	local player = Players.LocalPlayer
	local bar = New("Frame", {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, 84),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = ctx.Layers.Top,
	})
	local shade = New("Frame", {
		Size = UDim2.new(1, 0, 1, 20),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 50,
		Parent = bar,
	})
	Util.Gradient(
		{ Color3.new(0, 0, 0), Color3.new(0, 0, 0) },
		90,
		shade,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	)

	-- a gold hairline that fades out at both ends, under the bar
	local line = New("Frame", { Size = UDim2.new(1, -40, 0, 1), Position = UDim2.new(0, 20, 0, 88), BackgroundColor3 = Colors.Gold, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 50, Parent = bar })
	Util.Gradient({ Colors.White, Colors.White }, 0, line, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }))

	local function chipBase(name, size, pos, anchor)
		local b = New("TextButton", {
			Name = name, Size = size, Position = pos, AnchorPoint = anchor or Vector2.zero, BackgroundColor3 = Color3.fromRGB(16, 19, 31),
			BackgroundTransparency = 0.1, AutoButtonColor = false, Text = "", ZIndex = 51, Parent = bar,
		})
		Util.Round(b)
		Util.Gradient({ Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 175, 195) }, 90, b)
		local stroke = Util.Stroke(Colors.Stroke, 1.5, 0.25, b)
		local scale = New("UIScale", { Parent = b })
		b.MouseEnter:Connect(function()
			Tween(scale, 0.12, { Scale = 1.03 }, Enum.EasingStyle.Back)
			Tween(stroke, 0.12, { Transparency = 0 })
		end)
		b.MouseLeave:Connect(function()
			Tween(scale, 0.12, { Scale = 1 })
			Tween(stroke, 0.12, { Transparency = 0.25 })
		end)
		return b, stroke
	end

	-- Profile chip -----------------------------------------------------------
	local profile = chipBase("Profile", UDim2.fromOffset(380, 64), UDim2.fromOffset(20, 12))
	local avatar = AvatarView.new(profile, 56, {
		UserId = player.UserId,
		Name = player.DisplayName,
		Position = UDim2.fromOffset(4, 4),
		ZIndex = 52,
	})
	local nameLabel = Util.Label({
		Text = player.DisplayName, Size = UDim2.fromOffset(190, 22), Position = UDim2.fromOffset(70, 7), TextSize = 18, Font = Fonts.Black,
		TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 52, Parent = profile,
	})
	local titleLabel = Util.Label({ Text = "", Size = UDim2.fromOffset(190, 16), Position = UDim2.fromOffset(70, 28), TextSize = 12, Font = Fonts.Black, ZIndex = 52, Parent = profile })
	local titleGrad = nil
	local xpBar, xpApi = Components.ProgressBar({
		Size = UDim2.fromOffset(170, 7), Position = UDim2.fromOffset(70, 49), Colors = { Color3.fromRGB(170, 110, 255), Color3.fromRGB(90, 200, 255) }, ZIndex = 52, Parent = profile,
	})
	local _ = xpBar
	local xpText = Util.Label({
		Text = "", Size = UDim2.fromOffset(70, 14), Position = UDim2.fromOffset(246, 45), TextSize = 11, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 52, Parent = profile,
	})
	local levelBadge = New("Frame", {
		Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Colors.White, ZIndex = 53, Parent = profile,
	})
	Util.Round(levelBadge)
	Util.Stroke(Colors.White, 2, 0.35, levelBadge)
	Util.Gradient({ Color3.fromRGB(190, 130, 255), Color3.fromRGB(110, 50, 220) }, 90, levelBadge)
	Util.Label({ Text = "LV", Size = UDim2.new(1, 0, 0, 12), Position = UDim2.fromOffset(0, 7), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 10, Font = Fonts.Black, TextColor3 = Color3.fromRGB(230, 215, 255), ZIndex = 54, Parent = levelBadge })
	local levelText = Util.Label({ Text = "1", Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 19, Font = Fonts.Black, ZIndex = 54, Parent = levelBadge })
	profile.Activated:Connect(function()
		ctx.Router.Go("Profile")
	end)

	-- Rank badge ------------------------------------------------------------------
	local rankChip, rankStroke = chipBase("Rank", UDim2.fromOffset(210, 64), UDim2.fromOffset(412, 12))
	local rankTint = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Colors.White, BackgroundTransparency = 0.88, ZIndex = 51, Parent = rankChip })
	Util.Round(rankTint)
	Util.Gradient({ Colors.White, Colors.White }, 0, rankTint, NumberSequence.new(0, 1))
	local emblemSlot = New("Frame", { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(8, 3), BackgroundTransparency = 1, ZIndex = 52, Parent = rankChip })
	local rankName = Util.Label({ Text = "Bronze III", Size = UDim2.fromOffset(140, 20), Position = UDim2.fromOffset(64, 9), TextSize = 16, Font = Fonts.Black, ZIndex = 52, Parent = rankChip })
	local rankRP = Util.Label({ Text = "0 RP", Size = UDim2.fromOffset(140, 14), Position = UDim2.fromOffset(64, 29), TextSize = 12, TextColor3 = Colors.TextDim, Font = Fonts.Bold, ZIndex = 52, Parent = rankChip })
	local _, rankBar = Components.ProgressBar({ Size = UDim2.fromOffset(128, 5), Position = UDim2.fromOffset(64, 48), ZIndex = 52, Parent = rankChip })
	rankChip.Activated:Connect(function()
		ctx.Router.Go("Competitive")
	end)

	-- Wallet --------------------------------------------------------------------
	local wallet, walletValue, walletIcon = Components.Pill({
		Size = UDim2.fromOffset(250, 56),
		Position = UDim2.new(1, -156, 0, 16),
		AnchorPoint = Vector2.new(1, 0),
		Color = Color3.fromRGB(34, 26, 10),
		StrokeColor = Colors.GoldDark,
		TextSize = 22,
		ZIndex = 51,
		Parent = bar,
	})
	Util.Gradient({ Color3.fromRGB(255, 240, 200), Color3.fromRGB(150, 130, 100) }, 90, wallet)
	walletIcon.TextColor3 = Colors.Gold
	walletValue.TextColor3 = Colors.GoldLight
	-- soft glow behind the chip icon
	local iconGlow = New("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(24, 28), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Colors.Gold, BackgroundTransparency = 0.82, ZIndex = 51, Parent = wallet })
	Util.Round(iconGlow)
	local plus = Components.IconButton({
		Icon = "+",
		Size = UDim2.fromOffset(42, 42),
		Position = UDim2.new(1, -7, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Colors.Green,
		TextSize = 26,
		Corner = 21,
		ZIndex = 53,
		Parent = wallet,
		OnClick = function()
			-- Chips are earned, never bought: the + opens the daily reward.
			ctx.OpenDaily()
		end,
	})
	local plusDot = New("Frame", {
		Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, 2, 0, -2), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Colors.Red, Visible = false, ZIndex = 56, Parent = plus,
	})
	Util.Round(plusDot)
	Util.Stroke(Color3.fromRGB(16, 19, 31), 2, 0, plusDot)

	-- Navigation buttons, grouped in one pill ----------------------------------
	local nav = New("Frame", {
		Size = UDim2.fromOffset(124, 56), Position = UDim2.new(1, -20, 0, 16), AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.fromRGB(16, 19, 31), BackgroundTransparency = 0.1, ZIndex = 51, Parent = bar,
	})
	Util.Round(nav)
	Util.Stroke(Colors.Stroke, 1.5, 0.25, nav)
	Components.IconButton({
		Icon = "⌂", Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(5, 4), TextSize = 26, Corner = 24, Color = Color3.fromRGB(30, 35, 54), ZIndex = 52, Parent = nav,
		OnClick = function()
			ctx.Router.Go("Home")
		end,
	})
	Components.IconButton({
		Icon = "⚙", Size = UDim2.fromOffset(48, 48), Position = UDim2.new(1, -5, 0, 4), AnchorPoint = Vector2.new(1, 0), TextSize = 24, Corner = 24, Color = Color3.fromRGB(30, 35, 54), ZIndex = 52, Parent = nav,
		OnClick = function()
			ctx.OpenSettings()
		end,
	})

	local shownChips = nil
	local shownRating = nil
	local function render(data, prev)
		if not data then
			return
		end
		levelText.Text = tostring(data.Level)
		xpApi.Set(data.XP / math.max(1, data.XPNeeded), prev ~= nil)
		xpText.Text = Format.Short(data.XP) .. "/" .. Format.Short(data.XPNeeded)
		local title = ShopCatalog.Get(data.Equipped.Title)
		if title then
			titleLabel.Text = string.upper(title.Data.Text)
			titleLabel.TextColor3 = Colors.White
			if titleGrad then
				titleGrad:Destroy()
			end
			titleGrad = Util.Gradient({ title.Data.Color1, title.Data.Color2 }, 0, titleLabel)
		end
		plusDot.Visible = data.Daily ~= nil and data.Daily.CanClaim == true
		avatar.SetFrame(data.Equipped.Frame)
		local rank = Ranks.Get(data.Rating)
		rankName.Text = rank.Display
		rankName.TextColor3 = rank.Color
		rankStroke.Color = rank.Color2
		rankTint.BackgroundColor3 = rank.Color
		rankRP.Text = Format.Commas(data.Rating) .. " RP"
		rankBar.Set(rank.Progress, prev ~= nil)
		rankBar.SetColors({ rank.Color, Util.Shade(rank.Color2, 0.2) })
		if shownRating ~= data.Rating then
			shownRating = data.Rating
			Util.Clear(emblemSlot)
			Competitive.Emblem(emblemSlot, 50, data.Rating, 53)
		end
		if shownChips == nil then
			walletValue.Text = Format.Commas(data.Chips)
		elseif shownChips ~= data.Chips then
			local delta = data.Chips - shownChips
			Util.CountTo(walletValue, shownChips, data.Chips, 0.8, Format.Commas)
			Effects.FloatText(
				ctx.Layers.Effects,
				Vector2.new(1600 - 280, 100),
				(delta > 0 and "+" or "") .. Format.Commas(delta),
				delta > 0 and Colors.Green or Colors.Red,
				22
			)
			Tween(walletIcon, 0.1, { TextSize = 34 }).Completed:Connect(function()
				Tween(walletIcon, 0.2, { TextSize = 26 })
			end)
		end
		shownChips = data.Chips
	end
	ctx.State.DataChanged:Connect(render)
	render(ctx.State.Data, nil)

	local api = { Instance = bar }
	function api.SetVisible(on: boolean)
		if on then
			bar.Visible = true
			Tween(bar, 0.25, { Position = UDim2.fromOffset(0, 0) })
		else
			Tween(bar, 0.2, { Position = UDim2.fromOffset(0, -100) })
			task.delay(0.2, function()
				if bar.Position.Y.Offset < -50 then
					bar.Visible = false
				end
			end)
		end
	end
	local _n = nameLabel
	return api
end

return TopBar
