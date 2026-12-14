// The local player's saved profile, ported from PlayerData.lua + HandStats.lua
// and the daily / bailout / shop handlers in Main.server.lua and ShopService.lua.
// Saved in localStorage; plain JS so a future multiplayer server can reuse it.

import { Config, xpForLevel, levelUpReward } from './config.js';
import { ITEM_LIST, DEFAULTS, getItem, getFeatured, getPrice, dayNumber, CATEGORIES } from './catalog.js';
import { getRank, ratingDelta, TIERS } from './ranks.js';

export const STORAGE_KEY = 'aceshigh.vr.profile.v1';

function memoryStorage() {
  const m = new Map();
  return { getItem: (k) => (m.has(k) ? m.get(k) : null), setItem: (k, v) => m.set(k, String(v)) };
}

/** localStorage if usable (it can be missing or throw in sandboxed frames), else memory. */
function defaultStorage() {
  try {
    const ls = globalThis.localStorage;
    if (ls) {
      ls.setItem('aceshigh.probe', '1');
      return ls;
    }
  } catch {
    /* fall through */
  }
  return memoryStorage();
}

export function makeTemplate(now = Date.now()) {
  const owned = {};
  for (const item of ITEM_LIST) if (item.Default) owned[item.Id] = true;
  return {
    Version: 1,
    Name: 'You',
    Chips: Config.StartingChips,
    XP: 0,
    Level: 1,
    Rating: 0,
    PeakRating: 0,
    Owned: owned,
    Equipped: { ...DEFAULTS },
    Stats: {
      HandsPlayed: 0,
      HandsWon: 0,
      ShowdownsWon: 0,
      BiggestPot: 0,
      BestHandScore: [],
      BestHandName: '',
      TotalWinnings: 0,
      TotalLosses: 0,
      AllInsWon: 0,
      Folds: 0,
      TournamentsPlayed: 0,
      TournamentsWon: 0,
      Top3: 0,
      ItemsBought: 0,
    },
    Daily: { LastDay: -1, Streak: 0 },
    LastBailout: 0,
    Settings: { Sound: true, FourColor: false, HandHelper: true, FastAnimations: false, ConfirmAllIn: true },
    MatchHistory: [],
    JoinedAt: Math.floor(now / 1000),
    Seated: null, // casual chips in play: { StakeId, Stack }
    ActiveMatch: null, // ranked match in progress: { Place, Entrants, Hands }
  };
}

function reconcile(data, template) {
  for (const [k, v] of Object.entries(template)) {
    if (data[k] === undefined) data[k] = v && typeof v === 'object' ? structuredClone(v) : v;
    else if (v && typeof v === 'object' && !Array.isArray(v) && data[k] && typeof data[k] === 'object' && k !== 'Owned' && k !== 'Equipped')
      reconcile(data[k], v);
  }
  return data;
}

function compareScore(a = [], b = []) {
  for (let i = 0; i < Math.max(a.length, b.length); i++) {
    const d = (a[i] ?? -1) - (b[i] ?? -1);
    if (d) return d;
  }
  return 0;
}

export class Profile {
  constructor({ storage = defaultStorage(), now = () => Date.now() } = {}) {
    this.storage = storage;
    this.now = now;
    this.listeners = {};
    this.pendingNotices = []; // things to tell the player once the UI is up
    this.data = this.load();
    this.settleInterruptedSessions();
  }

  // ---- events ------------------------------------------------------------
  on(event, fn) {
    (this.listeners[event] ??= new Set()).add(fn);
    return () => this.listeners[event].delete(fn);
  }

  emit(event, ...args) {
    for (const fn of this.listeners[event] ?? []) fn(...args);
  }

  // ---- persistence -------------------------------------------------------
  load() {
    let data = null;
    try {
      const raw = this.storage.getItem(STORAGE_KEY);
      if (raw) data = JSON.parse(raw);
    } catch {
      data = null;
    }
    const template = makeTemplate(this.now());
    data = data && typeof data === 'object' ? reconcile(data, template) : template;
    // Defaults are always owned; equipped items must be owned.
    for (const item of ITEM_LIST) if (item.Default) data.Owned[item.Id] = true;
    for (const [cat, id] of Object.entries(DEFAULTS)) if (!data.Equipped[cat] || !data.Owned[data.Equipped[cat]]) data.Equipped[cat] = id;
    return data;
  }

