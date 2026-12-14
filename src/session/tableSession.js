// A running poker table: paces the engine's events for the renderer, runs the
// bots, the human's turn timer, pre-actions, emotes and hand bookkeeping.
// Casual and ranked tables extend this with their own rules.

import { PokerGame, PHASE } from '../poker/game.js';
import { describeHand } from '../poker/evaluator.js';
import { Config } from '../shared/config.js';
import { getItem, BY_CATEGORY } from '../shared/catalog.js';
import { commas } from '../shared/format.js';

export const HUMAN = 0;
const BOT_EMOTES = ['emote_gg', 'emote_nice', 'emote_think', 'emote_lol', 'emote_cool', 'emote_cry', 'emote_fire'];

export class TableSession {
  constructor({ profile, mode, name, smallBlind, bigBlind, turnTime, rng = Math.random, now = () => performance.now() / 1000 }) {
    this.profile = profile;
    this.mode = mode;
    this.name = name;
    this.turnTime = turnTime;
    this.rng = rng;
    this.now = now;
    this.queue = [];
    this.log = [];
    this.listeners = {};
    this.stopped = false;
    this.pumping = false;
    this.awaitingHuman = false;
    this.turnDeadline = 0;
    this.lastTick = 0;
    this.preAction = null;
    this.timeouts = 0;
    this.emotes = []; // { seat, id, until }
    this.banner = null;
    this.speed = 1;
    this.handStartStacks = [];
    this.settledHand = 0;
    this.game = new PokerGame({ smallBlind, bigBlind, rng, onEvent: (ev) => this.queue.push({ ev, snap: this.game.snapshot() }) });
  }

  // ---- events --------------------------------------------------------------
  on(event, fn) {
    (this.listeners[event] ??= new Set()).add(fn);
  }

  emit(event, ...args) {
    for (const fn of this.listeners[event] ?? []) fn(...args);
  }

  changed() {
    this.emit('change');
  }

  addLog(text) {
    this.log.push(text);
    if (this.log.length > 40) this.log.shift();
    this.changed();
  }

  get human() {
    return this.game.players[HUMAN];
  }

  sleep(ms) {
    const fast = this.profile.setting('FastAnimations') ? 0.6 : 1;
    return new Promise((r) => setTimeout(r, (ms * fast) / this.speed));
  }

  // ---- hooks for subclasses --------------------------------------------------
  beforeHand() {}
  /** Return false to stop dealing. */
  async afterHand() {
    return true;
  }
  humanCanAct() {
    return true;
  }

  // ---- lifecycle ---------------------------------------------------------------
  start() {
    this.emit('setup');
    this.loop();
  }

  stop() {
    this.stopped = true;
    this.awaitingHuman = false;
  }

  async loop() {
    if (this.pumping || this.stopped) return;
    this.pumping = true;
    try {
      while (!this.stopped) {
        // Present queued engine events with pacing.
        while (this.queue.length && !this.stopped) {
          const { ev, snap } = this.queue.shift();
          this.present(ev, snap);
          await this.sleep(this.delayFor(ev));
        }
        if (this.stopped) return;
        const g = this.game;
        if (g.isBetting) {
          const p = g.players[g.toAct];
          if (p.isHuman) {
            if (this.applyPreAction()) continue;
            this.awaitingHuman = true;
            this.turnDeadline = this.now() + this.turnTime;
            this.emit('sfx', 'turn');
            this.changed();
            return; // resumed by humanAct / timeout
          }
          const legal = g.legalActions();
          const big = legal.toCall > legal.pot * 0.5;
          await this.sleep(p.meta.brain.thinkTime(big) * 1000 * 0.7);
          if (this.stopped) return;
          g.act(p.meta.brain.decide(g));
          continue;
        }
        if (g.phase === PHASE.COMPLETE && this.settledHand !== g.handNumber) {
          this.settledHand = g.handNumber;
          this.recordHumanHand();
          await this.sleep((g.results.showdown ? Config.ShowdownDelay : Config.BetweenHandsDelay * 0.6) * 1000);
          if (this.stopped) return;
          const cont = await this.afterHand(g.results);
          this.changed();
          if (!cont || this.stopped) return;
        }
        // Deal the next hand.
        this.beforeHand();
        this.handStartStacks = g.players.map((p) => p.stack);
        if (!g.startHand()) {
          this.addLog('Waiting for players…');
          return;
        }
        this.banner = null;
      }
    } finally {
      this.pumping = false;
    }
  }

