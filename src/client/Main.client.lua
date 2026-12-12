--[[
	Main (client entry point)
	Builds the ScreenGui, a 1600x900 scaled canvas with layers, all screens
	and the router, then wires global events (table joins, results, toasts).
]]

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local Client = script.Parent
local UI = Client:WaitForChild("UI")
local Screens = Client:WaitForChild("Screens")

local Theme = require(UI.Theme)
local Util = require(UI.Util)
local Components = require(UI.Components)
local Toast = require(UI.Toast)
local Sound = require(UI.Sound)
local CardView = require(UI.CardView)
local State = require(Client:WaitForChild("State"))

local New, Tween = Util.New, Util.Tween
local Colors, Fonts = Theme.Colors, Theme.Fonts

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Pure UI game: hide the default CoreGui clutter (chat stays).
for _, t in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(t, false)
	end)
end
pcall(function()
	StarterGui:SetCore("ResetButtonCallback", false)
end)

local gui = New("ScreenGui", {
	Name = "AcesHigh",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	Parent = playerGui,
})

local Background = require(Screens.Background)
local background = Background.new(gui)

-- Canvas scaled to fit the screen ---------------------------------------------------
local canvas = New("Frame", {
	Name = "Canvas",
	Size = UDim2.fromOffset(Theme.CanvasSize.X, Theme.CanvasSize.Y),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
	Parent = gui,
})
local canvasScale = New("UIScale", { Parent = canvas })
local function rescale()
	local vp = gui.AbsoluteSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end
	canvasScale.Scale = math.min(vp.X / Theme.CanvasSize.X, vp.Y / Theme.CanvasSize.Y)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
rescale()

local function layer(name, z)
	return New("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z, Parent = canvas })
end
local layers = {
	Screens = layer("Screens", 1),
	Top = layer("Top", 50),
	Overlay = layer("Overlay", 200),
	Effects = layer("Effects", 400),
	Toasts = layer("Toasts", 500),
	Loading = layer("Loading", 600),
}

Toast.Init(layers.Toasts)
State.Init()

local Modals = require(Screens.Modals)
local loading = Modals.Loading(layers.Loading)

-- Router ------------------------------------------------------------------------------
local Router = { Current = nil, Screens = {} }

local ctx = {
	Gui = gui,
	Canvas = canvas,
	Layers = layers,
	State = State,
	Router = Router,
	Toast = Toast,
	Background = background,
	ShowLoading = loading.Show,
	HideLoading = loading.Hide,
}
function ctx.OpenSettings()
	Modals.Settings(ctx)
end
function ctx.OpenDaily()
	Modals.Daily(ctx)
end

local topBar = require(Screens.TopBar).new(ctx)

function Router.Go(name: string, params)
	local target = Router.Screens[name]
	if not target then
		return
	end
	-- You can't wander the menus while seated; the table is home until you leave.
	if name ~= "Table" and State.Table and Router.Current == "Table" then
		return
	end
	if Router.Current == name then
		if target.OnShow then
			target.OnShow(params or {})
		end
		return
	end
	local prev = Router.Screens[Router.Current]
	if prev then
		prev.Hide()
	end
	Router.Current = name
	topBar.SetVisible(name ~= "Table")
	target.Show(params)
end

for _, name in { "Home", "Casual", "Competitive", "Shop", "Profile", "Leaderboard", "Table" } do
	local ok, result = pcall(function()
		return require(Screens:WaitForChild(name)).new(ctx)
	end)
	if ok then
		Router.Screens[name] = result
	else
		warn("[Client] failed to build screen " .. name .. ": " .. tostring(result))
	end
end

-- Global queue pill (visible while searching on other screens) -----------------------
local queuePill = New("Frame", {
	Size = UDim2.fromOffset(420, 56), Position = UDim2.new(0.5, 0, 1, -20), AnchorPoint = Vector2.new(0.5, 1),
	BackgroundColor3 = Color3.fromRGB(46, 26, 80), Visible = false, ZIndex = 300, Parent = layers.Overlay,
})
Util.Round(queuePill)
Util.Stroke(Colors.Gold, 2, 0.1, queuePill)
local queueText = Util.Label({ Text = "", Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(24, 0), TextSize = 17, Font = Fonts.Black, ZIndex = 301, Parent = queuePill })
Components.Button({
	Text = "CANCEL", Size = UDim2.fromOffset(110, 38), Position = UDim2.new(1, -10, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Color = Colors.Red, TextSize = 15, Depth = 3, ZIndex = 302, Parent = queuePill,
	OnClick = function()
		State.Invoke("CancelQueue")
	end,
})
State.QueueChanged:Connect(function(q)
	local show = q.InQueue and Router.Current ~= "Competitive"
	queuePill.Visible = show == true
	if q.InQueue then
		queueText.Text = string.format("⚔ Searching...  %s   •   %d/%d", Format.Time(q.Elapsed or 0), q.Count or 1, q.Needed or 6)
	end
	if q.MatchFound then
		queuePill.Visible = false
		Toast.Show("Match found! Shuffle up and deal.", "success")
	end
end)

-- Global wiring -------------------------------------------------------------------------
State.TableChanged:Connect(function()
	if Router.Current ~= "Table" then
		loading.Hide()
		Router.Go("Table")
	end
end)

State.LeftTable:Connect(function(info)
	if info and info.Reason and info.Reason ~= "forfeit" then
		Toast.Show(info.Reason, "info")
	end
	-- State.Table is already cleared, so the router lets us leave the table screen.
	if Router.Current == "Table" then
		Router.Go(info and info.Reason == "forfeit" and "Competitive" or "Casual")
	end
end)

State.MatchResult:Connect(function(result)
	-- The server has detached us from the table; drop the table view.
	State.Table = nil
	if Router.Current == "Table" then
		Router.Go("Competitive")
	end
	Modals.Results(ctx, result)
end)

State.Notify:Connect(function(text, kind)
	Toast.Show(text, kind)
end)

local first = true
State.DataChanged:Connect(function(data)
	if not data then
		return
	end
	Sound.Enabled = data.Settings.Sound ~= false
	CardView.FourColor = data.Settings.FourColor == true
	Util.TimeScale = data.Settings.FastAnimations == true and 0.6 or 1
	if first then
		first = false
		loading.Hide()
		if not data.AtTable then
			Router.Go("Home")
		end
		if data.Daily and data.Daily.CanClaim then
			task.delay(1.2, function()
				if Router.Current == "Home" then
					Modals.Daily(ctx)
				end
			end)
		end
	end
end)

-- Splash while the profile loads
loading.Show("Shuffling the deck...")
topBar.SetVisible(false)

local _ = { Config, Tween }