  save() {
    try {
      this.storage.setItem(STORAGE_KEY, JSON.stringify(this.data));
    } catch {
      /* storage full or blocked: keep playing in memory */
    }
    this.emit('change', this.data);
  }

  /** A closed tab mid-session: casual chips go back to the wallet, a ranked match counts as busting out. */
  settleInterruptedSessions() {
    const d = this.data;
    if (d.Seated) {
      d.Chips += d.Seated.Stack;
      this.pendingNotices.push(`Your ${d.Seated.Stack.toLocaleString('en-US')} chips from the cash table were returned to your wallet.`);
      d.Seated = null;
    }
    if (d.ActiveMatch?.Queued) {
      // Closed the tab while still in the queue: refund the entry fee.
      d.ActiveMatch = null;
      d.Chips += Config.Competitive.EntryFee;
    } else if (d.ActiveMatch) {
      const m = d.ActiveMatch;
      d.ActiveMatch = null;
      const r = this.finishMatch({ place: m.Place, entrants: m.Entrants, hands: m.Hands });
      this.pendingNotices.push(`You left a ranked match and finished ${m.Place}${['st', 'nd', 'rd'][m.Place - 1] ?? 'th'} (${r.delta >= 0 ? '+' : ''}${r.delta} RP).`);
    }
    this.save();
  }

  // ---- getters -----------------------------------------------------------
  get chips() {
    return this.data.Chips;
  }
  get level() {
    return this.data.Level;
  }
  get rank() {
    return getRank(this.data.Rating);
  }
  get xpNeeded() {
    return xpForLevel(this.data.Level);
  }
  get isSeated() {
    return !!this.data.Seated || !!this.data.ActiveMatch;
  }
  get netWorth() {
    return this.data.Chips + (this.data.Seated?.Stack ?? 0);
  }
  owns(id) {
    return !!this.data.Owned[id];
  }
  equipped(cat) {
    return this.data.Equipped[cat];
  }
  setting(k) {
    return this.data.Settings[k];
  }
  setSetting(k, v) {
    this.data.Settings[k] = v;
    this.save();
  }

  // ---- chips & XP --------------------------------------------------------
  addChips(amount) {
    this.data.Chips = Math.max(0, this.data.Chips + Math.floor(amount));
    this.save();
  }

  spendChips(amount) {
    amount = Math.floor(amount);
    if (amount < 0 || this.data.Chips < amount) return false;
    this.data.Chips -= amount;
    this.save();
    return true;
  }

  addXP(amount) {
    const d = this.data;
    d.XP += Math.floor(amount);
    while (d.XP >= xpForLevel(d.Level)) {
      d.XP -= xpForLevel(d.Level);
      d.Level += 1;
      const reward = levelUpReward(d.Level);
      d.Chips += reward;
      this.emit('levelUp', d.Level, reward);
    }
    this.save();
  }

  setRating(rating) {
    const d = this.data;
    d.Rating = Math.max(0, Math.floor(rating));
    d.PeakRating = Math.max(d.PeakRating, d.Rating);
    this.checkRankUnlocks();
    this.save();
  }

  /** Exclusives unlock when your peak rating reaches their tier (they're never taken away). */
  checkRankUnlocks() {
    const unlocked = [];
    const peakTier = getRank(this.data.PeakRating).TierIndex;
    for (const item of ITEM_LIST) {
      if (!item.Exclusive || this.data.Owned[item.Id]) continue;
      const need = TIERS.findIndex((t) => t.Name === item.UnlockTier);
      if (peakTier >= need) {
        this.data.Owned[item.Id] = true;
        unlocked.push(item);
      }
    }
    for (const item of unlocked) this.emit('unlock', item);
    return unlocked;
  }

  // ---- daily streak ------------------------------------------------------
  dailyInfo() {
    const day = dayNumber(this.now());
    const d = this.data.Daily;
    return {
      Streak: d.Streak,
      CanClaim: d.LastDay !== day,
      NextStreak: d.LastDay === day - 1 ? (d.Streak % Config.DailyRewards.length) + 1 : d.LastDay === day ? d.Streak : 1,
      StreakBroken: d.LastDay >= 0 && d.LastDay < day - 1,
      NextResetIn: (day + 1) * 86400 - Math.floor(this.now() / 1000),
    };
  }

