import SwiftUI

struct ImposterGameView: View {
    @Bindable var match: ImposterMatch
    let onExit: () -> Void
    @State private var confirmExit = false

    var body: some View {
        ZStack {
            switch match.screen {
            case .reveal:
                RevealHatchView(match: match, onClose: { confirmExit = true })
                    .id("reveal-\(match.round)-\(match.revealIndex)")
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
            case .countdown:
                CountdownView(match: match, onClose: { confirmExit = true }).transition(.opacity)
            case .discussion:
                DiscussionView(match: match, onClose: { confirmExit = true }).transition(.opacity)
            case .voting:
                VotingView(match: match, onClose: { confirmExit = true }).transition(.opacity)
            case .suspense:
                SuspenseView(match: match).transition(.opacity)
            case .result:
                ResultView(match: match, onClose: { confirmExit = true })
                    .id(resultID)
                    .transition(.opacity)
            case .leaderboard:
                LeaderboardView(match: match, onClose: { confirmExit = true }, onFinish: onExit)
                    .transition(.move(edge: .bottom))
            }
        }
        .foregroundStyle(.white)
        .animation(.easeInOut(duration: 0.3), value: match.screen)
        .animation(.easeInOut(duration: 0.3), value: match.revealIndex)
        .confirmationDialog("Spel stoppen?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Stoppen", role: .destructive) { onExit() }
            Button("Doorspelen", role: .cancel) {}
        }
    }

    private var resultID: String {
        switch match.lastResult {
        case .mrWhitePending: return "pending"
        case .mrWhiteWin: return "mrwhite"
        case .continueGame: return "continue"
        case .gameOver: return "over"
        case nil: return "none"
        }
    }
}

// MARK: - Kop met ✕ en ?

private struct StageHeader: View {
    var title: String? = nil
    var warn = false
    let onClose: () -> Void
    @State private var showRules = false

    var body: some View {
        HStack {
            CloseButton(light: true, action: onClose)
            Spacer()
            if let title {
                Text(title).font(.system(size: 16, weight: .bold)).opacity(0.85)
            }
            Spacer()
            CloseButton(symbol: warn ? "exclamationmark" : "questionmark", light: true) { showRules = true }
        }
        .sheet(isPresented: $showRules) { RulesView() }
    }
}

