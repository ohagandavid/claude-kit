---
name: ship-it
description: Finish an approved, implemented request - full tests, regenerate the design doc, merge to main locally, publish the app artifact for the owner to try. Never pushes.
---

# Ship it (locally)

The finish of `/story-first-request` (its steps 7 to 11): run this when the story for the
current branch is approved and implemented. Hand the test
runs to the `test-runner` subagent, changed screens to `screen-describer`, a last look at the
whole branch to `reviewer`, the design doc (step 2) to `doc-writer`, and the commit, the
artifact's files and the push to `shipper`; the main session merges, accepts screens,
publishes and reports.

1. **Full run** on the task branch: `./docker-test.sh` must exit 0, its coverage included:
   the run fails below 100%, and the answer is a unit test for what never ran (CLAUDE.md,
   "Unit tests"), never a lower bar. If Docker can't
   build here, use the host fallback in `CLAUDE.md` section 2 and say so. Fix failures,
   re-running only what failed, then the full run once more. For screens the run reports
   as changed, have `screen-describer` say what changed on each (or open only
   `tests/out/diffs/<name>.png` yourself; Chromium's, in `tests/out/chromium/diffs/`, only when
   Chromium alone changed); accept intended changes with
   `--accept <name>` (and new screens after one look) so the next run is clean.
2. **Design doc**: update `docs/design.md` for what changed (new sections, tables,
   pictures from `tests/out/`), then `./docker-test.sh node docs/make-design-doc.js`.
   Convert to `.odt` on the host if the container has no `soffice`. Commit
   `docs/design.md` and the `.odt`.
3. **Commit**: `shipper` commits the work on the branch, the files named, with a message that
   says what the user gets.
4. **Merge to `main` locally**: `git checkout main && git merge --no-ff <task>`, run
   `./docker-test.sh` again on `main`. Remove the worktree and delete the branch once it
   passes.
5. **Publish the artifact**: `shipper` gathers the app's files; republish the app's existing
   artifact (link in project memory) from the merged `main`, leaving out the files listed in `CLAUDE.md` section 5.
6. **Report** to the owner: what changed, the test counts and the coverage line, the artifact link and the
   design doc. Ask whether to push. **Do not push** until they say so; when they do, hand
   `shipper` the push of `main` with their own words, and note the pushed commit in project
   memory.
