import SwiftUI

struct ImposterSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = ImposterSettings()
    @State private var game: ImposterGame?
    @State private var showCategories = false
    @FocusState private var focusedPlayer: Int?

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(spacing: 22) {
                        playersSection
                        categoriesSection
                        settingsSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 120)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            VStack {
                Spacer()
                startButton
            }
        }
        .sheet(isPresented: $showCategories) {
            ImposterCategoryPicker(settings: settings)
        }
        .onDisappear { settings.save() }
        .fullScreenCover(item: Binding(get: { game.map(GameBox.init) }, set: { game = $0?.game })) { box in
            ImposterGameView(game: box.game) { game = nil }
        }
        .onChange(of: settings.players.count) { _, _ in
            settings.imposterCount = min(settings.imposterCount, settings.maxImposters)
        }
    }

    private var topBar: some View {
        HStack {
            CloseButton {
                settings.save()
                dismiss()
            }
            Spacer()
            Text("🕵️ Imposter")
                .font(.system(size: 22, weight: .black, design: .rounded))
            Spacer()
            Color.clear.frame(width: 38, height: 38)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: Spelers

    private var playersSection: some View {
        VStack(spacing: 12) {
            HStack {
                SectionTitle(text: "Spelers (\(settings.players.count))")
                Spacer()
            }
            VStack(spacing: 8) {
                ForEach(Array(settings.players.enumerated()), id: \.offset) { index, _ in
                    HStack(spacing: 12) {
                        Text(avatar(for: index))
                            .font(.system(size: 22))
                            .frame(width: 40, height: 40)
                            .background(avatarColor(for: index).opacity(0.35), in: Circle())
                        TextField("Naam", text: Binding(
                            get: { index < settings.players.count ? settings.players[index] : "" },
                            set: { if index < settings.players.count { settings.players[index] = $0 } }
                        ))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($focusedPlayer, equals: index)
                        if settings.players.count > 3 {
                            Button {
                                Haptics.tap()
                                focusedPlayer = nil
                                withAnimation { _ = settings.players.remove(at: index) }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Theme.imposter.opacity(0.9))
                            }
                            .accessibilityLabel("Verwijder speler")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.card.opacity(0.85), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                if settings.players.count < 24 {
                    Button {
                        Haptics.tap()
                        withAnimation { settings.players.append("Speler \(settings.players.count + 1)") }
                        focusedPlayer = settings.players.count - 1
                    } label: {
                        Label("Speler toevoegen", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }

    // MARK: Categorieën

    private var categoriesSection: some View {
        VStack(spacing: 12) {
            HStack {
                SectionTitle(text: "Categorieën")
                Button("Wijzig") { showCategories = true }
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.gold)
            }
            Button { showCategories = true } label: {
                VStack(alignment: .leading, spacing: 10) {
                    if settings.selectedCategories.isEmpty {
                        Text("Kies minimaal één categorie")
                            .foregroundStyle(Theme.imposter)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    } else {
                        Text(settings.selectedCategories.map(\.emoji).joined(separator: " "))
                            .font(.system(size: 26))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(settings.selectedCategories.count == WordData.imposterCategories.count
                             ? "Alle categorieën (\(totalWords) woorden)"
                             : "\(settings.selectedCategories.count) categorieën, \(totalWords) woorden")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
            }
            .buttonStyle(PressableStyle())
            .foregroundStyle(.white)
        }
    }

    private var totalWords: Int { settings.selectedCategories.reduce(0) { $0 + $1.words.count } }

    // MARK: Instellingen

    private var settingsSection: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "Instellingen")
            VStack(spacing: 0) {
                settingRow(emoji: "🕵️", title: "Imposters", subtitle: "Max. \(settings.maxImposters) bij \(settings.players.count) spelers") {
                    HStack(spacing: 14) {
                        roundButton("minus", enabled: settings.imposterCount > 1) { settings.imposterCount -= 1 }
                        Text("\(settings.imposterCount)")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .frame(minWidth: 22)
                            .contentTransition(.numericText())
                        roundButton("plus", enabled: settings.imposterCount < settings.maxImposters) { settings.imposterCount += 1 }
                    }
                }
                Divider().overlay(Theme.cardStroke)
                settingRow(emoji: "💡", title: "Hint voor imposter", subtitle: "Een vage aanwijzing over het woord") {
                    Toggle("", isOn: $settings.hintsEnabled).labelsHidden().tint(Theme.civilian)
                }
                Divider().overlay(Theme.cardStroke)
                settingRow(emoji: "👻", title: "Mr. White", subtitle: "Krijgt geen woord én geen hint") {
                    Toggle("", isOn: $settings.mrWhiteEnabled).labelsHidden().tint(Theme.civilian)
                }
                Divider().overlay(Theme.cardStroke)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Text("⏱️").font(.system(size: 24))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Discussietijd").font(.system(size: 17, weight: .bold, design: .rounded))
                            Text("Per ronde").font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.secondaryText)
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach([1, 2, 3, 5, 7, 10], id: \.self) { minutes in
                            Button {
                                Haptics.tap()
                                settings.timerMinutes = minutes
                            } label: {
                                Text("\(minutes)m")
                                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(settings.timerMinutes == minutes ? AnyShapeStyle(Theme.primaryGradient) : AnyShapeStyle(Color.white.opacity(0.08)),
                                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }
                .padding(.vertical, 14)
            }
            .padding(.horizontal, 16)
            .background(Theme.card.opacity(0.85), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.cardStroke))
        }
    }

    private func settingRow<Accessory: View>(emoji: String, title: String, subtitle: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        HStack(spacing: 12) {
            Text(emoji).font(.system(size: 24))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 17, weight: .bold, design: .rounded))
                Text(subtitle).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            accessory()
        }
        .padding(.vertical, 14)
    }

    private func roundButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            withAnimation { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .heavy))
                .frame(width: 34, height: 34)
                .background(Color.white.opacity(enabled ? 0.15 : 0.05), in: Circle())
                .foregroundStyle(.white.opacity(enabled ? 1 : 0.3))
        }
        .disabled(!enabled)
    }

    private var startButton: some View {
        VStack(spacing: 6) {
            if !settings.canStart {
                Text(settings.players.count < 3 ? "Minimaal 3 spelers nodig" :
                        settings.selectedCategories.isEmpty ? "Kies een categorie" : "Te veel speciale rollen voor dit aantal spelers")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.imposter)
            }
            Button {
                focusedPlayer = nil
                sanitizeNames()
                settings.save()
                Haptics.medium()
                game = ImposterGame(settings: settings)
            } label: {
                Label("Start spel", systemImage: "play.fill")
            }
            .buttonStyle(BigButtonStyle(fill: AnyShapeStyle(Theme.imposterGradient)))
            .disabled(!settings.canStart)
            .opacity(settings.canStart ? 1 : 0.5)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Theme.bgBottom.opacity(0), Theme.bgBottom], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }

    private func sanitizeNames() {
        settings.players = settings.players.enumerated().map { index, name in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Speler \(index + 1)" : trimmed
        }
    }
}

