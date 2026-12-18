'use strict';
// How much of the app the tests ran: the coverage stage of run-tests.sh. A full run fails
// unless the tests ran all of it.
//
// Node keeps the record itself: with NODE_V8_COVERAGE=<folder> set, every Node process writes,
// as it ends, which stretches of each script it ran. run-tests.sh gives each stage its own
// folder (unit, stories); the harness compiles the app's scripts under the names index.html
// gives them ("js/app/counter.js"), and that is how they are found in the record.
//
// A script's share is the part of its code that ran in any test, counted in characters, leaving
// out comments and blank space. A folder's share and the app's are the same sum over their
// scripts. A function "never ran" when no test called it, though the code around it ran (the
// functions inside a function that never ran are not listed again).
//
// From the command line (run-tests.sh uses this):
//   node tests/coverage.js report <records> [--root <dir>] [--out <dir>] [--narrowed] [--hold]
// reads <records>/<stage>/, writes coverage.txt and coverage.json to <dir> (tests/out), and
// prints one line, or a table for a person at a terminal (TEST_QUIET=0). --root is the folder
// of the app's index.html; --narrowed marks a run of only some tests, whose shares say little
// about the rest. --hold fails (exit code 1) unless all the tests together ran 100% of the
// app's code and the unit tests alone ran 100% of the rules: the folders that js/README.md
// does not mark as touching the page. It names what never ran. A narrowed run is never held.
// The 100% is not an option: it is lowered, or code left out of it, only on the owner's say.
const fs = require('fs'), path = require('path');
const acorn = require('acorn'), walk = require('acorn-walk');

const ROOT = path.join(__dirname, '..');
const STAGES = { unit: 'Unit tests', stories: 'Stories' };
const scriptsOf = root => [...fs.readFileSync(path.join(root, 'index.html'), 'utf8').matchAll(/<script src="([^":]+)"><\/script>/g)].map(m => m[1]);
// 'js/gui/page.js' is in 'gui'; js/main.js is on its own, as 'main.js'.
const folderOf = f => f.split('/').length > 2 ? f.split('/')[1] : path.basename(f);
const pct = (ran, code) => code ? 100 * ran / code : 0;

// One stage's record: for each script, which of its characters ran in any of the stage's processes.
function ranIn(dir, sources) {
  const ran = new Map();
  if (!fs.existsSync(dir)) return ran;
  for (const name of fs.readdirSync(dir).filter(n => n.endsWith('.json'))) {
    let record;
    try { record = JSON.parse(fs.readFileSync(path.join(dir, name), 'utf8')); } catch (e) { continue; } // a process stopped as it wrote
    for (const script of record.result || []) {
      const src = sources.get(script.url);
      if (src === undefined) continue;
      // V8's stretches nest: paint the outer ones first, so each character keeps its innermost count
      const stretches = script.functions.flatMap(f => f.ranges).sort((a, b) => a.startOffset - b.startOffset || b.endOffset - a.endOffset);
      const once = new Uint8Array(src.length);
      for (const s of stretches) once.fill(s.count > 0 ? 1 : 0, s.startOffset, s.endOffset);
      const all = ran.get(script.url) || new Uint8Array(src.length);
      for (let i = 0; i < once.length; i++) if (once[i]) all[i] = 1;
      ran.set(script.url, all);
    }
  }
  return ran;
}

// What a function is called, for a person looking for it.
function nameOf(fn, parent, src) {
  if (fn.id) return fn.id.name;
  const text = n => src.slice(n.start, n.end).replace(/\s+/g, ' ').slice(0, 40);
  if (!parent) return 'a function';
  if (parent.type === 'VariableDeclarator' && parent.init === fn) return text(parent.id);
  if (parent.type === 'AssignmentExpression' && parent.right === fn) return text(parent.left);
  if ((parent.type === 'Property' || parent.type === 'MethodDefinition' || parent.type === 'PropertyDefinition') && parent.value === fn) return text(parent.key);
  if (parent.type === 'CallExpression' && parent.arguments.includes(fn)) return `a function given to ${text(parent.callee)}`;
  return 'a function';
}

// One script, read without running it: which characters are code, and its functions.
function read(src) {
  const code = new Uint8Array(src.length);
  for (let i = 0; i < src.length; i++) code[i] = /\s/.test(src[i]) ? 0 : 1;
  const ast = acorn.parse(src, { ecmaVersion: 'latest', sourceType: 'script', locations: true, onComment: (block, text, start, end) => code.fill(0, start, end) });
  const functions = [];
  walk.ancestor(ast, { Function(fn, state, ancestors) {
    const outer = ancestors.slice(0, -1).filter(a => /Function/.test(a.type)).map(a => a.body.start);
    functions.push({ name: nameOf(fn, ancestors[ancestors.length - 2], src), line: fn.loc.start.line, at: fn.body.start, outer });
  } });
  return { code, functions: functions.sort((a, b) => a.at - b.at) };
}

