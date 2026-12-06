import SwiftUI

// MARK: - Gedeelde onderdelen

private let avatarGradients: [(String, String)] = [
    ("#F97316", "#EF4444"), ("#22C55E", "#16A34A"), ("#3B82F6", "#2563EB"), ("#F59E0B", "#F97316"),
    ("#A855F7", "#7C3AED"), ("#EC4899", "#DB2777"), ("#14B8A6", "#0D9488"), ("#EAB308", "#CA8A04")
]

struct PlayerAvatar: View {
    let player: Player
    var size: CGFloat = 40

    var body: some View {
        let pair = avatarGradients[Self.hash(player.id) % avatarGradients.count]
        Text(player.initial)
            .font(.system(size: size * 0.45, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [Color(hex: pair.0), Color(hex: pair.1)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
    }

    static func hash(_ s: String) -> Int {
        var h: UInt32 = 0
        for scalar in s.unicodeScalars { h = h &* 31 &+ scalar.value }
        return Int(h)
    }
}

struct PanelTitle: View {
    let emoji: String
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(spacing: 6) {
            Text(emoji).font(.system(size: 42))
            Text(title).font(.system(size: 24, weight: .heavy))
            if let subtitle {
                Text(subtitle).font(.system(size: 15)).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }
}

struct WebToggle: View {
    @Binding var isOn: Bool
    var body: some View {
        Toggle("", isOn: $isOn).labelsHidden().tint(Theme.green)
    }
}

struct StepperControl: View {
    let value: Int
    let canDecrement: Bool
    let canIncrement: Bool
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 14) {
            button("minus", enabled: canDecrement) { onChange(value - 1) }
            Text("\(value)").font(.system(size: 17, weight: .bold)).frame(minWidth: 14)
                .contentTransition(.numericText())
            button("plus", enabled: canIncrement) { onChange(value + 1) }
        }
    }

    private func button(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            withAnimation { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .frame(width: 34, height: 34)
                .background(Color(hex: "#0F0A1F"), in: Circle())
                .foregroundStyle(.white.opacity(enabled ? 1 : 0.3))
        }
        .disabled(!enabled)
    }
}

struct CardRow<Accessory: View>: View {
    let icon: String
    let title: String
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text(icon).font(.system(size: 21))
                Text(title).font(.system(size: 17, weight: .semibold))
            }
            Spacer(minLength: 8)
            accessory()
        }
        .padding(16)
        .contentShape(Rectangle())
    }
}

struct RowValue: View {
    let text: String
    var body: some View {
        HStack(spacing: 6) {
            Text(text).lineLimit(1)
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(Theme.muted)
    }
}

struct WebCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 0) { content() }
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct RowDivider: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1) }
}

// MARK: - Startscherm Imposter

private enum SetupPanel { case players, packs, rounds, duration }

