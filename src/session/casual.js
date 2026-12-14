// Casual cash tables (CasualManager.lua): 6-max, topped up with bots to the
// target occupancy, buy-in / add chips / rebuy, sit out, cash out on leave.

import { TableSession, HUMAN } from './tableSession.js';
import { Config } from '../shared/config.js';
import { makeBot } from '../poker/bot.js';
import { commas } from '../shared/format.js';

export class CasualSession extends TableSession {
  constructor({ profile, stake, buyIn, tableNumber = 1, rng = Math.random, now }) {
    super({ profile, mode: 'casual', name: `${stake.Name} #${tableNumber}`, smallBlind: stake.SmallBlind, bigBlind: stake.BigBlind, turnTime: Config.TurnTime, rng, now });
    this.stake = stake;
    this.busted = false;
    this.addChipsPending = false;
    const g = this.game;
    g.addPlayer({ id: 'you', name: profile.data.Name, stack: buyIn, isHuman: true, meta: this.humanMeta() });
    for (let i = 1; i < Config.MaxSeats; i++) g.addPlayer({ id: null, name: '', stack: 0, empty: true });
    while (this.occupied() < Config.CasualTargetOccupancy) this.addBot(true);
  }

  humanMeta() {
    const p = this.profile;
    return { cosmetics: p.cosmetics(), level: p.level, rank: p.rank.Display };
  }

  occupied() {
    return this.game.players.filter((p) => !p.empty).length;
  }

  addBot(silent = false) {
    const g = this.game;
    const empty = g.players.map((p, i) => (p.empty ? i : -1)).filter((i) => i > 0);
    if (!empty.length) return;
    const seat = empty[Math.floor(this.rng() * empty.length)];
    const s = this.stake;
    const steps = (s.MaxBuyIn - s.MinBuyIn) / s.BigBlind;
    const stack = s.MinBuyIn + Math.floor(this.rng() * (steps + 1)) * s.BigBlind;
    const skill = 0.15 + this.rng() * 0.6;
    const bot = makeBot({ skill, stack, usedNames: g.players.map((p) => p.name), rng: this.rng });
    g.replacePlayer(seat, bot);
    if (!silent) {
      this.addLog(`${bot.name} sits down.`);
      this.emit('seatJoined', seat);
    }
  }

  removeBot(seat, reason) {
    const p = this.game.players[seat];
    this.addLog(`${p.name} ${reason}`);
    this.game.vacate(seat);
    this.emit('seatLeft', seat);
  }

  beforeHand() {
    const me = this.human;
    me.meta = this.humanMeta(); // pick up cosmetics changed mid-session
    if (this.addChipsPending) {
      this.addChipsPending = false;
      this.doAddChips();
    }
  }

  async afterHand() {
    const g = this.game;
    this.profile.updateSeat(this.human.stack);
    g.players.forEach((p, i) => {
      if (i !== HUMAN && !p.empty && p.stack < g.bigBlind) this.removeBot(i, 'busted and left the table.');
    });
    // A little life at the table: regulars come and go.
    const bots = g.players.filter((p, i) => i !== HUMAN && !p.empty);
    if (bots.length > 2 && this.rng() < 0.06) {
      const seat = g.players.indexOf(bots[Math.floor(this.rng() * bots.length)]);
      this.removeBot(seat, 'left the table.');
    }
    if (this.occupied() < Config.CasualTargetOccupancy) this.addBot();
    if (this.human.stack <= 0) {
      this.busted = true;
      this.addLog('You are out of chips!');
      this.emit('sfx', 'bust');
      return false;
    }
    return true;
  }

  afterHumanAction() {
    this.profile.updateSeat(this.human.stack);
  }

  onTimeout() {
    super.onTimeout();
    if (this.timeouts >= Config.TimeoutsBeforeSitOut && !this.human.sittingOut) {
      this.human.sittingOut = true;
      this.addLog('You timed out and are now sitting out.');
    }
  }

  // ---- player controls -------------------------------------------------------------
  toggleSitOut() {
    const me = this.human;
    me.sittingOut = !me.sittingOut;
    this.timeouts = 0;
    this.addLog(me.sittingOut ? 'You will sit out from the next hand.' : "You're back in.");
    this.changed();
  }

  /** Top up to the max buy-in from your wallet (now if not in a hand, else next hand). */
  addChips() {
    const me = this.human;
    if (me.stack >= this.stake.MaxBuyIn) return { Ok: false, Error: `You're already at the max buy-in (${commas(this.stake.MaxBuyIn)}).` };
    if (this.profile.chips <= 0) return { Ok: false, Error: 'Not enough chips in your wallet.' };
    if (this.game.isBetting && me.inHand) {
      this.addChipsPending = true;
      this.changed();
      return { Ok: true, Pending: true };
    }
    return this.doAddChips();
  }

  doAddChips() {
    const me = this.human;
    const amt = this.profile.addOn(this.stake, me.stack);
    if (!amt) return { Ok: false, Error: 'Not enough chips in your wallet.' };
    me.stack += amt;
    this.addLog(`Added ${commas(amt)} chips. New stack: ${commas(me.stack)}.`);
    this.emit('sfx', 'chips');
    this.emit('present', { type: 'stack' }, this.game.snapshot(), {});
    if (this.busted) {
      this.busted = false;
      this.loop();
    }
    this.changed();
    return { Ok: true, Amount: amt };
  }

  /** In a live hand you forfeit the chips you've already put in the pot. */
  get leavingForfeits() {
    const me = this.human;
    return this.game.isBetting && me.inHand && !me.folded && me.totalBet > 0;
  }

  leave() {
    const stack = this.human.stack;
    this.profile.cashOut(stack);
    this.stop();
    this.emit('end', { cashedOut: stack });
  }
}