// Line ranges as text: [[5, 5], [12, 18]] is "5, 12-18".
const ranges = lines => lines.map(([a, b]) => a === b ? `${a}` : `${a}-${b}`).join(', ');

// Measures the app under root against the records in <records>/<stage>/ (or o.stages, a
// folder per stage). Returns { stages, app, folders, scripts }: every share is a percentage,
// `by` holds each stage's share alone, and each script lists the functions that never ran and
// the lines holding code that never ran (`linesBy` holds the same for each stage alone).
function measure(o = {}) {
  const root = o.root || ROOT, files = scriptsOf(root);
  const sources = new Map(files.map(f => [f, fs.readFileSync(path.join(root, f), 'utf8')]));
  const dirs = o.stages || Object.fromEntries(Object.keys(STAGES).map(s => [s, path.join(o.records, s)]).filter(([, d]) => fs.existsSync(d)));
  const stages = Object.keys(dirs), ran = Object.fromEntries(stages.map(s => [s, ranIn(dirs[s], sources)]));
  const sum = () => ({ code: 0, ran: 0, by: Object.fromEntries(stages.map(s => [s, 0])), never: 0 });
  const app = sum(), folders = new Map(), scripts = [];
  for (const file of files) {
    const src = sources.get(file), { code, functions } = read(src), one = sum(), any = new Uint8Array(src.length);
    for (const s of stages) { const r = ran[s].get(file); if (r) for (let i = 0; i < r.length; i++) if (r[i] && code[i]) { any[i] = 1; one.by[s]++; } }
    // the lines holding code that never ran: in any test (ranAt = any), or in one stage alone
    const linesNot = ranAt => {
      const lines = []; let line = 1, missed = false;
      const endLine = () => { if (missed) { const last = lines[lines.length - 1]; if (last && last[1] === line - 1) last[1] = line; else lines.push([line, line]); } };
      for (let i = 0; i < src.length; i++) {
        if (code[i] && !ranAt[i] && /\w/.test(src[i])) missed = true;
        if (src[i] === '\n') { endLine(); line++; missed = false; }
      }
      endLine();
      return lines;
    };
    for (let i = 0; i < src.length; i++) if (code[i]) { one.code++; if (any[i]) one.ran++; }
    const lines = linesNot(any), linesBy = Object.fromEntries(stages.map(s => [s, linesNot(ran[s].get(file) || [])]));
    const never = functions.filter(f => !any[f.at] && f.outer.every(at => any[at])).map(f => ({ name: f.name, line: f.line }));
    const folder = folderOf(file);
    if (!folders.has(folder)) folders.set(folder, { name: folder, ...sum() });
    for (const t of [app, folders.get(folder)]) { t.code += one.code; t.ran += one.ran; t.never += never.length; for (const s of stages) t.by[s] += one.by[s]; }
    scripts.push({ file, folder, code: one.code, ran: one.ran, by: one.by, never, lines, linesBy });
  }
  const shares = t => { t.share = pct(t.ran, t.code); for (const s of stages) t.by[s] = pct(t.by[s], t.code); return t; };
  return { narrowed: !!o.narrowed, stages, app: shares(app), folders: [...folders.values()].map(shares), scripts: scripts.map(shares) };
}

// 100% only when everything ran: a share that would round up to it is shown as 99%
const round = n => n < 100 ? Math.min(99, Math.round(n)) : 100, whole = n => `${round(n)}%`;
const tenth = n => `${n < 100 ? Math.min(99.9, +n.toFixed(1)).toFixed(1) : '100'}%`;
const functionsNever = n => `${n} function${n === 1 ? '' : 's'} never ran`;
// The folders as a table: all the tests, each stage alone, and the functions that never ran.
function table(m) {
  const head = ['Folder', 'All tests', ...m.stages.map(s => `${STAGES[s] || s} alone`), 'Functions never run'];
  const row = (name, t, show) => [name, show(t.share), ...m.stages.map(s => show(t.by[s])), String(t.never)];
  const rows = [head, ...m.folders.map(f => row(f.name, f, whole)), row('The app', m.app, tenth)];
  const wide = head.map((h, i) => Math.max(...rows.map(r => r[i].length)));
  return rows.map(r => r.map((c, i) => i ? c.padStart(wide[i]) : c.padEnd(wide[i])).join('   ')).join('\n');
}
// One line for a run nobody watches.
function line(m, where) {
  if (!m.stages.length || !m.app.ran) return 'Coverage: nothing was measured (no test ran the app in Node)';
  return `Coverage${m.narrowed ? ' of this narrowed run' : ''}: ${tenth(m.app.share)} of the app's code ran (${m.folders.map(f => `${f.name} ${round(f.share)}`).join(', ')}); ${functionsNever(m.app.never)} (every script: ${where})`;
}
// The whole report, as text: the table, then every script in the page's order.
function text(m) {
  const out = ['How much of the app the tests ran', '',
    'The share of the code (comments and blank space aside) that ran in any test. A function never ran when',
    'no test called it; the lines not run hold code that never ran, inside a function that ran or not.'];
  if (m.narrowed) out.push('This run was narrowed to some of the tests, so its shares say little about the rest.');
  out.push('', table(m));
  let folder = null;
  for (const s of m.scripts) {
    if (s.folder !== folder) { folder = s.folder; out.push(''); }
    out.push(`${s.file}  ${whole(s.share)}`);
    if (s.never.length) out.push(`    never ran: ${s.never.map(f => `${f.name} (line ${f.line})`).join(', ')}`);
    if (s.lines.length) out.push(`    lines not run: ${ranges(s.lines)}`);
  }
  return out.join('\n') + '\n';
}

