Feature: Start a JavaScript/HTML project with a ready orchestra of Claude agents
  The owner picks the kind of project when starting it: ./init.sh --type js <folder> "<Name>".
  Besides the app scaffolding, the new project gets its Claude Code setup filled in: a
  settings file, a conductor's guide in CLAUDE.md, seven subagents on the Claude model that
  fits each job (Opus to plan and review, Sonnet to write, Haiku for tests and docs), and two
  scripts that swarm a plan's tasks across headless Claude workers and gate their merges.
  The orchestra works contracts first: the planner (the architect) fixes the shared names and
  gives every file one owner, so implementers can work at once in separate worktrees. Every
  loop has a cap (3 tries to make a task pass, 2 review rounds, 15 turns a worker) before the
  owner is asked. Without --type the kit asks which kind, and js is the answer when nobody is
  there to ask.

  # Picking the type

  Scenario: The owner names the project type
    Given David runs "./init.sh --type js ~/code/shop "Corner Shop""
    Then ~/code/shop holds a JavaScript/HTML project named "Corner Shop"
    And its CLAUDE.md says the project type is JavaScript/HTML
    And its full test run passes before any change

  Scenario: The kit lists the types it knows
    When David runs "./init.sh --list-types"
    Then he sees "js  JavaScript/HTML in the browser, no build step"
    And every other type the kit has, one per line

  Scenario: Without --type the kit asks, and defaults to js
    When David runs "./init.sh ~/code/shop "Corner Shop"" in a terminal
    Then the kit asks "Project type? [js]" listing the types it knows
    And pressing Enter makes a JavaScript/HTML project
    And when the kit is run from a script with no terminal it makes a JavaScript/HTML project without asking

  Scenario: An unknown type is refused before anything is copied
    When David runs "./init.sh --type cobol ~/code/shop "Corner Shop""
    Then the kit says "Unknown project type: cobol" and lists the types it knows
    And ~/code/shop is not created

  # The orchestra

  Scenario: The new project comes with its orchestra of subagents
    Given a JavaScript/HTML project made by the kit
    Then its .claude/agents folder holds these subagents on these models:
      | agent        | model  | job                                                               |
      | planner      | opus   | the architect: turns an approved story into a contract and tasks  |
      | story-writer | sonnet | writes the Gherkin story for a request and stops for the OK       |
      | implementer  | sonnet | makes one task pass in its own worktree, story first              |
      | designer     | sonnet | looks and screens: inspects the page with Playwright, reads diffs |
      | test-runner  | haiku  | QA: runs the tests and reports only what failed, briefly          |
      | reviewer     | opus   | reads a diff against the story and contract, edits nothing        |
      | doc-writer   | haiku  | brings docs/design.md up to date from the final diff              |
    And each subagent has a name, a description saying when to use it, a model and its tools
    And the implementer starts in its own worktree by itself (isolation: worktree)
    And the reviewer can read but not edit files, and the planner writes only its plan

  Scenario: The planner writes the contract before anyone codes
    Given a JavaScript/HTML project made by the kit
    And the owner has approved a story
    When the main session hands the story to the planner
    Then the planner writes docs/plans/<task>.md, the spec, and docs/plans/<task>.json, the task graph
    And the plan fixes the contract the tasks share: function names, element ids and data shapes
    And it gives every file it touches exactly one owning task, and marks the contract read-only
    And it says which tasks can run at the same time, which must wait for another, and the few files each task should read
    And only the planner changes the contract; anyone else who needs a change asks the main session

  Scenario: Each worker sees only what its task needs
    Given a task from the plan
    When the main session or the swarm script starts an implementer for it
    Then its prompt holds the task, the contract and the files the task names, not the whole repo
    And it changes only the files its task owns, and asks for any other

  # Swarming

  Scenario: The swarm script runs the plan's tasks side by side
    Given an approved plan whose task graph has three tasks that can run at the same time
    When David or the main session runs "./swarm.sh docs/plans/<task>.json"
    Then each task gets its own git worktree on a branch "swarm/<task-id>" from the task branch
    And a headless Claude worker (claude -p) on Sonnet works in each, at most 3 at once
    And each worker may only read, edit, run the project's tests and commit, for at most 15 turns
    And each worker commits its work before it finishes
    And tasks that wait for another start only after it has merged
    And each worker's result and cost land in tests/out/swarm/<task-id>.json
    And the script ends with one line per task: done, failed or stopped, and the total cost

  Scenario: The review script gates every merge
    Given workers have finished on their swarm branches
    When David or the main session runs "./review-swarm.sh docs/plans/<task>.json"
    Then a branch that touched a file its task doesn't own, or the contract, is rejected before any model is asked
    And otherwise a headless reviewer on Opus reads its diff against the spec and contract
    And the reviewer answers with JSON: approved or not, and the lines to fix
    And an approved branch is merged into the task branch without committing, and the full tests run
    And it is committed only if the tests pass, and otherwise the merge is undone and the branch kept
    And branches are merged one at a time, so two changes that clash show up on the second
    And a merged branch's worktree and branch are removed

  Scenario: Rejections go back to the worker, a limited number of times
    Given a swarm branch the review rejected
    Then the reason goes back to a worker in that branch's worktree, which fixes, tests and commits
    And this happens at most 2 times, then the branch is left for the owner with the reasons
    And a worker whose tests still fail after 3 tries stops and reports what fails and what it tried
    And the script never resets, force-deletes or pushes a branch

  Scenario: A stubborn task can be raced
    Given a task that failed its retries
    When David runs "./swarm.sh --best-of 2 docs/plans/<task>.json <task-id>"
    Then two workers solve it at once in separate worktrees, one on Sonnet and one on Opus
    And the first whose branch passes the tests and the review is merged, and the other is removed

  # Wiring

  Scenario: CLAUDE.md tells the main session how to conduct
    Given a JavaScript/HTML project made by the kit
    Then its CLAUDE.md says the main session conducts and hands work to the subagents and scripts
    And it says which subagent takes each step of the request workflow
    And it says when to use subagents in the session and when to swarm with the scripts
    And it still says to wait for the owner's OK on the story and never to push without it

  Scenario: The settings let the orchestra work without needless prompts
    Given a JavaScript/HTML project made by the kit
    Then its .claude/settings.json is valid JSON
    And it lets Claude run the tests, the swarm scripts, node and everyday git without asking
    And it still asks before git push, reset --hard and branch -D, and blocks force-pushes and bare git stash

  Scenario: An existing repo keeps its own Claude setup
    Given a repo that already has its own CLAUDE.md and .claude/agents/reviewer.md
    When David runs the kit on it with --type js
    Then those two files are left as they were and listed as "Already there"
    And the other subagents are added beside them
