#!/usr/bin/env node
'use strict';
// Builds docs/<Project-Name>-design.fodt (flat OpenDocument) from docs/design.md, the latest
// pictures it names and the test counts, then converts it to an .odt when LibreOffice's
// soffice is installed. Run after a full test run:  node docs/make-design-doc.js
//
// docs/design.md is plain Markdown with a few conventions:
//   # Title                 the cover title (once, first line); a "> " line right after is the subtitle
//   ## Heading / ### Sub    headings, level 1 and 2 in the document
//   [[toc]]                 a contents list of every ## heading
//   - item                  bullets
//   > text                  a note (indented, italic, with a rule)
//   | a | b |               a table; the first row is the header, the |---| row is skipped;
//   Table: caption          a line just before a table gives it a numbered caption
//   ![caption](tests/out/home.png)        a numbered figure, 17 cm wide
//   ![caption](tests/out/home.png){8}     ... 8 cm wide
//   ---                     page break
//   **bold**, *italic*, `code` inline
//   {{name}}                a value: date, unitTests (JUnit), coverage, stories, or anything
//                           docs/design-data.js exports, if there is one
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const NAME = '__PROJECT__';
const SRC = path.join(__dirname, 'design.md');

// ---------------- values for {{placeholders}} ----------------
// JUnit tests: the test cases of the last run's results (build/test-results/test/), apart
// from the stories, else the @Test methods in the source
const RESULTS = path.join(ROOT, 'build/test-results/test');
const results = fs.existsSync(RESULTS) ? fs.readdirSync(RESULTS).filter(f => /^TEST-.*\.xml$/.test(f) && !/^TEST-feature_file_/.test(f)) : [];
const countTests = dir => fs.existsSync(dir) ? fs.readdirSync(dir, { withFileTypes: true }).reduce((n, e) =>
  n + (e.isDirectory() ? countTests(path.join(dir, e.name)) : e.name.endsWith('.java') ? (fs.readFileSync(path.join(dir, e.name), 'utf8').match(/@Test\b/g) || []).length : 0), 0) : 0;
const unitTests = results.length ? results.reduce((n, f) => n + (fs.readFileSync(path.join(RESULTS, f), 'utf8').match(/<testcase /g) || []).length, 0) : countTests(path.join(ROOT, 'src/test/java'));
// coverage: the lines and branches of src/main/java the last full run's tests ran (JaCoCo's report)
const JACOCO = path.join(ROOT, 'build/reports/jacoco/test/jacocoTestReport.xml');
const counter = type => { // the report's own totals are its last counters
  const all = fs.existsSync(JACOCO) ? [...fs.readFileSync(JACOCO, 'utf8').matchAll(new RegExp(`<counter type="${type}" missed="(\\d+)" covered="(\\d+)"/>`, 'g'))] : [];
  if (!all.length) return null;
  const [, missed, covered] = all[all.length - 1].map(Number);
  return missed === 0 ? 100 : Math.min(99, Math.floor(100 * covered / (missed + covered)));
};
const coverage = counter('LINE') == null ? 'not measured (no full run yet)' : `${counter('LINE')}% of lines and ${counter('BRANCH') ?? 100}% of branches`;
// scenarios a normal run plays (outline rows count one each; @wip ones don't run)
const STORIES = path.join(ROOT, 'tests/stories'), features = fs.readdirSync(STORIES).filter(f => f.endsWith('.feature'));
function scenarios(file) {
  let n = 0, tags = '', rows = -1;
  for (const line of fs.readFileSync(path.join(STORIES, file), 'utf8').split('\n')) {
    const t = line.trim();
    if (!t || t.startsWith('#')) continue;
    if (t.startsWith('@')) { tags = t; continue; }
    if (t.startsWith('|')) { if (rows >= 0 && rows++ > 0) n++; continue; }
    rows = -1;
    if (/^Scenario:/.test(t) && !tags.includes('@wip')) n++;
    if (/^Examples:/.test(t) && !tags.includes('@wip')) rows = 0;
    tags = '';
  }
  return n;
}
const VALUES = {
  date: new Date().toLocaleDateString('en-CA'), // local YYYY-MM-DD
  unitTests,
  coverage,
  stories: features.reduce((a, f) => a + scenarios(f), 0),
  ...(fs.existsSync(path.join(__dirname, 'design-data.js')) ? require('./design-data.js') : {})
};

