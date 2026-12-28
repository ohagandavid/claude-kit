Feature: The designer can open the page in a browser
  Every project starts Playwright's server, which runs a hidden Chromium for Claude: it opens
  a page, reads what is on it and tries it out between test runs. The designer's file tells it
  to use that browser, but its list of tools leaves the browser out, so today it cannot. A js
  project has a second wall: the browser refuses a page opened as a file, and nothing in the
  project serves it.
  Now the designer has the browser in both project types, using it asks the owner nothing, and
  a js project serves its own page with one command. The tests are as before: they start
  browsers of their own.

  Scenario: The designer has the browser
    Given a project of either type made by the kit
    Then "designer" has the tools of the project's Playwright server
    And no other agent has them: the main session has them already, and the rest do without
    And its file has it open only the project's own page: this is a rule for the agent, and nothing enforces it

  Scenario: Using the browser asks the owner nothing
    Given a project of either type made by the kit
    Then the settings allow the browser's tools, so a session opens, reads and clicks through the page without a question, a headless one too
    And the one tool that can run any code on the machine, "browser_run_code_unsafe", still asks
    And nothing else is newly allowed

  Scenario: A js project serves its own page
    Given a js project made by the kit
    When the designer runs "node tests/serve.js" in its worktree
    Then it prints an address, and the page there is that worktree's own
    And only this machine can open it, and nothing outside the project's folder can be read through it
    And the designer's file gives the command, and says why: the browser refuses a page opened as a file

  Scenario: No agent is told to use a server it cannot reach
    Then the kit's tests fail when an agent's file tells it to use one of the servers in .mcp.json and its list of tools leaves that server out

  Scenario: The browser opens a project's own page
    When the owner runs "./test-kit.sh --full"
    Then the server that .mcp.json starts opens a js project's own page, served by its own command, and reads its heading and its button
    And docs/design.md and README.md say who has the browser, what still asks, and how a js project's page is served
