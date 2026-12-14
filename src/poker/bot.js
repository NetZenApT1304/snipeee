// AI opponents: estimate equity with a Monte Carlo simulation, then decide
// using pot odds plus a personality (tightness / aggression / bluffing).

import { createDeck, shuffle, sameCard } from './cards.js';
import { evaluateBest, compareScores } from './evaluator.js';

export const PERSONALITIES = {
  rock: { label: 'Tight', tightness: 0.1, aggression: 0.3, bluff: 0.03 },
  shark: { label: 'Solid', tightness: 0.04, aggression: 0.6, bluff: 0.08 },
  maniac: { label: 'Loose', tightness: -0.08, aggression: 0.85, bluff: 0.2 },
  station: { label: 'Calls a lot', tightness: -0.12, aggression: 0.2, bluff: 0.02 },
};

export const BOT_NAMES = [
  'Ace Ventura', 'Lucky Lou', 'River Rita', 'Bluff Daddy', 'Chip Norris', 'Queen Bee',
  'Big Slick', 'Dealer Dan', 'Pocket Pat', 'All-In Al', 'Nina Nuts', 'Flop Floyd',
];

/** Win probability (ties count half) against `opponents` random hands. */
export function estimateEquity(hole, board, opponents, iterations = 250, rng = Math.random) {
  const known = [...hole, ...board];
  const remaining = createDeck().filter((c) => !known.some((k) => sameCard(k, c)));
  let score = 0;
  for (let it = 0; it < iterations; it++) {
    // Partial shuffle: we need 2*opponents + missing board cards.
    const need = opponents * 2 + (5 - board.length);
    for (let i = 0; i < need; i++) {
      const j = i + Math.floor(rng() * (remaining.length - i));
      [remaining[i], remaining[j]] = [remaining[j], remaining[i]];
    }
    let k = 0;
    const fullBoard = [...board];
    while (fullBoard.length < 5) fullBoard.push(remaining[k++]);
    const mine = evaluateBest([...hole, ...fullBoard]).score;
    let result = 1; // 1 win, 0.5 tie, 0 loss
    let ties = 0;
    for (let o = 0; o < opponents; o++) {
      const theirs = evaluateBest([remaining[k++], remaining[k++], ...fullBoard]).score;
      const c = compareScores(mine, theirs);
      if (c < 0) {
        result = 0;
        break;
      }
      if (c === 0) ties++;
    }
    if (result === 1 && ties > 0) result = 1 / (ties + 1);
    score += result;
  }
  return score / iterations;
}

function roundTo(amount, unit) {
  return Math.max(unit, Math.round(amount / unit) * unit);
}

/** Choose an action for the player to act. Returns { type, amount? }. */
export function decideBotAction(game, { rng = Math.random, iterations = 250 } = {}) {
  const legal = game.legalActions();
  const p = game.players[legal.seat];
  const persona = PERSONALITIES[p.meta.personality] || PERSONALITIES.shark;
  const opponents = game.liveSeats().length - 1;
  const equity = estimateEquity(p.hole, game.board, opponents, iterations, rng);

  // Fair-share equity is 1/(opponents+1); measure strength relative to that.
  const fair = 1 / (opponents + 1);
  const strength = equity - fair - persona.tightness;
  const pot = legal.pot;
  const potOdds = legal.toCall > 0 ? legal.toCall / (pot + legal.toCall) : 0;
  const bb = game.bigBlind;

  const raiseTo = (fractionOfPot) => {
    const target = legal.currentBet + Math.max(legal.minRaiseTo - legal.currentBet, (pot + legal.toCall) * fractionOfPot);
    return Math.min(legal.maxRaiseTo, Math.max(legal.minRaiseTo, roundTo(target, bb / 2)));
  };
  const roll = rng();

  // Monster: raise big (sometimes slow-play).
  if (strength > 0.35 && legal.raise && roll < 0.55 + persona.aggression * 0.4) {
    const frac = 0.6 + persona.aggression * 0.8 + rng() * 0.4;
    return { type: 'raise', amount: raiseTo(frac) };
  }
  // Good hand: value raise sometimes, otherwise call/check.
  if (strength > 0.15) {
    if (legal.raise && roll < persona.aggression * 0.6) return { type: 'raise', amount: raiseTo(0.5 + rng() * 0.4) };
    return legal.check ? { type: 'check' } : { type: 'call' };
  }
  // Bluff.
  if (legal.raise && roll < persona.bluff && p.stack > bb * 10) {
    return { type: 'raise', amount: raiseTo(0.5 + rng() * 0.5) };
  }
  if (legal.check) return { type: 'check' };
  // Call if equity justifies the price (looser players need less).
  const margin = 0.02 + persona.tightness;
  const cheap = legal.toCall <= bb && equity > fair * 0.6;
  if (equity >= potOdds + margin || cheap) return { type: 'call' };
  return { type: 'fold' };
}
