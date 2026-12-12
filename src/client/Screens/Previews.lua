--[[
	Previews
	Renders a visual preview for any cosmetic item (used by the shop and
	profile): card backs, felts, chip sets, frames, titles, emotes, effects.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cards = require(Shared.Cards)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local CardView = require(UI.CardView)
local ChipView = require(UI.ChipView)
local AvatarView = require(UI.AvatarView)

local New = Util.New
local Fonts = Theme.Fonts

local Previews = {}

-- Mini poker table drawn with a felt cosmetic.
function Previews.Felt(parent: Instance, size: Vector2, item, z: number)
	local d = item.Data
	local rail = New("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = d.Rail,
		ZIndex = z,
		Parent = parent,
	})
	Util.Round(rail)
	Util.Gradient({ Util.Shade(d.Rail, 0.25), Util.Shade(d.Rail, -0.3) }, 90, rail)
	Util.Stroke(d.RailAccent, math.max(1.5, size.X * 0.012), 0, rail)
	local felt = New("Frame", {
		Size = UDim2.new(1, -size.Y * 0.16, 1, -size.Y * 0.16),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z + 1,
		Parent = rail,
	})
	Util.Round(felt)
	New("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, d.Color2),
			ColorSequenceKeypoint.new(0.5, d.Color1),
			ColorSequenceKeypoint.new(1, d.Color2),
		}),
		Rotation = 90,
		Parent = felt,
	})
	local line = New("Frame", {
		Size = UDim2.new(1, -size.Y * 0.18, 1, -size.Y * 0.18),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = z + 2,
		Parent = felt,
	})
	Util.Round(line)
	Util.Stroke(d.RailAccent, math.max(1, size.X * 0.006), 0.55, line)
	if d.Glow then
		local glow = Util.Stroke(d.Glow, math.max(2, size.X * 0.02), 0.45, rail)
		glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	return rail, felt
end

function Previews.Render(parent: Instance, item, size: Vector2, z: number?)
	z = z or 5
	local holder = New("Frame", {
		Name = "Preview",
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		ZIndex = z,
		Parent = parent,
	})
	local cat = item.Category
	local d = item.Data
	local minDim = math.min(size.X, size.Y)
	if cat == "CardBack" then
		local h = size.Y * 0.86
		local w = h * 0.72
		local back2 = CardView.new(holder, Vector2.new(w, h), { Back = item.Id, Position = UDim2.new(0.5, -w * 0.22, 0.5, 4), Rotation = -10, ZIndex = z + 1 })
		back2:ShowBack()
		local face = CardView.new(holder, Vector2.new(w, h), { Back = item.Id, Position = UDim2.new(0.5, w * 0.22, 0.5, 0), Rotation = 8, ZIndex = z + 12 })
		face:ShowBack()
	elseif cat == "Felt" then
		Previews.Felt(holder, Vector2.new(size.X * 0.92, size.Y * 0.62), item, z + 1)
		for i = 1, 3 do
			local cv = CardView.new(holder, Vector2.new(minDim * 0.2, minDim * 0.28), {
				Position = UDim2.new(0.5, (i - 2) * minDim * 0.23, 0.5, 0),
				ZIndex = z + 6,
			})
			cv:SetCard(Cards.Make(15 - i, i))
			cv:ShowFace()
		end
	elseif cat == "ChipSet" then
		for i = 1, 5 do
			local c = ChipView.Chip(holder, minDim * 0.5, item.Id, z + i * 6)
			c.Position = UDim2.new(0.38, 0, 0.62, -(i - 1) * minDim * 0.06)
		end
		local single = ChipView.Chip(holder, minDim * 0.56, item.Id, z + 40)
		single.Position = UDim2.fromScale(0.68, 0.48)
		single.Rotation = 15
	elseif cat == "Frame" then
		local player = Players.LocalPlayer
		local s = minDim * 0.7
		AvatarView.new(holder, s, {
			UserId = player.UserId,
			Name = player.DisplayName,
			Frame = item.Id,
			Position = UDim2.fromScale(0.5, 0.52),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = z + 1,
		})
	elseif cat == "Title" then
		local plate = New("Frame", {
			Size = UDim2.new(0.92, 0, 0, minDim * 0.34),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(10, 12, 20),
			ZIndex = z + 1,
			Parent = holder,
		})
		Util.Corner(10, plate)
		Util.Stroke(d.Color1, 2, 0.3, plate)
		local l = Util.Label({
			Text = d.Text,
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextScaled = true,
			Font = Fonts.Black,
			ZIndex = z + 2,
			Parent = plate,
		})
		New("UITextSizeConstraint", { MaxTextSize = math.floor(minDim * 0.2), Parent = l })
		New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = l })
		Util.Gradient({ d.Color1, d.Color2 }, 0, l)
	elseif cat == "Emote" then
		local bubble = New("Frame", {
			Size = UDim2.fromOffset(minDim * 0.8, minDim * 0.62),
			Position = UDim2.fromScale(0.5, 0.48),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(250, 250, 255),
			ZIndex = z + 1,
			Parent = holder,
		})
		Util.Corner(18, bubble)
		local tail = New("Frame", {
			Size = UDim2.fromOffset(minDim * 0.12, minDim * 0.12),
			Position = UDim2.new(0.3, 0, 1, -minDim * 0.06),
			Rotation = 45,
			BackgroundColor3 = Color3.fromRGB(250, 250, 255),
			BorderSizePixel = 0,
			ZIndex = z,
			Parent = bubble,
		})
		local _t = tail
		Util.Label({
			Text = d.Icon,
			Size = UDim2.new(1, 0, 0.62, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = math.floor(minDim * 0.3),
			ZIndex = z + 2,
			Parent = bubble,
		})
		Util.Label({
			Text = d.Text,
			Size = UDim2.new(1, -8, 0.34, 0),
			Position = UDim2.new(0, 4, 0.6, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextScaled = true,
			TextColor3 = Color3.fromRGB(30, 30, 40),
			Font = Fonts.Black,
			ZIndex = z + 2,
			Parent = bubble,
		})
	elseif cat == "WinEffect" then
		for i = 1, 10 do
			local a = (i / 10) * math.pi * 2
			local r = minDim * (0.22 + (i % 3) * 0.08)
			Util.Label({
				Text = d.Symbols[(i % #d.Symbols) + 1],
				Size = UDim2.fromOffset(minDim * 0.2, minDim * 0.2),
				Position = UDim2.new(0.5, math.cos(a) * r, 0.5, math.sin(a) * r),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = math.floor(minDim * (0.12 + (i % 2) * 0.06)),
				TextColor3 = d.Colors[(i % #d.Colors) + 1],
				Rotation = math.deg(a),
				Font = Fonts.Black,
				ZIndex = z + 1,
				Parent = holder,
			})
		end
		Util.Label({
			Text = "WIN!",
			Size = UDim2.fromScale(1, 0.3),
			Position = UDim2.fromScale(0, 0.35),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = math.floor(minDim * 0.2),
			Font = Fonts.Black,
			TextColor3 = d.Colors[1],
			ZIndex = z + 2,
			Parent = holder,
		})
	end
	return holder
end

return Previews
