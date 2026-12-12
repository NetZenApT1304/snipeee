--[[
	Leaderboard
	Global top 50 by ranked RP or by chip count, with podium styling for the
	top three and your own row highlighted.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Ranks = require(Shared.Ranks)

local UI = script.Parent.Parent.UI
local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local AvatarView = require(UI.AvatarView)

local ScreenBase = require(script.Parent.ScreenBase)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Leaderboard = {}

local PODIUM = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(210, 220, 235), Color3.fromRGB(215, 140, 80) }

function Leaderboard.new(ctx)
	local screen = ScreenBase.new(ctx, "Leaderboard")
	local frame = screen.Frame
	local State = ctx.State
	local me = Players.LocalPlayer
	screen.AddHeader("RANKINGS", "The best players in the club")

	local board = nil
	local mode = "Rating"

	local panel = Components.Panel({ Size = UDim2.fromOffset(1100, 640), Position = UDim2.fromOffset(800, 216), AnchorPoint = Vector2.new(0.5, 0), Parent = frame })
	local list = New("ScrollingFrame", {
		Size = UDim2.new(1, -40, 1, -70), Position = UDim2.fromOffset(20, 56), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = panel,
	})
	Util.List(Enum.FillDirection.Vertical, 6, list)
	-- column headers
	local function col(text, x, w, align)
		Util.Label({ Text = text, Size = UDim2.fromOffset(w, 20), Position = UDim2.fromOffset(x, 22), TextXAlignment = align or Enum.TextXAlignment.Left, TextSize = 13, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = panel })
	end
	col("#", 40, 60)
	col("PLAYER", 160, 300)
	local valueCol = Util.Label({ Text = "RATING", Size = UDim2.fromOffset(300, 20), Position = UDim2.new(1, -50, 0, 22), AnchorPoint = Vector2.new(1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = panel })

	local function render()
		Util.Clear(list)
		valueCol.Text = mode == "Rating" and "RATING" or "CHIPS"
		if not board then
			Util.Label({ Text = "Loading...", Size = UDim2.new(1, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = list })
			return
		end
		local entries = board[mode] or {}
		if #entries == 0 then
			Util.Label({ Text = "No entries yet - be the first!", Size = UDim2.new(1, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = list })
		end
		for i, e in entries do
			local isMe = e.UserId == me.UserId
			local podium = PODIUM[e.Rank]
			local row = New("Frame", { Size = UDim2.new(1, -12, 0, 64), BackgroundColor3 = isMe and Color3.fromRGB(40, 50, 90) or Colors.Panel2, LayoutOrder = i, Parent = list })
			Util.Corner(12, row)
			if podium then
				Util.Gradient({ Util.Shade(podium, -0.55), Colors.Panel2 }, 0, row)
				Util.Stroke(podium, 1.5, 0.3, row)
			elseif isMe then
				Util.Stroke(Colors.Blue, 2, 0, row)
			end
			local rankLabel = Util.Label({
				Text = podium and ({ "🥇", "🥈", "🥉" })[e.Rank] or ("#" .. e.Rank), Size = UDim2.fromOffset(80, 64), Position = UDim2.fromOffset(10, 0),
				TextXAlignment = Enum.TextXAlignment.Center, TextSize = podium and 32 or 20, Font = Fonts.Black, TextColor3 = podium or Colors.TextDim, Parent = row,
			})
			local _r = rankLabel
			AvatarView.new(row, 48, { UserId = e.UserId, Name = e.Name, Position = UDim2.fromOffset(100, 8), ZIndex = 3 })
			Util.Label({ Text = e.Name .. (isMe and "  (you)" or ""), Size = UDim2.fromOffset(400, 28), Position = UDim2.fromOffset(164, 8), TextSize = 20, Font = Fonts.Black, Parent = row })
			if mode == "Rating" then
				local rank = Ranks.Get(e.Value)
				Util.Label({ Text = rank.Icon .. " " .. rank.Display, Size = UDim2.fromOffset(300, 20), Position = UDim2.fromOffset(164, 36), TextSize = 14, Font = Fonts.Bold, TextColor3 = rank.Color, Parent = row })
			end
			Util.Label({
				Text = mode == "Rating" and (Format.Commas(e.Value) .. " RP") or (Config.CurrencyIcon .. " " .. Format.Commas(e.Value)), Size = UDim2.fromOffset(300, 64),
				Position = UDim2.new(1, -24, 0, 0), AnchorPoint = Vector2.new(1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 22, Font = Fonts.Black,
				TextColor3 = mode == "Rating" and Colors.Text or Colors.Gold, Parent = row,
			})
			row.BackgroundTransparency = 1
			Tween(row, 0.25, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, math.min(i, 20) * 0.02)
		end
	end

	local tabs = Components.Tabs({
		Parent = frame,
		Position = UDim2.fromOffset(1560 - 316, 112),
		Size = UDim2.fromOffset(316, 52),
		TabWidth = 150,
		Tabs = { { Id = "Rating", Text = "RANKED", Icon = "♛" }, { Id = "Chips", Text = "RICHEST", Icon = Config.CurrencyIcon } },
		OnSelect = function(id)
			mode = id
			render()
		end,
	})

	function screen.OnShow()
		tabs.Select(mode, true)
		render()
		task.spawn(function()
			local res = State.Invoke("GetLeaderboard")
			if res and res.Rating then
				board = res
				if screen.Visible then
					render()
				end
			end
		end)
	end
	return screen
end

return Leaderboard
