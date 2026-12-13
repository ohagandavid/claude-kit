'use strict';
// Steps for the placeholder counter: an example of app-specific steps. Delete with the app.
const { When, Then } = require('@cucumber/cucumber');
const assert = require('node:assert/strict');

When('{person} clicks/click Count {int} time(s)', function (p, n) {
  return this.play(n => { for (let i = 0; i < n; i++) STORY.click('count'); }, n);
});
Then('the count is {int}', async function (n) {
  assert.equal(await this.play(() => APP.count), n);
});
