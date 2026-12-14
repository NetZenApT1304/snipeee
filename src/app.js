// App controller: menu navigation, modals, toasts, matchmaking queue, and the
// active table session. Screens read state from here; buttons call its methods.

import { Config, getStake } from './shared/config.js';
import { getItem } from './shared/catalog.js';
import { commas } from './shared/format.js';
import { CasualSession } from './session/casual.js';
import { RankedSession } from './session/ranked.js';

export class App {
  constructor({ profile, view, sfx, now = () => performance.now() / 1000 }) {
    this.profile = profile;
    this.view = view;
    this.sfx = sfx;
    this.now = now;
    this.screen = 'home';
    this.modal = null;
    this.toasts = [];
    this.session = null;
    this.queue = null;
    this.listeners = new Set();
    this.tipIndex = Math.floor(Math.random() * Config.Tips.length);
    this.casual = { stakeId: null, amount: 0, tableCounter: {} };
    this.shop = { cat: 'Featured', page: 0, selected: null, confirming: false };
    this.board = 'Rating';
    this.raiseTo = 0;
    this.confirmAllIn = false;
    this.emotePicker = false;
    this.history = false;

    profile.on('change', () => this.changed());
    profile.on('levelUp', (lvl, reward) => {
      this.toast(`LEVEL UP!  Level ${lvl}  •  +${commas(reward)} chips`, 'gold');
      sfx.play('levelup');
    });
    profile.on('unlock', (item) => {
      this.toast(`Exclusive unlocked: ${item.Name}!`, 'purple');
      sfx.play('unlock');
    });
    for (const n of profile.pendingNotices) this.toast(n, 'info');
    profile.pendingNotices = [];
    sfx.muted = !profile.setting('Sound');
    this.selectStake(this.quickPlayStake()?.Id ?? 'alley');
    this.applyCosmetics();
    if (profile.dailyInfo().CanClaim) this.modal = { type: 'daily' };
  }

  onChange(fn) {
    this.listeners.add(fn);
  }

  changed() {
    for (const fn of this.listeners) fn();
  }

  get mode() {
    return this.session ? 'table' : 'menu';
  }

  go(screen) {
    this.screen = screen;
    this.shop.confirming = false;
    this.sfx.play('click');
    this.changed();
  }

  openModal(modal) {
    this.modal = modal;
    this.changed();
  }

  closeModal() {
    this.modal = null;
    this.changed();
  }

  toast(text, kind = 'info') {
    this.toasts.push({ text, kind, until: this.now() + 3.5 });
    if (this.toasts.length > 3) this.toasts.shift();
    this.changed();
  }

  applyCosmetics() {
    this.view.setFelt(getItem(this.profile.equipped('Felt')));
  }

  // ---- home -----------------------------------------------------------------------
  claimDaily() {
    const r = this.profile.claimDaily();
    if (r.Ok) {
      this.sfx.play('coins');
      this.toast(`Day ${r.Streak} reward: +${commas(r.Amount)} chips!`, 'gold');
    }
    this.changed();
  }

  claimBailout() {
    const r = this.profile.claimBailout();
    if (r.Ok) {
      this.sfx.play('coins');
      this.toast(`+${commas(r.Amount)} free chips. Good luck out there!`, 'gold');
    } else this.toast(r.Error, 'error');
  }

  nextTip() {
    this.tipIndex = (this.tipIndex + 1) % Config.Tips.length;
    this.changed();
  }

  // ---- casual ------------------------------------------------------------------------
  maxAffordable(stake) {
    return Math.min(stake.MaxBuyIn, this.profile.chips);
  }

  selectStake(id) {
    const stake = getStake(id);
    this.casual.stakeId = id;
    this.casual.amount = Math.min(this.maxAffordable(stake), Math.max(stake.MinBuyIn, Math.floor(stake.MaxBuyIn * 0.5)));
    this.changed();
  }

  setBuyIn(amount) {
    const stake = getStake(this.casual.stakeId);
    const max = Math.max(stake.MinBuyIn, this.maxAffordable(stake));
    const step = stake.BigBlind;
    this.casual.amount = Math.min(max, Math.max(stake.MinBuyIn, Math.round(amount / step) * step));
    this.changed();
  }

