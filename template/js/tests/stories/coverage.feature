Feature: A full test run says how much of the app its tests ran, and fails below 100%
  So that no code is left without a test, a full run ends with a coverage stage: the share of
  the app's code that the unit tests and stories ran, folder by folder, and the functions none
  of them ran. The app's code is every script index.html loads, leaving out comments and blank
  space. Node keeps the record itself (NODE_V8_COVERAGE), so no package is added. A run of
  every test holds two things: all the tests together ran 100% of every script, and the unit
  tests alone ran 100% of the rules, the folders that js/README.md does not mark as touching
  the page. Below either, the stage fails and names what never ran. Photographs in a browser
  are not measured, so every run stages the screens in jsdom as well. A run narrowed to some
  tests reports and is not held. These stories measure a made-up app of two folders
  (tests/fixtures/coverage/), run ./run-tests.sh on a single story, and ask the runner which
  stages a run would have ("--plan") instead of making a full run inside a story.

  Scenario: A folder's share is the part of its code that ran
    Given a made-up app with a hold and a bridge
    When its only test stows a sealed crate in the hold and weighs it
    Then the hold's share is more than half of its code and less than all of it
    And the bridge's share is 0%, because no test loaded it
    And the app's share is all the code that ran over all the code there is

  Scenario: The functions no test ran are named
    Given a made-up app with a hold and a bridge
    When its only test stows a sealed crate in the hold and weighs it
    Then the report names "jettison" in js/hold/crates.js as never run, with its line
    And it does not name "stow" or "weigh", which ran
    And js/hold/scales.js is short of 100%, because weighing a loose crate never ran

  Scenario: Comments and blank space are not code
    Given a made-up app with a hold and a bridge
    When a long comment is added to a function no test ran
    Then every share stays the same

  Scenario: Unit tests and stories add up, and each is shown alone
    Given a made-up app with a hold and a bridge
    When its unit test stows a crate and its story steers the bridge
    Then the report gives each folder's share for the unit tests alone, the stories alone, and all the tests together
    And the bridge's share is 0% for the unit tests alone and more than 0% for all the tests together

  Scenario: Code no test ran fails the stage, by name
    Given a made-up app with a hold and a bridge
    When its unit test stows a crate and its story steers the bridge
    And the stage holds the 100%
    Then the stage fails
    And it says "js/hold/crates.js: jettison (line 5) never ran"
    And it says "js/hold/scales.js: lines not run: 5"
    And it says "js/bridge/helm.js: signal (line 5) never ran"
    And it says "Coverage is below 100%: add a test for what never ran, or delete code nothing needs."

  Scenario: A rule only a story reaches fails the stage too
    Given a made-up app with a hold and a bridge
    When its unit test stows a crate and its story steers the bridge
    Then holding the unit tests alone to the bridge says "js/bridge/helm.js: the unit tests alone did not run lines 1, 3-5"
    And it says "The unit tests alone ran less than 100% of js/bridge, the rules"

  Scenario: This app's tests run all of it
    Then the unit tests alone are held to every folder that js/README.md does not mark as touching the page
    And a run of every test holds the 100%: "node tests/coverage.js report" is given "--hold"

  Scenario: A quiet run adds one line, and the report has every script
    Given a run of the tests whose output is not a terminal, asked for coverage
    Then the output has one more line: "Coverage", the share of the app's code that ran, each folder's share in the order the page loads them, and how many functions never ran
    And tests/out/coverage.txt lists every script of the app with its share
    And tests/out/coverage.json holds the same numbers for other tools
    And the test runs that the stories start themselves are left out of the measure

  Scenario: A person at a terminal sees a table
    Given the coverage of the made-up app, reported in a terminal
    Then each folder has a row: its share for all the tests, its share for the unit tests alone, and its functions that never ran

  Scenario: A full run measures without being asked, and other runs only when asked
    Then a full run has a coverage stage
    And a "--quick" run has none
    And a "--quick --coverage" run has one
    And a "--no-coverage" run has none
    And a "--story news" run has none
    And a "--coverage --story news" run has one, marked as narrowed, because its shares cover only those stories
    And a "--shots" run has none, because photographs in a browser are not measured

  Scenario: A narrowed run reports a low share and does not fail on it
    Given a made-up app whose tests ran next to nothing
    When its coverage is reported as a narrowed run
    Then the report says how little ran
    And the stage still passes
