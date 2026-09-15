import Foundation
import RallyScopeCore

/// User-facing format presets, mapped onto `MatchFormat`. Keeps the
/// picker UI simple while the underlying engine stays fully
/// configuration-driven (docs/product-spec.md §5).
enum FormatOption: String, CaseIterable, Identifiable {
    case bestOf3
    case bestOf5
    case singleSet
    case bestOf3SuperTiebreakFinal
    case noAdBestOf3
    case shortSets
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bestOf3: return "Mejor de 3 sets"
        case .bestOf5: return "Mejor de 5 sets"
        case .singleSet: return "Set único"
        case .bestOf3SuperTiebreakFinal: return "Mejor de 3, súper tie-break decisivo"
        case .noAdBestOf3: return "Mejor de 3, no-ad"
        case .shortSets: return "Sets cortos (a 4 games)"
        case .custom: return "Personalizado"
        }
    }

    func makeFormat(custom: CustomFormatDraft) -> MatchFormat {
        switch self {
        case .bestOf3: return .bestOf3
        case .bestOf5: return .bestOf5
        case .singleSet: return .singleSet
        case .bestOf3SuperTiebreakFinal: return .bestOf3SuperTiebreakFinal
        case .noAdBestOf3: return .noAdBestOf3
        case .shortSets: return .shortSetsBestOf3
        case .custom: return custom.makeFormat()
        }
    }
}

/// Editable state backing the "Personalizado" format option.
struct CustomFormatDraft {
    var setsToWinMatch: Int = 2
    var gamesToWinSet: Int = 6
    var hasTiebreak: Bool = true
    var tiebreakAtGamesApiece: Int = 6
    var tiebreakPoints: Int = 7
    var noAdScoring: Bool = false
    var finalSetIsSuperTiebreak: Bool = false
    var finalSetSuperTiebreakPoints: Int = 10

    func makeFormat() -> MatchFormat {
        let setFormat = SetFormat(
            gamesToWin: gamesToWinSet,
            winByTwoGames: true,
            tiebreakAtGamesApiece: hasTiebreak ? tiebreakAtGamesApiece : nil,
            tiebreakPoints: tiebreakPoints,
            tiebreakWinByTwo: true
        )
        let finalSet: FinalSetRule = finalSetIsSuperTiebreak
            ? .superTiebreakOnly(points: finalSetSuperTiebreakPoints)
            : .sameAsRegular
        return MatchFormat(
            setsToWinMatch: setsToWinMatch,
            regularSet: setFormat,
            finalSet: finalSet,
            noAdScoring: noAdScoring
        )
    }
}
