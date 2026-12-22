---
name: sync-from-kit
description: Compare this project with the Claude starter kit it was made from and propose what to take from the kit - new hooks, agents, scripts, settings. Only the owner starts it, with the path to a kit checkout.
disable-model-invocation: true
argument-hint: <path to the kit checkout>
---

# Sync from the kit

`init.sh` never overwrites a file, so a project keeps the kit it was made with while the
kit gains hooks, agents and fixes. This brings a project up to date, by hand and with the
owner's OK at each step. The kit's checkout is at `$ARGUMENTS` (ask for it if that is empty).

1. **What this project is.** Read `.claude/kit.json` (type, name, slug, the kit's commit it
   was made from). If there is none (a project older than that file), read the type from
   CLAUDE.md's "Project type" line (a project with no such line and plain HTML/JS is `js`),
   take the name from CLAUDE.md's title, and ask the owner if you cannot tell.
2. **What the kit makes today.** In a scratch folder (never inside the project):
   `<kit>/init.sh --type <type> <scratch>/fresh "<Name>" <slug>`. That is this project as
   the kit would make it now.
3. **Compare** `<scratch>/fresh` with the project, leaving out `.git`, `node_modules`,
   `build`, `tests/out` and the app's own code and stories (`js/`, `src/`, `index.html`,
   `style.css`, `tests/stories/`, `tests/unit/`, `docs/design.md` and the built document):
   `diff -rq`, then read the differences that matter. Report three lists, nothing else yet:
   - **The project lacks**: files only the kit has, each with a line on what it is for.
   - **They differ**: each with a short reading of the difference, and whether the
     project's side looks like a deliberate change or just an older kit.
   - **Only the project has**: left alone; listed so the owner sees nothing was missed.
   When `.claude/kit.json` names the kit's commit and the kit is a git checkout,
   `git -C <kit> log --oneline <that commit>..HEAD -- template/` says what changed since, and
   `git -C <kit> diff --name-status --diff-filter=DR <that commit>..HEAD -- template/` lists
   what the kit has dropped or renamed since. Any of those the project still has (the path
   without its `template/common/` or `template/<type>/`) is not the project's own. Give them
   a fourth list:
   - **The kit has dropped**: each with what replaced it, to be removed with the owner's OK,
     so an old skill or hook does not linger beside its replacement (`/story-first`, for one,
     became `/story-first-request`). Without a commit to compare from, say which files under
     "Only the project has" look like the kit's by their place (`.claude/`, the test scripts)
     and ask.
4. **Propose and stop.** Say what you would take, in what order, and what you would leave.
   Files the project changed on purpose (CLAUDE.md, `.claude/settings.json`, anything under
   "They differ" that is not plainly an older kit) are merged by hand, section by section,
   never replaced. Wait for the owner's OK: this is a request like any other, on a branch of
   its own (the request workflow in CLAUDE.md), though its "story" is this list.
5. **After the OK**: copy the lacking files (keep their executable bits), merge the
   differing ones, remove the dropped ones the owner agreed to, and check that a hook the
   settings name exists and is executable. Hooks need `jq`. Run the full tests
   (`./docker-test.sh`); a failure caused by a new guard is a finding for the owner, not
   something to switch off.
6. **Record it**: write the kit's current commit into `.claude/kit.json`
   (`git -C <kit> rev-parse --short HEAD`), commit, and report what was taken, what was
   merged by hand, what was removed, what was left and why. Delete the scratch folder.
   Never push.
