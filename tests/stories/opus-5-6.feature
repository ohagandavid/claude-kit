Feature: The planner runs on Claude Opus 5.6, and a planner's model can be tried for real
  Opus 5.6 follows Opus 5.5 at the same price. It was tried on the planner's job on
  2026-12-28, with Claude Code 2.1.358, in real sessions in a js and a java project made by
  the kit: the kit's planner, set to claude-opus-5-6, planned one approved story six times,
  beside five runs on claude-opus-5-5. All eleven wrote a spec and a task graph that the swarm
  scripts accept, and touched nothing outside docs/plans/. A plan took Opus 5.6 about 2
  minutes 40 seconds and a dollar, and Opus 5.5 about 3 minutes 20 seconds and 86 cents. The
  first eight plans went to six reviewers who were not told which model wrote which, and to
  two more who tried to refute what the six found: every one of them ranked Opus 5.6's plans
  first and second, for both project types. Every Opus 5.5 plan split the story into tasks
  that review-swarm.sh cannot merge, because the approved story fails the full run until its
  last step is written; every Opus 5.6 plan gets past that, as one task or as tasks to build
  in the session.
  So the planner, the one job the kit gives to Opus by name, moves to claude-opus-5-6, and
  every other job keeps its model. Where the kit says only `opus` (Claude Code's fallback
  chain, the step down from Fable at a used-up limit, the kit's own hook-auditor), Claude Code
  picks the version: Opus 5.6 from Claude Code 2.1.354, which is also the oldest Claude Code
  that runs Opus 5.6 at all. And since only a real plan shows what a planner's model is worth,
  test-kit gains a run of the real planner (--live-planner, about a dollar on Opus): on the
  planner's own model, or on a model being tried before the job is moved to it.

  Scenario: The planner names Claude Opus 5.6
    Given a project made by the kit, of either type
    Then its planner names the model claude-opus-5-6, in its file and in the orchestra's table
    And the agents check passes
    And every other agent has the model and the effort it had before

  Scenario: A race pits the implementer's model against the new planner's
    Given an approved plan docs/plans/score.json with the task "board", which owns js/board.js
    When swarm.sh races "board" with --best-of 2
    Then one worker runs on claude-sonnet-5-5 and the other on claude-opus-5-6

  Scenario: The kit says which Claude Code the new Opus needs
    Then the orchestra says `opus` means Opus 5.6 from Claude Code 2.1.354, and that the planner needs that version or a later one
    And the README and the design document give the planner Opus 5.6
    And the Claude Code version the kit's live check last passed on is 2.1.354 or later

  Scenario: The real planner is run only on request
    When test-kit runs without --live-planner
    Then no real planner session is started
    And the head of test-kit.sh says what --live-planner runs and what it costs
    And the kit's CLAUDE.md says to run it when the planner's file or its model changes

  Scenario: Live, the real planner plans an approved story on its own model
    Given a js project made by the kit, with an approved story on its task branch
    When test-kit runs with --live-planner
    Then a real session starts the planner by name, and the planner runs on the model its file names
    And it writes the spec and the task graph, and nothing outside docs/plans/
    And the swarm scripts accept the plan
    And test-kit prints the models that ran and what the session cost

  Scenario: A model is tried on the planner's job before the job is moved to it
    When test-kit runs with --live-planner and PLANNER_MODEL names another model
    Then the scratch project's planner and its orchestra's table name that model, and its agents check passes
    And the real planner runs on that model, with the same checks
    And no file of the kit is changed
