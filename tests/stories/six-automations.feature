Feature: Six more automations: a story lock, a Java compile check, a hook auditor, sync from the kit, an upgrade check, and library docs for Java
  Six gaps a review of the kit's automations found once the guards were in. An approved story
  could still be edited by anyone. A Java slip showed only at the next test run, where a js
  slip shows at the save. The hooks that hold the agents are parsers of shell commands, and
  nothing hunts for ways round them. A project made earlier never gets the kit's later hooks,
  because init.sh never overwrites. The kit's beliefs about Claude Code were wrong three times
  at one version, and nothing rechecks them at the next. And Java agents guess at the APIs of
  the pinned Playwright for Java and Cucumber-JVM.

  # ---------- 1. Story lock (every new project) ----------
  Scenario: A story still awaiting the owner's OK can be amended
    Given a project made by the kit, on a branch whose last commit is "Story: Keep the score (awaiting approval)"
    When the main session or the story-writer edits tests/stories/score.feature
    Then the edit is allowed, because the owner may still be asking for changes

  Scenario: An approved story is locked
    Given that story's branch has commits after the story's own, so work has begun on it
    When the main session, an implementer or a designer edits tests/stories/score.feature
    Then the edit is refused before it happens
    And the reason says the story was approved, and that a change to it goes through the story-writer and the owner's OK again

  Scenario: The story-writer reopens an approved story, and it waits for the OK again
    Given an approved story
    When the story-writer edits it
    Then the edit is allowed
    And its commit is refused unless the message is "Story: <name> (awaiting approval)"
    And the next session's first lines say that story awaits the owner's OK

  Scenario: Stories a task owns, and new stories, are not locked
    Given a plan whose task "screens" owns tests/stories/screens.feature
    When the designer, having claimed that task, edits tests/stories/screens.feature
    Then the edit is allowed, as the plan says
    And a story file that git does not know yet can be written by the story-writer or the main session

  Scenario: The lock covers shell edits at the commit
    Given an approved story changed with a shell command, which the edit hook did not see
    When anyone but the story-writer runs "git commit"
    Then the commit guard refuses it, naming the story

  # ---------- 2. Java compile check (java projects) ----------
  Scenario: A Java slip shows up as soon as the file is saved
    Given a java project made by the kit, with a Java 21 on the machine
    When an agent saves a .java file that does not compile
    Then it is told at once: the file, the line and the compiler's message, the first three errors at most
    And a file that compiles says nothing

  Scenario: The check costs little and never blocks
    Then it compiles with Gradle's own incremental compile (main and test sources), offline
    And without Java, or when the compile takes more than 90 seconds, it says nothing and the edit stands
    And it looks only at .java files of this project

  # ---------- 3. Hook auditor (the kit only) ----------
  Scenario: The kit has an auditor for its hooks
    Given the kit's own .claude/agents/
    Then "hook-auditor" is there, on Opus, with tools to read and to run commands but not to edit
    And init.sh does not copy it into projects
    And the kit's CLAUDE.md says to run it whenever a file in template/**/hooks/ changes, before the merge

  Scenario: The auditor reports ways round a hook as tests
    When the auditor looks at a hook
    Then it tries inputs against the hook in a scratch folder: quoting, operators, options that write files, other spellings of a command, paths that leave the project
    And for each way round it finds, it gives the input, what the hook said, what it should have said, and a row ready for test-kit.sh
    And it changes no file: the main session fixes the hook, story first

  Scenario: Its first audit is part of this story
    When the auditor is run on agent-bash.sh, own-commit.sh and own-files.sh
    Then every way round it finds is fixed here, with its row added to test-kit.sh, or listed for the owner with the reason it stays

  # ---------- 4. Sync from the kit (every new project) ----------
  Scenario: A project remembers what it was made from
    When the kit makes a project
    Then .claude/kit.json records the type, the name, the slug and the kit's commit

  Scenario: The owner asks what the kit has gained
    Given a project made by an earlier kit, and a kit checkout on the machine
    When the owner runs "/sync-from-kit <path to the kit>"
    Then Claude makes a fresh project of the same type and name in a scratch folder and compares
    And it reports three lists: files the project lacks, files that differ (each with a short reading of the difference), and files only the project has, which it leaves alone
    And it never runs by itself: only the owner starts it

  Scenario: Nothing is merged without the owner
    When the lists are shown
    Then Claude proposes what to take, on a branch of its own, and waits for the owner's OK
    And files the project changed on purpose (CLAUDE.md, the settings) are merged by hand, never replaced
    And after the OK the full tests run before anything is handed back, and .claude/kit.json records the kit's new commit

  Scenario: A project older than kit.json can still sync
    Given a project with no .claude/kit.json (Lightlag)
    Then the skill reads the type from CLAUDE.md, asks the owner for the name if it cannot tell, and goes on

  # ---------- 5. Claude Code upgrade check (the kit only) ----------
  Scenario: The kit records the Claude Code version its live check passed on
    When "./test-kit.sh --live" passes
    Then docs/claude-code-version.txt holds that version of Claude Code and the date
    And a failed live run leaves the file as it was

  Scenario: The owner asks whether Claude Code has moved on
    When the owner runs "/claude-code-upgrade-check" in the kit
    Then Claude compares "claude --version" with the recorded one
    And when they are the same, it says so and runs nothing
    And when they differ, it asks before spending the 10 to 15 cents, runs "./test-kit.sh --live", and reports each failed check with what Claude Code really sent

  Scenario: It checks the Playwright MCP pin too
    Then it compares the pinned @playwright/mcp version with the newest published one
    And it reports a newer one without changing the pin: a new pin is a story of its own, proved by "./test-kit.sh --full"

  # ---------- 6. Library docs for Java agents (java projects) ----------
  Scenario: Java agents can look up the pinned libraries
    Given a java project made by the kit
    Then .mcp.json also starts the Context7 documentation server, at a pinned version, and the settings enable it
    And CLAUDE.md tells agents to look up Playwright for Java and Cucumber-JVM there, for the versions in build.gradle.kts, before they guess at an API

  Scenario: What leaves the machine is said
    Then CLAUDE.md and the README say that a lookup sends the library's name and the question to Context7's service, and nothing of the project's code
    And the server can be switched off by taking it out of the settings' enabled servers

  Scenario: The kit proves the server answers
    When the owner runs "./test-kit.sh --full"
    Then the kit starts the Context7 server as the Java project's .mcp.json says and it lists its tools
