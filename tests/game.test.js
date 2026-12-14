import { test } from 'node:test';
import assert from 'node:assert/strict';
import { PokerGame, PHASE } from '../src/poker/game.js';
import { parseCards } from '../src/poker/cards.js';
import { BotBrain, makeBot, STYLES } from '../src/poker/bot.js';

function seededRng(seed = 1) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 2 ** 32;
  };
}

function makeGame(stacks, opts = {}) {
  const g = new PokerGame({ smallBlind: 10, bigBlind: 20, rng: seededRng(opts.seed ?? 7) });
  stacks.forEach((stack, i) => g.addPlayer({ id: `p${i}`, name: `P${i}`, stack, meta: { personality: 'shark' } }));
  return g;
}

const total = (g) => g.players.reduce((s, p) => s + p.stack, 0) + g.pot * (g.phase === PHASE.COMPLETE ? 0 : 1);

test('blinds and first action (3 players)', () => {
  const g = makeGame([1000, 1000, 1000]);
  g.startHand();
  assert.equal(g.dealer, 0);
  assert.equal(g.players[1].bet, 10);
  assert.equal(g.players[2].bet, 20);
  assert.equal(g.toAct, 0);
  assert.equal(g.legalActions().toCall, 20);
});

test('heads-up: dealer posts small blind and acts first preflop', () => {
  const g = makeGame([1000, 1000]);
  g.startHand();
  assert.equal(g.dealer, 0);
  assert.equal(g.players[0].bet, 10);
  assert.equal(g.players[1].bet, 20);
  assert.equal(g.toAct, 0);
});

test('everyone folds to big blind', () => {
  const g = makeGame([1000, 1000, 1000]);
  g.startHand();
  g.act({ type: 'fold' });
  g.act({ type: 'fold' });
  assert.equal(g.phase, PHASE.COMPLETE);
  assert.equal(g.players[2].stack, 1010);
  assert.equal(g.players[1].stack, 990);
});

test('big blind gets the option after limps', () => {
  const g = makeGame([1000, 1000, 1000]);
  g.startHand();
  g.act({ type: 'call' }); // seat 0
  g.act({ type: 'call' }); // seat 1 (SB)
  assert.equal(g.phase, PHASE.PREFLOP);
  assert.equal(g.toAct, 2);
  const l = g.legalActions();
  assert.ok(l.check && l.raise);
  g.act({ type: 'check' });
  assert.equal(g.phase, PHASE.FLOP);
  assert.equal(g.board.length, 3);
  assert.equal(g.toAct, 1); // first live seat left of dealer
});

test('raise re-opens action and enforces min-raise', () => {
  const g = makeGame([1000, 1000, 1000]);
  g.startHand();
  g.act({ type: 'raise', amount: 30 }); // below min, clamps to 40
  assert.equal(g.currentBet, 40);
  assert.equal(g.players[0].bet, 40);
  g.act({ type: 'raise', amount: 100 }); // SB re-raises to 100
  assert.equal(g.minRaise, 60);
  assert.equal(g.legalActions().minRaiseTo, 160);
  g.act({ type: 'fold' }); // BB
  assert.equal(g.toAct, 0);
  g.act({ type: 'call' });
  assert.equal(g.phase, PHASE.FLOP);
});

