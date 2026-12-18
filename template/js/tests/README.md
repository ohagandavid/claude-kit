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

    ./docker-test.sh                  # syntax, unit tests, stories, screens photographed
    ./docker-test.sh --quick          # syntax, unit tests, stories; screens staged without pictures
    ./docker-test.sh --shots          # the screens only
    ./docker-test.sh --only home,counted
    ./docker-test.sh --story "plural" # just the stories whose scenario name matches (a regex)
    ./docker-test.sh --accept home    # make the last run's home picture its approved baseline (all: every screen)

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
verdict beside it, and `index.html`, a contact sheet of every screen (green border = passed).

`./docker-test.sh` photographs the screens in Firefox and then Chromium
(`SCREEN_BROWSER="firefox chromium"`, its default; set it to one browser for just that one).
The first browser's pictures, report and contact sheet are in `tests/out/`, the second's in
`tests/out/chromium/` (its diffs in `tests/out/chromium/diffs/`), and each browser has its
own baselines. `--accept` accepts the named screens in every browser the last run used.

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
| `node:test` and `node:assert` | Node's own test runner, for the low-level invariants in `tests/unit/` |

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

Some checks are about the code rather than a person's story, such as an invariant over
every item in a table. Put those in a `*.test.js` file in `tests/unit/`. There, `load()`
gives a fresh app, `g.run(code)` evaluates code in it, and `g.play(fn, ...args)` runs a
function in it.
