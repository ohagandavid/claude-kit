# The orchestra: how the main session conducts

The main session (the one the owner talks to) is the conductor. It keeps the thread with
the owner, makes the decisions the owner must see, and hands the work to subagents
(`.claude/agents/`) and, for bigger requests, to the swarm scripts. It does little of the
writing itself, so its context stays small and each job runs on the model that suits it.

| Agent | Model | Effort | Takes |
| --- | --- | --- | --- |
| `story-writer` | `claude-fable-5-2` | | Step 2: the Gherkin story, committed alone, then stops for the owner's OK |
| `planner` | `claude-opus-5-6` | | Step 3: the architect's spec and contract, and the task graph (`docs/plans/<task>.md` and `.json`) |
| `unit-tester` | `claude-sonnet-5-5` | | Step 4: a task's unit tests, one per rule, before its code, in its own worktree |
| `implementer` | `claude-sonnet-5-5` | | Step 5: one task each, in its own worktree, only the files the task owns |
| `designer` | `claude-sonnet-5-5` | | Step 5: visible changes and screens (where the project type has one) |
| `test-runner` | `claude-haiku-5-5` | | QA: every test run, reported as a few lines |
| `screen-describer` | `claude-haiku-5-5` | low | Step 7: what changed on each changed screen, from its diff picture (where the project type has one) |
| `reviewer` | `claude-fable-5-2` | low | Step 8: every diff before it merges, a JSON verdict, never edits |
| `doc-writer` | `claude-haiku-5-5` | | Step 9: the design document, from the final diff |
| `shipper` | `claude-haiku-5-5` | low | Step 10: the commit, the artifact's files, and the push on the owner's word |

The coordinating (the plan's summary, the briefs, checking what comes back, merging, and
every word to the owner) stays with the main session, on whatever model the owner runs it.
Opus plans, where a mistake is the most expensive; Fable writes the story and reviews; Sonnet
writes the tests and the code; Haiku does the high-volume, low-judgement work.

- **Start each agent by name** with the Agent tool (`subagent_type: "unit-tester"`): its file
  names its model and effort, so handing a job over is what puts it on them. If a session
  doesn't offer an agent by name, start a general-purpose one with the table's model and
  effort, and tell it to read CLAUDE.md and then follow `.claude/agents/<name>.md`.
- **A session already on a job's model** may do that job itself, except a job with an effort
  of its own: that one always goes to its agent. No session changes its own model or effort
  to fit this table; the main session's are the owner's to set.
- **To move a job** to another model or effort, change the agent's file and this table
  together: `.claude/check-agents.sh` holds the two to each other (full model ids only, such
  as `claude-sonnet-5-5`), and every test run calls it before the tests start.
- **The planner's model needs Claude Code 2.1.354 or later**: `claude-opus-5-6` runs on no
  older one, so update Claude Code (`claude update`) before the planner is started. Where
  the kit says only `opus` (`fallbackModel`, `FALLBACK_MODELS`), Claude Code picks the
  version: `opus` means Opus 5.6 from Claude Code 2.1.354.
- **When a usage limit stops a subagent** (it ends with "You've hit your Fable limit · resets
  3am", or the like), start it again with the Agent tool's `model` one step down: fable →
  opus → sonnet → haiku, or the order `FALLBACK_MODELS` gives in `.claude/orchestra.env`.
  Tell the owner which model did the job and when the limit resets. If that model is at its
  limit too, go one further down; when haiku's is used up as well, stop and tell the owner
  when to try again. Claude Code's own fallback (`fallbackModel` in `.claude/settings.json`:
  opus, then sonnet) takes over by itself when a model is busy or unavailable, but not when a
  limit is used up. `swarm.sh` and `review-swarm.sh` step down the same way for their runs.

## A request, step by step

Before step 1 the main session loads the `/story-first-request` skill, for every request,
however small: it conducts these steps and says where to stop for the owner.

