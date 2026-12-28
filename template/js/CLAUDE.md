# __PROJECT__: working rules for Claude

**Project type: JavaScript/HTML** (a browser app in plain HTML/CSS/JS, no build step),
started from the Claude starter kit.

Several Claude sessions may work on this repo at the same time, locally or in the cloud.
Every request follows the same workflow so they never collide and the owner always gets
the same kind of result. The main session conducts it with a team of subagents
("The orchestra", at the end): it hands each step to the agent named there.

## The code has a plan: read it before adding to it

- [`js/README.md`](js/README.md) is the map of the code: a folder for each part of the app,
  what each may build on, and which may touch the page. Read it before you add a script or a
  new kind of thing, and put the code where it says. A script may use only its own folder
  and the folders before it that its row names; only the part that shows the page touches
  the page; no script is longer than 300 lines. A new part of the app is a new row in the map.
- `tests/stories/a-place-for-everything.feature` fails any run that breaks the plan, and
  `./docker-test.sh node tests/layout.js` lists what breaks it.

## Unit tests: no code without them

- **Code is not done until it has unit tests.** Every function you add or change gets a unit
  test in `tests/unit/`, written with the code, in the same commit. A story passing is not
  enough: stories say what a user sees, unit tests hold each function and each number.
- **A rule with a number in it** (how many, how much, how long) gets a test of its own in
  `tests/unit/rules-<subject>.test.js`, named for the rule in a plain sentence that holds the
  number, and a line of the same words in `tests/stories/rules-one-at-a-time.feature`. Check
  each number in one test only.
- **A unit test loads only the part it is about**, with `part('<folder>')` and no page. Only
  a test of the GUI itself loads the whole page, in a file named `gui-<subject>.test.js`
  (`tests/stories/one-part-at-a-time.feature` fails any other that does).
- **A full run fails below 100% coverage.** It ends with a `Coverage` line: all the tests
  together must have run 100% of every script the page loads, and the unit tests alone 100%
  of the rules (the folders `js/README.md` does not mark as touching the page). When it
  fails it names what never ran; `tests/out/coverage.txt` has every script's functions and
  lines that no test ran. The answer to a gap is a test, or deleting code nothing needs.
  `./docker-test.sh --quick --coverage` checks it without the photographs.
- **Never lower the 100%, and never leave code out of the measure**, without the owner's
  OK: not in `tests/coverage.js`, not in `run-tests.sh`, not with `--no-coverage` on the run
  you hand back. If some code truly cannot be run by a test, stop and ask.
- `tests/README.md`, "Adding a unit test", has the how, with examples.

## 0. The request workflow

**Every request runs through the `/story-first-request` skill.** The main session loads it
before anything else, for every feature, change or fix, however small, and keeps to it until
the request is merged. The skill and this section are one loop: the skill conducts it (the
order, and the stops for the owner), and the steps below have this project type's commands.
A subagent or a swarm worker with one task of a plan carries on with that task.

1. **Branch.** Every request gets its own branch from `main` (and, locally, its own
   worktree; see section 1). Name it after the request: `git worktree add
   ../__project__-<task> -b <task> main`.
2. **Story first.** Before any code, write the request as a Gherkin story in
   `tests/stories/<task>.feature` (or a screen in `tests/stories/screens.feature`), in the
   words a user would use. Show it to the owner and **wait for their OK**. Commit it on
   the branch as "Story: <name> (awaiting approval)". This is the first half of `/story-first-request`.
3. **Implement** until the story and everything else passes: `./docker-test.sh --story
   <regex>` while working, `./docker-test.sh --quick` after each change. Write the unit
   tests with the code ("Unit tests", below): a change without them is not done.
4. **Full run.** `./docker-test.sh` (no options) must exit 0 before you hand anything back.
5. **Design doc.** Regenerate it (section 4) so it matches the build; the owner prefers
   OpenDocument (`.odt`) over Word or PDF.
6. **Merge to `main` locally**, re-run the full tests there.
7. **Publish an artifact** of the app in claude.ai for the owner to try (leave out the
   files listed in section 5).
8. **Push only after the owner says so.** Pushing `main` may deploy (GitHub Pages).
   The `/ship-it` skill, the finish of `/story-first-request`, does steps 4 to 7.

