import SwiftUI
import UIKit
import AudioToolbox

struct CharadesPlayView: View {
    @State private var game: CharadesGame
    let tiltEnabled: Bool
    let onExit: () -> Void

    @State private var detector = TiltDetector()
    @State private var newBest = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(game: CharadesGame, tiltEnabled: Bool, onExit: @escaping () -> Void) {
        _game = State(initialValue: game)
        self.tiltEnabled = tiltEnabled
        self.onExit = onExit
    }

    private var baseColor: Color { Color(hex: game.category.color) }

    var body: some View {
        ZStack {
            background
            switch game.phase {
            case .ready: readyView
            case .countdown(let n): countdownView(n)
            case .playing: playingView
            case .finished: resultsView
            }
            if let flash = game.flash { flashOverlay(flash) }
        }
        .statusBarHidden(game.phase != .finished)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            OrientationLock.set(.landscape)
            UIApplication.shared.isIdleTimerDisabled = true
            detector.onTilt = { event in
                guard tiltEnabled else { return }
                register(event)
            }
            detector.start()
        }
        .onDisappear {
            detector.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            OrientationLock.set(.portrait)
        }
        .onReceive(ticker) { _ in tick() }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: game.phase)
    }

    // MARK: Achtergrond

    @ViewBuilder
    private var background: some View {
        if game.phase == .finished {
            AppBackground()
        } else {
            LinearGradient(colors: [baseColor, baseColor.darker(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
        }
    }

    // MARK: Klaar

    private var readyView: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 14) {
                Text(game.category.emoji).font(.system(size: 64))
                Text(game.category.name)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                Text(tiltEnabled
                     ? "Houd de telefoon tegen je voorhoofd.\nKantel omlaag = goed, omhoog = overslaan."
                     : "Houd de telefoon tegen je voorhoofd.\nTik rechts = goed, links = overslaan.")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .opacity(0.9)
                Text("Tik om te starten")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 28).padding(.vertical, 14)
                    .background(.white, in: Capsule())
                    .foregroundStyle(baseColor.darker(0.2))
                    .padding(.top, 6)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { startCountdown() }

            CloseButton { onExit() }
                .padding(20)
        }
    }

    private func countdownView(_ n: Int) -> some View {
        Text("\(n)")
            .font(.system(size: 180, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .id(n)
            .transition(.scale(scale: 1.6).combined(with: .opacity))
    }

    // MARK: Spelen

    private var playingView: some View {
        ZStack {
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { register(.pass) }
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { register(.correct) }
            }
            VStack {
                HStack {
                    Label("Pas", systemImage: "arrow.uturn.left")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(.black.opacity(0.18), in: Capsule())
                    Spacer()
                    Text(formatTime(game.remaining))
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .padding(.horizontal, 16).padding(.vertical, 6)
                        .background(game.remaining <= 10 ? Theme.imposter : .black.opacity(0.2), in: Capsule())
                    Spacer()
                    Label("Goed", systemImage: "checkmark")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(.black.opacity(0.18), in: Capsule())
                }
                Spacer()
                Text(game.current)
                    .font(.system(size: 88, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.3)
                    .shadow(color: .black.opacity(0.2), radius: 6, y: 4)
                    .padding(.horizontal, 30)
                    .id(game.current)
                    .transition(.asymmetric(insertion: .scale(scale: 0.7).combined(with: .opacity), removal: .opacity))
                Spacer()
                Text("Score: \(game.score)")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(20)
            .allowsHitTesting(false)
        }
    }

    private func flashOverlay(_ event: TiltEvent) -> some View {
        ZStack {
            (event == .correct ? Theme.correct : Theme.pass).ignoresSafeArea()
            VStack(spacing: 8) {
                Image(systemName: event == .correct ? "checkmark.circle.fill" : "arrow.uturn.left.circle.fill")
                    .font(.system(size: 90, weight: .bold))
                Text(event == .correct ? "GOED!" : "PAS")
                    .font(.system(size: 80, weight: .black, design: .rounded))
            }
            .foregroundStyle(.white)
        }
        .transition(.opacity)
    }

    // MARK: Resultaat

    private var resultsView: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(spacing: 10) {
                Text(game.category.emoji).font(.system(size: 44))
                Text("\(game.score)")
                    .font(.system(size: 96, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.gold)
                Text(game.score == 1 ? "woord geraden" : "woorden geraden")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.secondaryText)
                if newBest {
                    Label("Nieuw record!", systemImage: "trophy.fill")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Theme.gold.opacity(0.25), in: Capsule())
                        .foregroundStyle(Theme.gold)
                }
                Spacer(minLength: 8)
                Button {
                    Haptics.medium()
                    newBest = false
                    game.restart()
                } label: {
                    Label("Opnieuw", systemImage: "arrow.clockwise")
                }
                .buttonStyle(BigButtonStyle(fill: AnyShapeStyle(Theme.charadesGradient), foreground: .white))
                Button("Andere categorie") { onExit() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .frame(maxWidth: 280)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(game.results) { result in
                        HStack {
                            Image(systemName: result.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(result.correct ? Theme.correct : Theme.pass)
                            Text(result.word)
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(result.correct ? .white : .white.opacity(0.55))
                            Spacer()
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(Theme.card.opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    if game.results.isEmpty {
                        Text("Geen woorden gespeeld")
                            .foregroundStyle(Theme.secondaryText)
                            .padding(.top, 30)
                    }
                }
            }
        }
        .padding(24)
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
        if event == .correct {
            Haptics.success()
            AudioServicesPlaySystemSound(1057)
        } else {
            Haptics.warning()
            AudioServicesPlaySystemSound(1053)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { game.finishFlash() }
        }
    }
}
