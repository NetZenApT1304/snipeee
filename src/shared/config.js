// Central tuning, ported 1:1 from Aces High's Config.lua.
// Everything balance-related lives here.

export const Config = {
  GameName: 'ACES HIGH',
  GameSubtitle: 'POKER CLUB',

  // ---- Currency ----------------------------------------------------------
  CurrencyName: 'Chips',
  CurrencyIcon: '◆',
  StartingChips: 5000,

  // Free chips for players who go broke, so nobody is ever locked out.
  Bailout: {
    Threshold: 250, // wallet must be below this (and not seated at a table)
    Amount: 1500,
    Cooldown: 60 * 60, // seconds between bailouts
  },

  // 7-day login streak. Missing a day resets the streak.
  DailyRewards: [500, 750, 1000, 1500, 2000, 3000, 6000],

  // Chips can NEVER be bought with real money. They are only earned by playing,
  // levelling up, daily rewards, ranked prizes and the free-chip bailout.

  // ---- Table / turn rules ------------------------------------------------
  MaxSeats: 6,
  TurnTime: 20, // seconds a human has to act
  TimeoutsBeforeSitOut: 2, // consecutive timeouts before auto sit-out (casual)
  BetweenHandsDelay: 4.5,
  ShowdownDelay: 5,

  // ---- Casual stakes (cash games) ----------------------------------------
  CasualStakes: [
    { Id: 'alley', Name: 'Back Alley', Description: 'Low risk tables for learning the ropes.', SmallBlind: 5, BigBlind: 10, MinBuyIn: 200, MaxBuyIn: 1000, UnlockLevel: 1, Color: '#56b478', Icon: '♣' },
    { Id: 'riverboat', Name: 'Riverboat', Description: 'A friendly game on the old paddle steamer.', SmallBlind: 25, BigBlind: 50, MinBuyIn: 1000, MaxBuyIn: 5000, UnlockLevel: 1, Color: '#5096e6', Icon: '♦' },
    { Id: 'downtown', Name: 'Downtown Club', Description: 'Smoky rooms and serious regulars.', SmallBlind: 100, BigBlind: 200, MinBuyIn: 4000, MaxBuyIn: 20000, UnlockLevel: 5, Color: '#aa6ef0', Icon: '♥' },
    { Id: 'highroller', Name: 'High Roller Lounge', Description: 'Velvet ropes. Big pots. Bigger egos.', SmallBlind: 500, BigBlind: 1000, MinBuyIn: 20000, MaxBuyIn: 100000, UnlockLevel: 10, Color: '#f0aa3c', Icon: '♠' },
    { Id: 'vault', Name: 'The Royal Vault', Description: 'Invitation only. Legends are made here.', SmallBlind: 2500, BigBlind: 5000, MinBuyIn: 100000, MaxBuyIn: 500000, UnlockLevel: 20, Color: '#eb465a', Icon: '♛' },
  ],

  // Casual tables are topped up with bots so a game is always running.
  CasualTargetOccupancy: 4,

  // ---- Competitive (ranked sit & go) -------------------------------------
  Competitive: {
    EntryFee: 1000,
    StartingStack: 1500,
    Seats: 6,
    TurnTime: 15,
    // 15 s on Roblox, where other people can join the queue. Until VR has
    // multiplayer every empty seat becomes a bot, so the wait is shorter.
    QueueFillTime: 6,
    LevelDuration: 75, // seconds per blind level
    BlindLevels: [
      [10, 20], [15, 30], [25, 50], [40, 80], [60, 120], [100, 200], [150, 300],
      [200, 400], [300, 600], [500, 1000], [750, 1500], [1000, 2000], [1500, 3000],
    ],
    // Payout multipliers of the entry fee by finishing place.
    Payouts: [3.0, 1.8, 1.2],
    // Base RP change by finishing place (6 players).
    RatingByPlace: [45, 28, 12, -8, -18, -28],
  },

  // ---- Progression -------------------------------------------------------
  XP: {
    PerHandPlayed: 4,
    PerHandWon: 12,
    PerShowdownWon: 8,
    PerTournament: 40,
    TournamentWin: 120,
  },

  Tips: [
    'Position matters: acting last gives you more information.',
    'Pot odds: if calling 100 to win 400, you need to win 20% of the time.',
    'Pocket pairs flop a set roughly 1 in 8 times.',
    "Don't chase draws without the right price.",
    'In ranked, survival matters: every place up earns more RP.',
    'Blinds rise in ranked - short stacks should look for a good spot to shove.',
    'A flush draw on the flop hits by the river about 35% of the time.',
    'Featured shop items rotate every day at midnight UTC - with 30% off!',
    'Log in every day to build your daily reward streak.',
    'Press F to fold, C to check/call and R to raise at the table.',
    'Tight is right early. Aggression wins late.',
    'Exclusive card backs and felts unlock as you climb the ranked ladder.',
  ],
};

export function xpForLevel(level) {
  return 150 + (level - 1) * 75;
}

export function levelUpReward(level) {
  return 200 + level * 100;
}

export function getStake(id) {
  return Config.CasualStakes.find((s) => s.Id === id);
}
