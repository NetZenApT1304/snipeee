--[[
	Leaderboard
	Global top 50 by ranked RP or by chip count. The top three stand on a
	podium, your own standing is summarised in its own card (and pinned at the
	bottom of the list), and everyone else is listed with rank badges.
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
local Competitive = require(script.Parent.Competitive)

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local Leaderboard = {}

local PODIUM = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(210, 220, 235), Color3.fromRGB(215, 140, 80) }
local MEDALS = { "🥇", "🥈", "🥉" }
local ME_COLOR = Color3.fromRGB(72, 142, 255)

function Leaderboard.new(ctx)
	local screen = ScreenBase.new(ctx, "Leaderboard")
	local frame = screen.Frame
	local State = ctx.State
	local me = Players.LocalPlayer
	screen.AddHeader("RANKINGS", "The best players in the club")

	local board = nil
	local mode = "Rating"

	local function valueText(v)
		if mode == "Rating" then
			return Format.Commas(v) .. " RP"
		end
		return Config.CurrencyIcon .. " " .. Format.Commas(v)
	end
	local function valueColor()
		return mode == "Rating" and Colors.Text or Colors.Gold
	end

	-- Layout ---------------------------------------------------------------------------------
	local podiumPanel = Components.Panel({ Size = UDim2.fromOffset(500, 430), Position = UDim2.fromOffset(40, 196), Clip = true, Parent = frame })
	local podiumBody = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = podiumPanel })
	local standPanel = Components.Panel({ Size = UDim2.fromOffset(500, 218), Position = UDim2.fromOffset(40, 642), Clip = true, Parent = frame })
	local standBody = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = standPanel })

	local listPanel = Components.Panel({ Size = UDim2.fromOffset(1004, 664), Position = UDim2.fromOffset(556, 196), Parent = frame })
	local listTitle = Util.Label({ Text = "TOP 50", Size = UDim2.fromOffset(400, 26), Position = UDim2.fromOffset(24, 16), TextSize = 18, Font = Fonts.Black, Parent = listPanel })
	local listSub = Util.Label({ Text = "", Size = UDim2.fromOffset(500, 18), Position = UDim2.fromOffset(24, 42), TextSize = 13, Font = Fonts.Medium, TextColor3 = Colors.TextMuted, Parent = listPanel })
	local function col(text, x, w, align)
		return Util.Label({
			Text = text, Size = UDim2.fromOffset(w, 18), Position = UDim2.fromOffset(x, 76), TextXAlignment = align or Enum.TextXAlignment.Left,
			TextSize = 12, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = listPanel,
		})
	end
	col("RANK", 30, 70, Enum.TextXAlignment.Center)
	col("PLAYER", 120, 300)
	local tierCol = col("TIER", 520, 200)
	local valueCol = col("RATING", 744, 220, Enum.TextXAlignment.Right)
	New("Frame", { Size = UDim2.new(1, -40, 0, 1), Position = UDim2.fromOffset(20, 100), BackgroundColor3 = Colors.Stroke, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = listPanel })
	local list = New("ScrollingFrame", {
		Size = UDim2.new(1, -28, 1, -196), Position = UDim2.fromOffset(20, 110), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		ScrollBarImageColor3 = Colors.StrokeLight, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = listPanel,
	})
	Util.List(Enum.FillDirection.Vertical, 6, list)
	New("UIPadding", { PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6), Parent = list })
	-- your row, pinned under the list
	local pinned = New("Frame", { Size = UDim2.new(1, -40, 0, 64), Position = UDim2.new(0, 20, 1, -78), BackgroundTransparency = 1, Parent = listPanel })

	-- Pieces ---------------------------------------------------------------------------------
	local function rankBadge(parent, rank, size)
		local podium = PODIUM[rank]
		local b = Util.Label({
			Text = tostring(rank), Size = UDim2.fromOffset(size, size), BackgroundTransparency = podium and 0 or 0.2,
			BackgroundColor3 = podium or Color3.fromRGB(12, 14, 24), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = math.floor(size * (rank >= 10 and 0.4 or 0.48)), Font = Fonts.Black,
			TextColor3 = podium and Color3.fromRGB(30, 22, 10) or Colors.TextDim, ZIndex = 4, Parent = parent,
		})
		Util.Round(b)
		if podium then
			Util.Gradient({ Util.Shade(podium, 0.25), Util.Shade(podium, -0.25) }, 90, b)
		else
			Util.Stroke(Colors.Stroke, 1.5, 0.3, b)
		end
		return b
	end

	local function tierPill(parent, value, pos)
		local rank = Ranks.Get(value)
		local p = New("Frame", {
			Size = UDim2.fromOffset(150, 28), Position = pos, AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = rank.Color, BackgroundTransparency = 0.85, ZIndex = 3, Parent = parent,
		})
		Util.Round(p)
		Util.Stroke(rank.Color, 1.5, 0.45, p)
		Util.Label({
			Text = rank.Icon .. "  " .. string.upper(rank.Display), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 12, Font = Fonts.Black, TextColor3 = rank.Color, ZIndex = 4, Parent = p,
		})
		return p
	end

	local function row(parent, e, order, pinnedRow)
		local isMe = e.UserId == me.UserId
		local podium = PODIUM[e.Rank]
		local r = New("Frame", {
			Size = pinnedRow and UDim2.fromScale(1, 1) or UDim2.new(1, 0, 0, 60), BackgroundColor3 = isMe and Color3.fromRGB(30, 42, 80) or Colors.Panel2,
			LayoutOrder = order, ZIndex = 2, Parent = parent,
		})
		Util.Corner(12, r)
		if isMe then
			Util.Stroke(ME_COLOR, 2, 0.1, r)
			local bar = New("Frame", { Size = UDim2.new(0, 5, 1, -16), Position = UDim2.fromOffset(0, 8), BackgroundColor3 = ME_COLOR, BorderSizePixel = 0, ZIndex = 3, Parent = r })
			Util.Round(bar)
		elseif podium then
			Util.Gradient({ Util.Shade(podium, -0.55), Colors.Panel2 }, 0, r)
			Util.Stroke(podium, 1.5, 0.4, r)
		end
		local h = pinnedRow and 64 or 60
		local badge = rankBadge(r, e.Rank or 0, 38)
		badge.Position = UDim2.fromOffset(26, (h - 38) / 2)
		AvatarView.new(r, 44, { UserId = e.UserId, Name = e.Name, Position = UDim2.fromOffset(100, (h - 44) / 2), ZIndex = 4 })
		Util.Label({ Text = e.Name, Size = UDim2.fromOffset(330, 24), Position = UDim2.fromOffset(156, h / 2 - (isMe and 20 or 12)), TextSize = 19, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = r })
		if isMe then
			local you = Util.Label({
				Text = "YOU", Size = UDim2.fromOffset(44, 18), Position = UDim2.fromOffset(156, h / 2 + 6), BackgroundTransparency = 0, BackgroundColor3 = ME_COLOR,
				TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, Font = Fonts.Black, ZIndex = 3, Parent = r,
			})
			Util.Round(you)
		end
		if mode == "Rating" then
			tierPill(r, e.Value, UDim2.fromOffset(500, h / 2))
		end
		Util.Label({
			Text = valueText(e.Value), Size = UDim2.fromOffset(260, h), Position = UDim2.new(1, -24, 0, 0), AnchorPoint = Vector2.new(1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 21, Font = Fonts.Black, TextColor3 = valueColor(), ZIndex = 3, Parent = r,
		})
		return r
	end

	local function podiumStand(e, place, x, w, standH, avatarSize)
		local color = PODIUM[place]
		local baseY = 410
		-- the stand block
		local stand = New("Frame", {
			Size = UDim2.fromOffset(w, standH), Position = UDim2.fromOffset(x, baseY - standH), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = podiumBody,
		})
		Util.Corner(14, stand)
		Util.Gradient({ Util.Shade(color, -0.35), Util.Shade(color, -0.8) }, 90, stand)
		Util.Stroke(color, 1.5, 0.35, stand)
		Util.Label({
			Text = tostring(place), Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 8), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 54, Font = Fonts.Black, TextColor3 = color, TextTransparency = 0.25, ZIndex = 3, Parent = stand,
		})
		local cx = x + w / 2
		local top = baseY - standH
		if not e then
			Util.Label({ Text = "—", Size = UDim2.fromOffset(w, 30), Position = UDim2.fromOffset(x, top - 44), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = podiumBody })
			return
		end
		-- value inside the stand
		Util.Label({
			Text = valueText(e.Value), Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 72), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 16, Font = Fonts.Black, TextColor3 = mode == "Rating" and Colors.White or Colors.Gold, ZIndex = 3, Parent = stand,
		})
		if mode == "Rating" then
			local rk = Ranks.Get(e.Value)
			Util.Label({
				Text = rk.Display, Size = UDim2.new(1, -10, 0, 16), Position = UDim2.fromOffset(5, 96), TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 12, Font = Fonts.Bold, TextColor3 = rk.Color, ZIndex = 3, Parent = stand,
			})
		end
		-- name + avatar above the stand
		Util.Label({
			Text = e.Name, Size = UDim2.fromOffset(w + 20, 22), Position = UDim2.fromOffset(x - 10, top - 30), TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 16, Font = Fonts.Black, TextColor3 = e.UserId == me.UserId and ME_COLOR or Colors.Text, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = podiumBody,
		})
		local avTop = top - 36 - avatarSize
		local glow = New("Frame", {
			Size = UDim2.fromOffset(avatarSize + 40, avatarSize + 40), Position = UDim2.fromOffset(cx, avTop + avatarSize / 2), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = color, BackgroundTransparency = 0.85, ZIndex = 2, Parent = podiumBody,
		})
		Util.Round(glow)
		AvatarView.new(podiumBody, avatarSize, { UserId = e.UserId, Name = e.Name, Position = UDim2.fromOffset(cx, avTop), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 4 })
		local ring = New("Frame", {
			Size = UDim2.fromOffset(avatarSize + 6, avatarSize + 6), Position = UDim2.fromOffset(cx, avTop + avatarSize / 2), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1, ZIndex = 6, Parent = podiumBody,
		})
		Util.Round(ring)
		Util.Stroke(color, 3, 0, ring)
		Util.Label({
			Text = place == 1 and "♛" or MEDALS[place], Size = UDim2.fromOffset(60, 40), Position = UDim2.fromOffset(cx, avTop - 6), AnchorPoint = Vector2.new(0.5, 1),
			TextXAlignment = Enum.TextXAlignment.Center, TextSize = place == 1 and 40 or 28, Font = Fonts.Black, TextColor3 = color, ZIndex = 7, Parent = podiumBody,
		})
	end

	local function renderPodium(entries)
		Util.Clear(podiumBody)
		local glow = New("Frame", { Size = UDim2.fromScale(1, 0.7), BackgroundColor3 = mode == "Rating" and PODIUM[1] or Colors.Gold, BackgroundTransparency = 0.9, BorderSizePixel = 0, Parent = podiumBody })
		Util.Gradient({ Colors.White, Colors.White }, 90, glow, NumberSequence.new(0, 1))
		Util.Label({ Text = mode == "Rating" and "TOP OF THE LADDER" or "HIGH ROLLERS", Size = UDim2.fromOffset(300, 22), Position = UDim2.fromOffset(24, 18), TextSize = 16, Font = Fonts.Black, TextColor3 = Colors.TextDim, Parent = podiumBody })
		local byRank = {}
		for _, e in entries do
			if e.Rank and e.Rank <= 3 then
				byRank[e.Rank] = e
			end
		end
		podiumStand(byRank[2], 2, 28, 140, 130, 78)
		podiumStand(byRank[1], 1, 180, 140, 170, 96)
		podiumStand(byRank[3], 3, 332, 140, 110, 78)
	end

	local function renderStanding(entries)
		Util.Clear(standBody)
		local data = State.Data
		local mine, above
		for i, e in entries do
			if e.UserId == me.UserId then
				mine = e
				above = entries[i - 1]
				break
			end
		end
		local myValue = mine and mine.Value or (data and (mode == "Rating" and data.Rating or data.Chips)) or 0
		Util.Label({ Text = "YOUR STANDING", Size = UDim2.fromOffset(300, 20), Position = UDim2.fromOffset(24, 18), TextSize = 14, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = standBody })
		-- big position number
		local posBox = New("Frame", { Size = UDim2.fromOffset(130, 130), Position = UDim2.fromOffset(24, 56), BackgroundColor3 = Color3.fromRGB(12, 14, 24), BackgroundTransparency = 0.2, Parent = standBody })
		Util.Corner(16, posBox)
		Util.Stroke(mine and ME_COLOR or Colors.Stroke, 2, mine and 0.2 or 0.4, posBox)
		if mode == "Rating" then
			local holder = New("Frame", { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(65, 4), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Parent = posBox })
			Competitive.Emblem(holder, 84, myValue, 3)
			Util.Label({ Text = mine and ("#" .. mine.Rank) or "—", Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 88), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 28, Font = Fonts.Black, TextColor3 = mine and Colors.Text or Colors.TextMuted, ZIndex = 4, Parent = posBox })
		else
			Util.Label({ Text = "POSITION", Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = posBox })
			Util.Label({ Text = mine and ("#" .. mine.Rank) or "—", Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 44), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 46, Font = Fonts.Black, TextColor3 = mine and Colors.Gold or Colors.TextMuted, Parent = posBox })
		end
		-- details
		local x = 176
		Util.Label({ Text = me.DisplayName, Size = UDim2.fromOffset(300, 28), Position = UDim2.fromOffset(x, 58), TextSize = 24, Font = Fonts.Black, TextTruncate = Enum.TextTruncate.AtEnd, Parent = standBody })
		local sub = mode == "Rating" and Ranks.Get(myValue).Display or "Chip balance"
		Util.Label({
			Text = string.format('<font color="#%s">%s</font>   %s', Util.Hex(mode == "Rating" and Ranks.Get(myValue).Color or Colors.TextDim), sub, valueText(myValue)),
			RichText = true, Size = UDim2.fromOffset(300, 20), Position = UDim2.fromOffset(x, 88), TextSize = 15, Font = Fonts.Bold, TextColor3 = mode == "Rating" and Colors.Text or Colors.Gold, Parent = standBody,
		})
		local note
		if mine and mine.Rank == 1 then
			note = "👑 You're on top. Defend the crown!"
		elseif mine and above then
			local gap = math.max(1, above.Value - mine.Value)
			note = string.format("%s behind #%d %s", mode == "Rating" and (Format.Commas(gap) .. " RP") or (Config.CurrencyIcon .. " " .. Format.Commas(gap)), above.Rank, above.Name)
		else
			local last = entries[#entries]
			if last and #entries >= 50 then
				note = string.format("Reach %s to enter the top 50", valueText(last.Value + 1))
			else
				note = mode == "Rating" and "Play a ranked match to get on the board" or "Win chips to climb the board"
			end
		end
		local noteBox = New("Frame", { Size = UDim2.fromOffset(300, 64), Position = UDim2.fromOffset(x, 122), BackgroundColor3 = Color3.fromRGB(12, 14, 24), BackgroundTransparency = 0.3, Parent = standBody })
		Util.Corner(12, noteBox)
		Util.Label({ Text = mine and mine.Rank ~= 1 and "NEXT TARGET" or "TIP", Size = UDim2.new(1, -24, 0, 14), Position = UDim2.fromOffset(12, 10), TextSize = 11, Font = Fonts.Black, TextColor3 = Colors.TextMuted, Parent = noteBox })
		Util.Label({ Text = note, Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 26), TextSize = 14, Font = Fonts.Bold, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Colors.Text, Parent = noteBox })
	end

	local function message(text)
		Util.Label({ Text = text, Size = UDim2.new(1, 0, 0, 80), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = list })
	end

	local function render()
		Util.Clear(list)
		Util.Clear(pinned)
		valueCol.Text = mode == "Rating" and "RATING" or "CHIPS"
		tierCol.Visible = mode == "Rating"
		listTitle.Text = mode == "Rating" and "♛  RANKED LADDER" or Config.CurrencyIcon .. "  RICHEST PLAYERS"
		listSub.Text = mode == "Rating" and "Top 50 players by competitive rating" or "Top 50 players by chip balance"
		if not board then
			Util.Clear(podiumBody)
			Util.Clear(standBody)
			message("Loading rankings...")
			return
		end
		local entries = board[mode] or {}
		renderPodium(entries)
		renderStanding(entries)
		local shown, mine = 0, nil
		for i, e in entries do
			if e.UserId == me.UserId then
				mine = e
			end
			if (e.Rank or i) > 3 then
				shown += 1
				local r = row(list, e, i)
				r.BackgroundTransparency = 1
				Tween(r, 0.25, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, math.min(shown, 15) * 0.02)
			end
		end
		if #entries == 0 then
			message("No entries yet - be the first!")
		elseif shown == 0 then
			message("Only the podium so far. Climb in and claim #4!")
		end
		if mine then
			row(pinned, mine, 0, true)
		else
			local empty = New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(12, 14, 24), BackgroundTransparency = 0.3, Parent = pinned })
			Util.Corner(12, empty)
			Util.Stroke(Colors.Stroke, 1.5, 0.4, empty)
			Util.Label({ Text = "You're not in the top 50 yet. Keep playing to climb!", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Font = Fonts.Bold, TextColor3 = Colors.TextDim, Parent = empty })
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
