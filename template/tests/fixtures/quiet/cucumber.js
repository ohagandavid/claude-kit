'use strict';
// A tiny suite for the quiet-output stories (tests/stories/quiet-output.feature): run on its own
// with `cucumber-js -c tests/fixtures/quiet/cucumber.js`, never as part of the real stories.
module.exports = {
  default: {
    paths: ['tests/fixtures/quiet/*.feature'],
    require: ['tests/fixtures/quiet/steps.js'],
    format: ['./tests/stories/formatter.js'],
    strict: true
  }
};
