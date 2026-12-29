# Claude starter kit

Dotfiles and scaffolding distilled from Lightlag, so a new project with Claude starts with
the same habits on day one: a branch per request, a Gherkin story approved before any code,
tests in Docker with screenshots, a generated OpenDocument design doc, a local merge and an
artifact to try, and nothing pushed without the owner's say-so. Nothing in it is specific to
Lightlag or to games.

To change the kit itself when you are not its owner, as a person or as the LLM a person uses:
a story first, which the kit's owner OKs before any code is written, then a pull request,
which the owner merges. [AGENTS.md](AGENTS.md) has the steps.

## Use it

    git clone https://github.com/ohagandavid/claude-kit
    cd claude-kit
    ./init.sh --list-types                        # js    JavaScript/HTML in the browser, no build step
                                                  # java  Java 21 web app, Gradle, Playwright and Cucumber-JVM
    ./init.sh --type js ~/code/my-app "My App"
    ./init.sh --type java ~/code/orchestra-demo "Orchestra Demo"   # package orchestra.demo
    cd ~/code/my-app && ./docker-test.sh

`init.sh` copies `template/common/` and then `template/<type>/` into the folder (new, or an
existing repo: it never overwrites a file, it lists the ones it skipped), puts the project's
name in (`__PROJECT__` the name, `__project__` the slug, `__package__` and `__pkgpath__` a
Java package made from the slug, in text and in paths), and starts a git repo if there isn't one. Without `--type` it asks in a terminal
and makes a `js` project when nobody can answer (a script). Then paste `PROJECT-INSTRUCTIONS.md` into the new claude.ai project's
instructions. The template carries a tiny placeholder app (a counter) whose story, screens,
unit tests and design doc all pass, so the pipeline is proven before the first real request;
replace it story first.

`./test-kit.sh` tests the kit itself, with a stand-in for Claude Code, so nothing costs (a
few real Gradle runs included; `--no-gradle` skips them, `--full` also makes a project of each type and runs its full Docker test run, runs two Java worktrees' Docker tests at once, has each type's Playwright MCP server open a page (a js project's own, served by its own command) and finds Context7's server asking for a sign-in, `--live` also runs two real Claude Code sessions on Haiku, 40 to 50 cents, to check where a subagent's worktree starts, what the hooks are sent, that an implementer can look a library up (on a machine that is signed in to Context7), that Claude Code warns a run in a folder nobody has trusted, and that a request is met with the `/story-first-request` skill, `--live-planner` has the real planner plan an approved story in a scratch project, about a dollar on Opus, on the planner's own model or, with `PLANNER_MODEL=<id>`, on a model being tried for the job).
It works in a scratch folder that it makes itself and, when it ends, removes that folder and no
other, whatever the machine's `TMP` names.
GitHub runs `./test-kit.sh` on every push and every pull request
(`.github/workflows/test-kit.yml`: Ubuntu, Java 21, the Gradle runs included, read-only and
with no secrets): a failing test fails the check, and the run's summary lists each `FAIL`
line. `--full` and `--live` run only on a machine with Docker and Claude Code.
`--live-planner` runs only on a machine with Claude Code.

## An orchestra in a box

Every new project comes with its Claude Code setup filled in, so the main session conducts
a team instead of doing everything itself (`.claude/orchestra.md` is the conductor's guide,
imported by `CLAUDE.md`):

| Agent | Model | Effort | Job |
| --- | --- | --- | --- |
| `story-writer` | Fable 5.2 | | The Gherkin story, then stops for the owner's OK |
| `planner` | Opus 5.6 | | The architect: spec, contract (shared names, ids, data shapes) and task graph, every file with one owner |
| `unit-tester` | Sonnet 5.5 | | A task's unit tests, one per rule, before its code; may change only unit test files |
| `implementer` | Sonnet 5.5 | | One task, in its own worktree, only the files it owns, at most 3 tries |
| `designer` | Sonnet 5.5 | | Looks and screens (js); the page objects, which only it changes (java) |
| `test-runner` | Haiku 5.5 | | QA: runs the tests, reports only failures |
| `screen-describer` | Haiku 5.5 | low | What changed on each changed screen, from its diff picture (js) |
| `reviewer` | Fable 5.2 | low | Reads each diff against story and contract; JSON verdict; never edits |
| `doc-writer` | Haiku 5.5 | | The design document from the final diff |
| `shipper` | Haiku 5.5 | low | The commit, the artifact's files, and the push only on the owner's quoted word |

Each agent's file names its full model id and effort, the orchestra's table lists the same,
and `.claude/check-agents.sh` fails every test run in which the two disagree, so a job is
moved in both places or not at all.

For bigger requests, `./swarm.sh docs/plans/<task>.json` runs the plan's ready tasks side by
side as headless `claude -p` workers (the implementer's model, 3 at once, 15 turns, each in a worktree on
`swarm/<task-id>`), and `./review-swarm.sh` gates them: files outside a task's ownership are
rejected without asking a model, a reviewer on the reviewer's model gives a JSON verdict, approved branches are
merged one at a time with the full tests run before the merge is committed, and rejections
go back to the worker at most twice. `--best-of 2` races a stubborn task on the implementer's and the planner's models.
Nothing resets, force-deletes or pushes. Claude Code won't let a headless worker write anything
under `.claude/`, or `.mcp.json`, so the planner gives those files a task of their own and
`swarm.sh` leaves it to the main session: `./swarm.sh --session <plan> <task-id>` sets up its
worktree, branch and claim, and `review-swarm.sh` reviews and merges it with the rest, sending
a rejection back to the session rather than to a worker. Workers keep their last report to 600
characters; a longer one is cut after a whole line on its issue, with a note saying where the rest is.

**A fallback model.** Claude Code's own fallback (`fallbackModel` in a project's
`.claude/settings.json`: opus, then sonnet) takes over when a model is busy or unavailable,
but not when your usage limit for it is used up: then a subagent just stops with "You've hit
your Fable limit · resets 3am". So the kit goes one model down itself, fable → opus → sonnet →
haiku (`FALLBACK_MODELS` in `.claude/orchestra.env`): the orchestra has the main session start
the stopped subagent again on the next model, and `swarm.sh` and `review-swarm.sh` run a worker,
a review or a rework again the same way, each saying which model did the work. When every
model on the way is at its limit, nothing counts as failed or rejected: the branch and its
worktree wait, and the same command run once the limit resets picks them up. A worker that
had already committed when the limit stopped it is sent to review instead: `swarm.sh` says so.

