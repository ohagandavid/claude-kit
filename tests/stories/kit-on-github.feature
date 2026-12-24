Feature: The kit lives on GitHub, and GitHub checks every push
  The kit now has a home at https://github.com/ohagandavid/claude-kit. The instructions the
  owner pastes into a new claude.ai project, and the README, say to clone it from there.
  GitHub runs the kit's own tests (./test-kit.sh, with the stand-in for Claude Code) on every
  push and pull request, so a change that breaks the kit shows up at once and nothing costs.
  The full Docker runs and the live check with the real Claude stay on a machine that has
  Docker and Claude Code.

  Scenario: A new project's instructions say where the kit lives
    Given the owner pastes PROJECT-INSTRUCTIONS.md into a new claude.ai project
    Then it says to clone the kit from https://github.com/ohagandavid/claude-kit, and names no folder of the owner's machine
    And it gives the init command and how to list the types
    And it no longer sends Claude to "the project files' claude-starter folder"

  Scenario: The README starts from the clone
    When someone reads the README's "Use it"
    Then its first command is "git clone https://github.com/ohagandavid/claude-kit"

  Scenario: GitHub runs the kit's tests on every push and pull request
    Given the workflow .github/workflows/test-kit.yml
    Then it runs ./test-kit.sh on Ubuntu with Java 21, for every push and every pull request
    And it may only read the repository, and uses no secrets
    And it never calls the real Claude, never runs the full Docker runs, and never runs the live check

  Scenario: A failing test shows on GitHub
    When a kit test fails on GitHub
    Then the check fails
    And the run's summary lists each FAIL line, so the owner needn't open the log

  Scenario: The heavy runs stay on a machine with Docker and Claude Code
    When someone reads how the kit is tested
    Then the README says GitHub runs ./test-kit.sh on every push
    And that --full and --live run only on a machine with Docker and Claude Code