private struct StageTitle: View {
    let emoji: String
    let title: String
    var description: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            Text(emoji).font(.system(size: 64))
            Text(title).font(.system(size: 26, weight: .heavy)).multilineTextAlignment(.center)
            if let description {
                Text(description)
                    .font(.system(size: 16))
                    .opacity(0.92)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct StageScreen<Content: View, Foot: View>: View {
    var background: LinearGradient = Theme.stageGradient
    @ViewBuilder var content: () -> Content
    @ViewBuilder var foot: () -> Foot

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            VStack(spacing: 14) {
                content()
                Spacer(minLength: 0)
                VStack(spacing: 10) { foot() }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Onthullen met een luik

private struct RevealHatchView: View {
    let match: ImposterMatch
    let onClose: () -> Void

    /// Hoogste stand van het luik (bij omhoog schuiven); het woord staat daar net onder.
    private let minFraction: CGFloat = 0.38
    /// Ruimte onder het luik in rust voor "Doorgeven aan de volgende speler" en de knop.
    private let footerSpace: CGFloat = 128

    @State private var dragOffset: CGFloat = 0
    @State private var seen = false

    private var player: RoundPlayer { match.currentRevealPlayer }

    var body: some View {
        GeometryReader { geo in
            let fullHeight = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let minHeight = fullHeight * minFraction
            let restHeight = max(minHeight + 120, fullHeight - geo.safeAreaInsets.bottom - footerSpace)
            let height = min(restHeight, max(minHeight, restHeight + dragOffset))
            ZStack(alignment: .top) {
                Theme.bg

                // Onder het luik: de rol
                // Midden in de ruimte tussen het opgeschoven luik en de doorgeef-tekst
                roleView
                    .frame(maxWidth: .infinity)
                    .frame(height: max(120, restHeight - minHeight))
                    .padding(.top, minHeight)
                    .padding(.horizontal, 20)
                    .opacity(height < restHeight - 30 ? 1 : 0)

                // Het luik
                hatch(topInset: geo.safeAreaInsets.top)
                    .frame(height: height)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                dragOffset = min(0, value.translation.height)
                                let current = max(minHeight, restHeight + dragOffset)
                                if current <= (restHeight + minHeight) / 2 && !seen {
                                    seen = true
                                    Haptics.heavy()
                                }
                            }
                            .onEnded { _ in
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { dragOffset = 0 }
                            }
                    )

                // Doorgeven
                if seen {
                    VStack(spacing: 10) {
                        Spacer()
                        Text("Doorgeven aan de volgende speler")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.muted)
                        Button("Volgende") {
                            Haptics.medium()
                            match.nextReveal()
                        }
                        .buttonStyle(BigButtonStyle())
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, geo.safeAreaInsets.bottom + 12)
                    .transition(.opacity)
                }
            }
            .ignoresSafeArea()
        }
        .animation(.easeInOut(duration: 0.2), value: seen)
    }

    private func hatch(topInset: CGFloat) -> some View {
        VStack(spacing: 10) {
            HStack {
                CloseButton(light: true, action: onClose)
                Spacer()
                Text(player.name).font(.system(size: 16, weight: .bold)).opacity(0.85)
                Spacer()
                Text("\(match.revealIndex + 1)/\(match.roundPlayers.count)")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 42, height: 42)
                    .background(Color.white.opacity(0.18), in: Circle())
            }
            Text(player.name)
                .font(.system(size: 42, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.top, 10)
            Text("🕵️‍♂️")
                .font(.system(size: 170))
                .frame(maxHeight: .infinity)
            if !seen {
                Text("Sleep het luik omhoog om je woord te onthullen. Zorg ervoor dat niemand anders het ziet. 👀")
                    .font(.system(size: 16, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .padding(.bottom, 4)
            }
            Capsule().fill(Color.white.opacity(0.5)).frame(width: 46, height: 5)
        }
        .padding(.top, topInset + 8)
        .padding(.horizontal, 20)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .background(Theme.revealGradient)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous))
        .contentShape(Rectangle())
        .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
    }

    @ViewBuilder
    private var roleView: some View {
        let secret = match.usesSecretRoles
        VStack(spacing: 10) {
            switch player.role {
            case .burger:
                if !secret { roleLabel(.burger, color: Theme.burger) }
                wordLine("Jouw woord is:", match.word.word)
            case .imposter:
                if secret {
                    // Mysterieus/Chaos: de Imposter weet het zelf niet en krijgt een verwant woord.
                    wordLine("Jouw woord is:", match.word.hint)
                } else {
                    roleLabel(.imposter, color: Theme.imposter)
                    if match.config.hint {
                        wordLine("Jouw hint is:", match.word.hint)
                    } else {
                        Text("Je hebt geen woord.").font(.system(size: 26, weight: .bold))
                    }
                }
            case .mrWhite:
                roleLabel(.mrWhite, color: Theme.mrWhite)
                Text("Je hebt geen woord.").font(.system(size: 26, weight: .bold))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func roleLabel(_ role: ImposterRole, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(role.icon).font(.system(size: 90))
            Text(role.title).font(.system(size: 56, weight: .heavy)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.5)
        }
    }

    private func wordLine(_ label: String, _ word: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.system(size: 24, weight: .bold))
            Text("\"\(word)\"")
                .font(.system(size: 44, weight: .heavy))
                .multilineTextAlignment(.center)
                .lineLimit(word.fittingLineLimit)
                .minimumScaleFactor(0.3)
        }
    }
}

// MARK: - Aftellen

private struct CountdownView: View {
    let match: ImposterMatch
    let onClose: () -> Void
    @State private var count = 3
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        StageScreen {
            StageHeader(onClose: onClose)
            Spacer()
            Text("\(match.starterName) begint")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.orange)
            Text("Maak je klaar!").font(.system(size: 20, weight: .bold))
            Text("\(count)")
                .font(.system(size: 144, weight: .heavy))
                .contentTransition(.numericText(countsDown: true))
                .id(count)
                .transition(.scale(scale: 1.4).combined(with: .opacity))
            Spacer()
        } foot: { EmptyView() }
        .onAppear { Haptics.medium() }
        .onReceive(ticker) { _ in
            if count > 1 {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { count -= 1 }
                Haptics.medium()
            } else {
                Haptics.heavy()
                match.screen = .discussion
            }
        }
    }
}