**The planner on Opus 5.6.** The planner is the one job the kit gives to Opus by name, and
it runs on Claude Opus 5.6 (`claude-opus-5-6`), which needs **Claude Code 2.1.354 or later**.
Where the kit says only `opus` (the fallback chain, the step down at a used-up limit), Claude
Code picks the version: Opus 5.6 from that same release. The move from Opus 5.5 was made on a
trial, not on the release notes: the real planner planned one approved story eleven times in
js and java projects, and reviewers who were not told which model wrote which plan ranked
Opus 5.6's first every time (`tests/stories/opus-5-6.feature` has the numbers).
`./test-kit.sh --live-planner` runs that kind of trial again: the real planner, in a scratch
js project, plans an approved story, and the checks are that it ran on the model its file
names, wrote the spec and the task graph and nothing outside `docs/plans/`, and that the swarm
scripts accept the plan. `PLANNER_MODEL=<id> ./test-kit.sh --no-gradle --live-planner` tries
another model on the job first, in the scratch project only, before any file of the kit moves;
an id the agents check refuses (an alias, say) starts no session.

Inside a session a hook (`.claude/hooks/own-files.sh`) checks every Edit and Write before it happens: an implementer or designer claims its task (`.claude/own-task.sh <plan> <task-id>`, or `--files a,b`) and may then edit only that task's files, never the contract; the planner keeps to `docs/plans/`, the story-writer to `tests/stories/`, the doc-writer to `docs/`; swarm workers are claimed by `swarm.sh`; the main session is free unless it claims a task.

The reviewer, the planner and the story-writer are held to the few git commands their job needs by another hook, `agent-bash.sh` (`git diff`, `log`, `show`, `status` for the reviewer; `log`, `diff`, `status` for the planner; `status`, `log`, `add`, `commit` for the story-writer), one command per call with no pipe, redirect, `&&` or `;`. The scoped form in an agent's `tools:` (`Bash(git diff:*)`) limits nothing in Claude Code, so the hook is the limit. The settings also start a subagent's worktree from the session's own HEAD (`worktree.baseRef: "head"`): by default Claude Code starts it from the remote's main branch, where an unpushed story and plan are missing.

Four more hooks back it up. `own-commit.sh` checks every changed file in the worktree by the same rules when a `git commit` runs, so a file changed by a shell command (`sed -i`, `>`, a script), which the edit hook can't see, is caught before it reaches a branch. `commit-first.sh` sends an implementer or designer, or a swarm worker, back once to commit before it stops. `status.sh` starts every session with a few lines on where it stands (branch and worktree, the claim, how a request starts, a story awaiting the owner's OK, the last run's failures, plans not yet merged), and says so when `jq` is missing, because without it every hook lets everything through (`init.sh` says the same when it makes the project, and names a missing `docker` too). In a js project `js-syntax.sh` runs `node --check` on each saved `.js` file. The `test-runner` names the probable file for each failure.

