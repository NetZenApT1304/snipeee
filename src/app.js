// Game controller: lobby ↔ table, hand flow pacing, bots, and wallet updates.

import { PokerGame, PHASE } from './poker/game.js';
import { decideBotAction, PERSONALITIES, BOT_NAMES } from './poker/bot.js';
import { describeHand } from './poker/evaluator.js';
import { SUIT_SYMBOLS, rankChar } from './poker/cards.js';
import { TABLES, getItem } from './economy/catalog.js';
import { formatChips } from './economy/wallet.js';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const HUMAN = 0;

export function prettyCard(c) {
  return (c.rank === 10 ? '10' : rankChar(c.rank)) + SUIT_SYMBOLS[c.suit];
}

export class App {
  constructor({ wallet, view, sfx }) {
    this.wallet = wallet;
    this.view = view;
    this.sfx = sfx;
    this.mode = 'lobby';
    this.lobbyTab = 'tables';
    this.table = null;
    this.game = null;
    this.queue = [];
    this.pumping = false;
    this.awaitingHuman = false;
    this.awaitingRebuy = false;
    this.leaveAfterHand = false;
    this.topUpPending = false;
    this.raiseTo = 0;
    this.log = [];
    this.toast = null;
    this.listeners = new Set();
    this.speed = 1;

    view.onDeal = () => sfx.card();
    wallet.onChange(() => this.changed());
    this.applyCosmetics();
  }

  onChange(fn) {
    this.listeners.add(fn);
  }

  changed() {
    for (const fn of this.listeners) fn();
  }

  notify(text, color) {
    this.toast = { text, color, until: performance.now() + 3500 };
    this.changed();
  }

  addLog(text) {
    this.log.push(text);
    if (this.log.length > 6) this.log.shift();
    this.changed();
  }

  applyCosmetics() {
    const eq = this.wallet.state.equipped;
    this.view.setFelt(getItem(eq.felt).color);
    this.view.setCardBack(getItem(eq.back));
  }

  // ---- Lobby actions ---------------------------------------------------------
  claimDaily() {
    const amt = this.wallet.claimDaily();
    if (amt) {
      this.sfx.coin();
      this.notify(`Daily bonus: +${formatChips(amt)} chips!`, '#7dff9b');
    }
  }

  claimRescue() {
    const amt = this.wallet.claimRescue();
    if (amt) {
      this.sfx.coin();
      this.notify(`The house spots you ${formatChips(amt)} chips. Good luck!`, '#7dff9b');
    }
  }

  buy(id) {
    const res = this.wallet.purchase(id);
    if (res.ok) {
      this.sfx.coin();
      this.applyCosmetics();
      this.notify(`Purchased ${getItem(id).name}!`, '#7dff9b');
    } else this.notify(res.reason, '#ff8a8a');
  }

  equip(id) {
    if (this.wallet.equip(id)) this.applyCosmetics();
    this.changed();
  }

  // ---- Table lifecycle ---------------------------------------------------------
  newBot(table, usedNames) {
    const names = BOT_NAMES.filter((n) => !usedNames.includes(n));
    const name = names[Math.floor(Math.random() * names.length)];
    const keys = Object.keys(PERSONALITIES);
    const personality = keys[Math.floor(Math.random() * keys.length)];
    const steps = (table.maxBuyIn - table.minBuyIn) / table.bigBlind;
    const stack = table.minBuyIn + Math.floor(Math.random() * (steps + 1)) * table.bigBlind;
    return { id: `bot-${name}`, name, stack, isHuman: false, meta: { personality } };
  }

  joinTable(tableId) {
    const table = TABLES.find((t) => t.id === tableId);
    const stack = this.wallet.buyIn(table);
    if (!stack) {
      this.notify(`You need ${formatChips(table.minBuyIn)} chips to sit here.`, '#ff8a8a');
      return;
    }
    this.sfx.chips();
    this.table = table;
    this.mode = 'table';
    this.log = [];
    this.leaveAfterHand = false;
    this.awaitingRebuy = false;
    this.topUpPending = false;
    const game = new PokerGame({
      smallBlind: table.smallBlind,
      bigBlind: table.bigBlind,
      onEvent: (ev) => this.queue.push({ ev, snap: game.snapshot() }),
    });
    game.addPlayer({ id: 'you', name: 'You', stack, isHuman: true });
    const used = [];
    for (let i = 0; i < table.bots; i++) {
      const b = this.newBot(table, used);
      used.push(b.name);
      game.addPlayer(b);
    }
    this.game = game;
    this.view.setupSeats(game.players);
    this.view.render(game.snapshot());
    this.addLog(`Sat down at ${table.name} with ${formatChips(stack)} chips.`);
    this.changed();
    this.startHand();
  }

