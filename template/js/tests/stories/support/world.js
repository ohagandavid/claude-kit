'use strict';
// The world each story runs in: a fresh app page per scenario, in one of two engines.
//   jsdom    (default) the app in Node with a standard DOM; fast, used for every story.
//   browser  the app in Playwright's headless Firefox or Chromium (worldParameters.engine);
//            used for the screens, which it photographs into tests/out/<name>.png with a
//            <name>.json verdict beside it, and compares with the screen's approved baseline
//            (tests/screens.js); each browser keeps its own baselines.
// Steps reach into the page with this.play(fn, ...args): fn's source runs inside the app
// (so it cannot use variables from the step), args and the result travel as JSON.
const { setWorldConstructor, World, Before, After, AfterAll, setDefaultTimeout, Status } = require('@cucumber/cucumber');
const fs = require('fs'), path = require('path');
const harness = require('../../harness');
const screens = require('../../screens');

const STORY_JS = 'tests/stories/page/story.js';
const OUT = process.env.SHOTS_OUT || path.join(harness.ROOT, 'tests', 'out'); // run-tests.sh: tests/out/<browser> for a second browser
const LABEL = process.env.SHOTS_LABEL || 'tests/out';
const SEED = () => +process.env.TEST_SEED || 1;
setDefaultTimeout(60 * 1000);

class JsdomEngine {
  get name() { return 'jsdom'; }
  async open({ width, height }) { this.g = harness.load({ seed: SEED(), width, height, scripts: [STORY_JS] }); this.errors = this.g.errors; this.slips = this.g.slips; }
  async play(fn, args) { return this.g.play(fn, ...args); }
  async resize(width, height) {
    this.g.play((w, h) => { innerWidth = w; innerHeight = h; dispatchEvent(new Event('resize')); }, width, height);
  }
  async screenshot() { return null; }
  async close() { if (this.g) this.g.close(); }
}

let browser = null; // one browser per worker process, a fresh context per scenario
class BrowserEngine {
  constructor(kind) { this.kind = kind; }
  get name() { return 'browser'; }
  // names the baselines' folder: a Chrome that is not Playwright's own (CHROMIUM_PATH) draws a
  // little differently, so it keeps its own baselines, apart from the Docker image's Chromium
  get browser() { return screens.baselineBrowser(this.kind); }
  async open({ width, height }) {
    this.errors = []; this.slips = []; // a real browser draws for real; its own errors stand in for slips
    if (!browser) {
      const pw = require('playwright');
      // CHROMIUM_PATH points at a Chrome that is already installed (e.g. in a cloud session)
      browser = this.kind === 'chromium' && process.env.CHROMIUM_PATH
        ? await pw.chromium.launch({ executablePath: process.env.CHROMIUM_PATH })
        : await pw[this.kind].launch();
    }
    this.context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 1 });
    // serve the app from the work tree; nothing else is reachable
    await this.context.route('**/*', route => {
      const url = new URL(route.request().url());
      const file = path.join(harness.ROOT, decodeURIComponent(url.pathname));
      if (url.hostname !== harness.HOST) return route.abort();
      if (!file.startsWith(harness.ROOT + path.sep) || !fs.existsSync(file)) return route.fulfill({ status: 404, body: 'not found' });
      return route.fulfill({ path: file });
    });
    const page = this.page = await this.context.newPage();
    page.on('console', m => { if (m.type() === 'error') this.errors.push(m.text()); });
    page.on('pageerror', e => this.errors.push(String(e && e.stack || e)));
    await page.addInitScript({ content: harness.prelude(SEED()) });
    await page.goto(`http://${harness.HOST}/index.html`);
    // Load every font face now. The canvas does not wait for a face it has not used yet: a frame
    // drawn before a web font arrives shows its text in the fallback face, so the same screen
    // would come out slightly different from run to run.
    await page.evaluate(() => Promise.all([...document.fonts].map(f => f.load())));
    await page.addScriptTag({ path: path.join(harness.ROOT, STORY_JS) });
  }
  async play(fn, args) {
    return this.page.evaluate(async ([src, args]) => {
      const r = await (0, eval)(`(${src})`)(...args);
      return r === undefined ? undefined : JSON.parse(JSON.stringify(r));
    }, [String(fn), args]);
  }
  async resize(width, height) { await this.page.setViewportSize({ width, height }); }
  async screenshot(file) { return this.page.screenshot(file ? { path: file } : {}); }
  // Says why a picture looks blank (too few colours, or too little contrast), or null.
  async blank(png) {
    return this.page.evaluate(async b64 => {
      const img = await createImageBitmap(new Blob([Uint8Array.from(atob(b64), ch => ch.charCodeAt(0))], { type: 'image/png' }));
      const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
      const g = c.getContext('2d'); g.drawImage(img, 0, 0);
      const d = g.getImageData(0, 0, c.width, c.height).data, colours = new Set(), lum = [];
      for (let y = 0; y < c.height; y += 12) for (let x = 0; x < c.width; x += 12) {
        const i = (y * c.width + x) * 4; colours.add((d[i] << 16) | (d[i + 1] << 8) | d[i + 2]); lum.push((d[i] + d[i + 1] + d[i + 2]) / 3);
      }
      const mean = lum.reduce((a, b) => a + b, 0) / lum.length, v = lum.reduce((a, b) => a + (b - mean) ** 2, 0) / lum.length;
      return colours.size < 8 || v < 4 ? `looks blank (${colours.size} colours, variance ${v.toFixed(1)})` : null;
    }, png.toString('base64'));
  }
  async close() { if (this.context) await this.context.close(); }
}
AfterAll(async () => { if (browser) await browser.close(); });

