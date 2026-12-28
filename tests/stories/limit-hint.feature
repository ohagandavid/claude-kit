Feature: A worker the limit stopped after it committed is sent to review
  When a usage limit stops a worker on every model, swarm.sh says to run it again once the
  limit resets. That is right for a worker that never committed: the next run starts it
  again. But a limit can also be reached in the middle of a run, after the worker has
  committed some of its work, and for that worker the advice was wrong: the next run of
  swarm.sh only says that the branch is there and should be reviewed. Now swarm.sh says so
  the first time, on the terminal and on the task's issue. Nothing else changes: the work
  was never lost, and review-swarm.sh reviews that branch as it always did.

  Background:
    Given a project made by the kit, and a published plan docs/plans/score.json with the task "board"

  Scenario: A worker that committed before the limit stopped it is sent to review
    Given the worker for "board" commits some work, and then a usage limit stops it on every model on the way down
    When swarm.sh ends
    Then it says the worker had committed before the limit stopped it, that its work may be unfinished, and to review the branch with "./review-swarm.sh docs/plans/score.json board"
    And it does not say to run swarm.sh again
    And the comment on the task's issue says the same
    And running swarm.sh again agrees: the branch is there, review it

  Scenario: A worker the limit stopped before any commit is still run again
    Given a usage limit stops the worker for "board" on every model before it commits anything
    Then swarm.sh says to run it again once the limit resets, as before

  Scenario: A racer that committed is reviewed with the others
    Given a race for "board" on two models, and a usage limit stops one racer after it committed
    Then swarm.sh says that racer is reviewed with the others, not that it never ran
