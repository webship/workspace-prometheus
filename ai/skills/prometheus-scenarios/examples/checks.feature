Feature: The targets and the checks of a pipeline
  Scenario: The targets that are up and the one that is down
    Given I am on the "Target health" status page
    Then the target "127.0.0.1:9101" of the pool "webship-exporter" should be up
    And the target "127.0.0.1:9102" of the pool "webship-missing" should be down
    And the pool "webship-missing" should show "0 / 1 up"

  Scenario: Values compared with a number, through the HTTP API
    Then the metrics server should be ready
    And the expression "webship_test_queue_depth{job=\"webship-exporter\", queue=\"mail\"}" should be above 5
    And the expression "webship_test_temperature_celsius{job=\"webship-exporter\"}" should be below 30
    And the pool "webship-missing" should have 1 target down
    And the server should report the alert "WebshipTestQueueTooLong" as firing