class StoryWorld extends World {
  constructor(options) {
    super(options);
    const kind = this.parameters.engine;
    this.engine = kind === 'firefox' || kind === 'chromium' ? new BrowserEngine(kind) : new JsdomEngine();
    this.window = { width: 1400, height: 850 };
    this.cast = null; // the main character, once a step names them
    this.looks = []; // what the screen should show, for tests/vision.js
  }
  play(fn, ...args) { return this.engine.play(fn, args); }
}
setWorldConstructor(StoryWorld);

// Screen scenarios are tagged @screen plus one tag naming the picture, e.g. @home.
const shotName = tags => tags.includes('@screen') ? (tags.find(t => t !== '@screen' && t !== '@wip') || '').slice(1) : null;

Before(async function ({ pickle }) {
  this.shot = shotName(pickle.tags.map(t => t.name));
  // "Given a 420 by 860 pixel window" may change the size later; most screens use the default
  await this.engine.open(this.window);
});

After(async function ({ pickle, result }) {
  const e = this.engine;
  let blank = null, change = null;
  try {
    const failed = result.status !== Status.PASSED || e.errors.length > 0 || e.slips.length > 0;
    if (this.shot && e.name === 'browser') {
      fs.mkdirSync(OUT, { recursive: true });
      const png = await e.screenshot(path.join(OUT, `${this.shot}.png`));
      blank = await e.blank(png);
      change = await screens.compare(this.shot, png, e.browser);
      const problems = [...(result.message ? [result.message.split('\n')[0]] : []), ...(blank ? [blank] : []), ...(change.message ? [change.message] : []), ...e.errors.slice(0, 5)];
      fs.writeFileSync(path.join(OUT, `${this.shot}.json`), JSON.stringify({
        name: this.shot, scenario: pickle.name, ok: !failed && !blank && change.status !== 'changed', ...this.window, browser: e.browser,
        baseline: change.status, ...(change.status === 'changed' ? { change: { pixels: change.pixels, share: change.share, box: change.box } } : {}), problems,
        ...(this.looks.length ? { looks: this.looks } : {})
      }, null, 1) + '\n');
    } else if (failed && e.name === 'browser') this.attach(await e.screenshot(), 'image/png');
  } finally { await e.close(); }
  if (e.slips.length) throw new Error(`The canvas was asked to draw ${e.slips.length} slip(s):\n  ${e.slips.slice(0, 5).join('\n  ')}`);
  if (e.errors.length) throw new Error(`The app logged ${e.errors.length} error(s):\n  ${e.errors.slice(0, 5).join('\n  ')}`);
  if (blank) throw new Error(`${LABEL}/${this.shot}.png ${blank}`);
  if (change && change.status === 'changed') throw new Error(`The ${this.shot} screen ${change.message}`);
  if (change && change.status === 'new') this.log(change.message);
});

module.exports = { OUT };
