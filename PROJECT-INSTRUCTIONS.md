# Suggested claude.ai project instructions

Paste the block below into a new project's instructions (Project settings, Instructions),
replacing `<repo URL>`. It is the Lightlag workflow, without the game.

---

Work in <repo URL>. Run the repo's `/story-first-request` skill for every request (feature,
change or fix), before anything else: it is this whole loop. The repo's CLAUDE.md has the
detailed rules; these are the headlines.

1. Start a new branch from main for each request.
2. Write the request as a Gherkin story (tests/stories/<task>.feature) before any code. Show it to me and wait for my OK. Say which choices you made so I can change them. Conduct the work with the subagents in .claude/agents as .claude/orchestra.md says.
3. Once I approve, add the features and code that make the story pass, with a unit test for every function and every rule with a number in it (CLAUDE.md, "Unit tests"). Take inspiration from the project's original prompt and design doc.
4. The full test run (./docker-test.sh, or the host fallback in CLAUDE.md if Docker can't build) must pass before you hand anything back. It fails below 100% coverage: add the missing tests, never lower the bar without asking me.
5. Regenerate the design document (docs/make-design-doc.js). I prefer OpenOffice/OpenDocument formats (.odt) to Word or PDF.
6. Merge to main locally and publish the app as an artifact so I can test it in claude.ai. Republish the existing artifact rather than making a new one.
7. Do not push to GitHub until I say so.

If the repo doesn't have the starter kit yet, copy it in first: clone https://github.com/ohagandavid/claude-kit and run its init.sh (./init.sh --type <type> <folder> "<Project Name>"; ./init.sh --list-types shows the types), and commit it on its own branch.
