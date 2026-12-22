Feature: Sessions start knowing where they are, and work is committed only by its owner
  The edit hook can't see files changed by shell commands (sed -i, >, a script), so a stray
  change was caught only at review. Now every new project (js and java) also checks the files
  at the moment of a git commit, makes a subagent or swarm worker commit its work before it
  stops, and tells each new session in a few lines where it stands. Test failures come back
  with the probable file to look at. The settings ask before commands that throw away
  uncommitted work, and Playwright's MCP server runs headless at a pinned version, so it
  works on a machine with no screen. JS projects also get a syntax check after each edit
  of a .js file. The kit itself gets a CLAUDE.md and an add-project-type skill.

  # ---------- Commit guard ----------
  Background:
    Given a project made by the kit, with an approved plan docs/plans/score.json
    And its task "board" owns js/board.js and tests/unit/board.test.js

  Scenario: A commit that includes a file outside the task is refused
    Given an implementer that has claimed the task "board"
    And it has changed js/main.js with a shell command, which the edit hook did not see
    When it runs "git add -A && git commit -m work"
    Then the command is refused before it runs
    And the reason says "js/main.js is not one of task board's files"
    And it says to undo the change to that file, or ask the main session for it

  Scenario: A commit of only the task's own files goes through
    Given an implementer that has claimed the task "board"
    And it has changed only js/board.js
    When it runs "git commit -am work"
    Then the command is allowed

  Scenario: The commit guard holds each agent to its lane, and leaves the main session free
    Given the story-writer has changed a file outside tests/stories/
    When it runs "git commit"
    Then the command is refused, saying the story-writer commits only files under tests/stories/
    And the main session, with no claim, may commit anything
    And a command that is not a git commit is never checked

  # ---------- Commit before stopping ----------
  Scenario: An implementer or designer may not stop with uncommitted work
    Given an implementer subagent with uncommitted changes in its worktree
    When it tries to finish
    Then it is told to commit its own files first, and keeps going
    And if it tries to finish a second time it is let go, so it can never loop

  Scenario: A swarm worker may not stop with uncommitted work either
    Given a headless worker whose worktree has a claimed task and uncommitted changes
    When it tries to finish
    Then it is told to commit its own files first
    And a session with no claim and no implementer or designer role is never held back

  # ---------- Where a session stands ----------
  Scenario: A new session is told where it stands
    Given a worktree on the branch "score" with the task "board" claimed
    And the last commit is "Story: Score (awaiting approval)"
    And the last test run left two failures in tests/out/fails.txt
    And the plan docs/plans/score.json has 2 tasks, none merged yet
    When a Claude session starts there
    Then it is told, in at most eight lines: the branch and worktree, the claimed task and its files,
      that the story awaits the owner's OK, the failures, and the plan's 0 of 2 tasks merged
    And on a clean main with no claim, plan or failures it is told only the branch and how a request starts

  # ---------- Test failures ----------
  Scenario: The test-runner points at the probable file
    When the test-runner reports a FAIL
    Then each failure comes from tests/out/fails.txt (or Gradle's report in a Java project)
    And names the probable file to look at
    And the conductor's guide says a failure still there after 3 tries goes to the reviewer with the report

  # ---------- Settings ----------
  Scenario: Commands that throw away uncommitted work ask first
    Then the settings ask before "git checkout -- <file>", "git checkout .", "git restore",
      "git clean" and "git worktree remove --force"
    And everyday git checkout, switch and worktree add still run without a prompt
    And the README says why a js project asks before git push while a java project never pushes

  Scenario: Playwright's MCP server works on a machine with no screen
    Then each project type has .mcp.json with Playwright's MCP server, version 0.0.87, headless
    And a js project's server uses Chromium
    And the settings enable it, so a new project doesn't stop at an approval prompt

  Scenario: A JS slip shows up as soon as the file is saved
    Given a js project
    When Claude saves a .js file with a syntax error
    Then it is told the file and line at once, before any test run
    And a .js file that parses, a file that is not .js, or a file outside the project says nothing

  # ---------- The kit itself ----------
  Scenario: Working on the kit has its own rules and a skill for a new project type
    Then the kit has a CLAUDE.md saying ./test-kit.sh must pass and new projects' files go in template/
    And a skill add-project-type listing what a new type needs: TYPE, NEXT, CLAUDE.md, designer,
      settings, orchestra.env, and its checks in test-kit.sh and sections in the README and design doc
    And init.sh copies neither of them into a project
