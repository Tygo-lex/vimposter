import Foundation
import Observation

// MARK: - Basistypes

enum ImposterMode: String, Codable, CaseIterable, Identifiable {
    case klassiek, mysterieus, chaos

    var id: String { rawValue }
    var name: String {
        switch self {
        case .klassiek: return "Klassiek"
        case .mysterieus: return "Mysterieus"
        case .chaos: return "Chaos"
        }
    }
    var emoji: String {
        switch self {
        case .klassiek: return "🕵️"
        case .mysterieus: return "🤵"
        case .chaos: return "🎭"
        }
    }
    var explanation: String {
        switch self {
        case .klassiek: return "De Imposter heeft geen woord, eventueel wel een hint."
        case .mysterieus: return "De Imposter krijgt een ander woord en weet niet dat hij de Imposter is. Mr. White krijgt niets."
        case .chaos: return "Zoals Mysterieus, maar het aantal Imposters en Mr. Whites is elke ronde een verrassing."
        }
    }
}

enum ImposterRole: String, Codable {
    case burger, imposter, mrWhite

    var title: String {
        switch self {
        case .burger: return "Burger"
        case .imposter: return "Imposter"
        case .mrWhite: return "Mr. White"
        }
    }
    var icon: String {
        switch self {
        case .burger: return "👥"
        case .imposter: return "🕵️"
        case .mrWhite: return "🤵"
        }
    }
}

struct Player: Codable, Identifiable, Hashable {
    var id: String
    var name: String

    init(id: String = UUID().uuidString, name: String) {
        self.id = id
        self.name = name
    }

    var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.first.map { String($0).uppercased() } ?? "?"
    }
}

struct RoundPlayer: Identifiable, Hashable {
    let player: Player
    let role: ImposterRole
    var alive = true

    var id: String { player.id }
    var name: String { player.name }
}

enum Winner { case burgers, imposters, mrWhite }

enum RoundResult: Equatable {
    case continueGame(eliminated: RoundPlayer)
    case mrWhitePending(eliminated: RoundPlayer)
    case mrWhiteWin
    case gameOver(winner: Winner, eliminated: RoundPlayer?)
}

enum ImposterScreen: Equatable {
    case reveal, countdown, discussion, voting, suspense, result, leaderboard
}

// MARK: - Instellingen

struct ImposterConfig: Codable, Equatable {
    var mode: ImposterMode = .klassiek
    var numImposters = 1
    var numMrWhite = 0
    var chaosAllowMrWhite = true
    var hint = false
    var categoryIDs: [String] = WordData.imposterCategories.filter { $0.id != "volwassenen" }.map(\.id)
    var randomPack = false
    var useRounds = true
    var rounds = 10
    var duration = 240
}

@Observable
final class ImposterSettings {
    var config: ImposterConfig
    var players: [Player]

    static let roundOptions = [3, 5, 7, 10]
    static let recommendedRounds = 10
    static let durationOptions = Array(stride(from: 60, through: 600, by: 60))
    static let recommendedDuration = 240

    private static let configKey = "imposter.config"
    private static let playersKey = "imposter.players"

    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.configKey),
           let stored = try? JSONDecoder().decode(ImposterConfig.self, from: data) {
            config = stored
        } else {
            config = ImposterConfig()
        }
        if let data = defaults.data(forKey: Self.playersKey),
           let stored = try? JSONDecoder().decode([Player].self, from: data), stored.count >= 3 {
            players = stored
        } else {
            players = (1...3).map { Player(name: "Speler \($0)") }
        }
        let valid = Set(WordData.imposterCategories.map(\.id))
        config.categoryIDs = config.categoryIDs.filter { valid.contains($0) }
        clamp()
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(try? JSONEncoder().encode(config), forKey: Self.configKey)
        defaults.set(try? JSONEncoder().encode(players), forKey: Self.playersKey)
    }

    /// Er moeten altijd meer Burgers dan speciale rollen zijn, anders is het spel meteen voorbij.
    var maxSpecials: Int { max(1, (players.count - 1) / 2) }
    var maxImposters: Int { max(1, maxSpecials - (config.mode == .mysterieus ? config.numMrWhite : 0)) }
    var maxMrWhite: Int { max(0, maxSpecials - config.numImposters) }

    func clamp() {
        config.numImposters = min(max(1, config.numImposters), maxImposters)
        if config.mode == .mysterieus {
            config.numMrWhite = min(max(0, config.numMrWhite), maxMrWhite)
        }
    }

    var selectedCategories: [ImposterCategory] {
        WordData.imposterCategories.filter { config.categoryIDs.contains($0.id) }
    }

    var packSummary: String {
        if config.randomPack { return "Willekeurig" }
        let count = config.categoryIDs.count
        if count == 0 { return "Geen" }
        if count == WordData.imposterCategories.count { return "Alles" }
        if count == 1 { return selectedCategories.first?.name ?? "1 pakket" }
        return "\(count) pakketten"
    }

    var validationMessage: String? {
        if players.count < 3 { return "Minimaal 3 spelers nodig." }
        if !config.randomPack && config.categoryIDs.isEmpty { return "Kies minstens 1 pakket." }
        return nil
    }
}

// MARK: - Een potje (meerdere rondes)

@Observable
final class ImposterMatch {
    let config: ImposterConfig
    let players: [Player]

