import SwiftUI
import UIKit
import AudioToolbox
import AVKit

struct CharadesPlayView: View {
    @State private var game: CharadesGame
    let tiltEnabled: Bool
    let cameraEnabled: Bool
    let onExit: () -> Void

    @State private var detector = TiltDetector()
    @State private var recorder = CameraRecorder()
    @State private var cameraState: CameraRecorder.State = .idle
    @State private var events: [WordEvent] = []
    @State private var recordingStart: Date?
    @State private var roundEnd: Date?
    @State private var videoURL: URL?
    @State private var composing = false
    @State private var overlayProgress: Double = 0
    @State private var overlayDone = false
    @State private var overlayError: String?
    @State private var roundToken = UUID()
    @State private var showVideo = false
    @State private var newBest = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(game: CharadesGame, tiltEnabled: Bool, cameraEnabled: Bool, onExit: @escaping () -> Void) {
        _game = State(initialValue: game)
        self.tiltEnabled = tiltEnabled
        self.cameraEnabled = cameraEnabled
        self.onExit = onExit
    }

    var body: some View {
        ZStack {
            switch game.phase {
            case .ready: readyView
            case .countdown(let n): countdownView(n)
            case .playing: playingView
            case .finished: resultsView
            }
            if let flash = game.flash { flashOverlay(flash) }
        }
        .foregroundStyle(.white)
        .statusBarHidden(game.phase != .finished)
        .persistentSystemOverlays(.hidden)
        .onAppear(perform: setUp)
        .onDisappear {
            detector.stop()
            recorder.shutdown()
            OrientationLock.set(.portrait)
        }
        .onReceive(ticker) { _ in tick() }
        .fullScreenCover(isPresented: $showVideo) {
            if let videoURL { VideoReplayView(url: videoURL) }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: game.phase)
    }

    private func setUp() {
        OrientationLock.set(.landscape)
        detector.onTilt = { event in
            guard tiltEnabled else { return }
            register(event)
        }
        detector.start()
        guard cameraEnabled else { return }
        recorder.onRecordingStarted = { date in recordingStart = date }
        recorder.onStateChange = { state in
            cameraState = state
            if case .finished(let url) = state { makeVideo(from: url) }
        }
        recorder.prepare()
    }

    // MARK: Klaar

    private var readyView: some View {
        ZStack(alignment: .topLeading) {
            Theme.stageGradient.ignoresSafeArea()
            VStack(spacing: 12) {
                Text(game.category.emoji).font(.system(size: 56))
                Text(game.category.name).font(.system(size: 30, weight: .heavy))
                Text(tiltEnabled
                     ? "Houd de telefoon tegen je voorhoofd, scherm naar je vrienden.\nKantel omlaag = goed, omhoog = overslaan."
                     : "Houd de telefoon tegen je voorhoofd, scherm naar je vrienden.\nTik rechts = goed, links = overslaan.")
                    .font(.system(size: 16))
                    .multilineTextAlignment(.center)
                    .opacity(0.92)
                if cameraEnabled {
                    Label(cameraStatusText, systemImage: "video.fill")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }
                Button("Start", action: startCountdown)
                    .buttonStyle(BigButtonStyle())
                    .frame(maxWidth: 300)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            CloseButton(light: true) { onExit() }
                .padding(20)
        }
    }

    private func countdownView(_ n: Int) -> some View {
        ZStack {
            Theme.stageGradient.ignoresSafeArea()
            VStack(spacing: 6) {
                Text("Telefoon op je voorhoofd!")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.orange)
                Text("Maak je klaar!").font(.system(size: 20, weight: .bold))
                Text("\(n)")
                    .font(.system(size: 140, weight: .heavy))
                    .id(n)
                    .transition(.scale(scale: 1.5).combined(with: .opacity))
            }
        }
    }

    // MARK: Spelen

