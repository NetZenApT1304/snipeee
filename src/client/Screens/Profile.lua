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

	local function render(data)
		Util.Clear(body)
		if not data then
			return
		end
		-- Player card ------------------------------------------------------------------------
		local card = Components.Panel({ Size = UDim2.fromOffset(420, 660), Color = Colors.Panel, Parent = body })
		local banner = New("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = Color3.new(1, 1, 1), Parent = card })
		Util.Corner(16, banner)
		local rank = Ranks.Get(data.Rating)
		Util.Gradient({ rank.Color, rank.Color2, Colors.Panel }, 90, banner)
		AvatarView.new(card, 150, {
			UserId = player.UserId,
			Name = player.DisplayName,
			Frame = data.Equipped.Frame,
			Position = UDim2.fromOffset(210, 70),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 5,
		})
		Util.Label({ Text = player.DisplayName, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 232), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 32, Font = Fonts.Black, Parent = card })
		Util.Label({ Text = "@" .. player.Name, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 270), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, Parent = card })
		local title = ShopCatalog.Get(data.Equipped.Title)
		if title then
			local t = Util.Label({ Text = title.Data.Text, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 294), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = Fonts.Black, Parent = card })
			Util.Gradient({ title.Data.Color1, title.Data.Color2 }, 0, t)
		end
		-- level
		Util.Label({ Text = "LEVEL " .. data.Level, Size = UDim2.fromOffset(200, 24), Position = UDim2.fromOffset(40, 344), TextSize = 18, Font = Fonts.Black, Parent = card })
		Util.Label({
			Text = Format.Commas(data.XP) .. " / " .. Format.Commas(data.XPNeeded) .. " XP", Size = UDim2.fromOffset(200, 24), Position = UDim2.fromOffset(380, 344), AnchorPoint = Vector2.new(1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = card,
		})
		local _, xp = Components.ProgressBar({ Size = UDim2.fromOffset(340, 12), Position = UDim2.fromOffset(40, 374), Colors = { Color3.fromRGB(170, 110, 255), Color3.fromRGB(90, 200, 255) }, Parent = card })
		xp.Set(data.XP / math.max(1, data.XPNeeded))
		Util.Label({
			Text = "Next level reward: " .. Config.CurrencyIcon .. " " .. Format.Commas(Config.LevelUpReward(data.Level + 1)), Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 394),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, Parent = card,
		})
		-- rank
		local emblemHolder = New("Frame", { Size = UDim2.fromOffset(130, 130), Position = UDim2.fromOffset(40, 440), BackgroundTransparency = 1, Parent = card })
		Competitive.Emblem(emblemHolder, 130, data.Rating, 3)
		Util.Label({ Text = rank.Display, Size = UDim2.fromOffset(200, 34), Position = UDim2.fromOffset(186, 466), TextSize = 26, Font = Fonts.Black, TextColor3 = rank.Color, Parent = card })
		Util.Label({ Text = Format.Commas(data.Rating) .. " RP", Size = UDim2.fromOffset(200, 22), Position = UDim2.fromOffset(186, 500), TextSize = 17, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = card })
		Util.Label({ Text = "Peak: " .. Ranks.Get(data.PeakRating).Display, Size = UDim2.fromOffset(200, 20), Position = UDim2.fromOffset(186, 524), TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, Parent = card })
		Util.Label({
			Text = Config.CurrencyIcon .. " " .. Format.Commas(data.Chips), Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 596),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = 30, Font = Fonts.Black, TextColor3 = Colors.Gold, Parent = card,
		})

		-- Stats grid -------------------------------------------------------------------------
		local st = data.Stats
		local winRate = st.HandsPlayed > 0 and (st.HandsWon / st.HandsPlayed * 100) or 0
		local net = st.TotalWinnings - st.TotalLosses
		local stats = {
			{ "HANDS PLAYED", Format.Commas(st.HandsPlayed), Colors.Text },
			{ "HANDS WON", Format.Commas(st.HandsWon), Colors.Green },
			{ "WIN RATE", string.format("%.1f%%", winRate), Colors.Cyan },
			{ "SHOWDOWNS WON", Format.Commas(st.ShowdownsWon), Colors.Text },
			{ "BIGGEST POT", Format.Short(st.BiggestPot), Colors.Gold },
			{ "CASH NET", (net >= 0 and "+" or "") .. Format.Short(net), net >= 0 and Colors.Green or Colors.Red },
			{ "ALL-INS WON", Format.Commas(st.AllInsWon), Colors.Orange },
			{ "TOURNAMENTS", Format.Commas(st.TournamentsPlayed), Colors.Text },
			{ "TOURNEY WINS", Format.Commas(st.TournamentsWon), Colors.Gold },
			{ "TOP 3 FINISHES", Format.Commas(st.Top3), Colors.Purple },
			{ "ITEMS OWNED", "", Colors.Text },
			{ "BEST HAND", st.BestHandName ~= "" and st.BestHandName or "—", Colors.GoldLight },
		}
		local owned = 0
		for _ in data.Owned do
			owned += 1
		end
		stats[11][2] = owned .. " / " .. #ShopCatalog.List
		local grid = New("Frame", { Size = UDim2.fromOffset(1080, 300), Position = UDim2.fromOffset(440, 0), BackgroundTransparency = 1, Parent = body })
		New("UIGridLayout", { CellSize = UDim2.fromOffset(258, 90), CellPadding = UDim2.fromOffset(16, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for i, s in stats do
			local cell = Components.Panel({ Color = Colors.Panel, LayoutOrder = i, Parent = grid })
			Util.Label({ Text = s[1], Size = UDim2.new(1, -30, 0, 18), Position = UDim2.fromOffset(16, 14), TextSize = 13, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = cell })
			Util.Label({ Text = s[2], Size = UDim2.new(1, -30, 0, 40), Position = UDim2.fromOffset(16, 36), TextSize = i == 12 and 18 or 30, TextWrapped = i == 12, Font = Fonts.Black, TextColor3 = s[3], Parent = cell })
		end

		-- Loadout -----------------------------------------------------------------------------
		local loadout = Components.Panel({ Size = UDim2.fromOffset(1080, 340), Position = UDim2.fromOffset(440, 320), Color = Colors.Panel, Parent = body })
		Util.Label({ Text = "EQUIPPED LOADOUT", Size = UDim2.fromOffset(400, 24), Position = UDim2.fromOffset(24, 16), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = loadout })
		Components.Button({
			Text = "CUSTOMIZE", Icon = "🛒", Size = UDim2.fromOffset(200, 44), Position = UDim2.new(1, -20, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = Colors.Purple, TextSize = 16, Depth = 3, Parent = loadout,
			OnClick = function()
				ctx.Router.Go("Shop")
			end,
		})
		local slots = New("Frame", { Size = UDim2.new(1, -40, 0, 270), Position = UDim2.fromOffset(20, 64), BackgroundTransparency = 1, Parent = loadout })
		Util.List(Enum.FillDirection.Horizontal, 12, slots)
		local i = 0
		for _, cat in ShopCatalog.Categories do
			if cat.Equippable then
				i += 1
				local item = ShopCatalog.Get(data.Equipped[cat.Id] or "")
				local slot = Components.Panel({ Size = UDim2.fromOffset(165, 256), Color = Colors.Panel2, LayoutOrder = i, Parent = slots })
				if item then
					local rarity = ShopCatalog.Rarities[item.Rarity]
					local pv = Previews.Render(slot, item, Vector2.new(145, 150), 3)
					pv.Position = UDim2.fromOffset(10, 10)
					Util.Label({ Text = string.upper(cat.Name), Size = UDim2.new(1, -16, 0, 16), Position = UDim2.fromOffset(10, 170), TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = slot })
					Util.Label({ Text = item.Name, Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(10, 188), TextSize = 16, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, Parent = slot })
					Util.Label({ Text = item.Rarity, Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(10, 212), TextSize = 13, Font = Fonts.Bold, TextColor3 = rarity.Color, Parent = slot })
					-- collection progress for the category
					local have, total = 0, #ShopCatalog.ByCategory[cat.Id]
					for _, it in ShopCatalog.ByCategory[cat.Id] do
						if data.Owned[it.Id] then
							have += 1
						end
					end
					local _, bar = Components.ProgressBar({ Size = UDim2.new(1, -20, 0, 6), Position = UDim2.new(0, 10, 1, -14), Parent = slot })
					bar.Set(have / total)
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
