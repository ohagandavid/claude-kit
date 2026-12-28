Feature: What the swarm posts on GitHub never names a folder of this machine
  The plan check keeps a plan clean, but two other things the scripts post can still name
  a folder. The issues name the plan as it was given to the script, so a plan given by its
  full path puts that path in every issue. And the comments quote words the scripts did not
  write: a worker's last words, a reviewer's reasons and the last lines of a failing test
  run. Now the plan is always named from the project's top folder, and every comment is
  rewritten before it is posted: the project's own folder is dropped (js/board.js), the
  folder the project sits in becomes ../ and the user's home folder becomes ~. Only what is
  posted changes; the terminal and tests/out/swarm/ keep the full paths.

  Background:
    Given a project made by the kit in /srv/work/shop, with a published plan docs/plans/score.json

  Scenario: A plan given by its full path is named from the top folder
    When the main session runs "./plan-issues.sh /srv/work/shop/docs/plans/score.json"
    Then every issue names the plan "docs/plans/score.json"

  Scenario: A worker's last words are rewritten before they are posted
    Given the worker for "board" ends with "DONE: wrote /srv/work/shop-swarm-board/js/board.js"
    When swarm.sh comments on the task's issue
    Then the comment reads "DONE: wrote ../shop-swarm-board/js/board.js"

  Scenario: A rejection's reasons and a failing run's last lines are rewritten too
    Given the full tests fail after the merge with a line naming "/srv/work/shop/js/board.js:12"
    When review-swarm.sh comments on the task's issue
    Then the comment names "js/board.js:12", and a path under the user's home folder is written from "~/"

  Scenario: Only what is posted changes
    Then the terminal and tests/out/swarm/ keep the full paths