    private var playingView: some View {
        ZStack {
            Theme.revealGradient.ignoresSafeArea()
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { register(.pass) }
                Color.clear.contentShape(Rectangle()).onTapGesture { register(.correct) }
            }
            VStack {
                HStack {
                    chip("Pas", symbol: "arrow.uturn.left")
                    Spacer()
                    Text(formatTime(game.remaining))
                        .font(.system(size: 28, weight: .heavy))
                        .monospacedDigit()
                        .padding(.horizontal, 18).padding(.vertical, 6)
                        .background(game.remaining <= 10 ? Theme.imposter : Color.white.opacity(0.18), in: Capsule())
                    Spacer()
                    chip("Goed", symbol: "checkmark")
                }
                Spacer()
                Text(game.current)
                    .font(.system(size: 88, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .lineLimit(game.current.fittingLineLimit)
                    .minimumScaleFactor(0.15)
                    .allowsTightening(true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 24)
                    .id(game.current)
                    .transition(.asymmetric(insertion: .scale(scale: 0.7).combined(with: .opacity), removal: .opacity))
                Spacer()
                HStack(spacing: 10) {
                    if cameraState == .recording {
                        HStack(spacing: 6) {
                            Circle().fill(.red).frame(width: 10, height: 10)
                            Text("REC").font(.system(size: 13, weight: .heavy))
                        }
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color.black.opacity(0.25), in: Capsule())
                    }
                    Text("Score: \(game.score)").font(.system(size: 17, weight: .bold)).opacity(0.85)
                }
            }
            .padding(20)
            .allowsHitTesting(false)
        }
    }

