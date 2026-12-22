# Claude Starter Kit
> Project types (JavaScript/HTML and Java) and an orchestra of Claude agents, {{date}}

[[toc]]

## What the kit does

The kit starts a new project with the owner's habits already in place: a branch per request, a Gherkin story approved before any code, tests in Docker, a generated OpenDocument design document, a local merge and nothing pushed without the owner's say-so. It now also picks the kind of project and fills in the project's Claude Code setup, so the main session conducts a team of agents instead of doing every job itself.

## Picking the project type

`./init.sh --type <type> <folder> "<Name>" [slug]` makes a project of that type. `./init.sh --list-types` prints one line per type: `js  JavaScript/HTML in the browser, no build step` and `java  Java 21 web app, Gradle, Playwright and Cucumber-JVM`. Without `--type` the kit asks `Project type? [js]` in a terminal, and makes a `js` project when nobody is there to answer (a script, a remote session). An unknown type is refused before any folder is made.

Table: How the template is laid out
| Folder | Holds |
| --- | --- |
| `template/common/` | What every type shares: six agents, the conductor's guide, the swarm library and scripts, the `/story-first-request`, `/ship-it` and `/sync-from-kit` skills |
| `template/js/` | The JavaScript/HTML type: its `TYPE` line, `NEXT` steps, `CLAUDE.md`, settings, `orchestra.env`, the designer agent, the test harness and the placeholder app |
| `template/java/` | The Java type: the same kinds of files, a Gradle build with its wrapper, the Java test harness and the placeholder app |

`init.sh` copies common first and the type on top, and names the project: `__PROJECT__` becomes the name, `__project__` the slug, and `__package__` and `__pkgpath__` a Java package made from the slug (`orchestra-demo` becomes `orchestra.demo`, in `orchestra/demo/`; a word starting with a digit gets a leading `_`, a Java keyword a trailing one); a type's file wins over a common file at the same path. As before, a file already in the folder is never overwritten; it is listed under "Already there" for a hand merge, so an existing repo keeps its own `CLAUDE.md` and agents.

## The orchestra

The main session is the conductor: it keeps the conversation with the owner and hands each step to a subagent on the model that suits it. The models are the ones the owner chose for Lightlag's jobs: Opus 5.5 plans, Fable 5.2 writes the story and reviews, Sonnet 5.5 writes the tests and the code, Haiku 5.5 does the high-volume work.

Table: The agents every new project gets
| Agent | Model | Effort | Job |
| --- | --- | --- | --- |
| `story-writer` | `claude-fable-5-2` | | The Gherkin story, committed alone; stops for the owner's OK |
| `planner` | `claude-opus-5-5` | | The architect: spec, contract and task graph in `docs/plans/`; writes nothing else |
| `unit-tester` | `claude-sonnet-5-5` | | A task's unit tests, one per rule, before its code, in its own worktree; may change only unit test files |
| `implementer` | `claude-sonnet-5-5` | | One task in its own worktree (`isolation: worktree`), only the files it owns, at most 3 tries |
| `designer` | `claude-sonnet-5-5` | | Looks and screens for the js type: diffs, look claims, accepting screens; for the java type the page objects, which only it changes |
| `test-runner` | `claude-haiku-5-5` | | QA: runs the tests and reports only failures, in a few lines |
| `screen-describer` | `claude-haiku-5-5` | low | js only: says what changed on each changed screen from its diff picture; reads only, accepts nothing |
| `reviewer` | `claude-fable-5-2` | low | Reads each diff against the story and contract; answers with JSON; never edits |
| `doc-writer` | `claude-haiku-5-5` | | Brings the design document up to date from the final diff |
| `shipper` | `claude-haiku-5-5` | low | The commit (files by name), the artifact's files, and the push only when its brief quotes the owner asking |

The project's `CLAUDE.md` names the type, says which agent takes each step of the request workflow, and imports the conductor's guide, `.claude/orchestra.md`. The settings let Claude run the tests, the swarm scripts, node, jq and everyday git without asking; they still ask before `git push`, `reset --hard` and `branch -D`, and block force-pushes and bare `git stash`.

## Contracts first

After the owner approves a story, the planner writes two files. `docs/plans/<task>.md` is the spec: the goal, the **contract** (every function, element id, event and data shape the tasks share, fixed before anyone codes), one section per task and the risks. `docs/plans/<task>.json` is the task graph the scripts read: per task an `id`, the files it `owns` (each file has exactly one owner; a path ending in `/` owns a folder), the few files it `reads`, the tasks it must come `after`, and its `prompt`. Only the planner changes the contract.

## Swarming

`./swarm.sh docs/plans/<task>.json` starts every ready task (all its `after` tasks merged) as a headless `claude -p` worker on the implementer agent's model, at most 3 at once, 15 turns each, in its own worktree `../<folder>-swarm-<id>` on branch `swarm/<id>` from the task branch. A worker's prompt holds only its task, the files it owns and reads, and the contract; its rules are the implementer agent's own text. It may read, edit, run the project's tests and commit, and nothing else. Each result and cost lands in `tests/out/swarm/<id>.json`, and the run ends with a line per task (done, stopped or failed) and the total cost.

`./review-swarm.sh docs/plans/<task>.json` then gates each branch, one at a time:

- files outside the task's ownership, or the contract, are rejected with no model asked;
- otherwise a reviewer on the reviewer agent's model reads the diff against the spec and answers `{"approved": ..., "reason": ...}` (Claude Code's structured output);
- an approved branch is merged without committing, the full tests run, and the merge is committed as `Swarm merge: <id>` only if they pass; otherwise it is undone with `git merge --abort`;
- a rejection goes back to a worker in that worktree with the reason, at most twice; then the branch is left for the owner with every reason in `tests/out/swarm/<id>.review`.

`./swarm.sh --best-of 2 <plan> <id>` races a stubborn task on the implementer's model and the planner's; the review keeps the first racer that passes and removes the other's worktree, keeping its branch for the owner. Nothing in the scripts resets, force-deletes or pushes a branch. `.claude/orchestra.env` holds the type's test commands; the environment overrides them and the models, caps and parallelism.

**Tasks the swarm can't do.** Claude Code refuses to let a headless worker write anything under `.claude/`, or `.mcp.json`, as sensitive files; a probe on Claude Code 2.1.352 let the same worker write `.github/`, `docs/`, `CLAUDE.md` and `.gitignore`. The kit keeps that protection on, since a worker that could edit the hooks and settings could undo the rules that hold it to its files. So the planner gives those files to a task that owns nothing else and says it is done in the session, and `swarm.sh` starts no worker for a task that owns any of them (the list is `SESSION_ONLY` in `.claude/swarm-lib.sh`): it names the files and prints the command for the session, and `--best-of` refuses such a task. `./swarm.sh --session <plan> <id>` gives the main session what a worker would get, the worktree, the branch `swarm/<id>` from the task branch and the claim, starts no worker, and comments on the task's issue for a published plan; it refuses a task still waiting for another. `review-swarm.sh` reviews and merges the session's branch like any other, with the full tests, but a branch no headless worker made (it has no `tests/out/swarm/<id>.json`), or one whose task owns those files, goes back to the session when rejected, with the reasons on the screen and on the issue, and keeps its branch and worktree.

