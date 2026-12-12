--[[
	ShopCatalog
	Every cosmetic in the game. Items are purely visual; the `Data` table is
	read by the client renderers (CardView, ChipView, AvatarView, etc).

	Categories:
		CardBack  - the back of your hole cards (seen by everyone at the table)
		Felt      - the table surface you see
		ChipSet   - how your bet chips look
		Frame     - the ring around your avatar at the table
		Title     - text shown under your name
		Emote     - quick reactions you can fire at the table
		WinEffect - the celebration when you win a pot
]]

local ShopCatalog = {}

ShopCatalog.Categories = {
	{ Id = "CardBack", Name = "Card Backs", Icon = "🂠", Equippable = true },
	{ Id = "Felt", Name = "Table Felts", Icon = "◐", Equippable = true },
	{ Id = "ChipSet", Name = "Chip Sets", Icon = "◉", Equippable = true },
	{ Id = "Frame", Name = "Avatar Frames", Icon = "◯", Equippable = true },
	{ Id = "Title", Name = "Titles", Icon = "✎", Equippable = true },
	{ Id = "Emote", Name = "Emotes", Icon = "☺", Equippable = false },
	{ Id = "WinEffect", Name = "Win Effects", Icon = "✸", Equippable = true },
}

ShopCatalog.Rarities = {
	Common = { Order = 1, Color = Color3.fromRGB(170, 180, 195) },
	Rare = { Order = 2, Color = Color3.fromRGB(70, 150, 255) },
	Epic = { Order = 3, Color = Color3.fromRGB(175, 90, 255) },
	Legendary = { Order = 4, Color = Color3.fromRGB(255, 175, 40) },
	Mythic = { Order = 5, Color = Color3.fromRGB(255, 70, 110) },
}

local C = Color3.fromRGB

