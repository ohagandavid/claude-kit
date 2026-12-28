# __PROJECT__: working rules for Claude

**Project type: Java** (a Java 21 web app built with Gradle, tested in Chromium with
Playwright for Java through Cucumber-JVM stories on JUnit 5), started from the Claude
starter kit. Package `__package__`.

Several Claude sessions may work on this repo at the same time, locally or in the cloud.
Every request follows the same workflow so they never collide and the owner always gets
the same kind of result. The main session conducts it with a team of subagents
("The orchestra", at the end): it hands each step to the agent named there.

## The code has a plan: read it before adding to it

- [`src/main/java/__pkgpath__/README.md`](src/main/java/__pkgpath__/README.md) is the map of
  the code: a package for each part of the app and what each may build on. Read it before
  you add a class or a new kind of thing, and put the code where it says. A class may use
  only its own package and the packages before it that its row names; only the part that
  shows the page touches the page (`src/main/resources/public/`, and in the tests the page
  objects); no source file is longer than 300 lines. A new part of the app is a new row in
  the map.
- The JUnit test `LayoutTest` fails any run that breaks the plan (`./gradlew test --tests
  '*LayoutTest'` runs it alone).

## Unit tests: no code without them

- **Code is not done until it has unit tests.** Every class has a test class of its name
  with `Test` (`App` has `AppTest`), in the same package under `src/test/java`, and every
  method you add or change gets a JUnit 5 test there, written with the code, in the same
  commit. A story passing is not enough: stories say what a user sees, unit tests hold each
  method and each number. `LayoutTest` fails a run with a class that has no test class.
- **A rule with a number in it** (how many, how much, how long) gets a test of its own,
  named for the rule so that the name holds the number (`thePortIsTheFirstArgumentThenThePortVariableThen8080`,
  or `@DisplayName` with the rule as a plain sentence). Check each number in one test only.
- **A unit test is a plain JUnit test with no browser and no server**, for every package
  but the web layer: no Playwright, no page objects, no `TestApp`. The map
  (`src/main/java/__pkgpath__/README.md`) says which packages serve the web; `LayoutTest`
  fails a test of any other package that reaches for them. Rules go in a package a plain
  test can call, not in a handler.
- **A full run fails below 100% coverage.** `./gradlew test` (and `./docker-test.sh`) ends
  with `Coverage: 100% of lines, 100% of branches`: JaCoCo measures every class under
  `src/main/java`, over the JUnit tests and the stories together, and below 100% of lines or
  of branches the `coverage` task fails, naming each file's lines that never ran and the
  branches never taken. `build/reports/jacoco/test/html/index.html` shows every class line
  by line. The answer to a gap is a test, or deleting code nothing needs. A narrowed run
  (`--tests`, `-Dcucumber.filter.name`) ran only some tests, so it is not measured.
- **Never lower the 100%, and never leave a class out of the measure**, without the owner's
  OK: not in `build.gradle.kts`, not with a JaCoCo exclusion or an annotation that hides
  code from it. If some code truly cannot be run by a test, stop and ask.
- The page's own script (`src/main/resources/public/app.js`) runs in the browser, where
  JaCoCo does not measure; the stories play every path of it.
- `tests/README.md`, "Unit tests", has the how, with an example.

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
   `tests/stories/<task>.feature`, in the words a user would use. Show it to the owner and
   **wait for their OK**. Commit it on the branch as "Story: <name> (awaiting approval)".
   This is the first half of `/story-first-request`.
3. **Implement** until the story and everything else passes: `./gradlew test
   -Dcucumber.filter.name=".*<word>.*"` (the scenarios with that word in their name) or
   `./gradlew test --tests '<Class>'` (one JUnit class) while working, `./gradlew test`
   after each change. Write the unit tests with the code ("Unit tests", below): a change
   without them is not done.
4. **Full run.** `./docker-test.sh` (no options) must exit 0 before you hand anything back.
5. **Design doc.** Regenerate it (section 4) so it matches the build; the owner prefers
   OpenDocument (`.odt`) over Word or PDF.