**Brief reports.** A worker's brief asks for a last report of at most 600 characters: DONE or STOPPED, the commit, and the tests it ran with their result. `swarm.sh` posts it on the task's issue as it is; a longer report keeps the whole lines that fit in 600 characters (or the first line cut after a word), counted in characters by jq so no character is split, and ends with a line saying the report was cut and that all of it is in `tests/out/swarm/<id>.json`.

## File ownership inside a session

Every project's settings run a Claude Code hook, `.claude/hooks/own-files.sh`, before each Edit, Write, MultiEdit and NotebookEdit. Claude Code tells the hook which subagent is editing (`agent_type`), and nothing for the main session, so it can hold each player to its part:

Table: What each player may edit
| Who | May edit |
| --- | --- |
| `planner` | Only `docs/plans/` |
| `story-writer` | Only `tests/stories/` |
| `doc-writer` | Only `docs/` |
| `implementer`, `designer` | Nothing until they claim a task; then only its files, never the contract |
| Swarm workers | Their task's files: `swarm.sh` claims the task in each worktree before the worker starts |
| The main session, other agents | Anything, unless a task is claimed in that worktree |

A claim is made with `.claude/own-task.sh docs/plans/<task>.json <task-id>`, or `--files a,b` for a change with no plan; on its own the script shows the claim and `--clear` drops it. The claim is kept in git's private folder for the worktree (`git rev-parse --git-path orchestra-task`), so it belongs to one worktree and is never committed. A refused edit comes back to the agent with the reason and the files it may edit. Files outside the project are never checked; a claim naming a plan or task that no longer exists refuses edits with a reason that says how to fix it; without `jq` the hook lets edits through and says ownership is not being checked. The hook does not see shell commands that write files; `own-commit.sh` (below) checks them at the commit, and the reviewer and `review-swarm.sh` still check every branch before it merges. A real run confirmed it: an implementer subagent that claimed a task was refused `js/main.js` and allowed its own `js/board.js`. Subagent worktrees, which Claude Code puts in `.claude/worktrees/`, are ignored by git in both types.

## Guards at the commit, the stop and the start

The edit hook can't see a file changed by a shell command, so four more hooks in every project's settings cover what it misses, and each lets the action through when a tool it needs (`jq`, `node`) is missing; `status.sh` tells the session when `jq` is.

Table: The other hooks
| Hook | When | What it does |
| --- | --- | --- |
| `own-commit.sh` | Before a Bash command that runs `git commit` | Runs every changed file in the worktree (staged, modified and untracked, not ignored) through `own-files.sh`, and refuses the command with the files to undo when any is not the agent's to change. It counts unstaged files because `git add -A && git commit` stages them in the same command; any other command passes unchecked |
| `commit-first.sh` | Stop and SubagentStop | Sends an `implementer` or `designer` subagent, or a session whose worktree has a claimed task (a swarm worker), back to commit when it tries to finish with uncommitted changes; the second time Claude Code marks it as already continuing, and it is let go, so it can never loop |
| `status.sh` | SessionStart | At most a handful of lines: the branch and whether this is the main checkout or a worktree, the claim here, one line on how a request starts (the `/story-first-request` skill; left out where a task is claimed), a story whose commit still awaits the owner's OK, the last run's failures from `tests/out/fails.txt`, and plans whose tasks are not all merged (a task counts as merged by its `Swarm merge: <id>` commit). Run by hand it prints the same |
| `js-syntax.sh` (js only) | After an Edit or Write | `node --check` on a saved `.js` file of the project, the same check `run-tests.sh` starts with; a slip comes back at once as the file and line |

The `test-runner` takes failures from the run's own list (`tests/out/fails.txt`, or Gradle's results and traces in a Java project) and ends each with the probable file; a failure still there after the 3 tries goes to the `reviewer` with that report before the owner is asked.

