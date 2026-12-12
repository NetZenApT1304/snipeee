--[[
	Effects
	UI particle effects: win bursts (from WinEffect cosmetics), confetti,
	floating text, flying chips, screen flashes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopCatalog = require(Shared.ShopCatalog)

local Theme = require(script.Parent.Theme)
local Util = require(script.Parent.Util)
local ChipView = require(script.Parent.ChipView)

local New, Tween = Util.New, Util.Tween

local Effects = {}

-- Burst of symbols from a point (canvas coordinates).
function Effects.Burst(layer: Instance, position: Vector2, effectId: string?, scale: number?)
	local item = ShopCatalog.Get(effectId or "") or ShopCatalog.Get(ShopCatalog.Defaults.WinEffect)
	local d = item.Data
	scale = scale or 1
	local count = math.floor(d.Count * scale)
	for i = 1, count do
		local symbol = d.Symbols[math.random(1, #d.Symbols)]
		local color = d.Colors[math.random(1, #d.Colors)]
		local size = math.random(18, 40)
		local p = Util.Label({
			Text = symbol,
			Size = UDim2.fromOffset(size, size),
			Position = UDim2.fromOffset(position.X, position.Y),
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = color,
			TextSize = size,
			Font = Theme.Fonts.Black,
			Rotation = math.random(-40, 40),
			ZIndex = 400,
			Parent = layer,
		})
		New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Parent = p })
		local life = 0.9 + math.random() * 0.8
		if d.Rain then
			-- rain from above across the screen
			local x = position.X + (math.random() - 0.5) * d.Spread * 3
			p.Position = UDim2.fromOffset(x, -40 - math.random() * 200)
			Tween(p, life + 0.8, {
				Position = UDim2.fromOffset(x + (math.random() - 0.5) * 120, 940),
				Rotation = math.random(-360, 360),
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.In, i * 0.03)
			task.delay(life + 0.8 + i * 0.03, function()
				p:Destroy()
			end)
		else
			local a = math.random() * math.pi * 2
			local dist = d.Spread * (0.4 + math.random() * 0.6) * scale
			local target = position + Vector2.new(math.cos(a) * dist, math.sin(a) * dist - 40)
			Tween(p, life, { Position = UDim2.fromOffset(target.X, target.Y), Rotation = math.random(-180, 180) }, Enum.EasingStyle.Quint)
			Tween(p, life * 0.5, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, life * 0.5)
			task.delay(life + 0.05, function()
				p:Destroy()
			end)
		end
	end
end

function Effects.Confetti(layer: Instance, count: number?)
	local colors = { Theme.Colors.Gold, Theme.Colors.Red, Theme.Colors.Blue, Theme.Colors.Green, Theme.Colors.Purple, Theme.Colors.Cyan }
	for i = 1, count or 80 do
		local piece = New("Frame", {
			Size = UDim2.fromOffset(math.random(8, 14), math.random(14, 22)),
			Position = UDim2.fromOffset(math.random(0, 1600), -30 - math.random(0, 300)),
			BackgroundColor3 = colors[math.random(1, #colors)],
			Rotation = math.random(0, 360),
			BorderSizePixel = 0,
			ZIndex = 450,
			Parent = layer,
		})
		Util.Corner(2, piece)
		local t = 2 + math.random() * 1.8
		Tween(piece, t, {
			Position = UDim2.fromOffset(piece.Position.X.Offset + math.random(-200, 200), 950),
			Rotation = piece.Rotation + math.random(-720, 720),
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.In, i * 0.01)
		task.delay(t + i * 0.01 + 0.1, function()
			piece:Destroy()
		end)
	end
end

function Effects.FloatText(layer: Instance, position: Vector2, text: string, color: Color3?, size: number?)
	local l = Util.Label({
		Text = text,
		Size = UDim2.fromOffset(400, 40),
		Position = UDim2.fromOffset(position.X, position.Y),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = color or Theme.Colors.Gold,
		TextSize = size or 28,
		Font = Theme.Fonts.Black,
		ZIndex = 420,
		Parent = layer,
	})
	New("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.3, Parent = l })
	local scale = New("UIScale", { Scale = 0.4, Parent = l })
	Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	Tween(l, 1.6, { Position = UDim2.fromOffset(position.X, position.Y - 70) }, Enum.EasingStyle.Quad)
	Tween(l, 0.6, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 1.0)
	task.delay(1.7, function()
		l:Destroy()
	end)
end

-- Flies a few chips from one canvas point to another.
function Effects.ChipFly(layer: Instance, from: Vector2, to: Vector2, chipSetId: string?, count: number?, duration: number?)
	count = count or 4
	duration = duration or 0.5
	for i = 1, count do
		local chip = ChipView.Chip(layer, 26, chipSetId, 380)
		local jitter = Vector2.new(math.random(-10, 10), math.random(-10, 10))
		chip.Position = UDim2.fromOffset(from.X + jitter.X, from.Y + jitter.Y)
		local delay = (i - 1) * 0.05
		Tween(chip, duration, { Position = UDim2.fromOffset(to.X + jitter.X * 0.5, to.Y + jitter.Y * 0.5) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, delay)
		task.delay(duration + delay, function()
			chip:Destroy()
		end)
	end
end

function Effects.Flash(layer: Instance, color: Color3?, strength: number?)
	local f = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color or Color3.new(1, 1, 1),
		BackgroundTransparency = 1 - (strength or 0.25),
		ZIndex = 390,
		Parent = layer,
	})
	Tween(f, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.55, function()
		f:Destroy()
	end)
end

return Effects
