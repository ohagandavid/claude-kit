Feature: A new project unit-tests its code, and a full run fails below 100% coverage
  Lightlag gained a way of unit testing after the kit was split from it (it is on GitHub's
  main, ahead of the checkout on claudecino): a unit test loads only the part of the game it
  is about, each rule with a number in it has a test named for the rule, and a full run ends
  with a coverage stage that names the functions no test ran. New projects (js and java) now
  start with the same, and CLAUDE.md and the agents require it of every change. One thing is
  stricter than in Lightlag, where the coverage stage reports and never fails: here a full run
  fails unless the tests ran 100% of the app's code, and the placeholder app starts at 100%.
  The js type lifts Lightlag's own tools (Node's coverage record, tests/coverage.js, no new
  package). The java type gets the equivalents: plain JUnit 5 tests, and JaCoCo, which comes
  with Gradle, holding lines and branches at 100%.

  # ---------- CLAUDE.md and the agents require unit tests ----------
  Scenario Outline: CLAUDE.md says every change comes with its unit tests
    Given a <type> project made by the kit
    Then CLAUDE.md has a section "Unit tests", and the request workflow's step 3 points at it
    And it says code is not done until it has unit tests: a test for each function added or changed, and for each rule with a number in it a test named for the rule in a plain sentence that holds the number
    And it says a unit test loads only the part it is about, <alone>
    And it says a full run fails below 100% coverage, where to read what no test ran, <report>, and that the answer to a gap is a test, or deleting code nothing needs
    And it says the 100% is never lowered and no code is left out of the measure without the owner's OK
    And tests/README.md says how to add a unit test, with an example

    Examples:
      | type | alone                                                                  | report                               |
      | js   | with part('<folder>') and no page; only gui-<subject>.test.js loads the page | tests/out/coverage.txt               |
      | java | a plain JUnit test with no browser and no server, for all but the web layer | build/reports/jacoco/test/html/index.html |

  Scenario: The agents hold the rule
    Given a project of either type
    Then the planner gives each task the unit test files of the code it owns
    And the implementer writes the unit tests with the code, and does not finish with a function or rule untested
    And the reviewer rejects a diff with a new function or rule that no unit test calls, a rule's test not named for its rule, and any lowering of the 100% or code left out of the measure
    And the test-runner reports the coverage line, and what never ran when the run fails on it
    And the orchestra's page and the /ship-it skill say a full run includes the coverage

  # ---------- The js type: lifted from Lightlag ----------
  Scenario: A test asks for a part of the app by name
    Given a js project made by the kit
    When a unit test asks the harness for the part "app"
    Then it is given js/app and the folders its row in js/README.md may build on, in the page's order, and no page
    And a part the app does not have is refused, with the names of the parts it has

  Scenario: Only the unit tests of the GUI and of the harness load the whole page
    Given a js project made by the kit
    Then the placeholder's rules are tested in tests/unit/rules-counter.test.js with part('app'), and the page in tests/unit/gui-counter.test.js
    And the story "one-part-at-a-time" fails a run in which any other file of unit tests but harness.test.js loads the whole page

  Scenario: Each rule has a test named for it
    Given a js project made by the kit
    Then the story "rules-one-at-a-time" lists the placeholder's rules, such as "One thing is counted as 1 time, and any other number as times: 0 times, 2 times" and "The beads start again after 12 to a row"
    And it fails if a rule it lists has no passing test of exactly that name in tests/unit/rules-*.test.js, or if a rules file holds a test it does not list
    And changing a rule's number in the app fails the test named for that rule and no other

  Scenario: A full run measures coverage
    Given a js project made by the kit
    When the full tests run
    Then the run ends with a line "Coverage: 100% of the app's code ran", with each folder's share in the order the page loads them
    And tests/out/coverage.txt lists every script index.html loads with its share, for the unit tests alone and for all the tests, and coverage.json holds the same as data
    And the app's code is counted in characters, leaving out comments and blank space
    And Node keeps the record itself (NODE_V8_COVERAGE), read by tests/coverage.js with acorn, so package.json gains nothing
    And every run stages the screens in jsdom as well, since photographs in a browser are not measured

  Scenario: The placeholder app starts at 100%
    Given a js project made by the kit
    When the full tests run
    Then the unit tests alone ran 100% of js/app, the rules
    And all the tests together ran 100% of every script the page loads
    And the run passes

  Scenario Outline: Code no test ran fails a js run, by name
    Given a js project made by the kit
    When someone <adds>
    Then the full run fails, and the failure says <what>

    Examples:
      | adds                                                                | what                                                                    |
      | adds a function "reset" to js/app/counter.js that no test calls     | js/app/counter.js: reset (line N) never ran; coverage is below 100%     |
      | adds a branch to status() that only a story reaches, no unit test   | the unit tests alone ran less than 100% of js/app, naming the lines     |
      | adds a function to js/gui/page.js that neither a story nor a test reaches | js/gui/page.js, the function and its line                         |

  Scenario: Narrowed runs measure only when asked, and never fail on the share
    Given a js project made by the kit
    Then a "--quick" run has no coverage stage, and "--quick --coverage" has one that holds the 100%
    And a "--story <regex>" or UNIT_TESTS run has none, and with "--coverage" one marked as narrowed, which reports and does not fail
    And "--no-coverage" drops the stage from a full run, and "--shots" never has one
    And "--plan" says which stages a run would have, and stops

  # ---------- The java type: the equivalents ----------
  Scenario: A Java run measures coverage with JaCoCo
    Given a java project made by the kit
    When "./gradlew test" runs with no filter
    Then JaCoCo measures every class under src/main/java, over the JUnit tests and the stories together
    And the run ends with a line "Coverage: 100% of lines, 100% of branches"
    And build/reports/jacoco/test/html/index.html has every class, line by line
    And JaCoCo is Gradle's own plugin, its version pinned in build.gradle.kts; ./docker-test.sh needs nothing more

  Scenario: The Java placeholder starts at 100%
    Given a java project made by the kit
    When "./gradlew test" runs
    Then every line and every branch of App ran, the choice of port and main() included
    And the run passes

  Scenario Outline: Code no test ran fails a Java run, by name
    Given a java project made by the kit
    When someone <adds>
    Then "./gradlew test" fails, and the failure says <what>

    Examples:
      | adds                                                      | what                                                          |
      | adds a method to App that no test calls                   | the class, that its lines covered are below 100%, and the report's path |
      | adds an "if" to App of which the tests take only one side | the class, and that its branches covered are below 100%       |
      | adds a class Greeter with no GreeterTest                  | Greeter has no unit test: GreeterTest is missing              |

  Scenario: Every Java class has its test class, and rules are tested without a browser
    Given a java project made by the kit
    Then LayoutTest also checks that each class under src/main/java has a test class of its name with "Test", in the same package
    And that a test class outside the web layer's package uses neither Playwright nor the test server
    And AppTest covers the placeholder's one class: what it serves, what it refuses, and which port it takes

  Scenario: A narrowed Java run does not fail on the share
    Given a java project made by the kit
    When "./gradlew test --tests '*AppTest'" or "-Dcucumber.filter.name=..." runs
    Then the tests run and the 100% is not checked, because only some tests ran

  # ---------- Both types ----------
  Scenario: The design document gives the coverage
    Given a project of either type
    Then docs/design.md has a short section on unit tests and coverage, with {{coverage}} filled in from the last full run

  Scenario: The kit's own documents are in step
    Then the kit's README.md and docs/design.md say new projects unit-test their code and hold 100% coverage, what was lifted from Lightlag, and what is the Java equivalent
    And the /add-project-type skill says a new type needs its unit tests, a coverage tool and the 100% bar
