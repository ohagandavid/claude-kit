'use strict';
// Words the stories use, turned into values the app understands. Add a parameter type
// whenever several steps share a kind of word (a product, a menu, a unit of time).
const { defineParameterType } = require('@cucumber/cucumber');

// The person a story follows: a name ("Ada", "Ada Okafor") or a pronoun. The first step
// that names them sets this.cast; any other name later in the story is caught as a mistake.
defineParameterType({
  name: 'person',
  regexp: /[A-Z][a-z]+(?: [A-Z][a-z]+)?|she|he|they|her|him|them/,
  transformer(s) {
    if (this && this.cast && /^[A-Z]/.test(s) && !this.cast.names.includes(s)) throw new Error(`"${s}" is not in this story: it follows ${this.cast.names[0]}`);
    return s;
  }
});

// Amounts like 12,345 or 1,000,000.
defineParameterType({ name: 'amount', regexp: /\d{1,3}(?:,\d{3})+|\d+/, transformer: s => +s.replace(/,/g, '') });

// Keys as a person names them: "Escape", "Enter", "W", "2", "Space".
const CODES = { Escape: 'Escape', Enter: 'Enter', Space: 'Space', Tab: 'Tab', Shift: 'ShiftLeft' };
defineParameterType({
  name: 'key', regexp: /Escape|Enter|Space|Tab|Shift|[A-Z]|[0-9]/,
  transformer: s => CODES[s] || (/[0-9]/.test(s) ? 'Digit' + s : 'Key' + s)
});
