Feature: The metrics server answers, scrapes its targets and evaluates its rules
  As the owner of the metrics server
  I want the query page, the alerts, the targets and the HTTP API to work
  So that I know the server watches what it should

  # The server has no accounts: a scenario opens a page, or asks the HTTP API. It passes on a server built with
  # --install (the test setup of the step pack); for your own server, change the expressions, alerts and targets.

  Scenario: The server is ready and its configuration loaded
    Then the metrics server should be ready
    And the configuration of the metrics server should have loaded

  Scenario: An expression returns its series in the table
    Given I am on the query page
    When I run the expression "webship_test_queue_depth{job=\"webship-exporter\"}"
    Then the query should return 2 series
    And the series "webship_test_queue_depth{queue=\"mail\"}" should show the value "7"

  Scenario: The alerts show their states
    Given I am on the alerts page
    Then the alert "WebshipTestQueueTooLong" should be firing
    And the alert "WebshipTestQueueGrowing" should be pending
    And the alert "WebshipTestExporterDown" should be inactive

  Scenario: The targets that are up and the one that is down
    Given I am on the "Target health" status page
    Then the target "127.0.0.1:9101" of the pool "webship-exporter" should be up
    And the target "127.0.0.1:9102" of the pool "webship-missing" should be down

  Scenario: A check through the HTTP API
    Then the expression "webship_test_queue_depth{job=\"webship-exporter\", queue=\"mail\"}" should be above 5
    And the pool "webship-missing" should have 1 target down