  delayFor(ev) {
    const out = !this.human.inHand || this.human.folded ? 0.6 : 1;
    switch (ev.type) {
      case 'handStart':
        return 1100 * out;
      case 'action':
        return 500 * out;
      case 'street':
        return (ev.runout ? 1500 : 800) * out;
      default:
        return 0;
    }
  }

  // ---- presenting events -----------------------------------------------------------
  present(ev, snap) {
    const reveal = ev.type === 'handEnd' && ev.results.showdown;
    this.emit('present', ev, snap, { reveal });
    const name = (s) => (s === HUMAN ? 'You' : snap.players[s].name);
    switch (ev.type) {
      case 'handStart':
        this.addLog(`Hand #${ev.handNumber}  •  Blinds ${commas(this.game.smallBlind)}/${commas(this.game.bigBlind)}`);
        this.emit('sfx', 'shuffle');
        break;
      case 'action': {
        const a = ev.action;
        const you = ev.seat === HUMAN;
        const verb = {
          fold: you ? 'fold' : 'folds',
          check: you ? 'check' : 'checks',
          call: `${you ? 'call' : 'calls'} ${commas(a.amount)}`,
          raise: `${you ? 'raise' : 'raises'} to ${commas(a.amount)}`,
          allin: `${you ? 'go' : 'goes'} all in (${commas(snap.players[ev.seat].totalBet)})`,
        }[a.type];
        this.addLog(`${name(ev.seat)} ${verb}`);
        this.emit('sfx', a.type === 'check' ? 'check' : a.type === 'fold' ? 'fold' : a.type === 'allin' ? 'allin' : 'chips');
        break;
      }
      case 'street':
        this.addLog(`${{ flop: 'Flop', turn: 'Turn', river: 'River' }[ev.phase]}: ${ev.board.map((c) => cardText(c)).join(' ')}`);
        break;
      case 'handEnd':
        this.onHandEnd(ev.results, snap);
        break;
    }
  }

  onHandEnd(r, snap) {
    const winners = Object.keys(r.winnings).map(Number);
    if (r.refund && r.refund.amount > 0) this.addLog(`${commas(r.refund.amount)} uncalled returned to ${r.refund.seat === HUMAN ? 'you' : snap.players[r.refund.seat].name}`);
    for (const s of winners) {
      const how = r.showdown ? ` with ${r.hands[s].name}` : '';
      this.addLog(`${s === HUMAN ? 'You win' : snap.players[s].name + ' wins'} ${commas(r.winnings[s])}${how}`);
    }
    const top = winners[0];
    const best = r.showdown ? r.hands[top] : null;
    this.banner = {
      title: winners.length > 1 ? 'SPLIT POT' : top === HUMAN ? 'YOU WIN!' : `${snap.players[top].name.toUpperCase()} WINS`,
      sub: `${commas(r.potSize - (r.refund?.amount ?? 0))} chips${best ? '  •  ' + best.name : ''}`,
      winners,
      cards: best ? best.cards : [],
      you: winners.includes(HUMAN),
    };
    for (const s of winners) this.emit('win', s, s === HUMAN ? this.profile.equipped('WinEffect') : 'effect_none');
    this.emit('sfx', winners.includes(HUMAN) ? 'win' : 'pot');

    // Bots react to big pots now and then.
    if (r.potSize >= this.game.bigBlind * 20) {
      for (let s = 1; s < snap.players.length; s++) {
        const p = snap.players[s];
        if (p.empty || !p.inHand || this.rng() > 0.3) continue;
        const won = winners.includes(s);
        const pool = won ? ['emote_cool', 'emote_fire', 'emote_lol', 'emote_gg'] : r.showdown ? ['emote_cry', 'emote_nice', 'emote_gg'] : ['emote_think', 'emote_nice'];
        setTimeout(() => this.showEmote(s, pool[Math.floor(this.rng() * pool.length)]), 600 + this.rng() * 1500);
      }
    }
    this.changed();
  }