// Writes coverage.txt and coverage.json into out, and returns what to print.
function report(o = {}) {
  const m = measure(o), out = o.out || process.env.TEST_OUT || path.join(ROOT, 'tests', 'out');
  fs.mkdirSync(out, { recursive: true });
  fs.writeFileSync(path.join(out, 'coverage.txt'), text(m));
  fs.writeFileSync(path.join(out, 'coverage.json'), JSON.stringify(m, null, 1) + '\n');
  const rel = path.relative(ROOT, path.join(out, 'coverage.txt')), where = rel.startsWith('..') ? path.join(out, 'coverage.txt') : rel;
  const quiet = (o.quiet != null ? o.quiet : process.env.TEST_QUIET !== '0');
  const said = quiet || !m.app.ran ? line(m, where) : `${m.narrowed ? 'This run was narrowed to some of the tests, so its shares say little about the rest.\n' : ''}${table(m)}\nEvery script, with the functions and lines that never ran: ${where}`;
  return { ...m, said };
}

// What a run that holds the 100% has against these shares, in words; nothing when all of it ran.
// All the tests together must have run every script, and the unit tests alone the folders in
// o.unit (the rules). Each line names a script and what never ran in it.
const MIN = 100;
function held(m, o = {}) {
  const out = [];
  for (const s of m.scripts.filter(s => s.share < MIN)) {
    for (const f of s.never) out.push(`${s.file}: ${f.name} (line ${f.line}) never ran`);
    if (s.lines.length) out.push(`${s.file}: lines not run: ${ranges(s.lines)}`);
    else if (!s.never.length) out.push(`${s.file}: some of its code never ran`);
  }
  if (out.length || m.app.share < MIN) out.push(`Coverage is below ${MIN}%: add a test for what never ran, or delete code nothing needs.`);
  const short = (o.unit || []).filter(name => m.folders.some(f => f.name === name && (f.by.unit || 0) < MIN));
  for (const name of short) {
    for (const s of m.scripts.filter(s => s.folder === name && (s.by.unit || 0) < MIN)) {
      const lines = (s.linesBy.unit || []);
      out.push(`${s.file}: the unit tests alone did not run ${lines.length ? `lines ${ranges(lines)}` : 'some of its code'}`);
    }
    out.push(`The unit tests alone ran less than ${MIN}% of js/${name}, the rules: a story reaching a rule is not its unit test (tests/README.md, "Adding a unit test").`);
  }
  return out;
}
// The folders the unit tests alone must run in full: those the map does not mark as touching the page.
const rulesFolders = () => require('./layout').map().filter(r => !r.page).map(r => r.folder.slice(3));

if (require.main === module) {
  const [cmd, records, ...rest] = process.argv.slice(2), opt = name => rest.includes(name) ? rest[rest.indexOf(name) + 1] : undefined;
  if (cmd !== 'report' || !records) { console.error('usage: node tests/coverage.js report <records> [--root <dir>] [--out <dir>] [--narrowed] [--hold]'); process.exit(2); }
  const narrowed = rest.includes('--narrowed'), r = report({ records, root: opt('--root'), out: opt('--out'), narrowed });
  console.log(r.said);
  if (rest.includes('--hold') && !narrowed) {
    const against = r.app.ran ? held(r, { unit: opt('--root') ? [] : rulesFolders() }) : ['Nothing was measured, so nothing is known to have run.'];
    if (against.length) { console.log(against.map(l => `  ${l}`).join('\n')); process.exit(1); }
  }
}
module.exports = { measure, report, held, table, line, text, folderOf, STAGES, MIN };