// MARK: - Discussie

private struct DiscussionView: View {
    let match: ImposterMatch
    let onClose: () -> Void
    @State private var running = true
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        StageScreen {
            StageHeader(onClose: onClose)
            StageTitle(emoji: "💬", title: "Discussie",
                       description: "Eén voor één zeggen de spelers een woord of zin die verband houdt met het geheime woord.")
            Text("\(match.starterName) begint")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.orange)
            Button {
                Haptics.tap()
                running.toggle()
            } label: {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.16), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: remaining)
                    Circle().fill(Theme.purple).padding(10)
                    VStack(spacing: 2) {
                        Text(formatTime(remaining))
                            .font(.system(size: 54, weight: .heavy))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                        if !running && remaining > 0 {
                            Text("Gepauzeerd").font(.system(size: 14, weight: .bold)).opacity(0.8)
                        } else if remaining == 0 {
                            Text("Tijd is om!").font(.system(size: 14, weight: .bold)).opacity(0.8)
                        }
                    }
                }
                .frame(width: 240, height: 240)
            }
            .buttonStyle(PressableStyle())
            .padding(.top, 8)
            Text("Stop de timer wanneer je klaar bent om te stemmen. Tik op de timer om te pauzeren.")
                .font(.system(size: 15))
                .opacity(0.92)
                .multilineTextAlignment(.center)
        } foot: {
            Button("Stemmen") {
                Haptics.medium()
                match.screen = .voting
            }
            .buttonStyle(BigButtonStyle())
        }
        .onReceive(ticker) { _ in
            guard running, remaining > 0 else { return }
            withAnimation { match.discussionRemaining -= 1 }
            if remaining <= 5 && remaining > 0 { Haptics.tap() }
            if remaining == 0 { Haptics.warning() }
        }
    }

    private var remaining: Int { match.discussionRemaining }

    private var progress: CGFloat {
        guard match.config.duration > 0 else { return 0 }
        return CGFloat(remaining) / CGFloat(match.config.duration)
    }
}

// MARK: - Stemmen

private struct VotingView: View {
    let match: ImposterMatch
    let onClose: () -> Void
    @State private var selected: String?
    private var selectedName: String? {
        match.alivePlayers.first { $0.id == selected }?.name
    }
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        StageScreen {
            StageHeader(onClose: onClose)
            StageTitle(emoji: "🗳️", title: "Tijd om te Stemmen",
                       description: "Bespreek het als groep en kies wie je wilt elimineren.")
            Text("Wie denk je dat de Imposter is?")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.orange)
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(match.alivePlayers) { player in
                        let isSelected = selected == player.id
                        Button {
                            Haptics.tap()
                            selected = isSelected ? nil : player.id
                        } label: {
                            VStack(spacing: 10) {
                                PlayerAvatar(player: player.player, size: 56)
                                Text(player.name)
                                    .font(.system(size: 17, weight: .bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.4)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .padding(.horizontal, 12)
                            .background(Color.white.opacity(isSelected ? 0.26 : 0.1),
                                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(isSelected ? Theme.green : Color.white.opacity(0.28), lineWidth: isSelected ? 4 : 2))
                            .overlay(alignment: .topTrailing) {
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .heavy))
                                        .foregroundStyle(Theme.greenDark)
                                        .frame(width: 26, height: 26)
                                        .background(Theme.green, in: Circle())
                                        .padding(8)
                                }
                            }
                            .scaleEffect(isSelected ? 1.03 : 1)
                            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isSelected)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
            }
        } foot: {
            VStack(spacing: 10) {
                Button(selectedName.map { "Stem op \($0)" } ?? "Kies een speler") {
                    guard let selected else { return }
                    Haptics.heavy()
                    match.castVote(selected)
                }
                .buttonStyle(BigButtonStyle())
                .disabled(selected == nil)
                .opacity(selected == nil ? 0.5 : 1)
                Button("Terug naar de discussie") { match.screen = .discussion }
                    .buttonStyle(LightButtonStyle())
            }
        }
    }
}

// MARK: - Spanning

private struct SuspenseView: View {
    let match: ImposterMatch
    @State private var revealed = false
    @State private var peek = false
    @State private var done = false

    private var eliminated: RoundPlayer? {
        switch match.lastResult {
        case .continueGame(let p), .mrWhitePending(let p): return p
        case .gameOver(_, let p): return p
        default: return nil
        }
    }

