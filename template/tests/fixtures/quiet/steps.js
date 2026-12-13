'use strict';
// Steps of the fixture suite: some pass, one fails like a broken story, one fails like a screen
// that changed from its baseline (the real comparison, on made-up pictures).
const { Given, When, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), os = require('os'), path = require('path');
const { PNG } = require('pngjs');
const screens = require('../../screens');

Given('a check that passes', () => {});
Given('another check that passes', () => {});
When('the cargo is counted', function () { this.crates = 39; });
Then('there are {int} crates', function (n) { assert.equal(this.crates, n, 'the count is one crate short'); });
Then('the home screen looks as approved', async function () {
  const pic = shade => { const p = new PNG({ width: 200, height: 100 }); p.data.fill(shade); return PNG.sync.write(p); };
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'quiet-')), o = { out: path.join(dir, 'out'), baselines: path.join(dir, 'b') };
  try {
    fs.mkdirSync(path.join(o.baselines, 'firefox'), { recursive: true });
    fs.writeFileSync(path.join(o.baselines, 'firefox', 'home.png'), pic(20));
    const c = await screens.compare('home', pic(90), 'firefox', o);
    if (c.status === 'changed') throw new Error(`The home screen ${c.message}`);
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});
