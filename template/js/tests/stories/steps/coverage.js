'use strict';
// A full test run says how much of the app its tests ran, and fails below 100%: the measuring
// (tests/coverage.js) on a made-up app of two folders (tests/fixtures/coverage), ./run-tests.sh
// on one quick story, and the runner's own account of the stages a run would have (--plan).
const { Given, When, Then, After } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path'), { spawnSync } = require('child_process');
const coverage = require('../../coverage');
const { ROOT, SCRIPTS, FOLDERS } = require('../../harness');
const { run, ONE } = require('./quiet');
const layout = require('../../layout');

const APP_DIR = path.join(ROOT, 'tests', 'fixtures', 'coverage');
const scratch = world => world.covDir || (world.covDir = fs.mkdtempSync(path.join(os.tmpdir(), 'coverage-')));
After(function () { if (this.covDir) fs.rmSync(this.covDir, { recursive: true, force: true }); });

// One of the made-up app's tests (play.js), as a stage of a run that measures: Node keeps the
// record of what it ran in <records>/<stage>/, as it does for the real stages.
function play(world, what, stage) {
  const r = spawnSync(process.execPath, [path.join(APP_DIR, 'play.js'), what, world.app],
    { env: { ...process.env, NODE_V8_COVERAGE: path.join(world.records, stage) }, encoding: 'utf8', timeout: 20000 });
  assert.equal(r.status, 0, r.stderr);
}
const measure = world => world.m = coverage.measure({ root: world.app, records: world.records });
// The stage as run-tests.sh runs it, quiet or for a person at a terminal.
function reported(world, quiet, ...flags) {
  const r = spawnSync(process.execPath, [path.join(ROOT, 'tests', 'coverage.js'), 'report', world.records, '--root', world.app, '--out', path.join(scratch(world), 'out'), ...flags],
    { env: { ...process.env, TEST_QUIET: quiet ? '1' : '0' }, encoding: 'utf8', timeout: 20000 });
  world.out = r.stdout + r.stderr; world.code = r.status;
}
const folder = (m, name) => m.folders.find(f => f.name === name);
const script = (m, file) => m.scripts.find(s => s.file === file);
const source = (world, file) => fs.readFileSync(path.join(world.app, file), 'utf8');
const lineOf = (src, text) => src.split('\n').findIndex(l => l.includes(text)) + 1;
const shares = m => [m.app, ...m.folders, ...m.scripts].map(t => [t.name || t.file || 'the app', t.share]);

Given('a made-up app with a hold and a bridge', function () {
  this.app = APP_DIR; this.records = path.join(scratch(this), 'records');
});
When('its only test stows a sealed crate in the hold and weighs it', function () { play(this, 'stow', 'unit'); measure(this); });

Then("the hold's share is more than half of its code and less than all of it", function () {
  const hold = folder(this.m, 'hold');
  assert.ok(hold.share > 50 && hold.share < 100, `the hold's share is ${hold.share}%`);
});
Then("the bridge's share is 0%, because no test loaded it", function () { assert.equal(folder(this.m, 'bridge').share, 0); });
Then("the app's share is all the code that ran over all the code there is", function () {
  // the code there is, counted another way: the made-up app has only line comments
  const code = f => source(this, f).replace(/\/\/.*$/gm, '').replace(/\s/g, '').length;
  for (const s of this.m.scripts) assert.equal(s.code, code(s.file), `${s.file}: its code, in characters`);
  const sum = k => this.m.scripts.reduce((a, s) => a + s[k], 0);
  assert.equal(this.m.app.code, sum('code'));
  assert.equal(this.m.app.share, 100 * sum('ran') / sum('code'));
  assert.ok(this.m.app.share > folder(this.m, 'bridge').share && this.m.app.share < folder(this.m, 'hold').share);
});

