import test from 'node:test';
import assert from 'node:assert/strict';
import { SAVINGS, detached, fmt, money, parseQuick, releaseDate, releaseItems, taksitPlan, themeToSave } from '../public/logic.js';

test('a theme is only remembered while it differs from the device', () => {
  assert.equal(themeToSave(true, false), 'dark');
  assert.equal(themeToSave(false, true), 'light');
  // Back to the device's theme: nothing to remember, so the page follows it again.
  assert.equal(themeToSave(true, true), null);
  assert.equal(themeToSave(false, false), null);
});

test('the header leaves the top after a few lines and returns only near it', () => {
  assert.equal(detached(0, false), false);
  assert.equal(detached(24, false), false);
  assert.equal(detached(25, false), true);
  // On the way back it holds on, so a small wobble does not make it flicker.
  assert.equal(detached(20, true), true);
  assert.equal(detached(8, true), false);
  // Safari bounces past the top.
  assert.equal(detached(-30, true), false);
});

test('amounts are written with dots and the lira sign', () => {
  assert.equal(fmt(1234567), '1.234.567');
  assert.equal(money(-1453), '−₺1.453');
});

test('the first installment is the next cut on or after the purchase', () => {
  // Bought on the 24th, cut on the 20th: December's statement.
  assert.equal(taksitPlan(24, 20, 3).firstOffset, 1);
  // Bought on the cut day itself: the same month's statement.
  assert.equal(taksitPlan(20, 20, 3).firstOffset, 0);
  assert.equal(taksitPlan(12, 20, 3).firstOffset, 0);
});

test('each part is one month after the one before', () => {
  const parts = taksitPlan(24, 20, 3).months.map((m) => m.part);
  assert.deepEqual(parts, [-1, 0, 1, 2, -1, -1, -1]);
  assert.deepEqual(taksitPlan(24, 20, 1).months.map((m) => m.part), [-1, 0, -1, -1, -1, -1, -1]);
});

test('a short month moves its cut to its last day', () => {
  const months = taksitPlan(24, 31, 6).months;
  assert.equal(months[0].cutDay, 30); // November
  assert.equal(months[1].cutDay, 31); // December
  assert.equal(months[3].cutDay, 28); // February 2027
});

test('a day above November\'s 30 still counts as before a cut on the 31st', () => {
  // The slider stops at 30 for the purchase; a cut on the 31st is November 30.
  assert.equal(taksitPlan(30, 31, 3).firstOffset, 0);
});

test('the quick line reads amount, card, installments and day', () => {
  const q = parseQuick('1200 benzin kart 2 3 taksit dün');
  assert.equal(q.amount, 1200);
  assert.equal(q.cat, 'Ulaşım');
  assert.equal(q.payee.name, 'Kart 2');
  assert.equal(q.inst, 3);
  assert.equal(q.day, 'dün');
  assert.equal(q.problem, '');
});

test('installments only on a card', () => {
  assert.equal(parseQuick('600 tv nakit 3 taksit').problem, 'card');
});

test('a dotted amount with a decimal comma', () => {
  assert.equal(parseQuick('1.250 kira').amount, 1250);
});

test('the quick line also reads English', () => {
  const q = parseQuick('1200 fuel 3 installments card 2 yesterday');
  assert.equal(q.amount, 1200);
  assert.equal(q.cat, 'Ulaşım');
  assert.equal(q.payee.name, 'Kart 2');
  assert.equal(q.inst, 3);
  assert.equal(q.day, 'dün');
  assert.equal(q.problem, '');
  assert.equal(parseQuick('95 coffee cash').cat, 'Yemek');
  assert.equal(parseQuick('450 groceries').cat, 'Market');
});

test('release dates read in the page language', () => {
  assert.equal(releaseDate('2026-12-18', 'tr'), '18 Aralık 2026');
  assert.equal(releaseDate('2026-12-09', 'en'), 'December 9, 2026');
});

test('release items follow the page language', () => {
  assert.deepEqual(releaseItems({ en: ['a'], tr: ['b'] }, 'tr'), ['b']);
  assert.deepEqual(releaseItems({ en: ['a'], tr: ['b'] }, 'en'), ['a']);
});

test('savings card figures', () => {
  assert.deepEqual(SAVINGS.map((g) => g.key), ['goalTrip', 'goalWasher']);
  assert.equal(SAVINGS[0].saved / SAVINGS[0].target, 0.4);
  assert.equal(SAVINGS[1].saved, 6000);
  assert.equal(SAVINGS[1].target, 18999);
});
