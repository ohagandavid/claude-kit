'use strict';
// The rule tests (tests/unit/rules-*.test.js) check one rule of the app at a time, with no page:
// each test is named for its rule, in a plain sentence that holds the rule's numbers.
//   part(folder)       the folder and those it builds on, in a bare context (as harness.part)
//   rule(name, fn)     a test named for its rule; fn is handed a fresh part each time
//
// RULES_EDIT='[{"file":"js/app/counter.js","from":"% 12","to":"% 10"}]'
// runs the tests on a copy of the app with those words changed as it loads; the files are not
// touched. The story rules-one-at-a-time.feature uses it to see that a wrong number fails the
// test named for its rule, and no other.
const fs = require('fs'), path = require('path');
const test = require('node:test'), assert = require('node:assert/strict');
const harness = require('./harness');

const EDITS = process.env.RULES_EDIT ? JSON.parse(process.env.RULES_EDIT) : [];

// The app's part of this name: the app as it is, or the edited copy.
function part(folder, opts) {
  const g = harness.part(folder, opts);
  if (!EDITS.length) return g;
  const copy = harness.bare([], opts);
  for (const f of g.scripts) {
    let src = fs.readFileSync(path.join(harness.ROOT, f), 'utf8');
    for (const e of EDITS.filter(e => e.file === f)) {
      if (!src.includes(e.from)) throw new Error(`RULES_EDIT: ${f} does not say "${e.from}"`);
      src = src.split(e.from).join(e.to);
    }
    copy.run(src + '\n;void 0');
  }
  return Object.assign(copy, { scripts: g.scripts });
}

// rules('app') gives rule(name, fn): a test named for its rule, played in a fresh part.
const rules = folder => (name, fn) => test(name, () => fn(part(folder)));
// Two numbers that are the same but for rounding in the last places.
function close(got, want, why = '') { assert.ok(Math.abs(got - want) <= 1e-9 * Math.max(1, Math.abs(want)), `${why ? why + ': ' : ''}${got} is not ${want}`); }

module.exports = { part, rules, close, EDITS };
