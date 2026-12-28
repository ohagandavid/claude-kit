# __PROJECT__ tests

The high-level tests are stories: short accounts of a person using the app, written in
Gherkin and played against the real app.

```gherkin
Scenario: Several clicks are counted in the plural
  Given Ada Okafor opens the app
  When she clicks Count 3 times
  Then the page says "Counted 3 times."
```

## Running them

Run everything from the project folder, in the test container (Docker is the only thing
the host needs):

    ./docker-test.sh                  # syntax, unit tests, stories, screens photographed, coverage
    ./docker-test.sh --quick          # syntax, unit tests, stories; screens staged without pictures
    ./docker-test.sh --shots          # the screens only
    ./docker-test.sh --only home,counted
    ./docker-test.sh --story "plural" # just the stories whose scenario name matches (a regex)
    ./docker-test.sh --accept home    # make the last run's home picture its approved baseline (all: every screen)
    ./docker-test.sh --quick --coverage  # a quick run that also measures coverage (a full run does by itself)
    ./docker-test.sh --plan --quick   # say which stages a run would have, and stop

In a terminal a run lists every check. When its output goes anywhere else (a file, a pipe,
or Claude) it is quiet: one line per stage with its totals, and the full details of anything
that failed, without the steps that passed or stack frames. `--verbose` and `--quiet`
choose either way. `UNIT_TESTS="<files>"` runs just those unit test files, and
`TEST_OUT=<dir>` writes logs and reports somewhere other than `tests/out/`.

`./run-tests.sh` takes the same options outside the container, after `npm ci` (and
`npx playwright install firefox` for the screens, or `SCREEN_BROWSER=chromium
CHROMIUM_PATH=/path/to/chrome` to use a Chrome that is already installed). Exit code 0
means everything passed. Output lands in `tests/out/`: `stories.html` and `screens.html`
(Cucumber's reports, with every step), `unit.log`, one PNG per screen with a `.json`
verdict beside it, `index.html`, a contact sheet of every screen (green border = passed),
and `coverage.txt` with `coverage.json`, how much of the app the tests ran.

`./docker-test.sh` photographs the screens in Firefox and then Chromium
(`SCREEN_BROWSER="firefox chromium"`, its default; set it to one browser for just that one).
The first browser's pictures, report and contact sheet are in `tests/out/`, the second's in
`tests/out/chromium/` (its diffs in `tests/out/chromium/diffs/`), and each browser has its
own baselines. `--accept` accepts the named screens in every browser the last run used.

## Opening the live page

`node tests/serve.js` serves this checkout's page on a free port and prints the address
(`node tests/serve.js 8080` picks the port); it runs until it is stopped, and a reload shows
the last save. Playwright's MCP server, the browser Claude looks at the page with (CLAUDE.md,
section 2), needs it, because it refuses a page opened as a file. Only this machine can open
the address, and it gives out nothing but this folder's own files: none outside it, and no
hidden ones (`.git`, `.claude`). The tests do without it: their browsers are handed the
page's files straight from the folder.

## Every line of the app is tested

A full run ends with a coverage stage (`tests/coverage.js`), and **fails unless the tests ran
100% of the app's code**:

    Coverage: 100% of the app's code ran (app 100, gui 100, main.js 100); 0 functions never ran (every script: tests/out/coverage.txt)

It holds two things. All the tests together (unit tests and stories) ran every script
`index.html` loads, in full. And the unit tests alone ran, in full, the rules: the folders
that `js/README.md` does not mark as touching the page. A rule that only a story reaches is
not unit-tested. Below either, the stage names what never ran:

      js/app/counter.js: reset (line 24) never ran
      js/app/counter.js: lines not run: 24
      Coverage is below 100%: add a test for what never ran, or delete code nothing needs.

`tests/out/coverage.txt` has every script with its share, the functions no test called and
the lines holding code that never ran; `coverage.json` holds the same as data. In a terminal
the line is a table: a row per folder with its share for all the tests and for each stage alone.

- **The app's code** is every script `index.html` loads, counted in characters, leaving out
  comments and blank space. A function "never ran" when no test called it though the code
  around it ran. Both sides of an `if` or a `? :` count: the side no test took is not run.
- **Node keeps the record itself** (`NODE_V8_COVERAGE`), so no package is involved. Only tests
  that run in Node count: the screens photographed in a browser do not, which is why every
  run also stages the screens in jsdom, without pictures.
- **A full run measures by itself.** `--quick --coverage` measures a quick run and holds the
  100% too. A `--story` or `UNIT_TESTS` run measures only with `--coverage`, is marked as
  narrowed, and is not held: it ran only some tests. `--no-coverage` drops the stage.
