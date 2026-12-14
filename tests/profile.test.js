import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Profile, STORAGE_KEY } from '../src/shared/profile.js';
import { Config, getStake, xpForLevel, levelUpReward } from '../src/shared/config.js';
import { getRank, ratingDelta } from '../src/shared/ranks.js';
import { getFeatured, getPrice, getItem, ITEM_LIST } from '../src/shared/catalog.js';
import { commas, short, ordinal, time } from '../src/shared/format.js';

function memStorage() {
  const m = new Map();
  return { getItem: (k) => m.get(k) ?? null, setItem: (k, v) => m.set(k, v), m };
}
const DAY = 86400000;

test('new profile matches the Roblox template', () => {
  const p = new Profile({ storage: memStorage() });
  assert.equal(p.chips, 5000);
  assert.equal(p.level, 1);
  assert.equal(p.rank.Display, 'Bronze III');
  assert.equal(p.equipped('CardBack'), 'back_classic');
  assert.ok(p.owns('emote_gg') && p.owns('emote_nice') && p.owns('emote_think'));
});

test('7-day daily streak, wrap-around and reset', () => {
  let t = 100 * DAY + 1000;
  const p = new Profile({ storage: memStorage(), now: () => t });
  const got = [];
  for (let i = 0; i < 8; i++) {
    const r = p.claimDaily();
    assert.ok(r.Ok);
    got.push(r.Amount);
    assert.equal(p.claimDaily().Ok, false); // once per day
    t += DAY;
  }
  assert.deepEqual(got, [...Config.DailyRewards, 500]);
  t += 2 * DAY; // missed a day
  assert.equal(p.dailyInfo().NextStreak, 1);
  assert.equal(p.claimDaily().Amount, 500);
});

test('bailout only when broke, not seated, and off cooldown', () => {
  let t = 50 * DAY;
  const p = new Profile({ storage: memStorage(), now: () => t });
  assert.equal(p.claimBailout().Ok, false);
  p.data.Chips = 100;
  assert.deepEqual(p.claimBailout(), { Ok: true, Amount: 1500 });
  p.data.Chips = 100;
  assert.equal(p.claimBailout().Ok, false);
  t += 3600 * 1000;
  assert.equal(p.claimBailout().Ok, true);
});

test('levelling up pays the Roblox reward curve', () => {
  const p = new Profile({ storage: memStorage() });
  const ups = [];
  p.on('levelUp', (lvl, reward) => ups.push([lvl, reward]));
  p.addXP(xpForLevel(1) + xpForLevel(2));
  assert.equal(p.level, 3);
  assert.deepEqual(ups, [[2, levelUpReward(2)], [3, levelUpReward(3)]]);
  assert.equal(p.chips, 5000 + 400 + 500);
});

test('featured rotation is deterministic, 4 items, 30% off rounded to 50', () => {
  const a = getFeatured(20000);
  assert.deepEqual(a, getFeatured(20000));
  assert.equal(a.length, 4);
  assert.ok(a.every((id) => !getItem(id).Exclusive && !getItem(id).Default));
  assert.equal(getPrice('back_gold', ['back_gold']), 28000);
  assert.equal(getPrice('back_navy', ['back_navy']), 1050);
  assert.equal(getPrice('back_x_void'), Infinity);
});

test('shop purchase, equip, and exclusives cannot be bought', () => {
  const p = new Profile({ storage: memStorage(), now: () => 0 });
  const featured = p.featured();
  const id = ['back_navy', 'felt_blue', 'title_grinder', 'emote_lol'].find((x) => !featured.includes(x));
  const r = p.purchase(id);
  assert.ok(r.Ok);
  assert.equal(p.chips, 5000 - getItem(id).Price);
  assert.equal(p.data.Stats.ItemsBought, 1);
  assert.equal(p.purchase('back_x_sakura').Ok, false);
  assert.equal(p.purchase('felt_vault').Ok, false);
  assert.equal(p.equip('emote_gg'), false, 'emotes are not equippable');
  assert.equal(p.equip('felt_neon'), false, 'not owned');
});

