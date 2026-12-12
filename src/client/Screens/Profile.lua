--[[
	Profile
	Player card (avatar + frame, title, level, rank), detailed stats grid,
	equipped loadout with previews, and collection progress per category.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Ranks = require(Shared.Ranks)
local ShopCatalog = require(Shared.ShopCatalog)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local AvatarView = require(UI.AvatarView)

local ScreenBase = require(script.Parent.ScreenBase)
local Previews = require(script.Parent.Previews)
local Competitive = require(script.Parent.Competitive)

local New = Util.New
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Profile = {}

function Profile.new(ctx)
	local screen = ScreenBase.new(ctx, "Profile")
	local frame = screen.Frame
	local State = ctx.State
	local player = Players.LocalPlayer
	screen.AddHeader("PROFILE", "Your poker career at a glance")

	local body = New("Frame", { Size = UDim2.fromOffset(1520, 660), Position = UDim2.fromOffset(40, 196), BackgroundTransparency = 1, Parent = frame })

	-- small rounded tag (same look as the shop's tags)
	local function tag(parent, text, bg, fg, order)
		local l = Util.Label({
			Text = text, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 0, BackgroundColor3 = bg, TextColor3 = fg or Color3.fromRGB(16, 16, 24),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, Font = Fonts.Black,
			LayoutOrder = order or 0, ZIndex = 8, Parent = parent,
		})
		Util.Round(l)
		New("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), Parent = l })
		return l
	end

	-- tinted square holding an emoji/glyph
	local function iconTile(parent, icon, color, size, pos)
		local t = Util.Label({
			Text = icon, Size = UDim2.fromOffset(size, size), Position = pos, BackgroundTransparency = 0.82, BackgroundColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = math.floor(size * 0.5), Font = Fonts.Black, TextColor3 = color, ZIndex = 3, Parent = parent,
		})
		Util.Corner(math.floor(size * 0.28), t)
		Util.Stroke(color, 1.5, 0.6, t)
		return t
	end

	-- dark inset box used to group sections inside the player card
	local function inset(parent, y, h)
		local f = New("Frame", {
			Size = UDim2.new(1, -40, 0, h), Position = UDim2.fromOffset(20, y), BackgroundColor3 = Color3.fromRGB(12, 14, 24),
			BackgroundTransparency = 0.25, ZIndex = 2, Parent = parent,
		})
		Util.Corner(14, f)
		Util.Stroke(Colors.Stroke, 1, 0.55, f)
		return f
	end

	local function sectionTitle(parent, text, x, y, color)
		return Util.Label({ Text = text, Size = UDim2.fromOffset(300, 18), Position = UDim2.fromOffset(x, y), TextSize = 13, Font = Fonts.Black, TextColor3 = color or Colors.TextMuted, ZIndex = 3, Parent = parent })
	end

	local function render(data)
		Util.Clear(body)
		if not data then
			return
		end
		local rank = Ranks.Get(data.Rating)
		local st = data.Stats

		-- Player card ------------------------------------------------------------------------
		local card = Components.Panel({ Size = UDim2.fromOffset(420, 660), Color = Colors.Panel, Clip = true, Parent = body })
		-- banner: rank-coloured wash with a suit watermark, fading into the card
		local banner = New("Frame", { Size = UDim2.new(1, 0, 0, 190), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, Parent = card })
		Util.Corner(16, banner)
		Util.Gradient({ Util.Shade(rank.Color, -0.25), Util.Shade(rank.Color2, -0.55) }, 35, banner)
		local fade = New("Frame", { Size = UDim2.new(1, 0, 0, 110), Position = UDim2.new(0, 0, 1, -110), BackgroundColor3 = Colors.Panel, BorderSizePixel = 0, Parent = banner })
		Util.Gradient({ Colors.Panel, Colors.Panel }, 90, fade, NumberSequence.new(1, 0))
		for i, suit in { "♠", "♥", "♣", "♦" } do
			Util.Label({
				Text = suit, Size = UDim2.fromOffset(120, 120), Position = UDim2.fromOffset(-30 + (i - 1) * 120, i % 2 == 0 and -10 or -40),
				TextXAlignment = Enum.TextXAlignment.Center, TextSize = 110, Font = Fonts.Black, TextColor3 = Colors.White, TextTransparency = 0.9, Rotation = (i % 2 == 0) and 12 or -12, Parent = banner,
			})
		end
		local glow = New("Frame", {
			Size = UDim2.fromOffset(210, 210), Position = UDim2.fromOffset(210, 132), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = rank.Color, BackgroundTransparency = 0.85, ZIndex = 2, Parent = card,
		})
		Util.Round(glow)
		AvatarView.new(card, 140, {
			UserId = player.UserId,
			Name = player.DisplayName,
			Frame = data.Equipped.Frame,
			Position = UDim2.fromOffset(210, 62),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 5,
		})
		-- level badge pinned to the avatar
		-- (the gradient sits on a frame so it doesn't tint the number)
		local lvl = New("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(258, 164), BackgroundColor3 = Colors.White, ZIndex = 9, Parent = card })
		Util.Round(lvl)
		Util.Gradient({ Color3.fromRGB(190, 130, 255), Colors.PurpleDark }, 90, lvl)
		Util.Stroke(Colors.Panel, 3, 0, lvl)
		Util.Label({ Text = tostring(data.Level), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, Font = Fonts.Black, ZIndex = 10, Parent = lvl })

		Util.Label({ Text = player.DisplayName, Size = UDim2.new(1, -40, 0, 38), Position = UDim2.fromOffset(20, 212), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 30, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = card })
		Util.Label({ Text = "@" .. player.Name, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 248), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = card })
		local title = ShopCatalog.Get(data.Equipped.Title)
		if title then
			local chip = New("Frame", {
				Size = UDim2.fromOffset(math.clamp(#title.Data.Text * 12 + 44, 120, 360), 30), Position = UDim2.fromOffset(210, 274), AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Color3.fromRGB(12, 14, 24), ZIndex = 3, Parent = card,
			})
			Util.Round(chip)
			Util.Stroke(title.Data.Color1, 1.5, 0.35, chip)
			local t = Util.Label({ Text = title.Data.Text, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 17, Font = Fonts.Black, ZIndex = 4, Parent = chip })
			Util.Gradient({ title.Data.Color1, title.Data.Color2 }, 0, t)
		end

		-- level / XP
		local lv = inset(card, 318, 92)
		sectionTitle(lv, "LEVEL " .. data.Level, 16, 14, Colors.Text)
		Util.Label({
			Text = Format.Commas(data.XP) .. " / " .. Format.Commas(data.XPNeeded) .. " XP", Size = UDim2.fromOffset(200, 18), Position = UDim2.new(1, -16, 0, 14), AnchorPoint = Vector2.new(1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 3, Parent = lv,
		})
		local _, xp = Components.ProgressBar({ Size = UDim2.new(1, -32, 0, 12), Position = UDim2.fromOffset(16, 40), Colors = { Color3.fromRGB(170, 110, 255), Color3.fromRGB(90, 200, 255) }, ZIndex = 3, Parent = lv })
		xp.Set(data.XP / math.max(1, data.XPNeeded))
		Util.Label({
			Text = string.format('Next level reward  <font color="#%s">%s %s</font>', Util.Hex(Colors.Gold), Config.CurrencyIcon, Format.Commas(Config.LevelUpReward(data.Level + 1))),
			RichText = true, Size = UDim2.new(1, -32, 0, 18), Position = UDim2.fromOffset(16, 62), TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = lv,
		})

		-- competitive rank
		local rk = inset(card, 422, 140)
		local rkTint = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rank.Color, BackgroundTransparency = 0.9, ZIndex = 2, Parent = rk })
		Util.Corner(14, rkTint)
		Util.Gradient({ Colors.White, Colors.White }, 0, rkTint, NumberSequence.new(0.2, 1))
		local emblemHolder = New("Frame", { Size = UDim2.fromOffset(112, 112), Position = UDim2.fromOffset(8, 14), BackgroundTransparency = 1, Parent = rk })
		Competitive.Emblem(emblemHolder, 112, data.Rating, 4)
		sectionTitle(rk, "COMPETITIVE RANK", 128, 16)
		Util.Label({ Text = rank.Display, Size = UDim2.fromOffset(220, 30), Position = UDim2.fromOffset(128, 34), TextSize = 25, Font = Fonts.Black, TextColor3 = rank.Color, ZIndex = 3, Parent = rk })
		Util.Label({
			Text = string.format('%s RP   <font color="#%s">Peak %s</font>', Format.Commas(data.Rating), Util.Hex(Colors.TextMuted), Ranks.Get(data.PeakRating).Display),
			RichText = true, Size = UDim2.fromOffset(220, 18), Position = UDim2.fromOffset(128, 66), TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextDim, ZIndex = 3, Parent = rk,
		})
		local _, rpBar = Components.ProgressBar({ Size = UDim2.fromOffset(212, 8), Position = UDim2.fromOffset(128, 94), Colors = { rank.Color, Util.Shade(rank.Color2, 0.2) }, ZIndex = 3, Parent = rk })
		rpBar.Set(rank.Progress)
		Util.Label({
			Text = rank.NextRP and string.format("%d RP to next division", rank.NextRP - data.Rating) or "Top tier reached",
			Size = UDim2.fromOffset(220, 16), Position = UDim2.fromOffset(128, 108), TextSize = 12, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = rk,
		})

		-- balance
		local bal = inset(card, 574, 66)
		iconTile(bal, Config.CurrencyIcon, Colors.Gold, 42, UDim2.fromOffset(12, 12))
		sectionTitle(bal, "CHIP BALANCE", 66, 12)
		Util.Label({ Text = Format.Commas(data.Chips), Size = UDim2.fromOffset(260, 28), Position = UDim2.fromOffset(66, 28), TextSize = 26, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 3, Parent = bal })

		-- Career highlights -----------------------------------------------------------------
		local winRate = st.HandsPlayed > 0 and (st.HandsWon / st.HandsPlayed * 100) or 0
		local net = st.TotalWinnings - st.TotalLosses
		local heroes = {
			{ "🃏", "HANDS PLAYED", Format.Commas(st.HandsPlayed), Colors.Blue, Format.Commas(st.HandsWon) .. " hands won" },
			{ "📈", "WIN RATE", string.format("%.1f%%", winRate), Colors.Cyan, "of hands played" },
			{ "💰", "BIGGEST POT", Format.Short(st.BiggestPot), Colors.Gold, "single hand record" },
			{ net >= 0 and "▲" or "▼", "CASH NET", (net >= 0 and "+" or "") .. Format.Short(net), net >= 0 and Colors.Green or Colors.Red, "lifetime cash games" },
		}
		for i, h in heroes do
			local cell = Components.Panel({ Size = UDim2.fromOffset(258, 116), Position = UDim2.fromOffset(440 + (i - 1) * 274, 0), Color = Colors.Panel, Clip = true, Parent = body })
			local accent = New("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = h[4], BackgroundTransparency = 0.88, BorderSizePixel = 0, Parent = cell })
			Util.Gradient({ Colors.White, Colors.White }, 90, accent, NumberSequence.new(0, 1))
			New("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = h[4], BorderSizePixel = 0, ZIndex = 2, Parent = cell })
			iconTile(cell, h[1], h[4], 44, UDim2.fromOffset(16, 18))
			sectionTitle(cell, h[2], 72, 20)
			Util.Label({ Text = h[3], Size = UDim2.fromOffset(170, 32), Position = UDim2.fromOffset(72, 38), TextSize = 30, Font = Fonts.Black, TextColor3 = h[4], ZIndex = 3, Parent = cell })
			Util.Label({ Text = h[5], Size = UDim2.new(1, -32, 0, 16), Position = UDim2.fromOffset(16, 86), TextSize = 12, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = cell })
		end

		-- Cash games / tournaments breakdown -------------------------------------------------
		local top3Rate = st.TournamentsPlayed > 0 and (st.Top3 / st.TournamentsPlayed * 100) or 0
		local groups = {
			{ "♠", "CASH GAMES", Colors.Green, {
				{ "HANDS WON", Format.Commas(st.HandsWon), Colors.Green },
				{ "SHOWDOWNS", Format.Commas(st.ShowdownsWon), Colors.Text },
				{ "ALL-INS WON", Format.Commas(st.AllInsWon), Colors.Orange },
				{ "BEST HAND", st.BestHandName ~= "" and st.BestHandName or "—", Colors.GoldLight },
			} },
			{ "🏆", "TOURNAMENTS", Colors.Purple, {
				{ "PLAYED", Format.Commas(st.TournamentsPlayed), Colors.Text },
				{ "WINS", Format.Commas(st.TournamentsWon), Colors.Gold },
				{ "TOP 3", Format.Commas(st.Top3), Colors.Purple },
				{ "TOP 3 RATE", string.format("%.0f%%", top3Rate), Colors.Cyan },
			} },
		}
		for gi, g in groups do
			local panel = Components.Panel({ Size = UDim2.fromOffset(532, 168), Position = UDim2.fromOffset(440 + (gi - 1) * 548, 132), Color = Colors.Panel, Parent = body })
			iconTile(panel, g[1], g[3], 30, UDim2.fromOffset(18, 14))
			Util.Label({ Text = g[2], Size = UDim2.fromOffset(300, 30), Position = UDim2.fromOffset(58, 14), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, ZIndex = 3, Parent = panel })
			for si, s in g[4] do
				local box = New("Frame", {
					Size = UDim2.fromOffset(116, 96), Position = UDim2.fromOffset(18 + (si - 1) * 126, 56), BackgroundColor3 = Color3.fromRGB(12, 14, 24),
					BackgroundTransparency = 0.3, ZIndex = 2, Parent = panel,
				})
				Util.Corner(12, box)
				Util.Stroke(Colors.Stroke, 1, 0.6, box)
				Util.Label({ Text = s[1], Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(12, 14), TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = box })
				local long = #s[2] > 6
				Util.Label({
					Text = s[2], Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(12, 36), TextSize = long and 17 or 28, TextWrapped = long,
					TextYAlignment = Enum.TextYAlignment.Top, Font = Fonts.Black, TextColor3 = s[3], ZIndex = 3, Parent = box,
				})
			end
		end

		-- Loadout -----------------------------------------------------------------------------
		local owned = 0
		for _ in data.Owned do
			owned += 1
		end
		local loadout = Components.Panel({ Size = UDim2.fromOffset(1080, 340), Position = UDim2.fromOffset(440, 320), Color = Colors.Panel, Parent = body })
		iconTile(loadout, "🎴", Colors.Gold, 30, UDim2.fromOffset(20, 14))
		Util.Label({ Text = "EQUIPPED LOADOUT", Size = UDim2.fromOffset(260, 30), Position = UDim2.fromOffset(60, 14), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, ZIndex = 3, Parent = loadout })
		-- collection progress in the header
		Util.Label({
			Text = string.format('COLLECTION  <font color="#%s">%d / %d</font>', Util.Hex(Colors.Text), owned, #ShopCatalog.List), RichText = true,
			Size = UDim2.fromOffset(220, 16), Position = UDim2.fromOffset(300, 14), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = loadout,
		})
		local _, colBar = Components.ProgressBar({ Size = UDim2.fromOffset(260, 8), Position = UDim2.fromOffset(300, 34), Colors = { Colors.Gold, Colors.Orange }, ZIndex = 3, Parent = loadout })
		colBar.Set(owned / math.max(1, #ShopCatalog.List))
		Components.Button({
			Text = "CUSTOMIZE", Icon = "🛒", Size = UDim2.fromOffset(200, 44), Position = UDim2.new(1, -20, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = Colors.Purple, TextSize = 16, Depth = 3, Parent = loadout,
			OnClick = function()
				ctx.Router.Go("Shop")
			end,
		})
		local slots = New("Frame", { Size = UDim2.new(1, -40, 0, 264), Position = UDim2.fromOffset(20, 66), BackgroundTransparency = 1, Parent = loadout })
		Util.List(Enum.FillDirection.Horizontal, 12, slots)
		local i = 0
		for _, cat in ShopCatalog.Categories do
			if cat.Equippable then
				i += 1
				local item = ShopCatalog.Get(data.Equipped[cat.Id] or "")
				local rarity = item and ShopCatalog.Rarities[item.Rarity]
				local accent = item and (item.Exclusive and Colors.Robux or rarity.Color) or Colors.Stroke
				local slot = Components.Panel({ Size = UDim2.fromOffset(165, 260), Color = Colors.Panel2, StrokeColor = accent, StrokeTransparency = 0.5, LayoutOrder = i, Parent = slots })
				if item then
					local stage = New("Frame", {
						Size = UDim2.new(1, -12, 0, 150), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = 2, Parent = slot,
					})
					Util.Corner(12, stage)
					Util.Gradient({ Util.Shade(accent, -0.5), Util.Shade(accent, -0.82) }, 90, stage)
					local sg = New("Frame", {
						Size = UDim2.fromOffset(150, 150), Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = accent, BackgroundTransparency = 0.82, ZIndex = 2, Parent = stage,
					})
					Util.Round(sg)
					local pv = Previews.Render(stage, item, Vector2.new(133, 118), 3)
					pv.Position = UDim2.fromOffset(10, 26)
					local tags = New("Frame", { Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, ZIndex = 8, Parent = stage })
					Util.List(Enum.FillDirection.Horizontal, 4, tags)
					tag(tags, item.Exclusive and "💎 EXCLUSIVE" or string.upper(item.Rarity), accent, item.Exclusive and Colors.White or nil, 1)
					Util.Label({ Text = string.upper(cat.Name), Size = UDim2.new(1, -20, 0, 14), Position = UDim2.fromOffset(12, 166), TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = slot })
					Util.Label({ Text = item.Name, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(12, 182), TextSize = 16, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = slot })
					-- collection progress for the category
					local have, total = 0, #ShopCatalog.ByCategory[cat.Id]
					for _, it in ShopCatalog.ByCategory[cat.Id] do
						if data.Owned[it.Id] then
							have += 1
						end
					end
					Util.Label({ Text = "Owned", Size = UDim2.fromOffset(80, 14), Position = UDim2.new(0, 12, 1, -40), TextSize = 11, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = slot })
					Util.Label({
						Text = have .. "/" .. total, Size = UDim2.fromOffset(80, 14), Position = UDim2.new(1, -12, 1, -40), AnchorPoint = Vector2.new(1, 0),
						TextXAlignment = Enum.TextXAlignment.Right, TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.Text, ZIndex = 3, Parent = slot,
					})
					local _, bar = Components.ProgressBar({ Size = UDim2.new(1, -24, 0, 6), Position = UDim2.new(0, 12, 1, -20), Colors = { accent, Util.Shade(accent, 0.3) }, ZIndex = 3, Parent = slot })
					bar.Set(have / math.max(1, total))
				end
			end
		end
	end

	local alive = false
	State.DataChanged:Connect(function(data)
		if alive then
			render(data)
		end
	end)
	function screen.OnShow()
		alive = true
		render(State.Data)
	end
	function screen.OnHide()
		alive = false
	end
	return screen
end

return Profile