  /** Highest unlocked stake you can buy into twice (falls back to the lowest you can afford). */
  quickPlayStake() {
    const d = this.profile.data;
    let pick = null;
    for (const s of Config.CasualStakes) if (d.Level >= s.UnlockLevel && d.Chips >= s.MinBuyIn * 2) pick = s;
    if (!pick && d.Chips >= Config.CasualStakes[0].MinBuyIn) pick = Config.CasualStakes[0];
    return pick;
  }

  quickPlay() {
    const s = this.quickPlayStake();
    if (!s) return this.toast("You're out of chips! Claim free chips on the home screen.", 'error');
    this.selectStake(s.Id);
    this.sitDown();
  }

  sitDown() {
    const stake = getStake(this.casual.stakeId);
    const amount = this.casual.amount;
    const r = this.profile.sitDown(stake, amount);
    if (!r.Ok) return this.toast(r.Error, 'error');
    const n = (this.casual.tableCounter[stake.Id] = (this.casual.tableCounter[stake.Id] ?? 0) + 1);
    this.sfx.play('chips');
    this.startSession(new CasualSession({ profile: this.profile, stake, buyIn: r.Amount, tableNumber: n }));
  }

  // ---- competitive -------------------------------------------------------------------
  findMatch() {
    const r = this.profile.enterMatch();
    if (!r.Ok) return this.toast(r.Error, 'error');
    this.queue = { startedAt: this.now() };
    this.sfx.play('chips');
    this.changed();
  }

  cancelQueue() {
    if (!this.queue) return;
    this.queue = null;
    this.profile.cancelMatch();
    this.toast('Left the queue. Entry fee refunded.');
  }

  queueInfo() {
    if (!this.queue) return null;
    const elapsed = this.now() - this.queue.startedAt;
    return { elapsed, fillIn: Math.max(0, Config.Competitive.QueueFillTime - elapsed), filling: elapsed >= Config.Competitive.QueueFillTime - 1 };
  }

  startRanked() {
    this.queue = null;
    this.modal = null;
    this.sfx.play('matchfound');
    this.startSession(new RankedSession({ profile: this.profile }));
  }

  playAgain() {
    this.modal = null;
    this.screen = 'competitive';
    this.findMatch();
  }

  // ---- shop -----------------------------------------------------------------------------
  shopCategory(cat) {
    this.shop = { cat, page: 0, selected: null, confirming: false };
    this.sfx.play('click');
    this.changed();
  }

  shopSelect(id) {
    this.shop.selected = id;
    this.shop.confirming = false;
    this.sfx.play('click');
    this.changed();
  }

  buy(id) {
    if (!this.shop.confirming) {
      this.shop.confirming = true;
      this.changed();
      return;
    }
    this.shop.confirming = false;
    const r = this.profile.purchase(id);
    if (r.Ok) {
      this.sfx.play('purchase');
      this.toast(`Purchased ${getItem(id).Name}!`, 'gold');
    } else this.toast(r.Error ?? 'Purchase failed.', 'error');
    this.changed();
  }

  equip(id) {
    if (this.profile.equip(id)) {
      this.sfx.play('equip');
      this.applyCosmetics();
    } else this.toast('Could not equip.', 'error');
    this.changed();
  }

  // ---- settings -------------------------------------------------------------------------
  toggleSetting(key) {
    this.profile.setSetting(key, !this.profile.setting(key));
    if (key === 'Sound') this.sfx.muted = !this.profile.setting('Sound');
    if (key === 'FourColor') this.view.refreshCards?.();
    this.sfx.play('click');
    this.changed();
  }

