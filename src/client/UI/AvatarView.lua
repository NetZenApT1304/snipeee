--[[
	AvatarView
	Circular headshot (or initials for bots) wrapped in a cosmetic frame.
	Spinning frames animate their gradient; Mythic frames get a crown.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopCatalog = require(Shared.ShopCatalog)

local Theme = require(script.Parent.Theme)
local Util = require(script.Parent.Util)

local New = Util.New

local AvatarView = {}

local thumbCache = {}
local spinning = setmetatable({}, { __mode = "k" })

RunService.RenderStepped:Connect(function(dt)
	for grad in spinning do
		if grad.Parent then
			grad.Rotation = (grad.Rotation + dt * 90) % 360
		else
			spinning[grad] = nil
		end
	end
end)

local function fetchThumb(userId: number, image: ImageLabel)
	if thumbCache[userId] then
		image.Image = thumbCache[userId]
		return
	end
	task.spawn(function()
		local ok, content = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and content then
			thumbCache[userId] = content
			if image.Parent then
				image.Image = content
			end
		end
	end)
end

--[[
	AvatarView.new(parent, size, { UserId, Name, Color, Frame (item id), ZIndex, Position, AnchorPoint })
]]
function AvatarView.new(parent: Instance?, size: number, opts)
	local z = opts.ZIndex or 5
	local holder = New("Frame", {
		Name = "Avatar",
		Size = UDim2.fromOffset(size, size),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		BackgroundColor3 = opts.Color or Theme.Colors.Panel3,
		ZIndex = z,
		Parent = parent,
	})
	Util.Round(holder)
	Util.Gradient({ Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170) }, 90, holder)

	local image = New("ImageLabel", {
		Name = "Image",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ZIndex = z + 1,
		Parent = holder,
	})
	Util.Round(image)
	local initials = Util.Label({
		Name = "Initials",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = math.floor(size * 0.4),
		Font = Theme.Fonts.Black,
		ZIndex = z + 1,
		Text = "",
		Parent = holder,
	})
	New("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1, Parent = initials })

	local ring = New("Frame", {
		Name = "Ring",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = z + 2,
		Parent = holder,
	})
	Util.Round(ring)
	local stroke = New("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), Parent = ring })
	local crown

	local api = { Instance = holder }

	function api.SetFrame(frameId: string?)
		local item = ShopCatalog.Get(frameId or "") or ShopCatalog.Get(ShopCatalog.Defaults.Frame)
		local d = item.Data
		stroke.Thickness = math.max(2, (d.Thickness or 3) * size / 80)
		for _, c in stroke:GetChildren() do
			c:Destroy()
		end
		local grad = Util.Gradient(d.Colors, 45, stroke)
		if d.Spin then
			spinning[grad] = true
		end
		if crown then
			crown:Destroy()
			crown = nil
		end
		if d.Crown then
			crown = Util.Label({
				Text = "👑",
				Size = UDim2.fromOffset(size * 0.5, size * 0.5),
				Position = UDim2.new(0.5, 0, 0, -size * 0.18),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = math.floor(size * 0.38),
				Rotation = -12,
				ZIndex = z + 4,
				Parent = holder,
			})
		end
	end

	function api.SetUser(userId: number?, name: string?, color: Color3?)
		if userId and userId > 0 then
			image.Visible = true
			initials.Visible = false
			holder.BackgroundColor3 = Theme.Colors.Panel3
			fetchThumb(userId, image)
		else
			image.Visible = false
			initials.Visible = true
			local n = name or "?"
			-- first letter + the next capital ("LuckyLou" -> "LL") or the start of the next word
			local second = string.match(n, "^.[^%s_]-(%u)") or string.match(n, "[%s_](%w)") or ""
			initials.Text = string.upper(string.sub(n, 1, 1) .. second)
			initials.Text = string.sub(initials.Text, 1, 2)
			holder.BackgroundColor3 = color or Theme.Colors.Panel3
		end
	end

	api.SetUser(opts.UserId, opts.Name, opts.Color)
	api.SetFrame(opts.Frame)
	return api
end

return AvatarView