1. **Branch** (the main session), as in the request workflow above.
2. **Story**: hand the request to `story-writer`. Show the owner the whole story and the
   choices it lists, and **wait for their OK**. Nothing else starts before it.
3. **Plan**: hand the approved story to `planner`. Read its summary. Tell the owner about
   any risk it raises; otherwise carry on. Commit the plan on the task branch.
4. **Unit tests**: for each task that owns code, a `unit-tester` writes the task's unit
   tests first, in its own worktree; they fail until the code exists. Merge its branch into
   the task branch, so the implementer's worktree starts with the tests.
5. **Build**, one of two ways:
   - **In the session** (one to three tasks, or tasks that must go in order): start an
     `implementer` (or `designer`) per task with the task's entry from the plan: its
     prompt, `owns`, `reads`, and the spec. Tasks with no `after` between them can run at
     the same time. Merge each finished worktree branch into the task branch yourself,
     one at a time, after `reviewer` approves it and `test-runner` passes it.
   - **Swarmed** (several independent tasks, or work the owner wants done unattended):
     `./swarm.sh docs/plans/<task>.json` starts a headless worker per ready task, then
     `./review-swarm.sh docs/plans/<task>.json` checks ownership, has a reviewer on the
     reviewer's model read each diff, merges the approved ones one at a time with the full
     tests, and sends rejections back. Repeat both while tasks wait on others. Read only
     their summary lines. A swarm worker writes its unit tests with its code (step 4 is for
     work in the session), and keeps its last report to 600 characters.
   - **A task the swarm can't do**: Claude Code won't let a headless worker write anything
     under `.claude/`, or `.mcp.json`, so `swarm.sh` starts no worker for a task that owns
     them and says so. Do it in the session: `./swarm.sh --session docs/plans/<task>.json
     <task-id>` makes its worktree, branch and claim (and comments on its issue); you do the
     task there yourself and commit (the worktree sits beside this folder, so Claude Code asks
     before editing there unless you add it with `/add-dir`), and `review-swarm.sh` reviews
     and merges it with the rest. A rejection of a branch the session made comes back to you,
     not to a worker.
6. **Full run**: `test-runner` with the full run, which includes the coverage (it fails below
   100%); a failure goes back to the task's `implementer`.
7. **Changed screens**: when the run reports changed or new screens, hand their names and a
   line on what the task meant to change to `screen-describer`, and decide from its words
   which to accept (`--accept` is yours, never an agent's).
8. **Review**: `reviewer` on the whole branch against the story.
9. **Document**: `doc-writer` updates the design document.
10. **Ship**: `shipper` commits what is left and gathers the artifact's files; you merge to
   main locally and publish the artifact, and **never push without the owner's say-so**: when
   they give it, hand the push to `shipper` with their own words.

A small change (one file, obvious) needs no plan: story, then one `implementer` (it writes
the unit tests with the code), then `test-runner` and `reviewer`.

## Rules every player keeps

- **Contracts first.** Only `planner` changes the contract in the spec. Anyone who needs
  it changed tells the main session, which asks `planner` (and the owner, if the story changes).
- **One owner per file.** A task changes only the files in its `owns`, and a hook
  (`.claude/hooks/own-files.sh`) holds every agent to it before each Edit or Write:
  - an `implementer`, `designer` or `unit-tester` first claims its task in its worktree,
    `.claude/own-task.sh docs/plans/<task>.json <task-id>` (or `--files a,b` for a change
    with no plan); until then its edits are refused, and afterwards any file the task
    doesn't own, or the contract, is refused with the reason; a `unit-tester` may change
    only the task's unit test files (`tests/unit/` in js, the `<Class>Test` files in Java);
  - `planner` edits only `docs/plans/`, `story-writer` only `tests/stories/`, `doc-writer`
    only `docs/`;
  - `swarm.sh` makes each worker's claim before it starts;
  - the main session is free unless it claims a task itself. `.claude/own-task.sh` shows
    the claim in a worktree, `--clear` drops it; claims are never committed.
  The edit hook doesn't see shell commands that write files, so a second hook
  (`.claude/hooks/own-commit.sh`) checks every changed file in the worktree against the
  same rules when a `git commit` runs, and refuses the commit with the files to undo.
  `review-swarm.sh` still rejects any branch that strays before a model is asked.
- **An approved story is locked.** While a story's own commit ("Story: ... (awaiting
  approval)") is the branch's last, the main session or the `story-writer` may amend it as the
  owner asks. Once work is committed after it, `own-files.sh` refuses changes to it: hand the
  change to the `story-writer`, whose commit must again say "(awaiting approval)", and wait
  for the owner. A story file a plan's task owns (a shared `screens.feature`), and a story
  git does not know yet, are not locked.
