Feature: Publish the planner's tasks as GitHub issues, when the project has a repo
  The planner stays the main path: it splits the approved story into tasks, fixes the contract
  and gives every file one owner, in docs/plans/ as now. Once a project has a GitHub repo, the
  owner can also publish a plan's tasks as issues, so they can follow and comment on the work
  from anywhere. ./plan-issues.sh docs/plans/<task>.json makes one issue per task and one
  tracking issue for the request, and from then on the swarm scripts post progress there.
  Publishing is outward-facing like a push, so the main session asks the owner first. Branches
  are still never pushed by the scripts; an issue closes when its merge reaches GitHub's main.
  Without a GitHub remote, or without gh signed in, nothing changes: local plans are the default.

  Background:
    Given a project made by the kit, with a GitHub remote and gh signed in
    And an approved plan docs/plans/score.json with the tasks "board" and "art"

  Scenario: The owner publishes a plan as issues
    When the owner agrees and the main session runs "./plan-issues.sh docs/plans/score.json"
    Then each task gets an issue titled with the task's title and labelled "orchestra"
    And its body holds the task's prompt, the files it owns and reads, the tasks it comes after, and a link to the spec
    And one tracking issue for the request holds the story's Feature line and a checklist of the task issues
    And the plan records each issue's number, and the main session commits the plan
    And the script prints one line per issue with its link

  Scenario: Publishing again updates rather than duplicates
    Given a plan whose tasks are already published
    When the planner changes a task's prompt and adds a task "sound"
    And "./plan-issues.sh docs/plans/score.json" runs again
    Then the changed task's issue body is updated, "sound" gets a new issue, and the checklist lists it
    And no issue is made twice, and none is closed or deleted

  Scenario: The swarm reports to the issues
    Given a published plan
    When swarm.sh starts a worker for "board"
    Then the issue for "board" gets a comment: started on branch swarm/board, the model, and that it is local
    And when the worker finishes, a comment with done, stopped or failed, its last words and its cost

  Scenario: The review reports to the issues
    Given a published plan and a finished swarm branch for "board"
    When review-swarm.sh reviews it
    Then each rejection is posted on the issue with the reviewer's reasons
    And a merge into the task branch is posted, saying it is local and not pushed
    And the merge commit says "Closes #<issue>", so GitHub closes the issue when the owner pushes main
    And a branch left for the owner after its last round is posted with a note asking for the owner

  Scenario: Nothing is pushed and nothing is published without the owner
    Then neither script pushes a branch or opens a pull request
    And swarm.sh and review-swarm.sh post only on plans the owner has published
    And CLAUDE.md tells the main session to ask the owner before running plan-issues.sh

  Scenario: Without a GitHub repo nothing changes
    Given a project with no GitHub remote, or with gh not signed in
    When the main session runs "./plan-issues.sh docs/plans/score.json"
    Then it says why it cannot publish and changes nothing
    And swarm.sh and review-swarm.sh work exactly as before, with no issue comments

  Scenario: A failed post never stops the work
    Given a published plan and GitHub unreachable
    When the swarm scripts run
    Then each post that fails is noted in one line and the work carries on