Then(/^the report names "(\w+)" in (js\/\S+) as never run, with its line$/, function (name, file) {
  const line = lineOf(source(this, file), `function ${name}(`);
  assert.deepEqual(script(this.m, file).never, [{ name, line }]);
  assert.ok(coverage.text(this.m).includes(`${file}  ${Math.round(script(this.m, file).share)}%\n    never ran: ${name} (line ${line})\n`), coverage.text(this.m));
});
Then('it does not name {string} or {string}, which ran', function (a, b) {
  const named = this.m.scripts.flatMap(s => s.never.map(f => f.name));
  assert.ok(!named.includes(a) && !named.includes(b), `named as never run: ${named}`);
});
Then(/^(js\/\S+) is short of 100%, because weighing a loose crate never ran$/, function (file) {
  const s = script(this.m, file), loose = lineOf(source(this, file), '* 1.1');
  assert.ok(s.share > 50 && s.share < 100, `${file}: ${s.share}%`);
  assert.deepEqual(s.never, [], 'weigh itself ran');
  assert.deepEqual(s.lines, [[loose, loose]], 'the line of the loose crate is the one not run');
});

When('a long comment is added to a function no test ran', function () {
  play(this, 'stow', 'unit'); this.before = measure(this);
  // a copy of the app whose jettison() carries a long comment and blank lines
  const copy = path.join(scratch(this), 'game');
  for (const f of ['index.html', ...this.m.scripts.map(s => s.file)]) {
    fs.mkdirSync(path.dirname(path.join(copy, f)), { recursive: true }); fs.copyFileSync(path.join(APP_DIR, f), path.join(copy, f));
  }
  const file = path.join(copy, 'js', 'hold', 'crates.js'), src = fs.readFileSync(file, 'utf8');
  const padded = src.replace('  return HOLD.pop();', `  // ${'Thrown overboard to outrun a patrol. '.repeat(12)}\n\n\n  /* and nobody\n     tests it */\n  return HOLD.pop();`);
  assert.notEqual(padded, src); fs.writeFileSync(file, padded);
  this.app = copy; this.records = path.join(scratch(this), 'records-again');
  play(this, 'stow', 'unit'); measure(this);
});
Then('every share stays the same', function () { assert.deepEqual(shares(this.m), shares(this.before)); });

When('its unit test stows a crate and its story steers the bridge', function () { play(this, 'stow', 'unit'); play(this, 'steer', 'stories'); measure(this); });
Then("the report gives each folder's share for the unit tests alone, the stories alone, and all the tests together", function () {
  assert.deepEqual(this.m.stages, ['unit', 'stories']);
  const rows = coverage.table(this.m).split('\n').map(l => l.trim().split(/ {2,}/));
  assert.deepEqual(rows[0], ['Folder', 'All tests', 'Unit tests alone', 'Stories alone', 'Functions never run']);
  assert.deepEqual(rows.slice(1).map(r => r[0]), ['hold', 'bridge', 'The app']);
  for (const f of this.m.folders) assert.ok(f.share >= f.by.unit && f.share >= f.by.stories && f.share <= f.by.unit + f.by.stories, `${f.name}: together ${f.share}%, alone ${f.by.unit}% and ${f.by.stories}%`);
  // the story loaded the hold without playing it, so the unit test alone ran more of it
  const hold = folder(this.m, 'hold'); assert.ok(hold.by.stories > 0 && hold.by.stories < hold.by.unit && hold.share === hold.by.unit);
});
Then("the bridge's share is 0% for the unit tests alone and more than 0% for all the tests together", function () {
  const bridge = folder(this.m, 'bridge');
  assert.equal(bridge.by.unit, 0); assert.ok(bridge.share > 0 && bridge.share === bridge.by.stories);
});