Once a project has a GitHub repo, `./plan-issues.sh docs/plans/<task>.json` (after the owner's OK) publishes a plan's tasks as issues plus a tracking issue; the swarm scripts then comment on progress and reviews, and merge commits say `Closes #N`. Nothing pushes; without a remote or `gh` everything stays local.

A plan never says where things sit on the machine it was written on, because it is committed and may be published: `swarm.sh`, `review-swarm.sh` and `plan-issues.sh` stop on a plan that names a file by an absolute path (`/...`, `~...`, a drive letter), or whose prompts or spec name the folder the project sits in or the user's home folder, and say which path and how to write it (from the project's top folder, or `../<folder>/` for a folder beside it). Each type's `CLAUDE.md` gives the same rule for everything committed.

Nor does anything the scripts post name a folder of the machine. The plan is named from the project's top folder however it was given to the script, and every issue, comment and merge message is rewritten before it is posted: the project's own folder is dropped (`js/board.js`), the folder it sits in becomes `../` and the home folder `~/`. Those quote words the scripts did not write (a worker's last report, a reviewer's reasons, the end of a failing test run). The terminal and `tests/out/swarm/` keep the full paths.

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

`template/common/` (every type): `.claude/agents/` (all but the designer), `.claude/orchestra.md`,
`.claude/swarm-lib.sh`, `.claude/own-task.sh`, the hooks in `.claude/hooks/` (`own-files.sh`,
`own-commit.sh`, `commit-first.sh`, `status.sh`), the `/story-first-request`, `/ship-it` and
`/sync-from-kit` skills, Context7's rule and skill (`.claude/rules/context7.md`,
`.claude/skills/context7-mcp/`), `swarm.sh`, `review-swarm.sh`, `plan-issues.sh`.
`template/js/` (the JavaScript/HTML type, with its `TYPE` line and `NEXT` steps):

