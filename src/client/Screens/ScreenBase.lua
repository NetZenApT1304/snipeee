--[[
	ScreenBase
	Shared show/hide transitions for screens. Menu screens are CanvasGroups so
	the whole page can fade as one; the table uses a plain Frame for speed.
]]

local Util = require(script.Parent.Parent.UI.Util)
local Components = require(script.Parent.Parent.UI.Components)
local Theme = require(script.Parent.Parent.UI.Theme)

local New, Tween = Util.New, Util.Tween

local ScreenBase = {}

function ScreenBase.new(ctx, name: string, plain: boolean?)
	local frame
	if plain then
		frame = New("Frame", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = ctx.Layers.Screens,
		})
	else
		frame = New("CanvasGroup", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			GroupTransparency = 1,
			Visible = false,
			Parent = ctx.Layers.Screens,
		})
	end
	local screen = { Name = name, Frame = frame, Visible = false, Ctx = ctx }

	function screen.Show(params)
		screen.Visible = true
		frame.Visible = true
		frame.Position = UDim2.fromOffset(0, 24)
		Tween(frame, 0.35, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint)
		if not plain then
			frame.GroupTransparency = 1
			Tween(frame, 0.3, { GroupTransparency = 0 })
		end
		if screen.OnShow then
			screen.OnShow(params or {})
		end
	end

	function screen.Hide()
		screen.Visible = false
		if screen.OnHide then
			screen.OnHide()
		end
		if not plain then
			Tween(frame, 0.2, { GroupTransparency = 1 })
		end
		Tween(frame, 0.2, { Position = UDim2.fromOffset(0, -16) })
		task.delay(0.21, function()
			if not screen.Visible then
				frame.Visible = false
			end
		end)
	end

	-- Standard page header with a back button.
	function screen.AddHeader(title: string, subtitle: string?, back: string?)
		Components.IconButton({
			Icon = "←",
			Size = UDim2.fromOffset(56, 56),
			Position = UDim2.fromOffset(40, 104),
			TextSize = 28,
			Parent = frame,
			OnClick = function()
				ctx.Router.Go(back or "Home")
			end,
		})
		local header = Components.Header({
			Text = title,
			Subtitle = subtitle,
			Size = UDim2.fromOffset(900, 70),
			Position = UDim2.fromOffset(112, 100),
			Parent = frame,
		})
		return header
	end

	local _ = Theme
	return screen
end

return ScreenBase
