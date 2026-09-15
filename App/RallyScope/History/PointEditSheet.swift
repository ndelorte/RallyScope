import SwiftUI
import RallyScopeCore

struct PointEditSheet: View {
    let match: MatchRecord
    let index: Int
    let players: [PlayerEntity]

    @Environment(\.dismiss) private var dismiss
    @State private var winner: Side
    @State private var serveNumber: ServeNumber
    @State private var isDoubleFault: Bool
    @State private var outcome: PointOutcomeKind?
    @State private var byPlayer: PlayerRef?
    @State private var shot: ShotType?
    @State private var errorMessage: String?

    init(match: MatchRecord, index: Int, players: [PlayerEntity]) {
        self.match = match
        self.index = index
        self.players = players
        let point = match.points[index]
        _winner = State(initialValue: point.winner)
        _serveNumber = State(initialValue: point.serveNumber)
        _isDoubleFault = State(initialValue: point.isDoubleFault)
        _outcome = State(initialValue: point.detail?.outcome)
        _byPlayer = State(initialValue: point.detail?.byPlayer)
        _shot = State(initialValue: point.detail?.shot)
    }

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
                Section("Ganador del punto") {
                    Picker("Ganador", selection: $winner) {
                        Text(name(.a)).tag(Side.a)
                        Text(name(.b)).tag(Side.b)
                    }
                    .pickerStyle(.segmented)
                }
                Section("Saque") {
                    Picker("Número de saque", selection: $serveNumber) {
                        Text("1er saque").tag(ServeNumber.first)
                        Text("2do saque").tag(ServeNumber.second)
                    }
                    .pickerStyle(.segmented)
                    Toggle("Doble falta", isOn: $isDoubleFault)
                }
                Section("Clasificación") {
                    Picker("Resultado", selection: $outcome) {
                        Text("Sin clasificar").tag(PointOutcomeKind?.none)
                        Text("Ace").tag(PointOutcomeKind?.some(.ace))
                        Text("Winner").tag(PointOutcomeKind?.some(.winner))
                        Text("Error forzado").tag(PointOutcomeKind?.some(.forcedError))
                        Text("Error no forzado").tag(PointOutcomeKind?.some(.unforcedError))
                    }
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(Theme.danger).font(Typography.caption)
                    }
                }
            }
            .navigationTitle("Editar punto #\(index + 1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func name(_ side: Side) -> String {
        let team = match.setup.participants.team(for: side)
        return players.first(where: { $0.id == team.first })?.name ?? "Jugador"
    }

    private func save() {
        if isDoubleFault && serveNumber != .second {
            errorMessage = "Una doble falta solo puede pasar en el segundo saque."
            return
        }
        let detail: PointDetail?
        if let outcome {
            let kind: PointOutcomeKind = isDoubleFault ? .doubleFault : outcome
            detail = PointDetail(outcome: kind, producingSide: isDoubleFault ? winner.opponent : producingSide, byPlayer: byPlayer, shot: shot)
        } else if isDoubleFault {
            detail = PointDetail(outcome: .doubleFault, producingSide: winner.opponent)
        } else {
            detail = nil
        }
        let point = PointRecord(id: match.points[index].id, winner: winner, serveNumber: serveNumber, isDoubleFault: isDoubleFault, detail: detail)
        switch point.validate() {
        case .success:
            match.replacePoint(at: index, with: point)
            dismiss()
        case .failure(let error):
            errorMessage = "Combinación inválida: \(error)"
        }
    }
}