| File | Job |
| --- | --- |
| `CLAUDE.md` | The working rules: request workflow, worktree per task, Docker tests and the cloud fallback, commit/merge/push rules, design doc, what an artifact leaves out |
| `.claude/settings.json` | Lets Claude run the tests, node and everyday git without asking; asks before `git push`, `reset --hard`, `branch -D` and anything that throws away uncommitted work (`checkout -- <file>`, `checkout .`, `restore`, `clean`, `worktree remove --force`) and before 18 Docker commands that delete (`docker system prune`, `rm`, `rmi`, `kill` and the like); blocks bare `git stash` and force-pushes; runs the hooks; enables the Playwright and Context7 MCP servers and lets the browser and a Context7 lookup be used without asking, except the browser's `browser_run_code_unsafe`, which asks; asks for Docker's skills (the plugin `docker-skills@docker`) |
| `.claude/hooks/js-syntax.sh` | After each Edit or Write of a `.js` file, `node --check`: a syntax slip comes back at once as a file and line |
| `.mcp.json` | Playwright's MCP server (`@playwright/mcp@0.0.87`, headless, Chromium) for looking at the live page between test runs ("The designer's browser", below); its browser is fetched once per machine with `npx @playwright/mcp@0.0.87 install-browser chrome-for-testing` (about 170 MB), which the settings allow. Also Context7's documentation server ("Library docs with Context7", below) |
| `.claude/orchestra.env` | The test commands and the commands a headless worker may run, for the swarm scripts |
| `.claude/agents/designer.md` | The designer subagent, which knows the screen checks and has the browser |
| `.claude/skills/story-first-request/` | `/story-first-request`: the whole loop for a request, loaded before anything else: branch, story, stop for the owner's OK, then plan, unit tests, code and the finish (see "One loop, one name") |
| `.claude/skills/ship-it/` | `/ship-it`, the finish of `/story-first-request`: full run, design doc, merge to main locally, publish the artifact, ask before pushing |
| `.devcontainer/` | Debian 13 + Node + pinned Cucumber/jsdom/Playwright + Firefox and Chromium (headless shell), written to Docker's build skill (named stages, mounts for npm's manifests and for npm's and apt's downloads); also opens as a VS Code dev container |
| `docker-test.sh` | Runs the tests in that image, screens in both Firefox and Chromium (`SCREEN_BROWSER=firefox` for one), network off, mounting only the current worktree (parallel worktrees can test at once); the image tag follows the Dockerfile and lockfile |
| `run-tests.sh` | Syntax check, unit tests, stories, screens and a contact sheet, then the coverage, which fails the run below 100%; `--quick`, `--shots`, `--only`, `--story`, `--accept`, `--coverage`, `--no-coverage`, `--plan`. Quiet (failures and totals only) when Claude runs it, `--verbose` to see every check. `SCREEN_BROWSER=chromium` (or a list, `"firefox chromium"`) picks the browsers; without Playwright's Chromium it uses `CHROMIUM_PATH` or `/usr/bin/chromium` (cloud sessions, the host) |
| `tests/vision.js` | The looks: `Then the screen shows "..."` claims checked after the run by Moondream 2 (a local vision model) through the probability of "yes", cached per picture; run on the host by `docker-test.sh`, skipped (and said so) without a model server |
| `looks-server.sh` | Sets up and serves the local vision model for the looks (llama.cpp's Vulkan build and Moondream 2, about 4.5 GB in `~/llm`, `LOOKS_DIR` to move it) on `127.0.0.1:8090`; loopback only, CPU if the GPU isn't usable |
| `tests/screens.js` | Screen baselines with pixelmatch: an unchanged screen passes unseen, a changed one fails with a small cropped before/after diff, `--accept <name|all>` approves. Baselines live outside the repo in `../<slug>-baselines/<browser>/` |
| `cucumber.js`, `tests/` | The story system: `harness.js` loads `index.html` into jsdom with a seeded `Math.random` and a frozen clock; `world.js` runs each scenario in jsdom or a headless browser; the jsdom canvas notes drawing slips (NaN, Infinity, negative radii, "undefined" text) and fails the story; `page/story.js` has click/press/type/frames helpers; `params.js` the shared words; `formatter.js` one line per scenario; `serve.js` serves the live page to Claude's browser; `tests/README.md` explains it all |
| `docs/design.md` → `docs/make-design-doc.js` | Markdown design doc with `{{placeholders}}` (test counts, date, and live values from `docs/design-data.js`) and screenshots, turned into a styled `.odt` (via `soffice`) |
| `.gitignore`, `.dockerignore`, `.nojekyll` | Test output, node_modules, the intermediate .fodt; `.nojekyll` so GitHub Pages serves the repo as-is |
| `index.html`, `js/app/`, `js/gui/`, `js/main.js`, `style.css` | The placeholder app, laid out to the plan: the rules in `js/app` (no page), what the user sees in `js/gui`, joined by `js/main.js` |
| `js/README.md` | The map of the code: a table of folders in loading order, what each holds, what it may build on and whether it touches the page, with the rules (one direction, the GUI holds no rules, no script over 300 lines). `CLAUDE.md` sends every session there first |
| `tests/coverage.js`, `tests/rules.js`, `tests/unit/`, the stories `coverage`, `one-part-at-a-time` and `rules-one-at-a-time` | Unit tests a part at a time and one for each rule, and the coverage stage that holds 100% (see "Unit tests and 100% coverage") |
| `tests/layout.js`, `tests/stories/a-place-for-everything.feature` | The check that holds the code to the map: it reads the map's own table and the scripts (with acorn, without running them) and fails the run, in words, for a script outside the map, one the page forgot, a name used from a folder the row does not allow, the page touched from the rules, or a script over 300 lines. `node tests/layout.js` lists the same at any time |

## The Java type

`template/java/` (`./init.sh --type java <folder> "<Name>"`) makes a Java 21 web app built
with Gradle (Kotlin DSL; the wrapper, 9.9.4, is committed with its jar) and tested in
headless Chromium with Playwright for Java, through Cucumber-JVM stories on JUnit 5. It
shares `template/common/` with js, so its agents (but the designer), conductor's guide and
swarm scripts are the same files; only `CLAUDE.md`, the settings, `orchestra.env` and the
designer are its own.

| File | Job |
| --- | --- |
| `CLAUDE.md` | The working rules, with Gradle commands, the Java rules (page objects only the designer changes, `getByRole`/`getByLabel`/`getByTestId`, no `Thread.sleep` or XPath, users from `-DtestUser`), the review checklist (which the swarm's headless reviewer reads too) and what each agent does in a Java project |
| `.claude/settings.json` | Allows `./gradlew`, `./docker-test.sh`, the swarm scripts and local git; asks before `reset --hard`, `branch -D`, anything that throws away uncommitted work and 18 Docker commands that delete; denies `git push`; runs the hooks; enables the Playwright and Context7 MCP servers and lets the browser and a Context7 lookup be used without asking, except the browser's `browser_run_code_unsafe`, which asks; asks for Docker's skills (`docker-skills@docker`) |
| `.claude/orchestra.env` | The swarm tests in the container: `./docker-test.sh ./gradlew clean test` for merges, `./docker-test.sh` for workers, who may run nothing on the host; its comments give the host commands for a machine without Docker |
| `.claude/agents/designer.md` | The designer, who owns `src/test/java/<pkg>/pages/` and the markup, and has the browser |
| `.mcp.json` | The Playwright MCP server (`npx @playwright/mcp@0.0.87 --headless --browser chromium`, as in js); its browser is fetched once per machine with `npx @playwright/mcp@0.0.87 install-browser chrome-for-testing` (about 170 MB), which the settings allow. Also Context7's documentation server, the same as in js |
| `build.gradle.kts`, `settings.gradle.kts`, `gradlew` | Java 21 toolchain (foojay downloads one if missing), JUnit 5.14, Cucumber 7.34, Playwright 1.65; `./gradlew run`, `./gradlew playwright --args="show-trace ..."` |
| `src/main/java/<pkg>/App.java` | The placeholder app: the JDK's `com.sun.net.httpserver` serving `src/main/resources/public/` (a counter page) on 8080, or a free port for the tests |
| `src/test/java/<pkg>/` | `RunStoriesTest` (plays `tests/stories/*.feature`), `steps/` (hooks: the app on a free port, one Chromium, a traced context per scenario), `pages/CounterPage`, `support/BasePlaywrightTest` (JUnit 5 `TestWatcher`, same traces) with `HomePageTest`, and `AppTest` |
| `docker-test.sh` | `./gradlew test` in `mcr.microsoft.com/playwright/java:v<version>-noble`, the version read from `build.gradle.kts`; a Gradle cache for the container runs in `~/.cache/<slug>-gradle`, shared by every worktree, on the host's network so that runs in several worktrees can pass the cache's locks to each other |
| `docs/design.md` → `docs/make-design-doc.js` | The js type's design-doc generator, counting JUnit tests from `build/test-results/` (Node on the host) |

A failed story or test keeps its Playwright trace in `build/traces/<name>.zip` (Gradle
prints `trace: ...` for each); passing ones leave none, and each run starts with the
folder empty.

## Pushing: js asks, java never

A js project's settings *ask* before `git push`, because pushing `main` is how its app is
deployed (GitHub Pages serves the repo as-is) and the owner says when; Claude pushes after
that OK. A java project's settings *deny* it: there is nothing to deploy by a push, so the
owner pushes themselves. Both force-pushes are denied everywhere.

## Six more automations

- **Story lock** (every project). A story can be amended while its own commit, "Story: ... (awaiting approval)", is the branch's last. Once work is committed after it, `own-files.sh` refuses changes to it from anyone but the `story-writer`, whose commit must again say "(awaiting approval)", or a task whose plan owns the file; the commit guard holds the same for files changed by shell commands.
- **Java compile check** (java). After each save of a `.java` file, `java-compile.sh` runs Gradle's incremental compile, offline, and sends back the file, the line and the compiler's message, three errors at most. It takes a second or two, and says nothing when it can't run.
- **`hook-auditor`** (the kit only, `.claude/agents/`). An Opus subagent that tries inputs against a hook in a scratch project and reports each way round as a row for `test-kit.sh`. Run it whenever a hook changes.
- **`/sync-from-kit <kit>`** (every project; only the owner starts it). Makes a fresh project of the same type and name from the kit as it is now, compares, and lists what the project lacks, what differs, what is the project's own and what the kit has dropped or renamed since (an old skill or hook, to be removed so it does not linger beside its replacement); nothing is merged or removed before the owner's OK. `init.sh` writes `.claude/kit.json` (type, name, slug, the kit's commit) so a project knows what it was made from.
- **`/claude-code-upgrade-check`** (the kit only). Compares `claude --version` with `docs/claude-code-version.txt`, the version `./test-kit.sh --live` last passed on (the live run writes it), asks before spending 40 to 50 cents on a new live run, reports a newer Playwright MCP version without changing the pin, and compares the Context7 rule and skill with what Context7's setup writes now.
- **Context7** (java first, now both types). Agents look an API up instead of guessing: "Library docs with Context7", next.

## Library docs with Context7

Every new project's `.mcp.json` names the documentation server that Context7 runs (`https://mcp.context7.com/mcp/oauth`, the same for both types), which finds a library and answers a question from its documentation: Cucumber, Playwright, jsdom and the rest of `package.json` in a js project, Playwright for Java and Cucumber-JVM in a java one. It is set up as [Context7's get-started page](https://context7.com/get-started.md) says: signed in to your account, with the rule and the skill that Context7's setup writes for Claude Code (`.claude/rules/context7.md` and `.claude/skills/context7-mcp/SKILL.md`), word for word. Those two files are Upstash's, from [upstash/context7](https://github.com/upstash/context7), under the MIT licence. The kit's own folder has the same server, rule and skill, for work on the kit itself.

- **Signing in.** You do it once on each machine: open the project in Claude Code, type `/mcp`, choose context7, then "Authenticate". On a machine without a browser, open the project in Claude Code once, leave it, and run `claude mcp login context7` in its folder: it prints an address to open on another machine, and you paste back the address that browser ends on. The sign-in covers every project and swarm worker on that machine. It can run out; then you do the same again. No agent signs in, or asks for a key or a password. In a session you are at, Claude Code offers agents two tools that start the sign-in: `CLAUDE.md` tells them to leave those alone, which nothing enforces, and only you can finish it, in your browser.
- **Not signed in.** There are no lookups, and no copy of the server to fall back on. The session says in one line that Context7 needs you to sign in, and works on: it reads the library as it is installed, or says that it is guessing.
- **Who uses it.** The main session, the four agents that write against a library (`planner`, `unit-tester`, `implementer`, `designer`) and a swarm worker. The other agents don't have it.
- **What a lookup sends.** Context7's service gets the library's name and the question, word for word, and nobody is asked before it goes: the settings allow it. Lookups are made, and counted, under the account that signed in, and every session connects to Context7 when it starts, before anything is looked up. `CLAUDE.md` has agents keep the question general, with none of the project's code, no key or password and nobody's name in it; the same holds for whatever other tools you have turned on at Context7, such as the one that sends it feedback. That is a rule for the agent; nothing enforces it.
- **No version to pin.** Context7 can change its server's tools, and what they tell an agent, without a commit in your project. `/claude-code-upgrade-check`, above, compares the rule and the skill with what Context7's setup writes now.
- **Switching it off.** In `.claude/settings.json`, move `context7` from `enabledMcpjsonServers` to `disabledMcpjsonServers`. Taking it out of the first list is not enough: a headless session connects to it anyway. The agents then work on without it.
- **In a cloud session** that does not start the project's servers, an agent has Context7 only through the Context7 connector, which you connect once on claude.ai; nobody can sign in from there. A session that has both uses the project's server, whose tools the settings allow. Without it, `CLAUDE.md` has the agent read the library as it is installed, or say that it is guessing.

## The designer's browser

Every new project's `.mcp.json` starts Playwright's MCP server: a hidden Chromium in which Claude opens a page, reads it and clicks through it between test runs. The tests have nothing to do with it; they start browsers of their own.

- **Who has it.** The main session and the `designer` have the browser. The other agents and a swarm worker do without. `CLAUDE.md` and the designer's file say to open only the project's own page with it. That is a rule for the agent; nothing enforces it.
- **What asks you.** The settings allow the browser's tools, so a look at the page asks nothing, and a headless session can take one too. One tool, `browser_run_code_unsafe`, which can run any code on the machine, still asks.
- **What it opens.** The browser refuses a page opened as a file, so in a js project `node tests/serve.js` serves the page of the checkout it is in, on a free port, and prints the address. Only your machine can open it, and nothing outside the project's folder can be read through it. A Java project's app serves its page itself (`./gradlew run --args=0` takes a free port).
- **One browser for each session.** Two designers at work at once share it, so each checks that the page it is reading is its own.

## A headless run in a folder nobody has trusted

Claude Code uses a project's allow list only in a folder whose own trust dialog someone accepted. A trusted parent folder doesn't count, and a headless run (`claude -p`) never shows the dialog. So in a new project, a swarm worktree or a scratch folder, a headless run ignores the allow list and prints "this workspace has not been trusted", and what the list allows is refused.

- **What the kit does.** Every headless run a project's scripts start names its tools with `--allowedTools` (`swarm.sh`, `review-swarm.sh`), and none passes the project's settings with `--settings`, which would apply whatever the file holds round Claude Code's trust guard. `./test-kit.sh` fails on a script that does either. The orchestra's rules tell a session that starts `claude -p` itself to name the tools the run needs too, and say what the warning means.
- **Trusting a folder is your decision.** Accept the dialog in an interactive session there or, on a machine without one, set that folder's `hasTrustDialogAccepted` to `true` in `~/.claude.json`. The kit never does it: no script of the kit or of a project writes that file.

## The code has a plan

Lifted from Lightlag, where it keeps the game's code in its folders from one session to the next. Each project's `CLAUDE.md` now starts with "The code has a plan: read it before adding to it", which names a map beside the code and the check that fails any run that breaks it. The map's table is the source: the check reads the folders (js) or packages (java), their order and what each may build on from it, so growing the app means adding a row to the map, not changing a test. In a js project the check is a story with Lightlag's script reader; in a java project it is the JUnit test `LayoutTest` (packages in the map, imports in one direction, no source file over 300 lines). The planner gives each new file to the folder the map names, and the reviewer rejects a file put elsewhere. Lightlag's own catalogue and notice board were left there.

## Unit tests and 100% coverage

Every new project unit-tests its code, and a full run fails below 100% coverage. The way of unit testing is lifted from Lightlag, which gained it after the kit was split from it; the bar is the kit's own, since in Lightlag the coverage stage reports and never fails. Each project's `CLAUDE.md` has a section "Unit tests: no code without them": every function added or changed gets a unit test written with it, each rule with a number in it gets a test named for the rule in a plain sentence that holds the number, the 100% is never lowered and no code left out of the measure without the owner's OK. The planner gives each task its unit test files, the implementer writes them with the code, and the reviewer rejects an untested function or rule and any lowering of the bar.

| | js (lifted from Lightlag) | java (the equivalents) |
| --- | --- | --- |
| A unit test loads | one part of the app, `part('app')`: a folder and what its row in the map may build on, with no page. Only `gui-<subject>.test.js` and `harness.test.js` load the whole page; the story `one-part-at-a-time` fails any other that does | plain JUnit 5 with no browser and no server, for every package but the web layer; `LayoutTest` fails a test of the rules that imports Playwright, a page object or `TestApp` |
| A test for everything | `tests/unit/rules-<subject>.test.js`: one test for each rule, named for it; the story `rules-one-at-a-time` lists the rules, fails on a rule without its test or a test it does not list, and changes a number on a copy of the app to see exactly one test fail | every class has `<Class>Test` in the same package; `LayoutTest` fails a class without one |
| Coverage is measured by | Node's own record (`NODE_V8_COVERAGE`), read by `tests/coverage.js` with acorn; no new package. The code is every script `index.html` loads, counted in characters without comments or blank space | JaCoCo, Gradle's own plugin, its version pinned in `build.gradle.kts`, over the JUnit tests and the stories together |
| A full run fails unless | all the tests together ran 100% of every script, and the unit tests alone 100% of the rules (the folders the map does not mark as touching the page) | 100% of lines and 100% of branches of every class under `src/main/java` ran |
| It says | `Coverage: 100% of the app's code ran (app 100, gui 100, main.js 100); ...`, and below 100% each script's functions and lines that never ran; `tests/out/coverage.txt` and `.json` have every script | `Coverage: 100% of lines, 100% of branches`, and below 100% each file's lines never run and branches never taken; `build/reports/jacoco/test/html/index.html` has every class line by line |
| A narrowed run | `--story` or `UNIT_TESTS`: measured only with `--coverage`, marked as narrowed, never held. `--quick --coverage` holds the 100% without the photographs; `--plan` lists a run's stages | `--tests` or `-Dcucumber.filter.name=".*word.*"` (the regex must match a scenario's whole name): neither measured nor held |

Both placeholder apps start at 100%. The Java `App` gave its choice of port a method of its own (`port(args, env)`) and `main` a body a test can call (`run`), so that every line and branch of it runs in `AppTest`. The page's own script in a Java project runs in the browser, where JaCoCo does not measure; the stories play it. Each design document gives the last full run's coverage (`{{coverage}}`).

## Five things from Lightlag

The weekly sync check compares Lightlag with the template. Its first run found five things
Lightlag had that new projects lacked, all now in the kit: a model and effort for every job,
held to the orchestra's table by `.claude/check-agents.sh`; three more agents (`unit-tester`,
`screen-describer`, `shipper`); the stories `two-browsers` and `docker-packages` in js
projects; `UNIT_TESTS` passed into the js test container; and every font loaded before a
story's first frame.

## Docker work, with Docker's own skills

Docker publishes skills for coding agents (github.com/docker/skills, the Claude Code plugin
`docker-skills`). A new project asks for them: its settings name Docker's marketplace and
turn on `docker-skills@docker`, nothing is copied in and no version is pinned. Claude Code
does not install a project's plugin by itself, so once per machine the owner runs

    claude plugin marketplace add docker/skills
    claude plugin install docker-skills@docker

(neither is needed with the plugin turned on in claude.ai: cloud and terminal sessions have
it already). A session without the skills says so and goes on with care.

`CLAUDE.md` names the skill to load before each kind of Docker work; a plain test run needs none:

| Docker work | Skill |
| --- | --- |
| Changing the test image (a Dockerfile, `.dockerignore`) or how `docker-test.sh` runs it | `docker-build-strategies` |
| Putting something new into Docker: a first Dockerfile, a database, another service | `docker-project-foundations` |
| Writing or changing a `compose.yaml` | `docker-compose-patterns` |
| Any Docker command that deletes, kills or resets | `docker-destructive-guardrails` |

`planner`, `implementer` and `reviewer` have the Skill tool for it (no kit agent could load a
skill before), and so do a headless swarm worker and its reviewer; the reviewer rejects a
Docker change that breaks a rule of the skill unless a comment says why. Claude Code asks the
owner before 18 Docker commands that delete, in every permission mode: `docker system prune`, `container prune`, `image prune`, `volume prune`, `network prune`, `builder prune`, `buildx prune`, `rm`, `rmi`, `image rm`, `container rm`, `volume rm`, `network rm`, `kill`, `buildx rm`, `context rm`, `compose down` and `compose rm`.
`./docker-test.sh` still runs without a question, and the `test-runner` never cleans Docker
up to make a run start.

The js test image follows the build skill: the syntax line, two named stages, npm's manifests
read from mounts, npm's and apt's downloads in cache mounts. Where a Docker file differs from
a rule on purpose (no user of its own in the image, the host's network and shared memory in
the Java run), a comment in the file says why. `docs/design.md` has the whole read.

## One loop, one name: `/story-first-request`

Every request in a new project runs through the `/story-first-request` skill. The main
session loads it before anything else, for every feature, change or fix, however small. It
is the whole loop: read, branch, the story written by the `story-writer` and committed
alone, the stop for the owner's OK, then plan, unit tests and code as the orchestra's page
says, and the finish, which it hands to `/ship-it`. The skill that used to start a request
is folded into it, so there is one way in. It holds the order and the stops; the commands of
each project type stay in `CLAUDE.md`'s request workflow, which opens by sending every
request to the skill. The orchestra's page and `PROJECT-INSTRUCTIONS.md` do the same, and
`status.sh` tells each new session so in one line, except in a worktree with a claimed task,
whose job is that one task.

It sits beside a skill of the same name on the owner's claude.ai account, which tells the
same loop for any repo. Claude Code brings account skills into cloud sessions and signed-in
terminal sessions; in a project the short name is the project's own (the account's is then
`/anthropic-skills:story-first-request`), and the account's stands aside for it, since its
own text says to follow a repo's skills. So a session has the loop whether or not it is
signed in as the owner.

