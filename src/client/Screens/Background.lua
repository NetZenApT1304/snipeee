--[[
	Background
	Full-screen animated backdrop: deep gradient, drifting card suits,
	slow light sweeps and a vignette. Two moods: "menu" and "table".
]]

local RunService = game:GetService("RunService")

local Theme = require(script.Parent.Parent.UI.Theme)
local Util = require(script.Parent.Parent.UI.Util)

local New, Tween = Util.New, Util.Tween

local Background = {}

function Background.new(gui: ScreenGui)
	local root = New("Frame", {
		Name = "Background",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = -10,
		Parent = gui,
	})
	local grad = Util.Gradient({ Color3.fromRGB(26, 20, 48), Color3.fromRGB(10, 12, 22), Color3.fromRGB(6, 18, 22) }, 135, root)

	-- soft coloured glows
	local glows = {}
	for i, c in { Color3.fromRGB(120, 60, 255), Color3.fromRGB(255, 170, 40), Color3.fromRGB(30, 200, 160) } do
		local g = New("Frame", {
			Size = UDim2.fromScale(0.7, 0.9),
			Position = UDim2.fromScale(({ 0.1, 0.85, 0.5 })[i], ({ 0.2, 0.75, 1.1 })[i]),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = c,
			BackgroundTransparency = 0,
			ZIndex = -9,
			Parent = root,
		})
		Util.Round(g)
		Util.Gradient(
			{ c, c },
			0,
			g,
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(1, 1) })
		)
		table.insert(glows, g)
	end

	local suitsLayer = New("Frame", {
		Name = "Suits",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = -8,
		Parent = root,
	})
	local suits = {}
	local symbols = { "♠", "♥", "♦", "♣" }
	for i = 1, 26 do
		local size = math.random(30, 110)
		local l = Util.Label({
			Text = symbols[(i % 4) + 1],
			Size = UDim2.fromOffset(size, size),
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = size,
			TextColor3 = (i % 4 == 1 or i % 4 == 2) and Color3.fromRGB(255, 90, 110) or Color3.fromRGB(180, 190, 255),
			TextTransparency = 0.9 - math.random() * 0.05,
			Font = Theme.Fonts.Black,
			ZIndex = -8,
			Parent = suitsLayer,
		})
		table.insert(suits, {
			Label = l,
			X = math.random(),
			Y = math.random(),
			Speed = 0.004 + math.random() * 0.012,
			Spin = (math.random() - 0.5) * 30,
			Sway = math.random() * math.pi * 2,
		})
	end

	-- vignette
	local vignette = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		ZIndex = -7,
		Parent = root,
	})
	Util.Gradient(
		{ Color3.new(0, 0, 0), Color3.new(0, 0, 0) },
		90,
		vignette,
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.25, 1),
			NumberSequenceKeypoint.new(0.75, 1),
			NumberSequenceKeypoint.new(1, 0.3),
		})
	)

	local t = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		for _, s in suits do
			s.Y -= s.Speed * dt
			if s.Y < -0.15 then
				s.Y = 1.15
				s.X = math.random()
			end
			s.Label.Position = UDim2.fromScale(s.X + math.sin(t * 0.4 + s.Sway) * 0.015, s.Y)
			s.Label.Rotation = (s.Label.Rotation + s.Spin * dt) % 360
		end
		grad.Rotation = 135 + math.sin(t * 0.1) * 15
		for i, g in glows do
			g.Rotation = t * (4 + i * 2)
		end
	end)

	local api = { Instance = root }
	function api.SetMood(mood: string)
		if mood == "table" then
			Tween(suitsLayer, 0.6, { Position = UDim2.fromScale(0, 0) })
			for _, s in suits do
				Tween(s.Label, 0.6, { TextTransparency = 0.97 })
			end
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 18, 14)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(10, 8, 8)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 12, 10)),
			})
		else
			for _, s in suits do
				Tween(s.Label, 0.6, { TextTransparency = 0.88 })
			end
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 20, 48)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(10, 12, 22)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(6, 18, 22)),
			})
		end
	end
	function api.Destroy()
		conn:Disconnect()
		root:Destroy()
	end
	return api
end

return Background
