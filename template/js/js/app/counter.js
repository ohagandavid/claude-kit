'use strict';
// Placeholder app from the starter kit: the counter's rules. What is counted, how the count
// reads, and where the beads on the canvas are, with no page in sight, so a test can load
// this folder alone (see js/README.md). Replace it with the real app's rules.
// State lives in a global (APP) so stories and unit tests can read it directly.
var APP = { count: 0, t: 0 };

function plural(n, word) { return `${n} ${word}${n === 1 ? '' : 's'}`; }

function countOne() { APP.count += 1; }

// The line under the heading once something is counted.
function status() { return `Counted ${plural(APP.count, 'time')}.`; }

// The beads to draw at time APP.t: one more for each count, twelve to a row, each bobbing.
function beads() {
  const out = [];
  for (let i = 0; i <= APP.count % 12; i++) {
    out.push({ x: 40 + i * 36, y: 80 + Math.sin(APP.t * 2 + i) * 40, hue: (i * 30 + APP.t * 40) % 360 });
  }
  return out;
}
