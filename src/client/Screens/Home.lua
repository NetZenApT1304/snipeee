--[[
	Home
	Main menu: animated logo with fanned cards, the two big mode cards
	(Casual / Competitive), quick tiles (Shop, Profile, Leaderboard, Daily
	reward, Free chips) and a rotating tips footer.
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
local CardView = require(UI.CardView)
local Effects = require(UI.Effects)
local Sound = require(UI.Sound)

local ScreenBase = require(script.Parent.ScreenBase)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Home = {}

local function modeCard(parent, opts)
	local card = New("TextButton", {
		Name = opts.Name,
		Size = UDim2.fromOffset(520, 350),
		Position = opts.Position,
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "",
		ClipsDescendants = true,
		Parent = parent,
	})
	Util.Corner(24, card)
	Util.Gradient({ opts.Color1, opts.Color2 }, 120, card)
	local stroke = Util.Stroke(opts.Accent, 3, 0.35, card)
	local scale = New("UIScale", { Parent = card })

	-- big faint suit watermark
	Util.Label({
		Text = opts.Watermark,
		Size = UDim2.fromOffset(360, 360),
		Position = UDim2.new(1, 40, 0.5, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 340,
		TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 0.9,
		Font = Fonts.Black,
		Rotation = 12,
		Parent = card,
	})
	-- shine sweep
	local shine = New("Frame", {
		Size = UDim2.new(0, 120, 2, 0),
		Position = UDim2.new(-0.4, 0, -0.5, 0),
		Rotation = 25,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Parent = card,
	})
	Util.Gradient(
		{ Color3.new(1, 1, 1), Color3.new(1, 1, 1) },
		0,
		shine,
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
	)
	local tag = Util.Label({
		Text = opts.Tag,
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(32, 30),
		BackgroundTransparency = 0.3,
		BackgroundColor3 = Color3.new(0, 0, 0),
		TextSize = 14,
		Font = Fonts.Black,
		TextColor3 = opts.Accent,
		Parent = card,
	})
	Util.Round(tag)
	New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = tag })
	local title = Util.Label({
		Text = opts.Title,
		Size = UDim2.fromOffset(460, 64),
		Position = UDim2.fromOffset(30, 66),
		TextSize = 58,
		Font = Fonts.Black,
		Parent = card,
	})
	New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 2, Parent = title })
	Util.Label({
		Text = opts.Description,
		Size = UDim2.fromOffset(380, 70),
		Position = UDim2.fromOffset(32, 134),
		TextSize = 18,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Fonts.Medium,
		TextColor3 = Color3.fromRGB(230, 235, 245),
		Parent = card,
	})
	local info = Util.Label({
		Name = "Info",
		Text = "",
		Size = UDim2.fromOffset(420, 22),
		Position = UDim2.fromOffset(32, 214),
		TextSize = 15,
		Font = Fonts.Bold,
		TextColor3 = opts.Accent,
		RichText = true,
		Parent = card,
	})
	local button = Components.Button({
		Text = opts.ButtonText,
		Icon = "▶",
		Size = UDim2.fromOffset(456, 64),
		Position = UDim2.new(0, 32, 1, -96),
		Color = opts.ButtonColor,
		TextSize = 24,
		Parent = card,
		OnClick = opts.OnClick,
	})

	card.MouseEnter:Connect(function()
		Tween(scale, 0.2, { Scale = 1.025 }, Enum.EasingStyle.Back)
		Tween(stroke, 0.2, { Transparency = 0 })
		shine.Position = UDim2.new(-0.4, 0, -0.5, 0)
		Tween(shine, 0.7, { Position = UDim2.new(1.3, 0, -0.5, 0) }, Enum.EasingStyle.Sine)
		Sound.Play("Hover")
	end)
	card.MouseLeave:Connect(function()
		Tween(scale, 0.2, { Scale = 1 })
		Tween(stroke, 0.2, { Transparency = 0.35 })
	end)
	card.Activated:Connect(function()
		Sound.Play("Click")
		if opts.OnClick then
			opts.OnClick()
		end
	end)
	return card, info, button
end

