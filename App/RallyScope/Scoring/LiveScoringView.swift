import SwiftUI
import SwiftData
import RallyScopeCore

struct LiveScoringView: View {
    let match: MatchRecord

    @Query private var playerEntities: [PlayerEntity]
    @Environment(\.dismiss) private var dismiss

    @State private var serveNumber: ServeNumber = .first
    @State private var pendingWinner: Side?
    @State private var isShowingStats = false
    @State private var isShowingHistory = false
    @State private var isShowingMatchMenu = false
    @State private var isShowingRetireConfirm = false
    @State private var isShowingSummary = false
    @State private var isShowingServerCorrection = false

    private var state: MatchState { match.state }
    private var participants: MatchParticipants { match.setup.participants }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                setScoreStrip
                Spacer(minLength: 12)
                scoreboardCard
                Spacer(minLength: 12)
                pointButtons
                    .padding(.bottom, 8)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .tint(Theme.textPrimary)
                .accessibilityLabel("Volver")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        isShowingStats = true
                    } label: {
                        Label("Estadísticas en vivo", systemImage: "chart.bar.fill")
                    }
                    Button {
                        isShowingHistory = true
                    } label: {
                        Label("Historial de puntos", systemImage: "list.bullet")
                    }
                    Button {
                        isShowingServerCorrection = true
                    } label: {
                        Label("Corregir servidor", systemImage: "arrow.triangle.2.circlepath")
                    }
                    Divider()
                    if match.lifecycle == .paused {
                        Button {
                            match.resume()
                        } label: {
                            Label("Reanudar", systemImage: "play.fill")
                        }
                    } else {
                        Button {
                            match.pause()
                        } label: {
                            Label("Pausar", systemImage: "pause.fill")
                        }
                    }
                    Button(role: .destructive) {
                        isShowingRetireConfirm = true
                    } label: {
                        Label("Abandono / Retiro", systemImage: "flag.fill")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .tint(Theme.textPrimary)
                .accessibilityLabel("Más opciones")
            }
        }
        .sheet(item: $pendingWinner) { winner in
            PointClassificationSheet(
                winner: winner,
                serverSide: state.nextServer?.side,
                serveNumber: serveNumber,
                match: match,
                participants: participants
            ) {
                pendingWinner = nil
                serveNumber = .first
            }
        }
        .sheet(isPresented: $isShowingStats) {
            LiveStatsView(match: match, players: playerEntities)
        }
        .sheet(isPresented: $isShowingHistory) {
            PointHistoryView(match: match, players: playerEntities)
        }
        .sheet(isPresented: $isShowingServerCorrection) {
            ServerCorrectionSheet(match: match)
        }
        .confirmationDialog("¿Quién abandona?", isPresented: $isShowingRetireConfirm, titleVisibility: .visible) {
            Button(sideLabel(.a) + " abandona", role: .destructive) { match.retire(side: .a) }
            Button(sideLabel(.b) + " abandona", role: .destructive) { match.retire(side: .b) }
            Button("Cancelar", role: .cancel) {}
        }
        .persistenceErrorAlert(Binding(get: { match.lastPersistenceError }, set: { match.lastPersistenceError = $0 }))
        .overlay(alignment: .bottom) {
            if match.lifecycle.isTerminal {
                completedBanner
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(match.lifecycle == .paused ? "PAUSADO" : "EN VIVO")
                    .font(Typography.label)
                    .foregroundStyle(match.lifecycle == .paused ? Theme.textSecondary : Theme.accent)
            }
            Spacer()
            Button {
                match.undoLastPoint()
            } label: {
                Label("Deshacer", systemImage: "arrow.uturn.backward")
                    .font(Typography.headline)
            }
            .buttonStyle(.bordered)
            .tint(Theme.textPrimary)
            .disabled(!match.canUndo)
            .accessibilityLabel("Deshacer último punto")
            .frame(minHeight: Metrics.minTouchTarget)
        }
        .padding(.horizontal, Metrics.padding)
        .padding(.top, 4)
    }

    // MARK: Set score strip

    private var setScoreStrip: some View {
        HStack(spacing: 8) {
            ForEach(Array(state.completedSets.enumerated()), id: \.offset) { _, set in
                Text("\(set.gamesA)-\(set.gamesB)")
                    .font(Typography.caption.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.surfaceElevated, in: Capsule())
            }
            if !state.isMatchComplete {
                Text("\(state.currentSetGamesA)-\(state.currentSetGamesB)")
                    .font(Typography.caption.monospacedDigit().bold())
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.accent, in: Capsule())
            }
        }
        .padding(.top, 10)
    }

    // MARK: Scoreboard card

    private var scoreboardCard: some View {
        VStack(spacing: 14) {
            HStack {
                nameLabel(.a)
                Spacer()
                nameLabel(.b)
            }
            HStack(alignment: .center) {
                scoreNumber(state.gameScoreDisplay.a, side: .a)
                Spacer()
                Text(":")
                    .font(Typography.scoreDisplay)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                scoreNumber(state.gameScoreDisplay.b, side: .b)
            }
            pressureLabel
                .frame(height: 22)
            serveControl
        }
        .padding(.vertical, 22)
        .padding(.horizontal, Metrics.padding)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius))
        .padding(.horizontal, Metrics.padding)
    }

    private func nameLabel(_ side: Side) -> some View {
        HStack(spacing: 6) {
            if state.nextServer?.side == side {
                Circle().fill(Theme.accent).frame(width: 8, height: 8)
                    .accessibilityLabel("Sirviendo")
            }
            Text(displayName(for: side))
                .font(Typography.headline)
                .foregroundStyle(Theme.teamColor(for: side))
                .lineLimit(1)
        }
    }

    private func scoreNumber(_ text: String, side: Side) -> some View {
        Text(text)
            .font(Typography.scoreDisplay)
            .foregroundStyle(Theme.textPrimary)
            .frame(minWidth: 90)
            .accessibilityLabel("\(displayName(for: side)): \(text)")
    }

    private var pressureLabel: some View {
        Group {
            if let bp = state.pressure.breakPointFor {
                pill("Break point — \(displayName(for: bp))", color: Theme.danger)
            } else if state.pressure.matchPointFor.first != nil {
                pill("Match point", color: Theme.accent)
            } else if state.pressure.setPointFor.first != nil {
                pill("Set point", color: Theme.accent)
            } else if state.pressure.isTiebreakPoint {
                pill("Tie-break", color: Theme.textSecondary)
            } else if state.pressure.isDeuce {
                pill("Deuce", color: Theme.textSecondary)
            }
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        Text(text.uppercased())
            .font(Typography.label)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
    }

    // MARK: Serve control

    private var serveControl: some View {
        HStack(spacing: 12) {
            Text(serveNumber == .first ? "1er saque" : "2do saque")
                .font(Typography.caption)
                .foregroundStyle(Theme.textSecondary)
            if serveNumber == .first {
                Button("Falla 1°") { serveNumber = .second }
                    .font(Typography.caption)
                    .buttonStyle(.bordered)
            } else {
                Button("Doble falta") { recordDoubleFault() }
                    .font(Typography.caption)
                    .buttonStyle(.bordered)
                    .tint(Theme.danger)
            }
        }
        .opacity(match.lifecycle.acceptsNewPoints ? 1 : 0.3)
        .disabled(!match.lifecycle.acceptsNewPoints)
    }

    // MARK: Point buttons

    private var pointButtons: some View {
        VStack(spacing: 10) {
            pointButton(.a)
            pointButton(.b)
        }
        .padding(.horizontal, Metrics.padding)
        .disabled(!match.lifecycle.acceptsNewPoints)
        .opacity(match.lifecycle.acceptsNewPoints ? 1 : 0.4)
    }

    private func pointButton(_ side: Side) -> some View {
        Button {
            selectWinner(side)
        } label: {
            HStack {
                Text("\(displayName(for: side)) gana el punto")
                    .font(Typography.title)
                Spacer()
                Image(systemName: "hand.tap.fill")
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(Theme.teamColor(for: side), in: RoundedRectangle(cornerRadius: Metrics.cornerRadius))
        }
        .accessibilityLabel("\(displayName(for: side)) gana el punto")
    }

    private var completedBanner: some View {
        // A plain sheet, not a NavigationLink(value: match): this view was
        // itself reached by pushing `match` onto the enclosing
        // NavigationStack's path, so pushing the *same* value again would
        // collide with that existing path entry (NavigationStack matches
        // destinations by value identity) and pop back to it instead of
        // presenting anything new.
        Button {
            isShowingSummary = true
        } label: {
            Text("Ver resumen del partido")
                .font(Typography.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: Metrics.minTouchTarget)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Metrics.cornerRadius))
                .padding(Metrics.padding)
        }
        .sheet(isPresented: $isShowingSummary) {
            NavigationStack {
                MatchSummaryView(match: match, players: playerEntities)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cerrar") { isShowingSummary = false }
                        }
                    }
            }
        }
    }

    // MARK: Actions

    private func selectWinner(_ side: Side) {
        let feedback = UIImpactFeedbackGenerator(style: .medium)
        feedback.impactOccurred()
        if match.recordingMode == .scoreOnly {
            match.appendPoint(PointRecord(winner: side, serveNumber: serveNumber))
            serveNumber = .first
        } else {
            pendingWinner = side
        }
    }

    private func recordDoubleFault() {
        guard let server = state.nextServer else { return }
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(.warning)
        let point = PointRecord(
            winner: server.side.opponent,
            serveNumber: .second,
            isDoubleFault: true,
            detail: PointDetail(outcome: .doubleFault, producingSide: server.side, byPlayer: server)
        )
        match.appendPoint(point)
        serveNumber = .first
    }

    private func sideLabel(_ side: Side) -> String { displayName(for: side) }

    private func displayName(for side: Side) -> String {
        let team = participants.team(for: side)
        let first = playerEntities.first(where: { $0.id == team.first })?.name ?? "Jugador"
        guard participants.kind == .doubles, let secondID = team.second else { return first }
        let second = playerEntities.first(where: { $0.id == secondID })?.name ?? "Jugador"
        return "\(first)/\(second)"
    }
}
