'use strict';
// Rules checked one at a time: the story runs a rules file from tests/unit by itself and reads
// the name and the result of each test in it. For the wrong-number check the same file is run
// on a copy of the app with one number changed as it loads (RULES_EDIT, see tests/rules.js);
// the app's own files are not touched.
const { Given, When, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), path = require('path'), { spawnSync } = require('child_process');
const { ROOT } = require('../../harness');

// The number a story row names: where the app keeps it, and how it is written there.
// A new row of the story's last table needs its line here. (The placeholder's: replace them.)
const NUMBERS = {
  'the beads to a row': { file: 'js/app/counter.js', says: n => `APP.count % ${n}` },
  'the space from bead to bead': { file: 'js/app/counter.js', says: n => `40 + i * ${n}` },
  'the hue a bead turns in a second': { file: 'js/app/counter.js', says: n => `APP.t * ${n}) % 360` }
};

// One run of a unit test file, read from its TAP report: each test's name and whether it passed.
// A worker runs a file once for the app as it is, and once for each edited copy.
const runs = new Map();
function run(file, edits) {
  const key = file + (edits ? ' ' + JSON.stringify(edits) : '');
  if (runs.has(key)) return runs.get(key);
  assert.ok(fs.existsSync(path.join(ROOT, file)), `${file} does not exist`);
  const env = { ...process.env };
  delete env.NODE_V8_COVERAGE; // a coverage run counts what the stories play, not what this file plays
  delete env.RULES_EDIT; if (edits) env.RULES_EDIT = JSON.stringify(edits);
  const r = spawnSync(process.execPath, ['--test', '--test-reporter=tap', file], { cwd: ROOT, env, encoding: 'utf8', timeout: 50000 });
  const out = { passed: [], failed: [], text: r.stdout + r.stderr };
  for (const line of r.stdout.split('\n')) {
    const m = /^\s*(not ok|ok) \d+ - (.+?)(?: # (?:SKIP|TODO).*)?$/.exec(line);
    if (!m || m[2].endsWith(file)) continue; // some versions of Node report the file as a test of its own
    (m[1] === 'ok' && !/# (SKIP|TODO)/.test(line) ? out.passed : out.failed).push(m[2]);
  }
  runs.set(key, out);
  return out;
}
const tail = r => r.text.split('\n').filter(l => /^\s*(not ok|error:|RULES_EDIT|Error)/.test(l)).slice(0, 12).join('\n  ');
const rulesFiles = () => fs.readdirSync(path.join(ROOT, 'tests', 'unit')).filter(f => /^rules-.*\.test\.js$/.test(f)).sort();

When(/^the unit tests in (tests\/unit\/[\w.-]+) are run$/, function (file) { this.ruleRun = run(file, null); this.ruleFile = file; });
Then('every one of them passes', function () {
  const r = this.ruleRun;
  assert.ok(r.passed.length > 0, `${this.ruleFile} ran no tests:\n  ${r.text.slice(0, 600)}`);
  assert.deepEqual(r.failed, [], `${this.ruleFile}: ${r.failed.length} of ${r.passed.length + r.failed.length} tests failed`);
});
Then('each of these rules has a test named for it', function (table) {
  const rules = table.raw().map(row => row[0]), r = this.ruleRun;
  const missing = rules.filter(rule => r.passed.filter(name => name === rule).length !== 1);
  assert.deepEqual(missing, [], `Rules with no passing test of exactly that name in ${this.ruleFile}`);
  // and the file holds nothing else: a test there is a rule of the story
  assert.deepEqual(r.passed.concat(r.failed).filter(name => !rules.includes(name)), [], `Tests in ${this.ruleFile} that the story does not list`);
});
Then(/^every file tests\/unit\/rules-\*\.test\.js is run by a scenario of this story$/, function () {
  const story = fs.readFileSync(path.join(ROOT, 'tests', 'stories', 'rules-one-at-a-time.feature'), 'utf8');
  const unlisted = rulesFiles().filter(f => !story.includes(`When the unit tests in tests/unit/${f} are run\n`));
  assert.deepEqual(unlisted, [], 'Rules files with no scenario in rules-one-at-a-time.feature listing their rules');
  assert.ok(rulesFiles().length > 0, 'tests/unit has no rules-<subject>.test.js');
});

Given(/^a copy of the app's rules in which (.+) is (\S+)(?: \S+)? instead of (\S+)(?: \S+)?$/, function (what, wrong, right) {
  const number = NUMBERS[what];
  assert.ok(number, `The steps do not know where the app keeps "${what}" (NUMBERS in tests/stories/steps/rule-tests.js)`);
  const from = number.says(parseFloat(right)), to = number.says(parseFloat(wrong));
  assert.ok(fs.readFileSync(path.join(ROOT, number.file), 'utf8').includes(from), `${number.file} no longer says "${from}": is ${what} still ${right}?`);
  assert.notEqual(from, to);
  this.ruleEdits = [{ file: number.file, from, to }];
});
When(/^the unit tests in (tests\/unit\/[\w.-]+) are run on the copy$/, function (file) { this.ruleRun = run(file, this.ruleEdits); this.ruleFile = file; });
Then('exactly one test fails: the one for the rule that begins {string}', function (begins) {
  const r = this.ruleRun;
  assert.ok(r.passed.length > 0, `${this.ruleFile} did not run on the copy:\n  ${tail(r) || r.text.slice(0, 600)}`);
  assert.equal(r.failed.length, 1, `${r.failed.length} tests failed on the copy${r.failed.length ? ':\n  ' + r.failed.join('\n  ') : ''}`);
  assert.ok(r.failed[0].startsWith(begins), `The test that failed is "${r.failed[0]}"`);
  // and with the number as it is, that same test passes
  assert.ok(run(this.ruleFile, null).passed.includes(r.failed[0]), `"${r.failed[0]}" fails on the app as it is, too`);
});

Then(/^tests\/README\.md says a rule with a number in it gets a unit test named for it, in the rules file for its subject$/, function () {
  const readme = fs.readFileSync(path.join(ROOT, 'tests', 'README.md'), 'utf8').replace(/\s+/g, ' ');
  for (const say of ['tests/unit/rules-<subject>.test.js', 'named for the rule', 'tests/rules.js', 'RULES_EDIT', 'rules-one-at-a-time.feature']) {
    assert.ok(readme.includes(say), `tests/README.md does not mention ${say}`);
  }
});
