Feature: Every project can look a library up, and so can the agents that write against one
  Context7 is a documentation server: an agent finds a library, then asks its documentation a
  question. Today only a Java project starts it, and even there only the main session can use
  it: the agents that write against a library are shut out, a headless session is refused, and
  the way CLAUDE.md gives to switch it off does not work in one.
  Now a js project has it too, the same one. The four agents that write against a library can
  use it, a lookup asks the owner nothing, and CLAUDE.md says truly what a lookup sends, how to
  switch it off, and what a session without it does. This replaces what the six-automations
  story said about what a lookup sends and how to switch it off. Which server it is, who signs
  in to it and how the kit's tests check it are in context7-sign-in.feature.

  Scenario: A js project can look its libraries up too
    Given a js project made by the kit
    Then .mcp.json also names the Context7 server, the same one as a Java project's, and the settings enable it
    And CLAUDE.md tells agents to look an API up there before they guess, for the libraries and versions in package.json, and names Cucumber, Playwright and jsdom
    And a Java project keeps its own words: Playwright for Java and Cucumber-JVM, for the version build.gradle.kts pins

  Scenario: The agents that write against a library can use it
    Given a project of either type made by the kit
    Then "planner", "unit-tester", "implementer" and "designer" have Context7's tools, from the project's own server or from the owner's Context7 connector
    And each one's file says when to look something up
    And the other agents are as they were: none of them writes against a library

  Scenario: A lookup asks the owner nothing
    Given a project of either type made by the kit
    Then the settings allow Context7's tools, so a session runs a lookup without a question, a headless one too
    And a headless swarm worker is handed Context7's tools by name, because the settings' allow rules do not count in its fresh worktree
    And nothing else is newly allowed

  Scenario: What a lookup sends is said
    Given a project of either type made by the kit
    Then CLAUDE.md and the README say that a lookup sends Context7's service the library's name and the question, word for word
    And CLAUDE.md has the agent keep the question general: none of the project's code, no key or password, and nobody's name goes in it
    And neither says that nothing of the project can leave: this is a rule for the agent, and nothing enforces it

  Scenario: Switching it off works in every session
    Given a project of either type made by the kit
    Then CLAUDE.md says to switch Context7 off by moving it from the settings' enabled servers to their disabled servers
    And it no longer says that taking it out of the enabled servers is enough: a headless session starts the server anyway
    And it says the agents then work on without it

  Scenario: A session without Context7 says so
    Given a project of either type made by the kit
    Then CLAUDE.md says a cloud session that does not start the project's servers has Context7 only through the Context7 connector, which the owner connects once on claude.ai
    And it has a session without Context7 read the library as it is installed in the project, or say that it is guessing
    And it never says an API was looked up when it was not

  Scenario: The documents say it
    Then docs/design.md and README.md say which projects have Context7, which agents use it, what a lookup sends and how to switch it off
