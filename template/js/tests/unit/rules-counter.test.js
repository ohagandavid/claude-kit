'use strict';
// The counter's rules, one test for each, named for the rule in a plain sentence that holds its
// numbers. They load js/app alone, with no page. The story rules-one-at-a-time.feature lists
// these names: a new rule is a new line there, and a test here whose title is that line.
// Check each number in one test only, so a wrong number fails the test named for its rule.
const assert = require('node:assert/strict');
const { part, rules, close } = require('../rules');
const rule = rules('app');

// The beads once the counter has counted n times, at time t.
const beadsAt = (g, n, t = 0) => g.play((n, t) => { for (let i = 0; i < n; i++) countOne(); APP.t = t; return beads(); }, n, t);

rule('The count starts at 0, and each count adds 1', g => {
  assert.equal(g.run('APP.count'), 0);
  g.run('countOne()'); assert.equal(g.run('APP.count'), 1);
  g.run('countOne(); countOne()'); assert.equal(g.run('APP.count'), 3);
});

rule('One thing is counted as 1 time, and any other number as times: 0 times, 2 times', g => {
  assert.equal(g.run('plural(1, "time")'), '1 time');
  assert.equal(g.run('plural(0, "time")'), '0 times');
  assert.equal(g.run('plural(2, "time")'), '2 times');
});

rule('The status says how many times in a sentence: Counted 2 times.', g => {
  g.run('countOne(); countOne()');
  assert.equal(g.run('status()'), 'Counted 2 times.');
});

rule('There is one bead more than the count, and the beads start again after 12 to a row', g => {
  assert.equal(beadsAt(g, 0).length, 1);
  assert.equal(beadsAt(part('app'), 11).length, 12);
  assert.equal(beadsAt(part('app'), 12).length, 1);
  assert.equal(beadsAt(part('app'), 27).length, 4);
});

rule('The first bead is 40 px from the left, and each next one 36 px further', g => {
  assert.deepEqual(beadsAt(g, 2).map(b => b.x), [40, 76, 112]);
});

rule('A bead bobs 40 px either side of a line 80 px down, twice as fast as the clock, each a step behind the last', g => {
  const at = t => beadsAt(part('app'), 1, t).map(b => b.y);
  assert.deepEqual(beadsAt(g, 0).map(b => b.y), [80]);
  close(at(Math.PI / 4)[0], 120, 'the lowest point');
  close(at(3 * Math.PI / 4)[0], 40, 'the highest point');
  close(at(0)[1], 80 + 40 * Math.sin(1), 'the second bead');
});

rule('A bead is 30 degrees of hue on from the one before, turns 40 degrees a second, and starts again at 360', g => {
  assert.deepEqual(beadsAt(g, 2).map(b => b.hue), [0, 30, 60]);
  assert.deepEqual(beadsAt(part('app'), 1, 2).map(b => b.hue), [80, 110]);
  assert.deepEqual(beadsAt(part('app'), 0, 10).map(b => b.hue), [40]);
});
