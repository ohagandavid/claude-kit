'use strict';
// The scales: a loose crate weighs a tenth more, for its packing.
function weigh(crate) {
  if (crate.sealed) return crate.tons;
  return crate.tons * 1.1;
}