    private func chip(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 15, weight: .bold))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Color.white.opacity(0.18), in: Capsule())
    }

    private func flashOverlay(_ event: TiltEvent) -> some View {
        ZStack {
            (event == .correct ? Theme.green : Theme.orange).ignoresSafeArea()
            VStack(spacing: 8) {
                Image(systemName: event == .correct ? "checkmark.circle.fill" : "arrow.uturn.left.circle.fill")
                    .font(.system(size: 84, weight: .bold))
                Text(event == .correct ? "Goed!" : "Pas")
                    .font(.system(size: 76, weight: .heavy))
            }
            .foregroundStyle(event == .correct ? Theme.greenDark : .white)
        }
        .transition(.opacity)
    }

    // MARK: Resultaat

    private var resultsView: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 8) {
                    Text("🏆").font(.system(size: 40))
                    Text("\(game.score)")
                        .font(.system(size: 80, weight: .heavy))
                        .foregroundStyle(Theme.green)
                    Text(game.score == 1 ? "woord geraden" : "woorden geraden")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                    if newBest {
                        Text("Nieuw record!")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.orange)
                    }
                    Spacer(minLength: 6)
                    if cameraEnabled { videoStatus }
                    Button("Opnieuw") {
                        Haptics.medium()
                        resetRound()
                        game.restart()
                    }
                    .buttonStyle(BigButtonStyle())
                    Button("Andere categorie") { onExit() }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .frame(maxWidth: 280)

                ScrollView {
                    if game.results.isEmpty {
                        Text("Geen woorden gespeeld")
                            .foregroundStyle(Theme.muted)
                            .padding(.top, 30)
                    } else {
                        WebCard {
                            ForEach(Array(game.results.enumerated()), id: \.element.id) { index, result in
                                if index > 0 { RowDivider() }
                                HStack(spacing: 10) {
                                    Image(systemName: result.correct ? "checkmark" : "arrow.uturn.left")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(result.correct ? Theme.green : Theme.orange)
                                        .frame(width: 22)
                                    Text(result.word)
                                        .font(.system(size: 17, weight: .semibold))
                                        .fixedSize(horizontal: false, vertical: true)
                                        .foregroundStyle(result.correct ? .white : Theme.muted)
                                    Spacer()
                                }
                                .padding(14)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private var videoStatus: some View {
        VStack(spacing: 6) {
            if videoURL != nil {
                Button {
                    showVideo = true
                } label: {
                    Label("Bekijk filmpje", systemImage: "play.fill")
                }
                .buttonStyle(LightButtonStyle())
            }
            if cameraState == .recording {
                HStack(spacing: 8) {
                    ProgressView().tint(.white)
                    Text("Opname afronden…")
                }
            } else if composing {
                HStack(spacing: 8) {
                    ProgressView(value: overlayProgress).tint(Theme.green).frame(width: 90)
                    Text("Woorden toevoegen \(Int(overlayProgress * 100))%")
                }
            } else if let overlayError {
                Text("Filmpje zonder woorden: \(overlayError)").foregroundStyle(Theme.orange)
            } else if case .failed(let message) = cameraState {
                Text(message).foregroundStyle(Theme.orange)
            } else if overlayDone {
                Text("Met woorden in beeld ✓").foregroundStyle(Theme.green)
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .multilineTextAlignment(.center)
    }

    private var cameraStatusText: String {
        switch cameraState {
        case .idle: return "Camera starten…"
        case .ready, .recording, .finished: return "Camera neemt de ronde op"
        case .failed(let message): return message
        }
    }

    // MARK: Logica

    private func startCountdown() {
        Haptics.medium()
        game.phase = .countdown(3)
        AudioServicesPlaySystemSound(1104)
    }

    private func tick() {
        switch game.phase {
        case .countdown(let n):
            if n > 1 {
                game.phase = .countdown(n - 1)
                Haptics.medium()
                AudioServicesPlaySystemSound(1104)
            } else {
                game.phase = .playing
                events = [WordEvent(word: game.current, shownAt: Date())]
                if cameraEnabled {
                    let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
                    recorder.start(interfaceOrientation: scene?.interfaceOrientation ?? .landscapeRight)
                }
                Haptics.heavy()
                AudioServicesPlaySystemSound(1113)
            }
        case .playing:
            guard game.remaining > 0 else { return }
            game.remaining -= 1
            if game.remaining <= 5 && game.remaining > 0 {
                Haptics.tap()
                AudioServicesPlaySystemSound(1103)
            }
            if game.remaining == 0 {
                game.flash = nil
                game.phase = .finished
                roundEnd = Date()
                recorder.stop()
                newBest = game.saveBest()
                Haptics.warning()
                AudioServicesPlaySystemSound(1005)
            }
        default:
            break
        }
    }

    private func register(_ event: TiltEvent) {
        guard game.phase == .playing, game.flash == nil else { return }
        withAnimation(.easeOut(duration: 0.15)) { game.register(event) }
        if !events.isEmpty {
            events[events.count - 1].resultAt = Date()
            events[events.count - 1].correct = event == .correct
        }
        if event == .correct {
            Haptics.success()
            AudioServicesPlaySystemSound(1057)
        } else {
            Haptics.warning()
            AudioServicesPlaySystemSound(1053)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + VideoOverlayComposer.flashDuration) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { game.finishFlash() }
            if game.phase == .playing {
                events.append(WordEvent(word: game.current, shownAt: Date()))
            }
        }
    }

    private func makeVideo(from raw: URL) {
        // Het ruwe filmpje is meteen te bekijken; de woorden komen er daarna bij.
        videoURL = raw
        guard let start = recordingStart, !events.isEmpty else { return }
        composing = true
        overlayProgress = 0
        overlayError = nil
        let token = roundToken
        VideoOverlayComposer.compose(source: raw, events: events, recordingStart: start,
                                     roundEnd: roundEnd ?? Date(), categoryName: game.category.name,
                                     progress: { if token == roundToken { overlayProgress = $0 } }) { result in
            guard token == roundToken else { return }
            composing = false
            switch result {
            case .success(let url):
                videoURL = url
                overlayDone = true
            case .failure(let error):
                overlayError = error.localizedDescription
            }
        }
    }

    private func resetRound() {
        newBest = false
        roundToken = UUID()
        videoURL = nil
        composing = false
        overlayDone = false
        overlayError = nil
        events = []
        recordingStart = nil
        roundEnd = nil
    }
}

// MARK: - Filmpje terugkijken

struct VideoReplayView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var saveMessage: String?

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            if let player {
                VideoPlayer(player: player).ignoresSafeArea()
            }
            HStack(spacing: 10) {
                CloseButton(light: true) { dismiss() }
                Spacer()
                if let saveMessage {
                    Text(saveMessage)
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Color.black.opacity(0.5), in: Capsule())
                }
                Button {
                    CameraRecorder.saveToPhotos(url) { ok in
                        saveMessage = ok ? "Opgeslagen in Foto's" : "Geen toegang tot Foto's"
                    }
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 42, height: 42)
                        .background(Color.white.opacity(0.2), in: Circle())
                }
                .accessibilityLabel("Opslaan in Foto's")
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 42, height: 42)
                        .background(Color.white.opacity(0.2), in: Circle())
                }
                .accessibilityLabel("Delen")
            }
            .foregroundStyle(.white)
            .padding(16)
        }
        .onAppear {
            let p = AVPlayer(url: url)
            player = p
            p.play()
        }
        .onDisappear { player?.pause() }
    }
}
