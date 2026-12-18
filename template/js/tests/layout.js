'use strict';
// Holds the app's code to its plan. The plan is the table in js/README.md: a folder for each
// part of the app, in loading order, what each may build on, and whether it touches the page.
// This reads the scripts without running them (acorn): which folder each is in, which names
// each declares for the rest of the app, and which names it uses without declaring them.
// The story a-place-for-everything.feature fails any run that breaks the plan, and
//   node tests/layout.js        lists what breaks it (exit code 1), or says the plan holds.
const fs = require('fs'), path = require('path');
const acorn = require('acorn'), walk = require('acorn-walk');
const { SCRIPTS, ROOT } = require('./harness');

const MAP = 'js/README.md', LAST = 'js/main.js', MAX_LINES = 300;

// Every script under js/, wherever it is (so one the page forgot is found too).
function files(dir = 'js') {
  return fs.readdirSync(path.join(ROOT, dir), { withFileTypes: true }).flatMap(e => {
    const f = `${dir}/${e.name}`;
    return e.isDirectory() ? files(f) : f.endsWith('.js') ? [f] : [];
  }).sort();
}
// 'js/gui/panels/dock.js' is in 'js/gui'; js/main.js is on its own.
const folderOf = f => f.split('/').length > 2 ? f.split('/').slice(0, 2).join('/') : f;
const lineCount = f => fs.readFileSync(path.join(ROOT, f), 'utf8').replace(/\n$/, '').split('\n').length;