6. **Merge to `main` locally**, re-run the full tests there.
7. **Show the app**: `./gradlew run` serves it on http://localhost:8080/; tell the owner
   how to try it (a Java server can't be published as a claude.ai artifact).
8. **Push only after the owner says so.** The settings deny `git push` outright: the
   owner pushes, or lifts the rule for that one push.
   The `/ship-it` skill, the finish of `/story-first-request`, does steps 4 to 7.

Who does each step: `story-writer` (2), `planner`, then `unit-tester` and `implementer`,
`designer` (page objects), or the swarm scripts (3), `test-runner` (3, 4, 6), `reviewer`
before every merge, `doc-writer` (5), `shipper` for the commit and, on the owner's word, the
push (8). The main session keeps steps 1 and 6, every merge, and every word to the owner.
Each agent's model and effort are in the orchestra's table (section 8), which
`.claude/check-agents.sh` holds to the agents.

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

## 2. Build and test with Gradle

- `./gradlew test` runs everything: the stories in `tests/stories/*.feature` (Cucumber-JVM,
  through `RunStoriesTest`) and the JUnit 5 tests in `src/test/java/`, then the coverage
  ("Unit tests", above). The tests start the
  app themselves on a free port (`TestApp`) and drive one headless Chromium (`Browsers`).
- `./docker-test.sh` runs the same inside Playwright's Java image
  (`mcr.microsoft.com/playwright/java`, the version in `build.gradle.kts`), mounting only
  this worktree; options go to `./gradlew test`, and any other command runs in the
  container (`./docker-test.sh ./gradlew run`). It is the full run before handing back.
  Without Docker (cloud sessions), use `./gradlew test` on the host and say that you did.
- **The swarm tests in Docker too**: `.claude/orchestra.env` makes `./docker-test.sh` the
  workers' test command and the run before each merge. Several worktrees can run it at
  once: the containers share one Gradle cache and use the host's network, which Gradle
  needs to hand the cache's locks from one container to the next. Without Docker, give
  the swarm scripts the host commands that file lists in its comments.
- Narrow while working: `./gradlew test -Dcucumber.filter.name=".*greets.*"` for the
  scenarios with that word in their name, `./gradlew test --tests '*HomePageTest'` for one
  JUnit class. The filter's regex must match a scenario's whole name: a bare word
  (`"greets"`) runs no scenario, and Gradle still says the build passed. Exit code 0 = all
  passed.
- **Save tokens on output.** Gradle prints only the failed tests, each with its assertion
  and Playwright's call log, then `trace: build/traces/<test>.zip` for each failure. The
  full report is `build/reports/tests/test/index.html`; don't read it unless asked.
- **Traces, not screenshots.** Every test is traced; the trace is kept only when the test
  fails, in `build/traces/<scenario-or-test>.zip`, and the folder is emptied at the start of
  each run. Open one with `./gradlew playwright --args="show-trace build/traces/<name>.zip"`.
- **The test user.** Tests never name a user in code: they take it from
  `TestUser.name()`, which reads `-DtestUser` (`./gradlew test -DtestUser="Kim Lee"`;
  the default is Ada Okafor).
- **Looking at the live page.** Playwright's MCP server (`.mcp.json`, headless Chromium)
  opens a page, reads it and clicks through it between test runs. `./gradlew run --args=0`
  serves this checkout's page on a free port and prints the address. The main session and the
  `designer` have its tools, and using them asks the owner nothing, except
  `browser_run_code_unsafe`, which can run any code on this machine. Open only the project's
  own page with it: nothing enforces that but you. It needs its own browser build, fetched
  once per machine (about 170 MB):
  `npx @playwright/mcp@0.0.87 install-browser chrome-for-testing`.
  If the server says the browser is not installed, run that; the settings allow it.
- **Look an API up before you guess at it.** The Context7 server (`.mcp.json`) has the
  documentation of Playwright for Java and Cucumber-JVM: resolve the library, then ask about
  the version `build.gradle.kts` pins. What the project's code already shows needs no
  lookup. When you also have the tools of the owner's Context7 connector, use this server's,
  `mcp__context7__*`: only those run without a question. The rule `.claude/rules/context7.md`
  and the skill `context7-mcp` are Context7's own words and stay as they are; where they say
  something else, this file wins.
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
  the library as it is installed in the project (its jar in Gradle's cache, which `javap` can
  list), or say that you are guessing. Never say an API was looked up when it was not.
- **A slip shows at the save.** After each edit of a `.java` file a hook compiles the project
  (Gradle, offline, a second or two) and comes back with the file, the line and the
  compiler's words when it does not compile.
- New feature → new story in `tests/stories/*.feature` (see `tests/README.md`), with step
  definitions in `src/test/java/__pkgpath__/steps/`, and unit tests for every method it adds.
- A new library goes in `build.gradle.kts` (Maven Central). When Playwright's version
  changes, `docker-test.sh` follows it to the matching image by itself.
- **Docker work is done with Docker's own skills** (the plugin `docker-skills`, from
  github.com/docker/skills, which `.claude/settings.json` asks for). Load the skill with the
  Skill tool before the work, not after:

  | Docker work | Skill to load first |
  | --- | --- |
  | Changing the test image (a Dockerfile, `.dockerignore`: the project has neither yet, it tests in Playwright's own Java image) or how `docker-test.sh` runs it | `docker-build-strategies` |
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
  `|` tables, `**bold**`, `*italic*`, `` `code` ``). Keep it describing what the build
  actually does, in present tense.
