'use strict';
// The made-up app's tests, for the coverage stories (tests/stories/coverage.feature). Each loads
// some of the app the way tests/harness.js loads the real one, and plays a little of it:
//   node play.js stow [root]    loads the hold only, stows a sealed crate, and weighs it
//   node play.js steer [root]   loads the whole app and steers the bridge
//   node play.js idle [root]    loads the bridge and plays nothing
// root is the folder of the app's index.html (this folder, or a copy of it).
const fs = require('fs'), path = require('path'), vm = require('vm');
const [what, root = __dirname] = process.argv.slice(2);
const wanted = { stow: f => f.startsWith('js/hold/'), steer: () => true, idle: f => f.startsWith('js/bridge/') }[what];
if (!wanted) { console.error('play.js: stow, steer, or idle'); process.exit(2); }
const scripts = [...fs.readFileSync(path.join(root, 'index.html'), 'utf8').matchAll(/<script src="([^":]+)"><\/script>/g)].map(m => m[1]);
const ctx = vm.createContext({});
// kept until the process ends, as the harness keeps its scripts, so their record is written
const loaded = scripts.filter(wanted).map(f => new vm.Script(fs.readFileSync(path.join(root, f), 'utf8'), { filename: f }));
for (const s of loaded) s.runInContext(ctx);
if (what === 'stow') vm.runInContext('stow({ tons: 4, sealed: true }); weigh(HOLD[0])', ctx);
if (what === 'steer') vm.runInContext('steer(90)', ctx);
