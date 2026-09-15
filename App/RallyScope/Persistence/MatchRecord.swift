import Foundation
import SwiftData
import RallyScopeCore

/// Whether the point-recording UI offers stat classification after each
/// point, or only "who won the point" (docs/product-spec.md §6).
enum RecordingMode: String, Codable {
    case scoreOnly
    case statistical
}

/// A persisted match. `setup`/`points`/`lifecycle` are stored as JSON blobs
/// of RallyScopeCore's own Codable value types rather than re-modeled as
/// SwiftData relationships — those types are already the single source of
/// truth for the domain, so this is a thin, low-risk persistence wrapper
/// (docs/architecture.md "Persistence").
@Model
final class MatchRecord {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var recordingModeRaw: String

    // Not `private`: corruption tests need to inject malformed bytes
    // directly, and this is an app-internal type anyway (never `public`).
    var setupJSON: Data
    var pointsJSON: Data
    var lifecycleJSON: Data

    /// Set by `MatchRecord+Actions` whenever a mutation's `modelContext.save()`
    /// fails, so any view displaying this match can surface it (hardening-
    /// sprint finding #7: persistence failures must never be silent).
    /// `@Transient` — never part of the persisted schema.
    @Transient var lastPersistenceError: String?

    init(id: UUID = UUID(), setup: MatchSetup, points: [PointRecord] = [], lifecycle: MatchLifecycleState = .draft, recordingMode: RecordingMode = .statistical) {
        self.id = id
        self.createdAt = Date()
        self.updatedAt = Date()
        self.recordingModeRaw = recordingMode.rawValue
        self.setupJSON = (try? JSONEncoder().encode(setup)) ?? Data()
        self.pointsJSON = (try? JSONEncoder().encode(points)) ?? Data()
        self.lifecycleJSON = (try? JSONEncoder().encode(lifecycle)) ?? Data()
    }

    var recordingMode: RecordingMode {
        get { RecordingMode(rawValue: recordingModeRaw) ?? .statistical }
        set { recordingModeRaw = newValue.rawValue }
    }

    /// Which stored field(s) currently fail to decode. Empty for a
    /// healthy record. The UI must check this (or `isCorrupted`) before
    /// trusting `setup`/`points`/`lifecycle` — those keep returning a
    /// placeholder so their types stay non-optional, but a placeholder is
    /// never the same thing as real data (hardening-sprint finding #6).
    enum CorruptedField: Hashable {
        case setup, points, lifecycle
    }

    var corruptedFields: Set<CorruptedField> {
        var result: Set<CorruptedField> = []
        if (try? JSONDecoder().decode(MatchSetup.self, from: setupJSON)) == nil { result.insert(.setup) }
        if (try? JSONDecoder().decode([PointRecord].self, from: pointsJSON)) == nil { result.insert(.points) }
        if (try? JSONDecoder().decode(MatchLifecycleState.self, from: lifecycleJSON)) == nil { result.insert(.lifecycle) }
        return result
    }

    var isCorrupted: Bool { !corruptedFields.isEmpty }

    var setup: MatchSetup {
        get { (try? JSONDecoder().decode(MatchSetup.self, from: setupJSON)) ?? MatchRecord.fallbackSetup }
        set {
            setupJSON = (try? JSONEncoder().encode(newValue)) ?? setupJSON
            updatedAt = Date()
        }
    }

    var points: [PointRecord] {
        get { (try? JSONDecoder().decode([PointRecord].self, from: pointsJSON)) ?? [] }
        set {
            pointsJSON = (try? JSONEncoder().encode(newValue)) ?? pointsJSON
            updatedAt = Date()
        }
    }

    var lifecycle: MatchLifecycleState {
        get { (try? JSONDecoder().decode(MatchLifecycleState.self, from: lifecycleJSON)) ?? .draft }
        set {
            lifecycleJSON = (try? JSONEncoder().encode(newValue)) ?? lifecycleJSON
            updatedAt = Date()
        }
    }

    var state: MatchState {
        ScoringEngine.matchState(setup: setup, points: points)
    }

    var statistics: MatchStatistics {
        StatsEngine.compute(setup: setup, points: points)
    }

    /// A fixed, obviously-artificial placeholder — never a freshly random
    /// one — so a corrupted record reads the same "fake match" every
    /// time instead of a *different* fabricated one on each access. This
    /// is only ever consulted after `isCorrupted` should already have
    /// stopped the UI from treating the record as real data.
    private static let placeholderPlayerID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    private static var fallbackSetup: MatchSetup {
        .singles(playerA: placeholderPlayerID, playerB: placeholderPlayerID, format: .bestOf3, firstServer: .a)
    }
}

extension MatchRecord: Hashable {
    static func == (lhs: MatchRecord, rhs: MatchRecord) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
