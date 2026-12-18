'use strict';
// Placeholder app from the starter kit: the last script the page loads. It joins the rules
// (js/app) to the page (js/gui): a click counts and shows the count, and each frame draws.
function frame(now) {
  APP.t = now / 1000;
  draw();
  requestAnimationFrame(frame);
}

document.getElementById('count').addEventListener('click', () => { countOne(); showStatus(); });
requestAnimationFrame(frame);