    var body: some View {
        ZStack {
            Theme.stageGradient.ignoresSafeArea()
            VStack(spacing: 20) {
                if !revealed {
                    Text("👀")
                        .font(.system(size: 96))
                        .offset(x: peek ? 10 : -10)
                        .scaleEffect(peek ? 1.08 : 1)
                    Text("De stemmen worden geteld…").font(.system(size: 24, weight: .heavy))
                } else if let eliminated {
                    PlayerAvatar(player: eliminated.player, size: 110)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                    Text("\(eliminated.name) gaat eruit!")
                        .font(.system(size: 26, weight: .heavy))
                        .multilineTextAlignment(.center)
                }
            }
            .padding(24)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) { peek = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { revealed = true }
                Haptics.heavy()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2, execute: finish)
        }
    }

    private func finish() {
        guard !done else { return }
        done = true
        match.screen = .result
    }
}

// MARK: - Uitslag

private struct SummaryCard: View {
    let rows: [(String, String)]
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Rectangle().fill(Color.white.opacity(0.2)).frame(height: 1).padding(.vertical, 14)
                }
                Text(row.0).font(.system(size: 14)).opacity(0.7)
                Text(row.1).font(.system(size: 21, weight: .heavy)).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct ResultView: View {
    let match: ImposterMatch
    let onClose: () -> Void
    @State private var guess = ""

    var body: some View {
        switch match.lastResult {
        case .mrWhitePending:
            StageScreen {
                StageHeader(onClose: onClose)
                StageTitle(emoji: "🤵", title: "Je hebt Mr. White te pakken!",
                           description: "Als hij het woord raadt, wint hij. Zo niet, dan gaat het spel verder.")
                TextField("", text: $guess, prompt: Text("Typ je antwoord").foregroundStyle(.white.opacity(0.7)))
                    .multilineTextAlignment(.center)
                    .font(.system(size: 17))
                    .padding(.vertical, 16)
                    .padding(.horizontal, 20)
                    .background(Color.white.opacity(0.16), in: Capsule())
                    .autocorrectionDisabled()
                    .submitLabel(.done)
            } foot: {
                Button("Raden") { match.mrWhiteGuess(guess) }.buttonStyle(BigButtonStyle())
                Button("Ik ken het woord niet") { match.mrWhiteGuess("") }.buttonStyle(LightButtonStyle())
            }

        case .mrWhiteWin:
            StageScreen(background: Theme.outcomeOrange) {
                StageHeader(warn: true, onClose: onClose)
                StageTitle(emoji: "🤵", title: "Mr. White wint!", description: "Hij raadde het geheime woord. Spel voorbij!")
                SummaryCard(rows: [("Geheim woord", match.word.word),
                                   ("Mr. White", names(.mrWhite))])
            } foot: { continueButton("Doorgaan") }
            .overlay(ConfettiView().allowsHitTesting(false))

        case .continueGame(let eliminated):
            let wasBurger = eliminated.role == .burger
            StageScreen {
                StageHeader(onClose: onClose)
                StageTitle(emoji: wasBurger ? "🙍‍♀️" : (eliminated.role == .mrWhite ? "🤵" : "🕵️"),
                           title: wasBurger ? "Verkeerde gok!" : (eliminated.role == .mrWhite ? "Mr. White is eruit!" : "Je hebt de Imposter te pakken!"),
                           description: wasBurger ? "Je hebt een Burger uitgeschakeld." : "Nog niet alle Imposters zijn gevangen.")
                SummaryCard(rows: [(wasBurger ? "Burger geëlimineerd" : "\(eliminated.role.title) geëlimineerd", eliminated.name)])
                Text(wasBurger ? "Ga zo door. De Imposter is nog steeds onder jullie!" : "Blijf spelen om alle Imposters te vinden!")
                    .font(.system(size: 16))
                    .opacity(0.92)
                    .multilineTextAlignment(.center)
            } foot: { continueButton("Verder spelen") }

        case .gameOver(let winner, _):
            let burgersWin = winner == .burgers
            let multiple = match.players(with: .imposter).count > 1
            StageScreen(background: burgersWin ? Theme.outcomeBlue : Theme.outcomeOrange) {
                StageHeader(warn: true, onClose: onClose)
                StageTitle(emoji: burgersWin ? "🎉" : "🕵️",
                           title: burgersWin ? (multiple ? "Je hebt alle Imposters te pakken!" : "Je hebt de Imposter te pakken!")
                                             : (multiple ? "De Imposters winnen!" : "De Imposter wint!"),
                           description: burgersWin ? "Overwinning! Burgers winnen." : "Er zijn te weinig Burgers over. De Imposters winnen.")
                SummaryCard(rows: summaryRows(multiple: multiple))
            } foot: { continueButton("Doorgaan") }
            .overlay(ConfettiView().allowsHitTesting(false))

        case nil:
            Color.clear
        }
    }

    private func names(_ role: ImposterRole) -> String {
        let list = match.players(with: role).map(\.name)
        return list.isEmpty ? "Geen" : list.joined(separator: ", ")
    }

    private func summaryRows(multiple: Bool) -> [(String, String)] {
        var rows = [("Geheim woord", match.word.word)]
        if match.usesSecretRoles { rows.append(("Woord van de Imposter", match.word.hint)) }
        rows.append((multiple ? "Imposters" : "Imposter", names(.imposter)))
        if !match.players(with: .mrWhite).isEmpty { rows.append(("Mr. White", names(.mrWhite))) }
        return rows
    }

    private func continueButton(_ title: String) -> some View {
        Button(title) {
            Haptics.medium()
            match.continueAfterResult()
        }
        .buttonStyle(BigButtonStyle())
    }
}

