Feature: Start a JavaScript/HTML project with a ready orchestra of Claude agents
  The owner picks the kind of project when starting it: ./init.sh --type js <folder> "<Name>".
  Besides the app scaffolding, the new project gets its Claude Code setup filled in: a
  settings file, a conductor's guide in CLAUDE.md and six subagents, each on the Claude model
  that fits its job (Opus to plan and review, Sonnet to write and design, Haiku to run tests).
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
      | agent        | model  | job                                                         |
      | planner      | opus   | turns an approved story into small tasks and names the files |
      | story-writer | sonnet | writes the Gherkin story for a request and stops for the OK  |
      | implementer  | sonnet | makes one task pass in its own worktree, story first        |
      | designer     | sonnet | looks, layout and screens: reads diffs, writes look claims  |
      | test-runner  | haiku  | runs the tests and reports only what failed, in a few lines  |
      | reviewer     | opus   | reads the diff against the story and CLAUDE.md, edits nothing |
    And each subagent has a name, a description saying when to use it, a model and its tools
    And the reviewer and the planner can read but not edit files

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