struct ImposterSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = ImposterSettings()
    @State private var panel: SetupPanel?
    @State private var match: ImposterMatch?
    @State private var showRules = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            switch panel {
            case .players: PlayersPanel(settings: settings) { closePanel() }.transition(.move(edge: .trailing))
            case .packs: PacksPanel(settings: settings) { closePanel() }.transition(.move(edge: .bottom))
            case .rounds: RoundsPanel(settings: settings) { closePanel() }.transition(.move(edge: .trailing))
            case .duration: DurationPanel(settings: settings) { closePanel() }.transition(.move(edge: .trailing))
            case nil: home.transition(.opacity)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: panel)
        .fullScreenCover(item: Binding(get: { match.map(MatchBox.init) }, set: { match = $0?.match })) { box in
            ImposterGameView(match: box.match) { match = nil }
        }
        .sheet(isPresented: $showRules) { RulesView() }
        .onDisappear { settings.save() }
    }

    private func closePanel() {
        settings.clamp()
        settings.save()
        panel = nil
    }

    private var home: some View {
        VStack(spacing: 0) {
            HStack {
                CloseButton(symbol: "house.fill") {
                    settings.save()
                    dismiss()
                }
                Spacer()
                CloseButton(symbol: "questionmark") { showRules = true }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            ScrollView {
                VStack(spacing: 14) {
                    PanelTitle(emoji: "🕵️", title: "Imposter", subtitle: "Spelmodi")
                    modeRow
                    Text(settings.config.mode.explanation)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    Text("Spelinstellingen")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 4)
                    settingsCard
                    roundsCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }

            VStack(spacing: 10) {
                if let message = settings.validationMessage {
                    Text(message).font(.system(size: 14)).foregroundStyle(Theme.orange)
                }
                Button("Spel starten") {
                    settings.clamp()
                    settings.save()
                    Haptics.medium()
                    match = ImposterMatch(config: settings.config, players: settings.players)
                }
                .buttonStyle(BigButtonStyle())
                .disabled(settings.validationMessage != nil)
                .opacity(settings.validationMessage == nil ? 1 : 0.4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private var modeRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(ImposterMode.allCases) { mode in
                    let selected = settings.config.mode == mode
                    Button {
                        Haptics.tap()
                        settings.config.mode = mode
                        if mode == .klassiek { settings.config.numMrWhite = 0 }
                        settings.clamp()
                    } label: {
                        VStack(spacing: 8) {
                            Text(mode.emoji).font(.system(size: 48))
                            Text(mode.name).font(.system(size: 17, weight: .bold))
                        }
                        .frame(width: 160)
                        .padding(.top, 18)
                        .padding(.bottom, 14)
                        .background(selected ? Theme.greenSelected : Theme.card,
                                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(selected ? Theme.green : Theme.line, lineWidth: 2))
                        .overlay(alignment: .topTrailing) {
                            ZStack {
                                Circle().stroke(selected ? Theme.green : Theme.line, lineWidth: 2)
                                if selected {
                                    Circle().fill(Theme.green)
                                    Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy))
                                        .foregroundStyle(Theme.greenDark)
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
            .padding(.vertical, 2)
        }
    }

    private var settingsCard: some View {
        WebCard {
            Button { panel = .players } label: {
                CardRow(icon: "👥", title: "Spelers") { RowValue(text: "\(settings.players.count)") }
            }
            .buttonStyle(.plain)

            if settings.config.mode != .chaos {
                RowDivider()
                CardRow(icon: "🕵️", title: "Imposters") {
                    StepperControl(value: settings.config.numImposters,
                                   canDecrement: settings.config.numImposters > 1,
                                   canIncrement: settings.config.numImposters < settings.maxImposters) {
                        settings.config.numImposters = $0
                    }
                }
            }
            if settings.config.mode == .mysterieus {
                RowDivider()
                CardRow(icon: "🤵", title: "Mr. White") {
                    StepperControl(value: settings.config.numMrWhite,
                                   canDecrement: settings.config.numMrWhite > 0,
                                   canIncrement: settings.config.numMrWhite < settings.maxMrWhite) {
                        settings.config.numMrWhite = $0
                    }
                }
            }
            if settings.config.mode == .chaos {
                RowDivider()
                CardRow(icon: "🤵", title: "Mr. White mogelijk") {
                    WebToggle(isOn: $settings.config.chaosAllowMrWhite)
                }
            }
            if settings.config.mode == .klassiek {
                RowDivider()
                CardRow(icon: "🔍", title: "Hint voor Imposters") {
                    WebToggle(isOn: $settings.config.hint)
                }
            }
            RowDivider()
            Button { panel = .packs } label: {
                CardRow(icon: "🗂️", title: "Pakketten") { RowValue(text: settings.packSummary) }
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
    }

    private var roundsCard: some View {
        WebCard {
            Button { panel = .rounds } label: {
                CardRow(icon: "🚩", title: "Rondes") {
                    RowValue(text: settings.config.useRounds ? "\(settings.config.rounds) rondes" : "Uit")
                }
            }
            .buttonStyle(.plain)
            RowDivider()
            Button { panel = .duration } label: {
                CardRow(icon: "🕐", title: "Duur") {
                    let minutes = settings.config.duration / 60
                    RowValue(text: "\(minutes) \(minutes == 1 ? "minuut" : "minuten")")
                }
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
    }
}

struct MatchBox: Identifiable {
    let match: ImposterMatch
    var id: ObjectIdentifier { ObjectIdentifier(match) }
}

// MARK: - Panelen

private struct PanelScaffold<Content: View, Foot: View>: View {
    var backSymbol = "arrow.left"
    let onBack: () -> Void
    @ViewBuilder var content: () -> Content
    @ViewBuilder var foot: () -> Foot

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CloseButton(symbol: backSymbol, action: onBack)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            content()
            VStack(spacing: 10) { foot() }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 12)
        }
        .foregroundStyle(.white)
    }
}

private struct PlayersPanel: View {
    @Bindable var settings: ImposterSettings
    let onClose: () -> Void
    @State private var newName = ""
    @FocusState private var addFocused: Bool

    var body: some View {
        PanelScaffold(onBack: onClose) {
            VStack(spacing: 8) {
                PanelTitle(emoji: "👥", title: "Spelers toevoegen", subtitle: "3 - 24 spelers")
                Text("Spelers - \(settings.players.count)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.green)
            }
            .padding(.bottom, 6)

            List {
                ForEach(settings.players) { player in
                    HStack(spacing: 12) {
                        PlayerAvatar(player: player, size: 36)
                        TextField("Naam", text: nameBinding(for: player.id))
                            .font(.system(size: 17))
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                        Button {
                            Haptics.tap()
                            remove(player.id)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color(hex: "#EF4444"))
                                .padding(6)
                        }
                        .buttonStyle(.borderless)
                        .disabled(settings.players.count <= 3)
                        .opacity(settings.players.count <= 3 ? 0.3 : 1)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Theme.card)
                            .padding(.vertical, 4)
                    )
                    .listRowSeparator(.hidden)
                }
                .onMove { from, to in settings.players.move(fromOffsets: from, toOffset: to) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.editMode, .constant(.active))
            .padding(.horizontal, 4)
        } foot: {
            HStack(spacing: 10) {
                TextField("Speler toevoegen", text: $newName)
                    .font(.system(size: 17))
                    .focused($addFocused)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .padding(.leading, 18)
                Button(action: add) {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.greenDark)
                        .frame(width: 48, height: 48)
                        .background(Theme.green, in: Circle())
                }
                .disabled(settings.players.count >= 24)
                .opacity(settings.players.count >= 24 ? 0.4 : 1)
            }
            .padding(6)
            .background(Theme.card, in: Capsule())

            Button("Sluiten") {
                settings.players = settings.players.enumerated().map { index, player in
                    var p = player
                    p.name = p.name.trimmingCharacters(in: .whitespaces)
                    if p.name.isEmpty { p.name = "Speler \(index + 1)" }
                    return p
                }
                onClose()
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    /// Binding op id in plaats van op positie: een positie-binding crasht als er een speler verdwijnt.
    private func nameBinding(for id: String) -> Binding<String> {
        Binding(
            get: { settings.players.first { $0.id == id }?.name ?? "" },
            set: { name in
                if let index = settings.players.firstIndex(where: { $0.id == id }) {
                    settings.players[index].name = name
                }
            }
        )
    }

    private func remove(_ id: String) {
        guard settings.players.count > 3 else { return }
        addFocused = false
        withAnimation { settings.players.removeAll { $0.id == id } }
        settings.clamp()
    }

    private func add() {
        guard settings.players.count < 24 else { return }
        let name = newName.trimmingCharacters(in: .whitespaces)
        Haptics.tap()
        withAnimation { settings.players.append(Player(name: name.isEmpty ? "Speler \(settings.players.count + 1)" : name)) }
        newName = ""
        addFocused = true
    }
}

private struct PacksPanel: View {
    @Bindable var settings: ImposterSettings
    let onClose: () -> Void
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        PanelScaffold(backSymbol: "xmark", onBack: onClose) {
            ScrollView {
                VStack(spacing: 12) {
                    Text("Selecteer pakketten").font(.system(size: 24, weight: .heavy))
                    WebCard {
                        CardRow(icon: "🎲", title: "Willekeurig pakket") { WebToggle(isOn: $settings.config.randomPack) }
                    }
                    if settings.config.randomPack {
                        Text("Er wordt elke ronde een willekeurig pakket gekozen. Je ziet niet welk.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.orange)
                            .multilineTextAlignment(.center)
                    } else {
                        HStack(spacing: 10) {
                            chip("Alles selecteren") { settings.config.categoryIDs = WordData.imposterCategories.map(\.id) }
                            chip("Wissen") { settings.config.categoryIDs = [] }
                        }
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(WordData.imposterCategories) { category in
                                tile(category)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }
        } foot: {
            Button("Doorgaan", action: onClose).buttonStyle(BigButtonStyle())
        }
    }

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(12)
                .background(Theme.card2, in: Capsule())
        }
    }

    private func tile(_ category: ImposterCategory) -> some View {
        let selected = settings.config.categoryIDs.contains(category.id)
        return Button {
            Haptics.tap()
            if selected { settings.config.categoryIDs.removeAll { $0 == category.id } }
            else { settings.config.categoryIDs.append(category.id) }
        } label: {
            VStack(spacing: 6) {
                Text(category.emoji).font(.system(size: 30))
                Text(category.name)
                    .font(.system(size: 16, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(category.name.fittingLineLimit)
                    .minimumScaleFactor(0.5)
                Text("\(category.words.count) woorden")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 110)
            .padding(.horizontal, 10)
            .background(selected ? Theme.greenSelected : Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(selected ? Theme.green : Theme.line, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(Theme.greenDark)
                        .frame(width: 22, height: 22)
                        .background(Theme.green, in: Circle())
                        .padding(8)
                }
            }
            .foregroundStyle(.white)
        }
        .buttonStyle(PressableStyle())
    }
}

private struct OptionList: View {
    let options: [Int]
    let selected: Int
    let label: (Int) -> String
    let onSelect: (Int) -> Void

    var body: some View {
        WebCard {
            ForEach(Array(options.enumerated()), id: \.element) { index, option in
                if index > 0 { RowDivider() }
                Button {
                    Haptics.tap()
                    onSelect(option)
                } label: {
                    HStack {
                        Text(label(option))
                        Spacer()
                        if option == selected { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)) }
                    }
                    .font(.system(size: 17, weight: option == selected ? .bold : .regular))
                    .foregroundStyle(option == selected ? Theme.green : .white)
                    .padding(16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct RoundsPanel: View {
    @Bindable var settings: ImposterSettings
    let onClose: () -> Void

    var body: some View {
        PanelScaffold(onBack: onClose) {
            ScrollView {
                VStack(spacing: 12) {
                    PanelTitle(emoji: "🚩", title: "Rondes", subtitle: "Aanbevolen: \(ImposterSettings.recommendedRounds) rondes")
                    WebCard {
                        CardRow(icon: "🏆", title: "Spelen met rondes") { WebToggle(isOn: $settings.config.useRounds) }
                    }
                    Text("Rondes laten spelers de score bijhouden en een winnaar bepalen.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.orange)
                        .multilineTextAlignment(.center)
                    if settings.config.useRounds {
                        OptionList(options: ImposterSettings.roundOptions, selected: settings.config.rounds,
                                   label: { "\($0) rondes\($0 == ImposterSettings.recommendedRounds ? " (Aanbevolen)" : "")" },
                                   onSelect: { settings.config.rounds = $0 })
                    }
                }
                .padding(.horizontal, 16)
            }
        } foot: {
            Button("Sluiten", action: onClose).buttonStyle(SecondaryButtonStyle())
        }
    }
}

private struct DurationPanel: View {
    @Bindable var settings: ImposterSettings
    let onClose: () -> Void

    var body: some View {
        PanelScaffold(onBack: onClose) {
            ScrollView {
                VStack(spacing: 12) {
                    PanelTitle(emoji: "🕐", title: "Duur", subtitle: "Discussietijd per ronde")
                    OptionList(options: ImposterSettings.durationOptions, selected: settings.config.duration,
                               label: { seconds in
                                   let m = seconds / 60
                                   return "\(m) \(m == 1 ? "minuut" : "minuten")\(seconds == ImposterSettings.recommendedDuration ? " (Aanbevolen)" : "")"
                               },
                               onSelect: { settings.config.duration = $0 })
                }
                .padding(.horizontal, 16)
            }
        } foot: {
            Button("Sluiten", action: onClose).buttonStyle(SecondaryButtonStyle())
        }
    }
}
