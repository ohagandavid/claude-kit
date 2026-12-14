'use strict';
// Steps every story can use: who it follows, time passing, input, and reading the screen.
const { Given, When, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');

Given('{person} opens/open the app', function (name) {
  if (!this.cast) this.cast = { names: [name, name.split(' ')[0]] };
});
Given('a {int} by {int} pixel window', async function (w, h) {
  this.window = { width: w, height: h };
  await this.engine.resize(w, h);
});
When('{int} second(s) pass(es)', function (s) { return this.play(s => STORY.frames(Math.round(s * 60)), s); });
When('{person} presses/press {key}', function (p, code) { return this.play(code => STORY.press(code), code); });
When('{person} clicks/click {string}', function (p, what) { return this.play(what => STORY.click(what), what); });
When('{person} types/type {string} into {string}', function (p, text, id) { return this.play((t, id) => STORY.type(id, t), text, id); });
Then('the page says {string}', async function (s) {
  const text = await this.play(() => STORY.text());
  assert.ok(text.includes(s), `expected "${s}" in: ${text.slice(0, 300)}`);
});
// What a screen shows, as a small local vision model sees it (tests/vision.js): noted here and
// checked against the screen's photograph after the run, so put it last in a screen story.
// The claim reads after "Does this screenshot show ...?": "a button labelled Count".
Then('the screen shows {string}', function (claim) { this.looks.push(claim); });
Then('the screen reads cleanly', async function () {
  assert.deepEqual(await this.play(() => { STORY.frames(3); return STORY.slips(); }), []);
});
