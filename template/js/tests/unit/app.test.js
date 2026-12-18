'use strict';
// Unit tests: low-level invariants about the code rather than a person's story.
// load() gives a fresh app; g.run(code) evaluates code in it; g.play(fn, ...args) runs a function.
const test = require('node:test'), assert = require('node:assert/strict');
const { load, bare } = require('../harness');

test('plural() agrees with its number', () => {
  const g = load();
  assert.equal(g.run('plural(1, "time")'), '1 time');
  assert.equal(g.run('plural(0, "time")'), '0 times');
  assert.equal(g.run('plural(2, "time")'), '2 times');
});

test('the app loads without errors and the clock stands still until frames run', () => {
  const g = load();
  assert.deepEqual(g.errors, []);
  assert.equal(g.run('APP.t'), 0);
  g.frames(60);
  assert.ok(Math.abs(g.run('APP.t') - 1) < 1e-9);
});

test('the rules count with no page at all', () => {
  const g = bare(['app']);
  assert.deepEqual(g.scripts, ['js/app/counter.js']);
  assert.equal(g.run('typeof document'), 'undefined');
  g.run('countOne(); countOne()');
  assert.equal(g.run('status()'), 'Counted 2 times.');
});
