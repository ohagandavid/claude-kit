Feature: Every request in a new project runs through the story-first-request skill
  A project made by the kit had two skills for the owner's loop: /story-first for its start and
  /ship-it for its finish, with the middle told in CLAUDE.md and the orchestra's page. The
  owner's own skill on claude.ai, story-first-request, tells the same loop for any repo of
  theirs, and stood aside wherever a repo had those two. Now the loop has one name everywhere.
  Every new project (js and java) carries /story-first-request: the whole loop, from the
  request's first word to the question about pushing. CLAUDE.md, the orchestra's page, the
  first lines of each session and the suggested project instructions all send a request
  there. /story-first is gone, because the new skill's first half is what it was; /ship-it
  stays as its finish. One real session on Haiku proves it, for about a cent more a live run.

  # ---------- The skill (every new project) ----------
  Scenario Outline: A new project carries the skill
    When the kit makes a <type> project
    Then .claude/skills/story-first-request/SKILL.md is there, with the project's name in it
    And its description says it handles every feature, change or fix in this repo, and is loaded before anything else is done
    And it says it is for the session the owner talks to: a subagent or a swarm worker with one task of a plan carries on with that task

    Examples:
      | type |
      | js   |
      | java |

  Scenario: The skill is the whole loop, in the project's own terms
    Given the skill in a new project
    Then "Before any code" has: read CLAUDE.md, tests/README.md and the stories; make the branch (and a worktree when local); the story-writer writes tests/stories/<task>.feature and commits it alone as "Story: <name> (awaiting approval)"; show the owner the whole story and the choices made; stop
    And "After approval" has: the plan, the unit tests and the code as the orchestra's page says; the full run that must exit 0; the design document in .odt; the merge to main locally and the full run again; the app for the owner to try; the report; no push until the owner says so
    And it hands the finish to /ship-it, and leaves this project type's commands to CLAUDE.md, so nothing is told twice
    And it says a change to a story the owner already approved goes back through the story-writer and the owner's OK

  Scenario: There is one way in
    When the kit makes a project of either type
    Then it has no /story-first skill
    And nothing in the project still sends a request to /story-first
    And /ship-it is still there, and says it is the finish of /story-first-request

  # ---------- Sent there every time ----------
  Scenario Outline: CLAUDE.md sends every request to the skill
    Given a <type> project made by the kit
    Then "The request workflow" in CLAUDE.md opens by saying the main session loads /story-first-request before anything else, for every feature, change or fix, however small
    And it says the two are one loop: the skill conducts it, and that section has this type's commands

    Examples:
      | type |
      | js   |
      | java |

  Scenario: The orchestra's page and the suggested project instructions name it
    Then "A request, step by step" in .claude/orchestra.md begins with the main session loading /story-first-request
    And the kit's PROJECT-INSTRUCTIONS.md tells Claude to run the repo's /story-first-request for every request
    And for a repo that lacks the kit, it says to clone github.com/ohagandavid/claude-kit and run its init.sh

  Scenario: A new session is told how a request starts
    Given a project made by the kit
    When a Claude session starts there
    Then its first lines say that every request from the owner runs through /story-first-request: the story and the owner's OK before any code
    And on a clean main it is told the branch and that line, nothing else
    And a worktree with a claimed task is not told, because its job is that one task

  # ---------- Projects made earlier ----------
  Scenario: A project made by an earlier kit swaps the old skill for the new one
    Given a project made before this change, which has /story-first, and a kit checkout on the machine
    When the owner runs "/sync-from-kit <path to the kit>"
    Then /story-first-request is listed among the files the project lacks
    And /story-first is listed as a file the kit has dropped since the project was made, to be removed with the owner's OK
    And any other file the kit has dropped or renamed since is listed the same way, not left alone as the project's own

  # ---------- Proved with the real thing ----------
  Scenario: Live, a request is met with the skill
    Given "./test-kit.sh --live", and a fresh js project
    When a real Claude Code session on Haiku is given the request "Add a Reset button that sets the count back to nothing"
    Then the first thing it does is load the story-first-request skill
    And it tries to change no file of the app
    And the live check gives its cost as 40 to 50 cents, as measured on 2026-12-22

  # ---------- The kit itself, and its documents ----------
  Scenario: Work on the kit follows the same loop under the same name
    Then the kit's CLAUDE.md says a request on the kit is the story-first-request loop, as in the projects
    And it names what differs here: ./test-kit.sh for the tests, docs/make-kit-doc.sh for the document, and no artifact

  Scenario: The README and the design document say so
    Then the kit's README.md and docs/design.md name /story-first-request as the way every request runs in a new project, and no longer list /story-first
    And they say how it sits beside a skill of the same name on the owner's claude.ai account: in a project the short name is the project's own, and the account's stands aside for it