test('side pots: short all-in wins only the main pot', () => {
  const g = makeGame([100, 1000, 1000]);
  g.startHand();
  // Override hole cards and remaining deck for a deterministic showdown.
  g.players[0].hole = parseCards('As Ah');
  g.players[1].hole = parseCards('Ks Kh');
  g.players[2].hole = parseCards('Qs Qh');
  // deck.pop() deals from the end: burn 2d, flop 4s Jd 9c, burn 8s, turn 7h, burn 3d, river 2c
  g.deck = parseCards('2c 3d 7h 8s 9c Jd 4s 2d');
  g.act({ type: 'allin' }); // seat 0: 100
  g.act({ type: 'raise', amount: 500 }); // seat 1
  g.act({ type: 'call' }); // seat 2 calls 500
  // Flop onwards: seats 1 and 2 check it down.
  while (g.phase !== PHASE.COMPLETE) g.act({ type: 'check' });
  const pots = g.results.pots;
  assert.equal(pots.length, 2);
  assert.equal(pots[0].amount, 300);
  assert.deepEqual(pots[0].winners, [0]);
  assert.equal(pots[1].amount, 800);
  assert.deepEqual(pots[1].winners, [1]);
  assert.equal(g.players[0].stack, 300);
  assert.equal(g.players[1].stack, 1300);
  assert.equal(g.players[2].stack, 500);
});

test('all-in preflop runs out the board', () => {
  const g = makeGame([500, 500]);
  g.startHand();
  g.act({ type: 'allin' });
  g.act({ type: 'call' });
  assert.equal(g.phase, PHASE.COMPLETE);
  assert.equal(g.board.length, 5);
  assert.equal(g.players[0].stack + g.players[1].stack, 1000);
});

test('short all-in raise does not re-open betting', () => {
  const g = makeGame([1000, 1000, 50]);
  g.startHand(); // dealer 0, SB 1, BB 2 (posts 20, has 30 left)
  g.act({ type: 'raise', amount: 40 }); // seat 0 raises to 40
  g.act({ type: 'call' }); // SB calls 40
  g.act({ type: 'allin' }); // BB all-in to 50 (short raise of 10)
  assert.equal(g.toAct, 0);
  const l = g.legalActions();
  assert.equal(l.raise, false);
  assert.equal(l.toCall, 10);
});

test('chips are conserved across many bot-played hands', () => {
  const rng = seededRng(42);
  const g = new PokerGame({ smallBlind: 10, bigBlind: 20, rng });
  const brains = [];
  for (let i = 0; i < 5; i++) {
    const b = makeBot({ skill: i / 4, stack: 2000, rng });
    g.addPlayer(b);
    brains.push(b.meta.brain);
  }
  const start = 10000;
  for (let h = 0; h < 120; h++) {
    if (!g.startHand()) break;
    let guard = 0;
    while (g.isBetting) {
      const brain = brains[g.toAct];
      g.act(brain.decide(g));
      assert.ok(++guard < 200, 'betting round did not terminate');
    }
    assert.equal(g.players.reduce((s, p) => s + p.stack, 0), start);
    assert.ok(g.players.every((p) => p.stack >= 0));
  }
  assert.equal(total(g), start);
});

test('uncalled bet is returned, not counted as winnings', () => {
  const g = makeGame([1000, 1000, 1000]);
  g.startHand();
  g.act({ type: 'raise', amount: 300 });
  g.act({ type: 'fold' });
  g.act({ type: 'fold' });
  assert.deepEqual(g.results.refund, { seat: 0, amount: 280 });
  assert.equal(g.results.winnings[0], 50); // 20 (own) + 10 SB + 20 BB
  assert.equal(g.players[0].stack, 1030);
});

test('empty and sitting-out seats are skipped', () => {
  const g = makeGame([1000, 1000, 1000, 1000]);
  g.vacate(1);
  g.players[3].sittingOut = true;
  g.startHand();
  assert.equal(g.players.filter((p) => p.inHand).length, 2);
  assert.equal(g.players[1].hole.length, 0);
  assert.equal(g.players[3].hole.length, 0);
});

test('bot brains always return a legal action', () => {
  const rng = seededRng(3);
  for (const style of STYLES) {
    const g = makeGame([800, 800, 800]);
    g.startHand();
    const brain = new BotBrain(0.5, rng, style);
    let guard = 0;
    while (g.isBetting && guard++ < 100) g.act(brain.decide(g));
    assert.equal(g.phase, PHASE.COMPLETE);
  }
});