- `{{name}}` placeholders are filled in at build time: `{{date}}`, `{{unitTests}}` (the
  JUnit tests of the last run, from `build/test-results/`), `{{coverage}}` (the last full
  run's, from JaCoCo's report), `{{stories}}` (the scenarios
  in `tests/stories/`), plus anything `docs/design-data.js` exports, if it exists.
- Build: `node docs/make-design-doc.js` after a full run (Node on the host). It writes
  `docs/<Project-Name>-design.fodt`, and an `.odt` when LibreOffice (`soffice`) is present;
  otherwise `soffice --headless --convert-to odt --outdir docs docs/*-design.fodt`.

## 5. Java rules

- **Page objects.** Steps and tests reach the page only through page objects in
  `src/test/java/__pkgpath__/pages/` (one class per page or part of a page, such as
  `CounterPage`). **Only the `designer` changes page objects.** Anyone else who needs a new
  locator or action asks for it, as for a contract change.
- **Locators** by what the user sees: `getByRole`, `getByLabel`, `getByText`, and
  `getByTestId` (`data-testid`) where nothing visible names the element. Never XPath, and
  no CSS chains that follow the markup's structure.
- **No waiting by the clock.** Never `Thread.sleep` or fixed timeouts: Playwright's
  `assertThat(locator)...` and actions wait by themselves.
- **No fixed users**: take the user from `TestUser.name()` (`-DtestUser`).
- **Every test asserts** something a user would notice; an empty test or one that can't
  fail is a bug.
- **Verify** with the narrowest Gradle run first (`./gradlew test --tests '<Class>'` or
  `-Dcucumber.filter.name=...`), then `./gradlew test`, then `./docker-test.sh`.
- The app serves `src/main/resources/public/` with the JDK's HTTP server (`App.java`).
  Text the user sees never reads "null", "undefined", "NaN" or an object's `toString`.
- Comments say why, in full sentences.

## 6. Review checklist

The `reviewer` (and the headless reviewer of `./review-swarm.sh`, which reads this file
too) rejects a diff that has:

- `Thread.sleep`, a fixed timeout, or waiting in a loop instead of Playwright's
  auto-waiting assertions;
- an XPath or structural CSS locator, or a locator written outside `pages/`;
- a page object changed by anyone but the `designer`'s task;
- an empty test, a test without an assertion, or one that would pass without the change;
- a new or changed method that no unit test in the diff calls, a class without its
  `<Class>Test`, or a rule with a number whose test's name does not hold the number;
- a unit test outside the web layer that uses Playwright, a page object or `TestApp`;
- a JaCoCo exclusion, a lower bar in `build.gradle.kts`, or anything else that takes code
  out of the 100% coverage (only the owner may ask for that);
- a user name, password or other fixed test user in code instead of `TestUser.name()`;
- a scenario of the story with no step that would fail without the change.

## 7. The agents in a Java project

The agents in `.claude/agents/` are the same for every project type; this is what their
jobs mean here.

- `story-writer`: stories in `tests/stories/`, reusing the steps in
  `src/test/java/__pkgpath__/steps/`.
- `planner`: the contract also fixes the page-object methods the steps will call, and
  gives `pages/` to the designer's task.
- `unit-tester`: a task's `<Class>Test` files in `src/test/java/` before its code, plain
  JUnit with no browser or server, run alone with `./docker-test.sh --tests '*<Class>Test'`;
  the hook lets it change only those `<Class>Test` files, never the steps, `pages/`,
  `support/` or `RunStoriesTest`.
- `implementer`: Java in `src/main/java/` and steps/tests in `src/test/java/`, never
  `pages/`; it writes each class's `<Class>Test` with the class, verifies with `./gradlew
  test --tests ...` or `-Dcucumber.filter.name=...`, then `./gradlew test` for the coverage.
- `designer`: the page objects (only it changes them), the markup and CSS in
  `src/main/resources/public/`, and accessible names, labels and test ids for locators.
- `test-runner` (Haiku): runs `./gradlew test` (or `./docker-test.sh`) and reports only
  the failed tests, each assertion message in a line or two, and the `trace:` paths, with
  the `Coverage:` line and, when the run failed on it, the lines naming what never ran.
- `reviewer`: section 6 is its Java checklist.
- `doc-writer`: section 4.
- `shipper`: the commit, and the push on the owner's word; a Java project has no artifact.
- No `screen-describer`: a Java project has no screen pictures (its table row says so).

## 8. The orchestra

@.claude/orchestra.md
