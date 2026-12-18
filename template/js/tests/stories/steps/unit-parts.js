'use strict';
// One part at a time: a unit test of the rules loads only its own part of the app
// (harness.part), and only the unit tests of the GUI and of the harness load the whole page.
// The first scenario asks the harness for a part and looks at what came; the others read the
// unit tests without running them (layout.loads). They name no file of this app's tests.
const { When, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');
const fs = require('fs'), path = require('path');
const harness = require('../../harness'), layout = require('../../layout');
const { ROOT, SCRIPTS, FOLDERS } = harness;
const UNIT = 'tests/unit';
const unitTests = () => fs.readdirSync(path.join(ROOT, UNIT)).filter(f => f.endsWith('.test.js')).sort();
const none = (list, what) => assert.equal(list.length, 0, `${what}:\n  ${list.slice(0, 12).join('\n  ')}${list.length > 12 ? `\n  and ${list.length - 12} more` : ''}`);
// A file of unit tests may load the whole page when it is named for the GUI or the harness.
const ofThePage = f => f.startsWith('gui-') || f === 'harness.test.js';
// The folder and every folder its row may build on, and theirs.
function builtOn(name) {
  const rows = layout.map(), needs = new Set();
  const add = d => { if (needs.has(d)) return; needs.add(d); for (const m of (rows.find(r => r.folder === d) || { may: [] }).may) add(m); };
  add(`js/${name}`);
  return FOLDERS.map(d => `js/${d}`).filter(d => needs.has(d));
}

// ---------- a part, by name ----------
When('a test asks the harness for the part {string}', function (name) { this.partName = name; this.part = harness.part(name); });
Then("it is given that folder and the folders its row in the map may build on, in the page's order", function () {
  const want = this.given = builtOn(this.partName);
  assert.ok(want.includes(`js/${this.partName}`));
  assert.deepEqual(this.part.scripts, SCRIPTS.filter(f => want.includes(layout.folderOf(f))), "every script of those folders, in the page's order");
});
Then(/^nothing of the other folders or js\/main\.js, and no page$/, function () {
  const rest = layout.read ? SCRIPTS.filter(f => !this.given.includes(layout.folderOf(f))) : [];
  assert.ok(rest.length > 0, 'the part is the whole app: is this step still looking?');
  // every name the scripts left out declare for the app, and the page's own, is unknown here
  const has = new Set(this.part.scripts.flatMap(f => layout.read(f).declares));
  const theirs = [...new Set(rest.flatMap(f => layout.read(f).declares))].filter(n => !has.has(n));
  assert.ok(theirs.length > 0, 'the scripts left out declare no name: is this step still looking?');
  const names = theirs.concat('document', 'window', 'localStorage', 'navigator', 'requestAnimationFrame', 'setTimeout');
  const kinds = this.part.run(`[${names.map(n => `typeof ${n}`).join(', ')}]`);
  none(names.filter((n, i) => kinds[i] !== 'undefined'), 'Names from the folders left out, or from the page, that exist here');
});
Then('a part the app does not have is refused, with the names of the parts it has', function () {
  assert.throws(() => harness.part('no-such-part'), e => e.message.includes('no part "no-such-part"') && FOLDERS.every(d => e.message.includes(d)));
});
Then('a part that touches the page is refused: the whole page is loaded for those', function () {
  const paged = layout.map().filter(r => r.page).map(r => r.folder.slice(3));
  assert.ok(paged.length > 0, 'the map marks no folder as touching the page');
  for (const d of paged) assert.throws(() => harness.part(d), /needs the page.*load\(\)/s);
});

// ---------- which unit tests load what ----------
const WHY = "A unit test of the rules loads its part, as part('app') (tests/README.md, \"Adding a unit test\"); only a test of the GUI itself loads the page, in a file named gui-<subject>.test.js";
Then(/^a file of unit tests loads the whole page only when its name begins with "gui-", or it is harness\.test\.js$/, function () {
  const files = unitTests(), loads = Object.fromEntries(files.map(f => [f, layout.loads(`${UNIT}/${f}`)]));
  none(files.filter(f => loads[f].page && !ofThePage(f)).map(f => `${UNIT}/${f} loads the whole page. ${WHY}`), 'Unit tests that load the whole page without being named for the GUI');
  assert.ok(files.some(f => loads[f].page) && files.some(f => loads[f].parts.length && !loads[f].page), 'some unit tests load the page and some a part: is this step still looking?');
});
Then("every other file of unit tests names its part outright, as part\\('app')", function () {
  const wrong = [];
  for (const f of unitTests().filter(f => !ofThePage(f))) {
    const L = layout.loads(`${UNIT}/${f}`);
    if (L.unnamed.length || L.bare.length) wrong.push(`${UNIT}/${f} does not name its part outright, as part('app') (line ${L.unnamed[0] || '?'})`);
    for (const p of L.parts) if (!FOLDERS.includes(p)) wrong.push(`${UNIT}/${f} asks for the part "${p}", which the app does not have`);
  }
  none(wrong, 'Unit tests that do not name their part');
});
Then('a file named for the GUI does load the page', function () {
  none(unitTests().filter(f => f.startsWith('gui-') && !layout.loads(`${UNIT}/${f}`).page).map(f => `${UNIT}/${f} is named for the GUI but never loads the page`), 'Unit tests misnamed for the GUI');
});

// ---------- written down ----------
Then(/^tests\/README\.md says a unit test loads the part it is about, and the whole page only to test the GUI$/, function () {
  const t = fs.readFileSync(path.join(ROOT, 'tests/README.md'), 'utf8'), at = t.indexOf('## Adding a unit test');
  assert.ok(at >= 0, 'tests/README.md has no "Adding a unit test" section');
  const how = t.slice(at).split(/\n## /)[0];
  assert.match(how, /part\('\w+'\)/, 'it does not show how to load a part');
  assert.match(how, /only the part of the app it is about/i, 'it does not say a unit test loads only its part');
  assert.match(how, /whole page/, 'it does not say when the whole page is loaded');
  assert.match(how, /gui-<subject>\.test\.js/, 'it does not say how a test of the GUI is named');
  assert.match(how, /one-part-at-a-time\.feature/, 'it does not name the story that holds the rule');
});
