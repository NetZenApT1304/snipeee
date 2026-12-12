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

	-- Profile chip -----------------------------------------------------------
	local profile = New("TextButton", {
		Name = "Profile",
		Size = UDim2.fromOffset(360, 64),
		Position = UDim2.fromOffset(20, 12),
		BackgroundColor3 = Color3.fromRGB(14, 16, 26),
		BackgroundTransparency = 0.15,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 51,
		Parent = bar,
	})
	Util.Round(profile)
	Util.Stroke(Colors.Stroke, 1.5, 0.2, profile)
	local avatar = AvatarView.new(profile, 56, {
		UserId = player.UserId,
		Name = player.DisplayName,
		Position = UDim2.fromOffset(4, 4),
		ZIndex = 52,
	})
	local nameLabel = Util.Label({
		Text = player.DisplayName,
		Size = UDim2.fromOffset(200, 24),
		Position = UDim2.fromOffset(70, 8),
		TextSize = 18,
		Font = Fonts.Black,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 52,
		Parent = profile,
	})
	local titleLabel = Util.Label({
		Text = "",
		Size = UDim2.fromOffset(200, 16),
		Position = UDim2.fromOffset(70, 30),
		TextSize = 13,
		Font = Fonts.Bold,
		ZIndex = 52,
		Parent = profile,
	})
	local levelBadge = Util.Label({
		Text = "1",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -12, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Purple,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 18,
		Font = Fonts.Black,
		ZIndex = 53,
		Parent = profile,
	})
	Util.Round(levelBadge)
	Util.Stroke(Colors.White, 2, 0.3, levelBadge)
	Util.Gradient({ Color3.fromRGB(190, 130, 255), Color3.fromRGB(110, 50, 220) }, 90, levelBadge)
	local xpBar, xpApi = Components.ProgressBar({
		Size = UDim2.fromOffset(220, 8),
		Position = UDim2.fromOffset(70, 50),
		Colors = { Color3.fromRGB(170, 110, 255), Color3.fromRGB(90, 200, 255) },
		ZIndex = 52,
		Parent = profile,
	})
	local _ = xpBar
	profile.Activated:Connect(function()
		ctx.Router.Go("Profile")
	end)

	-- Rank badge ------------------------------------------------------------------
	local rankChip = New("TextButton", {
		Name = "Rank",
		Size = UDim2.fromOffset(190, 52),
		Position = UDim2.fromOffset(394, 18),
		BackgroundColor3 = Color3.fromRGB(14, 16, 26),
		BackgroundTransparency = 0.15,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 51,
		Parent = bar,
	})
	Util.Round(rankChip)
	local rankStroke = Util.Stroke(Colors.Stroke, 1.5, 0.2, rankChip)
	local rankIcon = Util.Label({
		Text = "◈",
		Size = UDim2.fromOffset(44, 52),
		Position = UDim2.fromOffset(8, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 28,
		Font = Fonts.Black,
		ZIndex = 52,
		Parent = rankChip,
	})
	local rankName = Util.Label({
		Text = "Bronze III",
		Size = UDim2.fromOffset(130, 22),
		Position = UDim2.fromOffset(52, 6),
		TextSize = 16,
		Font = Fonts.Black,
		ZIndex = 52,
		Parent = rankChip,
	})
	local rankRP = Util.Label({
		Text = "0 RP",
		Size = UDim2.fromOffset(130, 18),
		Position = UDim2.fromOffset(52, 27),
		TextSize = 13,
		TextColor3 = Colors.TextDim,
		Font = Fonts.Bold,
		ZIndex = 52,
		Parent = rankChip,
	})
	rankChip.Activated:Connect(function()
		ctx.Router.Go("Competitive")
	end)

	-- Wallet --------------------------------------------------------------------
	local wallet, walletValue, walletIcon = Components.Pill({
		Size = UDim2.fromOffset(250, 52),
		Position = UDim2.new(1, -140, 0, 18),
		AnchorPoint = Vector2.new(1, 0),
		StrokeColor = Colors.GoldDark,
		TextSize = 22,
		ZIndex = 51,
		Parent = bar,
	})
	walletIcon.TextColor3 = Colors.Gold
	local plus = Components.IconButton({
		Icon = "+",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -6, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Colors.Green,
		TextSize = 26,
		Corner = 20,
		ZIndex = 53,
		Parent = wallet,
		OnClick = function()
			-- Chips are earned, never bought: the + opens the daily reward.
			ctx.OpenDaily()
		end,
	})
	local _p = plus

	Components.IconButton({
		Icon = "⚙",
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.new(1, -20, 0, 18),
		AnchorPoint = Vector2.new(1, 0),
		TextSize = 26,
		ZIndex = 51,
		Parent = bar,
		OnClick = function()
			ctx.OpenSettings()
		end,
	})
	Components.IconButton({
		Icon = "⌂",
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.new(1, -80, 0, 18),
		AnchorPoint = Vector2.new(1, 0),
		TextSize = 28,
		ZIndex = 51,
		Parent = bar,
		OnClick = function()
			ctx.Router.Go("Home")
		end,
	})

	local shownChips = nil
	local function render(data, prev)
		if not data then
			return
		end
		levelBadge.Text = tostring(data.Level)
		xpApi.Set(data.XP / math.max(1, data.XPNeeded), prev ~= nil)
		local title = ShopCatalog.Get(data.Equipped.Title)
		if title then
			titleLabel.Text = title.Data.Text
			titleLabel.TextColor3 = title.Data.Color1
		end
		avatar.SetFrame(data.Equipped.Frame)
		local rank = Ranks.Get(data.Rating)
		rankName.Text = rank.Display
		rankName.TextColor3 = rank.Color
		rankIcon.Text = rank.Icon
		rankIcon.TextColor3 = rank.Color
		rankStroke.Color = rank.Color2
		rankRP.Text = Format.Commas(data.Rating) .. " RP"
		if shownChips == nil then
			walletValue.Text = Format.Commas(data.Chips)
		elseif shownChips ~= data.Chips then
			local delta = data.Chips - shownChips
			Util.CountTo(walletValue, shownChips, data.Chips, 0.8, Format.Commas)
			local abs = wallet.AbsolutePosition
			local _a = abs
			Effects.FloatText(
				ctx.Layers.Effects,
				Vector2.new(1600 - 260, 96),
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
