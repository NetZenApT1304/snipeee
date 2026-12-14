import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseCards } from '../src/poker/cards.js';
import { evaluateBest, compareScores } from '../src/poker/evaluator.js';

const best = (s) => evaluateBest(parseCards(s));

test('recognizes every hand category', () => {
  assert.equal(best('As Ks Qs Js Ts 2d 3c').name, 'Straight Flush');
  assert.equal(best('9h 9d 9s 9c Kd 2c 3h').name, 'Four of a Kind');
  assert.equal(best('9h 9d 9s Kc Kd 2c 3h').name, 'Full House');
  assert.equal(best('2h 7h 9h Jh Kh 2c 3d').name, 'Flush');
  assert.equal(best('5h 6d 7s 8c 9d 2c 2h').name, 'Straight');
  assert.equal(best('Ah 2d 3s 4c 5d Kc 9h').name, 'Straight');
  assert.equal(best('7h 7d 7s 2c 9d Kc 4h').name, 'Three of a Kind');
  assert.equal(best('7h 7d 9s 9c 2d Kc 4h').name, 'Two Pair');
  assert.equal(best('7h 7d 9s Jc 2d Kc 4h').name, 'Pair');
  assert.equal(best('7h 3d 9s Jc 2d Kc 4h').name, 'High Card');
});

test('wheel loses to six-high straight', () => {
  const wheel = best('Ah 2d 3s 4c 5d Kc 9h').score;
  const six = best('6h 2d 3s 4c 5d Kc 9h').score;
  assert.equal(compareScores(six, wheel), 1);
});

test('kickers break ties', () => {
  const a = best('Ah Ad Ks 9c 5d 3c 2h').score;
  const b = best('As Ac Qs 9d 5c 3d 2s').score;
  assert.equal(compareScores(a, b), 1);
});

test('board plays as a split', () => {
  const a = best('2h 3d As Ks Qs Js Ts').score;
  const b = best('4h 5d As Ks Qs Js Ts').score;
  assert.equal(compareScores(a, b), 0);
});

test('best two pair picks highest pairs', () => {
  const r = best('Kh Kd Qs Qc 2d 2c Ah');
  assert.deepEqual(r.score, [2, 13, 12, 14]);
});
