Feature: Agents can only edit the files their task owns, inside a session too
  Until now file ownership was checked only when review-swarm.sh merged a branch, so work done
  by subagents in the session was trusted until the reviewer read it. Now a Claude Code hook
  in every new project (js and java) checks each Edit and Write before it happens. An agent
  claims its task in its own worktree (.claude/own-task.sh <plan> <task-id>), and from then on
  an edit to a file the task doesn't own, or to the contract, is refused with the reason and
  the files it does own. Each agent also keeps to its lane: the planner to docs/plans/, the
  story-writer to tests/stories/, the doc-writer to docs/. The main session is never blocked
  unless it claims a task itself. Shell commands that write files (sed -i, >) are not caught
  by the hook; the reviewer and review-swarm.sh still catch those.

  Background:
    Given a project made by the kit, with an approved plan docs/plans/score.json
    And its task "board" owns js/board.js and tests/unit/board.test.js

  Scenario: An implementer claims its task and edits its own files
    Given an implementer in its own worktree
    When it runs ".claude/own-task.sh docs/plans/score.json board"
    Then it may edit js/board.js and tests/unit/board.test.js

  Scenario: An edit outside the task is refused before it happens
    Given an implementer that has claimed the task "board"
    When it tries to edit js/main.js
    Then the edit is refused and js/main.js is unchanged
    And the reason says "js/main.js is not one of task board's files"
    And it lists the files the task owns and says to ask the main session for any other

  Scenario: The contract cannot be edited by a task
    Given an implementer that has claimed the task "board"
    When it tries to edit docs/plans/score.md, the plan's contract
    Then the edit is refused, saying the contract is read-only and only the planner changes it

  Scenario: An implementer must claim a task before editing
    Given an implementer that has claimed nothing
    When it tries to edit any file in the project
    Then the edit is refused, saying to claim a task first
    And for a small change with no plan it may claim files by name: ".claude/own-task.sh --files js/main.js,style.css"

  Scenario: Each agent keeps to its lane
    Then the planner may edit only files under docs/plans/
    And the story-writer only files under tests/stories/
    And the doc-writer only files under docs/
    And the designer, like the implementer, only the files of the task it claimed

  Scenario: Headless swarm workers are held to their task from the start
    When swarm.sh starts a worker for the task "board"
    Then the worker's worktree has already claimed "board"
    And an edit outside it is refused at once, not only later at review

  Scenario: The main session stays free
    Given the main session, which has claimed no task
    Then it may edit any file
    And files outside the project (such as Claude's own memory) are never checked

  Scenario: The owner can see and drop a claim
    When the owner runs ".claude/own-task.sh" in a worktree
    Then it shows the task claimed there and its files, or "No task claimed here."
    And ".claude/own-task.sh --clear" drops the claim
    And a claim belongs to one worktree only and is never committed

  Scenario: A broken claim does not lock everyone out
    Given a claim that names a plan or task that no longer exists
    When an agent tries to edit a file
    Then the edit is refused with a reason that says how to fix or clear the claim
    And without jq the hook lets the edit through and says that ownership is not being checked
