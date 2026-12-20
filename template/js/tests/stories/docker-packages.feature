Feature: The tests find their tools wherever the packages are kept
  The Docker image keeps the npm packages in /opt/app/node_modules, outside the work tree,
  and points NODE_PATH there. require() looks in NODE_PATH but import() and a path to
  ./node_modules/.bin do not, so the tests find each tool the way require() does.

  Scenario: The screens load their picture comparer and the quiet-output fixtures find cucumber-js
    Given the test packages may be kept outside the work tree, as in the Docker image
    Then the screens can load their picture comparer
    And the quiet-output fixtures can run cucumber-js
