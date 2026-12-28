Feature: Five things Lightlag gained since the split: a model for every job, three more agents, two screen stories, one file of unit tests in Docker, fonts before drawing
  The weekly sync check found five things Lightlag has that new projects don't. Its agents name
  a full model id and, for some jobs, an effort level, and its test run fails when an agent and
  the table that lists it disagree. It hands three more jobs to agents: the unit tests before
  the code, the description of changed screens, and the handling at the end (commit, artifact
  files, push). Two of its stories hold behaviour the kit's js type already has but never
  tests: each browser's screens kept apart, and the tools found where Docker keeps the packages.
  Its docker-test.sh passes UNIT_TESTS into the container. And its stories load every font
  before the first frame, so a picture never catches a face half loaded.
  The models are Lightlag's for the same jobs: Opus plans (Opus 5.5 then, Opus 5.6 since
  tests/stories/opus-5-6.feature), Fable 5.2 writes the story and
  reviews (at low effort), Sonnet 5.5 writes the unit tests, the code and the looks, Haiku 5.5
  runs the tests, writes the design doc, describes the screens (low) and ships (low).

  # ---------- 1. A model for every job (both types) ----------
  Scenario Outline: Each agent names its model by full id, and its effort where the job has one
    Given a <type> project made by the kit
    Then every agent in .claude/agents/ names a full model id
    And the agents and their models are:
      | agent            | model             | effort |
      | planner          | claude-opus-5-6   |        |
      | story-writer     | claude-fable-5-2  |        |
      | reviewer         | claude-fable-5-2  | low    |
      | unit-tester      | claude-sonnet-5-5 |        |
      | implementer      | claude-sonnet-5-5 |        |
      | designer         | claude-sonnet-5-5 |        |
      | test-runner      | claude-haiku-5-5  |        |
      | doc-writer       | claude-haiku-5-5  |        |
      | screen-describer | claude-haiku-5-5  | low    |
      | shipper          | claude-haiku-5-5  | low    |
    And a java project has no screen-describer, because it has no screen pictures

    Examples:
      | type |
      | js   |
      | java |

  Scenario: The orchestra's table lists the same jobs, models and efforts
    Given a project made by the kit
    Then .claude/orchestra.md has a table with a row for each agent, its model and its effort
    And .claude/check-agents.sh passes, saying how many agents it checked

  Scenario: A job moved in one place only is caught
    Given a project made by the kit
    When an agent's model is changed in its file but not in the orchestra's table
    Then .claude/check-agents.sh fails, naming the agent, both models, and the two files to change together
    And the same for an effort changed in one place, an agent with no row, a row with no agent, and a model given as a short name such as "sonnet"
    But a row for a job the type does not have (the screen-describer in a java project) is not missing

  Scenario Outline: Every full test run checks the agents
    Given a <type> project made by the kit
    When an agent and the table disagree
    Then <run> fails before the tests start, with the check's message
    And the quick run checks them too

    Examples:
      | type | run              |
      | js   | ./run-tests.sh   |
      | java | ./docker-test.sh |

  Scenario: The swarm's models follow the table
    Given a project made by the kit
    Then swarm.sh's workers default to the implementer's model and review-swarm.sh's reviewer to the reviewer's
    And --best-of races the implementer's model against the planner's

  # ---------- 2. Three more agents ----------
  Scenario: The unit-tester writes a task's unit tests before its code
    Given a project made by the kit
    Then .claude/agents/unit-tester.md works in its own worktree and claims its task like an implementer
    And it may edit only the unit test files its task owns (tests/unit/ in js, src/test/ in java)
    And it writes one test per rule, named for the rule, checks each fails for the rule not being built yet, and writes no app code
    And it must commit before it finishes, like an implementer

  Scenario: The screen-describer says what changed on each changed screen
    Given a js project made by the kit
    Then .claude/agents/screen-describer.md has only Read, Grep and Glob, so it changes nothing and accepts nothing
    And it opens only the diff pictures (Chromium's only when Chromium alone changed), and two of them when more than six screens changed
    And for each screen it says what changed and whether the task's line explains it

  Scenario: The shipper commits, gathers the artifact's files, and pushes only on the owner's word
    Given a project made by the kit
    Then .claude/agents/shipper.md stages files by name, never all, and leaves out tests/out/ and anything holding a key
    And it pushes only when its brief quotes the owner asking for that push, and never forces one
    And it does not merge, accept a screen or publish the artifact

  Scenario: The orchestra hands each job to its agent, in Lightlag's order
    Given a project made by the kit
    Then the orchestra's steps go: story, the owner's OK, plan, unit tests, code, full run, changed screens described, review, design doc, ship
    And CLAUDE.md and the /ship-it skill name the shipper for the commit and the push, and the screen-describer for changed screens

  # ---------- 3. Two screen stories (js) ----------
  Scenario: A js project's stories hold the two browsers apart
    Given a js project made by the kit
    Then tests/stories/two-browsers.feature says Chromium's screens and baselines are kept apart from Firefox's, "--accept" accepts in every browser the last run used, and a Chrome that is not Playwright's keeps its baselines as chromium-host
    And its steps pass in the project's own test run

  Scenario: A js project's stories hold that the tools are found where Docker keeps the packages
    Given a js project made by the kit
    Then tests/stories/docker-packages.feature says the screens load their picture comparer and the quiet-output fixtures find cucumber-js, with the packages kept outside the work tree
    And its steps pass in the project's own test run

  # ---------- 4. One file of unit tests in Docker (js) ----------
  Scenario: UNIT_TESTS reaches the container
    Given a js project made by the kit
    Then ./docker-test.sh passes UNIT_TESTS into the container, so "UNIT_TESTS=tests/unit/<file>.test.js ./docker-test.sh --quick" runs that file only
    And tests/README.md shows the command

  # ---------- 5. Fonts before the first frame (js) ----------
  Scenario: The stories load every font before drawing
    Given a js project made by the kit
    Then each story's page loads every font face before the story's script runs, with the reason in a comment