  leaveTable() {
    const g = this.game;
    if (!g) return;
    const me = g.players[HUMAN];
    if (g.isBetting && me.inHand && !me.folded) {
      this.leaveAfterHand = !this.leaveAfterHand;
      this.notify(this.leaveAfterHand ? 'You will leave after this hand.' : 'Staying at the table.');
      return;
    }
    this.wallet.cashOut(me.stack);
    this.notify(`Cashed out ${formatChips(me.stack)} chips.`, '#ffd36b');
    this.game = null;
    this.table = null;
    this.queue = [];
    this.awaitingHuman = false;
    this.awaitingRebuy = false;
    this.mode = 'lobby';
    this.view.clearTable();
    this.changed();
  }

  rebuy() {
    const g = this.game;
    if (!g) return;
    const me = g.players[HUMAN];
    const amt = this.wallet.rebuy(this.table, me.stack);
    if (!amt) {
      this.notify('Not enough chips in your bank to rebuy.', '#ff8a8a');
      return;
    }
    me.stack += amt;
    this.sfx.chips();
    this.addLog(`You add ${formatChips(amt)} chips.`);
    this.view.render(g.snapshot());
    if (this.awaitingRebuy) {
      this.awaitingRebuy = false;
      this.startHand();
    }
    this.changed();
  }

  toggleTopUp() {
    if (!this.game) return;
    const g = this.game;
    if (!g.isBetting && !this.pumping) return this.rebuy();
    this.topUpPending = !this.topUpPending;
    this.changed();
  }

  startHand() {
    const g = this.game;
    if (!g.startHand()) {
      this.addLog('Not enough players.');
      return;
    }
    this.pump();
  }

  // ---- Human actions -----------------------------------------------------------
  legal() {
    if (!this.awaitingHuman || !this.game) return null;
    return this.game.legalActions();
  }

  setRaise(amount) {
    const l = this.legal();
    if (!l?.raise) return;
    this.raiseTo = Math.max(l.minRaiseTo, Math.min(l.maxRaiseTo, Math.round(amount)));
    this.changed();
  }

  nudgeRaise(dir) {
    const l = this.legal();
    if (!l?.raise) return;
    this.setRaise(this.raiseTo + dir * this.game.bigBlind);
  }

  potRaise(frac) {
    const l = this.legal();
    if (!l?.raise) return;
    this.setRaise(l.currentBet + (l.pot + l.toCall) * frac);
  }

  humanAct(type) {
    const l = this.legal();
    if (!l) return;
    if (type === 'call' && !l.call) type = 'check';
    if (type === 'check' && !l.check) return;
    if (type === 'raise' && !l.raise) return;
    this.awaitingHuman = false;
    this.game.act(type === 'raise' ? { type, amount: this.raiseTo } : { type });
    this.wallet.updateSeatedStack(this.game.players[HUMAN].stack);
    this.changed();
    this.pump();
  }

  humanHandName() {
    const g = this.game;
    if (!g) return '';
    const me = g.players[HUMAN];
    if (!me.inHand || me.hole.length < 2) return '';
    return describeHand([...me.hole, ...g.board]);
  }

  // ---- Hand flow -----------------------------------------------------------------
  delayFor(ev) {
    const folded = this.game?.players[HUMAN].folded || !this.game?.players[HUMAN].inHand;
    const f = (folded ? 0.6 : 1) / this.speed;
    switch (ev.type) {
      case 'handStart':
        return 900 * f;
      case 'action':
        return 550 * f;
      case 'street':
        return (ev.runout ? 1400 : 750) * f;
      default:
        return 0;
    }
  }

