'use strict';
// The GUI itself: the Count button, the status line and the canvas. A test of the GUI loads the
// whole page with load(), and its file is named gui-<subject>.test.js; the rules are tested a
// part at a time, with no page (rules-counter.test.js; tests/README.md, "Adding a unit test").
const test = require('node:test'), assert = require('node:assert/strict');
const { load } = require('../harness');

test('the page loads without errors, and nothing is counted until Count is clicked', () => {
  const g = load();
  assert.deepEqual(g.errors, []);
  assert.equal(g.els.status.textContent, 'Nothing counted yet.');
});

test('a click on Count counts once and shows the new status', () => {
  const g = load();
  g.els.count.click();
  assert.equal(g.run('APP.count'), 1);
  assert.equal(g.els.status.textContent, 'Counted 1 time.');
  g.els.count.click(); g.els.count.click();
  assert.equal(g.els.status.textContent, 'Counted 3 times.');
});

test('the clock stands still until frames run, and each frame draws the beads cleanly', () => {
  const g = load();
  assert.equal(g.run('APP.t'), 0);
  g.frames(60);
  assert.ok(Math.abs(g.run('APP.t') - 1) < 1e-9);
  g.els.count.click(); g.frames(30);
  assert.deepEqual(g.slips, [], 'the canvas noted no drawing slip');
});
