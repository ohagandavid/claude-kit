@screen
Feature: Screens
  Ada Okafor poses on every screen of the app. With ./run-tests.sh each scenario is played
  in a headless browser at 1400 by 850 pixels unless it says otherwise, then photographed
  into tests/out under the name of its tag, and tests/out/index.html shows them all. A
  picture passes when its story finished without an error, the screen shows no "undefined"
  or "NaN", and the picture is not blank. --quick stages them in jsdom without pictures.

  @home
  Scenario: The first screen
    Given Ada Okafor opens the app
    When 1 second passes
    Then the screen reads cleanly

  @counted
  Scenario: After some counting, on a phone
    Given a 420 by 860 pixel window
    And Ada Okafor opens the app
    When she clicks Count 5 times
    And 1 second passes
    Then the screen reads cleanly