- **Readers only read.** `reviewer`, `planner` and `story-writer` get the few git commands
  their job needs and nothing else (`.claude/hooks/agent-bash.sh`): `git diff`, `log`, `show`
  and `status` for the reviewer, `log`, `diff` and `status` for the planner, `status`, `log`,
  `add` and `commit` for the story-writer. One command per call, no pipe, redirect, `&&` or
  `;`. (The commands listed in an agent's `tools:` limit nothing in Claude Code; the hook does.)
- **Docker work with Docker's skills.** `planner`, `implementer` and `reviewer` have the Skill
  tool, and load the skill CLAUDE.md names (section 2) before they plan, change or review a
  Docker file (a Dockerfile, `.dockerignore`, a `compose.yaml`, `docker-test.sh`); a headless
  swarm worker and its reviewer may too. The other agents change no Docker file and have no
  Skill tool. Nobody cleans Docker up to get past a failure: a Docker command that deletes
  asks the owner first (the settings), and the `test-runner` reports a Docker that is full or
  stuck and removes nothing.
- **Library docs with Context7.** `planner`, `unit-tester`, `implementer` and `designer`, the
  agents that write against a library, have Context7's tools on their `tools:` line, and look
  an API up before they guess at it (CLAUDE.md, section 2); a headless swarm worker may too.
  An agent with a `tools:` line gets nothing that is not on it, so an MCP server it needs is
  named there: `mcp__context7__*` is the server in `.mcp.json`, `mcp__Context7__*` the owner's
  connector, in a cloud session. The other agents write against no library and go without.
- **The browser is the designer's.** Where the project has Playwright's MCP server, the
  `designer` has its tools on its `tools:` line (`mcp__playwright__*`), to open the project's
  own page, read it and click through it (CLAUDE.md, section 2), and `TaskStop`, to stop what
  it started to serve that page. The main session has both already; the other agents, and a
  headless swarm worker, do without.
- **A headless run names its tools.** Claude Code uses the allow list in `.claude/settings.json`
  only in a folder whose own trust dialog someone accepted, and `claude -p` never shows the
  dialog. So in a new project, a swarm worktree or a scratch folder, a headless run prints
  "this workspace has not been trusted": the project's allow list was ignored, even inside a
  trusted folder, so a tool refused then is one the run didn't name. When you start
  `claude -p` yourself, for a trial or a check, name the tools the run needs with
  `--allowedTools`, as `swarm.sh` and `review-swarm.sh` do. Pass a settings file with
  `--settings` only for a scratch project you made from the kit a moment before, so that its
  hooks hold; never a working project's own, which would apply whatever that file holds round
  Claude Code's trust guard. Trusting a folder is the owner's decision alone: they accept the
  dialog in an interactive session there or, on a machine without one, set that folder's
  `hasTrustDialogAccepted` in `~/.claude.json`. No agent or script writes that file.
- **Subagent worktrees start from here.** The settings (`worktree.baseRef: "head"`) start a
  `unit-tester`'s, `implementer`'s or `designer`'s worktree from the session's last commit, so it has the story
  and the plan whether or not they were pushed. Commit the plan before you start one.
- **Commit before you finish.** A `unit-tester`, `implementer` or `designer`, or a session with a claimed
  task (a swarm worker), that tries to stop with uncommitted changes is sent back once to
  commit them (`.claude/hooks/commit-first.sh`).
- **Where am I?** Each session starts with a few lines from `.claude/hooks/status.sh`: the
  branch and worktree, the claim here, a story awaiting the owner's OK, the last run's
  failures, and plans with tasks not yet merged. Run it again any time for the same lines.
  The hooks need `jq`; without it they let everything through, and these lines say so: tell
  the owner before you hand work to subagents.
- **No code without its unit tests.** Every task that owns code owns its unit tests, and
  writes them with the code (CLAUDE.md, "Unit tests"). The full run fails below 100%
  coverage; the `reviewer` rejects an untested function or rule, and any lowering of the
  100%. Only the owner can lower it or leave code out of the measure: ask, don't decide.
- **Scoped context.** Give a worker its task, the contract and the files it names, not
  the whole repo or this conversation.
- **Caps on every loop.** A worker gets 3 tries to make its tests pass, then stops and
  reports. A branch goes back from review at most 2 times. A headless worker gets 15
  turns. When a cap is hit, ask the owner; don't start another round on your own. A test
  failure still there after the 3 tries goes to `reviewer` with `test-runner`'s report
  (and its probable file) for a second opinion, before you ask the owner.
- **Stubborn task?** After its retries, `./swarm.sh --best-of 2 docs/plans/<task>.json
  <task-id>` races it on the implementer's model and the planner's; `review-swarm.sh` keeps the first that passes.
- **Nothing destructive.** No agent or script resets, force-deletes, rewrites or pushes a
  branch. Losers of a race keep their branch for the owner to delete.

## GitHub issues (optional, once the project has a GitHub repo)

The planner's plan stays the source of the work. When the project has a GitHub remote and
`gh` is signed in, a plan can also be published, so the owner can follow and comment from
anywhere: `./plan-issues.sh docs/plans/<task>.json` makes one issue per task (label
`orchestra`) and a tracking issue with a checklist, records the numbers in the plan (commit
it), and updates rather than duplicates when run again.

- **Ask the owner before running it**, every time: it posts to GitHub, like a push. The
  settings make Claude Code ask too.
- For a published plan, `swarm.sh` comments when each worker starts and finishes (with its
  last report, cut after a whole line if it runs past 600 characters) and when the session
  takes a task, and `review-swarm.sh` comments on each rejection, merge and branch left for
  the owner. Merge commits say `Closes #<issue>`, so issues close when the owner pushes main.
- What the scripts post never names a folder of this machine. The plan is named from the
  project's top folder however it was given, and each issue, comment and merge message is
  rewritten before it leaves: the project's own folder is dropped (`js/board.js`), the
  folder the project sits in becomes `../` and the home folder `~/`.
  The terminal and `tests/out/swarm/` keep the full paths.
- Nothing pushes a branch or opens a pull request. A comment that fails is one line and the
  work carries on. Without a remote or gh, everything works locally as before.

## Swarm settings

`.claude/orchestra.env` holds the project's test commands (`TEST_CMD`, `QUICK_TEST_CMD`)
and what a headless worker may run (`WORKER_BASH`). The environment overrides these and
the defaults, which follow the table above: `WORKER_MODEL` (the implementer's model),
`REVIEW_MODEL` (the reviewer's), `BEST_OF_MODELS` (the implementer's and the planner's),
`FALLBACK_MODELS="fable opus sonnet haiku"` (one step down when a usage limit stops a run),
`MAX_PARALLEL=3`, `MAX_TURNS=15`, `MAX_REVIEWS=2`. Each worker's result
and cost are in `tests/out/swarm/<task-id>.json`, review reasons in `<task-id>.review`.
Worktrees go beside this one (`../<folder>-swarm-<task-id>`), on branches `swarm/<task-id>`.
