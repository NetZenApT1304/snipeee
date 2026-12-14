// No-limit Texas Hold'em engine. Pure logic, no rendering.
// Seats are indices into `players`. Raise amounts are "raise to" totals for the street.

import { createDeck, shuffle } from './cards.js';
import { evaluateBest, compareScores } from './evaluator.js';

export const PHASE = {
  WAITING: 'waiting',
  PREFLOP: 'preflop',
  FLOP: 'flop',
  TURN: 'turn',
  RIVER: 'river',
  COMPLETE: 'complete',
};

const BETTING_PHASES = [PHASE.PREFLOP, PHASE.FLOP, PHASE.TURN, PHASE.RIVER];

export class PokerGame {
  constructor({ smallBlind, bigBlind, rng = Math.random, onEvent = () => {} }) {
    this.smallBlind = smallBlind;
    this.bigBlind = bigBlind;
    this.rng = rng;
    this.onEvent = onEvent;
    this.players = [];
    this.dealer = -1;
    this.phase = PHASE.WAITING;
    this.board = [];
    this.deck = [];
    this.toAct = -1;
    this.currentBet = 0;
    this.minRaise = bigBlind;
    this.handNumber = 0;
    this.results = null;
  }

  addPlayer({ id, name, stack, isHuman = false, meta = {}, empty = false }) {
    const p = {
      id,
      name,
      stack,
      isHuman,
      meta,
      empty,
      sittingOut: false,
      hole: [],
      inHand: false,
      folded: false,
      allIn: false,
      bet: 0,
      totalBet: 0,
      hasActed: false,
      lastAction: null,
    };
    this.players.push(p);
    return this.players.length - 1;
  }

  replacePlayer(seat, data) {
    const old = this.players[seat];
    this.players[seat] = { ...old, empty: false, sittingOut: false, meta: {}, ...data, hole: [], inHand: false, folded: false, allIn: false, bet: 0, totalBet: 0, hasActed: false, lastAction: null };
  }

  /** Empty a seat (a bot leaves). */
  vacate(seat) {
    this.replacePlayer(seat, { id: null, name: '', stack: 0, isHuman: false, empty: true });
  }

  setBlinds(smallBlind, bigBlind) {
    this.smallBlind = smallBlind;
    this.bigBlind = bigBlind;
  }

  canPlay(p) {
    return !p.empty && !p.sittingOut && p.stack > 0;
  }

  emit(type, data = {}) {
    this.onEvent({ type, ...data });
  }

  get isBetting() {
    return BETTING_PHASES.includes(this.phase);
  }

  get pot() {
    return this.players.reduce((s, p) => s + p.totalBet, 0);
  }

  /** Chips already gathered into the middle (excludes the current street's bets). */
  get collectedPot() {
    return this.players.reduce((s, p) => s + p.totalBet - p.bet, 0);
  }

  nextSeat(from, pred) {
    const n = this.players.length;
    for (let i = 1; i <= n; i++) {
      const s = (from + i + n) % n;
      if (pred(this.players[s], s)) return s;
    }
    return -1;
  }

  canAct(p) {
    return p.inHand && !p.folded && !p.allIn;
  }

  needsAction(p) {
    return this.canAct(p) && (!p.hasActed || p.bet < this.currentBet);
  }

  liveSeats() {
    return this.players.map((p, i) => i).filter((i) => this.players[i].inHand && !this.players[i].folded);
  }

  startHand() {
    if (this.isBetting) throw new Error('Hand already in progress');
    for (const p of this.players) {
      Object.assign(p, { hole: [], inHand: this.canPlay(p), folded: false, allIn: false, bet: 0, totalBet: 0, hasActed: false, lastAction: null });
    }
    const dealt = this.players.filter((p) => p.inHand);
    if (dealt.length < 2) return false;

    this.handNumber++;
    this.results = null;
    this.board = [];
    this.deck = shuffle(createDeck(), this.rng);
    this.dealer = this.nextSeat(this.dealer < 0 ? this.players.length - 1 : this.dealer, (p) => p.inHand);
    const headsUp = dealt.length === 2;
    const sb = headsUp ? this.dealer : this.nextSeat(this.dealer, (p) => p.inHand);
    const bb = this.nextSeat(sb, (p) => p.inHand);
    this.sbSeat = sb;
    this.bbSeat = bb;

    this.phase = PHASE.PREFLOP;
    this.commit(this.players[sb], Math.min(this.smallBlind, this.players[sb].stack));
    this.players[sb].lastAction = { type: 'blind', amount: this.players[sb].bet };
    this.commit(this.players[bb], Math.min(this.bigBlind, this.players[bb].stack));
    this.players[bb].lastAction = { type: 'blind', amount: this.players[bb].bet };
    this.currentBet = this.bigBlind;
    this.minRaise = this.bigBlind;

    // Deal two cards to each player, starting left of the dealer.
    for (let round = 0; round < 2; round++) {
      let s = this.dealer;
      for (let k = 0; k < dealt.length; k++) {
        s = this.nextSeat(s, (p) => p.inHand);
        this.players[s].hole.push(this.deck.pop());
      }
    }

    this.toAct = bb;
    this.emit('handStart', { handNumber: this.handNumber, dealer: this.dealer, sb, bb });
    this.toAct = this.nextSeat(bb, (p) => this.needsAction(p));
    this.advance(true);
    return true;
  }

