'use strict';
// Looks: a small local vision model (Moondream 2, served by llama.cpp's llama-server) checks
// what a screen shows, so Claude doesn't have to open the picture. A screen's story says what
// it should show:
//   Then the screen shows "a button labelled Count"
// and after the run the screen's photograph (tests/out/<name>.png, the first browser's) is put
// to the model as "Is there <claim> in this image?". A model this small says "yes" to almost
// anything, so its answer is not read: the claim passes when the model gives "yes" a
// probability of at least LOOKS_MIN (0.9). On the kit's screens true claims score 0.92-0.98
// and false ones 0.46-0.84. Answers are cached by picture and claim in
// <baselines>/looks-cache.json, so an unchanged screen is never asked twice.
//
// It runs where the model server is reachable: ./docker-test.sh runs it on the host after the
// container (which has no network); ./run-tests.sh runs it itself. No server there: the check
// is skipped and says so (Claude then has to look at the screens that changed or are new).
// It needs llama-server (its /completion gives the probabilities; /props its image marker).
//   LOOKS_URL     the server (default http://127.0.0.1:8090)
//   LOOKS_MODEL   the model's name, part of the cache key (default moondream2)
//   LOOKS_MIN     the probability of "yes" a claim needs (default 0.9)
//   LOOKS=off     skip the check
//
//   node tests/vision.js [tests/out]    check every screen with claims; exit 1 if any is denied
// Needs only Node 18+ (fetch), no packages, so the host needs nothing from npm.
const fs = require('fs'), path = require('path'), crypto = require('crypto');

const ROOT = path.join(__dirname, '..');
const URL_ = (process.env.LOOKS_URL || 'http://127.0.0.1:8090').replace(/\/$/, '');
const MODEL = process.env.LOOKS_MODEL || 'moondream2';
const MIN = +(process.env.LOOKS_MIN || 0.9);
const QUIET = process.env.TEST_QUIET === '1' || (process.env.TEST_QUIET === undefined && !process.stdout.isTTY);
const baselines = () => process.env.BASELINES || path.join(ROOT, '..', '__project__-baselines');

// The question put to the model for one claim, in Moondream's own prompt format.
const question = claim => `Question: Is there ${claim} in this image? Answer yes or no.\n\nAnswer:`;
// The probability the model gives "yes" as the first word of its answer, from its top tokens.
const yes = tops => tops.filter(t => t.token.trim().toLowerCase() === 'yes').reduce((p, t) => p + (t.prob ?? Math.exp(t.logprob)), 0);

let marker = null; // where the image goes in the prompt; llama-server picks it at start-up
async function ask(png, claim) {
  const r = await fetch(`${URL_}/completion`, {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ temperature: 0, n_predict: 1, n_probs: 10, cache_prompt: true,
      prompt: { prompt_string: `${marker}\n\n${question(claim)}`, multimodal_data: [png.toString('base64')] } })
  });
  if (!r.ok) throw new Error(`${MODEL} at ${URL_}: HTTP ${r.status} ${(await r.text()).slice(0, 200)}`);
  const first = (await r.json()).completion_probabilities?.[0] || {};
  return +yes(first.top_logprobs || first.top_probs || []).toFixed(3);
}

async function reachable() {
  try {
    const r = await fetch(`${URL_}/props`, { signal: AbortSignal.timeout(3000) });
    if (!r.ok) return `the model server at ${URL_} says HTTP ${r.status}`;
    marker = (await r.json()).media_marker || '<__media__>';
    return null;
  } catch { return `no model server at ${URL_} (start it: see tests/README.md, "What a screen shows")`; }
}

// Checks every screen in `out` whose story makes claims; returns { passed, failed, skipped, lines }.
async function check(out) {
  const shots = fs.readdirSync(out).filter(f => f.endsWith('.json'))
    .map(f => ({ name: f.slice(0, -5), file: path.join(out, f), r: JSON.parse(fs.readFileSync(path.join(out, f), 'utf8')) }))
    .filter(s => s.r.browser && (s.r.looks || []).length && fs.existsSync(path.join(out, `${s.name}.png`)));
  const res = { passed: 0, failed: 0, skipped: 0, lines: [] };
  if (!shots.length) return res;
  const why = process.env.LOOKS === 'off' ? 'LOOKS=off' : await reachable();
  if (why) { res.skipped = shots.reduce((n, s) => n + s.r.looks.length, 0); res.why = why; return res; }
  const cacheFile = path.join(baselines(), 'looks-cache.json');
  const cache = fs.existsSync(cacheFile) ? JSON.parse(fs.readFileSync(cacheFile, 'utf8')) : {};
  for (const s of shots) {
    const png = fs.readFileSync(path.join(out, `${s.name}.png`));
    const sum = crypto.createHash('sha1').update(png).digest('hex');
    s.r.vision = [];
    for (const claim of s.r.looks) {
      const key = `${MODEL} ${sum} ${claim}`;
      const p = cache[key] ?? (cache[key] = await ask(png, claim));
      const ok = p >= MIN;
      s.r.vision.push({ claim, yes: p, ok });
      if (ok) { res.passed++; if (!QUIET) res.lines.push(`✔ ${s.name} shows ${claim} (yes: ${p.toFixed(2)})`); }
      else { res.failed++; res.lines.push(`✖ ${s.name} (${path.relative(ROOT, path.join(out, s.name + '.png'))}): ${MODEL} isn't sure it shows ${claim} (yes: ${p.toFixed(2)}, needs ${MIN})`); }
    }
    s.r.problems = [...(s.r.problems || []).filter(p => !p.startsWith('looks: ')), ...s.r.vision.filter(v => !v.ok).map(v => `looks: ${MODEL} isn't sure it shows ${v.claim} (yes: ${v.yes.toFixed(2)})`)];
    if (s.r.vision.some(v => !v.ok)) s.r.ok = false;
    fs.writeFileSync(s.file, JSON.stringify(s.r, null, 1) + '\n');
  }
  fs.mkdirSync(path.dirname(cacheFile), { recursive: true });
  fs.writeFileSync(cacheFile, JSON.stringify(cache, null, 1) + '\n');
  return res;
}

module.exports = { check, question, yes };

if (require.main === module) {
  const out = path.resolve(process.argv[2] || path.join(ROOT, 'tests', 'out'));
  const t0 = Date.now();
  check(out).then(r => {
    if (!r.passed && !r.failed && !r.skipped) return;
    for (const l of r.lines) console.log(l);
    if (r.skipped) console.log(`Looks: ${r.skipped} claim(s) skipped: ${r.why}. Look at the new and changed screens yourself.`);
    else console.log(`Looks (${MODEL}): ${r.passed} passed${r.failed ? `, ${r.failed} failed` : ''} (${Math.round((Date.now() - t0) / 1000)} s)`);
    process.exitCode = r.failed ? 1 : 0;
  }).catch(e => { console.error(`Looks: ${e.message}`); process.exitCode = 1; });
}
