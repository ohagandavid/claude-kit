Feature: Rules checked one at a time
  Each rule of the app with a number in it has a unit test of its own in tests/unit, in the
  rules file for its subject (rules-<subject>.test.js): one small test, named for the rule in a
  plain sentence that holds its numbers, played with no page. So a wrong number fails the test
  named for its rule at once. This story lists every rule: a new rule is a new line here and a
  test whose title is that line, and a rules file may hold no test this story does not list.
  The rules below are the placeholder counter's; replace them with the real app's.

  Scenario: The counter, rule by rule
    When the unit tests in tests/unit/rules-counter.test.js are run
    Then every one of them passes
    And each of these rules has a test named for it
      | The count starts at 0, and each count adds 1 |
      | One thing is counted as 1 time, and any other number as times: 0 times, 2 times |
      | The status says how many times in a sentence: Counted 2 times. |
      | There is one bead more than the count, and the beads start again after 12 to a row |
      | The first bead is 40 px from the left, and each next one 36 px further |
      | A bead bobs 40 px either side of a line 80 px down, twice as fast as the clock, each a step behind the last |
      | A bead is 30 degrees of hue on from the one before, turns 40 degrees a second, and starts again at 360 |

  Scenario: Every rules file is listed here
    Then every file tests/unit/rules-*.test.js is run by a scenario of this story

  Scenario Outline: A wrong number fails the test named for its rule, and only that one
    Given a copy of the app's rules in which <the number> is <wrong> instead of <right>
    When the unit tests in tests/unit/<tests> are run on the copy
    Then exactly one test fails: the one for the rule that begins "<rule>"

    Examples:
      | the number                      | right | wrong | tests                 | rule                                 |
      | the beads to a row              | 12    | 10    | rules-counter.test.js | There is one bead more than the count |
      | the space from bead to bead     | 36 px | 30 px | rules-counter.test.js | The first bead is 40 px              |
      | the hue a bead turns in a second | 40    | 45    | rules-counter.test.js | A bead is 30 degrees of hue          |

  Scenario: The next session is told where a rule's test goes
    Then tests/README.md says a rule with a number in it gets a unit test named for it, in the rules file for its subject
