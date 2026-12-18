'use strict';
// Loads the real app into jsdom (a standard DOM for Node) so its logic and UI can be tested
// without a browser: index.html is parsed for real, its scripts run in order, and clicks and
// key presses reach the app's own event handlers.
//
// jsdom leaves out two things an interactive app needs, and they are stubbed here, nothing else:
//   - canvas drawing: getContext('2d') returns an object that accepts any call and notes slips;
//   - the clock: see prelude() below, which the browser engine uses too.
// The stories (tests/stories) and the unit tests (tests/unit) both load the app through here:
// the stories and the unit tests of the GUI as a page with load(), the unit tests of the rules
// a part at a time with part().
const fs = require('fs'), path = require('path'), vm = require('vm');
const { JSDOM, VirtualConsole } = require('jsdom');

const ROOT = path.join(__dirname, '..');
const HOST = 'app.test'; // the made-up origin the page is served from, in both engines
const INDEX = fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8');
// The local scripts index.html loads, in its order; a missing file fails here, loudly.
const SCRIPTS = [...INDEX.matchAll(/<script src="([^":]+)"><\/script>/g)].map(m => m[1]);
const compiled = new Map();
const compile = file => {
  if (!compiled.has(file)) compiled.set(file, new vm.Script(fs.readFileSync(path.join(ROOT, file), 'utf8'), { filename: file }));
  return compiled.get(file);
};

// Seeded Math.random (mulberry32). Runs inside the page, so it must stay self-contained.
function seedRandom(seed) {
  let a = seed >>> 0;
  Math.random = () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
}
// The page's clock. Date.now() is fixed; requestAnimationFrame only queues, so nothing moves
// until a test calls window.__frames(n, ms), which runs the app's real loop n times, ms apart;
// performance.now() reads that same clock. Runs inside the page: self-contained.
function installClock(dateNow) {
  Date.now = () => dateNow;
  let now = 0, queue = [];
  window.requestAnimationFrame = cb => { queue.push(cb); return queue.length; };
  window.cancelAnimationFrame = () => { };
  Object.defineProperty(performance, 'now', { value: () => now, configurable: true });
  window.__frames = (n = 1, ms = 1000 / 60) => {
    for (let i = 0; i < n; i++) { now += ms; const due = queue; queue = []; for (const cb of due) cb(now); }
    return now;
  };
}
const EPOCH = 1700000000000; // Date.now() is EPOCH + seed, in both engines
// Script that sets up the page before the app's own scripts, the same in jsdom and the browser.
const prelude = seed => `(${seedRandom})(${seed}); (${installClock})(${EPOCH + seed});`;

// Canvas 2D context stub: accepts any call or property and never throws, but notes drawing
// slips in `slips` (when given): a number that is NaN or Infinity, a circle or gradient with a
// negative radius (a real browser throws on those), and text reading "undefined", "NaN" and the
// like. Each slip is noted once per page, as "method: what", e.g. 'arc: argument 3 is NaN'.
// So every story checks what the app draws, not only the screens that are photographed.
const SLIP = /\bundefined\b|\bNaN\b|\[object Object\]|\bnull\b|Infinity/;
const RADII = { arc: [2], ellipse: [2, 3], arcTo: [4], createRadialGradient: [2, 5] };
function canvasSlips(name, args) {
  const out = [], num = n => typeof n === 'number';
  args.forEach((a, i) => { if (num(a) && !Number.isFinite(a)) out.push(`argument ${i} is ${a}`); });
  for (const i of RADII[name] || []) if (num(args[i]) && args[i] < 0) out.push(`radius ${+args[i].toFixed(2)} is negative`);
  if ((name === 'fillText' || name === 'strokeText') && SLIP.test(String(args[0]))) out.push(`text "${String(args[0]).slice(0, 80)}"`);
  if (name === 'addColorStop' && SLIP.test(String(args[1]))) out.push(`colour "${String(args[1]).slice(0, 60)}"`);
  return out;
}
function anyFn(slips, name) {
  const note = why => { if (slips && !slips.includes(why)) slips.push(why); };
  return new Proxy(function () { }, {
    get: (t, k) => k === 'measureText' ? () => ({ width: 50 }) : k === Symbol.toPrimitive ? () => 0 : anyFn(slips, String(k)),
    apply: (t, self, args) => { if (slips) for (const w of canvasSlips(name, args)) note(`${name}: ${w}`); return anyFn(slips); },
    set: (t, k, v) => {
      if ((typeof v === 'number' && !Number.isFinite(v)) || (typeof v === 'string' && SLIP.test(v))) note(`${String(k)} set to ${String(v).slice(0, 60)}`);
      return true;
    }
  });
}

