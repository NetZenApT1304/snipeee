// Ranked 6-player Sit & Go (CompetitiveManager.lua): same starting stack for
// everyone, blinds rise every level, finishing place pays chips (top 3) and RP.

import { TableSession, HUMAN } from './tableSession.js';
import { Config } from '../shared/config.js';
import { makeBot } from '../poker/bot.js';
import { getRank } from '../shared/ranks.js';
import { ordinal, commas } from '../shared/format.js';

const C = Config.Competitive;

export class RankedSession extends TableSession {
  constructor({ profile, rng = Math.random, now }) {
    const [sb, bb] = C.BlindLevels[0];
    super({ profile, mode: 'ranked', name: 'Ranked Sit & Go', smallBlind: sb, bigBlind: bb, turnTime: C.TurnTime, rng, now });
    this.startedAt = this.now();
    this.level = 1;
    this.result = null;
    const g = this.game;
    const rating = profile.data.Rating;
    g.addPlayer({ id: 'you', name: profile.data.Name, stack: C.StartingStack, isHuman: true, meta: { cosmetics: profile.cosmetics(), level: profile.level, rank: getRank(rating).Display, rating } });
    // Bot skill scales with the lobby's rating.
    const skill = Math.min(0.95, Math.max(0.3, 0.3 + rating / 2200));
    const used = [];
    for (let i = 1; i < C.Seats; i++) {
      const bot = makeBot({ skill, stack: C.StartingStack, usedNames: used, rng: this.rng });
      const botRating = Math.max(0, Math.round(rating + (this.rng() - 0.5) * 300));
      bot.meta.rating = botRating;
      bot.meta.rank = getRank(botRating).Display;
      used.push(bot.name);
      g.addPlayer(bot);
    }
    profile.startMatch?.();
  }

  alive() {
    return this.game.players.filter((p) => !p.meta.eliminated);
  }

  levelInfo() {
    const elapsed = this.now() - this.startedAt;
    const level = Math.min(C.BlindLevels.length, Math.floor(elapsed / C.LevelDuration) + 1);
    const next = C.BlindLevels[Math.min(C.BlindLevels.length - 1, level)];
    return {
      level,
      blinds: C.BlindLevels[level - 1],
      endsIn: level >= C.BlindLevels.length ? 0 : C.LevelDuration - (elapsed % C.LevelDuration),
      nextSmall: next[0],
      nextBig: next[1],
      playersLeft: this.alive().length,
      entrants: C.Seats,
      prizePool: C.EntryFee * C.Seats,
      payouts: C.Payouts.map((m) => Math.floor(C.EntryFee * m)),
    };
  }

  beforeHand() {
    const info = this.levelInfo();
    const [sb, bb] = info.blinds;
    if (bb !== this.game.bigBlind) {
      this.game.setBlinds(sb, bb);
      this.level = info.level;
      this.addLog(`BLINDS UP: ${commas(sb)}/${commas(bb)} (level ${info.level})`);
      this.emit('blindsUp', { smallBlind: sb, bigBlind: bb, level: info.level });
      this.emit('sfx', 'blinds');
    }
  }

  async afterHand() {
    const g = this.game;
    // Knocked out this hand: whoever started the hand with fewer chips places lower.
    const aliveBefore = this.alive().length;
    const busted = g.players
      .map((p, i) => ({ p, i, start: this.handStartStacks[i] }))
      .filter(({ p }) => !p.meta.eliminated && p.stack <= 0)
      .sort((a, b) => a.start - b.start);
    let humanPlace = 0;
    busted.forEach(({ p, i }, k) => {
      const place = aliveBefore - k;
      p.meta = { ...p.meta, eliminated: true, place };
      this.addLog(`${i === HUMAN ? 'You finish' : p.name + ' finishes'} ${ordinal(place)}.`);
      this.emit('eliminated', i, place);
      if (i === HUMAN) humanPlace = place;
    });
    if (humanPlace) {
      this.finish(humanPlace);
      return false;
    }
    const alive = this.alive();
    if (alive.length === 1) {
      this.finish(1);
      return false;
    }
    this.profile.updateMatch(alive.length, g.handNumber);
    return true;
  }

  standings(youPlace) {
    return this.game.players
      .map((p, i) => ({ name: i === HUMAN ? 'You' : p.name, place: i === HUMAN ? youPlace : p.meta.place ?? null, stack: p.meta.eliminated ? null : p.stack, you: i === HUMAN }))
      .sort((a, b) => (a.place ?? 0) - (b.place ?? 0) || (b.stack ?? 0) - (a.stack ?? 0));
  }

  finish(place) {
    if (this.result) return this.result;
    const result = this.profile.finishMatch({
      place,
      entrants: C.Seats,
      hands: this.game.handNumber,
      duration: this.now() - this.startedAt,
      standings: this.standings(place),
    });
    this.result = result;
    this.stop();
    this.emit('sfx', place === 1 ? 'champion' : place <= 3 ? 'win' : 'bust');
    this.emit('matchEnd', result);
    return result;
  }

  /** Leaving a ranked match counts as busting out in your current position. */
  forfeit() {
    return this.finish(this.alive().length);
  }
}
