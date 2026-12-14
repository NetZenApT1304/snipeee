# VR Hold'em

A WebXR no-limit Texas Hold'em game with a persistent in-game chip economy. Play it in a VR headset (Meta Quest, etc.) through the browser, or on desktop with a mouse.

## Features

**Poker**
- Full no-limit Hold'em rules: blinds, heads-up blind rules, min-raise rules, short all-ins that don't re-open the betting, side pots, split pots, odd-chip distribution, and automatic run-outs when players are all-in.
- AI opponents that estimate their hand equity with Monte Carlo simulation and play with different personalities (tight, solid, loose/aggressive, calling station). When a bot goes broke, a new one sits down.

**In-game currency (chips)**
- You start with **10,000 chips**, saved in the browser (`localStorage`).
- **Daily bonus:** +2,500 chips every 24 hours.
- **Broke rescue:** if you're under 1,000 chips and not at a table, the house gives you 1,000 chips (once per hour).
- **Table buy-ins:** three stakes (Rookie 10/20, Pro 50/100, High Roller 250/500). Higher tables stay locked until you can afford the minimum buy-in. You can rebuy or top up, and your stack goes back to your bank when you leave.
- **Anti-refresh:** your stack is saved after each of your actions, so reloading mid-hand can't undo a loss. Chips left at a table go back to your bank on the next load.
- **Shop:** spend chips on table felts and card backs.
- **Stats:** hands played and won, biggest pot, peak chips, net worth.

**VR & desktop**
- WebXR with controller laser pointers (trigger to click, with haptic feedback); hand-tracking pinch also works.
- The UI is drawn on panels inside the 3D world: lobby/shop/stats, an action bar (fold / check / call / bet sizing / raise) and a table HUD with a hand log.
- Desktop: drag to look around and click the buttons. Keys: `F` fold, `C`/Space check/call, `R`/Enter raise, `↑`/`↓` change the raise size, `A` set the raise to all-in.
- Synthesized sound effects (no audio files).

## Running

```bash
npm install
npm run dev        # http://localhost:5173
npm test           # engine, hand evaluator and wallet tests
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
  poker/       cards.js, evaluator.js (7-card hand ranking), game.js (betting engine), bot.js (AI)
  economy/     wallet.js (chips, bonuses, buy-ins, shop, stats), catalog.js (tables and shop items)
  vr/          world.js (renderer/room), tableView.js (table, cards, chips, avatars),
               panel.js (canvas UI panels), input.js (mouse + XR controllers), textures.js, audio.js
  app.js       game flow: lobby ↔ table, pacing, bots, wallet hooks
  ui.js        lobby / action bar / HUD panel layouts
tests/         node:test suites
```

The poker engine (`src/poker`) and the economy (`src/economy`) are plain JavaScript with no rendering code. They're unit-tested and can be reused, for example in a future multiplayer server.

> Chips are play money with no real-world value; nothing can be bought or cashed out for real currency.
