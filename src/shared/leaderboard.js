// Top-50 boards for RP and chips. Until VR has a multiplayer server, the board
// ranks you against a fixed field of club bots (labelled as bots in the UI),
// the way the Roblox board ranks you against everyone on the server.

import { BOT_NAMES } from '../poker/bot.js';
import { getRank } from './ranks.js';

function seeded(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 2 ** 32;
  };
}

let field = null;
function botField() {
  if (field) return field;
  const rng = seeded(4242);
  field = BOT_NAMES.map((name) => {
    const r = rng();
    const rating = Math.round(r ** 1.6 * 2300);
    const chips = Math.round((2000 + rng() ** 2.2 * 900000) / 50) * 50;
    return { name, rating, chips, bot: true };
  });
  return field;
}

/** kind: 'Rating' | 'Chips' */
export function getLeaderboard(kind, you) {
  const key = kind === 'Rating' ? 'rating' : 'chips';
  const list = [...botField(), { name: you.name, rating: you.rating, chips: you.chips, you: true }]
    .sort((a, b) => b[key] - a[key])
    .map((e, i) => ({ ...e, rank: i + 1, value: e[key], rankName: getRank(e.rating).Display }));
  const yours = list.find((e) => e.you);
  return { top: list.slice(0, 50), you: yours, total: list.length };
}
