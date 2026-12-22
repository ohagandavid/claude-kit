Feature: The Java type's example for running one scenario really runs it
  A Java project narrows a run to some scenarios with Cucumber's own filter,
  -Dcucumber.filter.name=<regex>. On JUnit 5 the regex must match a scenario's whole name.
  CLAUDE.md and tests/README.md gave a bare word as their example ("greets", "plural"): a
  bare word matches no scenario's whole name, so every scenario is skipped and Gradle still
  says the build passed. The examples now put .* on each side of the word, and both files
  say why.

  Scenario: The example runs the scenario it names
    Given a Java project made by the kit
    When the narrowed run that tests/README.md gives as its example runs: ./gradlew test -Dcucumber.filter.name=".*plural.*"
    Then the scenario "Several clicks are counted in the plural" runs and passes, and the other two scenarios are skipped
    And the example in CLAUDE.md, ".*greets.*", matches the whole name of "The app greets the user by name" in the same way

  Scenario: The instructions say the regex must match the whole name
    Given a Java project made by the kit
    Then CLAUDE.md and tests/README.md give the example with .* on each side of the word
    And both say that the regex must match the scenario's whole name, and that a bare word runs no scenario and still passes
