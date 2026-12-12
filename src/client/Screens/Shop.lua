--[[
	Shop
	Cosmetic store.
		- Featured: 4 daily items at 30% off with a refresh countdown
		- Exclusives: Robux-only card backs and felts
		- One tab per cosmetic category, with rarity-coloured item cards
		- Chip bundles (Robux developer products)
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
local ChipView = require(UI.ChipView)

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
	local function openDetail(item)
		local rarity = ShopCatalog.Rarities[item.Rarity]
		local modal = Components.Modal(ctx.Layers.Overlay, {
			Size = Vector2.new(820, 500),
			Accent = item.Exclusive and Colors.Robux or rarity.Color,
		})
		local body = modal.Body
		local stage = New("Frame", {
			Size = UDim2.fromOffset(340, 420),
			BackgroundColor3 = Color3.fromRGB(12, 14, 22),
			ZIndex = 210,
			Parent = body,
		})
		Util.Corner(18, stage)
		Util.Gradient({ Util.Shade(rarity.Color, -0.55), Color3.fromRGB(10, 12, 20) }, 90, stage)
		Util.Stroke(rarity.Color, 2, 0.4, stage)
		local pv = Previews.Render(stage, item, Vector2.new(300, 300), 211)
		pv.Position = UDim2.fromOffset(20, 50)

		local right = New("Frame", { Size = UDim2.new(1, -370, 1, 0), Position = UDim2.fromOffset(370, 0), BackgroundTransparency = 1, ZIndex = 210, Parent = body })
		local chipRow = New("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 210, Parent = right })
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
		for _, c in ShopCatalog.Categories do
			if c.Id == item.Category then
				chip(string.upper(c.Name), Colors.TextDim, 2)
			end
		end
		if item.Exclusive then
			chip("ROBUX EXCLUSIVE", Colors.Robux, 3)
		end
		Util.Label({ Text = item.Name, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 40), TextSize = 40, Font = Fonts.Black, ZIndex = 210, Parent = right })
		Util.Label({
			Text = item.Description, Size = UDim2.new(1, 0, 0, 80), Position = UDim2.fromOffset(0, 98),
			TextSize = 18, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Font = Fonts.Medium,
			TextColor3 = Colors.TextDim, ZIndex = 210, Parent = right,
		})
		if table.find(featuredList(), item.Id) then
			Util.Label({
				Text = string.format('🔥 FEATURED DEAL  <s><font color="#8A90A8">%s %s</font></s>', Config.CurrencyIcon, Format.Commas(item.Price)),
				RichText = true, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 188),
				TextSize = 17, Font = Fonts.Black, TextColor3 = Colors.Orange, ZIndex = 210, Parent = right,
			})
		end
		local priceLabel, price = priceText(item)
		local st = itemState(item)
		local confirming = false
		local action
		action = Components.Button({
			Text = "",
			Size = UDim2.new(1, 0, 0, 70),
			Position = UDim2.new(0, 0, 1, -76),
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
				Util.Label({ Text = "Coming soon - not on sale yet.", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -100), TextSize = 14, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, ZIndex = 210, Parent = right })
			end
		else
			action.SetText("BUY  " .. priceLabel)
			local affordable = State.Data and State.Data.Chips >= (price or 0)
			action.SetColor(affordable and Colors.Gold or Colors.Panel3)
			if not affordable then
				Util.Label({
					Text = string.format("You need %s more chips.", Format.Commas((price or 0) - (State.Data and State.Data.Chips or 0))),
					Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -100), TextSize = 14, Font = Fonts.Bold,
					TextColor3 = Colors.Red, ZIndex = 210, Parent = right,
				})
			end
		end
	end

	-- Item card ----------------------------------------------------------------------------
	local function itemCard(parent, item, order, big)
		local rarity = ShopCatalog.Rarities[item.Rarity]
		local w, h = big and 290 or 228, big and 420 or 300
		local card = New("TextButton", {
			Name = item.Id,
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = Colors.Panel,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = order,
			ClipsDescendants = true,
			Parent = parent,
		})
		Util.Corner(18, card)
		Util.Gradient({ Util.Shade(rarity.Color, -0.5), Colors.Panel, Util.Shade(Colors.Panel, -0.2) }, 90, card)
		local stroke = Util.Stroke(item.Exclusive and Colors.Robux or rarity.Color, 2, 0.5, card)
		local scale = New("UIScale", { Parent = card })
		local previewH = big and 250 or 170
		local pv = Previews.Render(card, item, Vector2.new(w - 20, previewH - 20), 3)
		pv.Position = UDim2.fromOffset(10, 14)
		-- rarity strip
		local strip = New("Frame", { Size = UDim2.new(1, 0, 0, 4), Position = UDim2.fromOffset(0, previewH), BackgroundColor3 = rarity.Color, BorderSizePixel = 0, Parent = card })
		local _s = strip
		Util.Label({
			Text = string.upper(item.Rarity), Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(14, previewH + 12),
			TextSize = 12, Font = Fonts.Black, TextColor3 = rarity.Color, Parent = card,
		})
		Util.Label({
			Text = item.Name, Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(14, previewH + 28),
			TextSize = big and 22 or 19, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
		})
		local st = itemState(item)
		local label, price = priceText(item)
		local btnText, btnColor = label, Colors.Gold
		if st == "equipped" then
			btnText, btnColor = "✔ EQUIPPED", Colors.GreenDark
		elseif st == "equip" then
			btnText, btnColor = "EQUIP", Colors.Green
		elseif st == "owned" then
			btnText, btnColor = "✔ OWNED", Colors.GreenDark
		elseif st == "robux" then
			btnText, btnColor = label, Colors.Robux
		elseif State.Data and State.Data.Chips < (price or 0) then
			btnColor = Colors.Panel3
		end
		local pill = Util.Label({
			Text = btnText, Size = UDim2.new(1, -28, 0, 40), Position = UDim2.new(0, 14, 1, -54),
			BackgroundTransparency = 0, BackgroundColor3 = btnColor, TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 17, Font = Fonts.Black, Parent = card,
		})
		Util.Corner(10, pill)
		Util.Gradient({ Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200) }, 90, pill)
		if st == "buy" and btnColor == Colors.Gold then
			pill.TextColor3 = Color3.fromRGB(45, 28, 0)
		end
		if item.Exclusive then
			local ribbon = Util.Label({
				Text = "EXCLUSIVE", Size = UDim2.fromOffset(150, 24), Position = UDim2.new(1, 34, 0, 22), AnchorPoint = Vector2.new(1, 0.5),
				Rotation = 40, BackgroundTransparency = 0, BackgroundColor3 = Colors.Robux, TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 12, Font = Fonts.Black, ZIndex = 20, Parent = card,
			})
			local _r = ribbon
		end
		if table.find(featuredList(), item.Id) and not big then
			local tag = Util.Label({
				Text = "-30%", Size = UDim2.fromOffset(56, 26), Position = UDim2.fromOffset(10, 10), BackgroundTransparency = 0,
				BackgroundColor3 = Colors.Red, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black, ZIndex = 20, Parent = card,
			})
			Util.Round(tag)
		end
		card.MouseEnter:Connect(function()
			Sound.Play("Hover")
			Tween(scale, 0.15, { Scale = 1.04 }, Enum.EasingStyle.Back)
			Tween(stroke, 0.15, { Transparency = 0 })
			Tween(pv, 0.25, { Position = UDim2.fromOffset(10, 6) }, Enum.EasingStyle.Back)
		end)
		card.MouseLeave:Connect(function()
			Tween(scale, 0.15, { Scale = 1 })
			Tween(stroke, 0.15, { Transparency = 0.5 })
			Tween(pv, 0.25, { Position = UDim2.fromOffset(10, 14) })
		end)
		card.Activated:Connect(function()
			Sound.Play("Click")
			openDetail(item)
		end)
		return card
	end

	local function grid(items)
		local scroll = New("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = Colors.Stroke,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Parent = content,
		})
		New("UIGridLayout", { CellSize = UDim2.fromOffset(228, 300), CellPadding = UDim2.fromOffset(18, 18), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		New("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), Parent = scroll })
		for i, item in items do
			local c = itemCard(scroll, item, i)
			c.BackgroundTransparency = 1
			Tween(c, 0.3, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, i * 0.02)
		end
		return scroll
	end

	local featuredTimer
	local function renderFeatured()
		local top = New("Frame", { Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Parent = content })
		Util.Label({ Text = "🔥 TODAY'S FEATURED DEALS", Size = UDim2.fromOffset(600, 40), TextSize = 28, Font = Fonts.Black, Parent = top })
		featuredTimer = Util.Label({
			Text = "", Size = UDim2.fromOffset(500, 40), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 18, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = top,
		})
		local row = New("Frame", { Size = UDim2.new(1, 0, 0, 440), Position = UDim2.fromOffset(0, 60), BackgroundTransparency = 1, Parent = content })
		Util.List(Enum.FillDirection.Horizontal, 20, row, Enum.HorizontalAlignment.Center)
		for i, id in featuredList() do
			local item = ShopCatalog.Get(id)
			if item then
				local c = itemCard(row, item, i, true)
				local badge = Util.Label({
					Text = "-30%", Size = UDim2.fromOffset(78, 34), Position = UDim2.fromOffset(12, 12), BackgroundTransparency = 0,
					BackgroundColor3 = Colors.Red, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, Font = Fonts.Black, ZIndex = 20, Parent = c,
				})
				Util.Round(badge)
				Util.Stroke(Colors.White, 2, 0.3, badge)
			end
		end
		-- exclusives teaser
		local teaser = New("TextButton", {
			Size = UDim2.new(1, -40, 0, 110), Position = UDim2.fromOffset(20, 530), BackgroundColor3 = Colors.Robux,
			AutoButtonColor = false, Text = "", Parent = content,
		})
		Util.Corner(18, teaser)
		Util.Gradient({ Color3.fromRGB(0, 200, 120), Color3.fromRGB(0, 80, 60) }, 0, teaser)
		Util.Stroke(Color3.fromRGB(160, 255, 210), 2, 0.3, teaser)
		Util.Label({ Text = "💎 ROBUX EXCLUSIVES", Size = UDim2.fromOffset(700, 44), Position = UDim2.fromOffset(28, 16), TextSize = 32, Font = Fonts.Black, Parent = teaser })
		Util.Label({
			Text = "Legendary & Mythic card backs and felts you can't get with chips. Never on rotation.",
			Size = UDim2.fromOffset(900, 24), Position = UDim2.fromOffset(28, 64), TextSize = 17, Font = Fonts.Medium, TextColor3 = Color3.fromRGB(210, 255, 235), Parent = teaser,
		})
		Util.Label({ Text = "VIEW  ▶", Size = UDim2.fromOffset(200, 110), Position = UDim2.new(1, -28, 0, 0), AnchorPoint = Vector2.new(1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 24, Font = Fonts.Black, Parent = teaser })
		teaser.Activated:Connect(function()
			Sound.Play("Click")
			screen.SelectTab("Exclusive")
		end)
	end

	local function renderExclusive()
		local top = New("Frame", { Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, Parent = content })
		Util.Label({ Text = "💎 ROBUX EXCLUSIVES", Size = UDim2.fromOffset(700, 40), TextSize = 28, Font = Fonts.Black, TextColor3 = Color3.fromRGB(120, 255, 190), Parent = top })
		Util.Label({
			Text = "Premium card backs and table felts. Bought with Robux, equipped instantly, yours forever.",
			Size = UDim2.fromOffset(1000, 22), Position = UDim2.fromOffset(0, 40), TextSize = 16, Font = Fonts.Medium, TextColor3 = Colors.TextDim, Parent = top,
		})
		local holder = New("Frame", { Size = UDim2.new(1, 0, 1, -80), Position = UDim2.fromOffset(0, 80), BackgroundTransparency = 1, Parent = content })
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
		local scroll = New("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = holder,
		})
		New("UIGridLayout", { CellSize = UDim2.fromOffset(228, 300), CellPadding = UDim2.fromOffset(18, 18), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		New("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), Parent = scroll })
		for i, item in items do
			itemCard(scroll, item, i)
		end
	end

	local function renderBundles()
		Util.Label({ Text = Config.CurrencyIcon .. " CHIP BUNDLES", Size = UDim2.fromOffset(700, 40), TextSize = 28, Font = Fonts.Black, Parent = content })
		Util.Label({
			Text = "Top up your stack. Chips are also earned by playing, levelling up and daily rewards.",
			Size = UDim2.fromOffset(1000, 22), Position = UDim2.fromOffset(0, 40), TextSize = 16, Font = Fonts.Medium, TextColor3 = Colors.TextDim, Parent = content,
		})
		local row = New("Frame", { Size = UDim2.new(1, 0, 0, 440), Position = UDim2.fromOffset(0, 90), BackgroundTransparency = 1, Parent = content })
		Util.List(Enum.FillDirection.Horizontal, 20, row, Enum.HorizontalAlignment.Center)
		for i, bundle in Config.ChipBundles do
			local card = Components.Panel({ Size = UDim2.fromOffset(290, 430), Color = Colors.Panel, StrokeColor = Colors.GoldDark, LayoutOrder = i, Parent = row })
			-- chip pile grows with the bundle
			local pile = New("Frame", { Size = UDim2.fromOffset(260, 190), Position = UDim2.fromOffset(15, 20), BackgroundTransparency = 1, Parent = card })
			local stacks = i + 1
			for sIdx = 1, stacks do
				for h = 1, 2 + i do
					local c = ChipView.Chip(pile, 54, ({ "chips_classic", "chips_onyx", "chips_jade", "chips_plasma" })[(sIdx % 4) + 1], 5 + h * 4)
					c.Position = UDim2.new(0.5, (sIdx - (stacks + 1) / 2) * 46, 1, -30 - (h - 1) * 9)
				end
			end
			if bundle.Bonus then
				local b = Util.Label({
					Text = bundle.Bonus .. " BONUS", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(14, 14),
					BackgroundTransparency = 0, BackgroundColor3 = Colors.Red, TextSize = 13, Font = Fonts.Black, ZIndex = 40, Parent = card,
				})
				Util.Round(b)
				New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = b })
			end
			Util.Label({ Text = bundle.Name, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 226), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 24, Font = Fonts.Black, Parent = card })
			Util.Label({
				Text = Config.CurrencyIcon .. " " .. Format.Commas(bundle.Chips), Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 262),
				TextXAlignment = Enum.TextXAlignment.Center, TextSize = 38, Font = Fonts.Black, TextColor3 = Colors.Gold, Parent = card,
			})
			Util.Label({ Text = "CHIPS", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 306), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = card })
			local btn = Components.Button({
				Text = ROBUX .. " " .. bundle.Robux,
				Size = UDim2.new(1, -40, 0, 60),
				Position = UDim2.new(0, 20, 1, -80),
				Color = Colors.Robux,
				TextSize = 24,
				Parent = card,
				OnClick = function()
					local res = State.Invoke("PromptBundle", i)
					if not res or not res.Ok then
						ctx.Toast.Show(res and res.Error or "Unavailable", "warning")
					end
				end,
			})
			if bundle.ProductId == 0 then
				btn.SetEnabled(false)
			end
		end
	end

	renderTab = function(tabId)
		currentTab = tabId
		featuredTimer = nil
		Util.Clear(content)
		if tabId == "Featured" then
			renderFeatured()
		elseif tabId == "Exclusive" then
			renderExclusive()
		elseif tabId == "Bundles" then
			renderBundles()
		else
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
			grid(items)
		end
	end

	-- Tabs ------------------------------------------------------------------------------------
	local tabDefs = {
		{ Id = "Featured", Text = "Featured", Icon = "🔥", Color = Colors.Orange },
		{ Id = "Exclusive", Text = "Exclusives", Icon = "💎", Color = Color3.fromRGB(80, 230, 160) },
	}
	for _, cat in ShopCatalog.Categories do
		table.insert(tabDefs, { Id = cat.Id, Text = cat.Name, Icon = cat.Icon })
	end
	table.insert(tabDefs, { Id = "Bundles", Text = "Chip Bundles", Icon = Config.CurrencyIcon, Color = Colors.Gold })
	local tabs = Components.Tabs({
		Parent = frame,
		Position = UDim2.fromOffset(40, 196),
		Size = UDim2.fromOffset(260, 660),
		Vertical = true,
		TabHeight = 56,
		Padding = 8,
		Tabs = tabDefs,
		OnSelect = function(id)
			renderTab(id)
		end,
	})
	function screen.SelectTab(id)
		tabs.Select(id)
	end

	-- Ownership counter under the tabs
	local collection = Util.Label({
		Text = "", Size = UDim2.fromOffset(260, 20), Position = UDim2.fromOffset(40, 862),
		TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Font = Fonts.Bold, TextColor3 = Colors.TextMuted, Parent = frame,
	})

	local alive = false
	State.DataChanged:Connect(function()
		if alive then
			renderTab(currentTab)
			local owned, total = 0, #ShopCatalog.List
			for _ in State.Data.Owned do
				owned += 1
			end
			collection.Text = string.format("Collection: %d / %d items", owned, total)
		end
	end)

	function screen.OnShow(params)
		alive = true
		tabs.Select(params.Tab or "Featured")
		local owned = 0
		for _ in (State.Data and State.Data.Owned or {}) do
			owned += 1
		end
		collection.Text = string.format("Collection: %d / %d items", owned, #ShopCatalog.List)
		task.spawn(function()
			local start = os.clock()
			local endsIn = State.Data and State.Data.FeaturedEndsIn or 0
			while alive do
				if featuredTimer and featuredTimer.Parent then
					featuredTimer.Text = "Refreshes in " .. Format.Time(endsIn - (os.clock() - start))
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
