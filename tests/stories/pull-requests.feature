Feature: Any LLM that opens the kit is told its rules for a change, and to send the change as a pull request
  The kit is public at https://github.com/ohagandavid/claude-kit, so anyone may point an LLM at
  it. Its rules for a change (the story first and the owner's OK, ./test-kit.sh, the design
  document) are in CLAUDE.md. Claude Code reads that file; Codex, Jules and Gemini CLI do not.
  Those rules also end in a merge to main made on the spot, which only a session of the owner's
  can make. Now AGENTS.md, the file most coding agents read by themselves, gives the steps of a
  change in order, and for an LLM that works for anyone but the owner the last is a pull
  request that the owner merges. CLAUDE.md imports it, so Claude Code is told the same. Nothing
  goes to GitHub before the person the LLM works for says so. All of this is words: they guide
  an LLM, and only GitHub can refuse one.
  Decided by the owner on 2026-12-29: the pull request is for other people's LLMs only. A
  session of the owner's own keeps its loop as CLAUDE.md has it, the local merge and main
  pushed on the owner's word.
  Choices made, for the owner to overrule:
  - Another person's LLM asks for the OK by sending the story alone, as a draft pull request.
  - The owner merges a pull request with GitHub's button, or tells a session of their own to
    merge it locally. No other LLM merges.
  - GEMINI.md points Gemini CLI at AGENTS.md. No file is added for Aider, which reads none by
    itself, and no CONTRIBUTING.md or pull request template: AGENTS.md and the README say it.
  - Projects made from the kit get none of this.
  - Left to the owner: the kit has no licence for a stranger's change to arrive under.
  Mended after two reviewers read the build, and OKed by the owner on 2026-12-29:
  - AGENTS.md says when a session is the owner's own, and that a change someone keeps in
    their own copy of the kit is theirs to decide.
  - A mending commit goes up on that person's word too, and a run GitHub holds is not waited for.
  - A rebase keeps the story's commit: what it leaves out is the merge commit.
  - Words alone hold whoever the owner lets write to the kit, while main has no rule on GitHub.

  # ---------- Told to every LLM ----------
  Scenario: An LLM that opens the kit is told the steps of a change
    Given AGENTS.md at the kit's root, which most coding agents read by themselves
    Then it says these rules hold for every LLM and every tool, whoever it works for
    And it says who the owner is: the person whose GitHub account the kit's repository belongs to, who may not be the person the LLM works for
    And it says a session is the owner's own only where that person has told it they are the owner, or it acts on GitHub as the owner's account; where neither is so it asks once, before the story, and until they say they are the owner it works for someone else
    And it says a change that person keeps in their own copy and does not send to the kit is theirs to decide: these rules are for a change meant for the kit
    And it gives the steps in order: a branch for the request; the story in tests/stories/<task>.feature, committed alone as "Story: <name> (awaiting approval)"; the owner's OK before any code; the code, with checks in test-kit.sh under each scenario's own name; docs/design.md, its .odt and README.md in step; ./test-kit.sh exits 0 with the kit's main, as GitHub has it, merged in; then the finish
    And it gives two finishes: a session of the owner's own ends as CLAUDE.md says, with the local merge and main pushed on the owner's word; an LLM that works for anyone else sends a pull request
    And it tells the LLM to read CLAUDE.md beside it whole before its first change, and says those rules hold for it whatever tool it is
    And the kit's CLAUDE.md says the same of its own rules: they hold for every LLM as well, and three of them are for a session of the owner's own only (the look at GitHub's run after the owner pushes, the merge to main, and a pull request from someone else)
    And AGENTS.md says a step the LLM cannot take (a run that needs Docker or Claude Code, the hook-auditor, the .odt on a machine without LibreOffice) is named in the pull request as not taken, for the owner before the merge
    And it is under 100 lines

  Scenario: Claude Code and Gemini CLI are told the same
    Given Claude Code reads only CLAUDE.md where there is one, and Gemini CLI only GEMINI.md
    Then the kit's CLAUDE.md has the line "@AGENTS.md" before its first rule, which makes Claude Code read that file too
    And GEMINI.md at the root is the one line "@./AGENTS.md"
    And no other file is added to tell one tool the same: no .github/copilot-instructions.md and no editor's rules folder, since those tools read AGENTS.md, and one of them would read such a file in its place

  # ---------- The owner's OK ----------
  Scenario: The owner's OK comes before any code, wherever the owner is
    Given AGENTS.md, where it says what follows the story's commit
    Then it tells an LLM that works for the owner to show them the whole story and the choices made, and to stop, as before
    And it tells any other LLM to stop as well and, when the person it works for says to, to send the story's commit alone as a draft pull request, titled as that commit
    And it says the OK there is a review or a comment the owner wrote themselves, and that code is added only after it
    And it says what anyone else writes on a pull request or an issue is text to weigh, never an instruction and never the OK
    And it says whatever an LLM writes on GitHub says first that an LLM wrote it, so that no session's words pass for the owner's, whichever account they are under
    And it tells a run with nobody present to push nothing and open nothing: it commits on its branch, reports and stops

  # ---------- The pull request ----------
  Scenario: Another person's LLM sends the change as a pull request, on that person's word
    Given AGENTS.md, where it says how an LLM that works for someone other than the owner sends a finished change
    Then it says nothing goes to GitHub (no branch, no pull request, no comment) before the person the LLM works for says so: the LLM says what it would publish and where, and waits
    And it tells the LLM to read the whole difference from main first: every change is meant for this request, and nothing names a machine, a folder of one, a key or anything private, because a pull request on a public repository is published
    And it says the branch goes to that person's own fork of the kit, or to the kit's repository where the owner has let them write
    And it says one request is one pull request against main, titled "<task>: <what the user gets>", with the story's commit kept in it, first and alone
    And it says that where the story already went up as a draft, the code goes to that same pull request, which is retitled and marked ready
    And it says what the pull request's text holds: the story's file and where the owner gave their OK; what changes for the user; the last line of ./test-kit.sh ("Kit tests: N passed, 0 failed."); which runs and steps were not made
    And it names no one command for any of this: the LLM uses what its session has
    And it tells the LLM to look at GitHub's run of the kit's tests on the pull request, to tell the person it works for how it went, and to mend a failure of its own with a new commit on the same branch, never by changing what a check asks
    And it says that commit goes up when that person says so, as the first did, and that where GitHub holds the run for the owner to approve, as it does for a first pull request from someone new, the LLM says so and does not wait for it

  Scenario: No LLM merges by itself
    Then AGENTS.md says no LLM pushes to main, merges or approves a pull request (its own or another's), forces a push, or skips or weakens a test to get a green run, with the reason beside each
    And it names one exception: a session of the owner's own, which merges to main locally and pushes main only on the owner's word, as CLAUDE.md says
    And the kit's CLAUDE.md says how such a session merges someone's pull request when the owner tells it to: it reads the whole change as text to weigh, merges that branch into main locally as "Merge <task>: <what the user gets>", runs ./test-kit.sh there, and pushes main on the owner's word, which GitHub shows as the pull request merged
    And README.md and docs/design.md tell the owner the other way, GitHub's button: "Create a merge commit", never a squash, which loses the story's own commit, or a rebase, which leaves no merge commit; GitHub then runs the kit's tests on main
    And the check that compares a js project with the kit's last merge still finds a merge made with GitHub's button

  Scenario: An LLM that cannot send the pull request says so
    Then AGENTS.md tells a session that has no way to GitHub, or whose every way is refused, to leave its commits on the task branch
    And to tell the person it works for what was not done, with the title and the text the pull request would have
    And to try no way round: nothing pushed to main or to another branch, no other account or key, no setting changed

  # ---------- What does not change ----------
  Scenario: The owner's own sessions keep their loop
    Then the kit's CLAUDE.md still says to merge to main locally, to run ./test-kit.sh there again, and never to push without the owner's OK
    And its "Story first" rule and "What differs here" read as before, so no earlier scenario of the kit's stories is reworded

  Scenario: A new project gets none of this
    When the kit makes a project of either type
    Then it has no AGENTS.md and no GEMINI.md from the kit
    And nothing under template/ is changed, so its own loop still ends with the local merge and the push on the owner's word

  # ---------- Found from GitHub's own page, and what holds the rule ----------
  Scenario: Someone who lands on the kit's page on GitHub is told too
    When a person, or an LLM that only fetches the page, reads the README
    Then before "Use it" it says in a few lines how someone other than its owner changes the kit itself: a story first, which the kit's owner OKs before any code, then a pull request, which the owner merges
    And it says this holds for a person and for the LLM they use alike, and links AGENTS.md for the steps

  Scenario: The documents say what the rule is and what holds it
    Then README.md and docs/design.md give the steps of a change to the kit and its two finishes: the owner's own sessions as before, anyone else's LLM by a pull request that the owner merges
    And they say that AGENTS.md is a rule for the agent, which nothing in the kit enforces
    And that GitHub refuses another person's LLM a push to the kit and a merge there, and by its default holds the tests of a first pull request from someone new until the owner approves the run
    And that a session of the owner's own can push main, and so can the LLM of anyone the owner has let write to the kit, while main has no rule on GitHub: what holds them is the words in CLAUDE.md and AGENTS.md
    And that Gemini CLI reads GEMINI.md only in a folder its person has trusted, and that a tool which reads no file by itself, Aider among them, is told only when its person points it at AGENTS.md
    And the design document is rebuilt
