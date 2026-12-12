--[[
	Remotes
	Single source of truth for every RemoteEvent / RemoteFunction.
	The server creates them; clients wait for them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Events = {
	"DataUpdate", -- server -> client: full profile snapshot
	"Notify", -- server -> client: toast {Text, Kind}
	"TableState", -- server -> client: table snapshot (per viewer)
	"TableEvent", -- server -> client: animation/log events
	"QueueUpdate", -- server -> client: competitive queue status
	"MatchResult", -- server -> client: competitive placement summary
	"LeftTable", -- server -> client: you were removed from a table {Reason}
	"Action", -- client -> server: {Type, Amount}
	"Emote", -- client -> server: emote id
}

Remotes.Functions = {
	"GetData",
	"GetLobby", -- casual table list per stake
	"JoinCasual", -- (stakeId, buyIn)
	"LeaveTable",
	"Rebuy", -- (amount)
	"SitIn",
	"QueueCompetitive",
	"CancelQueue",
	"BuyItem",
	"EquipItem",
	"ClaimDaily",
	"ClaimBailout",
	"GetLeaderboard",
	"UpdateSettings",
	"PromptBundle",
}

local folder

local function getFolder()
	if folder then
		return folder
	end
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
		end
		for _, name in Remotes.Events do
			if not folder:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = folder
			end
		end
		for _, name in Remotes.Functions do
			if not folder:FindFirstChild(name) then
				local r = Instance.new("RemoteFunction")
				r.Name = name
				r.Parent = folder
			end
		end
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder
end

function Remotes.Event(name: string): RemoteEvent
	return getFolder():WaitForChild(name) :: RemoteEvent
end

function Remotes.Function(name: string): RemoteFunction
	return getFolder():WaitForChild(name) :: RemoteFunction
end

function Remotes.Init()
	getFolder()
end

return Remotes
