// Persistent in-game currency ("chips"): balance, daily bonus, broke-player
// rescue, table buy-ins/cash-outs, cosmetic purchases, and lifetime stats.

import { SHOP_ITEMS, getItem } from './catalog.js';

export const STORAGE_KEY = 'vrpoker.wallet.v1';
export const STARTING_CHIPS = 10000;
export const DAILY_BONUS = 2500;
export const DAILY_COOLDOWN_MS = 24 * 60 * 60 * 1000;
export const RESCUE_AMOUNT = 1000;
export const RESCUE_THRESHOLD = 1000;
export const RESCUE_COOLDOWN_MS = 60 * 60 * 1000;

function memoryStorage() {
  const m = new Map();
  return { getItem: (k) => (m.has(k) ? m.get(k) : null), setItem: (k, v) => m.set(k, String(v)) };
}

/** localStorage if usable (it can be missing or throw in sandboxed frames), else memory. */
function defaultStorage() {
  try {
    const ls = globalThis.localStorage;
    if (ls) {
      ls.setItem('vrpoker.probe', '1');
      return ls;
    }
  } catch {
    /* fall through */
  }
  return memoryStorage();
}

function defaultState() {
  return {
    chips: STARTING_CHIPS,
    lastDaily: 0,
    lastRescue: 0,
    owned: SHOP_ITEMS.filter((i) => i.price === 0).map((i) => i.id),
    equipped: { felt: 'felt-green', back: 'back-red' },
    seated: null, // { tableId, stack } while chips are in play at a table
    stats: { handsPlayed: 0, handsWon: 0, biggestPot: 0, totalWinnings: 0, peakChips: STARTING_CHIPS },
  };
}

export class Wallet {
  constructor({ storage = defaultStorage(), now = () => Date.now() } = {}) {
    this.storage = storage;
    this.now = now;
    this.listeners = new Set();
    this.state = this.load();
    // Chips left on a table from a previous session (closed tab / crash) go back to the bank.
    if (this.state.seated) {
      this.state.chips += this.state.seated.stack;
      this.state.seated = null;
      this.save();
    }
  }

  load() {
    try {
      const raw = this.storage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        const d = defaultState();
        return { ...d, ...parsed, equipped: { ...d.equipped, ...parsed.equipped }, stats: { ...d.stats, ...parsed.stats } };
      }
    } catch {
      /* corrupt save: start fresh */
    }
    return defaultState();
  }

  save() {
    this.state.stats.peakChips = Math.max(this.state.stats.peakChips, this.netWorth);
    try {
      this.storage.setItem(STORAGE_KEY, JSON.stringify(this.state));
    } catch {
      /* storage full or blocked: keep playing in memory */
    }
    for (const fn of this.listeners) fn(this.state);
  }

  onChange(fn) {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  get chips() {
    return this.state.chips;
  }

  /** Bank balance plus chips currently in play. */
  get netWorth() {
    return this.state.chips + (this.state.seated?.stack ?? 0);
  }

  // ---- Daily bonus -------------------------------------------------------
  dailyAvailableIn() {
    return Math.max(0, this.state.lastDaily + DAILY_COOLDOWN_MS - this.now());
  }

  claimDaily() {
    if (this.dailyAvailableIn() > 0) return 0;
    this.state.chips += DAILY_BONUS;
    this.state.lastDaily = this.now();
    this.save();
    return DAILY_BONUS;
  }

  // ---- Rescue for broke players -----------------------------------------
  rescueAvailable() {
    return !this.state.seated && this.state.chips < RESCUE_THRESHOLD && this.now() - this.state.lastRescue >= RESCUE_COOLDOWN_MS;
  }

  rescueAvailableIn() {
    return Math.max(0, this.state.lastRescue + RESCUE_COOLDOWN_MS - this.now());
  }

  claimRescue() {
    if (!this.rescueAvailable()) return 0;
    this.state.chips += RESCUE_AMOUNT;
    this.state.lastRescue = this.now();
    this.save();
    return RESCUE_AMOUNT;
  }

  // ---- Tables ------------------------------------------------------------
  /** Largest allowed buy-in for a table, or 0 if the player can't afford the minimum. */
  buyInAmount(table) {
    const amt = Math.min(table.maxBuyIn, this.state.chips);
    return amt >= table.minBuyIn ? amt : 0;
  }

  buyIn(table) {
    if (this.state.seated) throw new Error('Already seated');
    const amt = this.buyInAmount(table);
    if (!amt) return 0;
    this.state.chips -= amt;
    this.state.seated = { tableId: table.id, stack: amt };
    this.save();
    return amt;
  }

  /** Top up an existing seat from the bank (rebuy). */
  rebuy(table, currentStack) {
    if (!this.state.seated) return 0;
    const amt = Math.min(table.maxBuyIn - currentStack, this.state.chips);
    if (amt <= 0 || currentStack + amt < table.bigBlind) return 0;
    this.state.chips -= amt;
    this.state.seated.stack = currentStack + amt;
    this.save();
    return amt;
  }

  /** Keep the persisted in-play stack in sync so a refresh can't undo losses. */
  updateSeatedStack(stack) {
    if (!this.state.seated) return;
    this.state.seated.stack = stack;
    this.save();
  }

  cashOut(stack) {
    if (!this.state.seated) return;
    this.state.chips += stack;
    this.state.seated = null;
    this.save();
  }

  // ---- Shop --------------------------------------------------------------
  owns(id) {
    return this.state.owned.includes(id);
  }

  purchase(id) {
    const item = getItem(id);
    if (!item) return { ok: false, reason: 'Unknown item' };
    if (this.owns(id)) return { ok: false, reason: 'Already owned' };
    if (this.state.chips < item.price) return { ok: false, reason: 'Not enough chips' };
    this.state.chips -= item.price;
    this.state.owned.push(id);
    this.state.equipped[item.category] = id;
    this.save();
    return { ok: true };
  }

  equip(id) {
    const item = getItem(id);
    if (!item || !this.owns(id)) return false;
    this.state.equipped[item.category] = id;
    this.save();
    return true;
  }

  // ---- Stats -------------------------------------------------------------
  recordHand({ won, net, potSize }) {
    const s = this.state.stats;
    s.handsPlayed++;
    if (won) {
      s.handsWon++;
      s.biggestPot = Math.max(s.biggestPot, potSize);
    }
    if (net > 0) s.totalWinnings += net;
    this.save();
  }
}

export function formatChips(n) {
  if (n >= 1e6) return (n / 1e6).toFixed(n % 1e6 === 0 ? 0 : 2).replace(/\.?0+$/, '') + 'M';
  return Math.round(n).toLocaleString('en-US');
}
