import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Wallet, STARTING_CHIPS, DAILY_BONUS, DAILY_COOLDOWN_MS, RESCUE_AMOUNT, formatChips } from '../src/economy/wallet.js';
import { TABLES } from '../src/economy/catalog.js';

function memStorage() {
  const m = new Map();
  return { getItem: (k) => m.get(k) ?? null, setItem: (k, v) => m.set(k, v) };
}

test('new wallet starts with starting chips and free items', () => {
  const w = new Wallet({ storage: memStorage() });
  assert.equal(w.chips, STARTING_CHIPS);
  assert.ok(w.owns('felt-green'));
  assert.ok(w.owns('back-red'));
});

test('daily bonus has a cooldown', () => {
  let t = 1_000_000_000_000;
  const w = new Wallet({ storage: memStorage(), now: () => t });
  assert.equal(w.claimDaily(), DAILY_BONUS);
  assert.equal(w.claimDaily(), 0);
  t += DAILY_COOLDOWN_MS;
  assert.equal(w.claimDaily(), DAILY_BONUS);
  assert.equal(w.chips, STARTING_CHIPS + 2 * DAILY_BONUS);
});

test('buy-in, stack sync and cash-out', () => {
  const w = new Wallet({ storage: memStorage() });
  const rookie = TABLES[0];
  assert.equal(w.buyIn(rookie), rookie.maxBuyIn);
  assert.equal(w.chips, STARTING_CHIPS - rookie.maxBuyIn);
  w.updateSeatedStack(3500);
  assert.equal(w.netWorth, STARTING_CHIPS - rookie.maxBuyIn + 3500);
  w.cashOut(3500);
  assert.equal(w.chips, STARTING_CHIPS + 1500);
  assert.equal(w.state.seated, null);
});

test('cannot afford a table above your bankroll', () => {
  const w = new Wallet({ storage: memStorage() });
  assert.equal(w.buyIn(TABLES[2]), 0);
});

test('chips left at a table are returned on reload', () => {
  const storage = memStorage();
  const w = new Wallet({ storage });
  w.buyIn(TABLES[0]);
  w.updateSeatedStack(1234);
  const w2 = new Wallet({ storage });
  assert.equal(w2.chips, STARTING_CHIPS - TABLES[0].maxBuyIn + 1234);
  assert.equal(w2.state.seated, null);
});

test('shop purchase deducts chips, equips; equip requires ownership', () => {
  const w = new Wallet({ storage: memStorage() });
  assert.equal(w.equip('felt-blue'), false);
  assert.deepEqual(w.purchase('felt-blue'), { ok: true });
  assert.equal(w.chips, STARTING_CHIPS - 5000);
  assert.equal(w.state.equipped.felt, 'felt-blue');
  assert.equal(w.purchase('felt-blue').ok, false);
  assert.equal(w.purchase('felt-black').reason, 'Not enough chips');
  assert.ok(w.equip('felt-green'));
});

test('rescue only when broke and not seated', () => {
  const w = new Wallet({ storage: memStorage() });
  assert.equal(w.claimRescue(), 0);
  w.state.chips = 200;
  assert.equal(w.claimRescue(), RESCUE_AMOUNT);
  assert.equal(w.claimRescue(), 0); // cooldown
});

test('formatChips', () => {
  assert.equal(formatChips(1234), '1,234');
  assert.equal(formatChips(2500000), '2.5M');
  assert.equal(formatChips(3000000), '3M');
});