A project made by an earlier kit gets the skill through `/sync-from-kit`, which now lists the
old skill among what the kit has dropped. `./test-kit.sh --live` gives a real session on
Haiku a request in a fresh project and checks that the skill is the first thing it reaches
for, and that it tries to change no file of the app.

## Adding a project type

Working on the kit itself, Claude follows the kit's own `CLAUDE.md` (`./test-kit.sh` must
pass; what new projects get goes in `template/`), and the `/add-project-type` skill in the
kit's `.claude/skills/` walks through the steps below. Neither is copied into a project.

Make `template/<type>/` with a one-line `TYPE` description, optional `NEXT` steps (printed
after init, `__DEST__` is the folder), its own `CLAUDE.md` (with `## ... The orchestra` and
`@.claude/orchestra.md`), `.claude/settings.json`, `.claude/orchestra.env` (`TEST_CMD`,
`QUICK_TEST_CMD`, `WORKER_BASH`), a `docker-test.sh` and a placeholder app whose tests
pass. A file in the type wins over a common file at the same path; `__package__` and
`__pkgpath__` give a Java-style package where a type needs one. Add its scenarios to
`test-kit.sh`; `--full` picks the new type up by itself.

## Changing the kit: AGENTS.md and the pull request

Any LLM that opens the kit is told how the kit is changed. `AGENTS.md`, the file most coding
agents read by themselves, gives the steps of a change in order: a branch for the request; the
story, committed alone; the owner's OK before any code; the code, with its checks in
`test-kit.sh`; the design document and this README in step; `./test-kit.sh` exits 0. Then one
of two finishes. A session of the owner's own ends as before, with the local merge and `main`
pushed on the owner's word. Anyone else's LLM sends a pull request, which the owner merges.
Where the owner is not in the conversation, that LLM asks for the OK by sending the story
alone as a draft pull request, and nothing goes to GitHub before the person it works for says
so. A session is the owner's own only where that person has told it they are the owner, or it
acts on GitHub as the owner's account; a change someone keeps in their own copy of the kit is
theirs to decide.

