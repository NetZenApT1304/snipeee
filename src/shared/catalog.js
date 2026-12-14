// Every cosmetic in the game, ported from ShopCatalog.lua. Items are purely
// visual; `Data` is read by the renderers (cards, chips, avatars, effects).
//
// Exclusives: on Roblox these cost Robux. In VR they are earned by reaching a
// ranked tier (UnlockTier, based on your peak rating) and can never be bought
// with chips.

export const CATEGORIES = [
  { Id: 'CardBack', Name: 'Card Backs', Icon: '🂠', Equippable: true, Blurb: 'The back of your hole cards. Everyone at the table sees it.' },
  { Id: 'Felt', Name: 'Table Felts', Icon: '◐', Equippable: true, Blurb: 'Your table colour. Applies to every table you sit at.' },
  { Id: 'ChipSet', Name: 'Chip Sets', Icon: '◉', Equippable: true, Blurb: 'The chips you bet with. Stacks and pots use your set.' },
  { Id: 'Frame', Name: 'Avatar Frames', Icon: '◯', Equippable: true, Blurb: 'The ring around your avatar at the table.' },
  { Id: 'Title', Name: 'Titles', Icon: '✎', Equippable: true, Blurb: 'A tag shown under your name at the table.' },
  { Id: 'Emote', Name: 'Emotes', Icon: '☺', Equippable: false, Blurb: 'Always available to use at the table.' },
  { Id: 'WinEffect', Name: 'Win Effects', Icon: '✸', Equippable: true, Blurb: 'Celebration effect that plays when you scoop a pot.' },
];

export const RARITIES = {
  Common: { Order: 1, Color: '#aab4c3' },
  Rare: { Order: 2, Color: '#4696ff' },
  Epic: { Order: 3, Color: '#af5aff' },
  Legendary: { Order: 4, Color: '#ffaf28' },
  Mythic: { Order: 5, Color: '#ff466e' },
};

