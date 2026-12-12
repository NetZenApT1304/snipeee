--[[
	Util
	Tiny declarative helpers for building UI in code.
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Util = {}

-- New("Frame", { Size = ..., Parent = ... }, { child1, child2 })
function Util.New(className: string, props: { [string]: any }?, children: { Instance }?)
	local inst = Instance.new(className)
	local parent
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

-- Global speed multiplier for tweens (the "Faster animations" setting lowers it).
Util.TimeScale = 1

function Util.Tween(inst: Instance, time: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, delay: number?)
	time *= Util.TimeScale
	delay = delay and delay * Util.TimeScale
	local info = TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out, 0, false, delay or 0)
	local tween = TweenService:Create(inst, info, props)
	tween:Play()
	return tween
end

function Util.Corner(radius: number?, parent: Instance?)
	return Util.New("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Corner), Parent = parent })
end

function Util.Round(parent: Instance?)
	return Util.New("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

function Util.Stroke(color: Color3?, thickness: number?, transparency: number?, parent: Instance?)
	return Util.New("UIStroke", {
		Color = color or Theme.Colors.Stroke,
		Thickness = thickness or 1.5,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Util.Gradient(colors: { Color3 } | ColorSequence, rotation: number?, parent: Instance?, transparency: NumberSequence?)
	local seq
	if typeof(colors) == "ColorSequence" then
		seq = colors
	else
		local list = colors :: { Color3 }
		if #list == 1 then
			seq = ColorSequence.new(list[1])
		else
			local kps = {}
			for i, c in list do
				table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#list - 1), c))
			end
			seq = ColorSequence.new(kps)
		end
	end
	return Util.New("UIGradient", {
		Color = seq,
		Rotation = rotation or 90,
		Transparency = transparency,
		Parent = parent,
	})
end

function Util.Padding(px: number, parent: Instance?)
	local u = UDim.new(0, px)
	return Util.New("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u, Parent = parent })
end

function Util.List(direction: Enum.FillDirection?, padding: number?, parent: Instance?, halign: Enum.HorizontalAlignment?, valign: Enum.VerticalAlignment?)
	return Util.New("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, padding or 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		Parent = parent,
	})
end

function Util.Label(props)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Theme.Fonts.Bold,
		TextColor3 = Theme.Colors.Text,
		TextSize = 18,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = false,
	}
	for k, v in props do
		defaults[k] = v
	end
	return Util.New("TextLabel", defaults)
end

-- Lightens (positive) or darkens (negative) a colour.
function Util.Shade(color: Color3, amount: number): Color3
	if amount >= 0 then
		return color:Lerp(Color3.new(1, 1, 1), amount)
	end
	return color:Lerp(Color3.new(0, 0, 0), -amount)
end

function Util.Hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

-- Destroys every child except layout objects / named keepers.
function Util.Clear(parent: Instance, keep: { [string]: boolean }?)
	for _, child in parent:GetChildren() do
		if not child:IsA("UIBase") and not (keep and keep[child.Name]) then
			child:Destroy()
		end
	end
end

-- Animated number for currency displays.
function Util.CountTo(label: TextLabel, from: number, to: number, duration: number, formatter: (number) -> string)
	local token = {}
	(label :: any):SetAttribute("CountToken", tostring(token))
	local tokenStr = tostring(token)
	local start = os.clock()
	task.spawn(function()
		while true do
			if label:GetAttribute("CountToken") ~= tokenStr then
				return
			end
			local t = math.clamp((os.clock() - start) / duration, 0, 1)
			local eased = 1 - (1 - t) ^ 3
			label.Text = formatter(from + (to - from) * eased)
			if t >= 1 then
				break
			end
			task.wait()
		end
	end)
end

return Util
