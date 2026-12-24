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

## Unit tests

**Code is not done until it has unit tests.** Every class under `src/main/java` has a test
class of its name with `Test`, in the same package under `src/test/java`, and every method
gets a JUnit 5 test there, written with the code. `LayoutTest` fails a run with a class that
has no test class.

```java
class AppTest {
    @Test
    void thePortIsTheFirstArgumentThenThePortVariableThen8080() {
        assertEquals("9000", App.port(new String[] {"9000"}, Map.of("PORT", "7000")));
        assertEquals("7000", App.port(new String[0], Map.of("PORT", "7000")));
        assertEquals("8080", App.port(new String[0], Map.of()));
    }
}
```

- **A rule with a number in it** gets a test of its own whose name holds the number, as
  above (or `@DisplayName("...")` with the rule as a plain sentence). Check each number in
  one test only, so a wrong number fails the test named for its rule.
- **No browser and no server, outside the web layer.** The map
  (`src/main/java/__pkgpath__/README.md`) says which packages serve the web. The tests of any
  other package are plain JUnit: no Playwright, no page objects, no `TestApp`; `LayoutTest`
  fails one that imports them. So put what changes, and by how much, in a package a plain
  test can call, and keep handlers thin.
- **The web layer's own tests**: `AppTest` talks to the server over HTTP (`TestApp` starts it
  once on a free port); `HomePageTest` extends `support/BasePlaywrightTest`, which gives
  each test a traced page on the app and keeps the trace only when the test fails.
- Make a method testable rather than leave it untested: `App.main` hands its arguments,
  the environment and the output to `App.run`, which a test calls with its own.

## Coverage: every line and every branch

`./gradlew test` with no filter ends with the coverage, measured by
[JaCoCo](https://www.jacoco.org/jacoco/) (Gradle's own plugin, its version pinned in
`build.gradle.kts`) over the JUnit tests and the stories together:

    Coverage: 100% of lines, 100% of branches (line by line: build/reports/jacoco/test/html/index.html)

Below 100% of lines or of branches the `coverage` task fails the run and names what never ran:

      src/main/java/__pkgpath__/App.java: lines never run: 41, 42
      src/main/java/__pkgpath__/App.java: line 57: 1 of 2 branches never taken

The HTML report shows every class line by line (green ran, red never ran, yellow a branch
not taken). The answer to a gap is a test, or deleting code nothing needs. The 100% is not
a setting: lowering it, or excluding a class from JaCoCo, is the owner's decision alone. A
narrowed run (`--tests`, `-Dcucumber.filter.name`) ran only some tests, so its coverage is
neither reported nor held. The page's own script, `public/app.js`, runs in the browser and
is not measured; the stories play it.

## Running

    ./gradlew test                                      everything
    ./gradlew test -Dcucumber.filter.name=".*plural.*"  scenarios with "plural" in their name
    ./gradlew test --tests '*HomePageTest'              one JUnit class
    ./gradlew test -DtestUser="Kim Lee"                 act as another user
    ./docker-test.sh                                    everything, in Playwright's image

Every one of these but the two narrowed runs ends with the coverage, and fails below 100%.
Cucumber's filter keeps a scenario only when the regex matches its whole name, hence the
`.*` on each side: a bare word (`"plural"`) runs no scenario, and Gradle still says the
build passed.