  commit(p, amount) {
    const amt = Math.max(0, Math.min(amount, p.stack));
    p.stack -= amt;
    p.bet += amt;
    p.totalBet += amt;
    if (p.stack === 0) p.allIn = true;
    return amt;
  }

  legalActions() {
    if (!this.isBetting || this.toAct < 0) return null;
    const p = this.players[this.toAct];
    const toCall = Math.min(this.currentBet - p.bet, p.stack);
    const maxTo = p.bet + p.stack;
    const canRaise = maxTo > this.currentBet && !p.hasActed && this.othersCanRespond(p);
    return {
      seat: this.toAct,
      fold: true,
      check: toCall === 0,
      call: toCall > 0,
      toCall,
      raise: canRaise,
      minRaiseTo: canRaise ? Math.min(this.currentBet + this.minRaise, maxTo) : 0,
      maxRaiseTo: canRaise ? maxTo : 0,
      currentBet: this.currentBet,
      pot: this.pot,
    };
  }

  /** True if at least one other live player still has chips to respond to a raise. */
  othersCanRespond(p) {
    return this.players.some((o) => o !== p && this.canAct(o));
  }

  /**
   * action: { type: 'fold' | 'check' | 'call' | 'raise' | 'allin', amount?: raiseTo }
   */
  act(action) {
    const legal = this.legalActions();
    if (!legal) throw new Error('No action expected');
    const seat = this.toAct;
    const p = this.players[seat];
    let type = action.type;

    if (type === 'allin') {
      if (legal.raise) {
        type = 'raise';
        action = { type, amount: legal.maxRaiseTo };
      } else type = legal.call ? 'call' : 'check';
    }
    if (type === 'check' && !legal.check) throw new Error('Cannot check');
    if (type === 'call' && !legal.call) type = 'check';

    switch (type) {
      case 'fold':
        p.folded = true;
        p.lastAction = { type: 'fold' };
        break;
      case 'check':
        p.lastAction = { type: 'check' };
        break;
      case 'call': {
        const amt = this.commit(p, legal.toCall);
        p.lastAction = { type: p.allIn ? 'allin' : 'call', amount: amt };
        break;
      }
      case 'raise': {
        if (!legal.raise) throw new Error('Cannot raise');
        let to = Math.round(action.amount);
        to = Math.max(legal.minRaiseTo, Math.min(to, legal.maxRaiseTo));
        const increment = to - this.currentBet;
        this.commit(p, to - p.bet);
        if (increment >= this.minRaise) {
          this.minRaise = increment;
          // A full raise re-opens the action for everyone else.
          for (const o of this.players) if (o !== p) o.hasActed = false;
        }
        this.currentBet = Math.max(this.currentBet, p.bet);
        p.lastAction = { type: p.allIn ? 'allin' : 'raise', amount: p.bet };
        break;
      }
      default:
        throw new Error(`Unknown action ${type}`);
    }
    p.hasActed = true;
    this.emit('action', { seat, action: p.lastAction });
    this.advance();
  }

  advance(fromStart = false) {
    const live = this.liveSeats();
    if (live.length === 1) {
      this.awardUncontested(live[0]);
      return;
    }
    const actors = live.map((s) => this.players[s]).filter((p) => !p.allIn);
    const highestBet = Math.max(...live.map((s) => this.players[s].bet));
    let roundDone;
    if (actors.length === 0) roundDone = true;
    else if (actors.length === 1 && actors[0].bet >= highestBet) roundDone = true;
    else roundDone = actors.every((p) => p.hasActed && p.bet === this.currentBet);

    if (!roundDone) {
      const from = fromStart ? this.toAct - 1 : this.toAct;
      this.toAct = this.nextSeat(from, (p) => this.needsAction(p));
      this.emit('turn', { seat: this.toAct });
      return;
    }
    this.nextStreet();
  }

  nextStreet() {
    for (const p of this.players) {
      p.bet = 0;
      p.hasActed = false;
    }
    this.currentBet = 0;
    this.minRaise = this.bigBlind;
    this.toAct = -1;

    if (this.phase === PHASE.RIVER) {
      this.showdown();
      return;
    }
    this.deck.pop(); // burn
    if (this.phase === PHASE.PREFLOP) {
      this.board.push(this.deck.pop(), this.deck.pop(), this.deck.pop());
      this.phase = PHASE.FLOP;
    } else if (this.phase === PHASE.FLOP) {
      this.board.push(this.deck.pop());
      this.phase = PHASE.TURN;
    } else {
      this.board.push(this.deck.pop());
      this.phase = PHASE.RIVER;
    }
    for (const p of this.players) if (p.inHand && !p.folded && !p.allIn) p.lastAction = null;

    const actors = this.liveSeats().filter((s) => !this.players[s].allIn);
    const runout = actors.length <= 1;
    this.emit('street', { phase: this.phase, board: [...this.board], runout });
    if (runout) {
      this.nextStreet();
      return;
    }
    this.toAct = this.nextSeat(this.dealer, (p) => this.canAct(p));
    this.emit('turn', { seat: this.toAct });
  }