- **The 100% is not a setting.** The answer to a gap is a test, or deleting code nothing
  needs. Lowering it, or leaving code out of the measure, is the owner's decision alone.

## Screens check themselves

Each screen's photograph is compared, pixel by pixel, with its approved baseline
(`tests/screens.js`):

- **unchanged** (at most 20 pixels differ): passes; nobody needs to look at it.
- **changed**: the screen fails, saying what share of its pixels changed and where.
  `tests/out/diffs/<name>.png` shows only the changed area, the baseline beside or above
  the new picture, with the changed pixels in red. Look at that, not the whole screen.
  If the change is meant, `--accept <name>` makes the new picture the baseline.
- **new** (no baseline yet): passes, and says so. Look at the picture once, then accept it.

Baselines are kept out of the repository (each browser and font set draws its own), in
`__project__-baselines/<browser>/` beside the work tree, so every worktree beside the main
checkout shares them. `BASELINES=<dir>` moves them; `./docker-test.sh` mounts that folder.
The contact sheet, `tests/out/index.html`, lists changed screens first.

## What a screen shows

A screen story can say what its screen should show, and a small local vision model
(Moondream 2) checks it, so nobody has to open the picture:

    Then the screen reads cleanly
    And the screen shows "a button labelled Count"
    And the screen shows "the words Nothing counted yet"

The step only notes the claim. After the run `tests/vision.js` puts each claim to the model
as "Is there <claim> in this image?", using the first browser's photograph. A model this
small says "yes" to nearly everything, so its words are ignored: a claim passes when the
model's probability for "yes" is at least 0.9 (`LOOKS_MIN`). On the placeholder app's
screens, true claims score 0.92 to 0.98 and false ones 0.46 to 0.87. That is a thin margin,
so write claims about things the screen shows plainly (words, buttons, headings, a row of
circles), and treat a failed claim as "look at this one", not as proof of a bug. Each
claim's score is in `tests/out/<screen>.json` under `vision`.

Answers are cached by picture and claim in `../__project__-baselines/looks-cache.json`, so
an unchanged screen is never asked again. A new picture takes about 15 to 35 s on a CPU,
and about a second for each more claim about it.

The model is served by llama.cpp's `llama-server` on `http://127.0.0.1:8090`
(`LOOKS_URL` to move it); `./looks-server.sh` (in the project folder) downloads and starts it.
`./docker-test.sh` runs the check on the host after the container, since the container has
no network, and `./run-tests.sh` runs it itself. With no server running, the check is
skipped and says so; `LOOKS=off` skips it on purpose.

## The canvas notices slips

In jsdom the canvas draws nothing, but it notes every call that would draw a mistake: a
number that is NaN or Infinity, a circle or gradient with a negative radius (a real browser
throws on those), and text or colours reading "undefined", "NaN" and the like. Any story
whose page noted one fails, naming the call (`arc: argument 0 is NaN`). So every story
checks what the app draws, not only the photographed screens.

Runs are reproducible: `TEST_SEED=n` changes the app's randomness. Tag a scenario `@wip` to
keep it out of normal runs while it is being written.

## The libraries