  recordHumanHand() {
    const me = this.human;
    const r = this.game.results;
    if (!me.inHand) return;
    const allCards = [...me.hole, ...this.game.board];
    const evalInfo = allCards.length >= 5 && r.showdown && !me.folded ? r.hands[HUMAN] : null;
    this.profile.recordHand({
      won: r.winnings[HUMAN] || 0,
      contributed: r.contributed[HUMAN] || 0,
      potTotal: r.potSize,
      showedDown: r.showdown && !me.folded,
      allIn: me.allIn,
      folded: me.folded,
      mode: this.mode,
      eval: evalInfo ? { score: evalInfo.score, name: evalInfo.name } : null,
    });
  }

  // ---- emotes ----------------------------------------------------------------------
  showEmote(seat, id) {
    if (this.stopped || !getItem(id)) return;
    this.emotes = this.emotes.filter((e) => e.seat !== seat);
    this.emotes.push({ seat, id, until: this.now() + 3 });
    this.emit('emote', seat, id);
    this.emit('sfx', 'emote');
    this.changed();
  }

  ownedEmotes() {
    return BY_CATEGORY.Emote.filter((i) => this.profile.owns(i.Id));
  }

  // ---- human input -----------------------------------------------------------------
  legal() {
    if (!this.awaitingHuman || this.stopped) return null;
    return this.game.legalActions();
  }

  humanAct(type, amount, { timedOut = false } = {}) {
    const l = this.legal();
    if (!l) return false;
    if (type === 'call' && !l.call) type = 'check';
    if (type === 'check' && !l.check) return false;
    if (type === 'raise' && !l.raise) {
      if (l.call) type = 'call';
      else return false;
    }
    this.awaitingHuman = false;
    this.preAction = null;
    if (!timedOut) this.timeouts = 0;
    this.game.act(type === 'raise' ? { type, amount } : { type });
    this.afterHumanAction();
    this.changed();
    this.loop();
    return true;
  }

  afterHumanAction() {}

  setPreAction(kind) {
    this.preAction = this.preAction === kind ? null : kind;
    this.changed();
  }

  applyPreAction() {
    const kind = this.preAction;
    if (!kind) return false;
    const l = this.game.legalActions();
    this.preAction = null;
    let action = null;
    if (kind === 'checkfold') action = l.check ? 'check' : 'fold';
    else if (kind === 'check') action = l.check ? 'check' : null;
    else if (kind === 'callany') action = l.check ? 'check' : 'call';
    if (!action) return false;
    this.game.act({ type: action });
    this.afterHumanAction();
    return true;
  }

  /** Call every frame: turn timer, timeout ticks, emote expiry. */
  tick() {
    const t = this.now();
    if (this.emotes.some((e) => e.until < t)) {
      this.emotes = this.emotes.filter((e) => e.until >= t);
      this.changed();
    }
    if (!this.awaitingHuman) return;
    const left = this.turnDeadline - t;
    if (left <= 5 && left > 0 && Math.ceil(left) !== this.lastTick) {
      this.lastTick = Math.ceil(left);
      this.emit('sfx', 'tick');
    }
    if (left <= 0) this.onTimeout();
  }

  timeLeft() {
    return this.awaitingHuman ? Math.max(0, this.turnDeadline - this.now()) : 0;
  }

  onTimeout() {
    const l = this.legal();
    if (!l) return;
    this.timeouts++;
    this.addLog('You ran out of time.');
    this.humanAct(l.check ? 'check' : 'fold', 0, { timedOut: true });
  }

  handName() {
    const me = this.human;
    if (!me.inHand || me.hole.length < 2 || me.folded) return '';
    return describeHand([...me.hole, ...this.game.board]);
  }

  snapshot() {
    return this.game.snapshot();
  }
}

export function cardText(c) {
  const r = { 10: '10', 11: 'J', 12: 'Q', 13: 'K', 14: 'A' }[c.rank] ?? String(c.rank);
  return r + { s: '♠', h: '♥', d: '♦', c: '♣' }[c.suit];
}
