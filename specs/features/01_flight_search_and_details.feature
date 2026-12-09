# language: en
Feature: Find a flight on the airport board

  @happy_path @FS00 @testLaunchOffersFlightSearch
  Scenario: Open the board
    Given I open the app with English as my preferred language
    When the board appears
    Then I can enter a flight, airport, city or airline

  @happy_path @FS01 @testSelectSecondOccurrenceAndReturn @testDatedOccurrencesAndOppositeDirectionsHaveTheirOwnIdentity
  Scenario: Inspect one occurrence of a recurring flight
    Given the same flight number is listed on two dates
    When I open the second row and return
    Then I see its own airline, route and scheduled time before returning to my results

  @happy_path @FS02 @testQueriesUseBoardSearchSemantics @testKeywordAndServiceRequestsReachThePublishedDataset @testValidInputReturnsTheMatchingRepositoryPage
  Scenario: Search by words or a service number
    Given the board accepts airport codes, cities, airlines and service numbers
    When I search for Barc, Madrid Iberia or IB 0398
    Then the board searches all word prefixes or the exact carrier and number as appropriate

  @happy_path @FS37 @testAccentedPrefixesShareTheWireQueryAndCachedPage
  Scenario: Find the same flight with either spelling of a city
    Given the airport publishes a Paris flight
    When I search for París and then Paris within three minutes
    Then both spellings return the same flights from one cached search

  @happy_path @FS38 @testSampleSearchHonoursBothServiceFilters
  Scenario: Select exactly the requested sample service
    Given two carriers or flight numbers can differ by one field
    When I search the sample board for a specific service
    Then only matching carrier and number pairs are returned and incomplete filters return no flights

  @happy_path @FS47 @testWordSearchKeepsShortCarrierPrefixes
  Scenario: Find only the requested airline in a city
    Given several carriers fly to Paris, including the carrier TO
    When I search for TO París
    Then the airport must match both prefixes, including the two-letter carrier

  @happy_path @FS48 @testLocalAirportPrefixesSearchBothRouteEnds
  Scenario: Search for flights through the board's own airport
    Given every arrival and departure passes through Tel Aviv (TLV)
    When I search for TLV or Tel Aviv, alone or with other words
    Then a local-only search can browse every arrival and departure
    And adding an airline or airport keeps every remaining prefix

  @happy_path @FS30 @testLiveSearchDisplaysReportedOperation
  Scenario: Find an operation reported by the public board
    Given the public board is online and contains a current operation
    When I search the shipping app for that service number
    Then I can open that particular occurrence and its origin, destination and local date and time match the published record

  @sad_path @FS04 @testRetryAfterUnavailableBoard @testRejectsHTTPFailureInvalidEnvelopeAndMalformedJSON
  Scenario: Recover from an unavailable board
    Given a search has failed
    When I retry the same search
    Then a new request can display its results
    And a failing HTTP status takes precedence over a valid board payload

  @sad_path @FS33 @testPassengerRetriesSearchAndLaterPage
  Scenario: Recover through the visible search and pagination controls
    Given the board initially fails and a later page also fails once
    When I retry the search and then retry loading more
    Then I see the original rows while retrying the page and the final count and list are correct

  @sad_path @FS39 @testPublisherSampleSkipsUnsearchableRows
  Scenario: Choose a navigable service from a mixed publisher page
    Given some published rows lack an exact searchable service, a route or a valid local time
    When the live check chooses a service from that page
    Then one independently usable record supplies the service and records with padded carrier or flight numbers cannot prevent navigation

  @sad_path @FS52 @testPublisherDistinguishesEmptyAndUnrecognizableBoards
  Scenario: Detect a change in the publisher's record format
    Given the public board reports flights but none have a usable route and schedule
    When all available pages have been checked
    Then live verification fails and only a genuinely empty board may be skipped

  @edge_case @FS53 @testPublishedOccurrenceDistinguishesRepeatedFlightNumbers
  Scenario: Identify a published occurrence of a recurring service
    Given several records share a service number on different dates or in opposite directions
    When I open the sampled occurrence
    Then its number, route and scheduled time identify its own row and detail

  @edge_case @FS03 @testBlankInputSkipsRepository @testEmptyAndBlankHaveDifferentStates
  Scenario: Ignore blank input
    Given the field contains only spaces or punctuation
    When I submit it
    Then I see the initial screen and the repository receives no query

  @edge_case @FS16 @testDepartureWithoutOptionalFields
  Scenario: Read a departure with partial information
    Given a departure from Tel Aviv has no terminal or status
    When I inspect it
    Then I see Tel Aviv as the origin and the reported airport as the destination without invented data

  @edge_case @FS19 @testSeparateServiceNumbersWithoutLosingZeros
  Scenario: Recognize service numbers without changing their meaning
    Given the carrier may have two or three characters and the flight may have a suffix
    When I enter U2 004A, BAW0398 or a city name
    Then only service numbers are split and their leading zeros and suffix are preserved

  @edge_case @FS34 @testUnmatchedQueryExplainsTheEmptyList
  Scenario: Understand a search with no matching flights
    Given the board is reachable
    When I enter a query with no matching operations
    Then the screen explains that no flights matched

  @edge_case @FS54 @testKeywordMatchesOnlyPassengerSearchFields @testCountsMatchesBeyondTheFirstCandidatePage
  Scenario: Count flights matching passenger search fields
    Given the publisher also indexes status reports and terminal information
    When I search by one or more prefixes
    Then every result matches all prefixes across its flight number, airline, city or airport
    And the count includes matches beyond the first candidate page

  @edge_case @FS55 @testUnavailableCappedSnapshotCanBeRetried @testCappedSearchUsesOneCompletePublicationDespiteIdenticalFileHashes @testAtomicPublicationPreservesExactServiceKeysAndEmptyBoards
  Scenario: Search one publication when the provider caps the candidate list
    Given the provider returns only part of the list and may import new rows at any time
    When I search for flights
    Then the matches come from one complete publication and a failed read can be retried

  @edge_case @FS58 @testDirectPrefixesUseTheSameSpellingForLookupAndMatching
  Scenario: Search with a mixed-case or accented prefix
    Given Madrid is listed as a destination
    When I request MAD, Mád or mad directly
    Then all spellings use the same publisher query and return the same flights

  @edge_case @FS59 @testRejectsInconsistentPublisherCountBeforeFiltering
  Scenario: Retry an inconsistent count
    Given a response contains more records than its declared total
    When I search by a word prefix
    Then the inconsistent response is rejected and I can retry with a valid board

  @edge_case @FS62 @testAirportWordSearchIncludesRowsMissedByThePublisherTokenizer
  Scenario: Search every passenger-visible word in a punctuated airport name
    Given the board includes JFK airports written as J.F.KENNEDY and another airport containing Kennedy
    When I search for Kennedy alone or with a carrier or city prefix
    Then every matching flight is included even if the publisher text index finds zero or only some of them

  @edge_case @FS66 @testUnsearchableDirectInputCannotOpenTheWholeBoard
  Scenario: Reject a direct search containing only separators
    Given the full board has already been opened for Tel Aviv
    When a client searches with prefixes containing only punctuation or whitespace
    Then the feed and repository reject the input without using the full-board result or contacting the publisher
    And a search containing an airport name with punctuation still succeeds
