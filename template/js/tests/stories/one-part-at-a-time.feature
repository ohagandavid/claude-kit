Feature: One part at a time
  The unit tests check the app's rules one part at a time. A unit test of the rules loads only
  its own part of the app, which is one folder under js/ and the folders its row in
  js/README.md may build on, into a bare JavaScript context with no page. So a failing test
  points at its own part, and nothing in the GUI can cause the failure or hide it. Only the
  unit tests of the GUI itself, and of the harness that loads the page, load the whole page.
  These scenarios name no folder but the placeholder's: as the app grows, they hold every new
  file of unit tests to the same rule.

  Scenario: A test asks for a part of the app by name
    When a test asks the harness for the part "app"
    Then it is given that folder and the folders its row in the map may build on, in the page's order
    And nothing of the other folders or js/main.js, and no page
    And a part the app does not have is refused, with the names of the parts it has
    And a part that touches the page is refused: the whole page is loaded for those

  Scenario: Only the unit tests of the GUI and of the harness load the whole page
    Then a file of unit tests loads the whole page only when its name begins with "gui-", or it is harness.test.js
    And every other file of unit tests names its part outright, as part('app')
    And a file named for the GUI does load the page

  Scenario: The next session is told how
    Then tests/README.md says a unit test loads the part it is about, and the whole page only to test the GUI
