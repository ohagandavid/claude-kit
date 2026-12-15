Feature: Screens and drawing check themselves
  So that Claude opens a picture only when something on it changed, every screen is
  compared with an approved baseline, and the canvas notices drawing mistakes in every
  story, not only on the screens. The baseline stories use a made-up picture, so they run
  without a browser.

  # Part 1: approved baselines for the screens

  Scenario: An unchanged screen passes without anyone looking at it
    Given the "home" screen has an approved baseline
    When the screens are photographed again with nothing changed
    Then the "home" screen matches its baseline
    And no diff picture is written for it

  Scenario: A changed screen is flagged with a small diff picture
    Given the "home" screen has an approved baseline
    When the home panel is drawn a little lighter
    Then the run fails, saying the "home" screen changed and by what share of its pixels
    And a diff picture cropped to the changed area is written to tests/out/diffs/home.png
    And the contact sheet shows the changed screens first

  Scenario: A new screen is reported once, then accepted as its baseline
    Given a screen with no baseline
    When the screens are photographed
    Then it is reported as new, to be looked at once
    And "--accept <name>" makes the current picture its baseline

  # Part 2: a canvas that notices slips, in every story

  Scenario: A dot drawn at NaN is caught without a picture
    Given Ada Okafor opens the app
    When the app draws a dot at NaN
    Then the story fails, naming the drawing call that got NaN

  Scenario: Text on the canvas that reads "undefined" is caught
    Given Ada Okafor opens the app
    When the app writes a label that is missing on the canvas
    Then the story fails, quoting the text drawn on the canvas

  Scenario: A circle with a negative size is caught before a browser throws
    Given Ada Okafor opens the app
    When the app draws a circle with a radius below zero
    Then the story fails, naming the drawing call with the negative radius
