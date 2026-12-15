Feature: Start a JavaScript/HTML project with a ready orchestra of Claude agents
  The owner picks the kind of project when starting it: ./init.sh --type js <folder> "<Name>".
  Besides the app scaffolding, the new project gets its Claude Code setup filled in: a
  settings file, a conductor's guide in CLAUDE.md and six subagents, each on the Claude model
  that fits its job (Opus to plan and review, Sonnet to write and design, Haiku to run tests).
  The orchestra works contracts first: the planner (the architect) fixes the shared names and
  gives every file one owner, so implementers can work at once in separate worktrees; every
  loop has a cap (3 tries to make a task pass, 2 review rounds) before the owner is asked.
  Without --type the kit asks which kind, and js stays the answer when nobody is there to ask.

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

  Scenario: The new project comes with its orchestra of subagents
    Given a JavaScript/HTML project made by the kit
    Then its .claude/agents folder holds these subagents on these models:
      | agent        | model  | job                                                           |
      | planner      | opus   | the architect: turns an approved story into a plan of tasks   |
      | story-writer | sonnet | writes the Gherkin story for a request and stops for the OK  |
      | implementer  | sonnet | makes one task pass in its own worktree, story first        |
      | designer     | sonnet | looks, layout and screens: reads diffs, writes look claims  |
      | test-runner  | haiku  | QA: runs the tests and reports only what failed, briefly     |
      | reviewer     | opus   | reads the diff against the story and CLAUDE.md, edits nothing |
    And each subagent has a name, a description saying when to use it, a model and its tools
    And the reviewer can read but not edit files, and the planner writes only its plan

  Scenario: The planner writes the contract before anyone codes
    Given a JavaScript/HTML project made by the kit
    And the owner has approved a story
    When the main session hands the story to the planner
    Then the planner writes docs/plans/<task>.md on the task branch
    And the plan fixes the contract the tasks share: function names, element ids and data shapes
    And it gives every file it touches exactly one owning task
    And it marks which tasks can run at the same time and which must wait for another

  Scenario: Implementers work side by side without touching each other's files
    Given a plan with two tasks that can run at the same time
    When the main session starts an implementer for each
    Then each implementer works in its own git worktree on its own branch from the task branch
    And it changes only the files its task owns, and asks the main session for any other
    And the main session merges their branches into the task branch one at a time

  Scenario: Every loop has a cap
    Given an implementer whose task's tests still fail
    Then it tries at most 3 times, then stops and reports what fails and what it tried
    And a change goes back from the reviewer to an implementer at most 2 times
    And after either cap the main session asks the owner instead of trying again

  Scenario: CLAUDE.md tells the main session how to conduct
    Given a JavaScript/HTML project made by the kit
    Then its CLAUDE.md says the main session conducts and hands work to the subagents
    And it says which subagent takes each step of the request workflow
    And it still says to wait for the owner's OK on the story and never to push without it

  Scenario: The settings let the orchestra work without needless prompts
    Given a JavaScript/HTML project made by the kit
    Then its .claude/settings.json is valid JSON
    And it lets Claude run the tests, node and everyday git without asking
    And it still asks before git push, reset --hard and branch -D, and blocks force-pushes and bare git stash

  Scenario: An existing repo keeps its own Claude setup
    Given a repo that already has its own CLAUDE.md and .claude/agents/reviewer.md
    When David runs the kit on it with --type js
    Then those two files are left as they were and listed as "Already there"
    And the other subagents are added beside them
