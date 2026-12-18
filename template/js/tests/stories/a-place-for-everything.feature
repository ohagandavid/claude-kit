Feature: A place for everything
  The app's code is laid out to a plan, and the plan is the table in js/README.md: a folder
  for each part of the app, in the order the page loads them, what each may build on, and
  whether it touches the page. These scenarios hold the code to that table on every run. They
  name no folder: to grow the app, add a row to the map and put the scripts where it says.

  Scenario: The plan is written down where the next session will read it
    Then the map says what each folder holds and what it may build on
    And CLAUDE.md sends every new task to the map before it adds a script

  Scenario: Every script has its place
    Then every script under js/ is in a folder of the map or is js/main.js
    And index.html loads every one of them, each folder after the folders it may build on
    And no script is longer than 300 lines

  Scenario: The folders build on one another in one direction only
    Then no script uses a name declared in a folder it may not build on

  Scenario: Only the GUI touches the page
    Then only the folders the map marks, and js/main.js, touch the page, the canvas, storage or timers

  Scenario: The rules run with no page at all
    Given only the folders that do not touch the page, with no page at all
    Then they load without a page: no document, no window, no storage
    When the counter counts 2 times there
    Then its status reads "Counted 2 times."
