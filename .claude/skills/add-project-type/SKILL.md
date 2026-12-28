---
name: add-project-type
description: Add a new project type to the starter kit (template/<type>/), with everything init.sh, the orchestra and test-kit.sh expect of a type. Use when the owner asks for a new kind of project (Python, Go, a CLI...).
---

# Add a project type

Story first, as for any request (the kit's CLAUDE.md): the story says what a project of the
new type is, how it is tested, and what its placeholder app does. After the owner's OK:

1. **`template/<type>/TYPE`**: one line, shown by `./init.sh --list-types`.
   **`NEXT`**: the steps printed after init (`__DEST__` is the project folder), the owner's
   sign-in to Context7 among them.
   Neither is copied into the project.
2. **`CLAUDE.md`**, modelled on `template/js/CLAUDE.md` or `template/java/CLAUDE.md`:
   `**Project type: <Name>**` near the top, the request workflow, the test commands, the
   type's rules and review checklist, what an artifact leaves out (if it has one), what
   each agent's job means here, and last `## <n>. The orchestra` with `@.claude/orchestra.md`.
   Its section on testing keeps the five Context7 points (look an API up, whose the sign-in
   is, what a lookup sends, switching it off, being without it), with the type's own
   libraries, the file that pins them, and where they are installed.
3. **`.claude/agents/designer.md`**: the type's designer (`isolation: worktree`, claims its
   task first, like the implementer), with Context7's tools on its `tools:` line as in js's
   and java's, and with Playwright's and `TaskStop` too if the type has that server: its file
   then says how the designer serves its worktree's page, and to open no other. The other
   agents come from `template/common/` unchanged; don't copy them.
4. **`.claude/settings.json`**: start from java's. Allow the type's test and build commands,
   `.claude/own-task.sh`, `.claude/hooks/status.sh`, the swarm scripts and local git; keep
   the same ask and deny lists (push: ask only if a push deploys, otherwise deny); keep
   every hook (`own-files.sh`, `own-commit.sh` and `agent-bash.sh` on Bash, `commit-first.sh`
   on Stop and SubagentStop, `status.sh` on SessionStart), `"worktree": {"baseRef": "head"}`
   (without it a subagent's worktree starts from the remote's main and lacks the plan), and
   `enabledMcpjsonServers` naming each server in its `.mcp.json`, with `mcp__context7__*` in
   the allow list, so a lookup asks nothing, and `mcp__playwright__*` beside it if the type has
   the browser, with `mcp__playwright__browser_run_code_unsafe` in the ask list: that tool can
   run any code on the machine. Keep Docker's skills too: the
   marketplace `docker` under `extraKnownMarketplaces`, `docker-skills@docker` under
   `enabledPlugins`, and the Docker commands in the ask list.
   A type-only hook goes in `template/<type>/.claude/hooks/`, like js's `js-syntax.sh` and
   java's `java-compile.sh`: give the type a check that runs as each file is saved.
5. **`.claude/orchestra.env`**: `TEST_CMD` (the full run before each swarm merge),
   `QUICK_TEST_CMD`, `WORKER_BASH` (only the test commands a headless worker needs).
6. **`docker-test.sh`** and a **placeholder app** whose tests, stories and design doc pass,
   so the pipeline is proven before the first real request. Write the type's Docker files (a
   Dockerfile, `.dockerignore`, `docker-test.sh`) with Docker's skills loaded:
   `docker-project-foundations` first, then `docker-build-strategies`; where a file differs
   from a rule on purpose, a comment says why. Its `CLAUDE.md` section on testing gets the
   table of which skill goes with which Docker work, and its `NEXT` the two install commands. **Unit tests and coverage**, as
   in js and java (`tests/stories/unit-tests.feature`): the type's own unit test runner, a
   coverage tool whose measure a full run holds at 100% (failing below it and naming what
   never ran, never held on a narrowed run), a placeholder app that starts at 100%, a
   check that every unit of code has its test, a "Unit tests" section in its `CLAUDE.md`,
   and `{{coverage}}` in its design doc; its failures in
   `tests/out/fails.txt` if it can, which `status.sh` and `test-runner` read.
7. **`.mcp.json`**: Context7's own server, at the address the other types name
   (`test-kit.sh` fails when they differ; its rule and skill come from `template/common/`),
   and a browser or other MCP server if it helps:
   pinned version, headless, and a command that serves the type's page to it, since it
   refuses a page opened as a file.
8. **`test-kit.sh`**: a scenario that makes a project of the type and checks its files,
   placeholders, settings (the hooks included) and env; extend "env and checklist are all
   that differ in .claude/" if the type adds its own `.claude/` file. `--full` picks the new
   type up by itself.
9. **Docs**: a section for the type in `README.md` (and the "Use it" list) and in
   `docs/design.md`, then `docs/make-kit-doc.sh`.
10. `./test-kit.sh` exits 0 (and `--full` once, if Docker can build here); merge locally.
