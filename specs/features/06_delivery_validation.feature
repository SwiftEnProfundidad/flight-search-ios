# language: en
Feature: Verify the submitted project

  @happy_path @tooling @FS45 @testSimulatorSelectionUsesCompatibleDestinations
  Scenario: Choose a destination that can run the app
    Given the available devices include an old iPhone, a renamed iPhone and an iPad with an iPhone display name
    When I validate the delivery
    Then validation chooses an eligible iPhone by its device type and prefers a booted one

  @sad_path @tooling @FS46 @testTraceabilityRejectsAnUndiscoveredScenario
  Scenario: Detect a test removed from an executable scheme
    Given an acceptance scenario references a test that exists in the source tree
    When neither Xcode scheme includes that test in its enabled inventory
    Then validation fails and names the missing test