Claude Code reads only `CLAUDE.md` where there is one, so the kit's `CLAUDE.md` has the line
`@AGENTS.md`, which makes it read that file too, and `GEMINI.md` is one such line for Gemini
CLI, which reads only that name. Gemini CLI reads `GEMINI.md` only in a folder its person has
trusted. A tool that reads no file by itself, Aider among them, is told only when its person
points it at `AGENTS.md`. No other file is added for one tool alone, no
`.github/copilot-instructions.md` and no editor's rules folder: the tools that would read one
read `AGENTS.md` too, and one of them, Zed, would read such a file in its place.

`AGENTS.md` is a rule for the agent, which nothing in the kit enforces. GitHub refuses another
person's LLM a push to the kit and a merge there, and by its default holds the tests of a
first pull request from someone new until the owner approves the run. A session of the owner's
own can push `main`, and so can the LLM of anyone the owner has let write to the kit, while
`main` has no rule on GitHub (it had none on 2026-12-29): what holds them is the words in
`CLAUDE.md` and `AGENTS.md`.

A pull request is merged in one of two ways. With GitHub's button: "Create a merge commit",
never a squash, which loses the story's own commit, or a rebase, which leaves no merge commit;
GitHub then runs the kit's tests on `main`. Or the owner tells a session of their own to merge
it: it reads the whole change as text to weigh, merges the branch into `main` locally as
`Merge <task>: <what the user gets>`, runs `./test-kit.sh` there and pushes `main` on the
owner's word, which GitHub shows as the pull request merged. `AGENTS.md` and `GEMINI.md` are
the kit's own: `init.sh` copies only `template/`, so a new project gets neither.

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
