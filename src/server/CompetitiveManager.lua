--[[
	CompetitiveManager
	Ranked 6-player Sit & Go tournaments.

	- Queue with an entry fee (refunded if you cancel).
	- After Competitive.QueueFillTime seconds, empty seats are filled with
	  ranked bots whose skill scales with the lobby's average rating.
	- Blinds rise every LevelDuration seconds.
	- Finishing place awards chips (top 3) and RP (rank points).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Ranks = require(Shared.Ranks)
local Remotes = require(Shared.Remotes)

local PlayerData = require(script.Parent.PlayerData)
local PokerTable = require(script.Parent.PokerTable)
local BotBrain = require(script.Parent.BotBrain)
local HandStats = require(script.Parent.HandStats)

local CompetitiveManager = {}

local C = Config.Competitive
local queue = {} -- { {Player, JoinedAt} }
local playerMatch: { [Player]: any } = {}
local matches = {}
local counter = 0
local rng = Random.new()

local function queueIndex(player)
	for i, entry in queue do
		if entry.Player == player then
			return i
		end
	end
	return nil
end

function CompetitiveManager.IsQueued(player: Player): boolean
	return queueIndex(player) ~= nil
end

function CompetitiveManager.GetMatch(player: Player)
	return playerMatch[player]
end

function CompetitiveManager.GetTable(player: Player)
	local m = playerMatch[player]
	return m and m.Table
end

local function sendQueue(player, inQueue)
	local i = queueIndex(player)
	local entry = i and queue[i]
	Remotes.Event("QueueUpdate"):FireClient(player, {
		InQueue = inQueue and entry ~= nil,
		Elapsed = entry and (os.clock() - entry.JoinedAt) or 0,
		Count = #queue,
		Needed = C.Seats,
		FillIn = entry and math.max(0, C.QueueFillTime - (os.clock() - queue[1].JoinedAt)) or 0,
	})
end

function CompetitiveManager.Queue(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return { Ok = false, Error = "Data not loaded." }
	end
	if queueIndex(player) or playerMatch[player] then
		return { Ok = false, Error = "Already in a match." }
	end
	if not PlayerData.SpendChips(player, C.EntryFee) then
		return { Ok = false, Error = string.format("Entry costs %s chips.", Format.Commas(C.EntryFee)) }
	end
	table.insert(queue, { Player = player, JoinedAt = os.clock() })
	PlayerData.Push(player)
	sendQueue(player, true)
	return { Ok = true }
end

function CompetitiveManager.Cancel(player: Player, silent: boolean?)
	local i = queueIndex(player)
	if not i then
		return false
	end
	table.remove(queue, i)
	PlayerData.AddChips(player, C.EntryFee, "queue refund")
	if player.Parent and not silent then
		sendQueue(player, false)
		PlayerData.Push(player)
	end
	return true
end

local function aliveSeats(t)
	local list = {}
	for i = 1, t.MaxSeats do
		local s = t.Seats[i]
		if s and not s.Eliminated then
			table.insert(list, i)
		end
	end
	return list
end

local function updateExtra(match)
	local t = match.Table
	local elapsed = os.clock() - match.StartedAt
	local level = math.min(#C.BlindLevels, math.floor(elapsed / C.LevelDuration) + 1)
	local blinds = C.BlindLevels[level]
	local nextBlinds = C.BlindLevels[math.min(#C.BlindLevels, level + 1)]
	t.Extra = {
		Level = level,
		LevelEndsAt = workspace:GetServerTimeNow() + (C.LevelDuration - (elapsed % C.LevelDuration)),
		NextSmall = nextBlinds[1],
		NextBig = nextBlinds[2],
		PlayersLeft = #aliveSeats(t),
		Entrants = match.Entrants,
		PrizePool = C.EntryFee * match.Entrants,
		Payouts = {
			math.floor(C.EntryFee * C.Payouts[1]),
			math.floor(C.EntryFee * C.Payouts[2]),
			math.floor(C.EntryFee * C.Payouts[3]),
		},
		StartingStack = C.StartingStack,
	}
	return blinds
end

local function eliminate(match, index: number, place: number)
	local t = match.Table
	local s = t.Seats[index]
	if not s or s.Eliminated then
		return
	end
	s.Eliminated = true
	s.Place = place
	t:FireEvent("Eliminated", { Index = index, Name = s.Name, Place = place })
	local player = s.Player
	if player then
		playerMatch[player] = nil
		match.Humans[player] = nil
		local data = PlayerData.Get(player)
		if data then
			local before = data.Rating
			local rankBefore = Ranks.Get(before)
			local delta = Ranks.RatingDelta(before, place, C.RatingByPlace)
			PlayerData.SetRating(player, before + delta)
			local payout = C.Payouts[place] and math.floor(C.EntryFee * C.Payouts[place]) or 0
			if payout > 0 then
				PlayerData.AddChips(player, payout, "tournament")
			end
			local st = data.Stats
			st.TournamentsPlayed += 1
			if place == 1 then
				st.TournamentsWon += 1
			end
			if place <= 3 then
				st.Top3 += 1
			end
			local xpGain = Config.XP.PerTournament + (place == 1 and Config.XP.TournamentWin or 0) + (match.Entrants - place) * 10
			PlayerData.AddXP(player, xpGain)
			table.insert(data.MatchHistory, 1, {
				Place = place,
				Entrants = match.Entrants,
				Delta = data.Rating - before,
				Payout = payout,
				RatingAfter = data.Rating,
				Time = os.time(),
				Hands = t.HandNumber,
			})
			while #data.MatchHistory > 12 do
				table.remove(data.MatchHistory)
			end
			local rankAfter = Ranks.Get(data.Rating)
			-- table standings at the moment this player finished
			local standings = {}
			for i = 1, t.MaxSeats do
				local seat = t.Seats[i]
				if seat then
					table.insert(standings, {
						Name = seat.Name,
						UserId = seat.UserId,
						Place = seat.Place,
						Stack = (not seat.Eliminated) and seat.Stack or nil,
						You = i == index,
					})
				end
			end
			if player.Parent then
				Remotes.Event("MatchResult"):FireClient(player, {
					Place = place,
					Entrants = match.Entrants,
					Payout = payout,
					EntryFee = C.EntryFee,
					RatingBefore = before,
					RatingAfter = data.Rating,
					Delta = data.Rating - before,
					RankBefore = rankBefore.Display,
					RankAfter = rankAfter.Display,
					TierChanged = rankBefore.TierIndex ~= rankAfter.TierIndex,
					Promoted = rankAfter.TierIndex > rankBefore.TierIndex,
					Hands = t.HandNumber,
					Duration = os.clock() - match.StartedAt,
					XP = xpGain,
					Standings = standings,
				})
				PlayerData.Push(player)
			end
		end
		-- Detach so the player stops receiving table updates.
		s.Player = nil
		if not s.InHand then
			s.LeaveRequested = true
		end
	end
end

local function finishCheck(match)
	local t = match.Table
	local alive = aliveSeats(t)
	if #alive == 1 then
		eliminate(match, alive[1], 1)
		t:Stop()
		return true
	end
	local anyHuman = false
	for _ in match.Humans do
		anyHuman = true
	end
	if not anyHuman then
		t:Stop()
		return true
	end
	return false
end

local function afterHand(match, summary)
	local t = match.Table
	HandStats.Record(t, summary)
	-- Players knocked out this hand; whoever started the hand with more chips places higher.
	local busted = {}
	for i = 1, t.MaxSeats do
		local s = t.Seats[i]
		if s and not s.Eliminated and s.Stack <= 0 then
			local startStack = summary.Results[i] and summary.Results[i].Contributed or 0
			table.insert(busted, { Index = i, Start = startStack })
		end
	end
	table.sort(busted, function(a, b)
		return a.Start < b.Start
	end)
	local alive = #aliveSeats(t)
	for k, b in busted do
		-- lowest starting stack gets the worst place
		eliminate(match, b.Index, alive - k + 1)
	end
	updateExtra(match)
	finishCheck(match)
end

function CompetitiveManager.StartMatch(entries)
	counter += 1
	local match = {
		Humans = {},
		StartedAt = os.clock(),
		Entrants = C.Seats,
	}
	local first = C.BlindLevels[1]
	local t = PokerTable.new({
		Id = "ranked_" .. counter,
		Mode = "Competitive",
		Name = "Ranked Sit & Go",
		MaxSeats = C.Seats,
		SmallBlind = first[1],
		BigBlind = first[2],
		TurnTime = C.TurnTime,
		Hooks = {
			BeforeHand = function(tbl)
				local blinds = updateExtra(match)
				if blinds[2] ~= tbl.BigBlind then
					tbl.SmallBlind, tbl.BigBlind = blinds[1], blinds[2]
					tbl:FireEvent("BlindsUp", { SmallBlind = blinds[1], BigBlind = blinds[2], Level = tbl.Extra.Level })
				end
			end,
			AfterHand = function(tbl, summary)
				afterHand(match, summary)
				local _ = tbl
			end,
			OnBusted = function(tbl, index, seat)
				if seat.Eliminated then
					tbl.Seats[index] = nil
				end
			end,
			Stopped = function(tbl)
				-- Anyone still attached (table stopped early) is placed by stack size.
				local alive = aliveSeats(tbl)
				table.sort(alive, function(a, b)
					return tbl.Seats[a].Stack > tbl.Seats[b].Stack
				end)
				for place, i in alive do
					if tbl.Seats[i].Player then
						eliminate(match, i, place)
					end
				end
				matches[tbl.Id] = nil
			end,
		},
	})
	match.Table = t
	matches[t.Id] = match

	local totalRating, humans = 0, 0
	for _, entry in entries do
		local player = entry.Player
		local data = PlayerData.Get(player)
		if data and player.Parent then
			humans += 1
			totalRating += data.Rating
			t:AddSeat({
				Player = player,
				Name = player.DisplayName,
				UserId = player.UserId,
				Stack = C.StartingStack,
				Cosmetics = HandStats.CosmeticsFor(player),
				Level = data.Level,
				RankName = Ranks.Get(data.Rating).Display,
				Rating = data.Rating,
			})
			playerMatch[player] = match
			match.Humans[player] = true
		end
	end
	if humans == 0 then
		matches[t.Id] = nil
		return
	end
	local avgRating = totalRating / humans
	local skill = math.clamp(0.3 + avgRating / 2200, 0.3, 0.95)
	local used = {}
	while t:HasFreeSeat() do
		local name
		for _ = 1, 20 do
			name = BotBrain.Names[rng:NextInteger(1, #BotBrain.Names)]
			if not used[name] then
				break
			end
		end
		used[name] = true
		local botRating = math.max(0, math.floor(avgRating + rng:NextNumber(-150, 150)))
		local botSkill = math.clamp(skill + rng:NextNumber(-0.12, 0.12), 0.1, 1)
		t:AddSeat({
			Bot = BotBrain.new(botSkill, Random.new()),
			Name = name,
			UserId = 0,
			Stack = C.StartingStack,
			Cosmetics = BotBrain.RandomCosmetics(rng, botSkill),
			Level = rng:NextInteger(5, 60),
			RankName = Ranks.Get(botRating).Display,
			Rating = botRating,
			Color = BotBrain.Colors[rng:NextInteger(1, #BotBrain.Colors)],
		})
	end
	updateExtra(match)
	for player in match.Humans do
		Remotes.Event("QueueUpdate"):FireClient(player, { InQueue = false, MatchFound = true })
	end
	t:FireEvent("TournamentStart", { Entrants = match.Entrants })
	t:Start()
	t:Broadcast()
end

-- Leaving mid-tournament counts as busting out right now.
function CompetitiveManager.Forfeit(player: Player)
	local match = playerMatch[player]
	if not match then
		return false
	end
	local t = match.Table
	local i = t:FindPlayer(player)
	if i then
		local place = #aliveSeats(t)
		eliminate(match, i, place)
		-- eliminate() detached the player; make sure their cards are folded.
		local s = t.Seats[i]
		if s then
			s.LeaveRequested = true
			if s.InHand and not s.Folded then
				s.Folded = true
				s.LastAction = "Left"
			end
			s.Stack = 0
		end
		t:Broadcast()
		finishCheck(match)
	end
	playerMatch[player] = nil
	return true
end

function CompetitiveManager.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			-- drop players who left
			for i = #queue, 1, -1 do
				if not queue[i].Player.Parent then
					table.remove(queue, i)
				end
			end
			if #queue > 0 then
				local oldest = os.clock() - queue[1].JoinedAt
				if #queue >= C.Seats or oldest >= C.QueueFillTime then
					local group = {}
					for _ = 1, math.min(C.Seats, #queue) do
						table.insert(group, table.remove(queue, 1))
					end
					task.spawn(CompetitiveManager.StartMatch, group)
				end
			end
			for _, entry in queue do
				sendQueue(entry.Player, true)
			end
		end
	end)
end

function CompetitiveManager.QueueInfo()
	local live = 0
	for _ in matches do
		live += 1
	end
	return { Queued = #queue, LiveMatches = live }
end

function CompetitiveManager.RefundAllQueued()
	for i = #queue, 1, -1 do
		local entry = table.remove(queue, i)
		PlayerData.AddChips(entry.Player, C.EntryFee, "shutdown refund")
	end
end

local _ = Players
return CompetitiveManager
