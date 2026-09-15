import SwiftUI
import SwiftData
import RallyScopeCore

struct PlayerEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var allPlayers: [PlayerEntity]

    let player: PlayerEntity?

    @State private var name: String = ""
    @State private var handedness: Handedness = .right
    @State private var isMe: Bool = false
    @State private var saveErrorMessage: String?

    private var isNew: Bool { player == nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nombre") {
                    TextField("Nombre y apellido", text: $name)
                        .textInputAutocapitalization(.words)
                }
                Section("Mano hábil") {
                    Picker("Mano hábil", selection: $handedness) {
                        Text("Derecha").tag(Handedness.right)
                        Text("Izquierda").tag(Handedness.left)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle("Soy yo", isOn: $isMe)
                } footer: {
                    Text("Marcá esta opción si vos sos este jugador.")
                }
            }
            .navigationTitle(isNew ? "Nuevo jugador" : "Editar jugador")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: populate)
            .persistenceErrorAlert($saveErrorMessage)
        }
    }

    private func populate() {
        guard let player else { return }
        name = player.name
        handedness = player.handedness
        isMe = player.isMe
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        if isMe {
            // Only one player can be flagged "isMe" at a time.
            for other in allPlayers where other.isMe && other.id != player?.id {
                other.isMe = false
            }
        }

        if let player {
            player.name = trimmed
            player.handedness = handedness
            player.isMe = isMe
        } else {
            let newPlayer = PlayerEntity(name: trimmed, handedness: handedness, isMe: isMe)
            modelContext.insert(newPlayer)
        }
        // Explicit save: SwiftData's autosave is tied to scene-phase
        // notifications and is not guaranteed to run before the process
        // is actually terminated. A failure here must not be silent —
        // the player would otherwise appear saved but vanish on relaunch.
        do {
            try modelContext.save()
            dismiss()
        } catch {
            saveErrorMessage = "No se pudo guardar el jugador: \(error.localizedDescription)"
        }
    }
}
