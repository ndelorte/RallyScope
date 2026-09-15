import SwiftUI
import SwiftData
import RallyScopeCore

struct PlayersListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PlayerEntity.name) private var players: [PlayerEntity]

    @State private var editingPlayer: PlayerEntity?
    @State private var isPresentingNewPlayer = false
    @State private var deleteErrorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                if players.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(players) { player in
                            Button {
                                editingPlayer = player
                            } label: {
                                PlayerRow(player: player)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Theme.surface)
                        }
                        .onDelete(perform: delete)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Jugadores")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isPresentingNewPlayer = true
                    } label: {
                        Label("Agregar jugador", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewPlayer) {
                PlayerEditView(player: nil)
            }
            .sheet(item: $editingPlayer) { player in
                PlayerEditView(player: player)
            }
            .persistenceErrorAlert($deleteErrorMessage)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 44))
                .foregroundStyle(Theme.textSecondary)
            Text("Todavía no hay jugadores")
                .font(Typography.headline)
                .foregroundStyle(Theme.textPrimary)
            Text("Agregá jugadores para poder armar partidos rápido.")
                .font(Typography.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                isPresentingNewPlayer = true
            } label: {
                Text("Agregar el primer jugador")
                    .font(Typography.headline)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .padding(.top, 8)
        }
        .padding(32)
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(players[index])
        }
        do {
            try modelContext.save()
        } catch {
            // Undo the pending delete: a @Query-backed list already reflects
            // an unsaved delete immediately, so without this the row would
            // vanish from the UI in this same session despite the record
            // still being physically present in the store.
            modelContext.rollback()
            deleteErrorMessage = "No se pudo eliminar el jugador: \(error.localizedDescription)"
        }
    }
}

private struct PlayerRow: View {
    let player: PlayerEntity

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.surfaceElevated)
                    .frame(width: 44, height: 44)
                Text(initials)
                    .font(Typography.headline)
                    .foregroundStyle(Theme.textPrimary)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(player.name)
                        .font(Typography.headline)
                        .foregroundStyle(Theme.textPrimary)
                    if player.isMe {
                        Text("YO")
                            .font(Typography.label)
                            .foregroundStyle(Theme.background)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accent, in: Capsule())
                    }
                }
                Text(player.handedness == .right ? "Diestro" : "Zurdo")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var initials: String {
        let parts = player.name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }
}