// MARK: - Ranglijst

private struct LeaderboardView: View {
    let match: ImposterMatch
    let onClose: () -> Void
    let onFinish: () -> Void

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    CloseButton(symbol: "arrow.left", action: onClose)
                    Spacer()
                }
                PanelTitle(emoji: "🏆", title: "Ranglijst",
                           subtitle: match.roundsLeft > 0 ? "Nog \(match.roundsLeft) \(match.roundsLeft == 1 ? "ronde" : "rondes")" : "Laatste ronde gespeeld")
                ScrollView {
                    WebCard {
                        ForEach(Array(match.leaderboard.enumerated()), id: \.offset) { index, entry in
                            if index > 0 { RowDivider() }
                            HStack(spacing: 10) {
                                if match.roundsLeft == 0 && index == 0 && entry.score > 0 {
                                    Text("👑").font(.system(size: 20))
                                }
                                PlayerAvatar(player: entry.player, size: 32)
                                Text(entry.player.name).font(.system(size: 17, weight: .semibold))
                                Spacer()
                                Text("\(entry.score)").foregroundStyle(Theme.muted).font(.system(size: 17, weight: .semibold))
                            }
                            .padding(16)
                        }
                    }
                }
                Button(match.roundsLeft > 0 ? "Doorgaan" : "Terug naar start") {
                    Haptics.medium()
                    if match.nextRound() { onFinish() }
                }
                .buttonStyle(BigButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Confetti

struct ConfettiView: View {
    private struct Piece {
        let x: CGFloat, delay: Double, speed: CGFloat, drift: CGFloat, size: CGFloat, spin: Double, color: Color
    }
    private static let colors: [Color] = ["#22C55E", "#F59E0B", "#3B82F6", "#EC4899", "#A855F7", "#FACC15"].map { Color(hex: $0) }
    @State private var pieces: [Piece] = (0..<140).map { _ in
        Piece(x: .random(in: 0...1), delay: .random(in: 0...0.8), speed: .random(in: 0.25...0.45),
              drift: .random(in: -0.15...0.15), size: .random(in: 6...12), spin: .random(in: -480...480),
              color: ConfettiView.colors.randomElement()!)
    }
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t < 5 else { return }
                for piece in pieces {
                    let local = t - piece.delay
                    guard local > 0 else { continue }
                    let y = -20 + CGFloat(local) * piece.speed * size.height
                    guard y < size.height + 20 else { continue }
                    let x = piece.x * size.width + CGFloat(local) * piece.drift * size.width
                    var ctx = context
                    ctx.translateBy(x: x, y: y)
                    ctx.rotate(by: .degrees(piece.spin * local))
                    ctx.fill(Path(CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)),
                             with: .color(piece.color))
                }
            }
        }
        .ignoresSafeArea()
        .onAppear { start = Date() }
    }
}
