'use strict';
// Placeholder app from the starter kit: a counter and an animated canvas. Replace it.
// State lives in globals (APP) so stories and unit tests can read it directly.
var APP = { count: 0, t: 0 };

function plural(n, word) { return `${n} ${word}${n === 1 ? '' : 's'}`; }

function count() {
  APP.count += 1;
  document.getElementById('status').textContent = `Counted ${plural(APP.count, 'time')}.`;
}

function frame(now) {
  APP.t = now / 1000;
  const c = document.getElementById('view'), g = c.getContext('2d');
  g.clearRect(0, 0, c.width, c.height);
  for (let i = 0; i <= APP.count % 12; i++) {
    const x = 40 + i * 36, y = 80 + Math.sin(APP.t * 2 + i) * 40;
    g.fillStyle = `hsl(${(i * 30 + APP.t * 40) % 360} 70% 60%)`;
    g.beginPath(); g.arc(x, y, 12, 0, Math.PI * 2); g.fill();
  }
  requestAnimationFrame(frame);
}

document.getElementById('count').addEventListener('click', count);
requestAnimationFrame(frame);