    private(set) var round = 0
    private(set) var scores: [String: Int] = [:]
    private(set) var roundPlayers: [RoundPlayer] = []
    private(set) var category: ImposterCategory?
    private(set) var word = ImposterWord(word: "", hint: "")
    private(set) var starterID = ""
    private(set) var revealIndex = 0
    private(set) var lastResult: RoundResult?
    private(set) var finished = false
    var screen: ImposterScreen = .reveal
    /// Resterende discussietijd; loopt door als je vanuit stemmen teruggaat.
    var discussionRemaining = 0

    init(config: ImposterConfig, players: [Player]) {
        self.config = config
        self.players = players
        startRound()
    }

    var starterName: String { roundPlayers.first { $0.id == starterID }?.name ?? "" }
    var alivePlayers: [RoundPlayer] { roundPlayers.filter(\.alive) }
    var currentRevealPlayer: RoundPlayer { roundPlayers[min(revealIndex, roundPlayers.count - 1)] }
    var roundsLeft: Int { max(0, config.rounds - round) }
    var usesSecretRoles: Bool { config.mode != .klassiek }

    func players(with role: ImposterRole) -> [RoundPlayer] { roundPlayers.filter { $0.role == role } }

    var leaderboard: [(player: Player, score: Int)] {
        players.map { ($0, scores[$0.id] ?? 0) }.sorted { $0.score > $1.score }
    }

    // MARK: Ronde opzetten

    func startRound() {
        discussionRemaining = config.duration
        var imposters = config.numImposters
        var mrWhites = config.mode == .klassiek ? 0 : config.numMrWhite
        let maxSpecials = max(1, (players.count - 1) / 2)
        if config.mode == .chaos {
            imposters = Int.random(in: 1...maxSpecials)
            mrWhites = config.chaosAllowMrWhite ? Int.random(in: 0...(maxSpecials - imposters)) : 0
        }
        imposters = min(imposters, maxSpecials)
        mrWhites = min(mrWhites, maxSpecials - imposters)

        let roles = (Array(repeating: ImposterRole.imposter, count: imposters)
                     + Array(repeating: ImposterRole.mrWhite, count: mrWhites)
                     + Array(repeating: ImposterRole.burger, count: players.count - imposters - mrWhites)).shuffled()
        roundPlayers = zip(players, roles).map { RoundPlayer(player: $0, role: $1) }

        let pool: [ImposterCategory]
        if config.randomPack {
            pool = WordData.imposterCategories.filter { $0.id != "volwassenen" }.randomElement().map { [$0] } ?? []
        } else {
            let selected = WordData.imposterCategories.filter { config.categoryIDs.contains($0.id) }
            pool = selected.isEmpty ? WordData.imposterCategories : selected
        }
        let candidates = pool.flatMap { cat in cat.words.map { (cat, $0) } }
        if let pick = candidates.randomElement() {
            category = pick.0
            word = pick.1
        }

        starterID = roundPlayers.randomElement()?.id ?? ""
        round += 1
        revealIndex = 0
        lastResult = nil
        screen = .reveal
    }

    // MARK: Spelverloop

    func nextReveal() {
        if revealIndex + 1 >= roundPlayers.count {
            screen = .countdown
        } else {
            revealIndex += 1
        }
    }

    func castVote(_ id: String) {
        guard let index = roundPlayers.firstIndex(where: { $0.id == id }) else { return }
        roundPlayers[index].alive = false
        let eliminated = roundPlayers[index]
        if eliminated.role == .mrWhite {
            lastResult = .mrWhitePending(eliminated: eliminated)
        } else if let winner = currentWinner() {
            award(winner)
            lastResult = .gameOver(winner: winner, eliminated: eliminated)
        } else {
            lastResult = .continueGame(eliminated: eliminated)
        }
        screen = .suspense
    }

    func mrWhiteGuess(_ guess: String) {
        if normalize(guess) == normalize(word.word) && !guess.isEmpty {
            award(.mrWhite)
            lastResult = .mrWhiteWin
        } else if let winner = currentWinner() {
            award(winner)
            lastResult = .gameOver(winner: winner, eliminated: nil)
        } else if case .mrWhitePending(let eliminated) = lastResult {
            lastResult = .continueGame(eliminated: eliminated)
        }
    }

    /// Na het resultaatscherm.
    func continueAfterResult() {
        if case .continueGame = lastResult {
            discussionRemaining = config.duration
            screen = .discussion
        } else if config.useRounds {
            screen = .leaderboard
        } else {
            startRound()
        }
    }

    /// Na de ranglijst. Geeft true terug als het potje klaar is.
    @discardableResult
    func nextRound() -> Bool {
        if config.useRounds && round >= config.rounds {
            finished = true
            return true
        }
        startRound()
        return false
    }

    // MARK: Hulpfuncties

    private func currentWinner() -> Winner? {
        let alive = alivePlayers
        let bad = alive.filter { $0.role != .burger }.count
        let good = alive.count - bad
        if bad == 0 { return .burgers }
        if bad >= good { return .imposters }
        return nil
    }

    private func award(_ winner: Winner) {
        for player in roundPlayers {
            let won: Bool
            switch winner {
            case .burgers: won = player.role == .burger
            case .imposters: won = player.role == .imposter
            case .mrWhite: won = player.role == .mrWhite
            }
            scores[player.id, default: 0] += won ? 5 : 0
        }
    }

    private func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "nl_NL"))
    }
}
