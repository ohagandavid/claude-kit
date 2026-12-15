'use strict';
// Story helpers. This file runs inside the app page, loaded after the app's own scripts
// (by jsdom for the stories, by the browser for the screens). Step definitions call it
// through world.play(), so everything here sits next to the app's globals and uses the app
// the way a person would where it can: pressing keys, clicking buttons, running real frames.
// Scenario state that must stay in the page lives in STORY.mem.
var STORY = (function () {
  const mem = {};
  const $ = id => document.getElementById(id);
  const FRAME = 1000 / 60;

  // ---------- time ----------
  // Runs the app's real animation loop: n frames, ms apart.
  const frames = (n = 1, ms = FRAME) => { window.__frames(n, ms); };
  // Runs frames until pred() holds and returns how many it took.
  function framesUntil(pred, what, max = 600, ms = FRAME) {
    for (let i = 1; i <= max; i++) { window.__frames(1, ms); if (pred()) return i; }
    throw new Error(`gave up after ${max} frames waiting for ${what}`);
  }

  // ---------- input ----------
  function key(type, code) { document.body.dispatchEvent(new KeyboardEvent(type, { code, key: code, bubbles: true, cancelable: true })); }
  // Presses and releases a key, as a person would.
  function press(code) { key('keydown', code); key('keyup', code); }
  const keyDown = code => key('keydown', code), keyUp = code => key('keyup', code);
  // Holds a key down for some seconds of real frames.
  function hold(code, seconds, ms = FRAME) { key('keydown', code); frames(Math.round(seconds * 1000 / ms), ms); key('keyup', code); }
  // Clicks an element by id, or the visible button whose text matches.
  function click(what) {
    let el = $(what);
    if (!el) el = [...document.querySelectorAll('button, a, [role=button]')].find(b => !b.closest('[hidden]') && b.textContent.trim().toLowerCase() === String(what).toLowerCase());
    if (!el) throw new Error(`nothing to click called "${what}"`);
    el.click();
    return el.textContent.trim();
  }
  // Types text into a field by id, as if typed (fires input and change).
  function type(id, text) {
    const el = $(id); if (!el) throw new Error(`no field #${id}`);
    el.focus(); el.value = text;
    el.dispatchEvent(new Event('input', { bubbles: true })); el.dispatchEvent(new Event('change', { bubbles: true }));
  }

  // ---------- reading the screen ----------
  // The text a person sees in an element (or the whole page).
  const text = (id) => ((id ? $(id) : document.body) || {}).textContent.replace(/\s+/g, ' ').trim();
  // Finds "undefined", "NaN" and the like in visible text, with some context.
  function slips() {
    const found = [], t = document.body.innerText || document.body.textContent;
    for (const m of t.matchAll(/\bundefined\b|\bNaN\b|\[object Object\]|\bnull\b|Infinity/g)) found.push(t.slice(Math.max(0, m.index - 40), m.index + 40).replace(/\s+/g, ' '));
    return found;
  }

  return { mem, $, frames, framesUntil, key, press, keyDown, keyUp, hold, click, type, text, slips };
})();
