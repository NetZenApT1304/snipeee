export const SUITS = ['s', 'h', 'd', 'c'];
export const RANKS = [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];

const RANK_CHARS = { 10: 'T', 11: 'J', 12: 'Q', 13: 'K', 14: 'A' };
const CHAR_RANKS = { T: 10, J: 11, Q: 12, K: 13, A: 14 };

export const SUIT_SYMBOLS = { s: '♠', h: '♥', d: '♦', c: '♣' };
export const SUIT_NAMES = { s: 'spades', h: 'hearts', d: 'diamonds', c: 'clubs' };

export function rankChar(rank) {
  return RANK_CHARS[rank] ?? String(rank);
}

export function cardToString(card) {
  return rankChar(card.rank) + card.suit;
}

/** Parse "As", "Td", "9c" into a card object. */
export function parseCard(str) {
  const r = str[0].toUpperCase();
  const rank = CHAR_RANKS[r] ?? Number(r);
  const suit = str[1].toLowerCase();
  if (!RANKS.includes(rank) || !SUITS.includes(suit)) throw new Error(`Bad card: ${str}`);
  return { rank, suit };
}

export function parseCards(str) {
  return str.trim().split(/\s+/).map(parseCard);
}

export function createDeck() {
  const deck = [];
  for (const suit of SUITS) for (const rank of RANKS) deck.push({ rank, suit });
  return deck;
}

/** Fisher–Yates shuffle (in place). */
export function shuffle(arr, rng = Math.random) {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

export function sameCard(a, b) {
  return a.rank === b.rank && a.suit === b.suit;
}