Both types' settings ask before git commands that throw away uncommitted work (`checkout -- <file>`, `checkout .`, `restore`, `clean`, `worktree remove --force`), while everyday `checkout`, `switch` and `worktree add` run without a prompt. A js project asks before `git push`, because a push of `main` deploys it to GitHub Pages and the owner decides when; a java project denies it, since nothing deploys by a push. Each type has Playwright's MCP server in `.mcp.json`, pinned at `@playwright/mcp@0.0.87` and headless (js's on Chromium), so it starts on a machine with no screen, and the settings enable it, so a new project doesn't stop at an approval prompt. The kit itself has a `CLAUDE.md` and an `/add-project-type` skill at its top level, outside `template/`, so no project gets them.

## Subagents on the task branch, readers that only read

A review of the kit against real Claude Code (2.1.352) found three things it had taken for granted, and a fourth it had said but not done.

**Where a subagent's worktree starts.** An agent with `isolation: worktree` gets its worktree from Claude Code, which by default starts it from the remote's default branch, not from the session's HEAD. The kit never pushes without the owner's say-so, so once a project had a remote, an `implementer` or `designer` started without the story and the plan, and its claim failed with "No plan at docs/plans/<task>.json". Both types' settings now say `"worktree": {"baseRef": "head"}`, which starts the worktree from the session's last commit. Without a remote Claude Code already did that, which is why it had not shown.

**What the reading agents may run.** The `reviewer`, `planner` and `story-writer` used to list scoped commands in their `tools:` (`Bash(git diff:*)`). Claude Code reads that as plain Bash: in the review a "read-only" reviewer ran `node` as soon as the session allowed it. Their `tools:` now say `Bash`, and a hook, `.claude/hooks/agent-bash.sh`, run before every Bash command, is the limit.

Table: What agent-bash.sh allows
| Agent | Commands |
| --- | --- |
| `reviewer` | `git diff`, `git log`, `git show`, `git status` |
| `planner` | `git log`, `git diff`, `git status` |
| `story-writer` | `git status`, `git log`, `git add`, `git commit` (the commit guard still checks what it commits) |
| every other agent, and the main session | not checked by this hook |

One git command per call. The hook reads the command a character at a time, as the shell would: text inside quotes is set aside, and an operator outside quotes (`|`, `>`, `<`, `&`, `;`), a `$(...)`, a backtick, a backslash, a line break or an unclosed quote refuses the command; so does `git -C`, and `--output` on `diff`, `log` and `show`, which writes a file. There are no pipes at all, not even to `head` or `grep`: the refusal, and each agent's own file, say how to get less output from git itself (`-n <count>`, `--stat`, `--name-only`, `-- <path>`, `--grep`, `-G`). A refusal names the agent's commands and says to tell the main session what else is needed.

**A swarm worker can undo and merge.** `review-swarm.sh` and the commit guard told a worker to undo a stray change with `git checkout`, which a worker is denied, and to `git merge` the task branch after a conflict, which it was not allowed; it could not delete a stray new file either, so it spent its turns and review rounds. A headless worker may now run `git restore`, `git rm`, `rm` and `git merge` besides its git and test commands, and the messages name those: `git restore --source=<task branch> -- <file>`, or `git rm <file>` for a file the branch added, from the review; `git restore <file>, or rm a new one` from the commit guard. Push, reset, checkout, switch and worktree commands stay denied, and the commit guard still refuses a commit that deletes a file the task does not own.

**A missing jq is said out loud.** Every hook needs `jq` (a system program, `apt install jq`) and lets the action through without it. The hooks were meant to say so, but Claude Code shows nobody what a hook writes to stderr when it exits 0. Now `status.sh`, whose lines Claude does read, starts a session on such a machine by saying that file ownership, the commit guard, the commit-before-stopping rule and the reading agents' limits are not being checked, how to install jq, and to tell the owner before handing work to subagents. `init.sh` says the same when it makes a project, and names a missing `docker` with the host fallback.

## GitHub issues, once a project has a repo

The planner's plan stays the source of the work. When a project has a GitHub remote and `gh` is signed in, the owner can also publish a plan, so they can follow and comment on the work from anywhere. `./plan-issues.sh docs/plans/<task>.json` makes one issue per task, labelled `orchestra`, holding the task's prompt, the files it owns and reads, the tasks it comes after and a link to the spec; and one tracking issue titled with the story's Feature line, with a checklist of the task issues. The plan records the repository and every issue number, and the main session commits it. Run again after the plan changes, it edits the existing issues and makes issues only for new tasks; it never closes or deletes one.

For a published plan, `swarm.sh` comments on a task's issue when its worker starts and when it finishes (done, stopped or failed, its last words and its cost), and `review-swarm.sh` comments on each rejected round with the reasons, on a merge into the task branch, and on a branch left for the owner. Every comment says the work is local and nothing was pushed. A merge commit carries `Closes #<issue>`, so GitHub closes the issue when the owner pushes main.

Publishing is outward-facing like a push: the conductor's guide tells the main session to ask the owner first, and the settings put `./plan-issues.sh` on the ask list. No script pushes a branch or opens a pull request. Without a GitHub remote, without `gh`, or with `gh` signed out, `plan-issues.sh` says why and changes nothing, and the swarm works locally as before. A comment that fails to post is one line, and the work carries on. The kit's tests play all of this against a stand-in for `gh`; nothing has been posted to a real repository yet.

**A plan says nothing of the machine it was written on.** A plan is committed, and its prompts, its lists of files and a link to its spec go into the issues, so whatever it says can become public. The three scripts that read a plan (`swarm.sh`, `review-swarm.sh` and `plan-issues.sh`) check it first, in `swarm_load_plan`, and stop before a worker starts or anything is posted. Two things stop them. A file in `spec`, `contract`, `owns` or `reads` named by an absolute path: one that starts with `/`, with `~` or with a drive letter. And any string of the plan, or any line of its spec, that names the folder the project sits in or the user's home folder. The script reads those folders from the machine itself: the folder that holds the main checkout (the worktrees sit there too), the same folder by the name the session came in by when a link leads to it, and `$HOME`. A folder counts only as a whole name, so `/srv/shop` is not found in `/srv/shopping`, nor in the relative path `../shop/board.txt`. The refusal names every such path with its task and list, or the folder with the prompt or the spec's line that holds it, and says how to write it: from the project's top folder (`docs/plans/<task>.md`), or as `../<folder>/` for a folder beside the project, which works in every worktree because they all sit beside the main checkout. The planner's instructions give the rule, and each type's `CLAUDE.md` holds everything committed or published to it: plans, docs, comments and commit messages. What the check does not look for: an absolute path in a prompt's prose that lies elsewhere on the disk (`/srv/www`), and what workers and reviewers themselves write into the comments on an issue.

## The Java type

A Java project is a small web app on Java 21: `App.java` serves `src/main/resources/public/` with the JDK's own `com.sun.net.httpserver` on port 8080 (`./gradlew run`), or on a free port for the tests. It is built with Gradle (Kotlin DSL, a Java 21 toolchain, the 9.9.4 wrapper committed with its jar) and tested in headless Chromium with Playwright for Java.

Table: How a Java project is tested
| Piece | What it does |
| --- | --- |
| `RunStoriesTest` | A JUnit Platform suite that plays every `tests/stories/*.feature` with Cucumber-JVM 7 on JUnit 5 |
| `steps/` | Step definitions and hooks: the app on a free port, one Chromium for the run, a fresh traced browser context per scenario (PicoContainer shares it with the steps) |
| `pages/` | Page objects such as `CounterPage`: the only way steps and tests reach the page, and only the designer changes them; locators by role, label, text or test id |
| `support/BasePlaywrightTest` | A base for plain JUnit 5 browser tests, a `TestWatcher` with the same trace on failure (`HomePageTest` uses it) |
| `docker-test.sh` | `./gradlew test` in `mcr.microsoft.com/playwright/java` at the Playwright version `build.gradle.kts` names, on the host's network with a Gradle cache every worktree shares |

A failed scenario or test keeps its Playwright trace in `build/traces/<name>.zip` and Gradle prints its path; passing ones leave none, and each run starts with the folder empty. Tests never wait by the clock, never use XPath, and take the user from `-DtestUser`. The design-doc generator is the js type's, counting JUnit tests from Gradle's results, run with Node on the host.

The Java type shares `template/common/` with js: the six common agents, the conductor's guide and the swarm scripts are the same files byte for byte. What is its own is `CLAUDE.md` (the Gradle commands, the Java rules, the review checklist, and what each agent's job means in a Java project), the designer, the settings (which allow Gradle and local git, and deny `git push`; the hooks are the same as js's but the syntax check), and `orchestra.env` (below). An earlier version swarmed on the host: `./gradlew clean test` before every swarm merge, `./gradlew test` while a worker works, and workers may run only Gradle's tests and Playwright's CLI. The review checklist reaches the swarm's headless reviewer through `CLAUDE.md`, which Claude Code loads in every session, so the scripts needed no change.

## Java's swarm in Docker, and an MCP server that opens a page

**The swarm tests where the full run does.** A Java project's `CLAUDE.md` calls `./docker-test.sh` the full run, but its swarm tested with Gradle on the host, which needs a Java 21 and Playwright's Chromium with its system libraries there. `orchestra.env` now makes the run before each merge `./docker-test.sh ./gradlew clean test --console=plain` and the worker's quick run `./docker-test.sh` (narrowed with `--tests` or `-Dcucumber.filter.name`), and a headless worker may run `./docker-test.sh` and nothing on the host. For a machine where Docker cannot run, the file's comments give the three host settings to put in the environment for that run.

**Several containers, one Gradle cache.** `docker-test.sh` gives every worktree's container the same Gradle cache, so the dependencies download once. Tried for real, two runs started together did not both pass: the second stopped after a minute with "Timeout waiting to lock journal cache". Gradle hands a cache lock from one process to the next by a message on the loopback network, and containers with networks of their own cannot hear each other. The containers now run with `--network=host`; with it, two runs from an empty cache both passed, in 1 min 39 s and 1 min 42 s. (The js type's container keeps its network off: it shares no cache.)

