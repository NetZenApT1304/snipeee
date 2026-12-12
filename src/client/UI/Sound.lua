--[[
	Sound
	All UI sounds in one place. Swap the ids for your own uploaded audio.
	Built-in rbxasset sounds are used as safe defaults.
]]

local SoundService = game:GetService("SoundService")

local Sound = {}

Sound.Enabled = true

local IDS = {
	Click = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.25, Pitch = 1.6 },
	Hover = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.06, Pitch = 2.4 },
	Deal = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.35, Pitch = 1.5 },
	Flip = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.3, Pitch = 1.9 },
	Chip = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5, Pitch = 1.3 },
	Check = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.45, Pitch = 0.8 },
	Fold = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.2, Pitch = 0.8 },
	AllIn = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.45, Pitch = 0.6 },
	Turn = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.4, Pitch = 1.1 },
	Tick = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.3, Pitch = 2 },
	Win = { Id = "rbxasset://sounds/victory.wav", Volume = 0.45, Pitch = 1 },
	Purchase = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5, Pitch = 1.3 },
	Error = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, Pitch = 0.5 },
	Notify = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.3, Pitch = 1.2 },
}

local cache = {}

local function get(name)
	if cache[name] then
		return cache[name]
	end
	local def = IDS[name]
	if not def then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "UI_" .. name
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.PlaybackSpeed = def.Pitch
	s.Parent = SoundService
	cache[name] = s
	return s
end

function Sound.Play(name: string, pitchJitter: number?)
	if not Sound.Enabled then
		return
	end
	local s = get(name)
	if not s then
		return
	end
	pcall(function()
		if pitchJitter then
			local def = IDS[name]
			s.PlaybackSpeed = def.Pitch * (1 + (math.random() - 0.5) * pitchJitter)
		end
		SoundService:PlayLocalSound(s)
	end)
end

return Sound
