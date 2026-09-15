import SwiftUI
import SwiftData
import RallyScopeCore

struct NewMatchView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlayerEntity.name) private var players: [PlayerEntity]

    @State private var matchKind: MatchKind = .singles
    @State private var teamAFirst: PlayerEntity?
    @State private var teamASecond: PlayerEntity?
    @State private var teamBFirst: PlayerEntity?
    @State private var teamBSecond: PlayerEntity?

    @State private var formatOption: FormatOption = .bestOf3
    @State private var customFormat = CustomFormatDraft()
    @State private var firstServerPlayerID: UUID?
    @State private var recordingMode: RecordingMode = .statistical
    @State private var seedDraft = SeedScoreDraft()
    @State private var isPresentingNewPlayer = false
    @State private var validationMessage: String?
    @State private var createdMatch: MatchRecord?
    @State private var isShowingWalkoverConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                kindSection
                participantsSection
                walkoverSection
                formatSection
                if formatOption == .custom { customFormatSection }
                firstServerSection
                recordingModeSection
                seedSection
                if let validationMessage {
                    Section {
                        Label(validationMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.danger)
                            .font(Typography.caption)
                    }
                }
            }
            .navigationTitle("Nuevo partido")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Comenzar") { start() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $isPresentingNewPlayer) {
                PlayerEditView(player: nil)
            }
            .navigationDestination(item: $createdMatch) { match in
                LiveScoringView(match: match)
            }
            .confirmationDialog("¿Quién gana por walkover?", isPresented: $isShowingWalkoverConfirm, titleVisibility: .visible) {
                if let teamAFirst {
                    Button("\(teamAFirst.name) gana") { startWalkover(winner: .a) }
                }
                if let teamBFirst {
                    Button("\(teamBFirst.name) gana") { startWalkover(winner: .b) }
                }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }

    private var walkoverSection: some View {
        Section {
            Button("Registrar walkover", role: .destructive) {
                isShowingWalkoverConfirm = true
            }
            .disabled(teamAFirst == nil || teamBFirst == nil)
        } footer: {
            Text("Usalo cuando el partido no se juega y hay que registrar un resultado sin inventar puntos.")
        }
    }

    // MARK: Sections

    private var kindSection: some View {
        Section("Tipo de partido") {
            Picker("Tipo", selection: $matchKind) {
                Text("Singles").tag(MatchKind.singles)
                Text("Dobles").tag(MatchKind.doubles)
            }
            .pickerStyle(.segmented)
        }
    }

    private var participantsSection: some View {
        Section("Jugadores") {
            playerPicker("Equipo A", selection: $teamAFirst, excluding: [teamASecond, teamBFirst, teamBSecond])
            if matchKind == .doubles {
                playerPicker("Equipo A (2)", selection: $teamASecond, excluding: [teamAFirst, teamBFirst, teamBSecond])
            }
            playerPicker("Equipo B", selection: $teamBFirst, excluding: [teamAFirst, teamASecond, teamBSecond])
            if matchKind == .doubles {
                playerPicker("Equipo B (2)", selection: $teamBSecond, excluding: [teamAFirst, teamASecond, teamBFirst])
            }
            Button {
                isPresentingNewPlayer = true
            } label: {
                Label("Nuevo jugador", systemImage: "plus.circle")
            }
        }
    }

    private func playerPicker(_ title: String, selection: Binding<PlayerEntity?>, excluding: [PlayerEntity?]) -> some View {
        Picker(title, selection: selection) {
            Text("Elegir…").tag(PlayerEntity?.none)
            ForEach(players.filter { candidate in !excluding.contains(where: { $0?.id == candidate.id }) }) { player in
                Text(player.name).tag(PlayerEntity?.some(player))
            }
        }
    }

    private var formatSection: some View {
        Section("Formato") {
            Picker("Formato", selection: $formatOption) {
                ForEach(FormatOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
        }
    }

    private var customFormatSection: some View {
        Section("Formato personalizado") {
            Stepper("Sets para ganar el partido: \(customFormat.setsToWinMatch)", value: $customFormat.setsToWinMatch, in: 1...3)
            Stepper("Games para ganar un set: \(customFormat.gamesToWinSet)", value: $customFormat.gamesToWinSet, in: 2...9)
            Toggle("Tie-break", isOn: $customFormat.hasTiebreak)
            if customFormat.hasTiebreak {
                Stepper("Tie-break en: \(customFormat.tiebreakAtGamesApiece)-\(customFormat.tiebreakAtGamesApiece)", value: $customFormat.tiebreakAtGamesApiece, in: 2...9)
                Stepper("Puntos de tie-break: \(customFormat.tiebreakPoints)", value: $customFormat.tiebreakPoints, in: 5...20)
            }
            Toggle("No-Ad (punto de oro)", isOn: $customFormat.noAdScoring)
            Toggle("Set final: súper tie-break", isOn: $customFormat.finalSetIsSuperTiebreak)
            if customFormat.finalSetIsSuperTiebreak {
                Stepper("Puntos del súper tie-break: \(customFormat.finalSetSuperTiebreakPoints)", value: $customFormat.finalSetSuperTiebreakPoints, in: 7...21)
            }
        }
    }

    private var firstServerSection: some View {
        Section("¿Quién saca primero?") {
            Picker("Saca primero", selection: $firstServerPlayerID) {
                Text("Elegir…").tag(UUID?.none)
                ForEach(servingCandidates, id: \.id) { player in
                    Text(player.name).tag(UUID?.some(player.id))
                }
            }
        }
    }

    private var servingCandidates: [PlayerEntity] {
        [teamAFirst, matchKind == .doubles ? teamASecond : nil, teamBFirst, matchKind == .doubles ? teamBSecond : nil].compactMap { $0 }
    }

    private var recordingModeSection: some View {
        Section("Modo de registro") {
            Picker("Modo", selection: $recordingMode) {
                Text("Solo marcador").tag(RecordingMode.scoreOnly)
                Text("Estadístico").tag(RecordingMode.statistical)
            }
            .pickerStyle(.segmented)
            Text(recordingMode == .scoreOnly
                 ? "Registrás solo quién gana cada punto."
                 : "Después de cada punto podés agregar detalles opcionales (ace, winner, error, etc.).")
                .font(Typography.caption)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var seedSection: some View {
        Section("Marcador inicial") {
            Toggle("Empezar desde un marcador existente", isOn: $seedDraft.isEnabled)
            if seedDraft.isEnabled {
                ForEach($seedDraft.completedSets) { $set in
                    HStack {
                        Text("Set completado")
                        Spacer()
                        Stepper("\(set.gamesA)", value: $set.gamesA, in: 0...9)
                        Text("-")
                        Stepper("\(set.gamesB)", value: $set.gamesB, in: 0...9)
                    }
                }
                .onDelete { seedDraft.completedSets.remove(atOffsets: $0) }
                Button {
                    seedDraft.completedSets.append(SeedSetDraft())
                } label: {
                    Label("Agregar set completado", systemImage: "plus")
                }
                Stepper("Games del set actual — A: \(seedDraft.currentSetGamesA)", value: $seedDraft.currentSetGamesA, in: 0...9)
                Stepper("Games del set actual — B: \(seedDraft.currentSetGamesB)", value: $seedDraft.currentSetGamesB, in: 0...9)
                Picker("Puntos del game actual — A", selection: $seedDraft.currentGamePointsA) {
                    ForEach(0..<4) { Text(gamePointLabel($0)).tag($0) }
                }
                Picker("Puntos del game actual — B", selection: $seedDraft.currentGamePointsB) {
                    ForEach(0..<4) { Text(gamePointLabel($0)).tag($0) }
                }
            }
        }
    }

    private func gamePointLabel(_ value: Int) -> String { ["0", "15", "30", "40"][value] }

    // MARK: Actions

    private func startWalkover(winner: Side) {
        guard let teamAFirst, let teamBFirst else { return }
        if matchKind == .doubles, teamASecond == nil || teamBSecond == nil {
            validationMessage = "En dobles hacen falta dos jugadores por equipo."
            return
        }
        let format = formatOption.makeFormat(custom: customFormat)
        let setup: MatchSetup
        if matchKind == .singles {
            setup = .singles(playerA: teamAFirst.id, playerB: teamBFirst.id, format: format, firstServer: .a)
        } else {
            guard let teamASecond, let teamBSecond else { return }
            setup = .doubles(
                teamA: Team(first: teamAFirst.id, second: teamASecond.id),
                teamB: Team(first: teamBFirst.id, second: teamBSecond.id),
                format: format,
                firstServer: PlayerRef(side: .a, slot: .first),
                teamAFirstServerSlot: .first,
                teamBFirstServerSlot: .first
            )
        }
        let match = MatchRecord(setup: setup, lifecycle: .walkover(winner: winner), recordingMode: recordingMode)
        modelContext.insert(match)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.delete(match)
            validationMessage = "No se pudo guardar el walkover: \(error.localizedDescription)"
        }
    }

    private func start() {
        guard let teamAFirst, let teamBFirst else {
            validationMessage = "Elegí los jugadores de ambos lados."
            return
        }
        if matchKind == .doubles, teamASecond == nil || teamBSecond == nil {
            validationMessage = "En dobles hacen falta dos jugadores por equipo."
            return
        }
        guard let firstServerPlayerID else {
            validationMessage = "Elegí quién saca primero."
            return
        }

        let format = formatOption.makeFormat(custom: customFormat)
        let seed = seedDraft.makeSeed()
        if let seed {
            switch seed.validate(format: format) {
            case .success: break
            case .failure(let error):
                validationMessage = "El marcador inicial no es válido (\(error))."
                return
            }
        }

        let setup: MatchSetup
        if matchKind == .singles {
            let firstServerSide: Side = firstServerPlayerID == teamAFirst.id ? .a : .b
            setup = .singles(playerA: teamAFirst.id, playerB: teamBFirst.id, format: format, firstServer: firstServerSide, seed: seed)
        } else {
            guard let teamASecond, let teamBSecond else { return }
            let firstServerRef: PlayerRef
            switch firstServerPlayerID {
            case teamAFirst.id: firstServerRef = PlayerRef(side: .a, slot: .first)
            case teamASecond.id: firstServerRef = PlayerRef(side: .a, slot: .second)
            case teamBFirst.id: firstServerRef = PlayerRef(side: .b, slot: .first)
            default: firstServerRef = PlayerRef(side: .b, slot: .second)
            }
            let slots = DoublesServingSlots.compute(firstServer: firstServerRef)
            setup = .doubles(
                teamA: Team(first: teamAFirst.id, second: teamASecond.id),
                teamB: Team(first: teamBFirst.id, second: teamBSecond.id),
                format: format,
                firstServer: firstServerRef,
                teamAFirstServerSlot: slots.teamA,
                teamBFirstServerSlot: slots.teamB,
                seed: seed
            )
        }

        let match = MatchRecord(setup: setup, lifecycle: .inProgress, recordingMode: recordingMode)
        modelContext.insert(match)
        do {
            try modelContext.save()
            createdMatch = match
        } catch {
            modelContext.delete(match)
            validationMessage = "No se pudo crear el partido: \(error.localizedDescription)"
        }
    }
}
