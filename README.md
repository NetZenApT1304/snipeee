# ACES HIGH — Poker Club (Roblox)

A pure-UI No-Limit Texas Hold'em game for Roblox. There's no 3D world and characters don't
spawn. Everything is a scaled 1600×900 interface built in code.

## Features

**Home menu.** Animated logo with fanned cards and drifting suits, a profile chip (avatar, title,
level and XP bar), a rank badge, an animated chip wallet, and big **Casual** / **Competitive**
cards. Below those are tiles for Shop, Profile, Rankings, Daily Reward and Free Chips, plus
rotating poker tips.

**Casual (cash games).** Five stake levels:

| Stake | Blinds | Buy-in | Unlocks |
| --- | --- | --- | --- |
| Back Alley | 5/10 | 200 – 1K | Lv 1 |
| Riverboat | 25/50 | 1K – 5K | Lv 1 |
| Downtown Club | 100/200 | 4K – 20K | Lv 5 |
| High Roller Lounge | 500/1K | 20K – 100K | Lv 10 |
| Royal Vault | 2.5K/5K | 100K – 500K | Lv 20 |

There's a buy-in slider, Quick Play, rebuy/top-up, sit out / sit in, and cash out on leave.
Tables are filled with AI bots so there's always a game, and the bots step aside as real players
join.

**Competitive (Ranked Sit & Go).** 6 players, 1,500 starting chips, blinds up every 75 s.
There's an entry fee, and the top 3 are paid (3× / 1.8× / 1.2×). RP is awarded by finishing
place. Ranks go Bronze → Silver → Gold → Platinum → Diamond → Master → Legend, each with
divisions III/II/I, and Bronze has loss protection. Matchmaking has a queue timer, and bots
scaled to the lobby's rating fill empty seats. The results screen shows your place, prize, an
RP count-up and promotion/demotion.

**Table.** Your felt, everyone's card backs, chip sets, avatar frames and titles. Other
features:

- Deal, flip and muck animations
- Bet stacks that fly into the pot
- Side pots and a dealer button
- Turn timers that tick in the last 5 s
- Pot presets (min, ½, ¾, pot, max), a raise slider and manual amount entry
- Pre-actions (check/fold, check, call any) and F / C / R shortcuts
- Hand-strength helper and a hand history log
- Emotes, winner banners with the winning 5 cards highlighted, and your Win Effect when you
  take a pot

**Poker engine (server-authoritative).**

- Correct blinds, including heads-up rules
- Min-raise rules; short all-ins don't re-open the action
- Uncalled bets are returned
- Multi-way side pots and split pots with odd-chip distribution
- All-in run-outs with cards revealed
- Timeouts and disconnects are handled
- Each player only ever receives their own hole cards until showdown

**Bots.** Monte Carlo equity combined with pot odds, with personalities (Rock, TAG, LAG,
Station, Maniac, Solid) and a skill level. They react with emotes after big pots.

**Currency: Chips (◆).**

- 5,000 to start
- 7-day daily login streak (500 → 6,000)
- Level-up rewards
- Ranked prizes
- Free-chip bailout when you're broke (1 h cooldown)

Chips can't be bought with Robux, and nothing bought with Robux ever grants chips.

**Shop.** 7 cosmetic categories with 5 rarities (Common → Mythic):

- Card Backs
- Table Felts
- Chip Sets
- Avatar Frames (some spin, Mythic has a crown)
- Titles
- Emotes
- Win Effects

There are also **4 daily Featured items at 30% off**, a detail view with a large preview,
buy-confirm and equip, and collection tracking.

**Robux exclusives.** 4 card backs (Black Diamond, Sakura Bloom, Phoenix Rising, Event Horizon)
and 4 felts (Glacier, Molten Core, Nebula, Diamond Club). They can only be bought with Robux,
never rotate into the chip shop, and bots never wear them.

