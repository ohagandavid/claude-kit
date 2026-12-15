Feature: Counting
  The placeholder app from the starter kit counts clicks and says how many, with the right
  plural, and greets whoever types their name. It shows how a story reads: a person, what
  they do, and what they see. Replace it with the first real story.

  Background:
    Given the test user opens the app

  Scenario: One click is counted in the singular
    When they click Count 1 time
    Then the page says "Counted 1 time."

  Scenario: Several clicks are counted in the plural
    When they click Count 3 times
    Then the page says "Counted 3 times."

  Scenario: The app greets the user by name
    When they type their name
    Then the page greets them by name