| Library | Job |
| --- | --- |
| [Cucumber](https://github.com/cucumber/cucumber-js) (`@cucumber/cucumber`) | Runs the stories in `tests/stories/*.feature` |
| [jsdom](https://github.com/jsdom/jsdom) | A standard DOM in Node: `index.html` is parsed for real and its scripts run in order |
| [Playwright](https://playwright.dev) | Drives a headless browser for the screens and photographs them |
| [acorn](https://github.com/acornjs/acorn) and `acorn-walk` | Read the app's scripts as a plan (`tests/layout.js`), to hold the folders to the map in `js/README.md` |
| [pixelmatch](https://github.com/mapbox/pixelmatch) and [pngjs](https://github.com/pngjs/pngjs) | Compare each screen with its approved baseline |
| `node:test` and `node:assert` | Node's own test runner, for the unit tests in `tests/unit/` |
| Node's `NODE_V8_COVERAGE` | Node's own record of the code each test ran, read by `tests/coverage.js` |

Versions are pinned in `package-lock.json`.

## How a story plays the app

`tests/harness.js` loads the app into jsdom. It stubs only what jsdom lacks: canvas drawing
accepts any call, and the clock stands still until a test runs frames.
`requestAnimationFrame` queues the app's loop, and `__frames(n)` runs it n times.
`Math.random` is seeded, so a story plays out the same way every time. The browser gets the
same clock and seed, so a screen looks the same on every run.

Each scenario gets a fresh page. Step definitions in `tests/stories/steps/` reach into it
with `this.play(fn, ...args)`. The source of `fn` runs inside the page, next to the app's
globals, and the arguments and result travel as JSON. Helpers for using the app like a
person live in the page as `STORY` (`tests/stories/page/story.js`):

- `press`, `keyDown`, `keyUp`, `hold`, `click`, `type`: keys, buttons and text boxes.
- `frames`, `framesUntil`: time.
- `text`, `slips`: what the screen says, and "undefined", "NaN" and the like on it.

## Adding a story

1. Write it in a `.feature` file in `tests/stories/`. Name the person it follows ("Given
   Ada Okafor opens the app"), then say what happens, in the words a user would use.
2. Run it: `./docker-test.sh --story "<scenario name>"`. Cucumber prints a ready-to-fill
   snippet for every step it doesn't know yet.
3. Add the missing steps to the file in `tests/stories/steps/` that fits, or a new one.
   Steps use the app through `this.play()` and check with `node:assert`.

These words are already understood (`tests/stories/support/params.js`):

| Word | Matches |
| --- | --- |
| `{person}` | The person's name, full or first, or a pronoun: she, he, they |
| `{amount}` | A number, commas allowed |
| `{key}` | A key, such as Escape, Enter, W or 2 |

A name that is not the story's person is caught as a mistake.

## Adding a screen

Add a scenario to `tests/stories/screens.feature` with a tag that names the picture
(`@settings`), set the scene, and end with `Then the screen reads cleanly`. To use another
window size, start with `Given a 420 by 860 pixel window`. The picture lands in
`tests/out/<tag>.png`, where `docs/design.md` can show it.

## Adding a unit test

**Code is not done until it has unit tests.** Every function you add or change gets a unit
test in a `*.test.js` file in `tests/unit/`, written with the code, not after it. The
coverage stage fails a full run that leaves any of it unrun.

A unit test loads only the part of the app it is about. `part('app')` gives that folder and
the folders its row in `js/README.md` may build on, in a bare JavaScript context with no
page; `g.run(code)` evaluates code there, and `g.play(fn, ...args)` runs a function there. So
a failing test points at its own part, and nothing in the GUI can cause the failure or hide it.

```js
const test = require('node:test'), assert = require('node:assert/strict');
const { part } = require('../harness');

test('two counts read in the plural', () => {
  const g = part('app');            // the rules, and no page
  g.run('countOne(); countOne()');
  assert.equal(g.run('status()'), 'Counted 2 times.');
});
```

| Unit tests | Loads | What they check |
| --- | --- | --- |
| `rules-counter.test.js` | `part('app')` | One test for each rule of the counter (see below) |
| `gui-counter.test.js` | the whole page | The GUI itself: the Count button, the status line, the canvas |
| `harness.test.js` | the whole page | The harness: the canvas's slip notes, and a part on its own |
| `vision.test.js` | nothing of the app | The looks check's own arithmetic |

Only a test of the GUI itself (a button, a panel, a setting the browser remembers) loads the
whole page, with `load()`, and its file is named `gui-<subject>.test.js`. The story
`tests/stories/one-part-at-a-time.feature` fails a run in which any other file of unit tests
loads the whole page. `UNIT_TESTS=tests/unit/rules-counter.test.js ./docker-test.sh --quick`
runs one file's tests.

### A rule with a number in it

A rule of the app with a number in it (how many beads to a row, what a thing costs, when a
timer runs out) gets a unit test of its own, named for the rule in a plain sentence that
holds the number:

```js
const { part, rules } = require('../rules');
const rule = rules('app');   // each test is handed a fresh part('app')

rule('There is one bead more than the count, and the beads start again after 12 to a row', g => {
  // ...
});
```

It goes in the rules file for its subject, `tests/unit/rules-<subject>.test.js`. The story
`rules-one-at-a-time.feature` lists every rule, and fails if a rule has no passing test of
exactly that name, if a rules file holds a test the story does not list, or if a rules file
has no scenario there. So a new rule means a new line in the story, and a test whose title is
that line. Check each number in one test only, so that a wrong number fails the test named
for its rule and no other.

The story's last scenario proves that: it runs a rules file on a copy of the app with one
number changed as it loads (`tests/rules.js`), and expects exactly one test to fail. To try a
number by hand:

    RULES_EDIT='[{"file":"js/app/counter.js","from":"% 12","to":"% 10"}]' \
      node --test tests/unit/rules-counter.test.js