test('ranks, divisions and RP deltas', () => {
  assert.equal(getRank(0).Display, 'Bronze III');
  assert.equal(getRank(250).Display, 'Bronze I');
  assert.equal(getRank(905).Display, 'Platinum III');
  assert.equal(getRank(5000).Display, 'Legend');
  assert.equal(ratingDelta(0, 1, Config.Competitive.RatingByPlace), 45);
  assert.equal(ratingDelta(0, 6, Config.Competitive.RatingByPlace), -14); // bronze protection
  assert.equal(ratingDelta(1300, 6, Config.Competitive.RatingByPlace), -41);
});

test('ranked: entry fee, payouts, RP, history and exclusive unlocks', () => {
  const p = new Profile({ storage: memStorage() });
  const unlocked = [];
  p.on('unlock', (item) => unlocked.push(item.Id));
  assert.ok(p.enterMatch().Ok);
  assert.equal(p.chips, 4000);
  p.cancelMatch();
  assert.equal(p.chips, 5000);
  p.data.Rating = 590;
  p.enterMatch();
  const r = p.finishMatch({ place: 1, hands: 30 });
  assert.equal(r.payout, 3000);
  assert.equal(r.delta, 42); // Silver gains 6% less
  assert.ok(r.promoted);
  assert.equal(r.rankAfter, 'Gold III');
  assert.deepEqual(unlocked, ['back_x_sakura']);
  assert.ok(p.owns('back_x_sakura'));
  assert.equal(p.data.MatchHistory[0].Place, 1);
  assert.equal(p.data.Stats.TournamentsWon, 1);
  assert.ok(p.chips >= 5000 - 1000 + 3000);
});

test('reload settles interrupted sessions', () => {
  const storage = memStorage();
  const p = new Profile({ storage });
  p.sitDown(getStake('alley'), 1000);
  p.updateSeat(640);
  const p2 = new Profile({ storage });
  assert.equal(p2.chips, 5000 - 1000 + 640);
  assert.equal(p2.data.Seated, null);
  assert.equal(p2.pendingNotices.length, 1);

  p2.enterMatch();
  const queued = new Profile({ storage });
  assert.equal(queued.chips, p2.chips + 1000, 'queued entry fee refunded');
  queued.enterMatch();
  queued.startMatch();
  queued.updateMatch(4, 12);
  const p3 = new Profile({ storage });
  assert.equal(p3.data.ActiveMatch, null);
  assert.equal(p3.data.MatchHistory[0].Place, 4);
  assert.equal(p3.data.Stats.TournamentsPlayed, 1);
  assert.ok(JSON.parse(storage.m.get(STORAGE_KEY)));
});

test('stake level locks and buy-in limits', () => {
  const p = new Profile({ storage: memStorage() });
  assert.equal(p.sitDown(getStake('downtown'), 5000).Ok, false);
  const r = p.sitDown(getStake('riverboat'), 999999);
  assert.equal(r.Amount, 5000);
  assert.equal(p.chips, 0);
});

test('hand stats and XP', () => {
  const p = new Profile({ storage: memStorage() });
  const xp = p.recordHand({ won: 300, contributed: 100, potTotal: 300, showedDown: true, allIn: true, folded: false, mode: 'casual', eval: { score: [2, 13, 12, 9], name: 'Two Pair' } });
  assert.equal(xp, 4 + 12 + 8);
  const s = p.data.Stats;
  assert.equal(s.HandsWon, 1);
  assert.equal(s.TotalWinnings, 200);
  assert.equal(s.BestHandName, 'Two Pair');
  p.recordHand({ won: 0, contributed: 50, potTotal: 100, folded: true, mode: 'casual', eval: { score: [1, 4], name: 'Pair' } });
  assert.equal(s.BestHandName, 'Two Pair');
  assert.equal(s.TotalLosses, 50);
});

test('every catalog item is well-formed', () => {
  for (const item of ITEM_LIST) {
    assert.ok(item.Id && item.Name && item.Category && item.Rarity && item.Data, item.Id);
    if (item.Exclusive) assert.ok(item.UnlockTier, item.Id);
  }
});

test('format helpers match Format.lua', () => {
  assert.equal(commas(1234567), '1,234,567');
  assert.equal(short(1234567), '1.23M');
  assert.equal(short(15000), '15K');
  assert.equal(short(9999), '9,999');
  assert.equal(ordinal(2), '2nd');
  assert.equal(ordinal(12), '12th');
  assert.equal(time(75), '1:15');
});