**Profile and leaderboards.** A stats grid (win rate, biggest pot, best hand, tournament
record…), your equipped loadout, collection progress, and top-50 leaderboards for RP and chips.

**Settings.** Sound, four-colour deck, hand helper and all-in confirmation (saved per player).

## Project layout

```
default.project.json        Rojo project
src/shared/   -> ReplicatedStorage.Shared
  Config.lua           all balance: stakes, blinds, rewards, prices, XP
  ShopCatalog.lua      every cosmetic (incl. Robux exclusives) + featured rotation
  HandEvaluator.lua    7-card hand evaluator
  Cards.lua, Ranks.lua, Remotes.lua, Signal.lua, Format.lua
src/server/   -> ServerScriptService.Server
  Main.server.lua      remote handlers, daily/bailout, lifecycle, rate limiting
  PokerTable.lua       the Hold'em engine
  BotBrain.lua         AI opponents
  CasualManager.lua    cash tables
  CompetitiveManager.lua  ranked queue + sit & go
  ShopService.lua      purchases, equips, Robux receipts
  PlayerData.lua       DataStore profiles, autosave, leaderboards
  HandStats.lua        per-hand stats and XP
src/client/   -> StarterPlayerScripts.Client
  Main.client.lua      GUI root, scaling, router, global wiring
  State.lua            client store and remotes
  UI/                  Theme, Util, Components, CardView, ChipView, AvatarView, Effects, Toast, Sound
  Screens/             Home, Casual, Competitive, Shop, Profile, Leaderboard, Table, Modals, ...
```

## Setup

**Quick start:** open `build/AcesHigh.rbxlx` in Roblox Studio and press Play. It's a pre-built
place containing every script. Rebuild it with `rojo build -o build/AcesHigh.rbxlx` after you
change the source.

**For development:**

1. Install [Rojo](https://rojo.space) (CLI and the Studio plugin).
2. Run `rojo serve` in this folder, then connect from the Rojo plugin in a new Baseplate place.
   (Or run `rojo build -o AcesHigh.rbxlx` and open the file.)
3. **Game Settings → Security → Enable Studio Access to API Services** if you want data to save
   in Studio. Without it the game still runs, but only in memory.
4. Play. The game starts at the home menu, and `CharacterAutoLoads` is turned off automatically.

## Selling Robux items

The only things sold for Robux are the cosmetic exclusives. Chips are never sold for Robux. They use **Developer Products**. Create them in the Creator Dashboard
(Monetization → Developer Products), then paste each product id in:

- **Exclusive card backs and felts:** set `ProductId` on each `Exclusive = true` item in
  `src/shared/ShopCatalog.lua`. `RobuxPrice` is what the shop displays, so keep it equal to the
  product's price.

An item with `ProductId = 0` shows as "not on sale yet" and can't be bought. Purchases
are granted in `ShopService`'s `ProcessReceipt`. Grants are idempotent per receipt, exclusives
are equipped automatically, and a duplicate receipt only shows a notice (it never pays out chips).

To add another exclusive, copy one of the existing entries, give it a new `Id`, set
`Exclusive = true`, `RobuxPrice` and `ProductId`, and pick its colours in `Data`.

## Tuning

Everything balance-related is in `Config.lua`: starting chips, daily rewards, bailout, stakes,
turn time, ranked entry fee, payouts, blind schedule, RP per place and the XP curve. Cosmetic
prices and visuals are in `ShopCatalog.lua`. Sounds use built-in `rbxasset://` placeholders;
replace them with your own uploaded audio in `src/client/UI/Sound.lua`.

## Notes

- Matchmaking and tables are per server (no cross-server MemoryStore queue). A lone player
  always gets a full table thanks to bots.
- Leaving a cash table mid-hand forfeits the chips already in the pot. The rest of your stack is
  returned. Stacks are also cashed out on server shutdown.
- Leaving a ranked match counts as busting out in your current position.
