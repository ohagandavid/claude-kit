Feature: Test runs speak up only about what failed
  So that Claude reads a few lines after each run instead of every passing check, a run
  that isn't watched in a terminal prints only failures and totals. The full check-by-check
  record still goes to tests/out/. These stories run ./run-tests.sh on a single story, and a
  small fixture suite (tests/fixtures/quiet/) with checks that pass and fail on purpose.

  Scenario: A passing run piped to a file or to Claude is a few lines long
    Given a run of the tests whose output is not a terminal
    When every check passes
    Then the output has one line per stage, with its count: syntax, unit tests, stories
    And no line for each passing unit test or story
    And it ends with "ALL PASSED"
    And the whole output is at most 15 lines

  Scenario: A failing check is shown in full, and only it
    Given a run of the fixture checks whose output is not a terminal
    When one check fails
    Then the output names that check with its failing step and error
    And no passing check is listed, nor any step that passed, nor a stack frame
    And it ends with one line of totals

  Scenario: A screen that changed is named with its share and diff picture
    Given a run of the fixture checks whose output is not a terminal
    When the home screen has changed from its baseline
    Then the output names the home screen, the share of its pixels that changed and tests/out/diffs/home.png

  Scenario: A person at a terminal still sees every check
    Given a run of the tests in a terminal
    Then every passing check gets its own line, as before

  Scenario: Anyone can ask for either kind of output
    Given a run of the tests
    Then "--verbose" lists every check even when the output is not a terminal
    And "--quiet" lists only failures and totals even in a terminal

  Scenario: The full record is kept whichever output was chosen
    Given a quiet run of the tests
    Then tests/out/unit.log lists every unit test
    And tests/out/stories.html reports every story
