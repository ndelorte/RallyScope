import SwiftUI

/// Shared alert for surfacing a persistence/export failure message
/// (hardening-sprint finding #7: `try?` around `modelContext.save()` and
/// file exports must never fail silently). One small reusable modifier
/// instead of duplicating the same `.alert` in every view that saves.
private struct PersistenceErrorAlert: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.alert(
            "No se pudo guardar",
            isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })
        ) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }
}

extension View {
    func persistenceErrorAlert(_ message: Binding<String?>) -> some View {
        modifier(PersistenceErrorAlert(message: message))
    }
}