Who does each step: `story-writer` (2), `planner`, then `unit-tester` and `implementer`,
`designer`, or the swarm scripts (3), `test-runner` (3, 4, 6), `screen-describer` for changed
screens, `reviewer` before every merge, `doc-writer` (5), `shipper` for the commit, the
artifact's files and, on the owner's word, the push (7, 8). The main session keeps steps 1 and
6, every merge, `--accept`, and every word to the owner. Each agent's model and effort are in
the orchestra's table (section 7), which `.claude/check-agents.sh` holds to the agents.

## 1. One task = one git worktree + branch

- Start each task in its own worktree beside the main checkout, on a new branch from
  `main` (or the EnterWorktree tool / `claude --worktree`), then work only inside it.
  In a cloud session the container is already private to the task: a branch is enough.
- Never edit files in another worktree or in the main checkout itself unless asked:
  another session may own it. `git worktree list` shows what exists.
- Never use bare `git stash` / `git stash pop`: the stash is shared between worktrees.
  Set work aside with a WIP commit instead.
- To hand unpushed work to another session, write a bundle:
  `git bundle create <shared-folder>/<task>.bundle origin/main..<task>`.

## 2. Test in Docker, not on the host

- Run tests with `./docker-test.sh` (same options as `run-tests.sh`: `--quick`,
  `--shots`, `--only a,b`, `--story <regex>`, `--accept a,b|all`, `--coverage`). It builds the image from
  `.devcontainer/Dockerfile` on first use and mounts only the current worktree, with no
  network, so parallel worktrees can test at once. It photographs the screens in both
  Firefox (`tests/out/`) and Chromium (`tests/out/chromium/`); `SCREEN_BROWSER=firefox
  ./docker-test.sh ...` for just one while iterating on a look.
- `--quick` after each change (`--story <regex>` while working on one story); the full run
  before every commit you hand back. Exit code 0 = all passed.
- **Save tokens on output.** A run you start is quiet (one line of totals per stage, and the
  full details of anything that failed); don't add `--verbose` unless a failure needs it.
  Every check is still in `tests/out/` (`unit.log`, `stories.html`).
- **Save tokens on pictures.** Screens are compared with approved baselines
  (`../__project__-baselines/<browser>/`, shared by all worktrees, outside the repo). An
  unchanged screen needs no look. For a changed one, open only `tests/out/diffs/<name>.png`
  (the changed area, baseline first, changes in red); if the change is meant,
  `./docker-test.sh --accept <name>` (accepts it in each browser). When a screen changed in
  both browsers, open only Firefox's diff; open `tests/out/chromium/diffs/<name>.png` only
  when Chromium alone changed. Look once at a new screen that has no claims (below), then
  accept it. When many screens change at once (a shared look such as a font or
  background), open one or two diffs and judge the rest from the `change` share and box in `tests/out/<name>.json`.
  Never open all the screenshots to make a first set of baselines: accept them with
  `--accept all` after one or two spot checks. In a request with subagents, hand the changed
  screens' names to the `screen-describer` (`.claude/orchestra.md`, step 7) instead of
  opening the diffs yourself; the `--accept` stays yours.
