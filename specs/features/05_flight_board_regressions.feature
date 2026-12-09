# language: en
Feature: Read the board in the passenger's language

  @happy_path @FS24 @testStatusUsesPassengerLanguage
  Scenario: Read an airport status
    Given the board supplies a known status in English, including NOT FINAL, FINAL or EARLY
    When I view an English or Spanish detail
    Then the status appears in the selected language and an unknown report keeps its original wording

  @happy_path @FS25 @testPreferredSupportedLanguageWins @testStatusAndScreenUseTheSamePreferredLanguage
  Scenario: Use the preferred supported language
    Given my device has an ordered list of language preferences
    When I open the board
    Then the first supported English or Spanish choice is used with English as the fallback

  @edge_case @FS23 @testCalendarRejectsImpossibleBoardDates @testWallClockFormattingPreservesAirportTime
  Scenario: Keep valid airport dates
    Given the board includes a leap day or an impossible calendar date
    When the records are read
    Then only real calendar dates are shown and the displayed time stays local to the board

  @edge_case @FS27 @testLongAirlineAtAccessibilitySize
  Scenario: Read a long airline name
    Given I use the largest accessibility text size
    When I open a flight with a long airline name
    Then the entire airline name is visible on screen, VoiceOver reads the same name and I can scroll through the details
    And the flight details meet the simulator's text contrast accessibility check

  @edge_case @FS28 @testMalformedClocksAreDiscarded
  Scenario: Reject malformed airport times
    Given the board supplies truncated, out-of-range or malformed timestamps
    When I request matching flights
    Then only correctly formed local flight times appear

  @edge_case @FS32 @testNumericAndUnexpectedOptionalTerminalsKeepTheFlight
  Scenario: Read a terminal supplied as a number, a label or an unfamiliar optional value
    Given the airport sometimes sends a numeric terminal and sometimes a text label
    When I inspect a flight with either form or an unreadable optional terminal
    Then a number or label is displayed as reported and the flight remains visible even without a usable terminal

  @edge_case @FS51 @testUnreadableOptionalStatusKeepsTheFlight
  Scenario: Read a flight whose optional status is unusable
    Given an operation has a valid service, route and scheduled time
    When its status is missing or published in an unexpected format
    Then the flight remains available without a status
