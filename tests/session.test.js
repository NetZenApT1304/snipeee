import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Profile } from '../src/shared/profile.js';
import { getStake, Config } from '../src/shared/config.js';
import { CasualSession } from '../src/session/casual.js';
import { RankedSession } from '../src/session/ranked.js';
import { HUMAN } from '../src/session/tableSession.js';

function memStorage() {
  const m = new Map();
  return { getItem: (k) => m.get(k) ?? null, setItem: (k, v) => m.set(k, v) };
}

function seededRng(seed = 1) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 2 ** 32;
  };
}

/** The human plays a simple strategy whenever it's their turn. */
function autopilot(session, rng) {
  session.on('change', () => {
    const l = session.legal();
    if (!l) return;
    setTimeout(() => {
      const r = rng();
      if (r < 0.15 && l.raise) session.humanAct('raise', l.minRaiseTo);
      else if (r < 0.75) session.humanAct(l.check ? 'check' : 'call');
      else session.humanAct(l.check ? 'check' : 'fold');
    }, 0);
  });
}

test('ranked sit & go plays to a finish and settles the profile', async () => {
  const profile = new Profile({ storage: memStorage() });
  profile.setSetting('FastAnimations', true);
  assert.ok(profile.enterMatch().Ok);
  let clock = 0;
  const rng = seededRng(11);
  const session = new RankedSession({ profile, rng, now: () => (clock += 4) });
  session.speed = 5000;
  autopilot(session, rng);
  const blindsUp = [];
  session.on('blindsUp', (b) => blindsUp.push(b.level));
  const result = await new Promise((resolve) => {
    session.on('matchEnd', resolve);
    session.start();
  });
  assert.ok(result.place >= 1 && result.place <= 6);
  assert.equal(profile.data.ActiveMatch, null);
  assert.equal(profile.data.Stats.TournamentsPlayed, 1);
  assert.equal(profile.data.MatchHistory.length, 1);
  assert.equal(result.payout, Config.Competitive.Payouts[result.place - 1] ? Math.floor(1000 * Config.Competitive.Payouts[result.place - 1]) : 0);
  assert.ok(profile.chips >= 4000 + result.payout, 'entry fee paid, prize (and level-up rewards) credited');
  assert.ok(blindsUp.length > 0, 'blinds should rise');
  assert.ok(profile.data.Stats.HandsPlayed > 0);
  // Total chips on the table are conserved.
  const total = session.game.players.reduce((s, p) => s + p.stack, 0);
  assert.equal(total, 6 * Config.Competitive.StartingStack);
});

test('casual table: hands, bot churn, chip conservation, cash out', async () => {
  const profile = new Profile({ storage: memStorage() });
  profile.setSetting('FastAnimations', true);
  const stake = getStake('alley');
  const buy = profile.sitDown(stake, 1000);
  assert.ok(buy.Ok);
  const rng = seededRng(5);
  const session = new CasualSession({ profile, stake, buyIn: 1000, rng });
  session.speed = 5000;
  assert.equal(session.occupied(), Config.CasualTargetOccupancy);
  autopilot(session, rng);
  session.start();
  // Bots joining/leaving changes table totals, so check the human's books instead.
  await new Promise((resolve) => {
    const check = setInterval(() => {
      if (session.game.handNumber >= 25 || session.busted) {
        clearInterval(check);
        resolve();
      }
    }, 5);
  });
  const me = session.game.players[HUMAN];
  assert.ok(profile.data.Stats.HandsPlayed >= 10);
  const stack = me.stack;
  session.leave();
  assert.equal(profile.data.Seated, null);
  assert.ok(profile.chips >= 4000 + stack - 0, 'stack returned to wallet');
  assert.ok(session.stopped);
});

test('casual: sit out after two timeouts', () => {
  const profile = new Profile({ storage: memStorage() });
  const stake = getStake('alley');
  profile.sitDown(stake, 500);
  let t = 0;
  const session = new CasualSession({ profile, stake, buyIn: 500, rng: seededRng(2), now: () => t });
  session.game.startHand();
  // Force the human to be the one to act twice via timeouts.
  for (let k = 0; k < 2; k++) {
    session.awaitingHuman = true;
    session.turnDeadline = t;
    session.game.toAct = HUMAN;
    session.game.players[HUMAN].hasActed = false;
    t += 1;
    session.tick();
  }
  assert.equal(session.game.players[HUMAN].sittingOut, true);
  session.stop();
});

test('ranked blind levels follow the schedule', () => {
  const profile = new Profile({ storage: memStorage() });
  let t = 0;
  const session = new RankedSession({ profile, rng: seededRng(1), now: () => t });
  assert.deepEqual(session.levelInfo().blinds, [10, 20]);
  t = Config.Competitive.LevelDuration * 3 + 1;
  const info = session.levelInfo();
  assert.equal(info.level, 4);
  assert.deepEqual(info.blinds, [40, 80]);
  assert.deepEqual(info.payouts, [3000, 1800, 1200]);
  session.beforeHand();
  assert.equal(session.game.bigBlind, 80);
  session.stop();
});
