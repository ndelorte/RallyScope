import SwiftUI
import SwiftData
import RallyScopeCore

/// Presented after "X gana el punto" in statistical mode. Every option here
/// is skippable — "Sin clasificar" records the point immediately with no
/// detail (docs/product-spec.md §8).
struct PointClassificationSheet: View {
    let winner: Side
    let serverSide: Side?
    let serveNumber: ServeNumber
    let match: MatchRecord
    let participants: MatchParticipants
    let onFinished: () -> Void

    @Query private var playerEntities: [PlayerEntity]
    @Environment(\.dismiss) private var dismiss

    @State private var outcome: PointOutcomeKind?
    @State private var byPlayer: PlayerRef?
    @State private var shot: ShotType?

    private var producingSide: Side {
        guard let outcome else { return winner }
        switch outcome {
        case .ace, .winner: return winner
        case .forcedError, .unforcedError, .doubleFault: return winner.opponent
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("¿Cómo terminó el punto?") {
                    outcomeButton(.ace, title: "Ace", enabled: winner == serverSide)
                    outcomeButton(.winner, title: "Winner", enabled: true)
                    outcomeButton(.forcedError, title: "Error forzado", enabled: true)
                    outcomeButton(.unforcedError, title: "Error no forzado", enabled: true)
                }

                if outcome != nil, participants.kind == .doubles {
                    Section("¿Quién?") {
                        Picker("Jugador", selection: $byPlayer) {
                            Text("Sin especificar").tag(PlayerRef?.none)
                            ForEach(playersOnSide(producingSide), id: \.ref) { entry in
                                Text(entry.name).tag(PlayerRef?.some(entry.ref))
                            }
                        }
                    }
                }

                if outcome != nil {
                    Section("Golpe (opcional)") {
                        Picker("Golpe", selection: $shot) {
                            Text("Sin especificar").tag(ShotType?.none)
                            ForEach(ShotType.allCases, id: \.self) { type in
                                Text(shotLabel(type)).tag(ShotType?.some(type))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Detalle del punto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Sin clasificar") { finish(withDetail: false) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { finish(withDetail: true) }
                        .fontWeight(.semibold)
                        .disabled(outcome == nil)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.background)
    }

    private func outcomeButton(_ kind: PointOutcomeKind, title: String, enabled: Bool) -> some View {
        Button {
            outcome = kind
            byPlayer = nil
        } label: {
            HStack {
                Text(title)
                Spacer()
                if outcome == kind {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                }
            }
        }
        .disabled(!enabled)
        .foregroundStyle(enabled ? Theme.textPrimary : Theme.textSecondary)
    }

    private func finish(withDetail: Bool) {
        var detail: PointDetail?
        if withDetail, let outcome {
            detail = PointDetail(outcome: outcome, producingSide: producingSide, byPlayer: byPlayer, shot: shot)
        }
        let point = PointRecord(winner: winner, serveNumber: serveNumber, detail: detail)
        match.appendPoint(point)
        onFinished()
    }

    private func playersOnSide(_ side: Side) -> [(ref: PlayerRef, name: String)] {
        let team = participants.team(for: side)
        var result: [(PlayerRef, String)] = []
        if let name = playerEntities.first(where: { $0.id == team.first })?.name {
            result.append((PlayerRef(side: side, slot: .first), name))
        }
        if let secondID = team.second, let name = playerEntities.first(where: { $0.id == secondID })?.name {
            result.append((PlayerRef(side: side, slot: .second), name))
        }
        return result
    }

    private func shotLabel(_ type: ShotType) -> String {
        switch type {
        case .forehand: return "Drive"
        case .backhand: return "Revés"
        case .reverseForehand: return "Drive invertido"
        case .volley: return "Volea"
        case .smash: return "Smash"
        case .serve: return "Saque"
        case .returnOfServe: return "Devolución"
        case .other: return "Otro"
        }
    }
}
