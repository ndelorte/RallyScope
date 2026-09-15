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

    private var setupJSON: Data
    private var pointsJSON: Data
    private var lifecycleJSON: Data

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

    private static var fallbackSetup: MatchSetup {
        .singles(playerA: UUID(), playerB: UUID(), format: .bestOf3, firstServer: .a)
    }
}

extension MatchRecord: Hashable {
    static func == (lhs: MatchRecord, rhs: MatchRecord) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
