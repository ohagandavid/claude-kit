---
name: story-first-request
description: Handle every feature, change or fix request in this repo, from its first word to the question about pushing - branch, Gherkin story first and stop for the owner's OK, then plan, unit tests, code, full tests, design doc and local merge. Load it before anything else is done about a request. It is for the session the owner talks to, never for a subagent or a swarm worker with one task of a plan.
---

# Story-first request: how __PROJECT__ handles a request

Every request the owner makes of this repo (a feature, a change or a fix, however small)
runs through this loop, and the session the owner talks to (the main session) loads this
skill before it does anything else about the request. Keep to it for the whole request:
nothing is coded before the owner approves the story, and nothing is pushed before the owner
says so.

**Not for a subagent or a swarm worker.** If you were handed one task of a plan, carry on
with that task: this loop belongs to the session that handed it to you.

The main session conducts and the agents in `.claude/agents/` do the steps, as
`.claude/orchestra.md` says. This skill and "The request workflow" in `CLAUDE.md` are one
loop: this is the order and the stops, and that section has this project type's commands.

## Before any code

1. **Read** `CLAUDE.md`, `tests/README.md` and the existing `tests/stories/*.feature`, so the
   new story reuses known steps and the same voice.
2. **Branch.** The main session makes the task branch from `main`, and a worktree when
   working locally beside other sessions: `git worktree add ../<repo>-<task> -b <task> main`,
   or `git switch -c <task> main` in a cloud session. `<task>` is a short kebab-case name
   for the request.
3. **Story.** Hand the request to the `story-writer` subagent. It writes
   `tests/stories/<task>.feature`:
   - a `Feature:` line and two to four lines of plain prose saying what changes for the user
     and why, with any numbers chosen (speeds, prices, limits);
   - one `Scenario` per behaviour, in the user's words ("When she clicks Save"), never code
     names, with steps the repo already understands where it can;
   - a screen scenario when the change is visible, as `tests/README.md` describes;
   - every design choice it had to make, so the owner can overrule it.
4. **Commit it alone** on the branch: `Story: <feature name> (awaiting approval)`.
5. **Show the owner** the whole story (paste it, or attach the file), list the choices made,
   and **stop**. No plan and no implementation code until they approve or amend it.

## After approval

6. **Plan, unit tests, code**, as `.claude/orchestra.md` says: the `planner`'s plan, the unit
   tests before the code, then the code, each task reviewed and tested before it merges into
   the task branch. A small change (one file, obvious) needs no plan: one `implementer`, who
   writes the unit tests with the code.
7. **Full run**: it must exit 0, its coverage included, before anything is handed back.
8. **Design document**: brought up to date and rebuilt as OpenDocument (`.odt`), which the
   owner prefers to Word or PDF.
9. **Merge to `main` locally**, and the full run again there.
10. **The app for the owner to try**, the way `CLAUDE.md` gives for this project type.
11. **Report** what changed, the test counts and where the document is, and ask whether to
    push. **Do not push until the owner says so.**

Steps 7 to 11 are the `/ship-it` skill: load it once the story is implemented, and follow it
for the finish. The commands for every step (one story, the quick run, the full run, the
design document) are in `CLAUDE.md`, "The request workflow", and are not repeated here.

## While a request is under way

- **A change to a story the owner already approved** goes back through the `story-writer`
  and waits for the owner's OK again; a hook refuses anyone else's edit to it.
- **A new request** that arrives meanwhile is a loop of its own: its own branch, its own
  story, its own OK.
- **After a break** (a new session, a compacted conversation), load this skill again and
  pick the loop up where the branch stands: the first lines of the session say which story
  awaits the owner and which plan is unfinished.
