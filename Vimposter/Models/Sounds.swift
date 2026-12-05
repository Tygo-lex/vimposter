import AVFoundation
import AudioToolbox

/// Spelgeluiden: de standaard iOS-geluiden.
enum Sound: CaseIterable {
    case tick, go, correct, pass, warning, end

    /// Bestandsnamen in /System/Library/Audio/UISounds, op volgorde van voorkeur.
    var files: [String] {
        switch self {
        case .tick: return ["Tock.caf"]
        case .go: return ["begin_record.caf"]
        case .correct: return ["SIMToolkitPositiveACK.caf", "Tink.caf"]
        case .pass: return ["SIMToolkitNegativeACK.caf", "Tock.caf"]
        case .warning: return ["Tock.caf"]
        case .end: return ["alarm.caf", "end_record.caf"]
        }
    }

    /// Systeemgeluid als het bestand niet te vinden is.
    var fallbackID: SystemSoundID {
        switch self {
        case .tick: return 1104
        case .go: return 1113
        case .correct: return 1057
        case .pass: return 1053
        case .warning: return 1103
        case .end: return 1005
        }
    }
}

/// Speelt de iOS-geluiden via AVAudioPlayer, zodat ze ook klinken als de telefoon op stil staat
/// en tijdens het filmen mee worden opgenomen.
final class SoundPlayer {
    static let shared = SoundPlayer()
    private var players: [Sound: AVAudioPlayer] = [:]
    private var urls: [Sound: URL] = [:]
    /// Ontvangt elk afgespeeld geluid, zodat het in het filmpje gemixt kan worden.
    weak var mixTarget: CameraRecorder?

    private init() {
        let folder = URL(fileURLWithPath: "/System/Library/Audio/UISounds")
        for sound in Sound.allCases {
            for name in sound.files {
                let url = folder.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: url.path), let player = try? AVAudioPlayer(contentsOf: url) {
                    player.prepareToPlay()
                    players[sound] = player
                    urls[sound] = url
                    break
                }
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

    func url(for sound: Sound) -> URL? { urls[sound] }

    func play(_ sound: Sound) {
        mixTarget?.mix(sound)
        if let player = players[sound] {
            player.currentTime = 0
            player.play()
        } else {
            AudioServicesPlaySystemSound(sound.fallbackID)
        }
    }
}
