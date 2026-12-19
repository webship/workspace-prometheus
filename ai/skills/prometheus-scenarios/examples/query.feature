Feature: The query page
  Scenario: An expression in the table
    Given I am on the query page
    When I run the expression "webship_test_queue_depth{job=\"webship-exporter\"}"
    Then the query should return 2 series
    And the series "webship_test_queue_depth{queue=\"mail\"}" should show the value "7"
    And the series "webship_test_queue_depth{queue=\"reports\"}" should show a value below 5

  Scenario: The same expression as a graph over a time range
    Given I open the query page with the expression "webship_test_queue_depth{job=\"webship-exporter\"}"
    When I show the "Graph" view of the query
    Then the graph should draw 2 series
    When I set the graph range to "15m"
    Then the graph range should be "15m"
    When I show the series stacked
    Then the series should be shown stacked

  Scenario: No data
    Given I am on the query page
    When I run the expression "up == 2"
    Then the query should return no data