const ITEMS = [
  // ------------------------------------------------------------ Card backs
  { Id: 'back_classic', Category: 'CardBack', Name: 'Classic Red', Rarity: 'Common', Price: 0, Default: true, Description: 'The timeless casino standard.', Data: { Color1: '#be1e2d', Color2: '#780a19', Accent: '#ffffff', Pattern: '♦', PatternColor: '#ff96a0' } },
  { Id: 'back_navy', Category: 'CardBack', Name: 'Midnight Navy', Rarity: 'Common', Price: 1500, Description: 'Cool, calm, collected.', Data: { Color1: '#1e3c8c', Color2: '#0a143c', Accent: '#dce6ff', Pattern: '♠', PatternColor: '#7896e6' } },
  { Id: 'back_emerald', Category: 'CardBack', Name: 'Emerald Lattice', Rarity: 'Rare', Price: 4000, Description: 'Woven green and gold, fit for a lucky streak.', Data: { Color1: '#14965a', Color2: '#053c28', Accent: '#ffd76e', Pattern: '✣', PatternColor: '#8ce6aa' } },
  { Id: 'back_carbon', Category: 'CardBack', Name: 'Carbon Fiber', Rarity: 'Rare', Price: 5500, Description: 'Engineered for speed. Stealthy at the table.', Data: { Color1: '#373a42', Color2: '#121216', Accent: '#00dcff', Pattern: '▚', PatternColor: '#50555f' } },
  { Id: 'back_sunset', Category: 'CardBack', Name: 'Vegas Sunset', Rarity: 'Epic', Price: 12000, Description: 'Neon skies over the Strip.', Data: { Color1: '#ff783c', Color2: '#a01e8c', Accent: '#fff096', Pattern: '☀', PatternColor: '#ffc878' } },
  { Id: 'back_galaxy', Category: 'CardBack', Name: 'Cosmic Galaxy', Rarity: 'Epic', Price: 15000, Description: 'Your bluffs are out of this world.', Data: { Color1: '#5a28c8', Color2: '#0a0528', Accent: '#c8dcff', Pattern: '✦', PatternColor: '#aa8cff', Shimmer: true } },
  { Id: 'back_gold', Category: 'CardBack', Name: '24K Gold Leaf', Rarity: 'Legendary', Price: 40000, Description: 'Solid gold, hand-pressed. Shines in the light.', Data: { Color1: '#ffd75a', Color2: '#aa6e14', Accent: '#ffffe6', Pattern: '♛', PatternColor: '#fff0aa', Shimmer: true } },
  { Id: 'back_dragon', Category: 'CardBack', Name: 'Crimson Dragon', Rarity: 'Mythic', Price: 90000, Description: 'Forged in dragonfire. Only the boldest dare.', Data: { Color1: '#ff2828', Color2: '#1e0000', Accent: '#ffc83c', Pattern: '龍', PatternColor: '#ff8c3c', Shimmer: true } },
  // Exclusives (card backs)
  { Id: 'back_x_sakura', Category: 'CardBack', Name: 'Sakura Bloom', Rarity: 'Legendary', Exclusive: true, UnlockTier: 'Gold', Price: 0, Description: 'Ranked exclusive. Cherry blossoms drifting over pink silk.', Data: { Color1: '#ffaac8', Color2: '#b43c78', Accent: '#fff5fa', Pattern: '✿', PatternColor: '#ffdceb', Shimmer: true } },
  { Id: 'back_x_diamond', Category: 'CardBack', Name: 'Black Diamond', Rarity: 'Legendary', Exclusive: true, UnlockTier: 'Diamond', Price: 0, Description: 'Ranked exclusive. Faceted obsidian with a diamond core.', Data: { Color1: '#282d3c', Color2: '#05050a', Accent: '#96e6ff', Pattern: '◆', PatternColor: '#78c8ff', Shimmer: true } },
  { Id: 'back_x_phoenix', Category: 'CardBack', Name: 'Phoenix Rising', Rarity: 'Mythic', Exclusive: true, UnlockTier: 'Master', Price: 0, Description: 'Ranked exclusive. Reborn from the ashes of every bad beat.', Data: { Color1: '#ff961e', Color2: '#8c0a3c', Accent: '#fffac8', Pattern: '🔥', PatternColor: '#ffd278', Shimmer: true } },
  { Id: 'back_x_void', Category: 'CardBack', Name: 'Event Horizon', Rarity: 'Mythic', Exclusive: true, UnlockTier: 'Legend', Price: 0, Description: "Ranked exclusive. Nothing escapes. Not even your opponents' chips.", Data: { Color1: '#7800ff', Color2: '#000000', Accent: '#00ffe6', Pattern: '◉', PatternColor: '#c878ff', Shimmer: true } },

  // ------------------------------------------------------------ Felts
  { Id: 'felt_green', Category: 'Felt', Name: 'Casino Green', Rarity: 'Common', Price: 0, Default: true, Description: 'Classic baize green.', Data: { Color1: '#1e7846', Color2: '#0a3c23', Rail: '#462819', RailAccent: '#c89650' } },
  { Id: 'felt_blue', Category: 'Felt', Name: 'Ocean Blue', Rarity: 'Common', Price: 2000, Description: 'Deep water. Deep stacks.', Data: { Color1: '#1e5aaa', Color2: '#0a2350', Rail: '#23232d', RailAccent: '#96b4dc' } },
  { Id: 'felt_burgundy', Category: 'Felt', Name: 'Burgundy Velvet', Rarity: 'Rare', Price: 6000, Description: 'Plush, rich, and very private.', Data: { Color1: '#8c1932', Color2: '#3c0514', Rail: '#190f0f', RailAccent: '#e6be6e' } },
  { Id: 'felt_noir', Category: 'Felt', Name: 'Noir', Rarity: 'Rare', Price: 7500, Description: 'Black felt for black tie games.', Data: { Color1: '#2d2d34', Color2: '#0c0c10', Rail: '#500a0f', RailAccent: '#dcdcdc' } },
  { Id: 'felt_purple', Category: 'Felt', Name: 'Royal Purple', Rarity: 'Epic', Price: 16000, Description: 'Reserved for royalty and royal flushes.', Data: { Color1: '#6e32b4', Color2: '#280a50', Rail: '#1e1428', RailAccent: '#ffd25a' } },
  { Id: 'felt_neon', Category: 'Felt', Name: 'Neon Grid', Rarity: 'Legendary', Price: 45000, Description: 'Synthwave nights in the digital casino.', Data: { Color1: '#140a32', Color2: '#05000f', Rail: '#ff28a0', RailAccent: '#00f0ff', Glow: '#00f0ff' } },
  { Id: 'felt_vault', Category: 'Felt', Name: 'Golden Vault', Rarity: 'Mythic', Price: 120000, Description: 'A table made of pure ambition.', Data: { Color1: '#c89632', Color2: '#5a370a', Rail: '#140f0a', RailAccent: '#fff0b4', Glow: '#ffd25a' } },
  // Exclusives (felts)
  { Id: 'felt_x_ice', Category: 'Felt', Name: 'Glacier', Rarity: 'Legendary', Exclusive: true, UnlockTier: 'Platinum', Price: 0, Description: 'Ranked exclusive. A table carved from arctic ice.', Data: { Color1: '#aae6ff', Color2: '#286eaa', Rail: '#e6f5ff', RailAccent: '#5ac8ff', Glow: '#b4f0ff' } },
  { Id: 'felt_x_galaxy', Category: 'Felt', Name: 'Nebula', Rarity: 'Mythic', Exclusive: true, UnlockTier: 'Diamond', Price: 0, Description: 'Ranked exclusive. Deal the cards among the stars.', Data: { Color1: '#8c3cdc', Color2: '#0a0028', Rail: '#0f0a1e', RailAccent: '#ff8ce6', Glow: '#c878ff' } },
  { Id: 'felt_x_lava', Category: 'Felt', Name: 'Molten Core', Rarity: 'Mythic', Exclusive: true, UnlockTier: 'Master', Price: 0, Description: 'Ranked exclusive. Play on the edge of a volcano.', Data: { Color1: '#ff5a14', Color2: '#3c0500', Rail: '#191414', RailAccent: '#ffaa28', Glow: '#ff6e1e' } },
  { Id: 'felt_x_diamond', Category: 'Felt', Name: 'Diamond Club', Rarity: 'Mythic', Exclusive: true, UnlockTier: 'Legend', Price: 0, Description: 'Ranked exclusive. The most exclusive seat in the house.', Data: { Color1: '#e6f0ff', Color2: '#788cb4', Rail: '#141928', RailAccent: '#b4e6ff', Glow: '#c8f0ff' } },

  // ------------------------------------------------------------ Chip sets
  { Id: 'chips_classic', Category: 'ChipSet', Name: 'Classic Clay', Rarity: 'Common', Price: 0, Default: true, Description: 'Red, white and true.', Data: { Main: '#c8282d', Stripe: '#ffffff', Center: '#ebe1d2' } },
  { Id: 'chips_onyx', Category: 'ChipSet', Name: 'Onyx', Rarity: 'Rare', Price: 3500, Description: 'Black chips. High value energy.', Data: { Main: '#19191e', Stripe: '#e6be5a', Center: '#3c3c46' } },
  { Id: 'chips_ice', Category: 'ChipSet', Name: 'Frostbite', Rarity: 'Rare', Price: 5000, Description: 'Ice cold under pressure.', Data: { Main: '#8cd2ff', Stripe: '#ffffff', Center: '#dcf5ff' } },
  { Id: 'chips_jade', Category: 'ChipSet', Name: 'Imperial Jade', Rarity: 'Epic', Price: 14000, Description: 'Carved from a single block of jade.', Data: { Main: '#28aa6e', Stripe: '#ffdc78', Center: '#bef0d2' } },
  { Id: 'chips_plasma', Category: 'ChipSet', Name: 'Plasma Core', Rarity: 'Legendary', Price: 38000, Description: 'Unstable. Glowing. Probably fine.', Data: { Main: '#ff32c8', Stripe: '#00fff0', Center: '#28003c', Glow: true } },

  // ------------------------------------------------------------ Frames
  { Id: 'frame_none', Category: 'Frame', Name: 'Simple Ring', Rarity: 'Common', Price: 0, Default: true, Description: 'Clean and minimal.', Data: { Colors: ['#5a5f6e', '#5a5f6e'], Thickness: 3 } },
  { Id: 'frame_silver', Category: 'Frame', Name: 'Polished Silver', Rarity: 'Common', Price: 2500, Description: 'A little shine never hurt anyone.', Data: { Colors: ['#ffffff', '#828ca0'], Thickness: 4 } },
  { Id: 'frame_gold', Category: 'Frame', Name: 'Gilded', Rarity: 'Rare', Price: 7000, Description: 'Gold trim for winners.', Data: { Colors: ['#ffe68c', '#be7814'], Thickness: 5 } },
  { Id: 'frame_toxic', Category: 'Frame', Name: 'Toxic', Rarity: 'Epic', Price: 15000, Description: 'Radioactive levels of tilt.', Data: { Colors: ['#aaff32', '#147828'], Thickness: 5, Spin: true } },
  { Id: 'frame_rainbow', Category: 'Frame', Name: 'Prismatic', Rarity: 'Legendary', Price: 42000, Description: 'Every colour, endlessly spinning.', Data: { Colors: ['#ff3c3c', '#ffc828', '#3cff78', '#3ca0ff', '#c850ff'], Thickness: 6, Spin: true } },
  { Id: 'frame_inferno', Category: 'Frame', Name: 'Inferno Crown', Rarity: 'Mythic', Price: 100000, Description: 'The table is on fire. So are you.', Data: { Colors: ['#fff078', '#ff7814', '#c81414'], Thickness: 7, Spin: true, Crown: true } },

  // ------------------------------------------------------------ Titles
  { Id: 'title_rookie', Category: 'Title', Name: 'Rookie', Rarity: 'Common', Price: 0, Default: true, Description: 'Everyone starts somewhere.', Data: { Text: 'Rookie', Color1: '#aab4c3', Color2: '#aab4c3' } },
  { Id: 'title_grinder', Category: 'Title', Name: 'The Grinder', Rarity: 'Common', Price: 1000, Description: 'One hand at a time.', Data: { Text: 'The Grinder', Color1: '#96dca0', Color2: '#96dca0' } },
  { Id: 'title_shark', Category: 'Title', Name: 'Card Shark', Rarity: 'Rare', Price: 5000, Description: 'Smells blood in the water.', Data: { Text: 'Card Shark', Color1: '#5ab4ff', Color2: '#2864dc' } },
  { Id: 'title_bluff', Category: 'Title', Name: 'Bluff Master', Rarity: 'Epic', Price: 12000, Description: 'Seven-deuce is a premium hand, actually.', Data: { Text: 'Bluff Master', Color1: '#dc78ff', Color2: '#783cff' } },
  { Id: 'title_highroller', Category: 'Title', Name: 'High Roller', Rarity: 'Legendary', Price: 35000, Description: 'Money is just a number.', Data: { Text: 'High Roller', Color1: '#ffe678', Color2: '#ff961e' } },
  { Id: 'title_legend', Category: 'Title', Name: 'Living Legend', Rarity: 'Mythic', Price: 150000, Description: "They'll tell stories about your river cards.", Data: { Text: 'Living Legend', Color1: '#ff5078', Color2: '#ffd250' } },

  // ------------------------------------------------------------ Emotes
  { Id: 'emote_gg', Category: 'Emote', Name: 'Good Game', Rarity: 'Common', Price: 0, Default: true, Description: 'Sportsmanship.', Data: { Icon: '🤝', Text: 'GG!' } },
  { Id: 'emote_nice', Category: 'Emote', Name: 'Nice Hand', Rarity: 'Common', Price: 0, Default: true, Description: 'Respect the play.', Data: { Icon: '👏', Text: 'Nice hand!' } },
  { Id: 'emote_think', Category: 'Emote', Name: 'Hmm...', Rarity: 'Common', Price: 0, Default: true, Description: 'Tanking intensifies.', Data: { Icon: '🤔', Text: 'Hmm...' } },
  { Id: 'emote_lol', Category: 'Emote', Name: 'LOL', Rarity: 'Common', Price: 800, Description: 'That river though.', Data: { Icon: '😂', Text: 'LOL' } },
  { Id: 'emote_cool', Category: 'Emote', Name: 'Too Cool', Rarity: 'Rare', Price: 2500, Description: 'Sunglasses on. Poker face engaged.', Data: { Icon: '😎', Text: 'Easy.' } },
  { Id: 'emote_cry', Category: 'Emote', Name: 'Bad Beat', Rarity: 'Rare', Price: 2500, Description: 'Two outer on the river. Again.', Data: { Icon: '😭', Text: 'Bad beat...' } },
  { Id: 'emote_fire', Category: 'Emote', Name: 'On Fire', Rarity: 'Epic', Price: 7500, Description: 'Heater mode activated.', Data: { Icon: '🔥', Text: "I'm on fire!" } },
  { Id: 'emote_money', Category: 'Emote', Name: 'Make It Rain', Rarity: 'Epic', Price: 9000, Description: 'Ship it.', Data: { Icon: '💸', Text: 'Ship it!' } },
  { Id: 'emote_crown', Category: 'Emote', Name: 'Bow Down', Rarity: 'Legendary', Price: 25000, Description: 'Kneel before the chip leader.', Data: { Icon: '👑', Text: 'Bow down.' } },

  // ------------------------------------------------------------ Win effects
  { Id: 'effect_none', Category: 'WinEffect', Name: 'Chip Splash', Rarity: 'Common', Price: 0, Default: true, Description: 'A modest shower of chips.', Data: { Symbols: ['●'], Colors: ['#ffdc78', '#ffffff'], Count: 14, Spread: 160 } },
  { Id: 'effect_suits', Category: 'WinEffect', Name: 'Suit Storm', Rarity: 'Rare', Price: 6000, Description: 'Spades, hearts, diamonds, clubs. Everywhere.', Data: { Symbols: ['♠', '♥', '♦', '♣'], Colors: ['#ffffff', '#ff465a'], Count: 24, Spread: 240 } },
  { Id: 'effect_stars', Category: 'WinEffect', Name: 'Starburst', Rarity: 'Epic', Price: 14000, Description: 'A supernova of success.', Data: { Symbols: ['✦', '✧', '★'], Colors: ['#fff096', '#96c8ff', '#ff96ff'], Count: 30, Spread: 300 } },
  { Id: 'effect_money', Category: 'WinEffect', Name: 'Money Rain', Rarity: 'Legendary', Price: 40000, Description: 'Cash falls from the ceiling.', Data: { Symbols: ['💵', '💰', '◆'], Colors: ['#78ff8c', '#ffdc5a'], Count: 34, Spread: 380, Rain: true } },
  { Id: 'effect_royal', Category: 'WinEffect', Name: 'Royal Decree', Rarity: 'Mythic', Price: 110000, Description: 'Crowns, gold, and a fanfare of glory.', Data: { Symbols: ['👑', '♛', '✦'], Colors: ['#ffd750', '#ff5a78'], Count: 44, Spread: 460, Rain: true } },
];

