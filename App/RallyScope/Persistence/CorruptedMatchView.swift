import SwiftUI
import SwiftData

/// Shown instead of the normal live-scoring/summary screens when a
/// `MatchRecord`'s stored data can't be decoded (hardening-sprint finding
/// #6). The point is that corruption is *visible* and the record isn't
/// silently swapped for a fabricated empty match — the raw bytes are
/// still there (untouched), we just can't interpret them, and this
/// screen says so plainly instead of pretending everything is fine.
struct CorruptedMatchView: View {
    let match: MatchRecord

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingDeleteConfirm = false
    @State private var deleteErrorMessage: String?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40))
                .foregroundStyle(Theme.danger)
            Text("No se puede leer este partido")
                .font(Typography.title)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text("Los datos guardados de este partido están dañados y no se pudieron interpretar. No se inventó ningún resultado — los datos originales siguen guardados tal cual, solo que no se pueden mostrar.")
                .font(Typography.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 6) {
                Text("Detalle técnico").font(Typography.caption).foregroundStyle(Theme.textSecondary)
                ForEach(Array(match.corruptedFields), id: \.self) { field in
                    Text("• \(label(for: field))")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Text("ID: \(match.id.uuidString)")
                    .font(Typography.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius))
            .padding(.horizontal)

            Button(role: .destructive) {
                isShowingDeleteConfirm = true
            } label: {
                Text("Eliminar este partido")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .padding(.horizontal)
            .padding(.top, 8)

            Spacer()
        }
        .padding(.top, 40)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Partido dañado")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("¿Eliminar este partido dañado?", isPresented: $isShowingDeleteConfirm, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                modelContext.delete(match)
                do {
                    try modelContext.save()
                    dismiss()
                } catch {
                    // See PlayersListView.delete(at:) for why this rollback
                    // matters: a @Query-backed list already reflects an
                    // unsaved delete.
                    modelContext.rollback()
                    deleteErrorMessage = "No se pudo eliminar el partido: \(error.localizedDescription)"
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .persistenceErrorAlert($deleteErrorMessage)
    }

    private func label(for field: MatchRecord.CorruptedField) -> String {
        switch field {
        case .setup: return "Configuración del partido ilegible"
        case .points: return "Historial de puntos ilegible"
        case .lifecycle: return "Estado del partido ilegible"
        }
    }
}
