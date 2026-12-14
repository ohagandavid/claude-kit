# Claude starter kit

Dotfiles and scaffolding distilled from Lightlag, so a new project with Claude starts with
the same habits on day one: a branch per request, a Gherkin story approved before any code,
tests in Docker with screenshots, a generated OpenDocument design doc, a local merge and an
artifact to try, and nothing pushed without the owner's say-so. Nothing in it is specific to
Lightlag or to games.

## Use it

    ./init.sh ~/code/my-app "My App"
    cd ~/code/my-app && ./docker-test.sh

`init.sh` copies `template/` into the folder (new, or an existing repo: it never overwrites
a file, it lists the ones it skipped), puts the project's name in, and starts a git repo if
there isn't one. Then paste `PROJECT-INSTRUCTIONS.md` into the new claude.ai project's
instructions. The template carries a tiny placeholder app (a counter) whose story, screens,
unit tests and design doc all pass, so the pipeline is proven before the first real request;
replace it story first.

## Built to keep Claude's token use down

- Test output Claude reads is quiet: a passing full run is about 5 lines instead of hundreds.
- Unchanged screens are never opened; a changed one is read as a small cropped diff.
- A local vision model checks what each screen shows, so Claude opens a picture only when
  that check fails.
- Drawing bugs come back as one line of text (`arc: argument 0 is NaN`), not a picture.

`template/looks-server.sh [dir]` (copied to the project root) sets up and serves the local vision model the screen checks use
(llama.cpp's Vulkan build and Moondream 2, about 4.5 GB in `dir`, default `~/llm`), on
`127.0.0.1:8090`. Without it the screen checks are skipped and Claude looks itself.

## What's in the template

| File | Job |
| --- | --- |
| `CLAUDE.md` | The working rules: request workflow, worktree per task, Docker tests and the cloud fallback, commit/merge/push rules, design doc, what an artifact leaves out |
| `.claude/settings.json` | Lets Claude run the tests, node and everyday git without asking; asks before `git push`, `reset --hard` and `branch -D`; blocks bare `git stash` and force-pushes |
| `.claude/skills/story-first/` | `/story-first`: make the branch, write the story, commit it, stop for approval |
| `.claude/skills/ship-it/` | `/ship-it`: full run, design doc, merge to main locally, publish the artifact, ask before pushing |
| `.devcontainer/` | Debian 13 + Node + pinned Cucumber/jsdom/Playwright + Firefox and Chromium (headless shell); also opens as a VS Code dev container |
| `docker-test.sh` | Runs the tests in that image, screens in both Firefox and Chromium (`SCREEN_BROWSER=firefox` for one), network off, mounting only the current worktree (parallel worktrees can test at once); the image tag follows the Dockerfile and lockfile |
| `run-tests.sh` | Syntax check, unit tests, stories, screens and a contact sheet; `--quick`, `--shots`, `--only`, `--story`, `--accept`. Quiet (failures and totals only) when Claude runs it, `--verbose` to see every check. `SCREEN_BROWSER=chromium` (or a list, `"firefox chromium"`) picks the browsers; without Playwright's Chromium it uses `CHROMIUM_PATH` or `/usr/bin/chromium` (cloud sessions, the host) |
| `tests/vision.js` | The looks: `Then the screen shows "..."` claims checked after the run by Moondream 2 (a local vision model) through the probability of "yes", cached per picture; run on the host by `docker-test.sh`, skipped (and said so) without a model server |
| `looks-server.sh` | Sets up and serves the local vision model for the looks (llama.cpp's Vulkan build and Moondream 2, about 4.5 GB in `~/llm`, `LOOKS_DIR` to move it) on `127.0.0.1:8090`; loopback only, CPU if the GPU isn't usable |
| `tests/screens.js` | Screen baselines with pixelmatch: an unchanged screen passes unseen, a changed one fails with a small cropped before/after diff, `--accept <name|all>` approves. Baselines live outside the repo in `../<slug>-baselines/<browser>/` |
| `cucumber.js`, `tests/` | The story system: `harness.js` loads `index.html` into jsdom with a seeded `Math.random` and a frozen clock; `world.js` runs each scenario in jsdom or a headless browser; the jsdom canvas notes drawing slips (NaN, Infinity, negative radii, "undefined" text) and fails the story; `page/story.js` has click/press/type/frames helpers; `params.js` the shared words; `formatter.js` one line per scenario; `tests/README.md` explains it all |
| `docs/design.md` → `docs/make-design-doc.js` | Markdown design doc with `{{placeholders}}` (test counts, date, and live values from `docs/design-data.js`) and screenshots, turned into a styled `.odt` (via `soffice`) |
| `.gitignore`, `.dockerignore`, `.nojekyll` | Test output, node_modules, the intermediate .fodt; `.nojekyll` so GitHub Pages serves the repo as-is |
| `index.html`, `js/main.js`, `style.css` | The placeholder app |

## Assumptions to revisit per project

- A browser app in plain HTML/JS with no build step, served from `index.html`. For another
  kind of project keep `CLAUDE.md`, `.claude/`, the Docker pattern and the doc generator,
  and swap the harness for one that drives your app.
- Screens are photographed in Firefox and Chromium in Docker (the owner's machines), each
  against its own baselines; the second browser's results are in `tests/out/chromium/`.
  Cloud sessions usually can't build the image (Debian's mirrors are blocked) or download
  Firefox, so `CLAUDE.md` tells Claude to run on the host with the preinstalled Chromium
  instead and to say it did.
- Commit identity is left to the environment. Cloud sessions require commits signed as
  Claude, which `CLAUDE.md` says to set repo-locally.
