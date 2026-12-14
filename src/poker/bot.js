// AI opponents, ported from BotBrain.lua. Each bot has a personality
// (tightness / aggression / bluff frequency) and a skill value that controls how
// accurately it estimates its equity (Monte Carlo vs random hands + pot odds).

import { createDeck, sameCard } from './cards.js';
import { evaluateBest, compareScores } from './evaluator.js';
import { BY_CATEGORY } from '../shared/catalog.js';

export const BOT_NAMES = [
  'Ace_Ventura', 'LuckyLuna', 'RiverRat', 'NutsOrBust', 'ChipChaser', 'FoldEmFrank', 'BluffBaron',
  'PocketRockets', 'SlowRollSally', 'TiltedTom', 'QueenOfDiamonds', 'DeuceBigalow', 'AllInAlice',
  'CheckRaiseKai', 'SharkBait', 'KickerKing', 'FlopHouse', 'TurnTurner', 'Maverick', 'DonkLord',
  'NitNancy', 'LAGlord', 'FishTank', 'Gutshot_Gus', 'BoatBuilder', 'SuitedSam', 'MuckMaster',
  'StraightShooter', 'TheDealer', 'PaintedJack', 'RoyalRiley', 'HighCardHank', 'BigBlindBetty',
  'SnapCaller', 'TankTina', 'OverpairOllie', 'BellyBuster', 'WheelWendy', 'RunnerRunner',
];

export const BOT_COLORS = ['#eb5757', '#f2994a', '#f2c94c', '#6fcf97', '#56ccf2', '#2f80ed', '#9b51e0', '#bb6bd9', '#ff78b4'];

export const STYLES = [
  { Label: 'Rock', Tightness: 0.75, Aggression: 0.25, Bluff: 0.02 },
  { Label: 'TAG', Tightness: 0.6, Aggression: 0.65, Bluff: 0.07 },
  { Label: 'LAG', Tightness: 0.35, Aggression: 0.8, Bluff: 0.14 },
  { Label: 'Station', Tightness: 0.3, Aggression: 0.2, Bluff: 0.03 },
  { Label: 'Maniac', Tightness: 0.2, Aggression: 0.95, Bluff: 0.22 },
  { Label: 'Solid', Tightness: 0.5, Aggression: 0.5, Bluff: 0.06 },
];

const pick = (arr, rng) => arr[Math.floor(rng() * arr.length)];

/** Win probability (ties split) against `opponents` random hands. */
export function estimateEquity(hole, board, opponents, sims = 150, rng = Math.random) {
  const known = [...hole, ...board];
  const deck = createDeck().filter((c) => !known.some((k) => sameCard(k, c)));
  const needBoard = 5 - board.length;
  const need = needBoard + opponents * 2;
  let total = 0;
  for (let it = 0; it < sims; it++) {
    for (let i = 0; i < need; i++) {
      const j = i + Math.floor(rng() * (deck.length - i));
      [deck[i], deck[j]] = [deck[j], deck[i]];
    }
    const full = board.concat(deck.slice(0, needBoard));
    const mine = evaluateBest([...hole, ...full]).score;
    let beaten = false;
    let ties = 0;
    for (let o = 0; o < opponents; o++) {
      const s = evaluateBest([deck[needBoard + o * 2], deck[needBoard + o * 2 + 1], ...full]).score;
      const c = compareScores(s, mine);
      if (c > 0) {
        beaten = true;
        break;
      }
      if (c === 0) ties++;
    }
    if (!beaten) total += 1 / (ties + 1);
  }
  return total / sims;
}

/** Random cosmetic loadout; skilled bots tend to flex rarer items. Bots never wear exclusives. */
export function randomCosmetics(rng, skill) {
  const out = {};
  for (const cat of ['CardBack', 'ChipSet', 'Frame', 'Title']) {
    const list = BY_CATEGORY[cat].filter((i) => !i.Exclusive);
    const maxIndex = Math.min(list.length, Math.max(1, Math.floor(list.length * (0.35 + skill * 0.75))));
    out[cat] = list[Math.floor(rng() * maxIndex)].Id;
  }
  return out;
}