export const ITEM_LIST = ITEMS;
export const ITEMS_BY_ID = Object.fromEntries(ITEMS.map((i) => [i.Id, i]));
export const DEFAULTS = {};
export const BY_CATEGORY = Object.fromEntries(CATEGORIES.map((c) => [c.Id, []]));
for (const item of ITEMS) {
  BY_CATEGORY[item.Category].push(item);
  if (item.Default && !DEFAULTS[item.Category]) DEFAULTS[item.Category] = item.Id;
}
// Chip items first (by price, then name), exclusives last (by unlock order).
const TIER_ORDER = ['Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Master', 'Legend'];
for (const list of Object.values(BY_CATEGORY)) {
  list.sort((a, b) => {
    if (!!a.Exclusive !== !!b.Exclusive) return a.Exclusive ? 1 : -1;
    if (a.Exclusive) return TIER_ORDER.indexOf(a.UnlockTier) - TIER_ORDER.indexOf(b.UnlockTier);
    return a.Price - b.Price || a.Name.localeCompare(b.Name);
  });
}

export function getItem(id) {
  return ITEMS_BY_ID[id];
}

export const FEATURED_COUNT = 4;
export const FEATURED_DISCOUNT = 0.3;

/** UTC day number, like Roblox's os.time() // 86400. */
export function dayNumber(ms = Date.now()) {
  return Math.floor(ms / 86400000);
}

function seeded(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** Deterministic daily rotation: same featured items for everyone on a given UTC day. */
export function getFeatured(day) {
  const pool = ITEMS.filter((i) => !i.Default && !i.Exclusive).map((i) => i.Id).sort();
  const rng = seeded(day * 7919 + 17);
  const out = [];
  for (let k = 0; k < Math.min(FEATURED_COUNT, pool.length); k++) out.push(pool.splice(Math.floor(rng() * pool.length), 1)[0]);
  return out;
}

/** Chip price. Exclusives cannot be bought with chips (Infinity). */
export function getPrice(id, featured = []) {
  const item = ITEMS_BY_ID[id];
  if (!item || item.Exclusive) return Infinity;
  if (featured.includes(id)) return Math.floor((item.Price * (1 - FEATURED_DISCOUNT)) / 50 + 0.5) * 50;
  return item.Price;
}
