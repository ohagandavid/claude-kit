Feature: A fallback model when a model is busy or its usage limit is used up
  Claude Code falls back to another model by itself (its fallbackModel setting) when a model is
  busy or unavailable, but not when your usage limit for that model is used up. Checked on
  Claude Code 2.1.352 with Fable at its limit: a session and a subagent both stopped with
  "You've hit your Fable limit", fallback set or not, and the same subagent, started again with
  the Agent tool's model set to sonnet, did its job. So new projects get Claude Code's own chain
  for a busy model (opus, then sonnet), and the kit takes the step for a used-up limit itself:
  one model down, fable → opus → sonnet → haiku, in the session, in swarm.sh and in
  review-swarm.sh, saying each time which model did the work and when the limit resets.

  Background:
    Given a project made by the kit
    And an approved plan docs/plans/score.json with the task "board", which owns js/board.js

  Scenario: New projects fall back by themselves when a model is busy
    When a project is made, of either type
    Then its .claude/settings.json gives Claude Code the fallback chain opus, then sonnet, for a model that is busy or unavailable

  Scenario: The session starts a subagent again on the next model down
    Given the reviewer stopped with "You've hit your Fable limit · resets 3am"
    Then the orchestra has the main session start it again with the Agent tool's model one down: fable → opus → sonnet → haiku
    And tell the owner which model did the job, and when the limit resets
    And when haiku's limit is used up too, stop and say when to try again

  Scenario: swarm.sh runs a worker again on the next model down
    Given the implementer's model has used up its limit
    When swarm.sh starts a worker for "board"
    Then the worker runs again on the next model down, and the script says why
    And on a published plan, the comment on the task's issue names the model that did the work
    And the same goes for every headless worker: a race's (--best-of) and a rework's

  Scenario: review-swarm.sh reviews on the next model down
    Given the reviewer's model has used up its limit
    When review-swarm.sh reviews swarm/board
    Then the review runs on the next model down, and the script says why

  Scenario: A used-up limit is never a rejection
    Given every model on the way down has used up its limit
    When swarm.sh starts a worker, or review-swarm.sh reviews a branch
    Then nothing is counted as failed or rejected, no worker reworks anything, and the branch and its worktree stay
    And the script prints Claude Code's message, with when the limit resets, and says to run it again then

  Scenario: The live check carries on past a used-up limit
    When a subagent in the live check stops at a usage limit
    Then the session starts it again on the next model down, as the orchestra says
    And test-kit names the models that ran