local items = {
	-- =============================================================== Card backs
	{
		Id = "back_classic", Category = "CardBack", Name = "Classic Red", Rarity = "Common", Price = 0, Default = true,
		Description = "The timeless casino standard.",
		Data = { Color1 = C(190, 30, 45), Color2 = C(120, 10, 25), Accent = C(255, 255, 255), Pattern = "♦", PatternColor = C(255, 150, 160) },
	},
	{
		Id = "back_navy", Category = "CardBack", Name = "Midnight Navy", Rarity = "Common", Price = 1500,
		Description = "Cool, calm, collected.",
		Data = { Color1 = C(30, 60, 140), Color2 = C(10, 20, 60), Accent = C(220, 230, 255), Pattern = "♠", PatternColor = C(120, 150, 230) },
	},
	{
		Id = "back_emerald", Category = "CardBack", Name = "Emerald Lattice", Rarity = "Rare", Price = 4000,
		Description = "Woven green and gold, fit for a lucky streak.",
		Data = { Color1 = C(20, 150, 90), Color2 = C(5, 60, 40), Accent = C(255, 215, 110), Pattern = "✣", PatternColor = C(140, 230, 170) },
	},
	{
		Id = "back_carbon", Category = "CardBack", Name = "Carbon Fiber", Rarity = "Rare", Price = 5500,
		Description = "Engineered for speed. Stealthy at the table.",
		Data = { Color1 = C(55, 58, 66), Color2 = C(18, 18, 22), Accent = C(0, 220, 255), Pattern = "▚", PatternColor = C(80, 85, 95) },
	},
	{
		Id = "back_sunset", Category = "CardBack", Name = "Vegas Sunset", Rarity = "Epic", Price = 12000,
		Description = "Neon skies over the Strip.",
		Data = { Color1 = C(255, 120, 60), Color2 = C(160, 30, 140), Accent = C(255, 240, 150), Pattern = "☀", PatternColor = C(255, 200, 120) },
	},
	{
		Id = "back_galaxy", Category = "CardBack", Name = "Cosmic Galaxy", Rarity = "Epic", Price = 15000,
		Description = "Your bluffs are out of this world.",
		Data = { Color1 = C(90, 40, 200), Color2 = C(10, 5, 40), Accent = C(200, 220, 255), Pattern = "✦", PatternColor = C(170, 140, 255), Shimmer = true },
	},
	{
		Id = "back_gold", Category = "CardBack", Name = "24K Gold Leaf", Rarity = "Legendary", Price = 40000,
		Description = "Solid gold, hand-pressed. Shines in the light.",
		Data = { Color1 = C(255, 215, 90), Color2 = C(170, 110, 20), Accent = C(255, 255, 230), Pattern = "♛", PatternColor = C(255, 240, 170), Shimmer = true },
	},
	{
		Id = "back_dragon", Category = "CardBack", Name = "Crimson Dragon", Rarity = "Mythic", Price = 90000,
		Description = "Forged in dragonfire. Only the boldest dare.",
		Data = { Color1 = C(255, 40, 40), Color2 = C(30, 0, 0), Accent = C(255, 200, 60), Pattern = "龍", PatternColor = C(255, 140, 60), Shimmer = true },
	},

	-- ---- Robux exclusives (card backs) ----
	-- Exclusive items cost Robux instead of Chips. Create a Developer Product
	-- for each in the Creator Dashboard and paste its id into ProductId.
	{
		Id = "back_x_diamond", Category = "CardBack", Name = "Black Diamond", Rarity = "Legendary", Exclusive = true, RobuxPrice = 149, ProductId = 0, Price = 0,
		Description = "Robux exclusive. Faceted obsidian with a diamond core.",
		Data = { Color1 = C(40, 45, 60), Color2 = C(5, 5, 10), Accent = C(150, 230, 255), Pattern = "◆", PatternColor = C(120, 200, 255), Shimmer = true },
	},
	{
		Id = "back_x_sakura", Category = "CardBack", Name = "Sakura Bloom", Rarity = "Legendary", Exclusive = true, RobuxPrice = 149, ProductId = 0, Price = 0,
		Description = "Robux exclusive. Cherry blossoms drifting over pink silk.",
		Data = { Color1 = C(255, 170, 200), Color2 = C(180, 60, 120), Accent = C(255, 245, 250), Pattern = "✿", PatternColor = C(255, 220, 235), Shimmer = true },
	},
	{
		Id = "back_x_phoenix", Category = "CardBack", Name = "Phoenix Rising", Rarity = "Mythic", Exclusive = true, RobuxPrice = 299, ProductId = 0, Price = 0,
		Description = "Robux exclusive. Reborn from the ashes of every bad beat.",
		Data = { Color1 = C(255, 150, 30), Color2 = C(140, 10, 60), Accent = C(255, 250, 200), Pattern = "🔥", PatternColor = C(255, 210, 120), Shimmer = true },
	},
	{
		Id = "back_x_void", Category = "CardBack", Name = "Event Horizon", Rarity = "Mythic", Exclusive = true, RobuxPrice = 399, ProductId = 0, Price = 0,
		Description = "Robux exclusive. Nothing escapes. Not even your opponents' chips.",
		Data = { Color1 = C(120, 0, 255), Color2 = C(0, 0, 0), Accent = C(0, 255, 230), Pattern = "◉", PatternColor = C(200, 120, 255), Shimmer = true },
	},

	-- =============================================================== Felts
	{
		Id = "felt_green", Category = "Felt", Name = "Casino Green", Rarity = "Common", Price = 0, Default = true,
		Description = "Classic baize green.",
		Data = { Color1 = C(30, 120, 70), Color2 = C(10, 60, 35), Rail = C(70, 40, 25), RailAccent = C(200, 150, 80) },
	},
	{
		Id = "felt_blue", Category = "Felt", Name = "Ocean Blue", Rarity = "Common", Price = 2000,
		Description = "Deep water. Deep stacks.",
		Data = { Color1 = C(30, 90, 170), Color2 = C(10, 35, 80), Rail = C(35, 35, 45), RailAccent = C(150, 180, 220) },
	},
	{
		Id = "felt_burgundy", Category = "Felt", Name = "Burgundy Velvet", Rarity = "Rare", Price = 6000,
		Description = "Plush, rich, and very private.",
		Data = { Color1 = C(140, 25, 50), Color2 = C(60, 5, 20), Rail = C(25, 15, 15), RailAccent = C(230, 190, 110) },
	},
	{
		Id = "felt_noir", Category = "Felt", Name = "Noir", Rarity = "Rare", Price = 7500,
		Description = "Black felt for black tie games.",
		Data = { Color1 = C(45, 45, 52), Color2 = C(12, 12, 16), Rail = C(80, 10, 15), RailAccent = C(220, 220, 220) },
	},
	{
		Id = "felt_purple", Category = "Felt", Name = "Royal Purple", Rarity = "Epic", Price = 16000,
		Description = "Reserved for royalty and royal flushes.",
		Data = { Color1 = C(110, 50, 180), Color2 = C(40, 10, 80), Rail = C(30, 20, 40), RailAccent = C(255, 210, 90) },
	},
	{
		Id = "felt_neon", Category = "Felt", Name = "Neon Grid", Rarity = "Legendary", Price = 45000,
		Description = "Synthwave nights in the digital casino.",
		Data = { Color1 = C(20, 10, 50), Color2 = C(5, 0, 15), Rail = C(255, 40, 160), RailAccent = C(0, 240, 255), Glow = C(0, 240, 255) },
	},
	{
		Id = "felt_vault", Category = "Felt", Name = "Golden Vault", Rarity = "Mythic", Price = 120000,
		Description = "A table made of pure ambition.",
		Data = { Color1 = C(200, 150, 50), Color2 = C(90, 55, 10), Rail = C(20, 15, 10), RailAccent = C(255, 240, 180), Glow = C(255, 210, 90) },
	},

	-- ---- Robux exclusives (felts) ----
	{
		Id = "felt_x_ice", Category = "Felt", Name = "Glacier", Rarity = "Legendary", Exclusive = true, RobuxPrice = 199, ProductId = 0, Price = 0,
		Description = "Robux exclusive. A table carved from arctic ice.",
		Data = { Color1 = C(170, 230, 255), Color2 = C(40, 110, 170), Rail = C(230, 245, 255), RailAccent = C(90, 200, 255), Glow = C(180, 240, 255) },
	},
	{
		Id = "felt_x_lava", Category = "Felt", Name = "Molten Core", Rarity = "Mythic", Exclusive = true, RobuxPrice = 349, ProductId = 0, Price = 0,
		Description = "Robux exclusive. Play on the edge of a volcano.",
		Data = { Color1 = C(255, 90, 20), Color2 = C(60, 5, 0), Rail = C(25, 20, 20), RailAccent = C(255, 170, 40), Glow = C(255, 110, 30) },
	},
	{
		Id = "felt_x_galaxy", Category = "Felt", Name = "Nebula", Rarity = "Mythic", Exclusive = true, RobuxPrice = 349, ProductId = 0, Price = 0,
		Description = "Robux exclusive. Deal the cards among the stars.",
		Data = { Color1 = C(140, 60, 220), Color2 = C(10, 0, 40), Rail = C(15, 10, 30), RailAccent = C(255, 140, 230), Glow = C(200, 120, 255) },
	},
	{
		Id = "felt_x_diamond", Category = "Felt", Name = "Diamond Club", Rarity = "Mythic", Exclusive = true, RobuxPrice = 499, ProductId = 0, Price = 0,
		Description = "Robux exclusive. The most exclusive seat in the house.",
		Data = { Color1 = C(230, 240, 255), Color2 = C(120, 140, 180), Rail = C(20, 25, 40), RailAccent = C(180, 230, 255), Glow = C(200, 240, 255) },
	},

	-- =============================================================== Chip sets
	{
		Id = "chips_classic", Category = "ChipSet", Name = "Classic Clay", Rarity = "Common", Price = 0, Default = true,
		Description = "Red, white and true.",
		Data = { Main = C(200, 40, 45), Stripe = C(255, 255, 255), Center = C(235, 225, 210) },
	},
	{
		Id = "chips_onyx", Category = "ChipSet", Name = "Onyx", Rarity = "Rare", Price = 3500,
		Description = "Black chips. High value energy.",
		Data = { Main = C(25, 25, 30), Stripe = C(230, 190, 90), Center = C(60, 60, 70) },
	},
	{
		Id = "chips_ice", Category = "ChipSet", Name = "Frostbite", Rarity = "Rare", Price = 5000,
		Description = "Ice cold under pressure.",
		Data = { Main = C(140, 210, 255), Stripe = C(255, 255, 255), Center = C(220, 245, 255) },
	},
	{
		Id = "chips_jade", Category = "ChipSet", Name = "Imperial Jade", Rarity = "Epic", Price = 14000,
		Description = "Carved from a single block of jade.",
		Data = { Main = C(40, 170, 110), Stripe = C(255, 220, 120), Center = C(190, 240, 210) },
	},
	{
		Id = "chips_plasma", Category = "ChipSet", Name = "Plasma Core", Rarity = "Legendary", Price = 38000,
		Description = "Unstable. Glowing. Probably fine.",
		Data = { Main = C(255, 50, 200), Stripe = C(0, 255, 240), Center = C(40, 0, 60), Glow = true },
	},

	-- =============================================================== Frames
	{
		Id = "frame_none", Category = "Frame", Name = "Simple Ring", Rarity = "Common", Price = 0, Default = true,
		Description = "Clean and minimal.",
		Data = { Colors = { C(90, 95, 110), C(90, 95, 110) }, Thickness = 3 },
	},
	{
		Id = "frame_silver", Category = "Frame", Name = "Polished Silver", Rarity = "Common", Price = 2500,
		Description = "A little shine never hurt anyone.",
		Data = { Colors = { C(255, 255, 255), C(130, 140, 160) }, Thickness = 4 },
	},
	{
		Id = "frame_gold", Category = "Frame", Name = "Gilded", Rarity = "Rare", Price = 7000,
		Description = "Gold trim for winners.",
		Data = { Colors = { C(255, 230, 140), C(190, 120, 20) }, Thickness = 5 },
	},
	{
		Id = "frame_toxic", Category = "Frame", Name = "Toxic", Rarity = "Epic", Price = 15000,
		Description = "Radioactive levels of tilt.",
		Data = { Colors = { C(170, 255, 50), C(20, 120, 40) }, Thickness = 5, Spin = true },
	},
	{
		Id = "frame_rainbow", Category = "Frame", Name = "Prismatic", Rarity = "Legendary", Price = 42000,
		Description = "Every colour, endlessly spinning.",
		Data = { Colors = { C(255, 60, 60), C(255, 200, 40), C(60, 255, 120), C(60, 160, 255), C(200, 80, 255) }, Thickness = 6, Spin = true },
	},
	{
		Id = "frame_inferno", Category = "Frame", Name = "Inferno Crown", Rarity = "Mythic", Price = 100000,
		Description = "The table is on fire. So are you.",
		Data = { Colors = { C(255, 240, 120), C(255, 120, 20), C(200, 20, 20) }, Thickness = 7, Spin = true, Crown = true },
	},

	-- =============================================================== Titles
	{
		Id = "title_rookie", Category = "Title", Name = "Rookie", Rarity = "Common", Price = 0, Default = true,
		Description = "Everyone starts somewhere.",
		Data = { Text = "Rookie", Color1 = C(170, 180, 195), Color2 = C(170, 180, 195) },
	},
	{
		Id = "title_grinder", Category = "Title", Name = "The Grinder", Rarity = "Common", Price = 1000,
		Description = "One hand at a time.",
		Data = { Text = "The Grinder", Color1 = C(150, 220, 160), Color2 = C(150, 220, 160) },
	},
	{
		Id = "title_shark", Category = "Title", Name = "Card Shark", Rarity = "Rare", Price = 5000,
		Description = "Smells blood in the water.",
		Data = { Text = "Card Shark", Color1 = C(90, 180, 255), Color2 = C(40, 100, 220) },
	},
	{
		Id = "title_bluff", Category = "Title", Name = "Bluff Master", Rarity = "Epic", Price = 12000,
		Description = "Seven-deuce is a premium hand, actually.",
		Data = { Text = "Bluff Master", Color1 = C(220, 120, 255), Color2 = C(120, 60, 255) },
	},
	{
		Id = "title_highroller", Category = "Title", Name = "High Roller", Rarity = "Legendary", Price = 35000,
		Description = "Money is just a number.",
		Data = { Text = "High Roller", Color1 = C(255, 230, 120), Color2 = C(255, 150, 30) },
	},
	{
		Id = "title_legend", Category = "Title", Name = "Living Legend", Rarity = "Mythic", Price = 150000,
		Description = "They'll tell stories about your river cards.",
		Data = { Text = "Living Legend", Color1 = C(255, 80, 120), Color2 = C(255, 210, 80) },
	},

	-- =============================================================== Emotes
	{
		Id = "emote_gg", Category = "Emote", Name = "Good Game", Rarity = "Common", Price = 0, Default = true,
		Description = "Sportsmanship.",
		Data = { Icon = "🤝", Text = "GG!" },
	},
	{
		Id = "emote_nice", Category = "Emote", Name = "Nice Hand", Rarity = "Common", Price = 0, Default = true,
		Description = "Respect the play.",
		Data = { Icon = "👏", Text = "Nice hand!" },
	},
	{
		Id = "emote_think", Category = "Emote", Name = "Hmm...", Rarity = "Common", Price = 0, Default = true,
		Description = "Tanking intensifies.",
		Data = { Icon = "🤔", Text = "Hmm..." },
	},
	{
		Id = "emote_lol", Category = "Emote", Name = "LOL", Rarity = "Common", Price = 800,
		Description = "That river though.",
		Data = { Icon = "😂", Text = "LOL" },
	},
	{
		Id = "emote_cool", Category = "Emote", Name = "Too Cool", Rarity = "Rare", Price = 2500,
		Description = "Sunglasses on. Poker face engaged.",
		Data = { Icon = "😎", Text = "Easy." },
	},
	{
		Id = "emote_cry", Category = "Emote", Name = "Bad Beat", Rarity = "Rare", Price = 2500,
		Description = "Two outer on the river. Again.",
		Data = { Icon = "😭", Text = "Bad beat..." },
	},
	{
		Id = "emote_fire", Category = "Emote", Name = "On Fire", Rarity = "Epic", Price = 7500,
		Description = "Heater mode activated.",
		Data = { Icon = "🔥", Text = "I'm on fire!" },
	},
	{
		Id = "emote_money", Category = "Emote", Name = "Make It Rain", Rarity = "Epic", Price = 9000,
		Description = "Ship it.",
		Data = { Icon = "💸", Text = "Ship it!" },
	},
	{
		Id = "emote_crown", Category = "Emote", Name = "Bow Down", Rarity = "Legendary", Price = 25000,
		Description = "Kneel before the chip leader.",
		Data = { Icon = "👑", Text = "Bow down." },
	},

	-- =============================================================== Win effects
	{
		Id = "effect_none", Category = "WinEffect", Name = "Chip Splash", Rarity = "Common", Price = 0, Default = true,
		Description = "A modest shower of chips.",
		Data = { Symbols = { "●" }, Colors = { C(255, 220, 120), C(255, 255, 255) }, Count = 14, Spread = 160 },
	},
	{
		Id = "effect_suits", Category = "WinEffect", Name = "Suit Storm", Rarity = "Rare", Price = 6000,
		Description = "Spades, hearts, diamonds, clubs. Everywhere.",
		Data = { Symbols = { "♠", "♥", "♦", "♣" }, Colors = { C(255, 255, 255), C(255, 70, 90) }, Count = 24, Spread = 240 },
	},
	{
		Id = "effect_stars", Category = "WinEffect", Name = "Starburst", Rarity = "Epic", Price = 14000,
		Description = "A supernova of success.",
		Data = { Symbols = { "✦", "✧", "★" }, Colors = { C(255, 240, 150), C(150, 200, 255), C(255, 150, 255) }, Count = 30, Spread = 300 },
	},
	{
		Id = "effect_money", Category = "WinEffect", Name = "Money Rain", Rarity = "Legendary", Price = 40000,
		Description = "Cash falls from the ceiling.",
		Data = { Symbols = { "💵", "💰", "◆" }, Colors = { C(120, 255, 140), C(255, 220, 90) }, Count = 34, Spread = 380, Rain = true },
	},
	{
		Id = "effect_royal", Category = "WinEffect", Name = "Royal Decree", Rarity = "Mythic", Price = 110000,
		Description = "Crowns, gold, and a fanfare of glory.",
		Data = { Symbols = { "👑", "♛", "✦" }, Colors = { C(255, 215, 80), C(255, 90, 120) }, Count = 44, Spread = 460, Rain = true },
	},
}

