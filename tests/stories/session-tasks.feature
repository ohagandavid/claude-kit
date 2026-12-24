Feature: Tasks a headless worker can't do stay in the session, and workers report briefly
  Claude Code won't let a headless worker write anything under .claude/, or .mcp.json: it
  refuses them as sensitive files (checked on Claude Code 2.1.352, which let the same worker
  write .github/, docs/, CLAUDE.md and .gitignore). So the planner puts those files in a task of
  their own, swarm.sh leaves that task to the main session and sets it up there with one
  command, and review-swarm.sh gives its rejections back to the session, not to a headless
  worker. Workers also finish with a report of at most 600 characters, so their comment on the
  task's issue is whole; a longer report is cut after a whole line and says where the rest is.

  Background:
    Given a project made by the kit
    And an approved plan docs/plans/score.json with the tasks "hooks", which owns .claude/hooks/score.sh, and "board", which owns js/board.js

  Scenario: The planner keeps those files in a task of their own
    When the planner writes the plan for a story that changes a hook and the board
    Then the files under .claude/, and .mcp.json, are in a task that owns nothing else
    And the spec says that task is done in the session

  Scenario: swarm.sh leaves such a task to the session
    When the main session runs "./swarm.sh docs/plans/score.json"
    Then it starts a worker for "board" only
    And it says that "hooks" owns .claude/hooks/score.sh, which Claude Code won't let a headless worker write, and gives the command that sets the task up in the session
    And it does the same when "hooks" is named, and "--best-of" refuses "hooks"

  Scenario: The session takes a task with one command
    When the main session runs "./swarm.sh --session docs/plans/score.json hooks"
    Then the task gets its worktree ../<folder>-swarm-hooks on the branch swarm/hooks, from the task branch, with the task claimed there
    And no worker starts, and the script says what comes next: do the task there, commit, then run review-swarm.sh
    And on a published plan, the issue for "hooks" gets a comment that the task started in the session
    And a task still waiting for another is refused, naming the task it waits for

  Scenario: review-swarm.sh gives a session task's rejection back to the session
    Given the session has committed its work on swarm/hooks
    When review-swarm.sh reviews it and the reviewer rejects it
    Then no headless worker is started to rework it
    And the reasons are printed and, on a published plan, posted on its issue, with what to do: fix it in the worktree, commit, and run review-swarm.sh again
    And the branch and its worktree stay
    And the same goes for any swarm branch no headless worker made
    And once the reviewer approves it, it merges with the full tests like any other task

  Scenario: Workers report in 600 characters or fewer
    When swarm.sh starts a worker
    Then its brief asks for a last report of at most 600 characters: DONE or STOPPED, the commit, and the tests it ran with their result
    And when the report fits, the comment on the task's issue holds all of it

  Scenario: A longer report is cut after a whole line, and says so
    Given a worker whose last report runs past 600 characters
    When swarm.sh posts it on the task's issue
    Then the comment keeps the whole lines that fit in 600 characters, and never cuts inside a character
    And it ends by saying the report was cut and that all of it is in tests/out/swarm/<task>.json
