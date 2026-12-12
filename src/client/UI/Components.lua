--[[
	Components
	Reusable widgets: buttons, panels, toggles, sliders, progress bars,
	modals, tab bars and currency pills. Everything animates.
]]

local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local Util = require(script.Parent.Util)
local Sound = require(script.Parent.Sound)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Components = {}

--[[
	Button{
		Text, Size, Position, AnchorPoint, Parent, Color, TextColor, TextSize,
		Font, Icon, Corner, Depth (3D lip height), OnClick, LayoutOrder, ZIndex
	}
	Returns an object: { Instance, Face, Label, SetText, SetEnabled, SetColor, Destroy }
]]
function Components.Button(opts)
	local color = opts.Color or Colors.Blue
	local depth = opts.Depth or 5
	local corner = opts.Corner or 12
	local holder = New("Frame", {
		Name = opts.Name or "Button",
		Size = opts.Size or UDim2.fromOffset(200, 56),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		LayoutOrder = opts.LayoutOrder or 0,
		ZIndex = opts.ZIndex or 1,
		Parent = opts.Parent,
	})
	local scale = New("UIScale", { Parent = holder })
	local lip = New("Frame", {
		Name = "Lip",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromOffset(0, depth),
		BackgroundColor3 = Util.Shade(color, -0.45),
		ZIndex = holder.ZIndex,
		Parent = holder,
	})
	Util.Corner(corner, lip)
	local face = New("TextButton", {
		Name = "Face",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = color,
		AutoButtonColor = false,
		Text = "",
		ZIndex = holder.ZIndex + 1,
		Parent = holder,
	})
	Util.Corner(corner, face)
	local grad = Util.Gradient({ Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190) }, 90, face)
	local stroke = Util.Stroke(Util.Shade(color, 0.35), 1.5, 0.35, face)
	-- glossy highlight
	local gloss = New("Frame", {
		Size = UDim2.new(1, -8, 0.45, 0),
		Position = UDim2.fromOffset(4, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.88,
		ZIndex = face.ZIndex + 1,
		Parent = face,
	})
	Util.Corner(corner - 3, gloss)

	local content = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = face.ZIndex + 2,
		Parent = face,
	})
	Util.List(Enum.FillDirection.Horizontal, 8, content, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local icon
	if opts.Icon then
		icon = Util.Label({
			Text = opts.Icon,
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			TextSize = (opts.TextSize or 22) + 2,
			TextColor3 = opts.TextColor or Colors.White,
			Font = Fonts.Black,
			ZIndex = content.ZIndex,
			LayoutOrder = 1,
			Parent = content,
		})
	end
	local label = Util.Label({
		Text = opts.Text or "",
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		TextSize = opts.TextSize or 22,
		TextColor3 = opts.TextColor or Colors.White,
		Font = opts.Font or Fonts.Black,
		ZIndex = content.ZIndex,
		LayoutOrder = 2,
		RichText = true,
		Parent = content,
	})
	New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.75, Thickness = 1, Parent = label })

	local enabled = true
	local hovering = false
	local obj = { Instance = holder, Face = face, Label = label, Icon = icon }

	face.MouseEnter:Connect(function()
		if not enabled then
			return
		end
		hovering = true
		Tween(scale, 0.15, { Scale = 1.04 }, Enum.EasingStyle.Back)
		Tween(gloss, 0.15, { BackgroundTransparency = 0.8 })
	end)
	face.MouseLeave:Connect(function()
		hovering = false
		Tween(scale, 0.15, { Scale = 1 })
		Tween(gloss, 0.15, { BackgroundTransparency = 0.88 })
		Tween(face, 0.08, { Position = UDim2.fromOffset(0, 0) })
	end)
	face.MouseButton1Down:Connect(function()
		if not enabled then
			return
		end
		Tween(face, 0.06, { Position = UDim2.fromOffset(0, depth - 1) })
	end)
	face.MouseButton1Up:Connect(function()
		Tween(face, 0.1, { Position = UDim2.fromOffset(0, 0) })
	end)
	face.Activated:Connect(function()
		if not enabled then
			Sound.Play("Error")
			return
		end
		Sound.Play("Click")
		Tween(face, 0.1, { Position = UDim2.fromOffset(0, 0) })
		if opts.OnClick then
			task.spawn(opts.OnClick)
		end
	end)

	function obj.SetText(text: string)
		label.Text = text
	end
	function obj.SetColor(c: Color3)
		color = c
		face.BackgroundColor3 = c
		lip.BackgroundColor3 = Util.Shade(c, -0.45)
		stroke.Color = Util.Shade(c, 0.35)
	end
	function obj.SetEnabled(on: boolean)
		enabled = on
		face.BackgroundColor3 = on and color or Colors.Panel3
		lip.BackgroundColor3 = on and Util.Shade(color, -0.45) or Util.Shade(Colors.Panel3, -0.4)
		label.TextTransparency = on and 0 or 0.45
		if icon then
			icon.TextTransparency = on and 0 or 0.45
		end
		if not on and hovering then
			Tween(scale, 0.15, { Scale = 1 })
		end
	end
	function obj.SetVisible(on: boolean)
		holder.Visible = on
	end
	function obj.Destroy()
		holder:Destroy()
	end
	local _ = grad
	return obj
