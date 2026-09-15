import Foundation
import SwiftData
import RallyScopeCore

/// App-level mutations that keep `points` and `lifecycle` consistent.
/// RallyScopeCore itself only knows how to *derive* state from a point log
/// (docs/architecture.md) — deciding when a match has just become complete,
/// or blocking further points after retirement, is app-layer policy.
extension MatchRecord {
    /// SwiftData's autosave is timing-dependent (tied to scene-phase
    /// notifications) and is not guaranteed to run before the process is
    /// actually terminated — verified the hard way: a UI test that killed
    /// and relaunched the app found data missing until every mutation here
    /// called this explicitly. Every point recorded during a live match
    /// must survive the app being killed, so we never rely on autosave.
    @discardableResult
    private func persist() -> Bool {
        // `try modelContext?.save()` alone would short-circuit to `nil`
        // when `modelContext` is nil — silently skipping the save *without
        // throwing*, so the `catch` below would never run and this would
        // wrongly report success. A record with no context (not yet
        // inserted, or its context reference cleared) must be treated as a
        // real persistence failure, not a no-op success.
        guard let modelContext else {
            lastPersistenceError = "No se pudo guardar el partido: no hay un contexto de datos activo."
            return false
        }
        do {
            try modelContext.save()
            lastPersistenceError = nil
            return true
        } catch {
            // Never swallow this: the in-memory mutation already applied
            // (undo, the new point, the lifecycle change, ...), but it may
            // not survive the app being killed until a save succeeds. The
            // view layer surfaces `lastPersistenceError` to the user.
            lastPersistenceError = "No se pudo guardar el partido: \(error.localizedDescription)"
            return false
        }
    }

    @discardableResult
    func appendPoint(_ point: PointRecord) -> Bool {
        guard lifecycle.acceptsNewPoints else { return false }
        guard ScoringEngine.canRecordPoint(setup: setup, existingPoints: points) else { return false }
        var updated = points
        updated.append(point)
        points = updated
        if ScoringEngine.matchState(setup: setup, points: updated).isMatchComplete {
            lifecycle = .completed
        }
        persist()
        return true
    }

    /// `.completed` stays undoable — the match-winning point is exactly
    /// the moment an accidental courtside tap is costliest, and the point
    /// right after it. `.retired`/`.walkover` stay protected: reopening a
    /// retirement or an unplayed walkover is a distinct, deliberate
    /// operation this sprint doesn't add.
    var canUndo: Bool {
        guard !points.isEmpty else { return false }
        switch lifecycle {
        case .draft, .inProgress, .paused, .completed: return true
        case .retired, .walkover: return false
        }
    }

    func undoLastPoint() {
        guard canUndo else { return }
        var updated = points
        updated.removeLast()
        points = updated
        if lifecycle == .completed, !ScoringEngine.matchState(setup: setup, points: updated).isMatchComplete,
           let next = try? MatchLifecycle.transition(from: lifecycle, to: .inProgress) {
            lifecycle = next
        }
        persist()
    }

    func replacePoint(at index: Int, with newPoint: PointRecord) {
        guard points.indices.contains(index) else { return }
        var updated = points
        updated[index] = newPoint
        points = updated
        // Editing an old point can change whether the match is now complete
        // (or, symmetrically, no longer complete) — recompute from scratch.
        let recomputed = ScoringEngine.matchState(setup: setup, points: updated)
        if recomputed.isMatchComplete, let next = try? MatchLifecycle.transition(from: lifecycle, to: .completed) {
            lifecycle = next
        } else if !recomputed.isMatchComplete, let next = try? MatchLifecycle.transition(from: lifecycle, to: .inProgress) {
            lifecycle = next
        }
        persist()
    }

    func pause() {
        guard let next = try? MatchLifecycle.transition(from: lifecycle, to: .paused) else { return }
        lifecycle = next
        persist()
    }

    func resume() {
        guard let next = try? MatchLifecycle.transition(from: lifecycle, to: .inProgress) else { return }
        lifecycle = next
        persist()
    }

    func retire(side: Side) {
        guard let next = try? MatchLifecycle.transition(from: lifecycle, to: .retired(side: side, atPointIndex: points.count)) else { return }
        lifecycle = next
        persist()
    }

    func declareWalkover(winner: Side) {
        guard let next = try? MatchLifecycle.transition(from: lifecycle, to: .walkover(winner: winner)) else { return }
        lifecycle = next
        persist()
    }

    func addServerCorrection(atSlotIndex: Int, server: PlayerRef) {
        var updatedSetup = setup
        updatedSetup.serverAnchors.append(ServerAnchor(atSlotIndex: atSlotIndex, server: server))
        setup = updatedSetup
        persist()
    }
}
