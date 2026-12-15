# __PROJECT__'s tests

Every request starts as a story here, approved by the owner before any code is written.

## Stories

- `tests/stories/*.feature` are Gherkin stories in a user's words. `RunStoriesTest`
  (`src/test/java/__pkgpath__/`) plays them all with Cucumber-JVM on JUnit 5.
- Step definitions live in `src/test/java/__pkgpath__/steps/`, one class per area
  (`CounterSteps`). PicoContainer hands each step class the scenario's `World` (its
  browser context and page).
- `Hooks` gives every scenario a fresh browser context in one shared headless Chromium,
  traced; a failed scenario's trace is saved as `build/traces/<scenario-name>.zip`.
- Known steps: `Given the test user opens the app`, `When they click Count {int} time(s)`,
  `When they type their name`, `Then the page says {string}`,
  `Then the page greets them by name`. Reuse them, and write new ones in the same voice.

## Page objects

Steps and tests reach the page through `src/test/java/__pkgpath__/pages/` (such as
`CounterPage`), which only the designer changes. Locators go by role, label, text or test id.

## JUnit tests

Plain JUnit 5 tests sit beside the runner: `AppTest` talks to the server over HTTP;
`HomePageTest` extends `support/BasePlaywrightTest`, which gives each test a traced page on
the app and keeps the trace only when the test fails.

## Running

    ./gradlew test                                 everything
    ./gradlew test -Dcucumber.filter.name="plural" scenarios whose name matches
    ./gradlew test --tests '*HomePageTest'         one JUnit class
    ./gradlew test -DtestUser="Kim Lee"            act as another user
    ./docker-test.sh                               everything, in Playwright's image
