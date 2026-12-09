# language: en
Feature: Change a search in progress

  @happy_path @FS29 @testDebounceSendsOnlySettledInput
  Scenario: Wait for typing to settle
    Given I am editing the search field
    When less than 300 milliseconds elapse between edits
    Then only the final input is sent once it settles and the check finishes even if an extra query reaches the repository

  @happy_path @FS31 @testCancellingSearchStopsURLSession
  Scenario: Release a live HTTP request when the passenger changes searches
    Given URLSession has started a flight board request
    When its caller cancels during the transfer
    Then the transport is stopped and the caller receives cancellation within the test deadline

  @sad_path @FS05 @testSupersededResponsesCannotPublish
  Scenario: Ignore an obsolete success or failure
    Given a search is running
    When I enter another query before the original request completes
    Then the original task is cancelled immediately and neither its rows nor its error appear

  @sad_path @FS26 @testCancellationWinsOverTransportError @testPublicFeedReportsCancellationAfterALateTransportFailure
  Scenario: Discard errors reported after cancellation
    Given a transport will fail after its caller cancels
    When the response eventually arrives
    Then the caller receives cancellation and the next search retries the network
    And a direct flight feed caller receives the same cancellation when opening or refreshing a publication

  @sad_path @FS40 @testCancellingCurrentSearchAllowsRetry
  Scenario: Cancel the active search
    Given a passenger search is in progress
    When its caller cancels and the flight board finishes responding
    Then the search leaves its loading state and the same query can be retried

  @edge_case @FS06 @testReturningToSameTextDoesNotReviveFirstRequest
  Scenario: Type the original query again
    Given I search for Madrid, Rome and Madrid before the first Madrid response arrives
    When the last Madrid response completes before the first
    Then only the latest Madrid results are visible

  @edge_case @FS07 @testClearingInvalidatesOutstandingWork
  Scenario: Clear a pending search
    Given a search is in flight
    When I clear the field
    Then I see the initial board and late results stay hidden

  @edge_case @FS17 @testCancelledSuccessNeverWarmsTheCache
  Scenario: Cancel either page before a late success
    Given a first page or a continuation is loading
    When its caller cancels before the transport returns flights
    Then a later reader fetches that page again

  @edge_case @FS36 @testReleasingSearchBoardCancelsOutstandingWork
  Scenario: Release a board while it is waiting for a flight
    Given a search is pending when its screen owner is released
    When the screen's search model leaves memory
    Then the outstanding request is cancelled and its owner can be released without retaining the search
