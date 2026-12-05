import Foundation
import Observation

enum ImposterRole: String {
    case civilian, imposter, mrWhite

    var title: String {
        switch self {
        case .civilian: return "Burger"
        case .imposter: return "Imposter"
        case .mrWhite: return "Mr. White"
        }
    }
}

struct GamePlayer: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let role: ImposterRole
    var eliminated = false
}

enum ImposterPhase: Equatable {
    case reveal(index: Int)
    case discussion
    case vote
    case eliminated(playerID: UUID)
    case finished(imposterWins: Bool)
}

@Observable
final class ImposterSettings {
    var players: [String] { didSet { save() } }
    var selectedCategoryIDs: Set<String> { didSet { save() } }
    var imposterCount: Int { didSet { save() } }
    var hintsEnabled: Bool { didSet { save() } }
    var mrWhiteEnabled: Bool { didSet { save() } }
    var timerMinutes: Int { didSet { save() } }

    private let defaults = UserDefaults.standard

    init() {
        players = defaults.stringArray(forKey: "imp.players") ?? ["Speler 1", "Speler 2", "Speler 3", "Speler 4"]
        let stored = defaults.stringArray(forKey: "imp.categories")
        selectedCategoryIDs = Set(stored ?? WordData.imposterCategories.map(\.id))
        let count = defaults.integer(forKey: "imp.imposters")
        imposterCount = count == 0 ? 1 : count
        hintsEnabled = defaults.object(forKey: "imp.hints") as? Bool ?? true
        mrWhiteEnabled = defaults.bool(forKey: "imp.mrwhite")
        let minutes = defaults.integer(forKey: "imp.timer")
        timerMinutes = minutes == 0 ? 3 : minutes
    }

    var maxImposters: Int { max(1, (players.count - 1) / 2) }

    var selectedCategories: [ImposterCategory] {
        WordData.imposterCategories.filter { selectedCategoryIDs.contains($0.id) }
    }

    var canStart: Bool {
        let specials = imposterCount + (mrWhiteEnabled ? 1 : 0)
        return players.count >= 3 && !selectedCategories.isEmpty && players.count - specials >= 2
    }

    private func save() {
        defaults.set(players, forKey: "imp.players")
        defaults.set(Array(selectedCategoryIDs), forKey: "imp.categories")
        defaults.set(imposterCount, forKey: "imp.imposters")
        defaults.set(hintsEnabled, forKey: "imp.hints")
        defaults.set(mrWhiteEnabled, forKey: "imp.mrwhite")
        defaults.set(timerMinutes, forKey: "imp.timer")
    }
}

@Observable
final class ImposterGame {
    let category: ImposterCategory
    let secret: ImposterWord
    let hintsEnabled: Bool
    let timerSeconds: Int
    private(set) var players: [GamePlayer]
    private(set) var startingPlayer: String
    private(set) var hints: [UUID: String] = [:]
    var phase: ImposterPhase = .reveal(index: 0)
    var round = 1

    init(settings: ImposterSettings) {
        let category = settings.selectedCategories.randomElement() ?? WordData.imposterCategories[0]
        let secret = category.words.randomElement() ?? ImposterWord(word: "Pizza", hint: "Italiaans")
        self.category = category
        self.secret = secret
        self.hintsEnabled = settings.hintsEnabled
        self.timerSeconds = settings.timerMinutes * 60

        let count = settings.players.count
        var roles = Array(repeating: ImposterRole.civilian, count: count)
        var indices = Array(0..<count).shuffled()
        for _ in 0..<min(settings.imposterCount, count - 2) { roles[indices.removeFirst()] = .imposter }
        if settings.mrWhiteEnabled, indices.count > 2 { roles[indices.removeFirst()] = .mrWhite }
        let players = zip(settings.players, roles).map { GamePlayer(name: $0, role: $1) }
        self.players = players

        // Imposters niet als eerste laten beginnen als het kan: dat is te zwaar.
        let starters = players.filter { $0.role == .civilian }
        self.startingPlayer = (starters.randomElement() ?? players.randomElement())?.name ?? ""

        // Elke imposter een eigen hint: de hint bij het woord, aangevuld met de categorie.
        let hintPool = [secret.hint, "Categorie: \(category.name)"]
        for (offset, player) in players.filter({ $0.role == .imposter }).enumerated() {
            hints[player.id] = hintPool[offset % hintPool.count]
        }
    }

    var activePlayers: [GamePlayer] { players.filter { !$0.eliminated } }

    func player(_ id: UUID) -> GamePlayer? { players.first { $0.id == id } }

    func advanceReveal(from index: Int) {
        if index + 1 < players.count {
            phase = .reveal(index: index + 1)
        } else {
            phase = .discussion
        }
    }

    func eliminate(_ id: UUID) {
        guard let i = players.firstIndex(where: { $0.id == id }) else { return }
        players[i].eliminated = true
        phase = .eliminated(playerID: id)
    }

    /// nil = spel gaat door, true = imposters winnen, false = burgers winnen
    var outcome: Bool? {
        let active = activePlayers
        let bad = active.filter { $0.role != .civilian }.count
        let good = active.count - bad
        if bad == 0 { return false }
        if bad >= good { return true }
        return nil
    }

    func continueAfterElimination() {
        if let result = outcome {
            phase = .finished(imposterWins: result)
        } else {
            round += 1
            phase = .discussion
        }
    }

    func imposterGuessed(correct: Bool) {
        phase = .finished(imposterWins: correct)
    }
}
