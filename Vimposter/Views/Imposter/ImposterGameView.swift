import SwiftUI

struct ImposterGameView: View {
    @Bindable var game: ImposterGame
    let onExit: () -> Void
    @State private var confirmExit = false

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                HStack {
                    CloseButton { confirmExit = true }
                    Spacer()
                    Text(headerTitle)
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Color.clear.frame(width: 38, height: 38)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)

                Group {
                    switch game.phase {
                    case .reveal(let index):
                        RevealCardView(game: game, index: index)
                            .id(index)
                            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                    removal: .move(edge: .leading).combined(with: .opacity)))
                    case .discussion:
                        DiscussionView(game: game)
                            .id("discussion\(game.round)")
                            .transition(.opacity)
                    case .vote:
                        VoteView(game: game).transition(.opacity)
                    case .eliminated(let id):
                        EliminatedView(game: game, playerID: id).transition(.scale.combined(with: .opacity))
                    case .finished(let imposterWins):
                        ImposterResultView(game: game, imposterWins: imposterWins, onExit: onExit)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: game.phase)
        .confirmationDialog("Spel stoppen?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Stoppen", role: .destructive) { onExit() }
            Button("Doorspelen", role: .cancel) {}
        }
    }

    private var headerTitle: String {
        switch game.phase {
        case .reveal(let index): return "Speler \(index + 1) van \(game.players.count)"
        case .discussion: return "Ronde \(game.round)"
        case .vote: return "Stemmen"
        case .eliminated: return "Uitgestemd"
        case .finished: return "Einde"
        }
    }
}

// MARK: - Onthullen

struct RevealCardView: View {
    let game: ImposterGame
    let index: Int
    @State private var revealed = false
    @State private var hasSeen = false

    private var player: GamePlayer { game.players[index] }

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                Text(revealed ? "Onthoud dit goed!" : "Geef de telefoon aan")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.secondaryText)
                Text(player.name)
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.horizontal, 20)

            ZStack {
                cardFront
                    .opacity(revealed ? 0 : 1)
                cardBack
                    .opacity(revealed ? 1 : 0)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
            .frame(maxWidth: 340)
            .frame(height: 420)
            .rotation3DEffect(.degrees(revealed ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .padding(.horizontal, 28)
            .onTapGesture { flip() }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(revealed ? "Verberg kaart" : "Toon je rol")

            Spacer(minLength: 0)

            Button {
                Haptics.medium()
                game.advanceReveal(from: index)
            } label: {
                Text(index + 1 < game.players.count ? "Verbergen & doorgeven" : "Iedereen heeft gekeken")
            }
            .buttonStyle(BigButtonStyle())
            .disabled(!hasSeen || revealed)
            .opacity(hasSeen && !revealed ? 1 : 0.35)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    private func flip() {
        Haptics.heavy()
        withAnimation(.spring(response: 0.55, dampingFraction: 0.75)) {
            revealed.toggle()
        }
        if revealed { hasSeen = true }
    }

    private var cardFront: some View {
        RoundedRectangle(cornerRadius: 34, style: .continuous)
            .fill(Theme.primaryGradient)
            .overlay(
                VStack(spacing: 18) {
                    Text(avatar(for: index)).font(.system(size: 90))
                    Text("Tik om je rol te zien")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 30))
                        .opacity(0.8)
                    Text("Zorg dat niemand meekijkt 👀")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .opacity(0.8)
                }
                .foregroundStyle(.white)
            )
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(.white.opacity(0.2), lineWidth: 2))
            .shadow(color: Theme.purple.opacity(0.5), radius: 24, y: 12)
    }

    @ViewBuilder
    private var cardBack: some View {
        let role = player.role
        RoundedRectangle(cornerRadius: 34, style: .continuous)
            .fill(role == .civilian ? AnyShapeStyle(LinearGradient(colors: [Color(hex: "#1FA67A"), Color(hex: "#0F6E68")], startPoint: .topLeading, endPoint: .bottomTrailing))
                  : role == .imposter ? AnyShapeStyle(Theme.imposterGradient)
                  : AnyShapeStyle(LinearGradient(colors: [Color(hex: "#6B7280"), Color(hex: "#374151")], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(
                VStack(spacing: 14) {
                    switch role {
                    case .civilian:
                        Text(game.category.emoji).font(.system(size: 64))
                        Text("Het geheime woord is")
                            .font(.system(size: 17, weight: .semibold, design: .rounded)).opacity(0.85)
                        Text(game.secret.word)
                            .font(.system(size: 44, weight: .black, design: .rounded))
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(0.4)
                        Text(game.category.name)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.white.opacity(0.2), in: Capsule())
                    case .imposter:
                        Text("🕵️").font(.system(size: 72))
                        Text("Jij bent de")
                            .font(.system(size: 18, weight: .semibold, design: .rounded)).opacity(0.85)
                        Text("IMPOSTER")
                            .font(.system(size: 46, weight: .black, design: .rounded))
                            .minimumScaleFactor(0.5)
                        if game.hintsEnabled, let hint = game.hints[player.id] {
                            VStack(spacing: 4) {
                                Text("💡 Hint").font(.system(size: 14, weight: .heavy, design: .rounded)).opacity(0.85)
                                Text(hint)
                                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                                    .multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.5)
                            }
                            .padding(.horizontal, 18).padding(.vertical, 10)
                            .background(.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            Text("Doe alsof je het woord kent!")
                                .font(.system(size: 17, weight: .semibold, design: .rounded))
                        }
                    case .mrWhite:
                        Text("👻").font(.system(size: 72))
                        Text("Jij bent")
                            .font(.system(size: 18, weight: .semibold, design: .rounded)).opacity(0.85)
                        Text("MR. WHITE")
                            .font(.system(size: 44, weight: .black, design: .rounded))
                            .minimumScaleFactor(0.5)
                        Text("Je krijgt niets. Luister goed en bluf je erdoorheen!")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.center)
                    }
                    Text("Tik om te verbergen")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .opacity(0.7)
                        .padding(.top, 8)
                }
                .foregroundStyle(.white)
                .padding(24)
            )
            .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).stroke(.white.opacity(0.2), lineWidth: 2))
            .shadow(color: (role == .imposter ? Theme.imposter : Theme.civilian).opacity(0.45), radius: 24, y: 12)
    }
}

