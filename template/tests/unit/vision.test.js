'use strict';
// The vision check's arithmetic (tests/vision.js); the model itself is tried by the screens.
const test = require('node:test'), assert = require('node:assert/strict');
const { yes, question } = require('../vision');

test('yes() adds up every spelling of "yes" among the top tokens', () => {
  assert.equal(yes([{ token: ' Yes', prob: 0.9 }, { token: ' yes', prob: 0.03 }, { token: ' No', prob: 0.05 }]).toFixed(2), '0.93');
  assert.equal(yes([{ token: ' No', logprob: Math.log(0.6) }, { token: 'Yes', logprob: Math.log(0.4) }]).toFixed(2), '0.40');
  assert.equal(yes([]), 0);
});
test('question() asks about the claim in Moondream\'s prompt format', () => {
  assert.match(question('a red banner'), /^Question: Is there a red banner in this image\?.*\n\nAnswer:$/s);
});
