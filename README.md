# Aces High VR

The Aces High poker club (originally a Roblox game) rebuilt for WebXR: no-limit Texas Hold'em you play in a VR headset through the browser, or on desktop with a mouse. Every mode, screen, cosmetic and progression system from the Roblox version is here, played against bots for now.

## Features

**Modes**
- **Casual cash tables:** five stakes (Back Alley 5/10 up to The Vault), 6-max, each unlocked by level. Choose your buy-in with a slider or presets, add chips mid-session, sit out, and cash out any time. Bots come and go like a real room.
- **Competitive (ranked sit & go):** 1,000 entry, six players, 1,500 starting stacks, blinds rising every 75 s. The top 3 are paid (3× / 1.8× / 1.2×). Finishing position moves your rank points.

**Progression & economy (same numbers as the Roblox game)**
- 5,000 starting chips, a 7-day daily streak (500 → 6,000), free chips when you're under 250 (hourly), XP and levels with chip rewards.
- Ranks Bronze → Legend (3 divisions each, Bronze loss protection), plus a leaderboard for rating and chips.
- Profile with stats, best hand, match history and your cosmetic collection.

**Shop & cosmetics**
- Card backs, table felts, chip sets, avatar frames, titles, emotes and win effects, with a daily featured rotation at 30% off.
- **Exclusives** (Robux-only in Roblox) unlock by reaching ranked tiers; they're never sold for chips.
- Everything shows at the table: your felt, card backs and chips; bots wear their own frames, titles, chips and card backs; emotes appear as bubbles, and win effects burst when you take a pot.

**VR & desktop**
- WebXR controller laser pointers (trigger to click, hold to drag sliders, with haptics); hand-tracking pinch also works.
- All UI is drawn on panels in the room: the main menu, an action bar (fold / check / call / bet sizing / all-in / pre-actions / turn timer / hand helper) and a table HUD (blinds, ranked level timer, standings, hand log, emotes).
- Desktop: drag to look around and click the buttons. Keys: `F` fold, `C`/Space check/call, `R`/Enter raise, `↑`/`↓` change the raise size, `A` all-in.
- Synthesized sound effects (no audio files).

**Not yet:** real multiplayer. Opponents and the leaderboard field are bots, but the engine and sessions are kept free of rendering code so a server can be added later.

## Running

```bash
npm install
npm run dev        # http://localhost:5173
npm test           # engine, evaluator, profile/economy and session tests
npm run build      # static build in dist/ (deployable to any static host, e.g. GitHub Pages)
```

### On a headset
WebXR needs a secure context. Plain HTTP works on `localhost`, but a headset on your LAN needs HTTPS:

```bash
VR_HTTPS=1 npm run dev
```

Open `https://<your-computer-ip>:5173` in the headset browser, accept the self-signed certificate, and press **ENTER VR**. You can also deploy `dist/` to any HTTPS static host.

## Project layout

```
src/
  poker/       cards.js, evaluator.js (7-card hand ranking), game.js (betting engine), bot.js (bot brain)
  shared/      config.js, ranks.js, catalog.js (shop items), profile.js (chips, XP, rank, unlocks, stats),
               leaderboard.js, format.js
  session/     tableSession.js (pacing, timers, emotes), casual.js, ranked.js
  ui/          art.js (drawing helpers), menu.js (all menu screens), previews.js, tablePanels.js
  vr/          world.js, tableView.js (table, cards, chips, avatars, effects), panel.js, input.js,
               textures.js, audio.js
  app.js       app controller (screens, modals, matchmaking, actions)
tests/         node:test suites
```

> Chips are play money with no real-world value; nothing can be bought or cashed out for real currency.
