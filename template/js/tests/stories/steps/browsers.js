'use strict';
// Screens photographed in Firefox and in Chromium: each browser's pictures and baselines kept
// apart, tried on made-up pictures in a scratch folder (no browser needed).
const { Given, When, Then, After } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path'), { spawnSync } = require('child_process');
const { PNG } = require('pngjs');
const screens = require('../../screens');

const ROOT = path.join(__dirname, '..', '..', '..');
const W = 320, H = 200;
// A made-up home screen: a dark background and a panel; `lighter` lifts the panel.
function picture(lighter = 0) {
  const p = new PNG({ width: W, height: H });
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = (y * W + x) * 4, panel = x >= 180 && x < 300 && y >= 30 && y < 110;
    const c = panel ? [30 + lighter, 36 + lighter, 60 + lighter] : [11, 13, 24];
    p.data[i] = c[0]; p.data[i + 1] = c[1]; p.data[i + 2] = c[2]; p.data[i + 3] = 255;
  }
  return PNG.sync.write(p);
}
// A scratch tests/out (Firefox's) with tests/out/chromium inside it, and a baselines folder.
function scratch(world) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'two-browsers-'));
  const out = path.join(root, 'out');
  world.browsers = { root, baselines: path.join(root, 'baselines') };
  world.firefox = { out, baselines: world.browsers.baselines, label: 'tests/out' };
  world.chromium = { out: path.join(out, 'chromium'), baselines: world.browsers.baselines, label: 'tests/out/chromium' };
  fs.mkdirSync(world.chromium.out, { recursive: true });
}
function photograph(o, name, png, browser) {
  fs.writeFileSync(path.join(o.out, `${name}.png`), png);
  fs.writeFileSync(path.join(o.out, `${name}.json`), JSON.stringify({ name, scenario: `the ${name} screen`, ok: true, width: W, height: H, browser, baseline: 'new', problems: [] }));
}
After(function () { if (this.browsers) fs.rmSync(this.browsers.root, { recursive: true, force: true }); });

Given('the {string} screen has an approved baseline in Firefox and in Chromium', function (name) {
  scratch(this); this.name = name;
  for (const b of ['firefox', 'chromium']) { photograph(this[b], name, picture(), b); assert.deepEqual(screens.accept([name], this[b]), [name]); }
});
When('Chromium draws the home panel a little lighter', async function () {
  this.change = await screens.compare(this.name, picture(40), 'chromium', this.chromium);
});
Then('the run says the {string} screen changed from its chromium baseline', function (name) {
  assert.equal(this.change.status, 'changed');
  assert.match(this.change.message, /changed from its chromium baseline/);
  assert.match(this.change.message, new RegExp(`see tests/out/chromium/diffs/${name}\\.png`));
});
Then('the diff picture is written to tests\\/out\\/chromium\\/diffs\\/home.png', function () {
  assert.equal(this.change.diff, path.join(this.chromium.out, 'diffs', 'home.png'));
  assert.ok(fs.existsSync(this.change.diff));
  assert.ok(!fs.existsSync(path.join(this.firefox.out, 'diffs', 'home.png')), "nothing in Firefox's diffs");
});
Then('Firefox\'s picture of the home screen still matches its own baseline', async function () {
  assert.equal((await screens.compare(this.name, picture(), 'firefox', this.firefox)).status, 'same');
});

Given('the last run photographed a new {string} screen in Firefox and in Chromium', function (name) {
  scratch(this); this.name = name;
  for (const b of ['firefox', 'chromium']) photograph(this[b], name, picture(), b);
});
When('{string} is run', function (cmd) {
  const r = spawnSync(path.join(ROOT, 'run-tests.sh'), cmd.split(' '), {
    cwd: ROOT, encoding: 'utf8', timeout: 20000,
    env: { ...process.env, TEST_OUT: this.firefox.out, BASELINES: this.browsers.baselines }
  });
  this.said = r.stdout + r.stderr;
  assert.equal(r.status, 0, this.said);
});
Then('the {string} screen has a Firefox baseline and a Chromium baseline', function (name) {
  for (const b of ['firefox', 'chromium']) assert.ok(fs.existsSync(screens.baselineFile(name, b, this.firefox)), `no ${b} baseline`);
  assert.match(this.said, new RegExp(`accepted 1 firefox baseline\\(s\\): ${name}`));
  assert.match(this.said, new RegExp(`accepted 1 chromium baseline\\(s\\): ${name}`));
});

Given('the screens are photographed with CHROMIUM_PATH pointing at an installed Chrome', function () {
  this.env = { CHROMIUM_PATH: '/usr/bin/chromium' };
});
Then('their baselines are kept as chromium-host, apart from the Docker image\'s Chromium', function () {
  assert.equal(screens.baselineBrowser('chromium', this.env), 'chromium-host');
  assert.equal(screens.baselineBrowser('chromium', {}), 'chromium');
  assert.equal(screens.baselineBrowser('firefox', this.env), 'firefox', 'Firefox is unaffected');
});