// Values crossing from the app's realm come back as plain JSON data.
const plain = v => v === undefined || typeof v === 'function' ? v : JSON.parse(JSON.stringify(v));
// Errors from the app's realm, rethrown as ordinary Node errors with the app's stack.
const rethrow = e => { const err = new Error(e && e.message || String(e)); if (e && e.stack) err.stack = e.stack; throw err; };

// Returns a fresh app. opts.seed seeds the randomness (default TEST_SEED or 1); opts.scripts
// adds scripts to run after the app's own (paths relative to the repo root); opts.width and
// opts.height size the window (default 1400 x 850).
//   run(code)          evaluates a string of code in the app, returns plain data
//   play(fn, ...args)  runs a function in the app (its source, so no closures), returns plain data
//   frames(n, ms)      runs the app's animation loop n times, ms apart (default 1/60 s)
//   window, document, els (elements by id), store (localStorage as an object), errors, close()
//   slips: drawing slips the canvas noticed so far (see anyFn); empty when all is well
function load(opts = {}) {
  const seed = opts.seed != null ? opts.seed : (+process.env.TEST_SEED || 1);
  const errors = [], slips = [];
  const virtualConsole = new VirtualConsole();
  virtualConsole.on('error', (...a) => { errors.push(a.map(String).join(' ')); console.error(...a); });
  virtualConsole.on('warn', (...a) => console.warn(...a));
  virtualConsole.on('log', (...a) => console.log(...a));
  virtualConsole.on('jsdomError', e => { errors.push(String(e && e.message || e)); console.error('jsdom:', e && e.message || e); });
  const dom = new JSDOM(INDEX, {
    url: `https://${HOST}/index.html`, runScripts: 'outside-only', virtualConsole,
    beforeParse(w) {
      w.HTMLCanvasElement.prototype.getContext = () => anyFn(slips);
      w.setTimeout = () => 0; w.clearTimeout = () => { }; w.setInterval = () => 0; w.clearInterval = () => { };
      for (const [k, v] of [['innerWidth', opts.width || 1400], ['innerHeight', opts.height || 850], ['devicePixelRatio', 1]]) Object.defineProperty(w, k, { value: v, configurable: true, writable: true });
    }
  });
  const window = dom.window, document = window.document, ctx = dom.getInternalVMContext();
  vm.runInContext(prelude(seed), ctx, { filename: 'prelude' });
  for (const f of SCRIPTS.concat(opts.scripts || [])) compile(f).runInContext(ctx);
  const ls = window.localStorage, parseInApp = vm.runInContext('JSON.parse', ctx);
  const keys = () => Array.from({ length: ls.length }, (_, i) => ls.key(i));
  return {
    window, document, ctx: window, seed, errors, slips,
    els: new Proxy({}, { get: (_, id) => typeof id === 'string' ? document.getElementById(id) : undefined }),
    store: new Proxy({}, {
      get: (_, k) => typeof k === 'string' ? ls.getItem(k) ?? undefined : undefined,
      set: (_, k, v) => { ls.setItem(k, String(v)); return true; },
      deleteProperty: (_, k) => { ls.removeItem(k); return true; },
      has: (_, k) => ls.getItem(k) !== null,
      ownKeys: () => keys(),
      getOwnPropertyDescriptor: (_, k) => ls.getItem(k) === null ? undefined : { value: ls.getItem(k), enumerable: true, configurable: true, writable: true }
    }),
    run(code) { try { return plain(vm.runInContext(code, ctx, { filename: 'test-snippet' })); } catch (e) { rethrow(e); } },
    play(fn, ...args) {
      let r;
      try { r = vm.runInContext(`(${fn})`, ctx, { filename: 'story-step' })(...parseInApp(JSON.stringify(args))); }
      catch (e) { rethrow(e); }
      return r && typeof r.then === 'function' ? Promise.resolve(r).then(plain, rethrow) : plain(r);
    },
    frames: (n = 1, ms) => window.__frames(n, ms),
    close: () => window.close()
  };
}

