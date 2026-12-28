Feature: A headless run in a folder Claude Code hasn't trusted names the tools it needs
  Claude Code uses a project's allow list only in a folder whose trust dialog someone accepted.
  A trusted parent folder doesn't count, and a headless run (claude -p) never shows the dialog.
  So in a new project, a swarm worktree or a scratch folder, a headless run ignores the allow
  list and prints "this workspace has not been trusted". On Claude Code 2.1.358 an allowed
  command was refused there, under /tmp and under a trusted folder alike, and ran once named
  with --allowedTools. Passing the project's own file with --settings also brings the list
  back, but it applies the whole file round Claude Code's trust guard, so a project's scripts
  and sessions name tools instead, as the scripts already do. The one run that passes a
  settings file is the kit's own ./test-kit.sh --live-planner: the file is that of a scratch
  project the test made a moment before, so its hooks hold where Claude Code ignores an
  untrusted folder's hooks (a cloud container does), and the run names its tools too.
  What changes: a session that starts a headless run itself is told to name what the run needs
  and what the warning means, a check keeps every headless run a project's scripts start
  naming its tools and never passing the project's settings, and the live check shows its runs
  were in an untrusted folder. Trusting a folder stays the owner's own decision: the kit never
  does it.

  Scenario: Every headless run a project's scripts start names its tools
    Given a project of either type made by the kit
    Then every call of claude -p in its scripts names its tools with --allowedTools
    And none passes the project's settings with --settings
    And the kit's tests fail on a call that leaves its tools unnamed or passes the settings

  Scenario: A session that starts a headless run names the tools it needs
    Given a project of either type made by the kit
    Then the orchestra's rules tell a session that starts claude -p itself, for a trial or a check, to name the tools the run needs with --allowedTools
    And to pass a settings file with --settings only for a scratch project the session made from the kit a moment before, so that its hooks hold, and never a working project's own, which would apply whatever that file holds round Claude Code's trust guard
    And they say that "this workspace has not been trusted" means the project's allow list was ignored, even inside a trusted folder, so a refused tool is one the run didn't name

  Scenario: Trusting a folder stays the owner's decision
    Then no script of the kit or of a project writes to ~/.claude.json, where Claude Code keeps which folders are trusted
    And the orchestra's rules say how the owner trusts a folder, by accepting the dialog in an interactive session there or, on a machine without one, by setting that folder's entry in ~/.claude.json, and that only the owner decides it

  Scenario: The live check shows its runs were in an untrusted folder
    When the owner runs "./test-kit.sh --live"
    Then Claude Code warned the first session that its scratch project isn't trusted, and the tools that session named still ran
    And this costs nothing more
    And docs/design.md and README.md say what an untrusted folder does to a headless run, and what the kit does about it
