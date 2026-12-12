--[[
	HandStats
	Records per-hand statistics + XP for human players (both modes).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local PlayerData = require(script.Parent.PlayerData)

local HandStats = {}

local function cosmeticsFor(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return {}
	end
	local e = data.Equipped
	return {
		CardBack = e.CardBack,
		ChipSet = e.ChipSet,
		Frame = e.Frame,
		Title = e.Title,
		WinEffect = e.WinEffect,
	}
end
HandStats.CosmeticsFor = cosmeticsFor

function HandStats.Record(table_, summary)
	for _, result in summary.Results do
		local seat = result.Seat
		local player = seat.Player
		if player and player.Parent then
			local data = PlayerData.Get(player)
			if data then
				local st = data.Stats
				st.HandsPlayed += 1
				local xp = Config.XP.PerHandPlayed
				local net = result.Won - result.Contributed
				if result.Won > 0 then
					st.HandsWon += 1
					xp += Config.XP.PerHandWon
					if summary.PotTotal > st.BiggestPot then
						st.BiggestPot = summary.PotTotal
					end
					if result.ShowedDown then
						st.ShowdownsWon += 1
						xp += Config.XP.PerShowdownWon
					end
					if seat.AllIn then
						st.AllInsWon += 1
					end
				end
				if table_.Mode == "Casual" then
					if net > 0 then
						st.TotalWinnings += net
					elseif net < 0 then
						st.TotalLosses += -net
					end
				end
				if result.Folded then
					st.Folds += 1
				end
				if result.Eval and result.Eval.Score > st.BestHandScore then
					st.BestHandScore = result.Eval.Score
					st.BestHandName = result.Eval.Description
				end
				PlayerData.AddXP(player, xp)
				PlayerData.Push(player)
			end
		end
	end
end

return HandStats
