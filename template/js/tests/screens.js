'use strict';
// Approved baselines for the screens, so a run says which pictures changed and nobody has to
// look at the ones that didn't.
//
// Each screen's photograph (tests/out/<name>.png; a second browser's in tests/out/<browser>/) is compared with its approved baseline,
// <baselines>/<browser>/<name>.png, using pixelmatch:
//   same     no more than TOLERANCE pixels differ: nothing to look at
//   changed  the screen fails; tests/out/diffs/<name>.png shows only the area that changed,
//            the baseline beside (or above) the new picture, with the differing pixels in red
//   new      no baseline yet: reported, not failed; look once, then accept it
// Baselines live outside the repository (they are large, and each browser draws its own), by
// default in __project__-baselines/ beside the work tree, so every worktree beside the main checkout
// shares them. BASELINES=<dir> puts them elsewhere; ./docker-test.sh mounts that folder.
//
// From the command line (run-tests.sh uses these):
//   node tests/screens.js accept market,map   make these photographs the baselines ("all": every one)
//   node tests/screens.js sheet               print the contact sheet of the last run, changed screens first
const fs = require('fs'), path = require('path');
const { PNG } = require('pngjs');

const ROOT = path.join(__dirname, '..');
const TOLERANCE = 20; // differing pixels a screen may have and still match (anti-aliasing noise)
const THRESHOLD = 0.1; // pixelmatch's colour threshold, its default
const PAD = 24; // pixels of context around the changed area in a diff picture

const dirs = (o = {}) => {
  const out = o.out || process.env.SHOTS_OUT || path.join(ROOT, 'tests', 'out');
  const baselines = o.baselines || process.env.BASELINES || path.join(ROOT, '..', '__project__-baselines');
  // how messages name the out folder: tests/out, or tests/out/chromium for a second browser
  const label = o.label || process.env.SHOTS_LABEL || 'tests/out';
  return { out, baselines, label, diffs: path.join(out, 'diffs') };
};
// The name a browser's baselines are kept under. A Chrome that is not Playwright's own
// (CHROMIUM_PATH) draws a little differently, so it keeps its own, apart from the image's Chromium.
const baselineBrowser = (kind, env = process.env) => kind === 'chromium' && env.CHROMIUM_PATH ? 'chromium-host' : kind;
const baselineFile = (name, browser, o) => path.join(dirs(o).baselines, browser, `${name}.png`);
let pixelmatch = null; // an ES module; loaded on first use
// import() ignores NODE_PATH (where the Docker image keeps the packages), so find the file the
// way require() does and import it by path
const loadPixelmatch = async () => pixelmatch ||
  (pixelmatch = (await import(require('url').pathToFileURL(require.resolve('pixelmatch')).href)).default);

// Copies a w x h area at (x, y) of picture src into picture dst at (dx, dy).
function blit(src, x, y, w, h, dst, dx, dy) {
  for (let j = 0; j < h; j++) src.data.copy(dst.data, ((dy + j) * dst.width + dx) * 4, ((y + j) * src.width + x) * 4, ((y + j) * src.width + x + w) * 4);
}

// Compares a photograph (a PNG buffer) of screen `name`, taken in `browser`, with its baseline.
// Writes the diff picture when it changed. Returns { status: 'same' | 'changed' | 'new',
// pixels, share, box: {x, y, w, h} of the change, diff: path, message } (message: why it failed
// or what to do, or null).
async function compare(name, png, browser, o) {
  const d = dirs(o), file = baselineFile(name, browser, o), diffFile = path.join(d.diffs, `${name}.png`);
  fs.rmSync(diffFile, { force: true });
  if (!fs.existsSync(file)) return { status: 'new', message: `new screen: no ${browser} baseline yet; look at ${d.label}/${name}.png once, then accept it with --accept ${name}` };
  const a = PNG.sync.read(fs.readFileSync(file)), b = PNG.sync.read(png), w = b.width, h = b.height;
  let pixels, box;
  const mask = new PNG({ width: w, height: h });
  if (a.width !== w || a.height !== h) { pixels = w * h; box = { x: 0, y: 0, w, h }; mask.data.fill(0); }
  else {
    pixels = (await loadPixelmatch())(a.data, b.data, mask.data, w, h, { threshold: THRESHOLD, diffMask: true });
    if (pixels <= TOLERANCE) return { status: 'same', pixels, share: pixels / (w * h), message: null };
    let x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (mask.data[(y * w + x) * 4 + 3]) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    x0 = Math.max(0, x0 - PAD); y0 = Math.max(0, y0 - PAD); x1 = Math.min(w - 1, x1 + PAD); y1 = Math.min(h - 1, y1 + PAD);
    box = { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 };
  }
  // The diff picture: the changed area of the baseline, then of the new picture with the
  // differing pixels painted red, side by side for a tall area, one above the other for a wide one.
  const before = a.width === w && a.height === h ? a : new PNG({ width: w, height: h });
  const side = box.h >= box.w, gap = 6;
  const out = new PNG({ width: side ? box.w * 2 + gap : box.w, height: side ? box.h : box.h * 2 + gap });
  out.data.fill(255);
  const ax = 0, ay = 0, bx = side ? box.w + gap : 0, by = side ? 0 : box.h + gap;
  blit(before, box.x, box.y, box.w, box.h, out, ax, ay);
  blit(b, box.x, box.y, box.w, box.h, out, bx, by);
  for (let j = 0; j < box.h; j++) for (let i = 0; i < box.w; i++) {
    const m = ((box.y + j) * w + box.x + i) * 4;
    if (mask.data[m + 3]) { const k = ((by + j) * out.width + bx + i) * 4; out.data[k] = 255; out.data[k + 1] = 0; out.data[k + 2] = 0; out.data[k + 3] = 255; }
  }
  fs.mkdirSync(d.diffs, { recursive: true });
  fs.writeFileSync(diffFile, PNG.sync.write(out));
  const share = pixels / (w * h), pct = share < 0.001 ? '<0.1' : (share * 100).toFixed(1);
  return {
    status: 'changed', pixels, share, box, diff: diffFile,
    message: `changed from its ${browser} baseline: ${pct}% of its pixels (${pixels}), in a ${box.w}x${box.h} area at ${box.x},${box.y}; ` +
      `see ${d.label}/diffs/${name}.png (baseline ${side ? 'left' : 'above'}, now ${side ? 'right' : 'below'}, changes in red). If the change is meant, accept it with --accept ${name}`
  };
}

