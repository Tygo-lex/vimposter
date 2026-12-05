import SwiftUI

struct HomeView: View {
    @State private var showImposter = false
    @State private var showCharades = false
    @State private var showRules = false

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(spacing: 22) {
                    header
                    GameTile(title: "Imposter",
                             subtitle: "Wie is de spion? Eén speler kent het woord niet.",
                             emoji: "🕵️",
                             tag: "3+ spelers",
                             gradient: Theme.imposterGradient) { showImposter = true }
                    GameTile(title: "Charades",
                             subtitle: "Telefoon op je voorhoofd en raden maar!",
                             emoji: "🎭",
                             tag: "2+ spelers",
                             gradient: Theme.charadesGradient) { showCharades = true }

                    Button { showRules = true } label: {
                        Label("Spelregels", systemImage: "book.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .padding(.top, 6)

                    Text("\(WordData.imposterCategories.reduce(0) { $0 + $1.words.count } + WordData.charadesCategories.reduce(0) { $0 + $1.words.count }) woorden in \(WordData.imposterCategories.count + WordData.charadesCategories.count) categorieën")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                }
                .padding(20)
            }
        }
        .fullScreenCover(isPresented: $showImposter) { ImposterSetupView() }
        .fullScreenCover(isPresented: $showCharades) { CharadesHomeView() }
        .sheet(isPresented: $showRules) { RulesView() }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("🕵️‍♀️🎭")
                .font(.system(size: 54))
            Text("Vimposter")
                .font(.system(size: 44, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text("Partyspellen voor het hele gezelschap")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(.top, 30)
        .padding(.bottom, 8)
    }
}

struct GameTile: View {
    let title: String
    let subtitle: String
    let emoji: String
    let tag: String
    let gradient: LinearGradient
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.medium()
            action()
        } label: {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tag.uppercased())
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color.white.opacity(0.22), in: Capsule())
                    Text(title)
                        .font(.system(size: 34, weight: .black, design: .rounded))
                    Text(subtitle)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .opacity(0.9)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        Text("Spelen")
                        Image(systemName: "play.fill")
                    }
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(.white, in: Capsule())
                    .foregroundStyle(.black)
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
                Text(emoji)
                    .font(.system(size: 76))
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 6)
            }
            .foregroundStyle(.white)
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(gradient, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 16, y: 10)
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
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        rule(emoji: "🕵️", title: "Imposter", lines: [
                            "Iedereen schuift om de beurt het luik omhoog en bekijkt in het geheim zijn woord.",
                            "Klassiek: de Imposter heeft geen woord, eventueel wel een hint.",
                            "Mysterieus: de Imposter krijgt een verwant woord en weet zelf niet dat hij de Imposter is. Mr. White krijgt niets.",
                            "Chaos: zoals Mysterieus, maar het aantal Imposters en Mr. Whites is elke ronde een verrassing.",
                            "Om de beurt zegt iedereen één woord of zin die bij het geheime woord past. Daarna stemmen jullie wie eruit gaat.",
                            "Wordt Mr. White uitgestemd, dan mag hij het woord nog raden. Het winnende team krijgt 5 punten per speler."
                        ])
                        rule(emoji: "🎭", title: "Charades", lines: [
                            "Kies een categorie en houd de telefoon tegen je voorhoofd, scherm naar je vrienden.",
                            "Je vrienden beelden het woord uit of omschrijven het.",
                            "Geraden? Kantel de telefoon naar beneden. Overslaan? Kantel naar boven.",
                            "Liever tikken? Tik rechts voor goed en links voor overslaan.",
                            "Haal zoveel mogelijk woorden voordat de tijd op is!"
                        ])
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Spelregels")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Klaar") { dismiss() }.bold() } }
        }
    }

    private func rule(emoji: String, title: String, lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(emoji).font(.largeTitle); Text(title).font(.title.weight(.black)) }
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.subheadline.weight(.heavy))
                        .frame(width: 26, height: 26)
                        .background(Theme.purple, in: Circle())
                    Text(line).font(.body.weight(.medium))
                }
            }
        }
        .cardStyle()
    }
}