struct GameBox: Identifiable {
    let game: ImposterGame
    var id: ObjectIdentifier { ObjectIdentifier(game) }
}

let avatarEmojis = ["🦊", "🐼", "🐸", "🦁", "🐙", "🐨", "🐯", "🦄", "🐵", "🐧", "🐶", "🐱", "🐻", "🐰", "🦉", "🐢", "🐳", "🦋", "🐝", "🦖", "🐷", "🐮", "🦓", "🦒"]
let avatarColors: [Color] = [Theme.imposter, Theme.cyan, Theme.civilian, Theme.gold, Theme.purple, Color(hex: "#F107A3"), Color(hex: "#F7971E")]

func avatar(for index: Int) -> String { avatarEmojis[index % avatarEmojis.count] }
func avatarColor(for index: Int) -> Color { avatarColors[index % avatarColors.count] }

struct ImposterCategoryPicker: View {
    @Bindable var settings: ImposterSettings
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(WordData.imposterCategories) { category in
                            let selected = settings.selectedCategoryIDs.contains(category.id)
                            Button {
                                Haptics.tap()
                                if selected { settings.selectedCategoryIDs.remove(category.id) }
                                else { settings.selectedCategoryIDs.insert(category.id) }
                            } label: {
                                VStack(spacing: 8) {
                                    Text(category.emoji).font(.system(size: 44))
                                    Text(category.name)
                                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                                        .multilineTextAlignment(.center)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.8)
                                    Text("\(category.words.count) woorden")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(Theme.secondaryText)
                                }
                                .frame(maxWidth: .infinity, minHeight: 140)
                                .padding(10)
                                .background(selected ? Theme.purple.opacity(0.45) : Theme.card.opacity(0.85),
                                            in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .stroke(selected ? Theme.gold : Theme.cardStroke, lineWidth: selected ? 3 : 1)
                                )
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundStyle(selected ? Theme.gold : .white.opacity(0.3))
                                        .padding(10)
                                }
                                .foregroundStyle(.white)
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Categorieën")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(settings.selectedCategoryIDs.count == WordData.imposterCategories.count ? "Niets" : "Alles") {
                        if settings.selectedCategoryIDs.count == WordData.imposterCategories.count {
                            settings.selectedCategoryIDs = []
                        } else {
                            settings.selectedCategoryIDs = Set(WordData.imposterCategories.map(\.id))
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Klaar") { dismiss() }.bold() }
            }
        }
    }
}
