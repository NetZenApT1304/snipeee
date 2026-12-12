--[[
	Cards
	A card is a number 0..51:
		rank = id // 4 + 2   (2..14, where 11=J 12=Q 13=K 14=A)
		suit = id %  4 + 1   (1=Spades 2=Hearts 3=Diamonds 4=Clubs)
	Numbers replicate cheaply over remotes and are trivial to compare.
]]

local Cards = {}

Cards.RankChars = {
	[2] = "2", [3] = "3", [4] = "4", [5] = "5", [6] = "6", [7] = "7", [8] = "8",
	[9] = "9", [10] = "10", [11] = "J", [12] = "Q", [13] = "K", [14] = "A",
}

Cards.RankNames = {
	[2] = "Two", [3] = "Three", [4] = "Four", [5] = "Five", [6] = "Six", [7] = "Seven", [8] = "Eight",
	[9] = "Nine", [10] = "Ten", [11] = "Jack", [12] = "Queen", [13] = "King", [14] = "Ace",
}

Cards.RankPlurals = {
	[2] = "Twos", [3] = "Threes", [4] = "Fours", [5] = "Fives", [6] = "Sixes", [7] = "Sevens", [8] = "Eights",
	[9] = "Nines", [10] = "Tens", [11] = "Jacks", [12] = "Queens", [13] = "Kings", [14] = "Aces",
}

Cards.SuitChars = { "♠", "♥", "♦", "♣" }
Cards.SuitNames = { "Spades", "Hearts", "Diamonds", "Clubs" }

function Cards.Rank(id: number): number
	return id // 4 + 2
end

function Cards.Suit(id: number): number
	return id % 4 + 1
end

function Cards.Make(rank: number, suit: number): number
	return (rank - 2) * 4 + (suit - 1)
end

function Cards.RankName(rank: number): string
	return Cards.RankNames[rank] or "?"
end

function Cards.ToString(id: number): string
	return Cards.RankChars[Cards.Rank(id)] .. Cards.SuitChars[Cards.Suit(id)]
end

function Cards.IsRed(id: number): boolean
	local s = Cards.Suit(id)
	return s == 2 or s == 3
end

-- Returns a freshly shuffled deck (Fisher-Yates). `rng` is a Random object
-- or anything with :NextInteger(min, max).
function Cards.NewDeck(rng: any): { number }
	local deck = table.create(52)
	for i = 0, 51 do
		deck[i + 1] = i
	end
	for i = 52, 2, -1 do
		local j = rng:NextInteger(1, i)
		deck[i], deck[j] = deck[j], deck[i]
	end
	return deck
end

return Cards