// ---------------- tiny ODF writer ----------------
const x = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const inline = s => x(s).replace(/\*\*(.+?)\*\*/g, '<text:span text:style-name="Strong">$1</text:span>').replace(/`(.+?)`/g, '<text:span text:style-name="Code">$1</text:span>').replace(/\*(.+?)\*/g, '<text:span text:style-name="Em">$1</text:span>');
const body = [], autos = [];
let fig = 0, tab = 0;
const H = (lvl, t) => body.push(`<text:h text:style-name="Heading_20_${lvl}" text:outline-level="${lvl}">${x(t)}</text:h>`);
const P = (t, st = 'Text_20_body') => body.push(`<text:p text:style-name="${st}">${inline(t)}</text:p>`);
const L = items => body.push(`<text:list text:style-name="Bullets">${items.map(i => `<text:list-item><text:p text:style-name="List_20_text">${inline(i)}</text:p></text:list-item>`).join('')}</text:list>`);
function T(head, rows, caption) {
  const n = ++tab, total = 17.19;
  // columns as wide as their longest cell, within reason
  const widths = head.map((h, i) => Math.min(60, Math.max(6, ...[h, ...rows.map(r => r[i] || '')].map(c => String(c).length))));
  const sum = widths.reduce((a, b) => a + b, 0);
  autos.push(`<style:style style:name="Tab${n}" style:family="table"><style:table-properties style:width="${total}cm" table:align="margins" fo:margin-top="0.1cm" fo:margin-bottom="0.15cm"/></style:style>`);
  widths.forEach((w, i) => autos.push(`<style:style style:name="Tab${n}.C${i}" style:family="table-column"><style:table-column-properties style:column-width="${(w / sum * total).toFixed(2)}cm"/></style:style>`));
  const cell = (c, h, odd) => `<table:table-cell table:style-name="${h ? 'TH' : odd ? 'TDo' : 'TD'}" office:value-type="string"><text:p text:style-name="${h ? 'Table_20_Heading' : 'Table_20_Contents'}">${inline(c)}</text:p></table:table-cell>`;
  if (caption) body.push(`<text:p text:style-name="Table_20_caption">Table ${n}. ${inline(caption)}</text:p>`);
  body.push(`<table:table table:name="Table${n}" table:style-name="Tab${n}">${widths.map((_, i) => `<table:table-column table:style-name="Tab${n}.C${i}"/>`).join('')}
    <table:table-header-rows><table:table-row>${head.map(c => cell(c, true)).join('')}</table:table-row></table:table-header-rows>
    ${rows.map((r, ri) => `<table:table-row>${head.map((_, ci) => cell(r[ci] || '', false, ri % 2)).join('')}</table:table-row>`).join('')}</table:table>`);
}
function IMG(file, widthCm, caption) {
  const f = path.join(ROOT, file);
  if (!fs.existsSync(f)) { P(`(Picture ${file} missing: run the full tests first.)`, 'Note'); return; }
  // screenshots from the screen stories carry a verdict beside them; never embed a failed one
  const verdict = f.replace(/\.png$/, '.json');
  if (fs.existsSync(verdict)) {
    const v = JSON.parse(fs.readFileSync(verdict, 'utf8'));
    if (!v.ok) { console.error(`refusing ${file}: ${v.problems.join('; ') || 'its screen story failed'} (run ./docker-test.sh --shots)`); process.exit(1); }
  }
  const buf = fs.readFileSync(f), w = buf.readUInt32BE(16), h = buf.readUInt32BE(20), hc = widthCm * h / w;
  body.push(`<text:p text:style-name="Figure"><draw:frame draw:style-name="fr1" draw:name="Figure${++fig}" text:anchor-type="as-char" svg:width="${widthCm}cm" svg:height="${hc.toFixed(2)}cm" draw:z-index="0"><draw:image><office:binary-data>${buf.toString('base64')}</office:binary-data></draw:image></draw:frame></text:p>`);
  body.push(`<text:p text:style-name="Caption">Figure ${fig}. ${inline(caption)}</text:p>`);
}

