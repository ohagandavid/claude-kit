'use strict';
// Screens and drawing check themselves: the screens' baselines (tests/screens.js), tried on a
// made-up home picture in a scratch folder, and the canvas's slips (tests/harness.js).
const { Given, When, Then, After } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process');
const { PNG } = require('pngjs');
const screens = require('../../screens');

const W = 640, H = 400, PANEL = { x: 380, y: 60, w: 200, h: 140 };
// A made-up home screen: a starfield, a planet and a panel; `lighter` lifts the panel.
function picture(lighter = 0) {
  const p = new PNG({ width: W, height: H });
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = (y * W + x) * 4, star = (x * 7919 + y * 104729) % 997 === 0, inPlanet = (x - 160) ** 2 + (y - 220) ** 2 < 90 ** 2;
    const inPanel = x >= PANEL.x && x < PANEL.x + PANEL.w && y >= PANEL.y && y < PANEL.y + PANEL.h;
    const c = inPanel ? [30 + lighter, 36 + lighter, 60 + lighter] : star ? [240, 240, 255] : inPlanet ? [70, 120, 200] : [11, 13, 24];
    p.data[i] = c[0]; p.data[i + 1] = c[1]; p.data[i + 2] = c[2]; p.data[i + 3] = 255;
  }
  return PNG.sync.write(p);
}
// A scratch out/ and baselines/ folder for this scenario, and a photograph "taken" into it.
function scratch(world) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'baselines-'));
  world.dirs = { out: path.join(dir, 'out'), baselines: path.join(dir, 'baselines'), root: dir };
  fs.mkdirSync(world.dirs.out, { recursive: true });
  return world.dirs;
}
function photograph(world, name, png, change) {
  fs.writeFileSync(path.join(world.dirs.out, `${name}.png`), png);
  fs.writeFileSync(path.join(world.dirs.out, `${name}.json`), JSON.stringify({
    name, scenario: `the ${name} screen`, ok: !change || change.status !== 'changed', width: W, height: H, browser: 'firefox',
    baseline: change ? change.status : 'new', problems: change && change.message ? [change.message] : []
  }));
}
After(function () { if (this.dirs) fs.rmSync(this.dirs.root, { recursive: true, force: true }); });

