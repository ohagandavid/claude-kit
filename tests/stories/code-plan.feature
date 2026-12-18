Feature: A new project's code has a plan, and the tests hold it
  Lightlag's CLAUDE.md gained one thing since the kit was split from it: a section 0, "The code
  has a plan: read it before adding to it". It points at a map of the code (a folder for each
  part, and what each may build on) and at a story that fails any run that breaks the plan.
  That is what keeps Lightlag's code in its folders from one session to the next. New projects (js and java) now start with the same: the section in CLAUDE.md,
  a map beside the code, and a check that runs with the tests. The map is the source: the
  check reads the folders and their order from the map's own table, so growing the app means
  editing the map, not the tests. What is Lightlag's alone (its catalogue of ships and items,
  its notice board, the --soak run, the checkout's path) stays there.

  # ---------- CLAUDE.md sends each session to the map ----------
  Scenario Outline: CLAUDE.md starts with the plan
    Given a <type> project made by the kit
    Then CLAUDE.md has a section "The code has a plan: read it before adding to it", before the request workflow's details
    And it names the map, <map>, and says to read it before adding a file or a new kind of thing, and to put the code where it says
    And it gives the rules in one sentence: a file may use only its own folder and the folders before it, only the part that shows the page touches the page, no file is longer than 300 lines
    And it names the check that fails any run that breaks the plan: <check>

    Examples:
      | type | map                                  | check                                         |
      | js   | js/README.md                         | tests/stories/a-place-for-everything.feature  |
      | java | src/main/java/<package>/README.md    | the JUnit test LayoutTest                     |

  # ---------- The js type ----------
  Scenario: The placeholder app is laid out to the plan
    Given a js project made by the kit
    Then its scripts are in two folders and js/main.js: js/app (the counter's rules, no page) and js/gui (what the user sees and presses)
    And index.html loads js/app, then js/gui, then js/main.js
    And the app does what it did: the counter story, the unit tests and the screens pass unchanged

  Scenario: The map says where things go
    Given a js project made by the kit
    Then js/README.md has a table with a row for each folder: what it holds and what it may build on
    And its rules: one direction, only js/gui and js/main.js touch the browser, the GUI holds no rules, no script longer than 300 lines, and how to add a script
    And it says how to add a folder: a new row in the table, in loading order

  Scenario: The story holds the plan on every run
    Given a js project made by the kit
    When the tests run
    Then "a-place-for-everything" checks that every script under js/ is in a folder of the map or is js/main.js
    And that index.html loads every one of them, each folder after the folders it may build on
    And that no script uses a name declared in a folder loaded after its own
    And that no script outside js/gui and js/main.js touches the page, the canvas, storage or timers
    And that no script is longer than 300 lines

  Scenario Outline: Breaking the plan fails the run, in words
    Given a js project made by the kit
    When someone <breaks it>
    Then the full run fails, and the failure says <what>

    Examples:
      | breaks it                                              | what                                                    |
      | adds js/extra/thing.js with no row in the map          | js/extra is not in the map (js/README.md)               |
      | adds js/app/forgotten.js that index.html does not load | index.html does not load js/app/forgotten.js            |
      | makes js/app/counter.js call a function of js/gui      | js/app/counter.js uses a name from js/gui, loaded after it |
      | makes js/app/counter.js read document                  | js/app/counter.js touches the page: document            |
      | grows a script to 301 lines                            | it is 301 lines long; the limit is 300                  |

  Scenario: A part runs on its own
    Given a js project made by the kit
    When a test loads only js/app, with no page
    Then the counter counts there, which shows the rules need no GUI
    And tests/README.md says how to load some folders alone

  Scenario: The check comes with the project
    Given a js project made by the kit
    Then tests/layout.js reads the scripts without running them, with acorn, pinned in package.json and package-lock.json
    And the test image is built with it, so ./docker-test.sh needs nothing more

  # ---------- The java type ----------
  Scenario: A Java project has a map and a test that holds it
    Given a java project made by the kit
    Then src/main/java/<package>/README.md has a table of packages: what each holds and what it may build on
    And LayoutTest checks that every package is in the table, that no class imports from a package listed after its own, and that no source file is longer than 300 lines
    And "./gradlew test" runs it with the other tests

  Scenario Outline: Breaking the plan fails a Java run, in words
    Given a java project made by the kit
    When someone <breaks it>
    Then "./gradlew test" fails, and the failure says <what>

    Examples:
      | breaks it                                         | what                                         |
      | adds a package with no row in the map             | the package is not in the map                |
      | grows a source file to 301 lines                  | it is 301 lines long; the limit is 300       |

  # ---------- The agents know the plan ----------
  Scenario: The planner and the reviewer work from the map
    Given a project of either type
    Then the planner reads the map before it plans, gives each new file to the folder the map names, and puts a new folder's row in the contract
    And the reviewer rejects a file put where the map does not say, and a map change the plan did not ask for
    And the implementer and the designer are told to read the map before adding a file

  Scenario: The design document says what the plan is
    Given a project of either type
    Then docs/design.md has a short section on how the code is laid out, pointing at the map