// Loads only some of the app's folders (js/<folder>/, in the page's order) into a bare JavaScript
// context: no window, no document, no canvas, no storage, no frames. A part of the app that runs
// here stands on its own (js/README.md has the plan). opts.seed seeds Math.random and fixes
// Date.now() as load() does, so a run plays out the same way every time.
//   scripts                        the scripts that were loaded
//   run(code), play(fn, ...args)   as load()
function bare(folders, opts = {}) {
  const seed = opts.seed != null ? opts.seed : (+process.env.TEST_SEED || 1);
  const ctx = vm.createContext({});
  vm.runInContext(`(${seedRandom})(${seed}); Date.now = () => ${EPOCH + seed};`, ctx, { filename: 'prelude' });
  const scripts = SCRIPTS.filter(f => folders.some(d => f.startsWith(`js/${d}/`)));
  for (const f of scripts) compile(f).runInContext(ctx);
  const parseInApp = vm.runInContext('JSON.parse', ctx);
  return {
    scripts,
    run(code) { try { return plain(vm.runInContext(code, ctx, { filename: 'test-snippet' })); } catch (e) { rethrow(e); } },
    play(fn, ...args) {
      try { return plain(vm.runInContext(`(${fn})`, ctx, { filename: 'story-step' })(...parseInApp(JSON.stringify(args)))); }
      catch (e) { rethrow(e); }
    }
  };
}
// The app's folders, in the order the page loads them.
const FOLDERS = [...new Set(SCRIPTS.map(f => f.split('/').slice(0, 2).join('/')).filter(f => !f.endsWith('.js')))].map(f => f.slice(3));

// One part of the app, by name: its folder and the folders its row in js/README.md may build on
// (and theirs), in the page's order, in a bare context as bare() makes it. part('app') is the
// rules with no page. A unit test of the rules loads its part this way (tests/unit;
// tests/README.md). A folder the map marks as touching the page is refused: load() runs those.
function part(name, opts) {
  if (!FOLDERS.includes(name)) throw new Error(`The app has no part "${name}". Its parts are ${FOLDERS.join(', ')}.`);
  const rows = require('./layout').map(), row = d => rows.find(r => r.folder === `js/${d}`);
  const needs = new Set();
  const add = d => { if (needs.has(d)) return; needs.add(d); for (const m of (row(d) || { may: [] }).may) add(m.slice(3)); };
  add(name);
  const paged = [...needs].filter(d => (row(d) || {}).page);
  if (paged.length) throw new Error(`The part "${name}" needs the page (js/${paged[0]} touches it). Load the whole page with load().`);
  return bare(FOLDERS.filter(d => needs.has(d)), opts);
}

// Flags rendering slips like "undefined", "NaN" or "[object Object]" in visible HTML.
function badText(html) {
  const text = html.replace(/<[^>]*>/g, ' ');
  const m = text.match(/\bundefined\b|\bNaN\b|\[object Object\]|\bnull\b|Infinity/);
  return m ? text.slice(Math.max(0, m.index - 60), m.index + 60).replace(/\s+/g, ' ') : null;
}
module.exports = { load, bare, part, prelude, badText, seedRandom, anyFn, canvasSlips, EPOCH, SCRIPTS, FOLDERS, ROOT, HOST };