end

-- Flat icon-only round button.
function Components.IconButton(opts)
	local btn = New("TextButton", {
		Name = opts.Name or "IconButton",
		Size = opts.Size or UDim2.fromOffset(48, 48),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		BackgroundColor3 = opts.Color or Colors.Panel2,
		Text = opts.Icon or "?",
		TextColor3 = opts.TextColor or Colors.Text,
		TextSize = opts.TextSize or 24,
		Font = Fonts.Black,
		AutoButtonColor = false,
		ZIndex = opts.ZIndex or 1,
		LayoutOrder = opts.LayoutOrder or 0,
		Parent = opts.Parent,
	})
	Util.Corner(opts.Corner or 12, btn)
	Util.Stroke(Colors.Stroke, 1.5, 0.2, btn)
	local scale = New("UIScale", { Parent = btn })
	local base = btn.BackgroundColor3
	btn.MouseEnter:Connect(function()
		Tween(scale, 0.12, { Scale = 1.08 }, Enum.EasingStyle.Back)
		Tween(btn, 0.12, { BackgroundColor3 = Util.Shade(base, 0.12) })
	end)
	btn.MouseLeave:Connect(function()
		Tween(scale, 0.12, { Scale = 1 })
		Tween(btn, 0.12, { BackgroundColor3 = base })
	end)
	btn.Activated:Connect(function()
		Sound.Play("Click")
		Tween(scale, 0.05, { Scale = 0.92 }).Completed:Connect(function()
			Tween(scale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
		if opts.OnClick then
			task.spawn(opts.OnClick)
		end
	end)
	return btn
end

-- Dark rounded panel with subtle gradient and stroke.
function Components.Panel(props)
	local color = props.Color or Colors.Panel
	local frame = New("Frame", {
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.fromOffset(300, 200),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = color,
		BackgroundTransparency = props.Transparency or 0,
		ZIndex = props.ZIndex or 1,
		LayoutOrder = props.LayoutOrder or 0,
		ClipsDescendants = props.Clip or false,
		Visible = props.Visible ~= false,
		Parent = props.Parent,
	})
	Util.Corner(props.Corner or 16, frame)
	Util.Gradient({ Util.Shade(color, 0.06), Util.Shade(color, -0.12) }, 90, frame)
	if props.Stroke ~= false then
		Util.Stroke(props.StrokeColor or Colors.Stroke, props.StrokeThickness or 1.5, props.StrokeTransparency or 0.3, frame)
	end
	return frame
end

-- A pill showing an icon and a value, e.g. the chip wallet.
function Components.Pill(props)
	local frame = New("Frame", {
		Name = props.Name or "Pill",
		Size = props.Size or UDim2.fromOffset(200, 44),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = props.Color or Color3.fromRGB(14, 16, 26),
		BackgroundTransparency = props.Transparency or 0.15,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	Util.Round(frame)
	Util.Stroke(props.StrokeColor or Colors.Stroke, 1.5, 0.2, frame)
	local icon = Util.Label({
		Name = "Icon",
		Text = props.Icon or "◆",
		Size = UDim2.new(0, 36, 1, 0),
		Position = UDim2.fromOffset(6, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = props.IconColor or Colors.Gold,
		TextSize = (props.TextSize or 20) + 4,
		Font = Fonts.Black,
		ZIndex = frame.ZIndex + 1,
		Parent = frame,
	})
	local value = Util.Label({
		Name = "Value",
		Text = props.Text or "0",
		Size = UDim2.new(1, -50, 1, 0),
		Position = UDim2.fromOffset(42, 0),
		TextColor3 = props.TextColor or Colors.Text,
		TextSize = props.TextSize or 20,
		Font = Fonts.Black,
		ZIndex = frame.ZIndex + 1,
		Parent = frame,
	})
	return frame, value, icon
end

function Components.ProgressBar(props)
	local frame = New("Frame", {
		Name = props.Name or "Progress",
		Size = props.Size or UDim2.fromOffset(200, 10),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = props.BackColor or Color3.fromRGB(10, 12, 20),
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	Util.Round(frame)
	Util.Stroke(Colors.Stroke, 1, 0.5, frame)
	local fill = New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(math.clamp(props.Value or 0, 0, 1), 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = frame.ZIndex + 1,
		Parent = frame,
	})
	Util.Round(fill)
	local grad = Util.Gradient(props.Colors or { Colors.Gold, Colors.Orange }, 0, fill)
	local api = {}
	function api.Set(v: number, animate: boolean?)
		v = math.clamp(v, 0, 1)
		if animate then
			Tween(fill, 0.6, { Size = UDim2.fromScale(v, 1) }, Enum.EasingStyle.Quint)
		else
			fill.Size = UDim2.fromScale(v, 1)
		end
	end
	function api.SetColors(list)
		grad:Destroy()
		grad = Util.Gradient(list, 0, fill)
	end
	return frame, api, fill
end

-- iOS style toggle switch.
function Components.Toggle(props)
	local on = props.Value == true
	local track = New("TextButton", {
		Name = "Toggle",
		Size = UDim2.fromOffset(64, 34),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = on and Colors.Green or Colors.Panel3,
		Text = "",
		AutoButtonColor = false,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	Util.Round(track)
	local knob = New("Frame", {
		Size = UDim2.fromOffset(26, 26),
		Position = on and UDim2.fromOffset(34, 4) or UDim2.fromOffset(4, 4),
		BackgroundColor3 = Colors.White,
		ZIndex = track.ZIndex + 1,
		Parent = track,
	})
	Util.Round(knob)
	local api = {}
	function api.Set(v: boolean, silent: boolean?)
		on = v
		Tween(knob, 0.18, { Position = on and UDim2.fromOffset(34, 4) or UDim2.fromOffset(4, 4) }, Enum.EasingStyle.Back)
		Tween(track, 0.18, { BackgroundColor3 = on and Colors.Green or Colors.Panel3 })
		if not silent and props.OnChanged then
			task.spawn(props.OnChanged, on)
		end
	end
	track.Activated:Connect(function()
		Sound.Play("Click")
		api.Set(not on)
	end)
	return track, api
end

--[[
	Slider{ Size, Position, Parent, Min, Max, Value, Step, OnChanged, Color }
	Works with mouse and touch drag.
]]
--[[
	Slider({ Size, Position, AnchorPoint, Min, Max, Step, Value, Color, ZIndex, Parent,
	         Curve (>=1: finer control at the low end), OnChanged })
	The visible rail is thin, but an invisible hit area around it makes the knob easy
	to grab with a mouse or a finger. Mouse wheel over the slider nudges by one Step.
]]
function Components.Slider(props)
	local min, max = props.Min or 0, props.Max or 100
	local step = props.Step or 1
	local curve = math.max(1, props.Curve or 1)
	local value = props.Value or min
	local color = props.Color or Colors.Gold
	local z = props.ZIndex or 1
	local track = New("Frame", {
		Name = "Slider",
		Size = props.Size or UDim2.fromOffset(300, 14),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = Color3.fromRGB(10, 12, 20),
		ZIndex = z,
		Parent = props.Parent,
	})
	Util.Round(track)
	Util.Stroke(Colors.Stroke, 1, 0.3, track)
	local fill = New("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z + 1,
		Parent = track,
	})
	Util.Round(fill)
	Util.Gradient({ color, Util.Shade(color, -0.3) }, 0, fill)
	local knob = New("Frame", {
		Size = UDim2.fromOffset(28, 28),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Colors.White,
		ZIndex = z + 2,
		Parent = track,
	})
	Util.Round(knob)
	local knobStroke = Util.Stroke(color, 3, 0, knob)
	-- generous invisible hit area (extends past the rail and the knob)
	local hit = New("TextButton", {
		Name = "Hit",
		Size = UDim2.new(1, 32, 1, 24),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = z + 3,
		Parent = track,
	})

	local api = {}
	local function alphaOf(v)
		if max <= min then
			return 1
		end
		return ((v - min) / (max - min)) ^ (1 / curve)
	end
	local function render()
		local alpha = alphaOf(value)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, 0.5)
	end
	function api.Set(v: number, fire: boolean?)
		v = math.clamp(v, min, max)
		if step > 0 and v < max then
			v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
		end
		local changed = v ~= value
		value = v
		render()
		if fire and changed and props.OnChanged then
			props.OnChanged(value)
		end
	end
	function api.SetRange(newMin: number, newMax: number, newStep: number?)
		min, max = newMin, math.max(newMin, newMax)
		step = newStep or step
		api.Set(value)
	end
	function api.Get()
		return value
	end
	function api.Nudge(dir: number, amount: number?)
		api.Set(value + dir * (amount or step), true)
	end
	local dragging = false
	local function updateFromX(x: number)
		local abs = track.AbsolutePosition.X
		local width = track.AbsoluteSize.X
		local alpha = math.clamp((x - abs) / math.max(1, width), 0, 1)
		-- Snap to the ends so "min" and "all in" are easy to hit.
		if alpha > 0.98 then
			api.Set(max, true)
		elseif alpha < 0.01 then
			api.Set(min, true)
		else
			api.Set(min + (max - min) * alpha ^ curve, true)
		end
	end
	local function setGrab(on)
		Tween(knob, 0.1, { Size = on and UDim2.fromOffset(34, 34) or UDim2.fromOffset(28, 28) })
		Tween(knobStroke, 0.1, { Thickness = on and 4 or 3 })
	end
	hit.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = true
			updateFromX(input.Position.X)
			setGrab(true)
		end
	end)
	hit.MouseEnter:Connect(function()
		if not dragging then
			Tween(knob, 0.1, { Size = UDim2.fromOffset(31, 31) })
		end
	end)
	hit.MouseLeave:Connect(function()
		if not dragging then
			Tween(knob, 0.1, { Size = UDim2.fromOffset(28, 28) })
		end
	end)
	hit.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			api.Nudge(input.Position.Z > 0 and 1 or -1)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			setGrab(false)
		end
	end)
	render()
	return track, api
end

--[[
	Modal(layer, { Title, Size, OnClose, Accent })
	Returns { Frame (content area), Body, Close() }
]]
function Components.Modal(layer: Instance, opts)
	local size = opts.Size or Vector2.new(560, 420)
	local dim = New("TextButton", {
		Name = "ModalDim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 200,
		Parent = layer,
	})
	Tween(dim, 0.2, { BackgroundTransparency = 0.4 })
	local panel = Components.Panel({
		Name = "Modal",
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = Colors.Panel,
		StrokeColor = opts.Accent or Colors.StrokeLight,
		StrokeThickness = 2,
		ZIndex = 201,
		Parent = dim,
	})
	local scale = New("UIScale", { Scale = 0.85, Parent = panel })
	Tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	-- accent bar
	local bar = New("Frame", {
		Size = UDim2.new(1, -40, 0, 4),
		Position = UDim2.fromOffset(20, 0),
		BackgroundColor3 = opts.Accent or Colors.Gold,
		BorderSizePixel = 0,
		ZIndex = 202,
		Parent = panel,
	})
	Util.Round(bar)
	if opts.Title then
		Util.Label({
			Text = opts.Title,
			Size = UDim2.new(1, -100, 0, 56),
			Position = UDim2.fromOffset(28, 12),
			TextSize = 28,
			Font = Fonts.Black,
			ZIndex = 202,
			Parent = panel,
		})
	end
	local body = New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, -56, 1, opts.Title and -92 or -40),
		Position = UDim2.fromOffset(28, opts.Title and 72 or 20),
		BackgroundTransparency = 1,
		ZIndex = 202,
		Parent = panel,
	})
	local closed = false
	local api = { Frame = panel, Body = body, Dim = dim }
	function api.Close()
		if closed then
			return
		end
		closed = true
		Tween(scale, 0.15, { Scale = 0.9 })
		Tween(dim, 0.15, { BackgroundTransparency = 1 })
		for _, d in panel:GetDescendants() do
			if d:IsA("GuiObject") then
				Tween(d, 0.12, { BackgroundTransparency = 1 })
			end
		end
		task.delay(0.16, function()
			dim:Destroy()
		end)
		if opts.OnClose then
			task.spawn(opts.OnClose)
		end
	end
	if opts.Closable ~= false then
		Components.IconButton({
			Icon = "✕",
			Size = UDim2.fromOffset(40, 40),
			Position = UDim2.new(1, -18, 0, 18),
			AnchorPoint = Vector2.new(1, 0),
			TextSize = 18,
			ZIndex = 205,
			Parent = panel,
			OnClick = api.Close,
		})
		dim.Activated:Connect(function()
			-- clicking outside the panel closes it
			local mouse = UserInputService:GetMouseLocation()
			local p, s = panel.AbsolutePosition, panel.AbsoluteSize
			-- ScreenGui uses IgnoreGuiInset, so mouse and absolute coords share a space.
			local m = mouse
			if m.X < p.X or m.Y < p.Y or m.X > p.X + s.X or m.Y > p.Y + s.Y then
				api.Close()
			end
		end)
	end
	return api
end

--[[
	Tabs{ Parent, Position, Size, Tabs = {{Id, Text, Icon}}, Vertical, OnSelect }
]]
function Components.Tabs(props)
	local frame = New("Frame", {
		Name = "Tabs",
		Size = props.Size,
		Position = props.Position or UDim2.new(),
		BackgroundTransparency = 1,
		Parent = props.Parent,
	})
	local vertical = props.Vertical
	Util.List(vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal, props.Padding or 8, frame)
	local buttons = {}
	local api = { Selected = nil }
	local function style(id)
		for tid, b in buttons do
			local on = tid == id
			Tween(b.Button, 0.15, {
				BackgroundColor3 = on and (b.Color or Colors.Gold) or Colors.Panel2,
				TextColor3 = on and Color3.fromRGB(20, 16, 8) or Colors.TextDim,
			})
			b.Stroke.Transparency = on and 1 or 0.4
		end
	end
	function api.Select(id, silent)
		api.Selected = id
		style(id)
		if not silent and props.OnSelect then
			task.spawn(props.OnSelect, id)
		end
	end
	for i, tab in props.Tabs do
		local b = New("TextButton", {
			Name = tab.Id,
			Size = vertical and UDim2.new(1, 0, 0, props.TabHeight or 52) or UDim2.new(0, props.TabWidth or 150, 1, 0),
			BackgroundColor3 = Colors.Panel2,
			Text = (tab.Icon and (tab.Icon .. "  ") or "") .. tab.Text,
			TextColor3 = Colors.TextDim,
			TextSize = props.TextSize or 18,
			Font = Fonts.Bold,
			TextXAlignment = vertical and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
			AutoButtonColor = false,
			LayoutOrder = i,
			Parent = frame,
		})
		Util.Corner(10, b)
		if vertical then
			New("UIPadding", { PaddingLeft = UDim.new(0, 16), Parent = b })
		end
		local stroke = Util.Stroke(Colors.Stroke, 1.5, 0.4, b)
		buttons[tab.Id] = { Button = b, Stroke = stroke, Color = tab.Color }
		b.MouseEnter:Connect(function()
			if api.Selected ~= tab.Id then
				Tween(b, 0.1, { BackgroundColor3 = Colors.Panel3 })
			end
		end)
		b.MouseLeave:Connect(function()
			if api.Selected ~= tab.Id then
				Tween(b, 0.1, { BackgroundColor3 = Colors.Panel2 })
			end
		end)
		b.Activated:Connect(function()
			Sound.Play("Click")
			api.Select(tab.Id)
		end)
		local function makeBadge(text, color)
			local badge = Util.Label({
				Text = text,
				Size = UDim2.fromOffset(0, 22),
				AutomaticSize = Enum.AutomaticSize.X,
				Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 0,
				BackgroundColor3 = color or Colors.Red,
				TextSize = 12,
				Font = Fonts.Black,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = b,
			})
			Util.Round(badge)
			New("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = badge })
			buttons[tab.Id].Badge = badge
			return badge
		end
		buttons[tab.Id].MakeBadge = makeBadge
		if tab.Badge then
			makeBadge(tab.Badge, tab.BadgeColor)
		end
	end
	-- Set (or clear with nil) the small badge on the right of a tab.
	function api.SetBadge(id, text: string?, color: Color3?, textColor: Color3?)
		local b = buttons[id]
		if not b then
			return
		end
		if not text then
			if b.Badge then
				b.Badge.Visible = false
			end
			return
		end
		local badge = b.Badge or b.MakeBadge(text, color)
		badge.Text = text
		badge.Visible = true
		if color then
			badge.BackgroundColor3 = color
		end
		badge.TextColor3 = textColor or Colors.Text
	end
	api.Frame = frame
	api.Buttons = buttons
	return api
end

-- Section header with a gold underline.
function Components.Header(props)
	local frame = New("Frame", {
		Size = props.Size or UDim2.fromOffset(600, 60),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Parent = props.Parent,
	})
	local title = Util.Label({
		Text = props.Text,
		Size = UDim2.new(1, 0, 0, 44),
		TextSize = props.TextSize or 40,
		Font = Fonts.Black,
		Parent = frame,
	})
	Util.Gradient({ Colors.White, Colors.GoldLight }, 90, title)
	if props.Subtitle then
		Util.Label({
			Text = props.Subtitle,
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(2, 44),
			TextSize = 16,
			Font = Fonts.Medium,
			TextColor3 = Colors.TextDim,
			Parent = frame,
		})
	end
	return frame, title
end

return Components