// ---------- baselines ----------
Given('the {string} screen has an approved baseline', function (name) {
  scratch(this); this.name = name;
  photograph(this, name, picture());
  assert.deepEqual(screens.accept([name], this.dirs), [name]);
  assert.ok(fs.existsSync(screens.baselineFile(name, 'firefox', this.dirs)));
});
Given('a screen with no baseline', function () { scratch(this); this.name = 'home'; });
When('the screens are photographed( again with nothing changed)', async function () {
  this.change = await screens.compare(this.name, picture(), 'firefox', this.dirs);
  photograph(this, this.name, picture(), this.change);
});
When('the home panel is drawn a little lighter', async function () {
  this.change = await screens.compare(this.name, picture(40), 'firefox', this.dirs);
  photograph(this, this.name, picture(40), this.change);
});
Then('the {string} screen matches its baseline', function (name) {
  assert.equal(this.change.status, 'same'); assert.equal(this.change.pixels, 0); assert.equal(this.change.message, null);
});
Then('no diff picture is written for it', function () {
  assert.ok(!fs.existsSync(path.join(this.dirs.out, 'diffs', `${this.name}.png`)));
});
Then('the run fails, saying the {string} screen changed and by what share of its pixels', function (name) {
  assert.equal(this.change.status, 'changed');
  assert.equal(this.change.pixels, PANEL.w * PANEL.h, 'every pixel of the panel, and nothing else');
  assert.match(this.change.message, /changed from its firefox baseline: 10\.9% of its pixels \(28000\)/);
  assert.match(this.change.message, /--accept home/);
});
Then('a diff picture cropped to the changed area is written to tests\\/out\\/diffs\\/home.png', function () {
  const file = path.join(this.dirs.out, 'diffs', 'home.png');
  assert.equal(this.change.diff, file);
  const d = PNG.sync.read(fs.readFileSync(file)), pad = 24, w = PANEL.w + 2 * pad, h = PANEL.h + 2 * pad;
  assert.deepEqual(this.change.box, { x: PANEL.x - pad, y: PANEL.y - pad, w, h });
  // wider than tall: the baseline's area above the new picture's, 6 pixels apart
  assert.deepEqual([d.width, d.height], [w, h * 2 + 6]);
  const px = (x, y) => [...d.data.subarray((y * d.width + x) * 4, (y * d.width + x) * 4 + 3)];
  assert.deepEqual(px(pad + 10, pad + 10), [30, 36, 60], 'above: the panel as approved');
  assert.deepEqual(px(pad + 10, h + 6 + pad + 10), [255, 0, 0], 'below: the changed pixels in red');
  assert.deepEqual(px(2, h + 6 + 2), [11, 13, 24], 'below: the unchanged margin as it is now');
});
Then('the contact sheet shows the changed screens first', function () {
  fs.writeFileSync(path.join(this.dirs.out, 'map.json'), JSON.stringify({ name: 'map', scenario: 'the map', ok: true, width: W, height: H, browser: 'firefox', baseline: 'same', problems: [] }));
  fs.writeFileSync(path.join(this.dirs.out, 'title.json'), JSON.stringify({ name: 'title', scenario: 'the title', ok: true, width: W, height: H, browser: 'firefox', baseline: 'new', problems: [] }));
  const feature = path.join(this.dirs.root, 'screens.feature');
  fs.writeFileSync(feature, 'Feature: screens\n  @title\n  Scenario: a\n  @map\n  Scenario: b\n  @home\n  Scenario: c\n');
  const html = screens.sheet({ ...this.dirs, feature });
  const order = [...html.matchAll(/<b>([a-z-]+)<\/b>/g)].map(m => m[1]);
  assert.deepEqual(order, ['home', 'title', 'map'], 'changed, then new, then unchanged');
  assert.match(html, /1 changed, 0 failed, 1 new, 1 unchanged/);
  assert.match(html, /<img src="diffs\/home.png"/, 'a changed screen shows its diff picture');
});
Then('it is reported as new, to be looked at once', function () {
  assert.equal(this.change.status, 'new');
  assert.match(this.change.message, /new screen: no firefox baseline yet; look at tests\/out\/home.png once, then accept it with --accept home/);
  assert.ok(!fs.existsSync(path.join(this.dirs.out, 'diffs', 'home.png')));
});
Then('{string} makes the current picture its baseline', async function (cmd) {
  // the command line run-tests.sh --accept hands over to
  const said = execFileSync(process.execPath, [path.join(__dirname, '..', '..', 'screens.js'), 'accept', this.name],
    { env: { ...process.env, SHOTS_OUT: this.dirs.out, BASELINES: this.dirs.baselines }, encoding: 'utf8' });
  assert.match(said, /accepted 1 firefox baseline\(s\): home/);
  const r = JSON.parse(fs.readFileSync(path.join(this.dirs.out, 'home.json'), 'utf8'));
  assert.equal(r.baseline, 'same'); assert.deepEqual(r.problems, []);
  assert.equal((await screens.compare(this.name, picture(), 'firefox', this.dirs)).status, 'same');
});

// ---------- the canvas's slips ----------
// Drawn on the app's own canvas, through the same 2D context the app gets.
const draw = code => function () { return this.play(code => { const g = document.querySelector('canvas').getContext('2d'); (0, eval)(`(g => { ${code} })`)(g); }, code); };
When('the app draws a dot at NaN', draw('g.beginPath(); g.arc(NaN, 40, 6, 0, Math.PI * 2); g.fill();'));
When('the app writes a label that is missing on the canvas', draw('const label = {}.name; g.fillText(String(label), 10, 20);'));
When('the app draws a circle with a radius below zero', draw('g.beginPath(); g.arc(40, 40, -12, 0, Math.PI * 2); g.fill();'));
// These stories end in the slip being caught, so the slips are taken here and the story passes.
function caught(world, re) {
  const s = world.engine.slips, hit = s.filter(x => re.test(x));
  assert.ok(hit.length, `no slip matching ${re} among: ${JSON.stringify(s)}`);
  s.length = 0;
  return hit;
}
Then('the story fails, naming the drawing call that got NaN', function () { caught(this, /^arc: argument 0 is NaN$/); });
Then('the story fails, quoting the text drawn on the canvas', function () { caught(this, /^fillText: text "undefined"$/); });
Then('the story fails, naming the drawing call with the negative radius', function () { caught(this, /^arc: radius -12 is negative$/); });
