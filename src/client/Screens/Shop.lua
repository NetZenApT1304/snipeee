--[[
	Shop
	Cosmetic store.
		- Featured: 4 daily items at 30% off with a refresh countdown
		- Exclusives: Robux-only card backs and felts
		- One tab per cosmetic category, with rarity-coloured item cards
	Clicking an item opens a detail view with a big preview, buy-confirm and equip.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local ShopCatalog = require(Shared.ShopCatalog)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local Effects = require(UI.Effects)
local Sound = require(UI.Sound)

local ScreenBase = require(script.Parent.ScreenBase)
local Previews = require(script.Parent.Previews)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Shop = {}

local ROBUX = "R$"

function Shop.new(ctx)
	local screen = ScreenBase.new(ctx, "Shop")
	local frame = screen.Frame
	local State = ctx.State
	screen.AddHeader("SHOP", "Show off at the table. Every item is cosmetic only.")

	local content = New("Frame", {
		Name = "Content",
		Size = UDim2.fromOffset(1240, 664),
		Position = UDim2.fromOffset(320, 196),
		BackgroundTransparency = 1,
		Parent = frame,
	})

	local currentTab = "Featured"
	local CATEGORY_NAMES_DETAIL = {}
	for _, c in ShopCatalog.Categories do
		CATEGORY_NAMES_DETAIL[c.Id] = c.Name
	end
	local renderTab

	local function featuredList()
		return State.Data and State.Data.Featured or {}
	end

	local function priceText(item)
		if item.Exclusive then
			return ROBUX .. " " .. item.RobuxPrice
		end
		local featured = featuredList()
		local price = ShopCatalog.GetPrice(item.Id, featured)
		return Config.CurrencyIcon .. " " .. Format.Commas(price), price
	end

	-- state: "equipped" | "owned" | "equip" | "buy" | "robux"
	local function itemState(item)
		local data = State.Data
		if data and data.Owned[item.Id] then
			local cat
			for _, c in ShopCatalog.Categories do
				if c.Id == item.Category then
					cat = c
				end
			end
			if not cat.Equippable then
				return "owned"
			end
			if data.Equipped[item.Category] == item.Id then
				return "equipped"
			end
			return "equip"
		end
		return item.Exclusive and "robux" or "buy"
	end

	local function doBuy(item)
		local res = State.Invoke("BuyItem", item.Id)
		if res and res.Ok then
			if res.Prompted then
				return true
			end
			Sound.Play("Purchase")
			ctx.Toast.Show("Purchased " .. item.Name .. "!", "purchase")
			Effects.Burst(ctx.Layers.Effects, Vector2.new(800, 450), "effect_stars", 0.8)
			return true
		end
		ctx.Toast.Show(res and res.Error or "Purchase failed.", "error")
		return false
	end

	local function doEquip(item)
		local res = State.Invoke("EquipItem", item.Id)
		if res and res.Ok then
			ctx.Toast.Show(item.Name .. " equipped.", "success")
		else
			ctx.Toast.Show(res and res.Error or "Could not equip.", "error")
		end
	end

	-- Detail modal -----------------------------------------------------------------------
	local BLURBS = {
		CardBack = "The back of every card you're dealt. Everyone at the table sees it.",
		Felt = "Your table colour. Applies to every table you sit at.",
		ChipSet = "The chips you bet with. Stacks and pots use your set.",
		Frame = "A ring around your avatar at the table and on the leaderboard.",
		Title = "A tag shown under your name at the table.",
		Emote = "Quick reactions you can pop at the table. Own them all - no equipping needed.",
		WinEffect = "Celebration effect that plays when you scoop a pot.",
	}
	local TAB_ICONS = { CardBack = "🃏", Felt = "🟩", ChipSet = "🔴", Frame = "🖼️", Title = "🏷️", Emote = "😄", WinEffect = "✨" }
	local openDetail
	function openDetail(item)
		local rarity = ShopCatalog.Rarities[item.Rarity]
		local accent = item.Exclusive and Colors.Robux or rarity.Color
		local modal = Components.Modal(ctx.Layers.Overlay, { Size = Vector2.new(980, 520), Accent = accent })
		local body = modal.Body

		-- Showcase stage ---------------------------------------------------------------------
		local stage = New("Frame", { Size = UDim2.fromOffset(420, 480), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = 210, Parent = body })
		Util.Corner(18, stage)
		Util.Gradient({ Util.Shade(accent, -0.4), Util.Shade(accent, -0.86) }, 90, stage)
		Util.Stroke(accent, 2, 0.35, stage)
		for i = 0, 5 do
			local ray = New("Frame", {
				Size = UDim2.fromOffset(26, 640), Position = UDim2.fromOffset(210, 250), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = i * 30,
				BackgroundColor3 = accent, BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 210, Parent = stage,
			})
			Util.Gradient({ Colors.White, Colors.White }, 90, ray, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }))
		end
		for _, size in { 380, 290, 200 } do
			local g = New("Frame", {
				Size = UDim2.fromOffset(size, size), Position = UDim2.fromOffset(210, 250), AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = accent, BackgroundTransparency = 0.9, ZIndex = 210, Parent = stage,
			})
			Util.Round(g)
		end
		local floor = New("Frame", {
			Size = UDim2.new(1, 0, 0, 150), Position = UDim2.new(0, 0, 1, -150), BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 210, Parent = stage,
		})
		Util.Gradient({ Color3.new(0, 0, 0), Color3.new(0, 0, 0) }, 90, floor, NumberSequence.new(1, 0.2))
		local pv = Previews.Render(stage, item, Vector2.new(340, 320), 211)
		pv.Position = UDim2.fromOffset(40, 84)
		-- rarity stars at the top of the stage
		local stars = ""
		for i = 1, 5 do
			stars ..= (i <= rarity.Order) and "★" or "☆"
		end
		local starLabel = Util.Label({
			Text = stars, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 22), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 24, Font = Fonts.Black, TextColor3 = rarity.Color, ZIndex = 214, Parent = stage,
		})
		New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.5, Parent = starLabel })
		Util.Label({
			Text = string.upper(item.Rarity), Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 52), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 13, Font = Fonts.Black, TextColor3 = Util.Shade(rarity.Color, 0.35), ZIndex = 214, Parent = stage,
		})

		-- browse the rest of the category without closing
		local siblings = ShopCatalog.ByCategory[item.Category] or { item }
		local index = table.find(siblings, item) or 1
		if #siblings > 1 then
			for _, dir in { -1, 1 } do
				Components.IconButton({
					Icon = dir < 0 and "‹" or "›", Size = UDim2.fromOffset(44, 44), Position = UDim2.new(dir < 0 and 0 or 1, dir < 0 and 12 or -12, 0, 230),
					AnchorPoint = Vector2.new(dir < 0 and 0 or 1, 0), Color = Color3.fromRGB(14, 16, 26), TextSize = 30, Corner = 22, ZIndex = 215, Parent = stage,
					OnClick = function()
						local nextItem = siblings[(index - 1 + dir) % #siblings + 1]
						modal.Close()
						task.wait(0.12)
						openDetail(nextItem)
					end,
				})
			end
			local counter = Util.Label({
				Text = index .. " / " .. #siblings, Size = UDim2.fromOffset(80, 26), Position = UDim2.new(0.5, 0, 1, -16), AnchorPoint = Vector2.new(0.5, 1),
				BackgroundTransparency = 0.4, BackgroundColor3 = Color3.new(0, 0, 0), TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 13, Font = Fonts.Black, TextColor3 = Colors.TextDim, ZIndex = 215, Parent = stage,
			})
			Util.Round(counter)
		end

		-- Info column ------------------------------------------------------------------------
		local right = New("Frame", { Size = UDim2.new(1, -450, 1, 0), Position = UDim2.fromOffset(450, 0), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
		local chipRow = New("Frame", { Size = UDim2.new(1, -60, 0, 28), BackgroundTransparency = 1, ZIndex = 210, Parent = right })
		Util.List(Enum.FillDirection.Horizontal, 8, chipRow)
		local function chip(text, color, order)
			local l = Util.Label({
				Text = text, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 0, BackgroundColor3 = Util.Shade(color, -0.6), TextColor3 = color,
				TextSize = 13, Font = Fonts.Black, LayoutOrder = order, ZIndex = 211, Parent = chipRow,
			})
			Util.Round(l)
			Util.Stroke(color, 1.5, 0.2, l)
			New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = l })
		end
		chip(string.upper(item.Rarity), rarity.Color, 1)
		chip((TAB_ICONS[item.Category] or "") .. " " .. string.upper(CATEGORY_NAMES_DETAIL[item.Category] or item.Category), Colors.TextDim, 2)
		if item.Exclusive then
			chip("💎 EXCLUSIVE", Colors.Robux, 3)
		end
		Util.Label({ Text = item.Name, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 42), TextSize = 42, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 210, Parent = right })
		Util.Label({
			Text = item.Description, Size = UDim2.new(1, 0, 0, 48), Position = UDim2.fromOffset(0, 96),
			TextSize = 18, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Font = Fonts.Medium,
			TextColor3 = Colors.TextDim, ZIndex = 210, Parent = right,
		})
		-- where it shows up
		local where = New("Frame", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 150), BackgroundColor3 = Color3.fromRGB(12, 14, 24), BackgroundTransparency = 0.3, ZIndex = 210, Parent = right })
		Util.Corner(10, where)
		Util.Label({ Text = "👁", Size = UDim2.fromOffset(40, 40), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, ZIndex = 211, Parent = where })
		Util.Label({
			Text = BLURBS[item.Category] or "", Size = UDim2.new(1, -52, 1, 0), Position = UDim2.fromOffset(40, 0), TextSize = 13, Font = Fonts.Bold,
			TextColor3 = Colors.TextMuted, TextWrapped = true, ZIndex = 211, Parent = where,
		})

		-- Price panel ------------------------------------------------------------------------
		local priceLabel, price = priceText(item)
		local st = itemState(item)
		local owned = st == "equipped" or st == "equip" or st == "owned"
		local featured = table.find(featuredList(), item.Id) ~= nil
		local have = State.Data and State.Data.Chips or 0
		local pricePanel = New("Frame", {
			Size = UDim2.new(1, 0, 0, 128), Position = UDim2.fromOffset(0, 206), BackgroundColor3 = Color3.fromRGB(12, 14, 24), BackgroundTransparency = 0.15, ZIndex = 210, Parent = right,
		})
		Util.Corner(14, pricePanel)
		Util.Stroke(owned and Colors.Green or accent, 1.5, 0.45, pricePanel)
		local function small(text, x, y, color, align)
			return Util.Label({
				Text = text, RichText = true, Size = UDim2.fromOffset(240, 16), Position = UDim2.new(align and 1 or 0, x, 0, y), AnchorPoint = Vector2.new(align and 1 or 0, 0),
				TextXAlignment = align or Enum.TextXAlignment.Left, TextSize = 12, Font = Fonts.Black, TextColor3 = color or Colors.TextMuted, ZIndex = 211, Parent = pricePanel,
			})
		end
		if owned then
			small("IN YOUR COLLECTION", 18, 18)
			Util.Label({ Text = "✔ " .. (st == "equipped" and "Equipped" or "Owned"), Size = UDim2.fromOffset(300, 44), Position = UDim2.fromOffset(16, 38), TextSize = 36, Font = Fonts.Black, TextColor3 = Colors.Green, ZIndex = 211, Parent = pricePanel })
			small(st == "equipped" and "In use right now. Pick another item to swap it out." or (st == "owned" and "Always available to use at the table." or "Equip it any time. Switching is free."),
				18, 92, Colors.TextMuted).Size = UDim2.new(1, -36, 0, 16)
		elseif item.Exclusive then
			small("ROBUX EXCLUSIVE", 18, 18, Colors.Robux)
			Util.Label({ Text = priceLabel, Size = UDim2.fromOffset(300, 44), Position = UDim2.fromOffset(16, 38), TextSize = 40, Font = Fonts.Black, TextColor3 = Colors.Robux, ZIndex = 211, Parent = pricePanel })
			small("Cosmetic only  •  never gives chips  •  never rotates out", 18, 92, Colors.TextMuted).Size = UDim2.new(1, -36, 0, 16)
		else
			small(featured and "🔥 FEATURED DEAL" or "PRICE", 18, 18, featured and Colors.Orange or nil)
			Util.Label({ Text = priceLabel, Size = UDim2.fromOffset(300, 44), Position = UDim2.fromOffset(16, 38), TextSize = 40, Font = Fonts.Black, TextColor3 = Colors.Gold, ZIndex = 211, Parent = pricePanel })
			if featured then
				small(string.format("<s>%s %s</s>   SAVE %s", Config.CurrencyIcon, Format.Commas(item.Price), Format.Commas(item.Price - (price or item.Price))), 18, 84, Colors.TextMuted)
			end
			-- affordability on the right
			local afford = have >= (price or 0)
			small("YOUR CHIPS", -18, 18, nil, Enum.TextXAlignment.Right)
			Util.Label({
				Text = Config.CurrencyIcon .. " " .. Format.Commas(have), Size = UDim2.fromOffset(200, 24), Position = UDim2.new(1, -18, 0, 36), AnchorPoint = Vector2.new(1, 0),
				TextXAlignment = Enum.TextXAlignment.Right, TextSize = 20, Font = Fonts.Black, TextColor3 = afford and Colors.Text or Colors.Red, ZIndex = 211, Parent = pricePanel,
			})
			small(afford and string.format("%s %s left after", Config.CurrencyIcon, Format.Commas(have - (price or 0))) or string.format("Need %s more", Format.Commas((price or 0) - have)),
				-18, 64, afford and Colors.TextDim or Colors.Red, Enum.TextXAlignment.Right)
			local _, bar = Components.ProgressBar({
				Size = UDim2.new(1, -36, 0, 8), Position = UDim2.new(0, 18, 1, -20), Colors = afford and { Colors.Green, Colors.Cyan } or { Colors.Orange, Colors.Red },
				ZIndex = 211, Parent = pricePanel,
			})
			bar.Set(math.clamp(have / math.max(1, price or 1), 0, 1))
		end

		-- collection progress for this category
		local list = ShopCatalog.ByCategory[item.Category] or {}
		local got = 0
		for _, it in list do
			if State.Data and State.Data.Owned[it.Id] then
				got += 1
			end
		end
		Util.Label({
			Text = string.format('%s collected  <font color="#%s">%d / %d</font>', CATEGORY_NAMES_DETAIL[item.Category] or "Items", Util.Hex(Colors.Text), got, #list),
			RichText = true, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 348), TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 210, Parent = right,
		})
		local _, colBar = Components.ProgressBar({ Size = UDim2.new(1, 0, 0, 6), Position = UDim2.fromOffset(0, 372), Colors = { accent, Util.Shade(accent, 0.3) }, ZIndex = 210, Parent = right })
		colBar.Set(got / math.max(1, #list))

		-- Action -----------------------------------------------------------------------------
		local confirming = false
		local action
		action = Components.Button({
			Text = "",
			Size = UDim2.new(1, 0, 0, 70),
			Position = UDim2.new(0, 0, 1, -74),
			TextSize = 24,
			ZIndex = 212,
			Parent = right,
			OnClick = function()
				st = itemState(item)
				if st == "equip" then
					doEquip(item)
					modal.Close()
				elseif st == "buy" then
					if not confirming then
						confirming = true
						action.SetText("CONFIRM  " .. priceLabel)
						action.SetColor(Colors.Orange)
						return
					end
					if doBuy(item) then
						modal.Close()
						-- offer to equip right away
						task.wait(0.25)
						openDetail(item)
					end
				elseif st == "robux" then
					doBuy(item)
				end
			end,
		})
		local note = Util.Label({
			Text = "", Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -98), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 210, Parent = right,
		})
		if st == "equipped" then
			action.SetText("✔ EQUIPPED")
			action.SetColor(Colors.GreenDark)
			action.SetEnabled(false)
		elseif st == "owned" then
			action.SetText("✔ OWNED  •  USE AT THE TABLE")
			action.SetColor(Colors.GreenDark)
			action.SetEnabled(false)
		elseif st == "equip" then
			action.SetText("EQUIP")
			action.SetColor(Colors.Green)
		elseif st == "robux" then
			action.SetText("BUY FOR " .. priceLabel)
			action.SetColor(Colors.Robux)
			if item.ProductId == 0 then
				action.SetText(priceLabel .. "  •  COMING SOON")
				action.SetEnabled(false)
				note.Text = "This exclusive isn't on sale yet."
			end
		else
			action.SetText("BUY  " .. priceLabel)
			local affordable = have >= (price or 0)
			action.SetColor(affordable and Colors.Gold or Colors.Panel3)
			note.Text = affordable and "You'll be asked to confirm." or "Play some hands or claim your daily reward to earn chips."
			note.TextColor3 = affordable and Colors.TextMuted or Colors.Orange
		end
	end

	-- Item card ----------------------------------------------------------------------------
	local CATEGORY_NAMES = {}
	for _, c in ShopCatalog.Categories do
		CATEGORY_NAMES[c.Id] = c.Name:gsub("s$", "")
	end

	-- small rounded tag ("EPIC", "-30%", "EXCLUSIVE")
	local function tag(parent, text, bg, fg, order, size)
		local l = Util.Label({
			Text = text, Size = UDim2.fromOffset(0, size or 22), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 0, BackgroundColor3 = bg, TextColor3 = fg or Color3.fromRGB(16, 16, 24),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = (size or 22) <= 22 and 11 or 14, Font = Fonts.Black,
			LayoutOrder = order or 0, ZIndex = 8, Parent = parent,
		})
		Util.Round(l)
		New("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), Parent = l })
		return l
	end

	local function itemCard(parent, item, order, big)
		local rarity = ShopCatalog.Rarities[item.Rarity]
		local accent = item.Exclusive and Colors.Robux or rarity.Color
		local w, h = big and 290 or 228, big and 420 or 300
		local st = itemState(item)
		local featured = table.find(featuredList(), item.Id) ~= nil
		local card = New("TextButton", {
			Name = item.Id,
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = Color3.fromRGB(20, 23, 37),
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = order,
			Parent = parent,
		})
		Util.Corner(18, card)
		Util.Gradient({ Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 205, 220) }, 90, card)
		local stroke = Util.Stroke(accent, 2, st == "equipped" and 0.1 or 0.6, card)
		local scale = New("UIScale", { Parent = card })

		-- preview stage: tinted by rarity, with a soft glow behind the item
		local stageH = big and 236 or 168
		local stage = New("Frame", {
			Name = "Stage", Size = UDim2.new(1, -16, 0, stageH), Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = 2, Parent = card,
		})
		Util.Corner(13, stage)
		Util.Gradient({ Util.Shade(accent, -0.5), Util.Shade(accent, -0.82) }, 90, stage)
		local glow = New("Frame", {
			Size = UDim2.fromOffset(stageH * 1.1, stageH * 1.1), Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = accent, BackgroundTransparency = 0.82, ZIndex = 2, Parent = stage,
		})
		Util.Round(glow)
		-- floor line under the item
		local floor = New("Frame", {
			Size = UDim2.new(1, 0, 0.32, 0), Position = UDim2.fromScale(0, 0.68), BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 2, Parent = stage,
		})
		Util.Gradient({ Color3.new(0, 0, 0), Color3.new(0, 0, 0) }, 90, floor, NumberSequence.new(1, 0.4))
		local pvSize = Vector2.new(w - 40, stageH - 34)
		local pv = Previews.Render(stage, item, pvSize, 3)
		local restPos = UDim2.fromOffset(12, 24)
		pv.Position = restPos

		-- tags along the top of the stage
		local tags = New("Frame", { Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, ZIndex = 8, Parent = stage })
		Util.List(Enum.FillDirection.Horizontal, 5, tags)
		tag(tags, string.upper(item.Rarity), rarity.Color, nil, 1)
		if item.Exclusive then
			tag(tags, "💎 EXCLUSIVE", Colors.Robux, Colors.White, 2)
		end
		if st == "equipped" or st == "equip" or st == "owned" then
			local check = Util.Label({
				Text = "✔", Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -8, 0, 6), AnchorPoint = Vector2.new(1, 0),
				BackgroundTransparency = 0, BackgroundColor3 = Colors.Green, TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 14, Font = Fonts.Black, ZIndex = 9, Parent = stage,
			})
			Util.Round(check)
			Util.Stroke(Color3.new(1, 1, 1), 2, 0.2, check)
		elseif featured then
			local off = tag(stage, "-30%", Colors.Red, Colors.White, 0, big and 30 or 24)
			off.AnchorPoint = Vector2.new(1, 0)
			off.Position = UDim2.new(1, -8, 0, 6)
			off.ZIndex = 9
			Util.Stroke(Color3.new(1, 1, 1), 2, 0.25, off)
		end

		-- text block
		local y = stageH + 18
		Util.Label({
			Text = item.Name, Size = UDim2.new(1, -28, 0, big and 28 or 24), Position = UDim2.fromOffset(14, y),
			TextSize = big and 23 or 19, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = card,
		})
		Util.Label({
			Text = CATEGORY_NAMES[item.Category] or "", Size = UDim2.new(1, -28, 0, 16), Position = UDim2.fromOffset(14, y + (big and 30 or 25)),
			TextSize = 13, Font = Fonts.Bold, TextColor3 = Util.Shade(accent, 0.15), ZIndex = 3, Parent = card,
		})
		if big then
			Util.Label({
				Text = item.Description or "", Size = UDim2.new(1, -28, 0, 40), Position = UDim2.fromOffset(14, y + 52),
				TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextDim, TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3, Parent = card,
			})
		end

		-- action pill
		local label, price = priceText(item)
		local btnText, btnColor, textColor = label, Colors.Gold, Color3.fromRGB(45, 28, 0)
		if st == "equipped" then
			btnText, btnColor, textColor = "✔ EQUIPPED", Colors.GreenDark, Color3.fromRGB(200, 255, 220)
		elseif st == "equip" then
			btnText, btnColor, textColor = "EQUIP", Colors.Green, Colors.White
		elseif st == "owned" then
			btnText, btnColor, textColor = "✔ OWNED", Colors.GreenDark, Color3.fromRGB(200, 255, 220)
		elseif st == "robux" then
			btnText, btnColor, textColor = label, Colors.Robux, Colors.White
		elseif State.Data and State.Data.Chips < (price or 0) then
			btnColor, textColor = Colors.Panel3, Color3.fromRGB(255, 140, 140)
			btnText = "🔒 " .. label
		end
		local pill = Util.Label({
			Text = btnText, Size = UDim2.new(1, -28, 0, 40), Position = UDim2.new(0, 14, 1, -54),
			BackgroundTransparency = 0, BackgroundColor3 = btnColor, TextColor3 = textColor, TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 17, Font = Fonts.Black, ZIndex = 3, Parent = card,
		})
		Util.Corner(10, pill)
		Util.Gradient({ Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205) }, 90, pill)
		if featured and st == "buy" and big then
			Util.Label({
				Text = string.format('<s>%s %s</s>   <font color="#4CD787">SAVE %s</font>', Config.CurrencyIcon, Format.Commas(item.Price), Format.Commas(item.Price - (price or item.Price))),
				RichText = true, Size = UDim2.new(1, -28, 0, 18), Position = UDim2.new(0, 14, 1, -78),
				TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, ZIndex = 3, Parent = card,
			})
		end

		card.MouseEnter:Connect(function()
			Tween(scale, 0.15, { Scale = 1.035 }, Enum.EasingStyle.Back)
			Tween(stroke, 0.15, { Transparency = 0 })
			Tween(glow, 0.25, { BackgroundTransparency = 0.68 })
			Tween(pv, 0.25, { Position = UDim2.fromOffset(12, 16) }, Enum.EasingStyle.Back)
		end)
		card.MouseLeave:Connect(function()
			Tween(scale, 0.15, { Scale = 1 })
			Tween(stroke, 0.15, { Transparency = st == "equipped" and 0.1 or 0.6 })
			Tween(glow, 0.25, { BackgroundTransparency = 0.82 })
			Tween(pv, 0.25, { Position = restPos })
		end)
		card.Activated:Connect(function()
			Sound.Play("Click")
			openDetail(item)
		end)
		return card
	end

	local function ownedCount(items)
		local owned = 0
		for _, item in items do
			if State.Owns(item.Id) then
				owned += 1
			end
		end
		return owned
	end

	-- page header: big title, subtitle and an optional right-hand widget
	local function pageHeader(title, subtitle, titleColor)
		local top = New("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, Parent = content })
		Util.Label({ Text = title, Size = UDim2.new(1, -360, 0, 36), TextSize = 28, Font = Fonts.Black, TextColor3 = titleColor or Colors.Text, Parent = top })
		Util.Label({
			Text = subtitle, Size = UDim2.new(1, -360, 0, 20), Position = UDim2.fromOffset(0, 38),
			TextSize = 15, Font = Fonts.Medium, TextColor3 = Colors.TextDim, Parent = top,
		})
		return top
	end

	-- "3 / 8 owned" pill with a progress bar, used on category pages
	local function progressPill(parent, owned, total, color)
		local box = New("Frame", {
			Size = UDim2.fromOffset(240, 46), Position = UDim2.new(1, -6, 0, 6), AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Colors.Panel, BackgroundTransparency = 0.1, Parent = parent,
		})
		Util.Corner(12, box)
		Util.Stroke(Colors.Stroke, 1.5, 0.4, box)
		Util.Label({ Text = "OWNED", Size = UDim2.fromOffset(100, 18), Position = UDim2.fromOffset(14, 6), TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = box })
		Util.Label({
			Text = string.format("%d / %d", owned, total), Size = UDim2.fromOffset(100, 18), Position = UDim2.new(1, -14, 0, 6), AnchorPoint = Vector2.new(1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, Font = Fonts.Black, Parent = box,
		})
		local back = New("Frame", { Size = UDim2.new(1, -28, 0, 8), Position = UDim2.fromOffset(14, 28), BackgroundColor3 = Color3.fromRGB(8, 10, 16), Parent = box })
		Util.Round(back)
		local fill = New("Frame", { Size = UDim2.fromScale(total > 0 and owned / total or 0, 1), BackgroundColor3 = color or Colors.Gold, Parent = back })
		Util.Round(fill)
		return box
	end

	local function grid(items, top)
		local scroll = New("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, -top),
			Position = UDim2.fromOffset(0, top),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = Colors.Stroke,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Parent = content,
		})
		New("UIGridLayout", { CellSize = UDim2.fromOffset(228, 300), CellPadding = UDim2.fromOffset(18, 18), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		New("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 6), PaddingBottom = UDim.new(0, 16), Parent = scroll })
		for i, item in items do
			itemCard(scroll, item, i)
		end
		return scroll
	end

	local featuredTimer
	local function renderFeatured()
		local top = pageHeader("🔥 TODAY'S FEATURED DEALS", "Four hand-picked items at 30% off. A new selection every day.")
		local timerBox = New("Frame", {
			Size = UDim2.fromOffset(250, 46), Position = UDim2.new(1, -6, 0, 6), AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Colors.Panel, BackgroundTransparency = 0.1, Parent = top,
		})
		Util.Corner(12, timerBox)
		Util.Stroke(Colors.Orange, 1.5, 0.45, timerBox)
		Util.Label({ Text = "NEW DEALS IN", Size = UDim2.fromOffset(120, 46), Position = UDim2.fromOffset(16, 0), TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = timerBox })
		featuredTimer = Util.Label({
			Text = "", Size = UDim2.fromOffset(110, 46), Position = UDim2.new(1, -16, 0, 0), AnchorPoint = Vector2.new(1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 20, Font = Fonts.Black, TextColor3 = Colors.Orange, Parent = timerBox,
		})
		local row = New("Frame", { Size = UDim2.new(1, 0, 0, 430), Position = UDim2.fromOffset(0, 78), BackgroundTransparency = 1, Parent = content })
		Util.List(Enum.FillDirection.Horizontal, 20, row, Enum.HorizontalAlignment.Center)
		for i, id in featuredList() do
			local item = ShopCatalog.Get(id)
			if item then
				itemCard(row, item, i, true)
			end
		end
		-- exclusives teaser with a peek at three of the items
		local teaser = New("TextButton", {
			Size = UDim2.new(1, -12, 0, 124), Position = UDim2.fromOffset(6, 530), BackgroundColor3 = Color3.new(1, 1, 1),
			AutoButtonColor = false, Text = "", ClipsDescendants = true, Parent = content,
		})
		Util.Corner(18, teaser)
		Util.Gradient({ Color3.fromRGB(0, 150, 95), Color3.fromRGB(8, 52, 48), Color3.fromRGB(10, 22, 34) }, 0, teaser)
		local teaserStroke = Util.Stroke(Color3.fromRGB(120, 255, 190), 2, 0.5, teaser)
		Util.Label({ Text = "💎 ROBUX EXCLUSIVES", Size = UDim2.fromOffset(600, 40), Position = UDim2.fromOffset(28, 22), TextSize = 30, Font = Fonts.Black, Parent = teaser })
		Util.Label({
			Text = "Legendary & Mythic card backs and felts.\nNever sold for chips, never on rotation.",
			Size = UDim2.fromOffset(560, 44), Position = UDim2.fromOffset(28, 64), TextSize = 16, Font = Fonts.Medium,
			TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(205, 250, 230), Parent = teaser,
		})
		local peek = {}
		for _, item in ShopCatalog.List do
			if item.Exclusive and #peek < 4 then
				table.insert(peek, item)
			end
		end
		for i, item in peek do
			local holder = New("Frame", {
				Size = UDim2.fromOffset(112, 104), Position = UDim2.new(1, -250 - (#peek - i) * 120, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 1, Rotation = (i - (#peek + 1) / 2) * 4, Parent = teaser,
			})
			local pv = Previews.Render(holder, item, Vector2.new(112, 104), 3)
			pv.Position = UDim2.new()
		end
		local view = Util.Label({
			Text = "VIEW  ▶", Size = UDim2.fromOffset(150, 52), Position = UDim2.new(1, -24, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 0, BackgroundColor3 = Colors.Robux, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = Fonts.Black, Parent = teaser,
		})
		Util.Corner(12, view)
		Util.Stroke(Color3.fromRGB(160, 255, 210), 2, 0.3, view)
		teaser.MouseEnter:Connect(function()
			Tween(teaserStroke, 0.15, { Transparency = 0 })
		end)
		teaser.MouseLeave:Connect(function()
			Tween(teaserStroke, 0.15, { Transparency = 0.5 })
		end)
		teaser.Activated:Connect(function()
			Sound.Play("Click")
			screen.SelectTab("Exclusive")
		end)
	end

	local function renderExclusive()
		local items = {}
		for _, item in ShopCatalog.List do
			if item.Exclusive then
				table.insert(items, item)
			end
		end
		table.sort(items, function(a, b)
			if a.Category ~= b.Category then
				return a.Category < b.Category
			end
			return a.RobuxPrice < b.RobuxPrice
		end)
		local top = pageHeader("💎 ROBUX EXCLUSIVES", "Premium card backs and table felts. Equipped instantly, yours forever.", Color3.fromRGB(120, 255, 190))
		progressPill(top, ownedCount(items), #items, Colors.Robux)
		grid(items, 72)
	end

	local function renderCategory(tabId)
		local items = {}
		for _, item in ShopCatalog.ByCategory[tabId] do
			if not item.Exclusive then
				table.insert(items, item)
			end
		end
		-- exclusives of this category at the end
		for _, item in ShopCatalog.ByCategory[tabId] do
			if item.Exclusive then
				table.insert(items, item)
			end
		end
		local cat
		for _, c in ShopCatalog.Categories do
			if c.Id == tabId then
				cat = c
			end
		end
		local top = pageHeader(string.upper(cat and cat.Name or tabId), BLURBS[tabId] or "Tap an item to preview it.")
		progressPill(top, ownedCount(items), #items)
		grid(items, 72)
	end

	renderTab = function(tabId)
		currentTab = tabId
		featuredTimer = nil
		Util.Clear(content)
		if tabId == "Featured" then
			renderFeatured()
		elseif tabId == "Exclusive" then
			renderExclusive()
		else
			renderCategory(tabId)
		end
	end

	-- Tabs ------------------------------------------------------------------------------------
	local tabDefs = {
		{ Id = "Featured", Text = "Featured", Icon = "🔥", Color = Colors.Orange },
		{ Id = "Exclusive", Text = "Exclusives", Icon = "💎", Color = Color3.fromRGB(80, 230, 160) },
	}
	for _, cat in ShopCatalog.Categories do
		table.insert(tabDefs, { Id = cat.Id, Text = cat.Name, Icon = TAB_ICONS[cat.Id] or cat.Icon })
	end
	local tabs = Components.Tabs({
		Parent = frame,
		Position = UDim2.fromOffset(40, 196),
		Size = UDim2.fromOffset(260, 560),
		Vertical = true,
		TabHeight = 54,
		Padding = 7,
		TextSize = 17,
		Tabs = tabDefs,
		OnSelect = function(id)
			renderTab(id)
		end,
	})
	function screen.SelectTab(id)
		tabs.Select(id)
	end

	-- Collection progress under the tabs
	local collectionBox = New("Frame", {
		Size = UDim2.fromOffset(260, 74), Position = UDim2.fromOffset(40, 782), BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.1, Parent = frame,
	})
	Util.Corner(14, collectionBox)
	Util.Stroke(Colors.Gold, 1.5, 0.6, collectionBox)
	Util.Label({ Text = "🏆 COLLECTION", Size = UDim2.fromOffset(160, 20), Position = UDim2.fromOffset(16, 12), TextSize = 13, Font = Fonts.Black, TextColor3 = Colors.GoldLight, Parent = collectionBox })
	local collectionCount = Util.Label({
		Text = "", Size = UDim2.fromOffset(100, 20), Position = UDim2.new(1, -16, 0, 12), AnchorPoint = Vector2.new(1, 0),
		TextXAlignment = Enum.TextXAlignment.Right, TextSize = 14, Font = Fonts.Black, Parent = collectionBox,
	})
	local collectionBack = New("Frame", { Size = UDim2.new(1, -32, 0, 10), Position = UDim2.fromOffset(16, 44), BackgroundColor3 = Color3.fromRGB(8, 10, 16), Parent = collectionBox })
	Util.Round(collectionBack)
	local collectionFill = New("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = collectionBack })
	Util.Round(collectionFill)
	Util.Gradient({ Colors.GoldLight, Colors.GoldDark }, 0, collectionFill)

	local function refreshCounts()
		local owned, total = 0, #ShopCatalog.List
		for _, item in ShopCatalog.List do
			if State.Owns(item.Id) then
				owned += 1
			end
		end
		collectionCount.Text = string.format("%d / %d", owned, total)
		Tween(collectionFill, 0.4, { Size = UDim2.fromScale(owned / math.max(1, total), 1) })
		for _, cat in ShopCatalog.Categories do
			local list = ShopCatalog.ByCategory[cat.Id] or {}
			local n = ownedCount(list)
			tabs.SetBadge(cat.Id, string.format("%d/%d", n, #list), n == #list and Colors.GreenDark or Colors.Bg, n == #list and Color3.fromRGB(200, 255, 220) or Colors.TextMuted)
		end
		local deals = 0
		for _, id in featuredList() do
			if not State.Owns(id) then
				deals += 1
			end
		end
		tabs.SetBadge("Featured", deals > 0 and tostring(deals) or nil, Colors.Red, Colors.White)
	end

	local alive = false
	State.DataChanged:Connect(function()
		if alive then
			renderTab(currentTab)
			refreshCounts()
		end
	end)

	function screen.OnShow(params)
		alive = true
		tabs.Select(params.Tab or "Featured")
		refreshCounts()
		task.spawn(function()
			local start = os.clock()
			local endsIn = State.Data and State.Data.FeaturedEndsIn or 0
			while alive do
				if featuredTimer and featuredTimer.Parent then
					featuredTimer.Text = Format.Time(math.max(0, endsIn - (os.clock() - start)))
				end
				task.wait(1)
			end
		end)
	end
	function screen.OnHide()
		alive = false
	end
	return screen
end

return Shop
