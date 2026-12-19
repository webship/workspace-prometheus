Feature: The alerts
  Scenario: The states of the alerts
    Given I am on the alerts page
    Then the alert "WebshipTestQueueTooLong" should be firing
    And the alert "WebshipTestQueueGrowing" should be pending
    And the alert "WebshipTestExporterDown" should be inactive
    And the rule group "webship-test-alerts" should count 2 firing alerts

  Scenario: Only the pending alerts
    Given I am on the alerts page
    When I filter the alerts by the state "pending"
    Then the alert "WebshipTestQueueGrowing" should be listed
    And the alert "WebshipTestQueueTooLong" should not be listed

  Scenario: An alert's details
    Given I am on the alerts page
    When I open the alert "WebshipTestQueueTooLong"
    Then the alert "WebshipTestQueueTooLong" should have the label "severity=\"warning\""
    And the alert "WebshipTestQueueTooLong" should have the summary "The mail queue holds"
