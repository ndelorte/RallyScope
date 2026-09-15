import Foundation

/// Central registry of all manual test suites. See `TestSupport.swift` for
/// why this harness exists instead of `swift test` on this machine.
let allTestSuites: [(String, [(String, () -> Void)])] = [
    ("GameAndSetScoring", gameAndSetScoringTests),
    ("MatchAndService", matchAndServiceTests),
    ("PressureAndStats", pressureAndStatsTests),
    ("UndoEditRebuild", undoEditRebuildTests),
    ("FunctionalScenarios", functionalScenarioTests),
    ("CodableRoundTrip", codableRoundTripTests),
]
