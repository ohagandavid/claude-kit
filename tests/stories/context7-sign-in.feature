Feature: Library lookups go through Context7's own server, signed in to the owner's account
  Context7's get-started page has Claude Code use the server that Context7 runs, signed in to
  the owner's account, with a rule and a skill that say when and how to look something up. A
  project made by the kit starts a copy of that server on the machine instead
  (@upstash/context7-mcp 4.9.15), signed in to nothing and with a smaller allowance.
  Now both project types are set up as the page says. The owner signs in once on a machine, and
  every project and swarm worker there shares that sign-in. There is no copy to fall back on:
  where nobody has signed in, or the sign-in has run out, there are no lookups, and the session
  says so and works on without them.
  The lines about a pinned version in the context7 and six-automations stories change to match.

  Scenario: A new project uses Context7's own server
    Given a project of either type made by the kit
    Then .mcp.json names Context7's own server, https://mcp.context7.com/mcp/oauth, with no key in it, and starts no copy on the machine
    And the rule and the skill that Context7's setup writes for Claude Code are in the project, word for word
    And the settings are as they were: the server is enabled, and a lookup asks the owner nothing

  Scenario: The owner signs in once on a machine
    Given a project of either type made by the kit
    Then the steps the kit prints for a new project say how: open it in Claude Code, type "/mcp", choose context7, then "Authenticate"
    And CLAUDE.md and the README say so too, with "claude mcp login context7" for a machine without a browser
    And they say that the sign-in covers every project and swarm worker on that machine, and that it can run out
    And CLAUDE.md leaves the sign-in to the owner: no agent signs in, or asks for a key or a password

  Scenario: A session that is not signed in says so and works on
    Given a project of either type made by the kit
    Then CLAUDE.md has it say in one line that Context7 needs the owner to sign in, and then read the library as it is installed, or say that it is guessing
    And a cloud session still has Context7 only through the owner's connector, because nobody can sign in there

  Scenario: What Context7 gets is said
    Given a project of either type made by the kit
    Then CLAUDE.md and the README say that lookups are made, and counted, under the account that signed in
    And that every session connects to Context7 when it starts, before anything is looked up
    And the rule to keep a question general also holds for whatever other tools the owner has turned on at Context7, such as the one that sends it feedback

  Scenario: The kit's tests need no account
    When the owner runs "./test-kit.sh", or GitHub does
    Then nothing signs in and no key is needed
    And they fail when the two types name different Context7 servers
    And "--full" also finds the server at that address, asking for a sign-in

  Scenario: The live check looks something up with the owner's sign-in
    When the owner runs "./test-kit.sh --live" on a machine that is signed in to Context7
    Then the real implementer, in a project made a minute before, asks Context7 about a library and is neither refused nor asked
    And on a machine that is not signed in the check says it was skipped, and how to sign in, and the rest of the live check is as before

  Scenario: The upgrade check compares the rule and the skill
    Then "/claude-code-upgrade-check" compares them with what Context7's setup writes now, as there is no version left to compare
    And it reports a difference in a line and changes nothing

  Scenario: Work on the kit itself can look things up too
    Given a session in the kit's own folder
    Then it has the same server, rule and skill as a new project, and its lookups ask nothing either
    And docs/design.md and README.md say which projects use Context7's server, how to sign in, and what a session does without it