// ---------------- Markdown to ODF ----------------
const missing = new Set();
const md = fs.readFileSync(SRC, 'utf8').replace(/\{\{(\w+)\}\}/g, (m, k) => {
  if (!(k in VALUES)) { missing.add(k); return m; }
  const v = VALUES[k];
  return typeof v === 'number' ? v.toLocaleString('en-US') : String(v);
});
if (missing.size) { console.error(`docs/design.md uses unknown values: ${[...missing].join(', ')} (add them to docs/design-data.js)`); process.exit(1); }
const lines = md.split('\n');
let title = NAME;
const toc = lines.filter(l => /^## /.test(l)).map(l => l.slice(3).trim()).filter(h => h !== 'Contents');
const cells = l => l.trim().replace(/^\||\|$/g, '').split('|').map(c => c.trim());
for (let i = 0; i < lines.length; i++) {
  const l = lines[i], t = l.trim();
  if (!t) continue;
  if (/^# /.test(t)) {
    title = t.slice(2).trim();
    body.push(`<text:p text:style-name="Title">${x(title)}</text:p>`);
    if ((lines[i + 1] || '').startsWith('> ')) body.push(`<text:p text:style-name="Subtitle">${inline(lines[++i].slice(2))}</text:p>`);
  } else if (/^### /.test(t)) H(2, t.slice(4));
  else if (/^## /.test(t)) H(1, t.slice(3));
  else if (t === '[[toc]]') toc.forEach(h => P(h, 'Contents_20_1'));
  else if (t === '---') body.push(`<text:p text:style-name="Break"/>`);
  else if (/^!\[.*\]\(.+\)(\{\d+(\.\d+)?\})?$/.test(t)) {
    const [, cap, file, w] = t.match(/^!\[(.*)\]\((.+?)\)(?:\{(\d+(?:\.\d+)?)\})?$/);
    IMG(file, w ? +w : 17.19, cap);
  } else if (/^[-*] /.test(t)) {
    const items = [];
    while (i < lines.length && /^\s*[-*] /.test(lines[i])) {
      let item = lines[i].trim().slice(2);
      while (i + 1 < lines.length && /^\s{2,}\S/.test(lines[i + 1]) && !/^\s*[-*] /.test(lines[i + 1])) item += ' ' + lines[++i].trim();
      items.push(item); i++;
    }
    i--; L(items);
  } else if (/^Table: /.test(t) || t.startsWith('|')) {
    let caption = null;
    if (/^Table: /.test(t)) { caption = t.slice(7); i++; }
    const rows = [];
    while (i < lines.length && lines[i].trim().startsWith('|')) { if (!/^\|[\s:|-]+\|$/.test(lines[i].trim())) rows.push(cells(lines[i])); i++; }
    i--;
    if (rows.length) T(rows[0], rows.slice(1), caption);
  } else if (t.startsWith('> ')) {
    let s = t.slice(2);
    while (i + 1 < lines.length && lines[i + 1].trim().startsWith('> ')) s += ' ' + lines[++i].trim().slice(2);
    P(s, 'Note');
  } else {
    let s = t;
    while (i + 1 < lines.length && lines[i + 1].trim() && !/^(#|[-*] |\||>|!\[|---|\[\[toc\]\]|Table: )/.test(lines[i + 1].trim())) s += ' ' + lines[++i].trim();
    P(s);
  }
}

// ---------------- document shell ----------------
const ACC = '#2b2f6b', ACC2 = '#6a4fc4', RULE = '#c9c3e6';
const xml = `<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" xmlns:xlink="http://www.w3.org/1999/xlink" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0" xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
<office:meta><dc:title>${x(title)}</dc:title><meta:generator>docs/make-design-doc.js</meta:generator></office:meta>
<office:font-face-decls>
 <style:font-face style:name="Liberation Sans" svg:font-family="'Liberation Sans'" style:font-family-generic="swiss" style:font-pitch="variable"/>
 <style:font-face style:name="Liberation Serif" svg:font-family="'Liberation Serif'" style:font-family-generic="roman" style:font-pitch="variable"/>
 <style:font-face style:name="Liberation Mono" svg:font-family="'Liberation Mono'" style:font-family-generic="modern" style:font-pitch="fixed"/>
</office:font-face-decls>
<office:styles>
 <style:default-style style:family="paragraph"><style:paragraph-properties fo:hyphenation-ladder-count="no-limit" style:writing-mode="lr-tb"/><style:text-properties style:font-name="Liberation Serif" fo:font-size="11pt" fo:language="en" fo:country="US" fo:hyphenate="false"/></style:default-style>
 <style:default-style style:family="table"><style:table-properties table:border-model="collapsing"/></style:default-style>
 <style:style style:name="Standard" style:family="paragraph" style:class="text"/>
 <style:style style:name="Text_20_body" style:display-name="Text body" style:family="paragraph" style:parent-style-name="Standard" style:class="text"><style:paragraph-properties fo:margin-top="0cm" fo:margin-bottom="0.24cm" fo:line-height="130%" fo:orphans="2" fo:widows="2"/></style:style>
 <style:style style:name="Note" style:family="paragraph" style:parent-style-name="Text_20_body"><style:paragraph-properties fo:margin-left="0.4cm" fo:padding-left="0.3cm" fo:border-left="0.08cm solid ${ACC2}" fo:margin-top="0.1cm" fo:margin-bottom="0.3cm"/><style:text-properties fo:font-style="italic" fo:color="#3a3a4a"/></style:style>
 <style:style style:name="List_20_text" style:display-name="List text" style:family="paragraph" style:parent-style-name="Text_20_body"><style:paragraph-properties fo:margin-bottom="0.14cm"/></style:style>
 <style:style style:name="Heading" style:family="paragraph" style:parent-style-name="Standard" style:next-style-name="Text_20_body" style:class="text"><style:paragraph-properties fo:keep-with-next="always"/><style:text-properties style:font-name="Liberation Sans" fo:font-weight="bold" fo:color="${ACC}"/></style:style>
 <style:style style:name="Heading_20_1" style:display-name="Heading 1" style:family="paragraph" style:parent-style-name="Heading" style:default-outline-level="1" style:class="text"><style:paragraph-properties fo:margin-top="0.75cm" fo:margin-bottom="0.25cm" fo:padding-bottom="0.08cm" fo:border-bottom="0.04cm solid ${RULE}"/><style:text-properties fo:font-size="18pt"/></style:style>
 <style:style style:name="Heading_20_2" style:display-name="Heading 2" style:family="paragraph" style:parent-style-name="Heading" style:default-outline-level="2" style:class="text"><style:paragraph-properties fo:margin-top="0.45cm" fo:margin-bottom="0.15cm"/><style:text-properties fo:font-size="13pt" fo:color="${ACC2}"/></style:style>
 <style:style style:name="Title" style:family="paragraph" style:parent-style-name="Standard" style:class="chapter"><style:paragraph-properties fo:margin-top="2cm" fo:margin-bottom="0.1cm"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="40pt" fo:font-weight="bold" fo:color="${ACC}" fo:letter-spacing="0.03cm"/></style:style>
 <style:style style:name="Subtitle" style:family="paragraph" style:parent-style-name="Standard" style:class="chapter"><style:paragraph-properties fo:margin-bottom="0.8cm"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="15pt" fo:color="${ACC2}"/></style:style>
 <style:style style:name="Break" style:family="paragraph" style:parent-style-name="Standard"><style:paragraph-properties fo:break-after="page"/></style:style>
 <style:style style:name="Contents_20_1" style:display-name="Contents 1" style:family="paragraph" style:parent-style-name="Standard" style:class="index"><style:paragraph-properties fo:margin-bottom="0.12cm"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="11.5pt"/></style:style>
 <style:style style:name="Table_20_Contents" style:display-name="Table Contents" style:family="paragraph" style:parent-style-name="Standard" style:class="extra"><style:text-properties style:font-name="Liberation Sans" fo:font-size="9pt"/></style:style>
 <style:style style:name="Table_20_Heading" style:display-name="Table Heading" style:family="paragraph" style:parent-style-name="Table_20_Contents" style:class="extra"><style:text-properties fo:font-weight="bold" fo:color="#ffffff"/></style:style>
 <style:style style:name="Table_20_caption" style:display-name="Table caption" style:family="paragraph" style:parent-style-name="Standard"><style:paragraph-properties fo:margin-top="0.3cm" fo:margin-bottom="0.08cm" fo:keep-with-next="always"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="9.5pt" fo:font-weight="bold" fo:color="#44445a"/></style:style>
 <style:style style:name="Caption" style:family="paragraph" style:parent-style-name="Standard" style:class="extra"><style:paragraph-properties fo:margin-top="0.1cm" fo:margin-bottom="0.4cm"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="9pt" fo:font-style="italic" fo:color="#44445a"/></style:style>
 <style:style style:name="Figure" style:family="paragraph" style:parent-style-name="Standard"><style:paragraph-properties fo:margin-top="0.25cm" fo:text-align="center" fo:keep-with-next="always"/></style:style>
 <style:style style:name="Footer" style:family="paragraph" style:parent-style-name="Standard" style:class="extra"><style:paragraph-properties fo:text-align="end"/><style:text-properties style:font-name="Liberation Sans" fo:font-size="8.5pt" fo:color="#77778a"/></style:style>
 <style:style style:name="Strong" style:family="text"><style:text-properties fo:font-weight="bold"/></style:style>
 <style:style style:name="Em" style:family="text"><style:text-properties fo:font-style="italic"/></style:style>
 <style:style style:name="Code" style:family="text"><style:text-properties style:font-name="Liberation Mono" fo:font-size="9pt" fo:background-color="#efedf8"/></style:style>
 <text:list-style style:name="Bullets"><text:list-level-style-bullet text:level="1" text:bullet-char="•"><style:list-level-properties text:list-level-position-and-space-mode="label-alignment"><style:list-level-label-alignment text:label-followed-by="listtab" text:list-tab-stop-position="0.9cm" fo:text-indent="-0.5cm" fo:margin-left="0.9cm"/></style:list-level-properties><style:text-properties fo:color="${ACC2}"/></text:list-level-style-bullet></text:list-style>
</office:styles>
<office:automatic-styles>
 <style:page-layout style:name="pm1"><style:page-layout-properties fo:page-width="21.59cm" fo:page-height="27.94cm" fo:margin-top="1.8cm" fo:margin-bottom="1.4cm" fo:margin-left="2.2cm" fo:margin-right="2.2cm" style:print-orientation="portrait"/><style:footer-style><style:header-footer-properties fo:min-height="0.6cm" fo:margin-top="0.4cm"/></style:footer-style></style:page-layout>
 <style:style style:name="TH" style:family="table-cell"><style:table-cell-properties fo:background-color="${ACC}" fo:padding="0.1cm" fo:border="0.03cm solid ${ACC}"/></style:style>
 <style:style style:name="TD" style:family="table-cell"><style:table-cell-properties fo:padding="0.1cm" fo:border="0.03cm solid ${RULE}"/></style:style>
 <style:style style:name="TDo" style:family="table-cell"><style:table-cell-properties fo:background-color="#f4f2fb" fo:padding="0.1cm" fo:border="0.03cm solid ${RULE}"/></style:style>
 <style:style style:name="fr1" style:family="graphic"><style:graphic-properties style:vertical-pos="top" style:vertical-rel="baseline" fo:border="0.03cm solid #9a94c0"/></style:style>
 ${autos.join('\n ')}
</office:automatic-styles>
<office:master-styles><style:master-page style:name="Standard" style:page-layout-name="pm1"><style:footer><text:p text:style-name="Footer">${x(title)} · page <text:page-number text:select-page="current"/></text:p></style:footer></style:master-page></office:master-styles>
<office:body><office:text>
${body.join('\n')}
</office:text></office:body></office:document>`;
const out = path.join(__dirname, `${NAME.replace(/[^A-Za-z0-9]+/g, '-')}-design.fodt`);
fs.writeFileSync(out, xml);
console.log(`wrote ${path.relative(ROOT, out)}: ${tab} tables, ${fig} figures, ${(xml.length / 1024).toFixed(0)} KB`);
// convert to a regular .odt with LibreOffice/OpenOffice if available
try {
  require('child_process').execFileSync('soffice', ['--headless', '--convert-to', 'odt', out, '--outdir', __dirname], { stdio: 'pipe', timeout: 120000 });
  fs.unlinkSync(out); console.log('converted to ' + path.relative(ROOT, out.replace(/\.fodt$/, '.odt')));
} catch (e) { console.log(`soffice not available: open the .fodt in LibreOffice, or convert it with\n  soffice --headless --convert-to odt --outdir docs docs/${path.basename(out)}`); }
