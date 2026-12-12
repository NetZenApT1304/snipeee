--[[
	Toast
	Stacked notifications that slide in from the top right.
]]

local Theme = require(script.Parent.Theme)
local Util = require(script.Parent.Util)
local Sound = require(script.Parent.Sound)

local New, Tween = Util.New, Util.Tween

local Toast = {}

local container

local KINDS = {
	info = { Color = Theme.Colors.Blue, Icon = "ℹ" },
	success = { Color = Theme.Colors.Green, Icon = "✔" },
	warning = { Color = Theme.Colors.Orange, Icon = "!" },
	error = { Color = Theme.Colors.Red, Icon = "✕" },
	levelup = { Color = Theme.Colors.Gold, Icon = "★" },
	purchase = { Color = Theme.Colors.Purple, Icon = "◆" },
}

function Toast.Init(layer: Instance)
	container = New("Frame", {
		Name = "Toasts",
		Size = UDim2.fromOffset(420, 600),
		Position = UDim2.new(1, -20, 0, 96),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		ZIndex = 500,
		Parent = layer,
	})
	Util.List(Enum.FillDirection.Vertical, 10, container, Enum.HorizontalAlignment.Right)
end

local order = 0
function Toast.Show(text: string, kind: string?, duration: number?)
	if not container then
		return
	end
	local k = KINDS[kind or "info"] or KINDS.info
	order += 1
	Sound.Play(kind == "error" and "Error" or "Notify")
	local holder = New("Frame", {
		Size = UDim2.fromOffset(400, 64),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		ZIndex = 500,
		Parent = container,
	})
	local card = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(440, 0),
		BackgroundColor3 = Theme.Colors.Panel,
		ZIndex = 501,
		Parent = holder,
	})
	Util.Corner(14, card)
	Util.Stroke(k.Color, 2, 0.1, card)
	Util.Gradient({ Util.Shade(Theme.Colors.Panel2, 0.05), Theme.Colors.Panel }, 0, card)
	local badge = New("Frame", {
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(0, 12, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = k.Color,
		ZIndex = 502,
		Parent = card,
	})
	Util.Round(badge)
	Util.Label({
		Text = k.Icon,
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 20,
		Font = Theme.Fonts.Black,
		ZIndex = 503,
		Parent = badge,
	})
	Util.Label({
		Text = text,
		Size = UDim2.new(1, -76, 1, -8),
		Position = UDim2.fromOffset(64, 4),
		TextWrapped = true,
		TextSize = 17,
		Font = Theme.Fonts.Bold,
		ZIndex = 502,
		Parent = card,
	})
	local timer = New("Frame", {
		Size = UDim2.new(1, -28, 0, 3),
		Position = UDim2.new(0, 14, 1, -6),
		BackgroundColor3 = k.Color,
		BorderSizePixel = 0,
		ZIndex = 503,
		Parent = card,
	})
	Util.Round(timer)
	duration = duration or 3.5
	Tween(card, 0.35, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
	Tween(timer, duration, { Size = UDim2.new(0, 0, 0, 3) }, Enum.EasingStyle.Linear)
	task.delay(duration, function()
		Tween(card, 0.3, { Position = UDim2.fromOffset(440, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.3)
		Tween(holder, 0.2, { Size = UDim2.fromOffset(400, 0) })
		task.wait(0.2)
		holder:Destroy()
	end)
end

return Toast