  // ---- table session ----------------------------------------------------------------------
  startSession(session) {
    this.session = session;
    this.modal = null;
    this.emotePicker = false;
    this.history = false;
    this.confirmAllIn = false;
    const v = this.view;
    v.setupSeats(session);
    session.on('present', (ev, snap, opts) => v.render(snap, { ...opts, session }));
    session.on('sfx', (name) => this.sfx.play(name));
    session.on('win', (seat, effectId) => v.winEffect(seat, getItem(effectId)));
    session.on('emote', (seat, id) => v.emote(seat, getItem(id)));
    session.on('seatJoined', () => v.setupSeats(session, true));
    session.on('seatLeft', () => v.setupSeats(session, true));
    session.on('blindsUp', (b) => this.toast(`BLINDS UP  •  ${commas(b.smallBlind)} / ${commas(b.bigBlind)}`, 'gold'));
    session.on('change', () => {
      const l = session.legal();
      if (l && !this.lastLegal) {
        // New turn: default the raise to the Roblox "½ pot" style open.
        this.raiseTo = l.raise ? Math.min(l.maxRaiseTo, Math.max(l.minRaiseTo, l.currentBet + Math.round((l.pot + l.toCall) * 0.5))) : 0;
        this.confirmAllIn = false;
      }
      this.lastLegal = l;
      this.changed();
    });
    session.on('matchEnd', (result) => {
      this.endSession();
      this.screen = 'competitive';
      this.modal = { type: 'results', result, shownAt: this.now() };
      this.changed();
    });
    session.on('end', ({ cashedOut }) => {
      this.endSession();
      this.screen = 'casual';
      this.toast(`Cashed out ${commas(cashedOut)} chips.`, 'gold');
    });
    v.render(session.snapshot(), { session });
    session.start();
    this.changed();
  }

  endSession() {
    this.session?.stop();
    this.session = null;
    this.view.clearTable();
    this.changed();
  }

  requestLeave() {
    const s = this.session;
    if (!s) return;
    if (s.mode === 'ranked') this.openModal({ type: 'confirm', title: 'FORFEIT MATCH?', body: `You'll finish ${s.alive().length}${['st', 'nd', 'rd'][s.alive().length - 1] ?? 'th'} and lose RP accordingly.`, yes: 'FORFEIT', action: () => s.forfeit() });
    else if (s.leavingForfeits) this.openModal({ type: 'confirm', title: 'LEAVE TABLE?', body: `You'll forfeit the ${commas(s.human.totalBet)} chips you've put in this pot.`, yes: 'LEAVE', action: () => s.leave() });
    else s.leave();
  }

  // ---- table actions (action bar) ------------------------------------------------------------
  setRaise(v) {
    const l = this.session?.legal();
    if (!l?.raise) return;
    const step = this.session.game.smallBlind;
    let amt = Math.round(v / step) * step;
    if (v >= l.maxRaiseTo) amt = l.maxRaiseTo;
    this.raiseTo = Math.max(l.minRaiseTo, Math.min(l.maxRaiseTo, amt));
    this.confirmAllIn = false;
    this.changed();
  }

  raisePreset(kind) {
    const l = this.session?.legal();
    if (!l?.raise) return;
    const potAfterCall = l.pot + l.toCall;
    const v = { min: l.minRaiseTo, half: l.currentBet + potAfterCall * 0.5, threeq: l.currentBet + potAfterCall * 0.75, pot: l.currentBet + potAfterCall, max: l.maxRaiseTo }[kind];
    this.setRaise(v);
  }

  act(type) {
    const s = this.session;
    const l = s?.legal();
    if (!l) return;
    const me = s.human;
    const allIn = (type === 'raise' && this.raiseTo >= l.maxRaiseTo) || (type === 'call' && l.toCall >= me.stack);
    if (allIn && this.profile.setting('ConfirmAllIn') && !this.confirmAllIn) {
      this.confirmAllIn = type;
      this.changed();
      return;
    }
    this.confirmAllIn = false;
    s.humanAct(type, this.raiseTo);
  }

  sendEmote(id) {
    this.session?.showEmote(0, id);
    this.emotePicker = false;
    this.changed();
  }

  // ---- per frame ---------------------------------------------------------------------------
  tick() {
    const t = this.now();
    this.session?.tick();
    if (this.queue && t - this.queue.startedAt >= Config.Competitive.QueueFillTime) this.startRanked();
    if (this.toasts.some((x) => x.until < t)) {
      this.toasts = this.toasts.filter((x) => x.until >= t);
      this.changed();
    }
  }
}