  present(ev, snap) {
    const reveal = ev.type === 'handEnd' && ev.results.showdown;
    const handDescriptions = {};
    if (ev.type === 'handEnd') for (const [s, h] of Object.entries(ev.results.hands)) handDescriptions[s] = h.name;
    this.view.render(snap, { reveal, humanSeat: HUMAN, handDescriptions });

    switch (ev.type) {
      case 'handStart':
        this.addLog(`— Hand #${ev.handNumber} · ${snap.players[ev.dealer].name} deals —`);
        break;
      case 'action': {
        const p = snap.players[ev.seat];
        const a = ev.action;
        const who = p.isHuman ? 'You' : p.name;
        const verb = { fold: 'fold', check: 'check', call: `call ${formatChips(a.amount)}`, raise: `raise to ${formatChips(a.amount)}`, allin: `go ALL IN (${formatChips(p.bet)})` }[a.type];
        this.addLog(`${who} ${p.isHuman ? verb : verb.replace(/^(\w+)/, (m) => (m === 'go' ? 'goes' : m + 's'))}`);
        if (a.type === 'check') this.sfx.check();
        else if (a.type !== 'fold') this.sfx.chips();
        break;
      }
      case 'street': {
        const name = { flop: 'Flop', turn: 'Turn', river: 'River' }[ev.phase];
        this.addLog(`${name}: ${ev.board.map(prettyCard).join(' ')}`);
        break;
      }
      case 'turn':
        if (ev.seat === HUMAN) this.sfx.turn();
        break;
      case 'handEnd': {
        const r = ev.results;
        for (const [s, amt] of Object.entries(r.winnings)) {
          const p = snap.players[s];
          const how = r.showdown ? ` with ${r.hands[s].name}` : '';
          this.addLog(`${p.isHuman ? 'You win' : p.name + ' wins'} ${formatChips(amt)}${how}`);
        }
        if (r.winnings[HUMAN]) this.sfx.win();
        else this.sfx.chips();
        break;
      }
    }
  }

  async pump() {
    if (this.pumping) return;
    this.pumping = true;
    const g = this.game;
    try {
      while (this.game === g) {
        while (this.queue.length && this.game === g) {
          const { ev, snap } = this.queue.shift();
          this.present(ev, snap);
          await sleep(this.delayFor(ev));
        }
        if (this.game !== g) return;
        if (g.isBetting) {
          const p = g.players[g.toAct];
          if (p.isHuman) {
            const l = g.legalActions();
            this.raiseTo = l.raise ? Math.min(l.maxRaiseTo, Math.max(l.minRaiseTo, l.currentBet + Math.round((l.pot + l.toCall) * 0.5))) : 0;
            this.awaitingHuman = true;
            this.changed();
            return;
          }
          await sleep((450 + Math.random() * 700) / this.speed);
          if (this.game !== g) return;
          g.act(decideBotAction(g, { iterations: 200 }));
          continue;
        }
        if (g.phase === PHASE.COMPLETE) {
          const next = await this.afterHand(g);
          if (next && this.game === g && g.startHand()) continue;
          return;
        }
        return;
      }
    } finally {
      this.pumping = false;
    }
  }

  async afterHand(g) {
    const me = g.players[HUMAN];
    const r = g.results;
    if (me.inHand) this.wallet.recordHand({ won: (r.winnings[HUMAN] || 0) > 0, net: r.net[HUMAN], potSize: r.potSize });
    this.wallet.updateSeatedStack(me.stack);
    await sleep((r.showdown ? 4200 : 2200) / this.speed);
    if (this.game !== g) return false;

    // Busted bots leave; fresh ones sit down.
    g.players.forEach((p, i) => {
      if (!p.isHuman && p.stack < g.bigBlind) {
        const nb = this.newBot(this.table, g.players.map((q) => q.name));
        this.addLog(`${p.name} is busted. ${nb.name} sits down.`);
        g.replacePlayer(i, nb);
      }
    });

    if (this.leaveAfterHand) {
      this.leaveAfterHand = false;
      this.leaveTable();
      return false;
    }
    if (this.topUpPending) {
      this.topUpPending = false;
      const amt = this.wallet.rebuy(this.table, me.stack);
      if (amt) {
        me.stack += amt;
        this.addLog(`You top up with ${formatChips(amt)} chips.`);
      }
    }
    if (me.stack <= 0) {
      this.awaitingRebuy = true;
      this.view.render(g.snapshot(), { humanSeat: HUMAN });
      this.addLog('You are out of chips!');
      this.changed();
      return false;
    }
    this.view.render(g.snapshot(), { humanSeat: HUMAN });
    return true;
  }

  update() {
    if (this.toast && performance.now() > this.toast.until) {
      this.toast = null;
      this.changed();
    }
  }
}

export { HUMAN };
