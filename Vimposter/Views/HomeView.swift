import SwiftUI

private enum Game: String, CaseIterable, Identifiable {
    case imposter, charades
    var id: String { rawValue }
    var name: String { self == .imposter ? "Imposter" : "Charades" }
    var emoji: String { self == .imposter ? "🕵️" : "🎭" }
    var subtitle: String { self == .imposter ? "Vind de spion" : "Raad het woord" }
    var players: String { self == .imposter ? "3 - 24 spelers" : "2+ spelers" }
}

struct HomeView: View {
    @AppStorage("home.game") private var selectedRaw = Game.imposter.rawValue
    @State private var showImposter = false
    @State private var showCharades = false
    @State private var showRules = false

    private var selected: Game { Game(rawValue: selectedRaw) ?? .imposter }
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    CloseButton(symbol: "questionmark") { showRules = true }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ScrollView {
                    VStack(spacing: 14) {
                        PanelTitle(emoji: "📱", title: "Vimposter", subtitle: "Spellen")
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Game.allCases) { game in gameCard(game) }
                        }
                        Text("Over dit spel").font(.system(size: 15)).foregroundStyle(Theme.muted).padding(.top, 4)
                        WebCard {
                            CardRow(icon: "👥", title: "Spelers") { Text(selected.players).foregroundStyle(Theme.muted) }
                            RowDivider()
                            CardRow(icon: "🗂️", title: "Pakketten") {
                                Text("\(packCount) pakketten").foregroundStyle(Theme.muted)
                            }
                            RowDivider()
                            CardRow(icon: "📝", title: "Woorden") {
                                Text("\(wordCount)").foregroundStyle(Theme.muted)
                            }
                            RowDivider()
                            CardRow(icon: "📴", title: "Offline") {
                                Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.green)
                            }
                        }
                        Button("Spelregels") { showRules = true }
                            .buttonStyle(SecondaryButtonStyle())
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }

                Button("Spel kiezen") {
                    Haptics.medium()
                    if selected == .imposter { showImposter = true } else { showCharades = true }
                }
                .buttonStyle(BigButtonStyle())
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
        }
        .foregroundStyle(.white)
        .fullScreenCover(isPresented: $showImposter) { ImposterSetupView() }
        .fullScreenCover(isPresented: $showCharades) { CharadesHomeView() }
        .sheet(isPresented: $showRules) { RulesView() }
    }

    private var packCount: Int {
        selected == .imposter ? WordData.imposterCategories.count : WordData.charadesCategories.count
    }

    private var wordCount: Int {
        selected == .imposter
            ? WordData.imposterCategories.reduce(0) { $0 + $1.words.count }
            : WordData.charadesCategories.reduce(0) { $0 + $1.words.count }
    }

    private func gameCard(_ game: Game) -> some View {
        let isSelected = game == selected
        return Button {
            Haptics.tap()
            if isSelected {
                if game == .imposter { showImposter = true } else { showCharades = true }
            } else {
                selectedRaw = game.rawValue
            }
        } label: {
            VStack(spacing: 8) {
                Text(game.emoji).font(.system(size: 48))
                Text(game.name).font(.system(size: 17, weight: .bold))
                Text(game.subtitle).font(.system(size: 13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 18)
            .padding(.bottom, 14)
            .background(isSelected ? Theme.greenSelected : Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isSelected ? Theme.green : Theme.line, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                ZStack {
                    Circle().stroke(isSelected ? Theme.green : Theme.line, lineWidth: 2)
                    if isSelected {
                        Circle().fill(Theme.green)
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Theme.greenDark)
                    }
                }
                .frame(width: 22, height: 22)
                .padding(10)
            }
            .foregroundStyle(.white)
        }
        .buttonStyle(PressableStyle())
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    CloseButton { dismiss() }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                ScrollView {
                    VStack(spacing: 14) {
                        PanelTitle(emoji: "📖", title: "Spelregels")
                        section(emoji: "🕵️", title: "Imposter", lines: [
                            "Iedereen schuift om de beurt het luik omhoog en bekijkt in het geheim zijn woord.",
                            "Klassiek: de Imposter heeft geen woord, eventueel wel een hint.",
                            "Mysterieus: de Imposter krijgt een verwant woord en weet zelf niet dat hij de Imposter is. Mr. White krijgt niets.",
                            "Chaos: zoals Mysterieus, maar het aantal Imposters en Mr. Whites is elke ronde een verrassing.",
                            "Om de beurt zegt iedereen één woord of zin die bij het geheime woord past. Daarna stemmen jullie wie eruit gaat.",
                            "Wordt Mr. White uitgestemd, dan mag hij het woord nog raden. Het winnende team krijgt 5 punten per speler."
                        ])
                        section(emoji: "🎭", title: "Charades", lines: [
                            "Kies een pakket en houd de telefoon tegen je voorhoofd, scherm naar je vrienden.",
                            "Je vrienden beelden het woord uit of omschrijven het.",
                            "Geraden? Kantel de telefoon naar beneden. Overslaan? Kantel naar boven.",
                            "Liever tikken? Tik rechts voor goed en links voor overslaan.",
                            "Met de camera aan wordt de ronde gefilmd, met het woord in beeld. Kijk het daarna terug of deel het."
                        ])
                    }
                    .padding(16)
                }
            }
        }
        .foregroundStyle(.white)
    }

    private func section(emoji: String, title: String, lines: [String]) -> some View {
        WebCard {
            CardRow(icon: emoji, title: title) { EmptyView() }
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                RowDivider()
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.greenDark)
                        .frame(width: 26, height: 26)
                        .background(Theme.green, in: Circle())
                    Text(line).font(.system(size: 16))
                    Spacer(minLength: 0)
                }
                .padding(16)
            }
        }
    }
}
