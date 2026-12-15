---
name: story-first
description: Start a new request in this repo - make its branch, write the Gherkin story, and stop for the owner's approval before any code.
---

# Story first

Use this at the start of every new request (feature, change or fix) in this repo.
The main session makes the branch (step 2) and hands steps 1, 3 and 4 to the `story-writer`
subagent; it shows the owner the result itself (step 5).

1. Read `CLAUDE.md`, `tests/README.md` and the existing `tests/stories/*.feature` files, so
   the new story reuses known steps and the same voice.
2. Create the task branch from `main` (and a worktree when working locally):
   `git worktree add ../<repo>-<task> -b <task> main`, or `git switch -c <task> main` in a
   cloud session. `<task>` is a short kebab-case name for the request.
3. Write `tests/stories/<task>.feature`:
   - A `Feature:` line and two to four lines of plain prose saying what changes for the
     user and why, including any numbers you chose (speeds, prices, limits).
   - One `Scenario` per behaviour, in the user's words ("When she clicks Save"), never
     code names. Prefer steps the repo already understands.
   - If the change is visible, add a screen scenario to `tests/stories/screens.feature`
     with a tag naming its picture, ending `Then the screen reads cleanly`.
   - Note any design choice you had to make, so the owner can overrule it.
4. Commit it alone on the branch: `Story: <feature name> (awaiting approval)`.
5. Show the owner the whole story (paste it, or attach the file), list the choices you
   made, and **stop**. Do not write implementation code until they approve or amend it.
6. After approval: hand the story to the `planner` subagent and build as `.claude/orchestra.md`
   says. For a small change without a plan: implement, run `./docker-test.sh --story "<regex>"` while working and
   `./docker-test.sh --quick` after each change, then continue with `/ship-it`.
