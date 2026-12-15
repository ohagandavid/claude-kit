'use strict';
// The placeholder app: counts clicks with the right plural, and greets whoever types a name.
const plural = (n, word) => `${n} ${word}${n === 1 ? '' : 's'}`;
let clicks = 0;
document.getElementById('count').addEventListener('click', () => {
  clicks += 1;
  document.getElementById('total').textContent = `Counted ${plural(clicks, 'time')}.`;
});
document.getElementById('name').addEventListener('input', (e) => {
  const name = e.target.value.trim();
  // textContent, never innerHTML: a name is user input.
  document.getElementById('greeting').textContent = name ? `Hello, ${name}!` : 'Hello!';
});
