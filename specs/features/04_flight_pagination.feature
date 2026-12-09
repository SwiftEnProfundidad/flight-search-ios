# language: en
Feature: Browse the rest of a board

  @happy_path @FS11 @testDoubleTapLoadsOneContinuation @testExhaustedPageSkipsPaginationPort
  Scenario: Browse further matches once
    Given more raw rows remain
    When I request more twice before it completes
    Then one continuation is issued and the control disappears after the last row

  @happy_path @FS15 @testCachedPagesShareFirstDeadline
  Scenario: Revisit a board already paged through
    Given I loaded two pages for a query
    When I leave and return within three minutes
    Then both pages can be read from memory until the first page's deadline

  @sad_path @FS12 @testFailedContinuationPreservesRowsAndRetries
  Scenario: Retry a later page
    Given the first rows are visible
    When loading more fails and I try again
    Then the existing rows remain and the retry requests the same offset

  @sad_path @FS41 @testCancellingCurrentContinuationAllowsRetry
  Scenario: Cancel loading more flights
    Given I am viewing flights and the next page is loading
    When its caller cancels the request
    Then the same rows and load-more control are available and I can retry the same page

  @edge_case @FS13 @testChangingCityInvalidatesContinuation
  Scenario: Switch cities while loading more
    Given a continuation is running for one city
    When I search another city and the continuation returns late
    Then the old page never joins the new city's rows

  @edge_case @FS14 @testExpiredContinuationRestartsAtZero @testRenewedWindowReplacesThePreviouslyVisibleFlights @testExpiryDuringContinuationDiscardsItsRows
  Scenario: Reach a deadline while browsing
    Given the first page's deadline has passed
    When I ask for the next page, a refresh fails, and I retry
    Then both attempts start at the beginning and the fresh rows replace the old rows

  @edge_case @FS20 @testOldCursorUsesRenewedBoard
  Scenario: Use an old window after a separate reader renewed it
    Given my page belongs to an expired board that another reader has already refreshed
    When I ask to continue my old board
    Then I receive the current first page as a replacement

  @edge_case @FS21 @testNewestSuccessfulContinuationOwnsTheCache
  Scenario: Load the same next page concurrently
    Given two readers request the same uncached continuation
    When the older call succeeds last
    Then future readers get the later successful page

  @edge_case @FS22 @testMergeSortsUniqueOperationsAndCountsRawRows @testReadsUsableOperationsAndCountsAllRawRows
  Scenario: Read overlapping or incomplete remote pages
    Given the board returns duplicate operations, unordered rows or unreadable records
    When I browse the pages
    Then valid operations appear once in chronological order and continuation advances by raw records until exhausted

  @edge_case @FS42 @testShrinkingBoardReplacesIncompatiblePages
  Scenario: Browse a board that shrank between pages
    Given the board has reported 50 of 51 records
    When the continuation reports only 49 records in total
    Then the list restarts at the beginning and the count and rows come from the refreshed board

  @edge_case @FS50 @testRemovingAnEarlierFlightReplacesShiftedPages
  Scenario: Remove a flight before the next page begins
    Given I have browsed part of a board and an earlier flight is withdrawn
    When the next response reports fewer flights than the last observed total
    Then the board reloads from the beginning even if the offset and returned rows still fit
    And only flights from the refreshed board remain visible

  @edge_case @FS56 @testContinuationRechecksEarlierFlightsWhenTheTotalIsStableOrGrows
  Scenario: Replace an earlier flight while more flights arrive
    Given I have loaded the first page of a board
    When an earlier flight disappears and new flights keep the total stable or increase it
    Then loading more refreshes the list and I can browse every flight on the updated board

  @edge_case @FS57 @testConflictingContinuationsInvalidatePreviouslyIssuedCursors
  Scenario: Two readers receive different flights for the same page
    Given one reader has already received a cursor for a later page
    When the newer request shows that the preceding page changed
    Then both readers resume from the refreshed first page

  @edge_case @FS60 @testKeywordPagesReuseOneFilteredEditionUntilExpiry
  Scenario: Browse a filtered board from memory
    Given a keyword search has fetched all the candidates for this edition
    When I load several more pages within three minutes
    Then each page reuses the filtered flights and the next search after expiry reads a fresh board

  @edge_case @FS61 @testRefreshedStatusAndTerminalReplacePreviouslyVisibleDetails @testDeepContinuationComparesEveryPreviouslyAcceptedPageInOrder
  Scenario: An earlier flight receives a new status or terminal
    Given I have seen a flight on the first page
    When loading more reads a new status or terminal for that same operation
    Then the refreshed list and its flight details contain the newly reported value

  @edge_case @FS63 @testPublicFeedContinuesItsLatestSuccessfulOpen @testLateOpenCannotOverwriteNewerPublication
  Scenario: Continue the edition opened by the feed
    Given I have already browsed this search and the publisher changes its flights
    When I open it again and request a later offset
    Then the next page comes from the latest successful open even if overlapping requests finish out of order
    And an unsuccessful open preserves the last usable edition

  @edge_case @FS64 @testStableBoardTransfersEachFlightOnlyOnce @testLiveContinuationChecksEarlierDetailsWithAFingerprint
  Scenario: Browse every page of a live board
    Given the board has more flights than fit on one page
    When I browse the stable board to its end or the publisher changes an earlier flight
    Then paging a stable publication transfers each flight only once
    And a changed earlier flight is refreshed before later rows join the list

  @edge_case @FS65 @testTailGrowthPreservesTheVisibleRowsAndUpdatesEarlierCounts
  Scenario: The board grows after the visible pages
    Given the first two pages have already been read
    When the publication adds a flight after the visible range
    Then the next page appends without losing my place and revisited pages show the current total
