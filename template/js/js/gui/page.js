'use strict';
// Placeholder app from the starter kit: what the user sees. This folder and js/main.js are the
// only code that touches the page; it holds no rules, only how the rules' answers are shown.
function showStatus() { document.getElementById('status').textContent = status(); }

function draw() {
  const c = document.getElementById('view'), g = c.getContext('2d');
  g.clearRect(0, 0, c.width, c.height);
  for (const b of beads()) {
    g.fillStyle = `hsl(${b.hue} 70% 60%)`;
    g.beginPath(); g.arc(b.x, b.y, 12, 0, Math.PI * 2); g.fill();
  }
}
