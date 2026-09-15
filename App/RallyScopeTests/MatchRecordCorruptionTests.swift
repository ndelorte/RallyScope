import XCTest
@testable import RallyScope
import RallyScopeCore

/// Hardening-sprint finding #6: `MatchRecord` silently substituted
/// fabricated data whenever a JSON blob failed to decode — `setup` fell
/// back to a brand-new `MatchSetup` with **freshly random UUIDs generated
/// on every single access** (since the fallback was a computed property,
/// not a cached value), `points` fell back to `[]`, `lifecycle` fell back
/// to `.draft`. Real corruption therefore looked exactly like an empty,
/// freshly-created draft match — indistinguishable from the real thing,
/// and even internally inconsistent (two reads of the same corrupted
/// `setup` produced two different fake opponents).
@MainActor
final class MatchRecordCorruptionTests: XCTestCase {
    private func makeHealthyMatch() -> MatchRecord {
        let setup = MatchSetup.singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
        return MatchRecord(setup: setup, lifecycle: .inProgress)
    }

    func test_corruptSetupIsDetected() {
        let match = makeHealthyMatch()
        match.setupJSON = "not valid json {".data(using: .utf8)!
        XCTAssertTrue(match.isCorrupted)
        XCTAssertTrue(match.corruptedFields.contains(.setup))
        XCTAssertFalse(match.corruptedFields.contains(.points))
        XCTAssertFalse(match.corruptedFields.contains(.lifecycle))
    }

    func test_corruptPointsIsDetected() {
        let match = makeHealthyMatch()
        match.appendPoint(PointRecord(winner: .a))
        match.pointsJSON = "definitely not json".data(using: .utf8)!
        XCTAssertTrue(match.isCorrupted)
        XCTAssertTrue(match.corruptedFields.contains(.points))
        XCTAssertFalse(match.corruptedFields.contains(.setup))
    }

    func test_corruptLifecycleIsDetected() {
        let match = makeHealthyMatch()
        match.lifecycleJSON = Data([0xFF, 0x00, 0x01])
        XCTAssertTrue(match.isCorrupted)
        XCTAssertTrue(match.corruptedFields.contains(.lifecycle))
    }

    func test_healthyMatchIsNeverFlaggedCorrupted() {
        let match = makeHealthyMatch()
        match.appendPoint(PointRecord(winner: .a))
        XCTAssertFalse(match.isCorrupted)
        XCTAssertTrue(match.corruptedFields.isEmpty)
    }

    /// The specific bug: the old fallback fabricated a *new* random
    /// MatchSetup on every access, so two reads disagreed with each
    /// other, not just with reality.
    func test_fallbackSetupIsDeterministicAcrossRepeatedAccess() {
        let match = makeHealthyMatch()
        match.setupJSON = "not valid json {".data(using: .utf8)!
        let first = match.setup
        let second = match.setup
        XCTAssertEqual(first, second, "reading a corrupted match's setup twice must yield the same placeholder, not two different fabricated matches")
    }

    /// Corruption must not silently discard the original bytes — nothing
    /// today reads them back, but the point is that the raw JSON isn't
    /// wiped just because it failed to decode.
    func test_corruptionDoesNotDiscardRawStoredBytes() {
        let match = makeHealthyMatch()
        let corruptBytes = "definitely not json".data(using: .utf8)!
        match.pointsJSON = corruptBytes
        XCTAssertEqual(match.pointsJSON, corruptBytes, "the raw stored bytes must remain readable even when they don't decode")
    }
}
