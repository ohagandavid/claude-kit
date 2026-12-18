'use strict';
// A place for everything: the code is held to its plan, the table in js/README.md. The steps
// read the scripts without running them (tests/layout.js) and load a folder into a bare
// JavaScript context with no page (harness.bare). They name no folder of this app: the map
// is the source, so growing the app means editing the map, not these steps.
const { Given, When, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const harness = require('../../harness'), layout = require('../../layout');

// Passes when nothing of these kinds breaks the plan; otherwise fails with each one in words.
const holds = (...kinds) => {
  const found = layout.problems().filter(p => kinds.includes(p.kind)).map(p => p.text);
  assert.equal(found.length, 0, `\n  ${found.slice(0, 12).join('\n  ')}${found.length > 12 ? `\n  and ${found.length - 12} more` : ''}`);
};

Then('the map says what each folder holds and what it may build on', function () {
  assert.ok(layout.map().length > 0, `${layout.MAP} has no table of folders`);
  holds('map');
});
Then(/^every script under js\/ is in a folder of the map or is js\/main\.js$/, function () { holds('place'); });
Then(/^index\.html loads every one of them, each folder after the folders it may build on$/, function () { holds('load'); });
Then('no script uses a name declared in a folder it may not build on', function () { holds('direction'); });
Then(/^only the folders the map marks, and js\/main\.js, touch the page, the canvas, storage or timers$/, function () { holds('page'); });
Then('no script is longer than {int} lines', function (max) {
  assert.equal(max, layout.MAX_LINES, `the story and tests/layout.js disagree on the limit`);
  holds('length');
});
Then(/^CLAUDE\.md sends every new task to the map before it adds a script$/, function () {
  const t = require('fs').readFileSync(require('path').join(harness.ROOT, 'CLAUDE.md'), 'utf8');
  assert.ok(t.includes(layout.MAP), `CLAUDE.md does not point to ${layout.MAP}`);
  assert.match(t, /Read it before you add/, 'CLAUDE.md does not say to read the map before adding to the code');
});

// ---------- a part that runs on its own ----------
Given('only the folders that do not touch the page, with no page at all', function () {
  this.part = harness.bare(layout.map().filter(r => !r.page).map(r => r.folder.slice(3)));
  assert.ok(this.part.scripts.length > 0, 'no script was loaded: the map marks every folder as touching the page');
});
Then('they load without a page: no document, no window, no storage', function () {
  const there = ['document', 'window', 'localStorage', 'requestAnimationFrame'].filter(n => this.part.run(`typeof ${n}`) !== 'undefined');
  assert.deepEqual(there, [], 'page names that exist in the bare context');
});
// The placeholder's own step: delete it with the counter.
When('the counter counts {int} times there', function (n) { this.part.run(`for (let i = 0; i < ${n}; i++) countOne()`); });
Then('its status reads {string}', function (s) { assert.equal(this.part.run('status()'), s); });
