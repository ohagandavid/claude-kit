'use strict';
// The hold: crates stowed, and crates thrown overboard.
const HOLD = [];
function stow(crate) { HOLD.push(crate); return HOLD.length; }
function jettison() {
  return HOLD.pop();
}
