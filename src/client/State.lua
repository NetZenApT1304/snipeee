--[[
	State
	Client-side store: profile data, table snapshot, queue status.
	Screens subscribe to signals instead of talking to remotes directly.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Signal)

local State = {}

State.Data = nil
State.Table = nil
State.Queue = { InQueue = false }

State.DataChanged = Signal.new() -- (data, previous)
State.TableChanged = Signal.new() -- (snapshot)
State.TableEvent = Signal.new() -- (name, data)
State.QueueChanged = Signal.new() -- (queue)
State.MatchResult = Signal.new() -- (result)
State.LeftTable = Signal.new() -- (info)
State.Notify = Signal.new() -- (text, kind)

function State.Invoke(name: string, ...)
	local args = table.pack(...)
	local ok, result = pcall(function()
		return Remotes.Function(name):InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not ok then
		warn("[State] " .. name .. " failed:", result)
		return { Ok = false, Error = "Connection problem, try again." }
	end
	return result
end

function State.Fire(name: string, ...)
	Remotes.Event(name):FireServer(...)
end

function State.Owns(itemId: string): boolean
	return State.Data ~= nil and State.Data.Owned[itemId] == true
end

function State.Equipped(category: string): string?
	return State.Data and State.Data.Equipped[category]
end

function State.Setting(key: string): any
	return State.Data and State.Data.Settings and State.Data.Settings[key]
end

function State.SetSetting(key: string, value: any)
	if State.Data then
		State.Data.Settings[key] = value
		State.Invoke("UpdateSettings", { [key] = value })
		State.DataChanged:Fire(State.Data, State.Data)
	end
end

function State.Init()
	Remotes.Event("DataUpdate").OnClientEvent:Connect(function(snap)
		local prev = State.Data
		State.Data = snap
		State.DataChanged:Fire(snap, prev)
	end)
	Remotes.Event("TableState").OnClientEvent:Connect(function(snap)
		State.Table = snap
		State.TableChanged:Fire(snap)
	end)
	Remotes.Event("TableEvent").OnClientEvent:Connect(function(name, data)
		State.TableEvent:Fire(name, data)
	end)
	Remotes.Event("QueueUpdate").OnClientEvent:Connect(function(q)
		State.Queue = q
		State.QueueChanged:Fire(q)
	end)
	Remotes.Event("MatchResult").OnClientEvent:Connect(function(result)
		State.MatchResult:Fire(result)
	end)
	Remotes.Event("LeftTable").OnClientEvent:Connect(function(info)
		State.Table = nil
		State.LeftTable:Fire(info)
	end)
	Remotes.Event("Notify").OnClientEvent:Connect(function(n)
		State.Notify:Fire(n.Text, n.Kind)
	end)
	-- initial pull (in case DataUpdate fired before we connected)
	task.spawn(function()
		for _ = 1, 30 do
			local snap = State.Invoke("GetData")
			if snap and snap.Chips then
				local prev = State.Data
				State.Data = snap
				State.DataChanged:Fire(snap, prev)
				return
			end
			task.wait(1)
		end
	end)
end

return State