Given('a run of the tests whose output is not a terminal, asked for coverage', function () {
  // started as a story of a measuring run starts it: with that run's record folder in its environment
  this.stray = path.join(scratch(this), 'stray');
  run(this, ['--coverage', '--story', ONE], { env: { NODE_V8_COVERAGE: this.stray } });
  assert.equal(this.code, 0, this.out);
});
Then("the output has one more line: {string}, the share of the app's code that ran, each folder's share in the order the page loads them, and how many functions never ran", function (label) {
  assert.deepEqual(this.lines.map(l => l.match(/^\w+/)[0]), ['Syntax', 'Unit', 'Stories', label, 'ALL'], this.out);
  const m = this.lines[3].match(/^Coverage of this narrowed run: ([\d.]+)% of the app's code ran \((.+)\); (\d+) functions? never ran \(every script: (.+)\)$/);
  assert.ok(m, this.lines[3]);
  assert.deepEqual(m[2].split(', ').map(f => f.replace(/ \d+$/, '')), [...FOLDERS, 'main.js']);
  this.said = { share: m[1], never: +m[3], file: m[4] };
});
Then(/^tests\/out\/coverage\.txt lists every script of the app with its share$/, function () {
  assert.equal(this.said.file, path.join(this.scratch, 'coverage.txt'));
  const txt = fs.readFileSync(this.said.file, 'utf8');
  assert.deepEqual(txt.match(/^js\/\S+(?=  \d+%$)/gm), SCRIPTS);
  assert.equal((txt.match(/ \(line \d+\)/g) || []).length, this.said.never, 'every function that never ran is named');
});
Then(/^tests\/out\/coverage\.json holds the same numbers for other tools$/, function () {
  const j = JSON.parse(fs.readFileSync(path.join(this.scratch, 'coverage.json'), 'utf8'));
  assert.equal(j.narrowed, true); assert.deepEqual(j.stages, ['unit', 'stories']);
  assert.equal(j.app.share.toFixed(1), this.said.share); assert.equal(j.app.never, this.said.never);
  assert.deepEqual(j.folders.map(f => f.name), [...FOLDERS, 'main.js']);
  assert.deepEqual(j.scripts.map(s => s.file), SCRIPTS);
});
Then('the test runs that the stories start themselves are left out of the measure', function () {
  assert.ok(!fs.existsSync(this.stray) || !fs.readdirSync(this.stray).length, 'the run wrote into the record of the run that started it');
  assert.ok(!fs.existsSync(path.join(this.scratch, 'coverage-raw')), "the run's own record is cleared away once it is reported");
});

Given('the coverage of the made-up app, reported in a terminal', function () {
  this.app = APP_DIR; this.records = path.join(scratch(this), 'records');
  play(this, 'stow', 'unit'); play(this, 'steer', 'stories'); measure(this); reported(this, false);
});
Then('each folder has a row: its share for all the tests, its share for the unit tests alone, and its functions that never ran', function () {
  const rows = this.out.split('\n').map(l => l.trim().split(/ {2,}/)), whole = n => `${Math.round(n)}%`;
  assert.deepEqual(rows[0], ['Folder', 'All tests', 'Unit tests alone', 'Stories alone', 'Functions never run'], this.out);
  this.m.folders.forEach((f, i) => assert.deepEqual(rows[i + 1], [f.name, whole(f.share), whole(f.by.unit), whole(f.by.stories), String(f.never)]));
  assert.deepEqual(rows[3], ['The app', `${this.m.app.share.toFixed(1)}%`, `${this.m.app.by.unit.toFixed(1)}%`, `${this.m.app.by.stories.toFixed(1)}%`, '2']);
  assert.match(this.out, /coverage\.txt\n$/);
});

// Which stages a run would have, by the runner's own account.
function plan(flags) {
  const env = { ...process.env }; delete env.UNIT_TESTS;
  const r = spawnSync('./run-tests.sh', [...flags.split(' ').filter(Boolean), '--plan'], { cwd: ROOT, env, encoding: 'utf8', timeout: 20000 });
  assert.equal(r.status, 0, r.stdout + r.stderr);
  const m = r.stdout.match(/^Stages: (.+)\n$/); assert.ok(m, r.stdout);
  return m[1].split(', ');
}
const measures = stages => stages.some(s => s.startsWith('coverage'));
Then('a full run has a coverage stage', function () {
  const stages = plan('');
  assert.equal(stages.at(-1), 'coverage'); assert.ok(stages.some(s => s.startsWith('screens')), `a full run: ${stages}`);
});
Then('a {string} run has none', function (flags) { assert.ok(!measures(plan(flags)), `${flags}: ${plan(flags)}`); });
Then('a {string} run has one', function (flags) { assert.equal(plan(flags).at(-1), 'coverage'); });
Then('a {string} run has one, marked as narrowed, because its shares cover only those stories', function (flags) {
  assert.equal(plan(flags).at(-1), 'coverage (narrowed)');
});
Then('a {string} run has none, because photographs in a browser are not measured', function (flags) {
  assert.ok(!measures(plan(flags)), `${flags}: ${plan(flags)}`); assert.ok(!measures(plan(`${flags} --coverage`)), 'even when asked');
});

Given('a made-up app whose tests ran next to nothing', function () {
  this.app = APP_DIR; this.records = path.join(scratch(this), 'records'); play(this, 'idle', 'unit');
});
When('its coverage is reported as a narrowed run', function () { reported(this, true, '--narrowed', '--hold'); });
Then('the report says how little ran', function () {
  // nothing of the hold was even loaded, and none of the app's five functions was called
  const m = this.out.match(/^Coverage of this narrowed run: ([\d.]+)% of the app's code ran \(hold 0, bridge \d+\); 5 functions never ran /);
  assert.ok(m && +m[1] > 0 && +m[1] < 25, this.out);
});
Then('the stage still passes', function () { assert.equal(this.code, 0, this.out); });

// ---------- the 100% is held ----------
When('the stage holds the 100%', function () { reported(this, true, '--hold'); });
Then('the stage fails', function () { assert.equal(this.code, 1, this.out); });
Then('it says {string}', function (words) { assert.ok(this.out.includes(words), this.out); });
Then('holding the unit tests alone to the bridge says {string}', function (words) {
  this.out = coverage.held(this.m, { unit: ['bridge'] }).join('\n');
  assert.ok(this.out.includes(words), this.out);
});
Then(/^the unit tests alone are held to every folder that js\/README\.md does not mark as touching the page$/, function () {
  const rules = layout.map().filter(r => !r.page).map(r => r.folder.slice(3));
  assert.ok(rules.length > 0, 'the map marks every folder as touching the page, so no rule is held to its unit tests');
  // a measure in which the unit tests ran nothing: each of those folders is named, and no other
  const m = coverage.measure({ root: ROOT, stages: {} });
  for (const f of m.folders) f.by.unit = 0; for (const s of m.scripts) { s.by.unit = 0; s.linesBy = { unit: [] }; s.share = 100; } m.app.share = 100;
  const said = coverage.held(m, { unit: rules }).filter(l => l.startsWith('The unit tests alone'));
  assert.deepEqual(said.map(l => l.match(/of js\/(\S+),/)[1]), rules);
  assert.match(fs.readFileSync(path.join(ROOT, 'tests', 'coverage.js'), 'utf8'), /held\(r, \{ unit: opt\('--root'\) \? \[\] : rulesFolders\(\) \}\)/);
});
Then('a run of every test holds the 100%: {string} is given {string}', function (cmd, flag) {
  const sh = fs.readFileSync(path.join(ROOT, 'run-tests.sh'), 'utf8');
  assert.ok(sh.includes(cmd) && /hold=\(--hold\); \[ \$NARROW = 1 \] && hold=\(--narrowed\)/.test(sh), 'run-tests.sh no longer holds a run of every test to the 100%');
  assert.equal(flag, '--hold'); assert.equal(coverage.MIN, 100, 'the 100% was lowered');
});