local function tile(parent, opts)
	local t = New("TextButton", {
		Name = opts.Name,
		Size = UDim2.fromOffset(250, 104),
		BackgroundColor3 = Colors.Panel,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = opts.Order,
		Parent = parent,
	})
	Util.Corner(18, t)
	Util.Gradient({ Util.Shade(Colors.Panel2, 0.05), Colors.Panel }, 90, t)
	local stroke = Util.Stroke(Colors.Stroke, 1.5, 0.3, t)
	local scale = New("UIScale", { Parent = t })
	local iconBg = New("Frame", {
		Size = UDim2.fromOffset(64, 64),
		Position = UDim2.new(0, 18, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = opts.Color,
		Parent = t,
	})
	Util.Corner(16, iconBg)
	Util.Gradient({ Util.Shade(opts.Color, 0.25), Util.Shade(opts.Color, -0.25) }, 90, iconBg)
	Util.Label({
		Text = opts.Icon,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 32,
		Font = Fonts.Black,
		Parent = iconBg,
	})
	Util.Label({
		Text = opts.Title,
		Size = UDim2.fromOffset(150, 26),
		Position = UDim2.fromOffset(96, 26),
		TextSize = 20,
		Font = Fonts.Black,
		Parent = t,
	})
	local sub = Util.Label({
		Name = "Sub",
		Text = opts.Sub or "",
		Size = UDim2.fromOffset(150, 20),
		Position = UDim2.fromOffset(96, 54),
		TextSize = 14,
		Font = Fonts.Medium,
		TextColor3 = Colors.TextDim,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = t,
	})
	local badge = Util.Label({
		Name = "Badge",
		Text = "!",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -10, 0, 10),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Red,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 16,
		Font = Fonts.Black,
		Visible = false,
		Parent = t,
	})
	Util.Round(badge)
	t.MouseEnter:Connect(function()
		Sound.Play("Hover")
		Tween(scale, 0.15, { Scale = 1.05 }, Enum.EasingStyle.Back)
		Tween(stroke, 0.15, { Color = opts.Color, Transparency = 0 })
		Tween(iconBg, 0.3, { Rotation = 8 }, Enum.EasingStyle.Back)
	end)
	t.MouseLeave:Connect(function()
		Tween(scale, 0.15, { Scale = 1 })
		Tween(stroke, 0.15, { Color = Colors.Stroke, Transparency = 0.3 })
		Tween(iconBg, 0.3, { Rotation = 0 })
	end)
	t.Activated:Connect(function()
		Sound.Play("Click")
		opts.OnClick()
	end)
	return t, sub, badge
end

