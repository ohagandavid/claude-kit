@screen
Feature: Screens
  Ada Okafor poses on every screen of the app. With ./run-tests.sh each scenario is played
  in a headless browser at 1400 by 850 pixels unless it says otherwise, then photographed
  into tests/out under the name of its tag, and tests/out/index.html shows them all. A
  picture passes when its story finished without an error, the screen shows no "undefined"
  or "NaN", and the picture is not blank. --quick stages them in jsdom without pictures.
  "the screen shows" lines are checked after the run by a local vision model (Moondream),
  so nobody has to open the picture to know the screen is right.

  @home
  Scenario: The first screen
    Given Ada Okafor opens the app
    When 1 second passes
    Then the screen reads cleanly
    And the screen shows "a button labelled Count"
    And the screen shows "the words Nothing counted yet"

  @counted
  Scenario: After some counting, on a phone
    Given a 420 by 860 pixel window
    And Ada Okafor opens the app
    When she clicks Count 5 times
    And 1 second passes
    Then the screen reads cleanly
    And the screen shows "the words Counted 5 times"
    And the screen shows "a row of coloured circles"
