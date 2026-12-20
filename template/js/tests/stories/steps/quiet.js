'use strict';
// Test runs speak up only about what failed: ./run-tests.sh on one quick story (and one unit
// test file), and the fixture suite in tests/fixtures/quiet, piped or in a pretend terminal.
const { Given, When, Then, After } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), path = require('path'), { spawnSync } = require('child_process');

const ROOT = path.join(__dirname, '..', '..', '..');
const ONE = 'An unchanged screen passes without anyone looking at it';
const plain = s => s.replace(/\x1b\[[0-9;]*m/g, '').replace(/\r/g, '');
// Runs a command in the repo, piped, or in a pretend terminal (script(1)); returns its output.
// The run writes to a scratch tests/out so the real one is left alone.
function run(world, args, { tty = false, env = {} } = {}) {
  const out = world.scratch = fs.mkdtempSync(path.join(require('os').tmpdir(), 'quiet-'));
  const e = { ...process.env, UNIT_TESTS: 'tests/unit/harness.test.js', TEST_OUT: out, ...env };
  delete e.TEST_QUIET; delete e.TEST_STAGE; delete e.LOOKS; // LOOKS=later: docker-test.sh, not this run, prints the result
  const cmd = ['./run-tests.sh', ...args];
  const r = tty
    ? spawnSync('script', ['-qfec', cmd.map(a => `'${a}'`).join(' '), '/dev/null'], { cwd: ROOT, env: e, encoding: 'utf8', timeout: 50000 })
    : spawnSync(cmd[0], cmd.slice(1), { cwd: ROOT, env: e, encoding: 'utf8', timeout: 50000 });
  world.out = plain(r.stdout + r.stderr); world.code = r.status; world.lines = world.out.split('\n').filter(l => l.trim());
  return world.out;
}
// cucumber-js from a local npm install, or the copy on PATH (the Docker image keeps its packages
// in /opt/app, outside the work tree, with their .bin on PATH)
function cucumberBin() {
  const local = path.join(ROOT, 'node_modules', '.bin', 'cucumber-js');
  return fs.existsSync(local) ? local : 'cucumber-js';
}
function fixtures(world, tags) {
  const env = { ...process.env, TEST_QUIET: '1', TEST_STAGE: 'Checks' };
  delete env.NODE_V8_COVERAGE; // a run that measures coverage counts its own tests, not the fixtures'
  const r = spawnSync(cucumberBin(), ['-c', 'tests/fixtures/quiet/cucumber.js', '--tags', tags],
    { cwd: ROOT, env, encoding: 'utf8', timeout: 50000 });
  world.out = plain(r.stdout + r.stderr); world.code = r.status; world.lines = world.out.split('\n').filter(l => l.trim());
}

After(function () { if (this.scratch) fs.rmSync(this.scratch, { recursive: true, force: true }); });

Given('a run of the tests whose output is not a terminal', function () { this.how = {}; });
Given('a run of the tests in a terminal', function () { run(this, ['--story', ONE], { tty: true }); });
Given('a run of the tests', function () { });
Given('a quiet run of the tests', function () { run(this, ['--quiet', '--story', ONE]); });
Given('a run of the fixture checks whose output is not a terminal', function () { });

When('every check passes', function () { run(this, ['--story', ONE]); assert.equal(this.code, 0, this.out); });
When('one check fails', function () { fixtures(this, 'not @screen'); assert.equal(this.code, 1, this.out); });
When('the home screen has changed from its baseline', function () { fixtures(this, '@screen'); assert.equal(this.code, 1, this.out); });

Then('the output has one line per stage, with its count: syntax, unit tests, stories', function () {
  assert.match(this.out, /^Syntax: ok, all \d+ scripts parse$/m);
  assert.match(this.out, /^Unit tests: 4 passed, 0 failed \(every test: tests\/out\/unit.log\)$/m);
  assert.match(this.out, /^Stories: 1 passed \(\d+ s\)$/m);
  assert.ok(!/==/.test(this.out), 'no stage headings');
});
Then('no line for each passing unit test or story', function () {
  assert.deepEqual(this.lines.filter(l => /✔/.test(l)), []);
});
Then('it ends with {string}', function (s) { assert.equal(this.lines.at(-1), s); });
Then('the whole output is at most {int} lines', function (n) { assert.ok(this.out.split('\n').length <= n, `${this.out.split('\n').length} lines:\n${this.out}`); });

Then('the output names that check with its failing step and error', function () {
  assert.match(this.out, /^✖ Fixture checks: The third check fails$/m);
  assert.match(this.out, /^1\) Scenario: The third check fails # tests\/fixtures\/quiet\/checks.feature:\d+$/m);
  assert.match(this.out, /✖ Then there are 40 crates/);
  assert.match(this.out, /AssertionError \[ERR_ASSERTION\]: the count is one crate short/);
});
Then('no passing check is listed, nor any step that passed, nor a stack frame', function () {
  assert.ok(!/The first check passes|The second check passes/.test(this.out), this.out);
  assert.deepEqual(this.lines.filter(l => /^\s+[✔-] |^\s+at /.test(l)), []);
});
Then('it ends with one line of totals', function () { assert.match(this.lines.at(-1), /^Checks: 2 passed, 1 failed \(\d+ s\)$/); });

Then('the output names the home screen, the share of its pixels that changed and tests\\/out\\/diffs\\/home.png', function () {
  assert.match(this.out, /^✖ Fixture checks: The home screen$/m);
  assert.match(this.out, /The home screen changed from its firefox baseline: [\d.]+% of its pixels \(\d+\).*see tests\/out\/diffs\/home.png/);
});

Then('every passing check gets its own line, as before', function () {
  assert.match(this.out, /== Syntax ==/); assert.match(this.out, /✔ badText\(\) flags/);
  assert.match(this.out, new RegExp(`✔ Screens and drawing check themselves: ${ONE}`));
  assert.match(this.out, /1 scenario \(1 passed\)/);
});
Then('{string} lists every check even when the output is not a terminal', function (flag) {
  run(this, [flag, '--story', ONE]);
  assert.match(this.out, new RegExp(`✔ Screens and drawing check themselves: ${ONE}`)); assert.match(this.out, /== Stories ==/);
});
Then('{string} lists only failures and totals even in a terminal', function (flag) {
  run(this, [flag, '--story', ONE], { tty: true });
  assert.deepEqual(this.lines.filter(l => /✔|==/.test(l)), []); assert.match(this.out, /^Stories: 1 passed/m);
});
Then('tests\\/out\\/unit.log lists every unit test', function () {
  this.unitLog = fs.readFileSync(path.join(this.scratch, 'unit.log'), 'utf8');
  assert.equal((this.unitLog.match(/^✔ /gm) || []).length, 4, this.unitLog);
});
Then('tests\\/out\\/stories.html reports every story', function () {
  assert.ok(fs.readFileSync(path.join(this.scratch, 'stories.html'), 'utf8').includes(ONE));
});

module.exports = { cucumberBin, run, ONE };