// MARK: - Discussie

struct DiscussionView: View {
    let game: ImposterGame
    @State private var remaining: Int = 0
    @State private var running = true
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                Text(game.round == 1 ? "🎤 \(game.startingPlayer) begint!" : "🗣️ Nieuwe ronde")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)
                Text("Zeg om de beurt één woord dat bij het geheime woord past.")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)

            ZStack {
                Circle().stroke(Color.white.opacity(0.1), lineWidth: 18)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(remaining <= 10 ? Theme.imposter : Theme.civilian,
                            style: StrokeStyle(lineWidth: 18, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: remaining)
                VStack(spacing: 4) {
                    Text(formatTime(remaining))
                        .font(.system(size: 64, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                    Text(remaining == 0 ? "Tijd is om!" : running ? "Discussiëren" : "Gepauzeerd")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(width: 260, height: 260)

            HStack(spacing: 14) {
                Button {
                    Haptics.tap()
                    running.toggle()
                } label: {
                    Label(running ? "Pauze" : "Verder", systemImage: running ? "pause.fill" : "play.fill")
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    Haptics.tap()
                    remaining = min(remaining + 30, 30 * 60)
                } label: {
                    Label("+30 s", systemImage: "plus")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 0)

            Button {
                Haptics.medium()
                game.phase = .vote
            } label: {
                Label("Naar stemmen", systemImage: "hand.raised.fill")
            }
            .buttonStyle(BigButtonStyle(fill: AnyShapeStyle(Theme.imposterGradient)))
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .onAppear { remaining = game.timerSeconds }
        .onReceive(ticker) { _ in
            guard running, remaining > 0 else { return }
            withAnimation { remaining -= 1 }
            if remaining <= 5 && remaining > 0 { Haptics.tap() }
            if remaining == 0 { Haptics.warning() }
        }
    }

    private var progress: CGFloat {
        guard game.timerSeconds > 0 else { return 0 }
        return CGFloat(remaining) / CGFloat(game.timerSeconds)
    }
}

// MARK: - Stemmen

struct VoteView: View {
    let game: ImposterGame
    @State private var selected: UUID?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text("Wie is de imposter?")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                Text("Stem samen en kies één speler")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.top, 8)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Array(game.players.enumerated()), id: \.element.id) { index, player in
                        let isSelected = selected == player.id
                        Button {
                            Haptics.tap()
                            selected = player.id
                        } label: {
                            VStack(spacing: 8) {
                                Text(avatar(for: index))
                                    .font(.system(size: 40))
                                    .frame(width: 66, height: 66)
                                    .background(avatarColor(for: index).opacity(0.35), in: Circle())
                                Text(player.name)
                                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                if player.eliminated {
                                    Text(player.role.title)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .foregroundStyle(Theme.secondaryText)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(isSelected ? Theme.imposter.opacity(0.35) : Theme.card.opacity(0.85),
                                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(isSelected ? Theme.imposter : Theme.cardStroke, lineWidth: isSelected ? 3 : 1))
                            .foregroundStyle(.white)
                            .opacity(player.eliminated ? 0.35 : 1)
                            .overlay {
                                if player.eliminated {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 50, weight: .black))
                                        .foregroundStyle(Theme.imposter.opacity(0.8))
                                }
                            }
                        }
                        .buttonStyle(PressableStyle())
                        .disabled(player.eliminated)
                    }
                }
                .padding(.horizontal, 20)
            }

            HStack(spacing: 12) {
                Button("Terug") { game.phase = .discussion }
                    .buttonStyle(SecondaryButtonStyle())
                    .frame(width: 110)
                Button {
                    guard let selected else { return }
                    Haptics.heavy()
                    game.eliminate(selected)
                } label: {
                    Text("Wegstemmen")
                }
                .buttonStyle(BigButtonStyle(fill: AnyShapeStyle(Theme.imposterGradient)))
                .disabled(selected == nil)
                .opacity(selected == nil ? 0.4 : 1)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Uitgestemd

struct EliminatedView: View {
    let game: ImposterGame
    let playerID: UUID
    @State private var show = false

    var body: some View {
        let player = game.player(playerID)
        let role = player?.role ?? .civilian
        VStack(spacing: 22) {
            Spacer(minLength: 0)
            Text(role == .civilian ? "😬" : "🎯")
                .font(.system(size: 96))
                .scaleEffect(show ? 1 : 0.3)
            Text(player?.name ?? "")
                .font(.system(size: 38, weight: .black, design: .rounded))
            Text(role == .civilian ? "was GEEN imposter" : "was \(role == .imposter ? "de IMPOSTER" : "MR. WHITE")!")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(role == .civilian ? Theme.gold : Theme.civilian)
                .multilineTextAlignment(.center)
                .opacity(show ? 1 : 0)

            if role != .civilian {
                VStack(spacing: 10) {
                    Text("\(player?.name ?? "") mag nu nog het geheime woord raden.")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                    Text("Raadt \(role == .imposter ? "de imposter" : "Mr. White") het woord, dan wint die alsnog!")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 30)
            }
            Spacer(minLength: 0)

            VStack(spacing: 12) {
                if role != .civilian {
                    HStack(spacing: 12) {
                        Button("❌ Fout geraden") {
                            Haptics.tap()
                            game.continueAfterElimination()
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        Button("✅ Goed geraden") {
                            Haptics.success()
                            game.imposterGuessed(correct: true)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                } else {
                    Button(game.outcome == nil ? "Volgende ronde" : "Bekijk resultaat") {
                        Haptics.medium()
                        game.continueAfterElimination()
                    }
                    .buttonStyle(BigButtonStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .onAppear {
            role == .civilian ? Haptics.error() : Haptics.success()
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15)) { show = true }
        }
    }
}

// MARK: - Resultaat

struct ImposterResultView: View {
    let game: ImposterGame
    let imposterWins: Bool
    let onExit: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text(imposterWins ? "🕵️" : "🎉")
                    .font(.system(size: 96))
                    .padding(.top, 20)
                Text(imposterWins ? "Imposters winnen!" : "Burgers winnen!")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(imposterWins ? Theme.imposter : Theme.civilian)

                VStack(spacing: 6) {
                    Text("Het geheime woord was")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.secondaryText)
                    Text("\(game.category.emoji) \(game.secret.word)")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .multilineTextAlignment(.center)
                    if game.hintsEnabled {
                        Text("Hint: \(game.secret.hint)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .frame(maxWidth: .infinity)
                .cardStyle()

                VStack(spacing: 8) {
                    ForEach(Array(game.players.enumerated()), id: \.element.id) { index, player in
                        HStack(spacing: 12) {
                            Text(avatar(for: index))
                                .font(.system(size: 22))
                                .frame(width: 40, height: 40)
                                .background(avatarColor(for: index).opacity(0.35), in: Circle())
                            Text(player.name)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .strikethrough(player.eliminated)
                            Spacer()
                            Text(player.role.title)
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(color(for: player.role).opacity(0.3), in: Capsule())
                                .foregroundStyle(color(for: player.role))
                        }
                    }
                }
                .cardStyle()

                Button {
                    onExit()
                } label: {
                    Label("Nieuw spel", systemImage: "arrow.clockwise")
                }
                .buttonStyle(BigButtonStyle(fill: AnyShapeStyle(Theme.imposterGradient)))
                .padding(.top, 6)
            }
            .padding(20)
        }
        .onAppear { Haptics.success() }
    }

    private func color(for role: ImposterRole) -> Color {
        switch role {
        case .civilian: return Theme.civilian
        case .imposter: return Theme.imposter
        case .mrWhite: return .white
        }
    }
}
