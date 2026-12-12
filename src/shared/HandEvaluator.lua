--[[
	HandEvaluator
	Direct 5..7 card Texas Hold'em evaluator (no lookup tables needed).

	evaluate(cards) -> {
		Score: number       -- higher is better, directly comparable
		Category: number    -- 1 High Card .. 9 Straight Flush (10 = Royal, scored as 9)
		Name: string        -- "Flush"
		Description: string -- "Flush, Ace high"
		Best: {number}      -- the 5 card ids that make the hand
	}
]]

local Cards = require(script.Parent.Cards)

local HandEvaluator = {}

HandEvaluator.CategoryNames = {
	"High Card",
	"Pair",
	"Two Pair",
	"Three of a Kind",
	"Straight",
	"Flush",
	"Full House",
	"Four of a Kind",
	"Straight Flush",
	"Royal Flush",
}

local HIGH, PAIR, TWOPAIR, TRIPS, STRAIGHT, FLUSH, FULLHOUSE, QUADS, STRAIGHTFLUSH, ROYAL = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10

local function rankOf(id)
	return id // 4 + 2
end

local function suitOf(id)
	return id % 4 + 1
end

local function makeScore(category: number, ranks: { number }): number
	local cat = category == ROYAL and STRAIGHTFLUSH or category
	local s = cat
	for i = 1, 5 do
		s = s * 16 + (ranks[i] or 0)
	end
	return s
end

local function sortDesc(list)
	table.sort(list, function(a, b)
		local ra, rb = rankOf(a), rankOf(b)
		if ra ~= rb then
			return ra > rb
		end
		return a > b
	end)
	return list
end

-- rankMap: rank -> card id. Returns 5 ids high->low and the high rank.
local function findStraight(rankMap)
	for high = 14, 5, -1 do
		local seq = {}
		local ok = true
		for r = high, high - 4, -1 do
			local c = rankMap[r == 1 and 14 or r]
			if c == nil then
				ok = false
				break
			end
			table.insert(seq, c)
		end
		if ok then
			return seq, high
		end
	end
	return nil, nil
end

local function ranksOf(list)
	local out = {}
	for i, id in list do
		out[i] = rankOf(id)
	end
	return out
end

local function kickers(sorted, excludeRanks, n)
	local out = {}
	for _, id in sorted do
		if #out >= n then
			break
		end
		if not excludeRanks[rankOf(id)] then
			table.insert(out, id)
		end
	end
	return out
end

local function append(a, b)
	local out = table.clone(a)
	for _, v in b do
		table.insert(out, v)
	end
	return out
end