ShopCatalog.Items = {}
ShopCatalog.ByCategory = {}
ShopCatalog.Defaults = {} -- category -> default item id
ShopCatalog.List = items

for _, cat in ShopCatalog.Categories do
	ShopCatalog.ByCategory[cat.Id] = {}
end

for _, item in items do
	ShopCatalog.Items[item.Id] = item
	table.insert(ShopCatalog.ByCategory[item.Category], item)
	if item.Default and ShopCatalog.Defaults[item.Category] == nil then
		ShopCatalog.Defaults[item.Category] = item.Id
	end
end

for _, list in ShopCatalog.ByCategory do
	table.sort(list, function(a, b)
		if (a.Exclusive == true) ~= (b.Exclusive == true) then
			return not a.Exclusive
		end
		if a.Exclusive and b.Exclusive and a.RobuxPrice ~= b.RobuxPrice then
			return a.RobuxPrice < b.RobuxPrice
		end
		if a.Price ~= b.Price then
			return a.Price < b.Price
		end
		return a.Name < b.Name
	end)
end

function ShopCatalog.Get(id: string)
	return ShopCatalog.Items[id]
end

ShopCatalog.FeaturedCount = 4
ShopCatalog.FeaturedDiscount = 0.3

function ShopCatalog.DayNumber(t: number?): number
	return (t or os.time()) // 86400
