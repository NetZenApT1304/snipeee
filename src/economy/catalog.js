// Tables you can buy into, and cosmetic items you can buy with chips.

export const TABLES = [
  { id: 'rookie', name: 'Rookie Room', smallBlind: 10, bigBlind: 20, minBuyIn: 1000, maxBuyIn: 2000, bots: 3 },
  { id: 'pro', name: 'Pro Lounge', smallBlind: 50, bigBlind: 100, minBuyIn: 5000, maxBuyIn: 10000, bots: 4 },
  { id: 'highroller', name: 'High Roller Suite', smallBlind: 250, bigBlind: 500, minBuyIn: 25000, maxBuyIn: 50000, bots: 5 },
];

export const SHOP_ITEMS = [
  // Table felts
  { id: 'felt-green', category: 'felt', name: 'Classic Green', price: 0, color: '#1f6b3a' },
  { id: 'felt-blue', category: 'felt', name: 'Royal Blue', price: 5000, color: '#1d3f8a' },
  { id: 'felt-crimson', category: 'felt', name: 'Crimson', price: 15000, color: '#8a1d2a' },
  { id: 'felt-purple', category: 'felt', name: 'Amethyst', price: 30000, color: '#5b2a86' },
  { id: 'felt-black', category: 'felt', name: 'Midnight', price: 75000, color: '#1a1a22' },
  // Card backs
  { id: 'back-red', category: 'back', name: 'Red Diamond', price: 0, color: '#b3202a', accent: '#ffffff' },
  { id: 'back-blue', category: 'back', name: 'Blue Lattice', price: 2000, color: '#1f4fb3', accent: '#dfe8ff' },
  { id: 'back-gold', category: 'back', name: 'Gold Foil', price: 25000, color: '#a77a12', accent: '#fff1b8' },
  { id: 'back-neon', category: 'back', name: 'Neon Grid', price: 50000, color: '#0b0b1a', accent: '#29f0ff' },
];

export function getItem(id) {
  return SHOP_ITEMS.find((i) => i.id === id);
}

export function getTable(id) {
  return TABLES.find((t) => t.id === id);
}