function HandEvaluator.Evaluate(cards: { number })
	local sorted = sortDesc(table.clone(cards))
	local byRank = {}
	local bySuit = { {}, {}, {}, {} }
	for _, id in sorted do
		local r = rankOf(id)
		byRank[r] = byRank[r] or {}
		table.insert(byRank[r], id)
		table.insert(bySuit[suitOf(id)], id)
	end

	-- Flush / straight flush ------------------------------------------------
	local flushCards
	for s = 1, 4 do
		if #bySuit[s] >= 5 then
			flushCards = bySuit[s]
		end
	end
	if flushCards then
		local map = {}
		for _, id in flushCards do
			map[rankOf(id)] = map[rankOf(id)] or id
		end
		local seq, high = findStraight(map)
		if seq then
			local cat = high == 14 and ROYAL or STRAIGHTFLUSH
			local desc = cat == ROYAL and "Royal Flush" or ("Straight Flush, " .. Cards.RankName(high) .. " high")
			return {
				Score = makeScore(cat, { high }),
				Category = cat,
				Name = HandEvaluator.CategoryNames[cat],
				Description = desc,
				Best = seq,
			}
		end
	end

	-- Group ranks by count -----------------------------------------------------
	local quads, trips, pairs = {}, {}, {}
	for r = 14, 2, -1 do
		local list = byRank[r]
		if list then
			if #list == 4 then
				table.insert(quads, r)
			elseif #list == 3 then
				table.insert(trips, r)
			elseif #list == 2 then
				table.insert(pairs, r)
			end
		end
	end

	if #quads > 0 then
		local q = quads[1]
		local k = kickers(sorted, { [q] = true }, 1)
		local best = append(byRank[q], k)
		return {
			Score = makeScore(QUADS, { q, q, q, q, k[1] and rankOf(k[1]) or 0 }),
			Category = QUADS,
			Name = "Four of a Kind",
			Description = "Four of a Kind, " .. Cards.RankPlurals[q],
			Best = best,
		}
	end

	if #trips > 0 and (#trips >= 2 or #pairs > 0) then
		local t = trips[1]
		local p
		if #trips >= 2 then
			p = trips[2]
		end
		if pairs[1] and (p == nil or pairs[1] > p) then
			p = pairs[1]
		end
		local best = append(byRank[t], { byRank[p][1], byRank[p][2] })
		return {
			Score = makeScore(FULLHOUSE, { t, t, t, p, p }),
			Category = FULLHOUSE,
			Name = "Full House",
			Description = "Full House, " .. Cards.RankPlurals[t] .. " full of " .. Cards.RankPlurals[p],
			Best = best,
		}
	end

	if flushCards then
		local best = { flushCards[1], flushCards[2], flushCards[3], flushCards[4], flushCards[5] }
		return {
			Score = makeScore(FLUSH, ranksOf(best)),
			Category = FLUSH,
			Name = "Flush",
			Description = "Flush, " .. Cards.RankName(rankOf(best[1])) .. " high",
			Best = best,
		}
	end

	do
		local map = {}
		for _, id in sorted do
			map[rankOf(id)] = map[rankOf(id)] or id
		end
		local seq, high = findStraight(map)
		if seq then
			return {
				Score = makeScore(STRAIGHT, { high }),
				Category = STRAIGHT,
				Name = "Straight",
				Description = "Straight, " .. Cards.RankName(high) .. " high",
				Best = seq,
			}
		end
	end

	if #trips > 0 then
		local t = trips[1]
		local k = kickers(sorted, { [t] = true }, 2)
		local kr = ranksOf(k)
		return {
			Score = makeScore(TRIPS, { t, t, t, kr[1], kr[2] }),
			Category = TRIPS,
			Name = "Three of a Kind",
			Description = "Three of a Kind, " .. Cards.RankPlurals[t],
			Best = append(byRank[t], k),
		}
	end

	if #pairs >= 2 then
		local p1, p2 = pairs[1], pairs[2]
		local k = kickers(sorted, { [p1] = true, [p2] = true }, 1)
		local kr = ranksOf(k)
		return {
			Score = makeScore(TWOPAIR, { p1, p1, p2, p2, kr[1] }),
			Category = TWOPAIR,
			Name = "Two Pair",
			Description = "Two Pair, " .. Cards.RankPlurals[p1] .. " and " .. Cards.RankPlurals[p2],
			Best = append(append(byRank[p1], byRank[p2]), k),
		}
	end

	if #pairs == 1 then
		local p = pairs[1]
		local k = kickers(sorted, { [p] = true }, 3)
		local kr = ranksOf(k)
		return {
			Score = makeScore(PAIR, { p, p, kr[1], kr[2], kr[3] }),
			Category = PAIR,
			Name = "Pair",
			Description = "Pair of " .. Cards.RankPlurals[p],
			Best = append(byRank[p], k),
		}
	end

	local best = kickers(sorted, {}, 5)
	return {
		Score = makeScore(HIGH, ranksOf(best)),
		Category = HIGH,
		Name = "High Card",
		Description = Cards.RankName(rankOf(best[1])) .. " High",
		Best = best,
	}
end

-- Quick label for 2..4 cards (hole cards only, or partial boards).
function HandEvaluator.Describe(cards: { number }): string
	if #cards >= 5 then
		return HandEvaluator.Evaluate(cards).Description
	end
	if #cards == 0 then
		return ""
	end
	local counts = {}
	local best = 0
	for _, id in cards do
		local r = rankOf(id)
		counts[r] = (counts[r] or 0) + 1
		best = math.max(best, r)
	end
	local topCount, topRank = 0, 0
	for r, c in counts do
		if c > topCount or (c == topCount and r > topRank) then
			topCount, topRank = c, r
		end
	end
	local pairRanks = {}
	for r, c in counts do
		if c == 2 then
			table.insert(pairRanks, r)
		end
	end
	table.sort(pairRanks, function(a, b)
		return a > b
	end)
	if topCount == 4 then
		return "Four of a Kind, " .. Cards.RankPlurals[topRank]
	elseif topCount == 3 then
		return "Three of a Kind, " .. Cards.RankPlurals[topRank]
	elseif #pairRanks >= 2 then
		return "Two Pair, " .. Cards.RankPlurals[pairRanks[1]] .. " and " .. Cards.RankPlurals[pairRanks[2]]
	elseif topCount == 2 then
		return "Pair of " .. Cards.RankPlurals[topRank]
	end
	return Cards.RankName(best) .. " High"
end

return HandEvaluator
