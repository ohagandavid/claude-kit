'use strict';
// Cucumber profiles for the stories in tests/stories (run by ./run-tests.sh):
//   stories  every story in jsdom; screens included (staged and checked, no pictures)
//   screens  the @screen stories in a headless browser, photographed into tests/out/
const common = {
  paths: ['tests/stories/**/*.feature'],
  require: ['tests/stories/support/**/*.js', 'tests/stories/steps/**/*.js'],
  strict: true,
  formatOptions: { snippetInterface: 'async-await' }
};
// the screens' report goes beside their pictures (tests/out/<browser>/ for a second browser)
const out = name => ['./tests/stories/formatter.js',
  `html:${(name === 'screens' && process.env.SHOTS_OUT) || process.env.TEST_OUT || 'tests/out'}/${name}.html`];
// one worker per spare CPU; browser workers are heavier, so at most three of those
const workers = Math.max(1, Math.min(6, require('os').availableParallelism() - 1));
const engine = (process.env.SCREEN_BROWSER || 'firefox').split(/[ ,]+/)[0]; // run-tests.sh runs each of a list in turn

module.exports = {
  default: { ...common, format: out('stories'), parallel: workers },
  stories: { ...common, format: out('stories'), parallel: workers },
  screens: { ...common, tags: '@screen', format: out('screens'), worldParameters: { engine }, parallel: Math.min(workers, 3) }
};
