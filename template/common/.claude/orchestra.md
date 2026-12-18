# The orchestra: how the main session conducts

The main session (the one the owner talks to) is the conductor. It keeps the thread with
the owner, makes the decisions the owner must see, and hands the work to subagents
(`.claude/agents/`) and, for bigger requests, to the swarm scripts. It does little of the
writing itself, so its context stays small and each job runs on the model that suits it.

| Agent | Model | Takes |
| --- | --- | --- |
| `story-writer` | Sonnet | Step 2: the Gherkin story, committed alone, then stops for the owner's OK |
| `planner` | Opus | After the OK: the architect's spec and contract, and the task graph (`docs/plans/<task>.md` and `.json`) |
| `implementer` | Sonnet | One task each, in its own worktree, only the files the task owns |
| `designer` | Sonnet | Visible changes and screens (where the project type has one) |
| `test-runner` | Haiku | QA: every test run, reported as a few lines |
| `reviewer` | Opus | Every diff before it merges: a JSON verdict, never edits |
| `doc-writer` | Haiku | The design document, from the final diff |

Opus thinks where a mistake is expensive (the plan, the review); Sonnet writes; Haiku
does the high-volume, low-judgement work. Ask for a different model only when a job
calls for it (`model:` in the agent file, or the script settings below).

## A request, step by step

1. **Branch** (the main session), as in the request workflow above.
2. **Story**: hand the request to `story-writer`. Show the owner the whole story and the
   choices it lists, and **wait for their OK**. Nothing else starts before it.
3. **Plan**: hand the approved story to `planner`. Read its summary. Tell the owner about
   any risk it raises; otherwise carry on. Commit the plan on the task branch.
4. **Build**, one of two ways:
   - **In the session** (one to three tasks, or tasks that must go in order): start an
     `implementer` (or `designer`) per task with the task's entry from the plan: its
     prompt, `owns`, `reads`, and the spec. Tasks with no `after` between them can run at
     the same time. Merge each finished worktree branch into the task branch yourself,
     one at a time, after `reviewer` approves it and `test-runner` passes it.
   - **Swarmed** (several independent tasks, or work the owner wants done unattended):
     `./swarm.sh docs/plans/<task>.json` starts a headless worker per ready task, then
     `./review-swarm.sh docs/plans/<task>.json` checks ownership, has an Opus reviewer read
     each diff, merges the approved ones one at a time with the full tests, and sends
     rejections back. Repeat both while tasks wait on others. Read only their summary lines.
5. **Check**: `test-runner` with the full run, which includes the coverage (it fails below
   100%); `reviewer` on the whole branch against the story.
6. **Document**: `doc-writer` updates the design document.
7. **Ship**: the rest of the workflow (merge to main locally, artifact where there is
   one), and **never push without the owner's say-so**.

A small change (one file, obvious) needs no plan: story, then one `implementer`, then
`test-runner` and `reviewer`.

## Rules every player keeps

- **Contracts first.** Only `planner` changes the contract in the spec. Anyone who needs
  it changed tells the main session, which asks `planner` (and the owner, if the story changes).
- **One owner per file.** A task changes only the files in its `owns`, and a hook
  (`.claude/hooks/own-files.sh`) holds every agent to it before each Edit or Write:
  - an `implementer` or `designer` first claims its task in its worktree,
    `.claude/own-task.sh docs/plans/<task>.json <task-id>` (or `--files a,b` for a change
    with no plan); until then its edits are refused, and afterwards any file the task
    doesn't own, or the contract, is refused with the reason;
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
- **Subagent worktrees start from here.** The settings (`worktree.baseRef: "head"`) start an
  `implementer`'s or `designer`'s worktree from the session's last commit, so it has the story
  and the plan whether or not they were pushed. Commit the plan before you start one.
- **Commit before you finish.** An `implementer` or `designer`, or a session with a claimed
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
  <task-id>` races it on Sonnet and Opus; `review-swarm.sh` keeps the first that passes.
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
- For a published plan, `swarm.sh` comments when each worker starts and finishes, and
  `review-swarm.sh` comments on each rejection, merge and branch left for the owner. Merge
  commits say `Closes #<issue>`, so issues close when the owner pushes main.
- Nothing pushes a branch or opens a pull request. A comment that fails is one line and the
  work carries on. Without a remote or gh, everything works locally as before.

## Swarm settings

`.claude/orchestra.env` holds the project's test commands (`TEST_CMD`, `QUICK_TEST_CMD`)
and what a headless worker may run (`WORKER_BASH`). The environment overrides these and
the defaults: `WORKER_MODEL=sonnet`, `REVIEW_MODEL=opus`, `MAX_PARALLEL=3`,
`MAX_TURNS=15`, `MAX_REVIEWS=2`, `BEST_OF_MODELS="sonnet opus"`. Each worker's result
and cost are in `tests/out/swarm/<task-id>.json`, review reasons in `<task-id>.review`.
Worktrees go beside this one (`../<folder>-swarm-<task-id>`), on branches `swarm/<task-id>`.
