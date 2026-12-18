'use strict';
// The harness itself: the canvas's slip notes, the HTML slip finder, and a part on its own.
const test = require('node:test'), assert = require('node:assert/strict');
const { load, part, badText, FOLDERS } = require('../harness');

test('badText() flags rendering slips and nothing else', () => {
  assert.equal(badText('<p>Price: 12</p>'), null);
  for (const slip of ['undefined', 'NaN', '[object Object]', 'null', 'Infinity']) assert.ok(badText(`<b>Price:</b> ${slip}`), slip);
});

test('the canvas notes drawing slips: NaN or Infinity numbers, negative radii and "undefined" text', () => {
  const g = load(); g.frames(30);
  assert.deepEqual(g.slips, [], 'the app draws cleanly');
  g.run(`const c = document.createElement('canvas').getContext('2d');
    c.arc(0, 0, -2, 0, NaN); c.fillText('Total undefined', 0, 0); c.lineWidth = Infinity;
    c.createRadialGradient(0, 0, 1, 0, 0, 5).addColorStop(0, 'rgba(NaN,0,0,1)'); c.arc(0, 0, -2, 0, NaN)`);
  assert.deepEqual(g.slips, ['arc: argument 4 is NaN', 'arc: radius -2 is negative', 'fillText: text "Total undefined"',
    'lineWidth set to Infinity', 'addColorStop: colour "rgba(NaN,0,0,1)"']);
});


test('part() loads a folder and those it builds on, with no page', () => {
  const g = part('app');
  assert.deepEqual(g.scripts, ['js/app/counter.js']);
  assert.equal(g.run('typeof document'), 'undefined');
  g.run('countOne(); countOne()');
  assert.equal(g.run('status()'), 'Counted 2 times.');
});

test('part() refuses a part the app does not have, and one that needs the page', () => {
  assert.throws(() => part('bridge'), e => e.message.includes('no part "bridge"') && FOLDERS.every(d => e.message.includes(d)));
  assert.throws(() => part('gui'), /needs the page/);
});
