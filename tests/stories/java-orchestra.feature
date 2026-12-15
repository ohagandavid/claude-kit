Feature: Start a Java web project with an agent orchestra
  init.sh can now make a Java project as well as the JavaScript/HTML one. A Java project is a
  small web app served by Java 21, built with Gradle, and tested in a real browser with
  Playwright for Java, driven by Cucumber-JVM stories on JUnit 5. It comes with .claude/ filled
  in (settings, the JS type's seven agents on Opus, Sonnet and Haiku) and a CLAUDE.md
  conductor's guide, and shares the JS type's swarm.sh and review-swarm.sh, so the two types
  differ only in their build and test commands. A worker gets 3 tries to make its task pass
  and 2 review rounds, then the branch is left for me.

  Scenario: Java is one of the project types
    When I run ./init.sh --list-types
    Then one line reads "java  Java 21 web app, Gradle, Playwright and Cucumber-JVM"

  Scenario: Make a Java project
    Given an empty folder
    When I run ./init.sh --type java with that folder and "Orchestra Demo"
    Then the folder has build.gradle.kts, settings.gradle.kts and the Gradle wrapper
    And the root project is named "orchestra-demo"
    And the placeholder app is a counter page served by src/main/java/orchestra/demo/App.java
    And its story is tests/stories/counter.feature, driven through a CounterPage page object
    And there is no package.json or js/ folder
    And CLAUDE.md says the project type is Java

  Scenario: A fresh Java project's full test run passes
    Given a Java project fresh from init.sh
    When I run ./docker-test.sh
    Then it starts the app, runs the counter story in Chromium and exits 0
    And ./gradlew test passes on the host too, without Docker

  Scenario: A failing browser test leaves a trace
    Given a story step that fails in the browser
    When the tests run
    Then a Playwright trace zip for that scenario is saved in build/traces/
    And passing scenarios leave no trace behind

  Scenario: The project comes with the same seven agents as the JS type
    Given a Java project fresh from init.sh
    Then .claude/agents/ has the JS type's seven agents with the same names and models
    And their instructions speak Java: Gradle commands, page objects and Playwright for Java
    And the designer's job in a Java project is the page objects, which only it may change
    And the test runner on Haiku runs Gradle and reports only the failures and trace paths
    And .claude/settings.json allows Gradle, the test scripts and local git, and denies git push
    And CLAUDE.md's conductor's guide says which agent takes which step of a request
    And tests use role and label locators, never Thread.sleep, and take users from -DtestUser

  Scenario: Java swarms with the same scripts as the JS type
    Given a Java project fresh from init.sh
    Then swarm.sh and review-swarm.sh are the same files a JS project gets
    And the only Java-specific part is its build and test commands and its review checklist

  Scenario: Swarm a request across parallel workers
    Given the planner has written docs/plans/<task>.md with the spec and contract
    And docs/plans/<task>.json with the task graph, each task's owned files and read list
    When I run ./swarm.sh docs/plans/<task>.json
    Then each ready task gets its own worktree on branch swarm/<task-id>
    And a headless Sonnet worker runs there with at most 15 turns, 3 workers at a time
    And each worker may only run Gradle tests, Playwright and git add/commit, and must commit
    And results and cost are logged in tests/out/swarm/
    And with --best-of 2 a task is raced by Sonnet and Opus and the first to pass wins

  Scenario: Review and merge the swarm
    Given the swarm's workers have finished
    When I run ./review-swarm.sh docs/plans/<task>.json
    Then a branch that touched files outside its task or the contract is rejected without a model
    And an Opus reviewer's JSON verdict rejects Thread.sleep, XPath, empty tests and fixed users
    And a rejected worker gets the reason and up to 2 review rounds, then its worktree is kept
    And approved branches merge one at a time, committed only after the full Gradle run passes
    And nothing is ever undone with git reset --hard

  Scenario: The JavaScript/HTML project is unchanged
    Given an empty folder
    When I run ./init.sh --type js with that folder and "Plain Test"
    Then I get the same JavaScript/HTML project as the JS orchestra branch makes
