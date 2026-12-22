Feature: A plan names files by relative paths
  A plan is committed, and plan-issues.sh publishes it as GitHub issues, so whatever a plan
  says may become public. A plan therefore never says where something sits on the machine
  it was written on. A file of the project is named from the project's top folder
  (docs/plans/score.md), and a folder beside the project from there too
  (../reference/CLAUDE.md): task worktrees and swarm worktrees all sit beside the main
  checkout, so the same path works in each of them. The scripts that read a plan
  (swarm.sh, review-swarm.sh and plan-issues.sh) refuse one that names a file by an absolute
  path (one that starts with /, with ~ or with a drive letter), and one whose prompts or
  spec name the folder the project sits in or the user's home folder. They say which path
  it is and how to write it. The planner is told to write its plans so, and each project
  type's CLAUDE.md says the same of everything that is committed or published.

  Background:
    Given a project made by the kit, with a GitHub remote and gh signed in

  Scenario: A plan that names a file by an absolute path is not published
    Given a plan docs/plans/score.json whose task "board" reads "/srv/reference/CLAUDE.md"
    When the main session runs "./plan-issues.sh docs/plans/score.json"
    Then it stops before anything is posted to GitHub
    And it names the path, and says to write it from the project's top folder, or as ../<folder>/ for a folder beside the project

  Scenario: A path from a home folder is refused too
    Given a plan whose task "board" owns "~/shop/board.txt"
    When "./plan-issues.sh docs/plans/score.json" runs
    Then it stops the same way, naming "~/shop/board.txt"

  Scenario: A prompt or a spec that names the machine's folders is refused
    Given a plan whose prompt for "board" names the folder the project sits in
    When "./plan-issues.sh docs/plans/score.json" runs
    Then it stops before anything is posted, and says the plan names a folder of this machine
    And the same happens when the plan's spec, docs/plans/score.md, names the user's home folder

  Scenario: The swarm does not start on such a plan
    Given a plan whose task "board" reads "/srv/reference/CLAUDE.md"
    When "./swarm.sh docs/plans/score.json" runs
    Then it stops with the same words, no worktree is made and no worker is started
    And review-swarm.sh stops on it too

  Scenario: Relative paths pass, also to a folder beside the project
    Given a plan whose task "board" reads "index.html" and "../reference/CLAUDE.md"
    When the owner agrees and the main session runs "./plan-issues.sh docs/plans/score.json"
    Then the plan is published, and the issue's body names "../reference/CLAUDE.md"
    And swarm.sh starts the worker, whose brief names the same path

  Scenario: The planner and CLAUDE.md say how to name files
    Then the planner's instructions say to name every file from the project's top folder, a folder beside the project as ../<folder>/, and never by an absolute path
    And CLAUDE.md of the js type and of the java type say the same of everything committed or published