  claimDaily() {
    const day = dayNumber(this.now());
    const d = this.data.Daily;
    if (d.LastDay === day) return { Ok: false, Error: 'Already claimed today.' };
    d.Streak = d.LastDay === day - 1 ? (d.Streak % Config.DailyRewards.length) + 1 : 1;
    d.LastDay = day;
    const reward = Config.DailyRewards[d.Streak - 1];
    this.data.Chips += reward;
    this.save();
    return { Ok: true, Amount: reward, Streak: d.Streak };
  }

  // ---- bailout -----------------------------------------------------------
  bailoutReadyIn() {
    return Math.max(0, this.data.LastBailout + Config.Bailout.Cooldown - Math.floor(this.now() / 1000));
  }

  canBailout() {
    return this.data.Chips < Config.Bailout.Threshold && !this.isSeated && this.bailoutReadyIn() === 0;
  }

  claimBailout() {
    if (this.isSeated) return { Ok: false, Error: 'Leave your table first.' };
    if (this.data.Chips >= Config.Bailout.Threshold) return { Ok: false, Error: `Free chips are for wallets under ${Config.Bailout.Threshold}.` };
    const wait = this.bailoutReadyIn();
    if (wait > 0) return { Ok: false, Error: 'Free chips are on cooldown.', Wait: wait };
    this.data.LastBailout = Math.floor(this.now() / 1000);
    this.data.Chips += Config.Bailout.Amount;
    this.save();
    return { Ok: true, Amount: Config.Bailout.Amount };
  }

  // ---- shop --------------------------------------------------------------
  featured() {
    return getFeatured(dayNumber(this.now()));
  }

  featuredEndsIn() {
    return (dayNumber(this.now()) + 1) * 86400 - Math.floor(this.now() / 1000);
  }

  priceOf(id) {
    return getPrice(id, this.featured());
  }

  purchase(id) {
    const item = getItem(id);
    if (!item) return { Ok: false, Error: 'Unknown item.' };
    if (this.owns(id)) return { Ok: false, Error: 'You already own this.' };
    if (item.Exclusive) return { Ok: false, Error: `Reach ${item.UnlockTier} in ranked to unlock this.` };
    const price = this.priceOf(id);
    if (this.data.Chips < price) return { Ok: false, Error: `Need ${(price - this.data.Chips).toLocaleString('en-US')} more chips.` };
    this.data.Chips -= price;
    this.data.Owned[id] = true;
    this.data.Stats.ItemsBought += 1;
    this.save();
    return { Ok: true, Price: price };
  }

  equip(id) {
    const item = getItem(id);
    const cat = CATEGORIES.find((c) => c.Id === item?.Category);
    if (!item || !cat?.Equippable || !this.owns(id)) return false;
    this.data.Equipped[item.Category] = id;
    this.save();
    return true;
  }

  collection() {
    const total = ITEM_LIST.length;
    const owned = ITEM_LIST.filter((i) => this.owns(i.Id)).length;
    return { owned, total };
  }

  cosmetics() {
    const e = this.data.Equipped;
    return { CardBack: e.CardBack, Felt: e.Felt, ChipSet: e.ChipSet, Frame: e.Frame, Title: e.Title, WinEffect: e.WinEffect };
  }

  // ---- casual cash tables -------------------------------------------------
  sitDown(stake, amount) {
    if (this.isSeated) return { Ok: false, Error: 'Already seated.' };
    if (this.data.Level < stake.UnlockLevel) return { Ok: false, Error: `Reach level ${stake.UnlockLevel} to unlock ${stake.Name}.` };
    amount = Math.floor(Math.min(stake.MaxBuyIn, Math.max(stake.MinBuyIn, amount)));
    if (this.data.Chips < amount) return { Ok: false, Error: `You need at least ${stake.MinBuyIn.toLocaleString('en-US')} chips for ${stake.Name}.` };
    this.data.Chips -= amount;
    this.data.Seated = { StakeId: stake.Id, Stack: amount };
    this.save();
    return { Ok: true, Amount: amount };
  }

  /** Add chips from the wallet to the seated stack, up to the max buy-in. */
  addOn(stake, currentStack) {
    if (!this.data.Seated) return 0;
    const amt = Math.min(stake.MaxBuyIn - currentStack, this.data.Chips);
    if (amt <= 0) return 0;
    this.data.Chips -= amt;
    this.data.Seated.Stack = currentStack + amt;
    this.save();
    return amt;
  }

  /** Keep the saved stack in sync so a refresh can't undo losses. */
  updateSeat(stack) {
    if (!this.data.Seated) return;
    this.data.Seated.Stack = stack;
    this.save();
  }