export class BotBrain {
  constructor(skill, rng = Math.random, style = null) {
    this.rng = rng;
    this.skill = Math.min(1, Math.max(0, skill));
    const s = style ?? pick(STYLES, rng);
    const pull = this.skill * 0.5; // skilled bots drift toward balanced play
    this.style = s.Label;
    this.tightness = s.Tightness * (1 - pull) + 0.55 * pull;
    this.aggression = s.Aggression * (1 - pull) + 0.6 * pull;
    this.bluff = s.Bluff * (1 - pull) + 0.07 * pull;
  }

  /** Seconds to "think" before acting. Big decisions sometimes tank. */
  thinkTime(bigDecision = false) {
    const r = this.rng();
    if (bigDecision && r < 0.25) return 2.5 + this.rng() * 2.5;
    return 0.7 + this.rng() * 1.5;
  }

  /** Decide for the seat to act in `game`. Returns { type, amount? }. */
  decide(game) {
    const legal = game.legalActions();
    const p = game.players[legal.seat];
    const rng = this.rng;
    const opponents = Math.max(1, game.liveSeats().length - 1);
    const opp = Math.min(opponents, 4);
    const sims = Math.floor(70 + 150 * this.skill);
    let equity = estimateEquity(p.hole, game.board, opp, sims, rng);
    equity = Math.min(1, Math.max(0, equity + (rng() - 0.5) * 0.22 * (1 - this.skill)));
    const relative = equity * (opp + 1); // 1.0 == average hand
    const toCall = legal.toCall;
    const pot = legal.pot;
    const potOdds = toCall / Math.max(1, pot + toCall);
    const r = rng();
    const step = game.smallBlind;
    const preflop = game.board.length === 0;

    const raiseTo = (fraction) => {
      let target = preflop ? Math.max(legal.currentBet, game.bigBlind) * (2.4 + fraction) : legal.currentBet + (pot + toCall) * fraction;
      target = Math.round(target / step) * step;
      target = Math.min(legal.maxRaiseTo, Math.max(legal.minRaiseTo, target));
      if (target >= legal.maxRaiseTo * 0.8) target = legal.maxRaiseTo; // mostly committed: just shove
      return { type: 'raise', amount: target };
    };

    if (toCall <= 0) {
      const valueLine = 1.75 - this.aggression * 0.45;
      if (legal.raise && relative > valueLine && r < 0.55 + this.aggression * 0.4) {
        if (relative > 2.8 && r < 0.08) return { type: 'raise', amount: legal.maxRaiseTo };
        return raiseTo(0.45 + rng() * 0.5);
      }
      if (legal.raise && !preflop && r < this.bluff) return raiseTo(0.35 + rng() * 0.3);
      return { type: 'check' };
    }

    const commit = toCall / Math.max(1, p.stack + p.bet);
    const raiseLine = 2.25 - this.aggression * 0.35;
    if (legal.raise && relative > raiseLine && r < 0.45 + this.aggression * 0.35) {
      if (relative > 2.9 && commit > 0.25) return { type: 'raise', amount: legal.maxRaiseTo };
      return raiseTo(0.6 + rng() * 0.6);
    }
    let threshold = potOdds + (this.tightness - 0.5) * 0.14 + commit * 0.12;
    if (toCall <= game.bigBlind && preflop) threshold -= 0.06 * (1 - this.tightness); // cheap completes
    if (equity >= threshold) return { type: 'call' };
    if (legal.raise && commit < 0.25 && r < this.bluff * 0.6) return raiseTo(0.7 + rng() * 0.4);
    return { type: 'fold' };
  }
}

/** Create a bot seat: name, colour, brain, cosmetics. */
export function makeBot({ skill, stack, usedNames = [], rng = Math.random }) {
  const free = BOT_NAMES.filter((n) => !usedNames.includes(n));
  const name = pick(free.length ? free : BOT_NAMES, rng);
  const brain = new BotBrain(skill, rng);
  return {
    id: `bot:${name}`,
    name,
    stack,
    isHuman: false,
    meta: { brain, color: pick(BOT_COLORS, rng), cosmetics: randomCosmetics(rng, skill), level: 1 + Math.floor(skill * 40 + rng() * 10), style: brain.style },
  };
}
