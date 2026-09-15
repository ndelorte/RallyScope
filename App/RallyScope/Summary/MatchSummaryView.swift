import SwiftUI
import RallyScopeCore

/// Broadcast-stats-inspired final summary (docs/product-spec.md §12). High
/// visual priority: two symmetric numeric columns around a central metric
/// label, clean enough to be worth sharing.
struct MatchSummaryView: View {
    let match: MatchRecord
    let players: [PlayerEntity]

    @State private var isSharePresented = false
    @State private var shareImage: UIImage?
    @State private var isExportingJSON = false
    @State private var isExportingCSV = false
    @State private var exportedFileURL: IdentifiableURL?
    @State private var exportErrorMessage: String?

    private var state: MatchState { match.state }
    private var stats: MatchStatistics { match.statistics }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                SummaryCard(match: match, players: players)
                statTable
                exportButtons
            }
            .padding(Metrics.padding)
        }
        .background(Theme.background)
        .navigationTitle("Resumen")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $exportedFileURL) { wrapper in
            ShareSheet(items: [wrapper.url])
        }
        .persistenceErrorAlert($exportErrorMessage)
    }

    private var statTable: some View {
        StatTable(rows: summaryRows, sideA: stats.sideA, sideB: stats.sideB)
    }

    private var summaryRows: [StatRow] {
        [
            StatRow("Aces", \.aces),
            StatRow("Dobles faltas", \.doubleFaults),
            StatRow("Winners", \.winners),
            StatRow("Errores no forzados", \.unforcedErrors),
            StatRow("Errores forzados", \.forcedErrors),
            StatRow("Puntos al saque ganados", \.servePointsWon),
            StatRow("Puntos al resto ganados", \.returnPointsWon),
            StatRow("Break points convertidos", \.breakPointsConverted),
            StatRow("Puntos totales", \.pointsWon),
        ]
    }

    private var exportButtons: some View {
        VStack(spacing: 10) {
            Button {
                share()
            } label: {
                Label("Compartir imagen", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)

            HStack(spacing: 10) {
                Button {
                    exportJSON()
                } label: {
                    Label("Exportar JSON", systemImage: "doc.text")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    exportCSV()
                } label: {
                    Label("Exportar CSV", systemImage: "tablecells")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(minHeight: Metrics.minTouchTarget)
    }

    private func share() {
        let renderer = ImageRenderer(content: ShareCard(match: match, players: players))
        renderer.scale = UIScreen.main.scale
        guard let image = renderer.uiImage else {
            exportErrorMessage = "No se pudo generar la imagen para compartir."
            return
        }
        shareImage = image
        do {
            exportedFileURL = IdentifiableURL(url: try MatchExporter.writeTemporaryPNG(image))
        } catch {
            exportErrorMessage = "No se pudo generar el PNG: \(error.localizedDescription)"
        }
    }

    private func exportJSON() {
        do {
            exportedFileURL = IdentifiableURL(url: try MatchExporter.writeJSON(match: match))
        } catch {
            exportErrorMessage = "No se pudo exportar el JSON: \(error.localizedDescription)"
        }
    }

    private func exportCSV() {
        do {
            exportedFileURL = IdentifiableURL(url: try MatchExporter.writeCSV(match: match, players: players))
        } catch {
            exportErrorMessage = "No se pudo exportar el CSV: \(error.localizedDescription)"
        }
    }
}

struct IdentifiableURL: Identifiable {
    let url: URL
    var id: String { url.path }
}