  cashOut(stack) {
    if (!this.data.Seated) return;
    this.data.Chips += stack;
    this.data.Seated = null;
    this.save();
  }

  // ---- ranked --------------------------------------------------------------
  enterMatch() {
    if (this.isSeated) return { Ok: false, Error: 'Already in a match.' };
    const fee = Config.Competitive.EntryFee;
    if (this.data.Chips < fee) return { Ok: false, Error: `Entry costs ${fee.toLocaleString('en-US')} chips.` };
    this.data.Chips -= fee;
    this.data.ActiveMatch = { Queued: true, Place: Config.Competitive.Seats, Entrants: Config.Competitive.Seats, Hands: 0 };
    this.save();
    return { Ok: true };
  }

  /** Queue filled and the match started: from now on leaving is a forfeit. */
  startMatch() {
    if (!this.data.ActiveMatch) return;
    this.data.ActiveMatch.Queued = false;
    this.save();
  }

  /** Cancel while still in the queue: full refund. */
  cancelMatch() {
    if (!this.data.ActiveMatch) return;
    this.data.ActiveMatch = null;
    this.data.Chips += Config.Competitive.EntryFee;
    this.save();
  }

  /** Track the place you'd finish if you left now (players still alive). */
  updateMatch(place, hands) {
    if (!this.data.ActiveMatch) return;
    this.data.ActiveMatch.Place = place;
    this.data.ActiveMatch.Hands = hands;
    this.save();
  }

  finishMatch({ place, entrants = Config.Competitive.Seats, hands = 0, duration = 0, standings = [] }) {
    const C = Config.Competitive;
    const d = this.data;
    d.ActiveMatch = null;
    const before = d.Rating;
    const rankBefore = getRank(before);
    const delta = ratingDelta(before, place, C.RatingByPlace);
    const payout = C.Payouts[place - 1] ? Math.floor(C.EntryFee * C.Payouts[place - 1]) : 0;
    d.Chips += payout;
    const st = d.Stats;
    st.TournamentsPlayed += 1;
    if (place === 1) st.TournamentsWon += 1;
    if (place <= 3) st.Top3 += 1;
    const xp = Config.XP.PerTournament + (place === 1 ? Config.XP.TournamentWin : 0) + (entrants - place) * 10;
    this.setRating(before + delta);
    this.addXP(xp);
    d.MatchHistory.unshift({ Place: place, Entrants: entrants, Delta: d.Rating - before, Payout: payout, RatingAfter: d.Rating, Time: Math.floor(this.now() / 1000), Hands: hands });
    d.MatchHistory.length = Math.min(d.MatchHistory.length, 12);
    const rankAfter = getRank(d.Rating);
    this.save();
    return {
      place,
      entrants,
      payout,
      entryFee: C.EntryFee,
      ratingBefore: before,
      ratingAfter: d.Rating,
      delta: d.Rating - before,
      rankBefore: rankBefore.Display,
      rankAfter: rankAfter.Display,
      tierChanged: rankBefore.TierIndex !== rankAfter.TierIndex,
      promoted: rankAfter.TierIndex > rankBefore.TierIndex,
      hands,
      duration,
      xp,
      standings,
    };
  }

  // ---- per-hand stats (HandStats.lua) -------------------------------------
  /** r: { won, contributed, potTotal, showedDown, allIn, folded, mode, eval: {score, name} } */
  recordHand(r) {
    const st = this.data.Stats;
    st.HandsPlayed += 1;
    let xp = Config.XP.PerHandPlayed;
    const net = r.won - r.contributed;
    if (r.won > 0) {
      st.HandsWon += 1;
      xp += Config.XP.PerHandWon;
      st.BiggestPot = Math.max(st.BiggestPot, r.potTotal);
      if (r.showedDown) {
        st.ShowdownsWon += 1;
        xp += Config.XP.PerShowdownWon;
      }
      if (r.allIn) st.AllInsWon += 1;
    }
    if (r.mode === 'casual') {
      if (net > 0) st.TotalWinnings += net;
      else if (net < 0) st.TotalLosses += -net;
    }
    if (r.folded) st.Folds += 1;
    if (r.eval && compareScore(r.eval.score, st.BestHandScore) > 0) {
      st.BestHandScore = r.eval.score;
      st.BestHandName = r.eval.name;
    }
    this.addXP(xp);
    return xp;
  }
}
