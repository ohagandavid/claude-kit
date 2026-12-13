Feature: Counting
  The placeholder app from the starter kit counts clicks and says how many, with the right
  plural. It shows how a story reads: a person, what they do, and what they see.
  Replace it with the first real story.

  Background:
    Given Ada Okafor opens the app

  Scenario: One click is counted in the singular
    When she clicks Count 1 time
    Then the count is 1
    And the page says "Counted 1 time."

  Scenario: Several clicks are counted in the plural
    When she clicks Count 3 times
    Then the page says "Counted 3 times."