**The MCP server's browser.** The Java type's `.mcp.json` did not name a browser, and Playwright's MCP server then looks for Google Chrome, which a machine with no screen rarely has ("Chromium distribution 'chrome' is not found"). It now says `--browser chromium`, as js does. That was not enough, in either type: the server wants the Chromium build of its own Playwright version and answered `Browser "chrome-for-testing" is not installed` until it was fetched with `npx @playwright/mcp@0.0.87 install-browser chrome-for-testing` (131 MB to download, about 170 MB in `~/.cache/ms-playwright`). The steps printed after `init.sh`, each type's `CLAUDE.md` and its designer now give that command, once per machine, and the settings allow exactly it without a prompt. The kit's tests fail if the version in any of those differs from the one in `.mcp.json`.

One thing to know about that command: Playwright tidies its browser folder when it installs, and removes builds whose owner it can no longer find. On this machine it removed four older builds (a Chromium, its headless shell, a Firefox and a WebKit) left by installations that no longer exist. Playwright for Java fetches its Chromium again by itself at the next host run; a host `run-tests.sh` that used those builds needs `npx playwright install` again, or `./docker-test.sh`, which has its own.

`./test-kit.sh --full` now proves both: it starts two Java worktrees' Docker runs together from an empty Gradle cache and expects both to pass with no lock timeout, and for each type it starts the MCP server exactly as `.mcp.json` says, speaks the protocol to it, and expects the page it asked for back (fetching the browser first if the server says it is missing). The plain run starts no server and downloads nothing.

## Six more automations

**The story lock.** Nothing marked a story as approved, so anyone could edit one after the owner's OK. The kit reads approval from the history it already keeps: a story is open while its own commit, "Story: ... (awaiting approval)", is the branch's last, and locked once anything is committed after it. `own-files.sh` then refuses an edit to it from the main session and every agent but two: the `story-writer`, and an agent whose claimed task owns the file in its plan (a shared `screens.feature`). A claim made with `--files` has no plan behind it and does not open the lock. A story that is not yet in the last commit is free. The commit guard asks the same hook, so a story changed or deleted by a shell command is refused at the commit; and when the `story-writer` commits a story, the first `-m` must be exactly "Story: <name> (awaiting approval)" and the commit a new one (or an amendment of a commit that already waits), which reopens the story and makes the next session's first lines say it waits.

**The Java compile check.** `java-compile.sh` runs after each Edit or Write of a `.java` file: `./gradlew -q --offline compileTestJava`, Gradle's incremental compile of the main and test sources. When it fails, the agent is sent the file, the line and the compiler's message, three errors at most and the number of the rest. Warm, it takes under two seconds when the code compiles and about three when it does not. It says nothing without `jq` or Java, when Gradle cannot run offline yet, when the output holds no compiler error, and after 90 seconds.

**The hook auditor.** `.claude/agents/hook-auditor.md`, in the kit only, is an Opus subagent with tools to read and to run commands. It makes a scratch project with `init.sh`, feeds a hook events as `test-kit.sh` does, and tries to get past it; it reports ways round, honest work refused in error, and what held, each way round with the input, what the hook said and a row for `test-kit.sh`. The kit's `CLAUDE.md` says to run it whenever a hook changes.

**The first audit** ran on `agent-bash.sh`, `own-commit.sh` and `own-files.sh` (31 turns, $1.41) and found ways round all three. Each was checked by running it, and each fixed one is now a row in `test-kit.sh`.

Table: What the first audit found
| Hook | Way round | Now |
| --- | --- | --- |
| `agent-bash.sh` | `git diff --out""put=f`: quotes inside a word hid `--output` from the check, and the reading agent wrote a file | The hook builds the words a shell would make, quotes removed, and checks those |
| `agent-bash.sh` | In zsh, the shell Claude Code uses on this machine, `git log =(cmd)` and a glob qualifier `*(e:'cmd':)` run a command | A bracket outside quotes refuses the command, and so does a `$` outside single quotes |
| `own-commit.sh` | A commit spelt `git --no-pager commit`, `"git" commit`, `commi"t"`, `/usr/bin/git commit` or through `-c alias.c=commit` was not seen as one | Quotes are taken off before the command is read; any path to git and any options count; an alias made on the command line counts |
| `own-commit.sh` | `git -C ../other commit` and `cd ../other && git commit` were judged by the worktree the session stood in | Every worktree the command names is checked by its own rules and claim |
| `own-commit.sh` | The story-writer's message check passed "(awaiting approval)" anywhere in the command, and `--amend` onto a code commit | The first `-m` must be the whole subject; `--amend` only onto a commit that already waits |
| `own-files.sh` | Any agent could write `.git/config` or `.git/hooks/pre-commit`, and a setting there (`core.fsmonitor`) ran a command at its next allowed `git status` | A path inside git's own folder is refused for every agent and the main session |
| `own-files.sh` | A `--files` claim on an approved story opened the lock; deleting an approved story passed; a new story staged with `git add` was refused as "approved" | The lock asks whether the story is in the last commit, not in the index, and `--files` claims do not open it |

Rereading the fixed hooks turned up two more, fixed the same way: a commit spelt with a backslash (`git comm\it`), and an approved story renamed away with `git mv`, which the lock now sees as the old file leaving.

**The second audit** ran on the fixed hooks (26 turns, $1.66; a first try was cut off by the account's usage limit). Every fix from the first audit held under variations, and `own-files.sh` held on everything tried: git's folder by every path and symlink, the story lock by every spelling. It found one more way round the reading agents' hook and a class of them round the commit guard.

Table: What the second audit found
| Hook | Way round | Now |
| --- | --- | --- |
| `agent-bash.sh` | Brace expansion builds a word after the hook has looked: `git diff --{output=f,stat}` | A brace outside quotes refuses the command (`"HEAD@{1}"` goes in quotes) |
| `own-commit.sh` | More spellings of a commit: an option with its value as a separate word (`--work-tree . commit`), a redirect straight after the word, `git-commit` by its path, an alias set through `GIT_CONFIG_*` | All counted as commits; and a search for the words "git commit" no longer is |
| `own-commit.sh` | The worktree a commit lands in: `cd -P`, `cd .. && cd other`, two `-C`, `pushd`, `env -C`, `--work-tree=` | The command's moves are followed in order, each from where the last led |
| `own-commit.sh` | `chmod 644` on `own-files.sh` made the guard skip the worktree | The guard runs the hook with bash, executable or not |
| `own-commit.sh` | The story-writer's subject: `-m Code -m "Story: ..."`, `--message=`, `--squash`, `--am` for `--amend` | The command is read into its words: the first message of any spelling must be the waiting subject, options that take the message from elsewhere are refused, and git's short forms of `--amend` count |

What the second audit showed about the commit guard is a limit, not a list. It reads a command's text before the shell does, so it catches the commit as Claude writes it and the slips around it; an agent with a whole shell can still commit in ways no reading of text will see (`c=commit; git $c`, `echo commit | xargs git`, a script, git's plumbing) or edit the guard's own file. The guard now says so in its last lines. It is one of three checks and not the gate: `review-swarm.sh` compares every branch's files with its task before any merge, and the reviewer reads every diff. A check on git's own side (a `pre-commit` hook that reads the worktree's claim) would see every spelling for a claimed task; that is a story of its own.

A third audit, after these fixes, was not run: the kit's tests replay every reported input, and the live check passed again after the last change.

