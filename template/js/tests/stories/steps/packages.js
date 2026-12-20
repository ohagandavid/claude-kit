'use strict';
// The tests find their tools wherever the packages are kept: in ./node_modules after npm ci, or
// in the Docker image's /opt/app/node_modules through NODE_PATH.
const { Given, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const { spawnSync } = require('child_process');
const path = require('path');
const screens = require('../../screens');
const { cucumberBin } = require('./quiet');

const ROOT = path.join(__dirname, '..', '..', '..');

Given('the test packages may be kept outside the work tree, as in the Docker image', function () {
  this.packages = require.resolve('pixelmatch').replace(/node_modules.*$/, 'node_modules');
});
Then('the screens can load their picture comparer', async function () {
  assert.equal(typeof await screens.loadPixelmatch(), 'function', `pixelmatch not found (packages in ${this.packages})`);
});
Then('the quiet-output fixtures can run cucumber-js', function () {
  const r = spawnSync(cucumberBin(), ['--version'], { cwd: ROOT, encoding: 'utf8', timeout: 20000 });
  assert.equal(r.status, 0, `cucumber-js did not run (packages in ${this.packages}): ${r.error || r.stderr}`);
});
