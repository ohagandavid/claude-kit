Feature: A Java project's swarm tests in Docker, and Playwright's MCP server really opens a page
  A review found two things a Java project took for granted on a machine with no screen. Its
  swarm ran the tests with Gradle on the host, which needs a Java and a Chromium installed
  there, while everything else in the project calls ./docker-test.sh the full run. And its
  Playwright MCP server asked for Google Chrome, which such a machine does not have. Trying
  the fix showed more: the js type's server, which does ask for Chromium, could not open a
  page either, because the browser build that version of the server wants (about 170 MB) had
  never been downloaded, and nothing said how. Now a Java swarm tests in Docker like the
  rest, both types' servers use Chromium, the project says how to fetch the browser once, and
  the kit's --full run proves that the server opens a page.

  # ---------- The Java swarm tests in Docker ----------
  Scenario: A Java swarm merges only after the Docker run passes
    Given a Java project made by the kit
    Then its swarm settings make the full run "./docker-test.sh ./gradlew clean test --console=plain"
    And the quick run a worker uses is "./docker-test.sh", narrowed with "--tests" or "-Dcucumber.filter.name"
    And a headless worker may run "./docker-test.sh" and no Gradle on the host

  Scenario: Without Docker the owner can still swarm on the host
    Given a machine where Docker cannot run (a cloud session)
    Then the swarm settings' comments and CLAUDE.md give the host commands to put in TEST_CMD and QUICK_TEST_CMD for that run
    And the environment still overrides the settings file, as before

  Scenario: Worktrees test in Docker at the same time
    Given two worktrees of a Java project that share one Gradle cache
    When each runs "./docker-test.sh" at the same moment
    Then both runs pass, and neither waits on the other's lock until it times out

  Scenario: A fresh Java project passes its full Docker run
    When the owner runs "./test-kit.sh --full"
    Then a new Java project's "./docker-test.sh" exits 0, as a new js project's does

  # ---------- Playwright's MCP server opens a page ----------
  Scenario: Java's MCP server uses Chromium, like js's
    Given a Java project made by the kit
    Then its .mcp.json starts the server with "--headless --browser chromium", at the same pinned version as js

  Scenario: The project says how to fetch the server's browser, once
    Given a project of either type, on a machine where the server's Chromium was never downloaded
    Then the steps printed after init, CLAUDE.md and the designer's file give the command: "npx @playwright/mcp@<pinned version> install-browser chrome-for-testing"
    And they say it is needed once per machine and downloads about 170 MB
    And the settings let Claude run exactly that command without asking

  Scenario: The pinned version is written once per project
    Given a project of either type
    Then the version in the install command is the one in .mcp.json, and the kit's tests fail if they differ

  Scenario: The kit proves the server opens a page
    When the owner runs "./test-kit.sh --full"
    Then for each type the kit fetches the browser if it is missing, starts the server exactly as the project's .mcp.json says, and has it open a page with a Count button
    And the check passes only if the server answers with that page, not with an error
    And the plain "./test-kit.sh" starts no server and downloads nothing, as before
