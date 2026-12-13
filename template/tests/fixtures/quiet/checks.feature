Feature: Fixture checks
  Scenario: The first check passes
    Given a check that passes
  Scenario: The second check passes
    Given a check that passes
    And another check that passes
  @fail
  Scenario: The third check fails
    Given a check that passes
    When the cargo is counted
    Then there are 40 crates
  @screen
  Scenario: The home screen
    Given a check that passes
    Then the home screen looks as approved