- **Let the local model look first.** A screen story can end with `And the screen shows
  "<what>"`, which a local vision model checks after the run (`tests/README.md`, "What a
  screen shows"). Give every new screen two or three such claims. A screen whose claims
  pass needs no look from you even when it is new: accept it. Open a picture only when a
  claim fails, or when the run says the looks were skipped.
- The canvas in every jsdom story notes drawing slips (NaN or Infinity numbers, negative
  radii, text reading "undefined"), and the story fails naming the call, so a drawing bug
  shows up as one line of text rather than a picture to inspect.
- **No Docker image possible?** (cloud sessions often can't reach Debian's mirrors.) Run
  on the host instead: `npm ci`, then `SCREEN_BROWSER=chromium
  CHROMIUM_PATH=/opt/pw-browsers/chromium ./run-tests.sh` (`/usr/bin/chromium` is found
  without `CHROMIUM_PATH`). Say in your reply that you did. A Chrome that isn't
  Playwright's own keeps its baselines in `chromium-host/`, apart from Docker's.
- **Looking at the live page.** Playwright's MCP server (`.mcp.json`, headless Chromium)
  opens a page, reads it and clicks through it between test runs. It refuses a page opened
  as a file: `node tests/serve.js` serves this checkout's page on a free port, to this
  machine only, and prints the address. The main session and the `designer` have its tools,
  and using them asks the owner nothing, except `browser_run_code_unsafe`, which can run any
  code on this machine. Open only the project's own page with it: nothing enforces that but
  you. It needs its own browser build, fetched once per machine (about 170 MB):
  `npx @playwright/mcp@0.0.87 install-browser chrome-for-testing`.
  If the server says the browser is not installed, run that; the settings allow it.
- **Look an API up before you guess at it.** The Context7 server (`.mcp.json`) has the
  documentation of the libraries in `package.json`, such as Cucumber, Playwright and jsdom:
  resolve the library, then ask about the version `package.json` pins. What the project's
  code already shows needs no lookup. When you also have the tools of the owner's Context7
  connector, use this server's, `mcp__context7__*`: only those run without a question. The
  rule `.claude/rules/context7.md` and the skill `context7-mcp` are Context7's own words and
  stay as they are; where they say something else, this file wins.
- **Signing in to Context7 is the owner's.** The server is Context7's own, and it answers
  only someone who has signed in. The owner does that once on each machine: open the project
  in Claude Code, type `/mcp`, choose context7, then "Authenticate". On a machine without a
  browser: open the project in Claude Code once, leave it, and run
  `claude mcp login context7` in its folder. The sign-in covers every project and swarm
  worker on that machine, and it can run out. Never sign in yourself, and never ask for a
  key or a password. Where nobody has signed in, Claude Code may offer you two tools that
  start it, `mcp__context7__authenticate` and `mcp__context7__complete_authentication`: leave
  them alone.
- **What a lookup sends.** Context7's service gets the library's name and your question,
  word for word, and nobody is asked first. Lookups are made, and counted, under the account
  that signed in, and every session connects to Context7 when it starts, before anything is
  looked up. So keep the question general: none of this project's code, no key or password,
  and nobody's name goes in it. The same holds for whatever other tools the owner has turned
  on at Context7, such as the one that sends it feedback. Nothing enforces that but you.
- **Switching Context7 off.** The owner moves `context7` from `enabledMcpjsonServers` to
  `disabledMcpjsonServers` in `.claude/settings.json`. Taking it out of the first list is not
  enough: a headless session connects to it anyway. The agents then work on without it.
- **No Context7 tools in your list?** Where nobody has signed in, or the sign-in has run
  out, say in one line that Context7 needs the owner to sign in, and work on. Say nothing
  when your `tools:` line leaves Context7 out, or when the owner has switched it off: you are
  meant to be without it. A cloud session that does not start the project's servers has
  Context7 only through the Context7 connector, which the owner connects once on claude.ai.
  Nobody can sign in from a cloud session. Without Context7, or when it does not answer, read
  the library as it is installed in the project (`node_modules/`, after `npm ci`), or say that
  you are guessing. Never say an API was looked up when it was not.
- New feature → new story in `tests/stories/*.feature` (see `tests/README.md`), and unit
  tests for every function it adds ("Unit tests", above).
- If a tool is missing from the container, add it to `.devcontainer/Dockerfile`, and an
  npm package to `package.json` with `package-lock.json` (the image tag follows those
  files' hash, so it rebuilds automatically).
- **Docker work is done with Docker's own skills** (the plugin `docker-skills`, from
  github.com/docker/skills, which `.claude/settings.json` asks for). Load the skill with the
  Skill tool before the work, not after:

  | Docker work | Skill to load first |
  | --- | --- |
  | Changing the test image (`.devcontainer/Dockerfile`, `.dockerignore`) or how `docker-test.sh` runs it | `docker-build-strategies` |
  | Putting something new into Docker: a first Dockerfile, a database, another service | `docker-project-foundations` |
  | Writing or changing a `compose.yaml` | `docker-compose-patterns` |
  | Any Docker command that deletes, kills or resets | `docker-destructive-guardrails` |

  A plain test run (`./docker-test.sh`) needs no skill. Where a Docker file differs from a
  skill's rule on purpose, a comment beside the line says why: keep the comment, or change
  the line and the comment together.
- **No `docker-skills` skill in your list?** Tell the owner the skills are missing, with the
  two commands that fetch them, once per machine: `claude plugin marketplace add
  docker/skills`, then `claude plugin install docker-skills@docker`. (An owner who has turned
  the plugin on in claude.ai has it already, in cloud sessions and in the terminal, and needs
  neither.) Installing is the owner's step: don't run them yourself. Then go on with care,
  and never say a skill was used when it was not.
- **A Docker command that deletes asks the owner first.** The settings make Claude Code ask,
  in every permission mode, before `docker system prune` and every other `prune`, `docker
  rm`, `rmi`, `kill`, `image rm`, `container rm`, `volume rm`, `network rm`, `buildx rm`,
  `context rm`, and `docker compose down` and `rm`. Before you ask, say exactly what will be
  lost, as the `docker-destructive-guardrails` skill has it. Never clean Docker up to make a
  test run start: `./docker-test.sh` removes its own container when the run ends, and
  nothing else of Docker's is yours to remove.

## 3. Commit on the branch; ask before anything leaves the machine

- Commit finished, tested work on the task branch. Commit only your own task's files.
- Do not push, and do not merge into `main`, unless the owner asks. When asked to merge:
  merge the branch into `main`, re-run `./docker-test.sh` there, then remove the worktree
  (`git worktree remove`) and delete the branch.
- If a hook insists on a particular commit identity (cloud sessions sign commits as
  Claude), set it repo-locally with `git config user.name/user.email`, never globally.
- **Relative paths only.** What is committed may be pushed, and a plan may be published as
  GitHub issues. Never write where something sits on this machine: not the folder this
  project sits in, not a home folder. Name a file from the project's top folder
  (`docs/plans/<task>.md`) and a folder beside the project as `../<folder>/` (every worktree
  sits beside the main checkout, so it works in each); where prose must speak of a home
  folder, write `~`. This holds for plans (`owns`, `reads`, the contract, prompts, the
  spec), docs, comments and commit messages; a path that is the same on every machine
  (`/usr/bin/chromium`, one inside the Docker image) is not meant. The swarm scripts and
  `./plan-issues.sh` stop on a plan that names a file by an absolute path (`/...`, `~/...`,
  a drive letter), or whose words or spec name the folder this project sits in or the home
  folder, and say which.

## 4. The design document

- `docs/design.md` is the source: plain Markdown (headings, paragraphs, `-` bullets,
  `|` tables, `![caption](tests/out/<screen>.png)` pictures, `**bold**`, `*italic*`,
  `` `code` ``). Keep it describing what the build actually does, in present tense.
- `{{name}}` placeholders are filled in at build time: `{{date}}`, `{{unitTests}}`,
  `{{coverage}}`, `{{stories}}`, `{{screens}}`, plus anything `docs/design-data.js` exports (it may load
  the app through `tests/harness.js` and read its real data, so numbers never go stale).
- Build: `./docker-test.sh node docs/make-design-doc.js` after a full run (it embeds the
  screenshots and refuses any whose screen story failed). It writes
  `docs/<Project-Name>-design.fodt`, and an `.odt` when LibreOffice (`soffice`) is present;
  otherwise convert on the host:
  `soffice --headless --convert-to odt --outdir docs docs/*-design.fodt`.

## 5. Publishing the app as an artifact

- Publish only what the app needs to run. Leave out `tests/`, `docs/`, `.devcontainer/`,
  `.claude/`, `docker-test.sh`, `run-tests.sh`, `swarm.sh`, `review-swarm.sh`, `plan-issues.sh`,
  `cucumber.js`, `package*.json`, `js/README.md`, and `CLAUDE.md`.
- Republish the existing artifact (its link is in project memory) rather than creating a
  new one, unless the owner wants a separate copy to compare.

## 6. Style

- Plain HTML/CSS/JS with no build step unless the owner chooses otherwise.
- Comments say why, in full sentences. Player- or user-facing text gets the same care as
  code: no "undefined", "NaN" or "[object Object]" may ever reach the screen (the screen
  stories check this).

## 7. The orchestra

@.claude/orchestra.md