// Makes the last run's photographs of these screens (an array, or 'all') their baselines.
// Returns the names accepted. A screen the last run did not photograph is an error.
function accept(names, o) {
  const d = dirs(o);
  const shot = n => { const f = path.join(d.out, `${n}.json`); return fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : null; };
  if (names === 'all') names = fs.readdirSync(d.out).filter(f => f.endsWith('.json') && shot(f.slice(0, -5))?.browser).map(f => f.slice(0, -5));
  const done = [];
  for (const n of names) {
    const r = shot(n), png = path.join(d.out, `${n}.png`);
    if (!r || !r.browser || !fs.existsSync(png)) throw new Error(`no photograph of the "${n}" screen in ${d.out}: run the screens first`);
    fs.mkdirSync(path.join(d.baselines, r.browser), { recursive: true });
    fs.copyFileSync(png, baselineFile(n, r.browser, o));
    r.baseline = 'same'; delete r.change; r.problems = (r.problems || []).filter(p => !/baseline/.test(p)); r.ok = r.problems.length === 0;
    fs.writeFileSync(path.join(d.out, `${n}.json`), JSON.stringify(r, null, 1) + '\n');
    fs.rmSync(path.join(d.diffs, `${n}.png`), { force: true });
    done.push(n);
  }
  return done;
}

// The contact sheet of the last run, as HTML: changed screens first, then failed, then new, then
// the rest, each group in the order of the feature file.
function sheet(o = {}) {
  const d = dirs(o), feature = o.feature || path.join(ROOT, 'tests', 'stories', 'screens.feature');
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const names = [...fs.readFileSync(feature, 'utf8').matchAll(/^ +@([a-z0-9-]+)/gm)].map(m => m[1]);
  const shots = names.filter(n => fs.existsSync(path.join(d.out, n + '.json'))).map(n => ({ n, r: JSON.parse(fs.readFileSync(path.join(d.out, n + '.json'), 'utf8')) }));
  const rank = r => r.baseline === 'changed' ? 0 : !r.ok ? 1 : r.baseline === 'new' ? 2 : 3;
  shots.sort((a, b) => rank(a.r) - rank(b.r));
  const cls = ['changed', 'bad', 'new', 'ok'], word = ['CHANGED', 'FAILED', 'NEW', ''];
  const figs = shots.map(({ n, r }) => {
    const k = rank(r), img = k === 0 ? `diffs/${n}.png` : `${n}.png`;
    return `<figure class=${cls[k]}><a href="${n}.png"><img src="${img}" loading=lazy></a><figcaption>${word[k] ? `<i>${word[k]}</i> ` : ''}<b>${n}</b> ${esc(r.scenario)} (${r.width}×${r.height}${r.browser ? ', ' + r.browser : ''})${(r.problems || []).map(p => `<br>${esc(p)}`).join('')}</figcaption></figure>`;
  });
  const count = k => shots.filter(s => rank(s.r) === k).length;
  return `<!DOCTYPE html><meta charset=utf-8><title>__PROJECT__ screens</title>
<style>body{background:#111318;color:#dde;font:15px system-ui;margin:20px}figure{display:inline-block;margin:8px;width:460px;vertical-align:top}
img{width:100%;border:3px solid #2a3;border-radius:6px}.bad img{border-color:#e33}.bad figcaption{color:#f88}.changed img{border-color:#e9a12b}.changed figcaption{color:#fc8}
.new img{border-color:#58f}figcaption{font-size:13px}i{font-style:normal;font-weight:800}</style>
<h1>__PROJECT__ screens</h1><p>${new Date().toString()}. ${count(0)} changed, ${count(1)} failed, ${count(2)} new, ${count(3)} unchanged.
Orange: changed from its baseline (the picture shows the changed area, baseline first). Red: failed. Blue: no baseline yet. Green: as approved.
Click a picture to open the whole screen.</p>
${figs.join('\n')}`;
}

module.exports = { compare, accept, sheet, baselineFile, baselineBrowser, loadPixelmatch, TOLERANCE };

if (require.main === module) {
  const [cmd, arg] = process.argv.slice(2);
  if (cmd === 'sheet') process.stdout.write(sheet() + '\n');
  else if (cmd === 'accept' && arg) {
    try { const done = accept(arg === 'all' ? 'all' : arg.split(',')); const kinds = [...new Set(done.map(n => JSON.parse(fs.readFileSync(path.join(dirs().out, `${n}.json`), 'utf8')).browser))];
      console.log(`accepted ${done.length} ${kinds.length ? kinds.join('/') + ' ' : ''}baseline(s): ${done.join(', ') || 'none'} (in ${dirs().baselines})`); }
    catch (e) { console.error(e.message); process.exit(1); }
  } else { console.error('usage: node tests/screens.js accept <name,name|all> | sheet'); process.exit(2); }
}
