# language: en
Feature: Verify the submitted project

  @happy_path @tooling @FS45 @testSimulatorSelectionUsesCompatibleDestinations
  Scenario: Choose a destination that can run the app
    Given an older iPhone is booted and a compatible iPhone is shut down
    When I validate the delivery
    Then validation chooses a compatible iPhone and prefers a booted one among eligible destinations

  @sad_path @tooling @FS46 @testTraceabilityRejectsAnUndiscoveredScenario
  Scenario: Detect a test removed from an executable scheme
    Given an acceptance scenario references a test that exists in the source tree
    When neither Xcode scheme includes that test in its enabled inventory
    Then validation fails and names the missing test
