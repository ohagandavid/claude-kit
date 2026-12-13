'use strict';
// Values for docs/design.md's {{placeholders}}, read from the app itself so the design
// document never drifts from the build. Load the real app through the test harness and
// return plain data; make-design-doc.js merges this object into its own values.
const { load } = require('../tests/harness');
const g = load({ seed: 1 });

module.exports = {
  // an example: the app's own wording for 1 and 3 clicks
  counterExample: g.run('`"${plural(1, "time")}" after one click, "${plural(3, "time")}" after three.`')
};
