Feature: Screens photographed in Firefox and in Chromium
  ./docker-test.sh photographs every screen in Firefox and then in Chromium (Playwright's
  Chromium headless shell joins Firefox in the test image). Firefox's pictures stay in
  tests/out/ and Chromium's go to tests/out/chromium/, each compared with its own baselines
  in ../__project__-baselines/firefox/ and chromium/. SCREEN_BROWSER=firefox photographs in one
  browser only, for a quick look. A Chrome that is not Playwright's own (CHROMIUM_PATH, or
  /usr/bin/chromium on a machine without Playwright's) draws a little differently, so it keeps
  its baselines apart, as chromium-host. These stories use made-up pictures, without a browser.

  Scenario: Chromium's screens are kept apart from Firefox's
    Given the "home" screen has an approved baseline in Firefox and in Chromium
    When Chromium draws the home panel a little lighter
    Then the run says the "home" screen changed from its chromium baseline
    And the diff picture is written to tests/out/chromium/diffs/home.png
    And Firefox's picture of the home screen still matches its own baseline

  Scenario: Accepting a screen accepts it in every browser the last run used
    Given the last run photographed a new "home" screen in Firefox and in Chromium
    When "--accept home" is run
    Then the "home" screen has a Firefox baseline and a Chromium baseline

  Scenario: A Chrome that is not Playwright's own keeps its own baselines
    Given the screens are photographed with CHROMIUM_PATH pointing at an installed Chrome
    Then their baselines are kept as chromium-host, apart from the Docker image's Chromium
