---
name: claude-code-upgrade-check
description: Check whether Claude Code has moved on since the kit's live check last passed, and rerun the live check if it has; also report a newer Playwright MCP version, and whether Context7's setup now writes another rule or skill than the kit has. Use when the owner asks, or from the weekly check.
---

# Has Claude Code moved on?

The kit's guards rest on what Claude Code does: where a subagent's worktree starts, what a
hook is sent, what an agent's `tools:` limits. Three of those beliefs were wrong at one
version (2.1.352) and only a live run showed it. `docs/claude-code-version.txt` holds the
version `./test-kit.sh --live` last passed on, and the date.

1. Compare `claude --version` with the first field of `docs/claude-code-version.txt`.
   - **The same**: say so, with the date it passed, and run nothing.
   - **No file yet, or a different version**: tell the owner both versions and that the live
     check costs 40 to 50 cents, and **wait for their OK** (in an unattended run, report and
     stop here).
2. After the OK: `./test-kit.sh --no-gradle --live`. It runs two real sessions on Haiku in
   scratch projects and, when every live check passes, writes the new version and date to
   `docs/claude-code-version.txt` itself; commit that file (`Claude Code <version>: the live
   check passes`). A failed run leaves the file alone.
3. When a live check fails, the run prints what Claude Code really sent the hooks. Report
   each failed check with that, and say which belief of the kit it breaks (`docs/design.md`,
   "Testing the kit"). Fixing it is a request of its own: story first. Do not change a hook
   or a setting here.
4. **The Playwright MCP pin.** Compare the version pinned in `template/js/.mcp.json` with
   `npm view @playwright/mcp version`. Report a newer one in a line; never change the pin
   here. A new pin is a story of its own, proved by `./test-kit.sh --full`, because each
   version wants its own browser build, and because the settings allow every tool of the
   server but the one that runs any code on the machine: `--full` fails when a version calls
   that tool something else, or has another like it.
5. **Context7's rule and skill.** Context7 runs its server itself, so there is no version left
   to compare. Run `.claude/skills/claude-code-upgrade-check/context7-setup.sh` instead: it
   fetches both from Context7's repo on GitHub, where Context7's setup takes them from, compares
   them with the kit's, and prints a line for each that differs or could not be fetched. It
   runs nothing of Context7's. Report those lines and change nothing here. Taking new words
   over is a story of its own: both files go in `template/common/` and in the kit's own
   `.claude/` at once, word for word.
