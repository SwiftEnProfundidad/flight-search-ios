# language: en
Feature: Find a flight on the airport board

  @happy_path @FS00 @testLaunchOffersFlightSearch
  Scenario: Open the board
    Given I open the app with English as my preferred language
    When the board appears
    Then I can enter a flight, airport, city or airline

  @happy_path @FS01 @testSelectSecondOccurrenceAndReturn
  Scenario: Inspect one occurrence of a recurring flight
    Given the same flight number is listed on two dates
    When I open the second row and return
    Then I see its own airline, route and scheduled time before returning to my results

  @happy_path @FS02 @testQueriesUseBoardSearchSemantics
  Scenario: Search by words or a service number
    Given the board accepts airport codes, cities, airlines and service numbers
    When I search for Barc, Madrid Iberia or IB 0398
    Then the board searches all word prefixes or the exact carrier and number as appropriate

  @happy_path @FS30 @testLiveSearchDisplaysReportedOperation
  Scenario: Find an operation reported by the public board
    Given the public board is online and contains a current operation
    When I search the shipping app for that service number
    Then I can open a reported occurrence and read its route and scheduled time

  @sad_path @FS04 @testRetryAfterUnavailableBoard
  Scenario: Recover from an unavailable board
    Given a search has failed
    When I retry the same search
    Then a new request can display its results

  @edge_case @FS03 @testBlankInputSkipsRepository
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
