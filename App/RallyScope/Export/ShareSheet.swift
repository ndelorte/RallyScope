import SwiftUI
import UIKit

/// Thin wrapper around the native iOS share sheet (docs/product-spec.md
/// §14) — no direct integration with any specific app (e.g. WhatsApp);
/// the system decides which share targets are available.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