Left for the owner, each with its reason. An alias kept in git's config (`git config alias.c commit`, then `git c`) is a commit the guard does not see, like the plumbing below. A commit made without `git commit` (`git commit-tree` with `update-ref`, or work brought in by `git merge` and `git cherry-pick`) is not checked: it takes deliberate plumbing, and the reviewer and `review-swarm.sh` still read every branch before it merges. On a disk that ignores case (macOS), `Tests/Stories/x.feature` would reach a locked story by another spelling; this machine is Linux and it was not tried. And three honest commands are refused by the reading agents' hook, by design: a commit message with a line break or a here-document (the agents are told to use `-m "..."`, and a second `-m` is allowed), a backslash in a search pattern, and `git --no-pager`.

**Sync from the kit.** `init.sh` now writes `.claude/kit.json` (type, name, slug, the kit's commit), never overwriting one. The `/sync-from-kit <kit>` skill, which only the owner can start (`disable-model-invocation`), makes a fresh project of the same type, name and slug from the kit as it is now, in a scratch folder, and compares. It reports what the project lacks, what differs (with a reading of whether the project's side is a deliberate change or an older kit) and what is the project's own, proposes what to take, and stops for the owner's OK. After it, files are copied or merged by hand on a branch, the full tests run, and `kit.json` records the kit's new commit. A project with no `kit.json`, such as Lightlag, has its type read from `CLAUDE.md`. Since December 2026 the skill gives a fourth list, what the kit has dropped: `git diff --name-status --diff-filter=DR <the project's kit commit>..HEAD -- template/` names every file the kit has removed or renamed since the project was made, and any the project still has is proposed for removal with the owner's OK, so that an old skill or hook does not linger beside what replaced it.

**The Claude Code upgrade check.** `./test-kit.sh --live`, when every live check passes, writes the Claude Code version and the date to `docs/claude-code-version.txt` (2.1.352 on 2026-12-18); a failed run leaves the file. The `/claude-code-upgrade-check` skill, in the kit only, compares `claude --version` with it: the same, it runs nothing; different, it asks before spending the 15 to 20 cents, runs the live check and reports each failed check with what Claude Code really sent. It also compares the pinned `@playwright/mcp` and `@upstash/context7-mcp` versions with the newest published and reports, never changing a pin.

**Library docs for Java agents.** The Java type's `.mcp.json` also starts the Context7 documentation server (`@upstash/context7-mcp@4.9.15`, enabled in the settings), which has two tools, one to find a library and one to ask its documentation. `CLAUDE.md` tells agents to look up Playwright for Java and Cucumber-JVM there before guessing at an API, and says what leaves the machine: the library's name and the question, nothing of the project's code. Taking `context7` out of `enabledMcpjsonServers` switches it off. `./test-kit.sh --full` starts the server as the project would and expects its tools.

## The code has a plan

Lightlag's `CLAUDE.md` gained one section after the kit was split from it: "The code has a plan: read it before adding to it". It points at a map of the code and at a story that fails any run that breaks the plan. The kit now gives every new project the same three things.

**The section.** Each type's `CLAUDE.md` has it before the request workflow (unnumbered, so the numbered sections other files refer to keep their numbers). It names the map and the check, and gives the rules in a sentence.

**The map.** In a js project it is `js/README.md`; in a java project `src/main/java/<package>/README.md`. Its table has a row for each folder or package, in loading order: what it holds, what it may build on, and (js) whether it touches the page. The table is the source of the plan. The checks read it, and name no folder themselves, so an app grows by adding a row, never by editing a test.

Table: What holds the plan
| Type | Check | Fails the run when |
| --- | --- | --- |
| js | The story `a-place-for-everything.feature`, through `tests/layout.js` | a script is in no folder of the map; `index.html` does not load a script, or loads the folders out of the map's order; a script uses a name declared in a folder its row does not let it build on; a folder not marked as touching the page uses the page, the canvas, storage or a timer; a script is longer than 300 lines |
| java | The JUnit test `LayoutTest` | a package under `src/main/java` has no row; a class imports from a package its row does not let it build on; a source file under `src/main` or `src/test` is longer than 300 lines |

`tests/layout.js` is Lightlag's reader with the map made its source: it parses each script with acorn, without running it, and notes the names the script declares for the rest of the app and the names it uses without declaring. A name nobody declares, outside the words of the language, is the browser's, which is how it knows a script touches the page. `node tests/layout.js` prints every breach in words, and the story's steps fail with the same words. acorn and acorn-walk are pinned in `package.json` and the lockfile at the versions Lightlag uses, so the test image has them.

**The placeholder app.** So that the plan is proven before the first real request, the js placeholder is laid out to it: `js/app/counter.js` holds the rules (what is counted, how the count reads, where the beads are) and never names the page; `js/gui/page.js` shows what the rules answer; `js/main.js`, loaded last, joins them. The app behaves as before: its counter story, unit tests and screens pass unchanged. `harness.bare(['app'])` loads a folder into a bare JavaScript context with no page, and a unit test and a scenario play the counter there. The Java placeholder is one package, so its map has one row; `LayoutTest` guards its growth.

**The agents.** The planner reads the map before it plans, gives each new file to the folder the map names, and puts a new folder's row in the contract. The reviewer rejects a file put where the map does not say and a map change the plan did not ask for. The implementer and the designer read the map before adding a file.

Two things were found on the way. A Java run narrowed to one class (`./gradlew test --tests '<Class>'`, which `CLAUDE.md` recommends) failed with "Suite did not discover any tests", because the story suite found none under the filter; the suite now allows that (`@Suite(failIfNoTests = false)`). And `run-tests.sh` checked the syntax of `js/*.js` only, so it now reaches two folders deeper.

What stayed in Lightlag: its catalogue of ships, items, celestial objects and crew, its notice board, the `--soak` run and the fixed path of its checkout.

The kit's tests check the texts and files in every run, break a Java project's plan twice in their one real Gradle run, and under `--full` break a js project's plan five ways in its test container, expecting each failure in words.

## Unit tests and 100% coverage

Lightlag gained a way of unit testing after the kit was split from it, on GitHub's main: a unit test loads only the part of the game it is about, each rule with a number in it has a test named for the rule, and a full run ends with a coverage stage that names the functions no test ran. The kit now gives every new project the same, lifted from Lightlag for the js type and built from the Java equivalents for the java type. One thing is stricter than in Lightlag, where the coverage stage reports and never fails: in a new project a full run fails below 100% coverage, and both placeholder apps start at 100%.

**The rule.** Each type's `CLAUDE.md` has a section "Unit tests: no code without them", before the request workflow, whose step 3 points at it. Code is not done until every function added or changed has a unit test, written with it in the same commit. A rule with a number in it gets a test of its own, named for the rule in a plain sentence that holds the number, and each number is checked in one test only. The 100% is never lowered, and no code is left out of the measure, without the owner's OK: the answer to a gap is a test, or deleting code nothing needs.

**The agents.** The planner gives each task that owns code the unit test files for it, and puts each rule's sentence in the contract. The implementer writes the tests with the code and is not done while a function or rule of its own has none. The reviewer rejects a new or changed function no unit test calls, a rule's test not named for its rule, a unit test of the rules that loads the page, and any change that lowers the 100% or takes code out of its measure. The test-runner reports the coverage line, and what never ran when the run fails on it.

Table: How each type unit-tests and measures
| | js, lifted from Lightlag | java, the equivalents |
| --- | --- | --- |
| A unit test loads | one part of the app by name, `part('app')`: the folder and the folders its row in the map may build on, in a bare JavaScript context with no page | plain JUnit 5, with no browser and no server, for every package the map does not mark as serving the web |
| Held by | the story `one-part-at-a-time`: only `gui-<subject>.test.js` and `harness.test.js` may load the whole page | `LayoutTest`: every class has `<Class>Test` in its package, and a test outside the web layer imports no Playwright, page object or `TestApp` |
| A test for each rule | `tests/unit/rules-<subject>.test.js`, and the story `rules-one-at-a-time`, which lists the rules and fails on a rule without its test, a test it does not list, or a rules file it does not run | a test whose name holds the rule's number |
| Coverage tool | Node's own record (`NODE_V8_COVERAGE`), read by `tests/coverage.js` with acorn: no new package | JaCoCo, Gradle's own plugin, version pinned in `build.gradle.kts` |
| What is measured | every script `index.html` loads, in characters, without comments or blank space, over the unit tests and the stories (the screens are staged in jsdom in every run, since a browser's photographs are not measured) | every class under `src/main/java`, by lines and by branches, over the JUnit tests and the stories together |
| A full run fails unless | all the tests together ran 100% of every script, and the unit tests alone 100% of the rules: the folders the map does not mark as touching the page | 100% of lines and 100% of branches ran |
| What a failure names | each script's functions that never ran, with their lines, and the lines holding code that never ran; for the rules, the lines the unit tests alone did not run | each file's lines never run, and each line's branches never taken |
| Narrowed runs | `--story` and `UNIT_TESTS` measure only with `--coverage`, marked as narrowed, and are never held; `--quick --coverage` holds the 100% without photographs; `--no-coverage` drops the stage; `--plan` lists a run's stages | `--tests` and `-Dcucumber.filter.name` are neither measured nor held |

**In a js project.** `harness.part()` reads the map: `part('app')` is `js/app` and whatever its row may build on, and a folder that touches the page is refused. `tests/rules.js` gives a rules file `rules('app')`, whose tests are each handed a fresh part, and can run them on a copy of the app with one number changed as it loads (`RULES_EDIT`), which is how the story sees that a wrong number fails exactly the test named for its rule. The placeholder's seven rules (how a count reads, twelve beads to a row, 36 px from bead to bead, and so on) are in `rules-counter.test.js`; the page is tested in `gui-counter.test.js`. `tests/coverage.js` is Lightlag's, with two additions: for each stage alone it keeps the lines that stage did not run, and `--hold` fails the stage below 100%. The 100 is a constant in the script, not an option. The coverage stories measure a made-up app of two folders (`tests/fixtures/coverage/`), also Lightlag's.

**In a java project.** `./gradlew test` is finalized by a `coverage` task that reads JaCoCo's XML report, prints `Coverage: 100% of lines, 100% of branches` and, below 100% of either, names what never ran and fails the build. It runs only when the tests passed, and not at all on a narrowed run. Cucumber's filter on JUnit 5 keeps a scenario only when the regex matches its whole name, so the examples in `CLAUDE.md` and `tests/README.md` read `-Dcucumber.filter.name=".*plural.*"`: a bare word skips every scenario, and Gradle still says the build passed. The kit's tests run the README's example and check that the scenario it names ran and the other two were skipped. The placeholder's `App` changed a little so that every line and branch of it can run in a test: the choice of port is a method (`port(args, env)`), `main` hands its arguments, the environment and the output to `run`, which a test calls and stops, and the closing of each exchange is apart from the answering, so JaCoCo sees no branch of the compiler's own. `AppTest` grew from three tests to nine. The page's own script runs in the browser, where JaCoCo does not measure; the stories play it.

**The design documents.** Each type's `docs/design.md` has a short section on unit tests and coverage, and `{{coverage}}` is filled in from the last full run: `tests/out/coverage.json` in a js project, JaCoCo's report in a java one.

What stayed in Lightlag: its own rules files and their scene-setting kit (`flight()`, `society()`), the toolbox's test, and the long haul as a third measured stage.

The kit's tests check the texts and files in every run; with Gradle they run a fresh Java project to its 100%, then add a method no test calls and an `if` taken one way only and expect each named, then run it narrowed and expect a pass; and under `--full` they read a js project's full run for its 100%, add a function nothing calls, a branch only a story reaches and a GUI function nothing reaches, and expect each named.

## Five things from Lightlag

The weekly sync check compares Lightlag with the kit's template. Its first run, in December 2026, found five things Lightlag had gained that new projects lacked, and the kit now has all five.

**A model for every job.** Each agent's file names a full model id (`claude-sonnet-5-5`, never `sonnet`, so it means the same model next year) and, for the reviewer, the screen-describer and the shipper, an effort of `low`. The orchestra's table in `.claude/orchestra.md` lists the same agents, models and efforts for the session that hands the jobs out, and `.claude/check-agents.sh` holds the two to each other: an agent with no row, a row with no agent, a model or effort changed in one place only, or a short model name fails it, naming the agent, both values and the two files to change together. A row whose job a type lacks (the screen-describer in a java project) says "(where the project type has one)" and is not missing. Every test run calls the check before its tests start: the js `run-tests.sh` (quiet when it passes, so a quiet run stays a few lines) and the java `docker-test.sh` (before Docker is asked for anything). The swarm's defaults now follow the agents' files: workers on the implementer's model, reviews on the reviewer's, and `--best-of` racing the implementer's model against the planner's. Lightlag checks a third copy of the table in its story; the kit keeps two.

**Three more agents.** The `unit-tester` writes a task's unit tests before its code, one per rule and named for it, and checks each fails because the rule is not built yet. It claims its task like an implementer, and `own-files.sh` then lets it change only the unit tests among the task's files: in a js project the files under `tests/unit/`, in a java one the `<Class>Test` files in `src/test/java/`, never the steps, page objects, support or story runner, which say what the stories prove. `commit-first.sh` sends it back once to commit, as it does an implementer. The `screen-describer` (js only, since a java project has no screen pictures) reads the diff pictures of changed screens with only Read, Grep and Glob and says what changed and whether the task explains it; `--accept` stays with the main session. The `shipper` stages files by name, leaves out `tests/out/` and anything holding a key, gathers the artifact's files, and pushes only when its brief quotes the owner asking for that push. The orchestra's steps now go in Lightlag's order: story, OK, plan, unit tests, code, full run, changed screens described, review, design doc, ship. A swarm worker still writes its tests with its code.

**Two screen stories, one file of unit tests, fonts first (js).** `two-browsers.feature` and `docker-packages.feature` hold behaviour the js type already had but never tested: each browser's screens and baselines kept apart, `--accept` accepting in every browser the last run used, a host Chrome's baselines kept as `chromium-host`, and the picture comparer and cucumber-js found where the Docker image keeps its packages. `tests/screens.js` exports `baselineBrowser` and `loadPixelmatch` for them, and the stories' browser names its baselines with the same function. `docker-test.sh` passes `UNIT_TESTS` into the container, so one file of unit tests runs in Docker. And the stories load every font face before the story's script runs, since the canvas does not wait for a face it has not used yet.

## Docker work, with Docker's own skills

Docker publishes skills for coding agents at github.com/docker/skills, as the Claude Code plugin `docker-skills` (11 skills, Apache-2.0). A project made by the kit tests in Docker, and until December 2026 its agents wrote and reviewed Docker files from memory. Now a project asks for the skills, names the one that goes with each kind of Docker work, lets three agents load them, and asks the owner before a Docker command that deletes. A project uses four of the eleven; the other seven are for Docker Sandboxes and Docker Agent, which the kit does not use.

**How a project gets them.** `.claude/settings.json` names Docker's marketplace under `extraKnownMarketplaces` (the GitHub repository `docker/skills`) and turns the plugin on under `enabledPlugins` (`docker-skills@docker`). Nothing of the skills is copied into the project and no version is pinned: they stay Docker's and follow Docker's releases. Claude Code does not install a plugin because a project's settings name it, so the steps printed after init and `CLAUDE.md` give the two commands, once per machine: `claude plugin marketplace add docker/skills`, then `claude plugin install docker-skills@docker`. An owner who has turned the plugin on in claude.ai has it already, in cloud sessions and in the terminal, and needs neither. Installing stays the owner's step (the settings allow neither command), and a session that lists no `docker-skills` skill says so, with the commands, and goes on with care rather than claim a skill it did not use.

**Which skill for which work.** `CLAUDE.md`, where it says how the tests run in Docker, has this table, and says to load the skill before the work, not after. A plain test run (`./docker-test.sh`) needs none.

| Docker work | Skill |
| --- | --- |
| Changing the test image (a Dockerfile, `.dockerignore`) or how `docker-test.sh` runs it | `docker-build-strategies` |
| Putting something new into Docker: a first Dockerfile, a database, another service | `docker-project-foundations` |
| Writing or changing a `compose.yaml` | `docker-compose-patterns` |
| Any Docker command that deletes, kills or resets | `docker-destructive-guardrails` |

**Who can load them.** A subagent whose `tools:` leaves out `Skill` cannot load any skill, and before this none of the kit's agents had it. `planner`, `implementer` and `reviewer` now do. The planner loads `docker-project-foundations` before it plans something new in Docker, and names in the task's prompt the skill its implementer loads. The implementer loads the skill before it changes a Docker file. The reviewer has a ninth check, for Docker files: it loads the skill for the file, reads the diff against it, and rejects what breaks a rule unless a comment beside the line says why. A headless swarm worker and its reviewer have `Skill` among their allowed tools too (`.claude/swarm-lib.sh`, `review-swarm.sh`). The other agents change no Docker file and are as they were. The `test-runner` never cleans Docker up to make a run start: a Docker that is full, stuck or missing is one line in its report, and it removes nothing.

**Commands that delete ask first.** The settings' `ask` list holds 18 Docker commands, so Claude Code asks the owner before any of them, in every permission mode: `docker system prune`, `container prune`, `image prune`, `volume prune`, `network prune`, `builder prune`, `buildx prune`, `rm`, `rmi`, `image rm`, `container rm`, `volume rm`, `network rm`, `kill`, `buildx rm`, `context rm`, `compose down` and `compose rm`. `CLAUDE.md` has Claude say first exactly what will be lost, which is the rule of the `docker-destructive-guardrails` skill. `./docker-test.sh` still runs without a question and removes only its own container (`docker run --rm`), and a headless swarm worker cannot run `docker` at all. Like the git rules beside them, these match a command as Claude writes it, so they are a net for the plain case: another spelling, such as `sudo docker`, is not caught.

**The kit's own Docker files, read against the build skill.** The js type's `.devcontainer/Dockerfile` now starts with `# syntax=docker/dockerfile:1` and names both its stages (`deps`, `test`). `npm ci` reads `package.json` and `package-lock.json` from bind mounts, so neither becomes a layer, and only `node_modules` comes over from the npm stage (`COPY --link`). What npm and apt download goes to cache mounts, so no layer has to clean up after them; Debian's `docker-clean` file goes first, or the apt cache would stay empty. The image's folder is set before anything runs in it. `docker-test.sh` builds with `DOCKER_BUILDKIT=1`, because the mounts need BuildKit and a Docker older than 23 does not use it unless told. Docker's own build check (`docker build --check`) finds nothing in the file. The base images stay pinned to a version, and `.dockerignore` still lets in only the two npm manifests.

**What the read of the Docker files left as it is:**

- The js image sets no user of its own, and a comment in the Dockerfile says why: `docker-test.sh` always runs the container as the owner's own user (`--user "$(id -u):$(id -g)"`), so what a run writes into the mounted worktree is theirs, and that id differs from machine to machine.
- It has no `ENTRYPOINT`, `EXPOSE` or source label, also with a comment: `docker-test.sh` names the command for each run, nothing in the container listens, and a new project has no repository address yet.
- The Java `docker-test.sh` keeps `--network=host` (Gradle hands its cache lock from one container to the next over the loopback network) and `--ipc=host` (Chromium keeps its pages in shared memory, and a container's own 64 MB is too little), each with its reason above the line.
- `.devcontainer/devcontainer.json` still opens the dev container as root (`remoteUser`). This story changed how the image is built, not who uses it in VS Code; it is listed here for the owner to decide.

**Working on the kit.** The kit's own `CLAUDE.md` has a Docker file under `template/` changed with `docker-build-strategies` loaded and proved with `./test-kit.sh --full`, and `/add-project-type` has a new type's Docker files written with `docker-project-foundations` and then `docker-build-strategies`. Where the machine has the plugin, `./test-kit.sh --live` has its real implementer load `docker-build-strategies` with the Skill tool, started headless with the same allowed tools as a swarm worker; where it has not, the check says it was skipped and gives the two commands.

## One loop, one name: the story-first-request skill

Until December 2026 a project had two skills for the owner's loop, one for its start and `/ship-it` for its finish, with the middle told in `CLAUDE.md` and the orchestra's page. The owner also has a skill on their claude.ai account, `story-first-request`, that tells the same loop for any repo of theirs. Nothing in a project named it, so which text a session followed depended on where it ran.

**The skill.** Every request in a new project runs through the `/story-first-request` skill, which every type gets from `template/common/`. Its description says it handles every feature, change or fix in the repo and is loaded before anything else is done about a request. "Before any code" is: read `CLAUDE.md`, `tests/README.md` and the stories; the main session makes the branch (and a worktree when local); the `story-writer` writes `tests/stories/<task>.feature` and commits it alone as "Story: ... (awaiting approval)"; the owner is shown the whole story and the choices made; stop. "After approval" is: the plan, the unit tests and the code as the orchestra's page says, the full run that must exit 0, the design document as `.odt`, the merge to main locally with the full run again, the app for the owner to try, the report, and no push until the owner says so. It hands that finish to `/ship-it` and leaves each type's commands to `CLAUDE.md`, so the same file serves js and java and nothing is told twice. It also says that a change to an approved story goes back through the `story-writer` and the owner's OK, and that it is for the session the owner talks to: a subagent or a swarm worker with one task of a plan carries on with that task. The skill that used to start a request is folded into it, so there is one way in.

**Sent there every time.** A skill is loaded when Claude judges it fits, so four places say that it does. `CLAUDE.md`'s request workflow opens with it, in both types: the main session loads the skill before anything else, for every feature, change or fix, however small, and the skill and that section are one loop. The orchestra's steps begin with it. `PROJECT-INSTRUCTIONS.md`, the text suggested for a claude.ai project, tells Claude to run the repo's skill for every request, and for a repo without the kit to clone github.com/ohagandavid/claude-kit and run its `init.sh`. And `status.sh` gives each new session one line: every request from the owner runs through `/story-first-request`, the story and the owner's OK before any code. A worktree with a claimed task is not told, because an implementer or a swarm worker that read it might start a story of its own; nor is a project that lacks the skill.

**Beside the owner's own.** The project's skill sits beside a skill of the same name on the owner's claude.ai account. Claude Code brings account skills into cloud sessions and into terminal sessions signed in with that account, and keeps the names apart: in a project the short name is the project's own and the account's becomes `/anthropic-skills:story-first-request`. If a session loads that one, the account's stands aside for it, because its own text says to follow a repo's `CLAUDE.md` and skills. A session not signed in as the owner, or with the sync switched off, has only the project's, which is why the kit carries the loop itself.

**Projects made earlier, and the kit itself.** `/sync-from-kit` lists the new skill among what an older project lacks and the old one among what the kit has dropped. The kit's own `CLAUDE.md` says a request on the kit is the same loop, with what differs: `./test-kit.sh` for the tests, `docs/make-kit-doc.sh` for the document, and no artifact.

**The hook, audited.** `status.sh` changed, so the `hook-auditor` tried it in scratch js and java projects whose paths hold a space. In ordinary use it found nothing wrong: the line appears and stays away as the story says from a subfolder, a symlinked project, a detached HEAD, a repo with no commits, a submodule and without `jq`, and a claim in one worktree silences only that worktree. It found four edge cases, all fixed here with their rows in `test-kit.sh`:

| It tried | What happened | Now |
| --- | --- | --- |
| A session that inherited `GIT_DIR` from the main checkout (Claude started from inside a git hook or alias), in a claimed worktree | Git obeys the environment over `-C`, so the hook described the main checkout and told a claimed worktree the line | The hook unsets git's own variables and reads the folder it was given |
| A claim file that cannot be read (damaged, or `own-task.sh` not executable) | The request line was held back and nothing was said in its place | It says a task is claimed here, that the claim cannot be read, and how to drop it |
| A `cwd` in the hook's input that is not a real folder | No output at all | It falls back to the folder the hook runs in |
| Standard input closed | The hook waited for ever on its own pipe (so did the version before this change) | Standard input is read only when it is open |

An empty skill file also no longer counts as a skill. Left for the owner, each with its reason. The other hooks find the claim with the same git call and read standard input the same way, so they probably share the first and last of these; the auditor did not test them, and Claude Code always pipes JSON in and does not set `GIT_DIR`, so they wait for a story of their own. A claim left behind in the main checkout keeps the line from the owner's own session there until `.claude/own-task.sh --clear`; the session is still told of the claim, and `CLAUDE.md` still sends it to the skill. And a very long first line in `tests/out/fails.txt` is printed whole, which is older than this change.

**Proved with the real thing.** `./test-kit.sh --live` now runs a second, short session on Haiku: a fresh js project on a clean main is given "Add a Reset button that sets the count back to nothing" and nothing else, with tools to look and to load a skill but none to change a file, and four turns. The probe hook records what it reaches for; the check is that its first act, a look at the files aside, is loading the skill, and that it tries to change no file of the app. This puts the live check at 15 to 20 cents, where it was 10 to 15. The session was written in a cloud thread, where Claude Code cannot sign in, so its first real run is the owner's next `./test-kit.sh --live`.

## Where this came from

The roles, contracts first, a worktree per worker, file ownership checked before any model is asked, a reviewer giving a JSON verdict, merging one at a time with the full tests, and the retry caps follow the owner's Google AI Mode research on swarming a coding project with several models. The kit differs in three ways: every model is Claude (the reviewer differs from the coder by model, not by vendor), it uses Claude Code's own headless mode and subagents rather than CrewAI or LangGraph, and a failed merge is never undone by rewriting history.

## Testing the kit

`./test-kit.sh` plays the stories `tests/stories/orchestra-js.feature` and `java-orchestra.feature` against `init.sh` and the swarm scripts in temporary folders, with a stand-in for Claude Code that logs its arguments and acts out workers and reviewers (writing, straying, breaking tests, running out of turns, being rejected), so no model is called. For the Java type it also runs Gradle for real: once with a scenario that fails on purpose, to see its trace kept and no other, and four times for the coverage (a clean run, a run with a gap, two narrowed runs); `--no-gradle` skips those, and it checks that a js project comes out byte for byte as the orchestra-js merge made it. `./test-kit.sh --full` also makes a project of each type and runs its full Docker test run. The scripts were also run once for real: a one-task plan swarmed, reviewed and merged by Haiku for two cents.

The stand-in and the hand-written hook inputs can only show that the kit agrees with what it believes Claude Code does. `./test-kit.sh --live`, run only on request, checks the belief: it makes a js project with a remote whose main lacks the plan, adds a probe hook that records what each hook is sent and what a subagent's worktree holds at that moment, and has one real session on Haiku start an `implementer` and a `reviewer`. It checks that the implementer's worktree holds the unpushed plan and starts from the task branch's last commit, that its claim succeeds, that the reviewer's `git log` runs and its `node` never does though the session allows node, and that the hooks are sent the agent's name and the subagent's own worktree as `cwd`. A check that fails prints what Claude Code really sent. The first run passed its 13 checks and cost 14 cents; without Claude Code on the machine it says so and skips. A second, short session checks that a request is met with the `/story-first-request` skill ("One loop, one name", above).

## The kit on GitHub

The kit lives at `https://github.com/ohagandavid/claude-kit`; every working copy is a clone of it. The README's "Use it" starts with `git clone https://github.com/ohagandavid/claude-kit`, and the instructions pasted into a new claude.ai project say to clone the kit from there, run `./init.sh --type <type> <folder> "<Project Name>"` from it and commit what it adds on its own branch.

On every push and every pull request, GitHub runs `./test-kit.sh` (`.github/workflows/test-kit.yml`) on Ubuntu 24.04. The workflow checks out the whole history, since one check compares a js project with the last merge's, sets up Java 21 with Gradle's cache and Node 22, installs the system libraries Chromium needs for the Java type's Playwright version (and libatomic1, which the Node binary inside Playwright for Java needs; a bare Ubuntu lacks it), and runs `./test-kit.sh` as it is, the Gradle runs included. It may only read the repository, keeps no credentials after the checkout and uses no secrets, and the stand-in for Claude Code means nothing costs. A failing test fails the check. A last step, which runs whatever happened, writes the totals and each `FAIL` line into the run's summary, or says that the run stopped before its totals. `--full` and `--live` run only on a machine with Docker and Claude Code.
