Feature: Subagents start on the task branch, read-only agents are read-only, and a swarm worker can undo a stray change
  A review against real Claude Code found three things the kit took for granted. Once a project
  has a git remote, Claude Code starts a subagent's worktree from the remote's main branch,
  so an implementer or designer never saw the unpushed story and plan. And the commands
  listed in an agent's tools (such as "Bash(git diff:*)") limit nothing: the reviewer, the
  planner and the story-writer could run any command the project allows. And a swarm
  worker told to undo a stray change, or to merge the task branch after a conflict, was told
  to use commands it was not allowed to run, so it spent its turns and review rounds getting
  nowhere. Now every new project (js and java) starts subagent worktrees from the session's
  own HEAD, a hook holds those three agents to the few git commands their job needs, and a
  swarm worker has the four commands that undo and merge, named in the messages that ask for them.
  The hooks need jq (a small system program, "apt install jq"; not an npm package). Without it
  they let everything through, and until now nobody was told: now the session and the owner are.

  # ---------- Where a subagent's worktree starts ----------
  Scenario: A subagent's worktree starts from the task branch
    Given a project made by the kit
    Then its settings tell Claude Code to start worktrees from the current HEAD
    And so an implementer or designer finds the story and the plan in its worktree, pushed or not

  Scenario: A new project type keeps that setting
    Given the kit's add-project-type skill
    Then it lists the worktree setting among those a type's settings.json must keep

  # ---------- What the reading agents may run ----------
  Scenario Outline: A reading agent may run the git commands of its job
    When the <agent> runs "<command>"
    Then the command is allowed

    Examples:
      | agent        | command                              |
      | reviewer     | git diff main...HEAD                 |
      | reviewer     | git show HEAD --stat                 |
      | reviewer     | git log --oneline -5                 |
      | reviewer     | git status --short                   |
      | reviewer     | git diff main...HEAD --stat -- js/   |
      | reviewer     | git log -n 20 --grep="Swarm merge"   |
      | planner      | git log --oneline -5                 |
      | planner      | git diff main...HEAD --stat          |
      | planner      | git status                           |
      | story-writer | git status                           |
      | story-writer | git log -3                           |
      | story-writer | git add tests/stories/score.feature  |
      | story-writer | git commit -m "Story: Keep the score (awaiting approval)" |

  Scenario Outline: Anything else is refused before it runs
    When the <agent> runs "<command>"
    Then the command is refused before it runs
    And the reason names the commands the <agent> may run
    And it says to tell the main session what else is needed

    Examples:
      | agent        | command                                   |
      | reviewer     | node -e "require('fs').writeFileSync('x','y')" |
      | reviewer     | git commit -am fix                        |
      | reviewer     | git merge feature                         |
      | reviewer     | git diff main...HEAD > review.txt         |
      | reviewer     | git diff --output=review.txt              |
      | reviewer     | git status && rm -rf build                |
      | reviewer     | git diff main...HEAD \| head -n 200       |
      | reviewer     | git log \| xargs rm                       |
      | reviewer     | git log $(cat secret.txt)                 |
      | reviewer     | git -C ../other log                       |
      | reviewer     | ./docker-test.sh                          |
      | planner      | git show HEAD                             |
      | planner      | git commit -m plan                        |
      | planner      | ./gradlew test                            |
      | story-writer | git push                                  |
      | story-writer | git merge main                            |
      | story-writer | node docs/make-design-doc.js              |

  Scenario: One git command at a time, shortened by git itself
    When the reviewer runs "git diff main...HEAD | head -n 200"
    Then the command is refused: no pipe, redirect, "&&", ";", "$(...)" or backtick gets through
    And the reason says how to get less output from git itself: "-n <count>", "--stat", "--name-only", "-- <path>", and "--grep" or "-G" to search
    And the reviewer's, planner's and story-writer's files say the same, so they rarely meet the refusal

  Scenario: The other agents and the main session are not held back
    When the implementer, the designer, the test-runner or the doc-writer runs "./docker-test.sh --quick"
    Then this hook says nothing: their own rules still apply (claims, lanes, the commit guard)
    And the main session may run any command the settings allow

  Scenario: The story-writer's commit is still checked by the commit guard
    Given the story-writer has changed a file outside tests/stories/
    When it runs "git commit -m story"
    Then this hook allows the command and the commit guard refuses it, as before

  Scenario: The agents' files say the same as the hook
    Given a project made by the kit
    Then the reviewer's, planner's and story-writer's tools list plain Bash
    And each of the three says which commands it may run and that a hook refuses the rest
    And the orchestra's rules name the hook, .claude/hooks/agent-bash.sh
    And both project types run it before every Bash command

  Scenario: A missing jq does not lock the agents out
    Given a machine without jq
    When the reviewer runs "git diff"
    Then the command is allowed, as with the other hooks

  # ---------- A swarm worker can undo and merge ----------
  Scenario: A swarm worker may run the commands that undo a stray change
    Given a headless swarm worker started by swarm.sh
    Then it may run git restore, git rm, rm and git merge, besides its git and test commands
    And it still may not push, reset, switch or check out a branch, or touch worktrees

  Scenario: A branch that strays is told how to come back, in commands the worker has
    Given a swarm branch that changed stray.txt, which its task does not own
    When review-swarm.sh rejects it
    Then the reason says to undo it with "git restore --source=<task branch> -- <file>", or "git rm <file>" for a file the branch added, then commit
    And it no longer mentions git checkout

  Scenario: A commit refused for a stray file says how to undo it
    Given a swarm worker whose worktree has a changed file its task does not own
    When it runs "git commit"
    Then the commit guard's reason says "git restore <file>, or rm a new one"
    And it no longer mentions git checkout

  Scenario: A worker can merge the task branch after a conflict
    Given a swarm branch that conflicts with work already merged
    When review-swarm.sh sends it back with "git merge <task branch>"
    Then the worker is allowed to run that command

  Scenario: Undoing is still held to the task's files
    Given a swarm worker that deleted a file its task does not own with rm
    When it runs "git commit"
    Then the commit guard refuses the commit, naming the deleted file

  # ---------- Proved against real Claude Code, when the owner asks ----------
  Scenario: The live check is run only on request
    When the owner runs "./test-kit.sh" or "./test-kit.sh --full"
    Then no real Claude session is started, as before
    And "./test-kit.sh --live" starts one, on Haiku, and says what it cost at the end (10 to 15 cents)
    And without Claude Code on the machine it says so and skips, without failing

  Scenario: Live, a subagent's worktree has the unpushed plan
    Given a project made by the kit, with a remote whose main lacks the plan committed on the task branch
    When "./test-kit.sh --live" has a real implementer subagent claim its task
    Then the claim succeeds, in a worktree that starts from the task branch's last commit

  Scenario: Live, the reviewer is refused what its job does not need
    When the same live run has a real reviewer subagent run "git log -n 1" and then "node -e 1"
    Then the first runs and the second is refused by the hook, though the session allows node

  Scenario: Live, the hooks are fed what the other tests assume
    When the live run ends
    Then the hook inputs it recorded name the agent (agent_type) and give the subagent's own worktree as cwd
    And a check that fails prints what Claude Code really sent

  # ---------- A missing jq is said out loud ----------
  Scenario: A session on a machine without jq is told its guards are off
    Given a project made by the kit, on a machine without jq
    When a new session starts
    Then its first lines say that jq is missing, so file ownership, the commit guard, the commit-before-stopping rule and the reading agents' limits are not being checked
    And they say how to install it: "sudo apt install jq"
    And the session is told to tell the owner before it hands work to subagents
    And with jq installed the line does not appear

  Scenario: The kit says what is missing when it makes a project
    Given a machine without jq
    When the owner runs "./init.sh --type js shop Shop"
    Then the project is made as before
    And the kit says jq is missing, what stops working without it, and how to install it
    And likewise for docker, which the full test run needs, with the host fallback CLAUDE.md gives
    And on a machine that has both it says nothing more than before