// The plan: the map's table, one row for each folder, in the order the page loads them.
//   | `js/gui` | what the user sees | app | yes |
function map() {
  const rows = fs.readFileSync(path.join(ROOT, MAP), 'utf8').split('\n').filter(l => /^\|\s*`js\/[\w-]+`/.test(l));
  return rows.map(l => {
    const [folder, holds, on = '', page = ''] = l.split('|').slice(1).map(c => c.trim().replace(/`/g, ''));
    const may = /^(nothing|none|)$/i.test(on) ? [] : on.split(/,\s*/).map(d => d.startsWith('js/') ? d : `js/${d}`);
    return { folder, holds, may, page: /^yes/i.test(page) };
  });
}

// The names a pattern binds: x, { a, b: c }, [d, ...e], f = 1.
function bound(p, out = []) {
  if (!p) return out;
  if (p.type === 'Identifier') out.push(p.name);
  else if (p.type === 'ObjectPattern') for (const q of p.properties) bound(q.type === 'RestElement' ? q.argument : q.value, out);
  else if (p.type === 'ArrayPattern') for (const q of p.elements) bound(q, out);
  else if (p.type === 'RestElement') bound(p.argument, out);
  else if (p.type === 'AssignmentPattern') bound(p.left, out);
  return out;
}
const isFn = n => n.type === 'FunctionDeclaration' || n.type === 'FunctionExpression' || n.type === 'ArrowFunctionExpression';
const SCOPES = new Set(['Program', 'BlockStatement', 'ForStatement', 'ForInStatement', 'ForOfStatement', 'CatchClause', 'SwitchStatement', 'StaticBlock']);

// One script: the names it declares at its top level (they belong to the whole app, since
// the scripts share one scope), and the names it uses that no scope of its own declares.
function read(file) {
  const ast = acorn.parse(fs.readFileSync(path.join(ROOT, file), 'utf8'), { ecmaVersion: 'latest', sourceType: 'script', locations: true });
  const names = new Map(); // scope node -> the names it declares
  const add = (scope, list) => { if (!names.has(scope)) names.set(scope, new Set()); for (const n of list) names.get(scope).add(n); };
  walk.fullAncestor(ast, (n, anc) => {
    const up = pred => { for (let i = anc.length - 2; i >= 0; i--) if (pred(anc[i])) return anc[i]; return ast; };
    if (isFn(n)) { add(n, n.params.flatMap(p => bound(p))); if (n.type === 'FunctionExpression' && n.id) add(n, [n.id.name]); }
    if (n.type === 'FunctionDeclaration' || n.type === 'ClassDeclaration') add(up(a => SCOPES.has(a.type) || isFn(a)), [n.id.name]);
    if (n.type === 'ClassExpression' && n.id) add(n, [n.id.name]);
    if (n.type === 'VariableDeclaration') add(n.kind === 'var' ? up(a => isFn(a) || a.type === 'Program') : up(a => SCOPES.has(a.type) || isFn(a)), n.declarations.flatMap(d => bound(d.id)));
    if (n.type === 'CatchClause') add(n, bound(n.param));
  });
  const declares = [...(names.get(ast) || [])], uses = new Map();
  const use = (n, anc) => {
    for (let i = anc.length - 2; i >= 0; i--) if (names.has(anc[i]) && names.get(anc[i]).has(n.name)) return; // its own, the script's top level included
    if (!uses.has(n.name)) uses.set(n.name, []);
    uses.get(n.name).push(n.loc.start.line);
  };
  walk.ancestor(ast, { Identifier: use, VariablePattern: use });
  return { file, folder: folderOf(file), declares, uses };
}

// The words of the JavaScript language itself (and console, which shows nothing to the user):
// a script that uses only these and the app's own names needs no page, no canvas, no storage
// and no timers.
const LANGUAGE = new Set(['undefined', 'NaN', 'Infinity', 'globalThis', 'Object', 'Function', 'Array', 'Number', 'String', 'Boolean', 'Symbol', 'BigInt',
  'Math', 'JSON', 'Date', 'RegExp', 'Error', 'TypeError', 'RangeError', 'Map', 'Set', 'WeakMap', 'WeakSet', 'Promise', 'Proxy', 'Reflect',
  'parseInt', 'parseFloat', 'isNaN', 'isFinite', 'encodeURIComponent', 'decodeURIComponent', 'escape', 'unescape', 'arguments', 'console',
  'Float32Array', 'Float64Array', 'Int8Array', 'Int16Array', 'Int32Array', 'Uint8Array', 'Uint8ClampedArray', 'Uint16Array', 'Uint32Array', 'ArrayBuffer']);

// Everything that breaks the plan, as { kind, text }. Kinds: map (the table itself), place (a
// script outside the map), load (what index.html loads, and in what order), direction (a name
// from a folder the script may not build on), page (the browser, outside the GUI), length.
function problems() {
  const out = [], say = (kind, text) => out.push({ kind, text });
  const rows = map(), order = rows.map(r => r.folder), all = files();
  const row = f => rows.find(r => r.folder === folderOf(f));
  if (!rows.length) say('map', `${MAP} has no table of folders (a row begins: | \`js/<folder>\` |)`);
  rows.forEach((r, i) => {
    if (r.holds.length < 10) say('map', `${MAP} does not say what ${r.folder} holds`);
    for (const d of r.may) if (!order.slice(0, i).includes(d)) say('map', `${MAP}: ${r.folder} may build on ${d}, which is not a row above it`);
    if (!all.some(f => folderOf(f) === r.folder)) say('map', `${r.folder} is in the map (${MAP}) but holds no script`);
  });
  // place: every script is in a folder of the map, or is js/main.js
  const strays = new Map();
  for (const f of all) if (f !== LAST && !row(f)) strays.set(folderOf(f), (strays.get(folderOf(f)) || []).concat(f));
  for (const [d, fs_] of strays) say('place', `${d} is not in the map (${MAP}): ${fs_.join(', ')}`);
  if (!all.includes(LAST)) say('place', `${LAST} is missing`);
  // load: the page loads every script under js/ once, folder by folder in the map's order
  for (const f of all) if (!SCRIPTS.includes(f)) say('load', `index.html does not load ${f}`);
  for (const f of SCRIPTS) {
    if (f.startsWith('js/') && !all.includes(f)) say('load', `index.html loads ${f}, which does not exist`);
    if (SCRIPTS.indexOf(f) !== SCRIPTS.lastIndexOf(f)) say('load', `index.html loads ${f} more than once`);
  }
  const at = f => f === LAST ? order.length : order.indexOf(folderOf(f));
  const ours = SCRIPTS.filter(f => all.includes(f) && at(f) >= 0);
  ours.forEach((f, i) => { if (i && at(f) < at(ours[i - 1])) say('load', `index.html loads ${f} after ${ours[i - 1]}, but the map lists ${folderOf(f)} first`); });
  if (ours.length && ours[ours.length - 1] !== LAST && all.includes(LAST)) say('load', `index.html must load ${LAST} last`);
  // direction and page need the scripts read; a script that does not parse says so instead
  const scripts = [], owner = new Map();
  for (const f of ours) {
    try { scripts.push(read(f)); } catch (e) { say('load', `${f} does not parse: ${e.message}`); }
  }
  for (const s of scripts) for (const n of s.declares) if (!owner.has(n)) owner.set(n, s.file);
  for (const s of scripts) {
    const r = row(s.file), may = s.file === LAST ? order : r ? [r.folder, ...r.may] : [];
    for (const [name, lines] of s.uses) {
      const from = owner.get(name);
      if (from && from !== s.file && !may.includes(folderOf(from))) {
        const where = at(from) > at(s.file) ? 'loaded after it' : 'which its row in the map does not let it build on';
        say('direction', `${s.file} uses a name from ${folderOf(from)}, ${where}: ${name} (line ${lines[0]}; ${from} declares it)`);
      } else if (!from && !LANGUAGE.has(name) && s.file !== LAST && !(r && r.page)) {
        say('page', `${s.file} touches the page: ${name} (line ${lines[0]}); only folders the map marks "yes", and ${LAST}, may`);
      }
    }
  }
  for (const f of all) { const n = lineCount(f); if (n > MAX_LINES) say('length', `${f}: it is ${n} lines long; the limit is ${MAX_LINES}`); }
  return out;
}

// What a file of unit tests asks the harness for, read without running it: the whole page
// (load), parts by name (part('app')), or folders it lists itself (bare(['app'])). `unnamed`
// holds the lines of a part() or bare() whose folders are not written out as plain words.
function loads(file) {
  const ast = acorn.parse(fs.readFileSync(path.join(ROOT, file), 'utf8'), { ecmaVersion: 'latest', sourceType: 'script', locations: true });
  const ASKS = ['load', 'part', 'bare'], local = new Map(), spaces = new Set(), out = { page: false, parts: [], bare: [], unnamed: [] };
  const harness = n => n && n.type === 'CallExpression' && n.callee.name === 'require' && n.arguments[0] && /(^|\/)(harness|rules)$/.test(String(n.arguments[0].value));
  walk.simple(ast, {
    VariableDeclarator(d) {
      if (!harness(d.init)) return;
      if (d.id.type === 'Identifier') spaces.add(d.id.name);
      else for (const p of d.id.properties) if (p.type === 'Property' && ASKS.includes(p.key.name)) local.set(bound(p.value)[0], p.key.name);
    }
  });
  // load, part or bare, when n is the harness's own: a name brought in from it, or harness.load
  const asked = n => n.type === 'Identifier' ? local.get(n.name)
    : n.type === 'MemberExpression' && !n.computed && ASKS.includes(n.property.name) && (harness(n.object) || spaces.has(n.object.name)) ? n.property.name : undefined;
  const words = list => list.every(a => a && a.type === 'Literal' && typeof a.value === 'string') ? list.map(a => a.value) : null;
  out.page = [...local.values()].includes('load');
  walk.simple(ast, {
    MemberExpression(n) { if (asked(n) === 'load') out.page = true; },
    CallExpression(n) {
      const what = asked(n.callee), a = n.arguments[0];
      if (what === 'part') { const w = words([a]); if (w) out.parts.push(w[0]); else out.unnamed.push(n.loc.start.line); }
      if (what === 'bare') { const w = a && a.type === 'ArrayExpression' && words(a.elements); if (w) out.bare.push(w); else out.unnamed.push(n.loc.start.line); }
    }
  });
  return out;
}

module.exports = { files, folderOf, lineCount, map, read, loads, problems, LANGUAGE, MAP, MAX_LINES };

if (require.main === module) {
  const found = problems();
  if (!found.length) console.log(`The plan holds: ${files().length} scripts, ${map().length} folders (${MAP}).`);
  else { console.log(`${found.length} thing(s) break the plan (${MAP}):`); for (const p of found) console.log(`  - ${p.text}`); }
  process.exit(found.length ? 1 : 0);
}