  /** Build main pot + side pots from total contributions. */
  computePots() {
    const live = this.liveSeats();
    const levels = [...new Set(live.map((s) => this.players[s].totalBet))].sort((a, b) => a - b);
    const pots = [];
    let prev = 0;
    for (const level of levels) {
      let amount = 0;
      for (const p of this.players) amount += Math.min(p.totalBet, level) - Math.min(p.totalBet, prev);
      const eligible = live.filter((s) => this.players[s].totalBet >= level);
      if (amount > 0) pots.push({ amount, eligible });
      prev = level;
    }
    // Folded players' chips above the highest live contribution go to the last pot.
    const assigned = pots.reduce((s, p) => s + p.amount, 0);
    const leftover = this.pot - assigned;
    if (leftover > 0 && pots.length) pots[pots.length - 1].amount += leftover;
    return pots;
  }

  /** Seats ordered starting left of the dealer, used for odd-chip distribution. */
  seatOrderFromDealer() {
    const n = this.players.length;
    return Array.from({ length: n }, (_, i) => (this.dealer + 1 + i) % n);
  }

  /** Return the part of the biggest bet nobody else matched. */
  refundUncalled() {
    const sorted = this.players.map((p, i) => [p.totalBet, i]).sort((a, b) => b[0] - a[0]);
    const [[top, seat], [second] = [0]] = sorted;
    if (top > second) {
      const p = this.players[seat];
      const refund = top - second;
      p.totalBet -= refund;
      p.stack += refund;
      if (p.stack > 0) p.allIn = false;
      return { seat, amount: refund };
    }
    return null;
  }

  showdown() {
    this.refund = this.refundUncalled();
    const live = this.liveSeats();
    const hands = {};
    for (const s of live) hands[s] = evaluateBest([...this.players[s].hole, ...this.board]);

    const winnings = {};
    const potResults = [];
    const order = this.seatOrderFromDealer();
    for (const pot of this.computePots()) {
      let winners = [];
      let best = null;
      for (const s of pot.eligible) {
        const c = best ? compareScores(hands[s].score, best) : 1;
        if (c > 0) {
          best = hands[s].score;
          winners = [s];
        } else if (c === 0) winners.push(s);
      }
      winners.sort((a, b) => order.indexOf(a) - order.indexOf(b));
      const share = Math.floor(pot.amount / winners.length);
      let rem = pot.amount - share * winners.length;
      for (const w of winners) {
        const amt = share + (rem-- > 0 ? 1 : 0);
        winnings[w] = (winnings[w] || 0) + amt;
      }
      potResults.push({ amount: pot.amount, winners });
    }
    this.finishHand(winnings, { showdown: true, hands, pots: potResults });
  }

  awardUncontested(seat) {
    this.refund = this.refundUncalled();
    this.finishHand({ [seat]: this.pot }, { showdown: false, hands: {}, pots: [{ amount: this.pot, winners: [seat] }] });
  }

  finishHand(winnings, info) {
    const potSize = this.pot;
    for (const [s, amt] of Object.entries(winnings)) this.players[s].stack += amt;
    for (const p of this.players) p.bet = 0;
    this.phase = PHASE.COMPLETE;
    this.toAct = -1;
    this.results = {
      ...info,
      refund: this.refund,
      potSize,
      contributed: Object.fromEntries(this.players.map((p, i) => [i, p.totalBet])),
      winnings: Object.fromEntries(Object.entries(winnings).map(([k, v]) => [Number(k), v])),
      net: Object.fromEntries(this.players.map((p, i) => [i, (winnings[i] || 0) - p.totalBet])),
    };
    this.emit('handEnd', { results: this.results });
  }

  /** Serializable view of the table (used by the renderer). */
  snapshot() {
    return {
      phase: this.phase,
      board: [...this.board],
      dealer: this.dealer,
      toAct: this.toAct,
      currentBet: this.currentBet,
      pot: this.pot,
      collectedPot: this.collectedPot,
      handNumber: this.handNumber,
      results: this.results,
      smallBlind: this.smallBlind,
      bigBlind: this.bigBlind,
      players: this.players.map((p) => ({
        id: p.id,
        name: p.name,
        isHuman: p.isHuman,
        meta: p.meta,
        stack: p.stack,
        bet: p.bet,
        totalBet: p.totalBet,
        inHand: p.inHand,
        empty: p.empty,
        sittingOut: p.sittingOut,
        folded: p.folded,
        allIn: p.allIn,
        hole: [...p.hole],
        lastAction: p.lastAction,
      })),
    };
  }
}