end

-- Deterministic daily rotation: same featured items for everyone on a given UTC day.
function ShopCatalog.GetFeatured(day: number): { string }
	local pool = {}
	for _, item in items do
		if not item.Default and not item.Exclusive then
			table.insert(pool, item.Id)
		end
	end
	table.sort(pool)
	local rng = Random.new(day * 7919 + 17)
	local out = {}
	for _ = 1, math.min(ShopCatalog.FeaturedCount, #pool) do
		local idx = rng:NextInteger(1, #pool)
		table.insert(out, table.remove(pool, idx))
	end
	return out
end

-- Robux exclusives by developer product id (for ProcessReceipt).
function ShopCatalog.GetByProductId(productId: number)
	if productId == 0 then
		return nil
	end
	for _, item in items do
		if item.Exclusive and item.ProductId == productId then
			return item
		end
	end
	return nil
end

-- Chip price. Exclusive items cannot be bought with chips (returns math.huge).
function ShopCatalog.GetPrice(id: string, featured: { string }?): number
	local item = ShopCatalog.Items[id]
	if not item or item.Exclusive then
		return math.huge
	end
	if featured and table.find(featured, id) then
		return math.floor(item.Price * (1 - ShopCatalog.FeaturedDiscount) / 50 + 0.5) * 50
	end
	return item.Price
end

return ShopCatalog
