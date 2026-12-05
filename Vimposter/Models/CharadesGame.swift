import Foundation
import CoreMotion
import Observation

enum TiltEvent { case correct, pass }

/// Detecteert kantelen terwijl de telefoon tegen het voorhoofd wordt gehouden (landscape, scherm naar buiten).
/// gravity.z ~ 0 bij rechtop, > 0 als het scherm naar de grond kantelt, < 0 als het naar het plafond kantelt.
final class TiltDetector {
    private let manager = CMMotionManager()
    private var armed = false
    var onTilt: ((TiltEvent) -> Void)?
    var onNeutral: (() -> Void)?

    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let z = motion?.gravity.z else { return }
            if abs(z) < 0.35 {
                if !self.armed { self.armed = true; self.onNeutral?() }
            } else if self.armed {
                if z > 0.75 { self.armed = false; self.onTilt?(.correct) }
                else if z < -0.75 { self.armed = false; self.onTilt?(.pass) }
            }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        armed = false
    }
}

struct CharadesResult: Identifiable {
    let id = UUID()
    let word: String
    let correct: Bool
}

enum CharadesPhase: Equatable {
    case ready
    case countdown(Int)
    case playing
    case finished
}

@Observable
final class CharadesGame {
    let category: CharadesCategory
    let duration: Int
    private var deck: [String]
    private(set) var current: String = ""
    private(set) var results: [CharadesResult] = []
    var phase: CharadesPhase = .ready
    var remaining: Int
    var flash: TiltEvent?

    init(category: CharadesCategory, duration: Int) {
        self.category = category
        self.duration = duration
        self.remaining = duration
        self.deck = category.words.shuffled()
        nextWord()
    }

    var score: Int { results.filter(\.correct).count }

    func nextWord() {
        if deck.isEmpty { deck = category.words.shuffled() }
        current = deck.removeFirst()
    }

    func register(_ event: TiltEvent) {
        guard phase == .playing, flash == nil else { return }
        results.append(CharadesResult(word: current, correct: event == .correct))
        flash = event
    }

    func finishFlash() {
        flash = nil
        if phase == .playing { nextWord() }
    }

    func restart() {
        results = []
        remaining = duration
        flash = nil
        deck = category.words.shuffled()
        nextWord()
        phase = .ready
    }

    var bestKey: String { "charades.best.\(category.id).\(duration)" }

    func saveBest() -> Bool {
        let best = UserDefaults.standard.integer(forKey: bestKey)
        if score > best {
            UserDefaults.standard.set(score, forKey: bestKey)
            return true
        }
        return false
    }
}