function Home.new(ctx)
	local screen = ScreenBase.new(ctx, "Home")
	local frame = screen.Frame
	local State = ctx.State

	-- Logo ------------------------------------------------------------------------
	local logo = New("Frame", {
		Name = "Logo",
		Size = UDim2.fromOffset(900, 170),
		Position = UDim2.fromOffset(800, 182),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	local logoText = Util.Label({
		Text = Config.GameName,
		Size = UDim2.new(1, 0, 0, 110),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 112,
		Font = Fonts.Black,
		ZIndex = 3,
		Parent = logo,
	})
	local logoGrad = Util.Gradient({ Color3.fromRGB(255, 248, 210), Colors.Gold, Colors.GoldDark }, 90, logoText)
	New("UIStroke", { Color = Color3.fromRGB(60, 30, 0), Thickness = 4, Parent = logoText })
	local sub = Util.Label({
		Text = "♠  " .. Config.GameSubtitle .. "  ♥",
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.fromOffset(0, 112),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 26,
		Font = Fonts.Black,
		TextColor3 = Colors.Text,
		ZIndex = 3,
		Parent = logo,
	})
	New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 2, Parent = sub })

	-- fanned cards behind the logo
	local fan = {}
	local fanCards = {
		{ Card = Cards.Make(14, 1), X = -470, Rot = -18 },
		{ Card = Cards.Make(13, 2), X = -400, Rot = -6 },
		{ Card = Cards.Make(14, 2), X = 400, Rot = 6 },
		{ Card = Cards.Make(14, 3), X = 470, Rot = 18 },
	}
	for i, f in fanCards do
		local cv = CardView.new(logo, Vector2.new(96, 134), {
			Position = UDim2.new(0.5, f.X, 0.5, 10),
			Rotation = f.Rot,
			ZIndex = 1,
		})
		cv:SetCard(f.Card)
		cv:ShowFace()
		fan[i] = { View = cv, Base = f }
	end

	-- Mode cards ----------------------------------------------------------------
	local _, casualInfo = modeCard(frame, {
		Name = "Casual",
		Position = UDim2.fromOffset(268, 300),
		Color1 = Color3.fromRGB(34, 150, 96),
		Color2 = Color3.fromRGB(10, 52, 40),
		Accent = Color3.fromRGB(150, 255, 190),
		Watermark = "♣",
		Tag = "CASH GAMES",
		Title = "CASUAL",
		Description = "Drop into a cash table, play as long as you like and cash out any time. Five stake levels from Back Alley to the Royal Vault.",
		ButtonText = "PLAY CASUAL",
		ButtonColor = Color3.fromRGB(40, 175, 105),
		OnClick = function()
			ctx.Router.Go("Casual")
		end,
	})
	local _, rankedInfo = modeCard(frame, {
		Name = "Competitive",
		Position = UDim2.fromOffset(812, 300),
		Color1 = Color3.fromRGB(120, 60, 220),
		Color2 = Color3.fromRGB(36, 14, 70),
		Accent = Color3.fromRGB(255, 215, 110),
		Watermark = "♛",
		Tag = "RANKED SIT & GO",
		Title = "COMPETITIVE",
		Description = "Six players. Rising blinds. Last one standing. Earn RP and climb from Bronze all the way to Legend.",
		ButtonText = "FIND MATCH",
		ButtonColor = Color3.fromRGB(230, 160, 30),
		OnClick = function()
			ctx.Router.Go("Competitive")
		end,
	})

	-- Tiles -----------------------------------------------------------------------
	local tiles = New("Frame", {
		Size = UDim2.fromOffset(1330, 104),
		Position = UDim2.fromOffset(800, 680),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	Util.List(Enum.FillDirection.Horizontal, 20, tiles, Enum.HorizontalAlignment.Center)
	local _, shopSub, shopBadge = tile(tiles, {
		Name = "Shop", Order = 1, Icon = "🛒", Title = "SHOP", Sub = "Cosmetics & chips", Color = Colors.Purple,
		OnClick = function()
			ctx.Router.Go("Shop")
		end,
	})
	tile(tiles, {
		Name = "Profile", Order = 2, Icon = "☺", Title = "PROFILE", Sub = "Stats & collection", Color = Colors.Blue,
		OnClick = function()
			ctx.Router.Go("Profile")
		end,
	})
	tile(tiles, {
		Name = "Leaderboard", Order = 3, Icon = "♛", Title = "RANKINGS", Sub = "Top players", Color = Colors.Orange,
		OnClick = function()
			ctx.Router.Go("Leaderboard")
		end,
	})
	local _, dailySub, dailyBadge = tile(tiles, {
		Name = "Daily", Order = 4, Icon = "🎁", Title = "DAILY", Sub = "", Color = Colors.Green,
		OnClick = function()
			ctx.OpenDaily()
		end,
	})
	local freeTile, freeSub, freeBadge = tile(tiles, {
		Name = "Free", Order = 5, Icon = Config.CurrencyIcon, Title = "FREE CHIPS", Sub = "", Color = Colors.Gold,
		OnClick = function()
			local res = State.Invoke("ClaimBailout")
			if res.Ok then
				ctx.Toast.Show(string.format("+%s free chips. Good luck!", Format.Commas(res.Amount)), "success")
				Effects.Burst(ctx.Layers.Effects, Vector2.new(800, 730), "effect_none", 1.2)
			else
				ctx.Toast.Show(res.Error or "Unavailable", "warning")
			end
		end,
	})

	-- Footer tip ------------------------------------------------------------------
	local tip = Util.Label({
		Text = "",
		Size = UDim2.fromOffset(1200, 30),
		Position = UDim2.fromOffset(800, 830),
		AnchorPoint = Vector2.new(0.5, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 17,
		Font = Fonts.Medium,
		TextColor3 = Colors.TextDim,
		RichText = true,
		Parent = frame,
	})
	local online = Util.Label({
		Text = "",
		Size = UDim2.fromOffset(300, 24),
		Position = UDim2.fromOffset(1580, 870),
		AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 14,
		Font = Fonts.Bold,
		TextColor3 = Colors.TextMuted,
		Parent = frame,
	})

	local tipIndex = math.random(1, #Theme.Tips)
	local function nextTip()
		tipIndex = tipIndex % #Theme.Tips + 1
		tip.TextTransparency = 1
		tip.Text = '<font color="#FFCA4A"><b>TIP</b></font>   ' .. Theme.Tips[tipIndex]
		Tween(tip, 0.4, { TextTransparency = 0 })
	end
	nextTip()

	local function render(data)
		if not data then
			return
		end
		local rank = Ranks.Get(data.Rating)
		rankedInfo.Text = string.format(
			'%s  •  %s RP  •  Entry %s %s',
			rank.Display,
			Format.Commas(data.Rating),
			Config.CurrencyIcon,
			Format.Commas(Config.Competitive.EntryFee)
		)
		local canClaim = data.Daily and data.Daily.CanClaim
		dailyBadge.Visible = canClaim
		dailySub.Text = canClaim and ("Day " .. data.Daily.NextStreak .. " ready!") or ("Streak: " .. data.Daily.Streak .. " day(s)")
		local eligible = data.Chips < Config.Bailout.Threshold and not data.AtTable
		freeTile.Visible = eligible
		freeBadge.Visible = eligible and data.BailoutReadyIn <= 0
		freeSub.Text = data.BailoutReadyIn > 0 and ("Ready in " .. Format.Time(data.BailoutReadyIn)) or "Claim now!"
		local unowned = 0
		for _, id in data.Featured or {} do
			if not data.Owned[id] then
				unowned += 1
			end
		end
		shopBadge.Visible = unowned > 0
		shopBadge.Text = tostring(unowned)
		shopSub.Text = unowned > 0 and (unowned .. " featured deals today") or "Cosmetics & chips"
	end
	State.DataChanged:Connect(function(data)
		render(data)
	end)

	local alive = false
	function screen.OnShow()
		alive = true
		render(State.Data)
		-- animate logo in
		logoText.TextTransparency = 1
		Tween(logoText, 0.6, { TextTransparency = 0 })
		for i, f in fan do
			f.View.Frame.Position = UDim2.new(0.5, 0, 0.5, 10)
			f.View.Frame.Rotation = 0
			Tween(f.View.Frame, 0.7, { Position = UDim2.new(0.5, f.Base.X, 0.5, 10), Rotation = f.Base.Rot }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, i * 0.05)
		end
		task.spawn(function()
			local lobby = State.Invoke("GetLobby")
			if lobby and lobby.Casual then
				local seated = 0
				for _, s in lobby.Casual do
					seated += s.Players
				end
				casualInfo.Text = string.format("%d playing now  •  Blinds from %d/%d", seated, Config.CasualStakes[1].SmallBlind, Config.CasualStakes[1].BigBlind)
				online.Text = string.format("● %d online on this server", lobby.Online or 1)
			end
		end)
		task.spawn(function()
			local t0 = os.clock()
			local nextTipAt = os.clock() + 7
			while alive do
				local t = os.clock() - t0
				for i, f in fan do
					f.View.Frame.Position = UDim2.new(0.5, f.Base.X, 0.5, 10 + math.sin(t * 1.4 + i) * 6)
				end
				logoGrad.Offset = Vector2.new(0, math.sin(t * 0.8) * 0.15)
				if os.clock() > nextTipAt then
					nextTipAt = os.clock() + 7
					nextTip()
				end
				task.wait()
			end
		end)
	end
	function screen.OnHide()
		alive = false
	end
	return screen
end

return Home
