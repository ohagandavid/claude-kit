# __PROJECT__'s code, and where things go

The app is plain scripts: no build step, no modules. `index.html` loads every script below
with an ordinary `<script>` tag, and they all share one scope, so a name declared at the top
of one script (`APP`, `status`) is known to every script loaded after it. That is why the app
still starts from a double-click on `index.html`.

What keeps it in order is the folders. Each part of the app has one, the page loads them in
the order of this table, and **a script may use only what its own folder and the folders in
its "may build on" declare**. Nothing reaches down the table for a name.

| Folder   | Holds                                                               | May build on | Touches the page |
|----------|---------------------------------------------------------------------|--------------|------------------|
| `js/app` | the rules: what is counted, how the count reads, where the beads go | nothing      | no               |
| `js/gui` | what the user sees and presses: the status line and the canvas      | app          | yes              |

`js/main.js` comes last: it joins the rules to the page (the click, the frame loop) and may
use everything.

**This table is the plan, and the tests read it.** To add a part of the app, add its row (in
loading order) and its folder; to let a folder use another, name it under "May build on".
The placeholder's two rows are a start: a real app usually grows a toolbox first, then one
folder for each subject of its rules, with the GUI last.

## The rules

1. **One direction.** A script uses names from its own folder and from the folders its row
   may build on, which are always rows above it. So each part runs without the parts below:
   `js/app` plays with no page at all.
2. **Only folders marked "yes", and `js/main.js`, touch the browser.** No `document`, canvas,
   `localStorage` or timers anywhere else.
3. **The GUI holds no rules.** A handler calls one function that does the work (`countOne`)
   and then shows the result. What changes, and by how much, belongs in a folder that can be
   played without a page.
4. **No script is longer than 300 lines.** When one grows past that, split it by subject.
5. **A new script** goes in the folder for its part of the app, starts with `'use strict';`
   and a comment saying what it holds, and gets a `<script>` tag in `index.html` among its
   folder's tags (after any script of that folder whose names it uses as it loads).
6. **Every function has a unit test**, written with it: the rules a part at a time with no
   page, the GUI as a page. A full run fails unless the tests ran all of the code
   (`tests/README.md`, "Every line of the app is tested").

The story `tests/stories/a-place-for-everything.feature` checks all of this on every test
run, and `node tests/layout.js` lists what breaks the plan at any time (in the test
container: `./docker-test.sh node tests/layout.js`).

## Trying a part on its own

`tests/harness.js` loads the whole page with `load()`, or one part by name into a bare
JavaScript context, with no page at all, with `part()`: the folder and the folders its row
may build on. The unit tests of the rules load their part this way (`tests/README.md`,
"Adding a unit test"); a folder that touches the page is refused, and tested as a page.

```js
const { part } = require('./tests/harness');
const g = part('app');
g.run('countOne(); countOne()');
g.run('status()');   // 'Counted 2 times.'
```
