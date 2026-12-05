import AVFoundation

/// Korte, zelf gegenereerde geluidjes. Ze klinken ook als de telefoon op stil staat
/// en worden tijdens het filmen mee opgenomen.
enum Sound: CaseIterable {
    case tick, go, correct, pass, warning, end
}

final class SoundPlayer {
    static let shared = SoundPlayer()

    private var players: [Sound: AVAudioPlayer] = [:]
    private let sampleRate = 44_100.0

    private init() {
        for sound in Sound.allCases {
            if let player = try? AVAudioPlayer(data: wav(for: sound)) {
                player.prepareToPlay()
                players[sound] = player
            }
        }
    }

    /// Audiosessie voor spelen (en eventueel opnemen). Negeert de stilteschakelaar.
    func activate(recording: Bool) {
        let session = AVAudioSession.sharedInstance()
        if recording {
            try? session.setCategory(.playAndRecord, mode: .videoRecording,
                                     options: [.defaultToSpeaker, .mixWithOthers, .allowBluetoothA2DP])
        } else {
            try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        }
        try? session.setActive(true)
    }

    func play(_ sound: Sound) {
        guard let player = players[sound] else { return }
        player.currentTime = 0
        player.play()
    }

    // MARK: Klanken maken

    private struct Note {
        let frequency: Double
        let duration: Double
        var volume: Double = 0.6
        var square = false
    }

    private func notes(for sound: Sound) -> [Note] {
        switch sound {
        case .tick: return [Note(frequency: 880, duration: 0.08, volume: 0.5)]
        case .go: return [Note(frequency: 1320, duration: 0.25, volume: 0.6)]
        case .correct: return [Note(frequency: 784, duration: 0.09), Note(frequency: 1047, duration: 0.09),
                               Note(frequency: 1568, duration: 0.18)]
        case .pass: return [Note(frequency: 330, duration: 0.12, volume: 0.45, square: true),
                            Note(frequency: 247, duration: 0.2, volume: 0.45, square: true)]
        case .warning: return [Note(frequency: 1000, duration: 0.06, volume: 0.45)]
        case .end: return [Note(frequency: 523, duration: 0.18), Note(frequency: 392, duration: 0.18),
                           Note(frequency: 262, duration: 0.45, volume: 0.65, square: true)]
        }
    }

    private func wav(for sound: Sound) -> Data {
        var samples: [Int16] = []
        for note in notes(for: sound) {
            let count = Int(note.duration * sampleRate)
            for i in 0..<count {
                let t = Double(i) / sampleRate
                let phase = sin(2 * .pi * note.frequency * t)
                let wave = note.square ? (phase >= 0 ? 0.6 : -0.6) : phase
                // Kort in- en uitfaden tegen klikjes
                let attack = min(1, Double(i) / (0.005 * sampleRate))
                let release = min(1, Double(count - i) / (0.03 * sampleRate))
                let value = wave * note.volume * attack * release
                samples.append(Int16(max(-1, min(1, value)) * Double(Int16.max)))
            }
        }
        return Self.wavData(samples: samples, sampleRate: Int(sampleRate))
    }

    private static func wavData(samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        let byteCount = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8))
        append(UInt32(36 + byteCount))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        append(UInt32(16))
        append(UInt16(1))            // PCM
        append(UInt16(1))            // mono
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        append(UInt32(byteCount))
        for sample in samples { append(sample) }
        return data
    }
}
