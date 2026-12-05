# language: en
Feature: Reuse recent board results

  @happy_path @FS08 @testCacheBoundaryMeasuredFromLoad
  Scenario: Reuse the result until its three-minute deadline
    Given a search was saved three minutes ago or less
    When I repeat it at 179, 180 and 181 seconds relative to the original load
    Then the first repeat uses memory, the second refreshes and the third uses the refreshed result

  @happy_path @FS09 @testEmptyResultsAreCachedIndependently
  Scenario: Remember an empty search by query
    Given one city returned no flights and another returned flights
    When I repeat both searches
    Then each receives its own saved result without a network call

  @happy_path @FS43 @testBoardTransportBypassesHTTPCaching
  Scenario: Keep the repository in charge of reusing flight searches
    Given the airport can mark HTTP responses as cacheable
    When the shipping flight board opens its transport
    Then requests bypass the HTTP cache and the session retains no URL cache

  @happy_path @FS49 @testReorderedAndRepeatedPrefixesReuseCachedPages
  Scenario: Revisit an equivalent search while offline
    Given I have browsed Madrid Iberia and its next page
    When I search for Iberia Madrid or repeat a prefix within three minutes, including the board's own airport
    Then both pages remain available from memory through either spelling

  @sad_path @FS10 @testFailedRefreshRemainsRetryable
  Scenario: Retry an expired query after a failure
    Given the entry has expired
    When the refresh fails and I request the query again
    Then the new attempt contacts the board and can replace the expired results

  @edge_case @FS18 @testOlderFirstPageCannotOverwriteNewerSuccess
  Scenario: Protect a renewed first page
    Given two readers are refreshing the same query
    When the earlier call finishes after the later successful response
    Then the cache retains the later reader's result

  @edge_case @FS35 @testObsoleteResponseCannotRestartAnExpiredWindow
  Scenario: Finish an obsolete request after the newer snapshot has itself expired
    Given a later reader has renewed my query while my own request is still in flight
    When that newer snapshot expires before my older response arrives
    Then the board obtains fresh results and my old response cannot start a new three-minute window

  @edge_case @FS44 @testReadingAnotherKeyReleasesExpiredSnapshots
  Scenario: Release expired flight data while browsing other queries
    Given several saved query snapshots share a deadline and another is still fresh
    When a passenger reads a different query at that deadline
    Then expired payloads are released together and the fresh snapshot remains available
