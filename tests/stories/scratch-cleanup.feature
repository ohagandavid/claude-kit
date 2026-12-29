Feature: The kit's tests remove only the scratch folder they made
  ./test-kit.sh works in a scratch folder that it makes with mktemp, keeps under the name TMP,
  and removes when it ends. TMP is also a name a machine's environment may set: in a cloud
  container it is /tmp. So a piece of the script run by itself, without the line that makes
  the folder, removed whatever TMP named when it ended. On 2026-12-29 a reviewer tried one
  block of checks that way in a cloud container, and all of /tmp went: a session's own files,
  a running test's folder, and the helper that signs its commits. Now the clean-up removes
  the folder this run made and no other, whatever TMP says, and a run that cannot make its
  folder stops before its first scenario.
  Choices made, for the owner to overrule:
  - The name TMP stays, since some 250 lines of the script use it: the clean-up is what
    changes, and a comment beside it says why.
  - No other script changes. docs/make-kit-doc.sh keeps its folder under a name no
    environment sets and stops if it cannot make it. Under template/, a js project's
    run-tests.sh removes only its own subfolders, and each screen's own two files, in the
    place TEST_OUT names, never that place.
  - Nothing is added to CLAUDE.md or AGENTS.md: the guard is in the script, where a copied
    piece carries it along.

  Scenario: A piece of the script run by itself removes nothing it did not make
    Given a folder with a file in it, and TMP set to that folder, as a cloud container sets it to /tmp
    When the lines of test-kit.sh that set its clean-up run without the line that makes the scratch folder, and end
    Then the folder and its file are still there
    And the same holds when the piece also keeps the line that notes which folder was made

  Scenario: A whole run still removes its own scratch folder
    When the first lines of test-kit.sh run as they stand, make their scratch folder, and end
    Then that folder is gone
    And a folder beside it that the run did not make is still there

  Scenario: A run that cannot make its scratch folder stops
    Given TMPDIR names a folder that does not exist
    When ./test-kit.sh starts
    Then it says that no scratch folder could be made and where it tried, and stops before its first scenario with an exit code that is not 0
    And it has written nothing outside that place

  Scenario: The design document says what the clean-up removes
    Then docs/design.md says, where it describes testing the kit, that the clean-up removes only the folder the run itself made, and why
    And the design document is rebuilt
