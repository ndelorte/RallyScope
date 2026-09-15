import SwiftUI
import SwiftData
import RallyScopeCore

/// Lets the user fix the tracked server when it doesn't match reality,
/// without rewriting point history (docs/product-spec.md §5,
/// docs/architecture.md "Server correction").
struct ServerCorrectionSheet: View {
    let match: MatchRecord
    @Query private var playerEntities: [PlayerEntity]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Elegí quién está sacando realmente a partir del juego actual. Los puntos ya registrados no cambian.")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Section("Servidor actual") {
                    ForEach(match.setup.servingOrder, id: \.self) { ref in
                        Button {
                            match.addServerCorrection(atSlotIndex: match.state.currentGameSlotIndex, server: ref)
                            dismiss()
                        } label: {
                            HStack {
                                Text(name(for: ref))
                                Spacer()
                                if match.state.nextServer == ref {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Theme.accent)
                                        .accessibilityIdentifier("currentServerCheckmark")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Corregir servidor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        // Without an explicit opaque background, a .medium sheet's
        // translucent material lets the vivid team-colored point buttons
        // on LiveScoringView bleed through behind it.
        .presentationBackground(Theme.background)
    }

    private func name(for ref: PlayerRef) -> String {
        guard let id = match.setup.participants.playerID(for: ref) else { return "Jugador" }
        return playerEntities.first(where: { $0.id == id })?.name ?? "Jugador"
    }
}
