import SwiftUI

struct CharadesHomeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("charades.duration") private var duration = 60
    @AppStorage("charades.tilt") private var tiltEnabled = true
    @AppStorage("charades.camera") private var cameraEnabled = false
    @AppStorage("charades.pack") private var selectedID = "acties"
    @State private var cameraDenied = false
    @State private var showDuration = false
    @State private var showRules = false
    @State private var playing: CharadesCategory?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private let durations = [30, 60, 90, 120]

    private var packs: [CharadesCategory] { WordData.charadesCategories + [WordData.charadesMix] }
    private var selected: CharadesCategory? { packs.first { $0.id == selectedID } ?? packs.first }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            if showDuration {
                durationPanel.transition(.move(edge: .trailing))
            } else {
                home.transition(.opacity)
            }
        }
        .foregroundStyle(.white)
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: showDuration)
        .sheet(isPresented: $showRules) { RulesView() }
        .fullScreenCover(item: $playing) { category in
            CharadesPlayView(game: CharadesGame(category: category, duration: duration),
                             tiltEnabled: tiltEnabled,
                             cameraEnabled: cameraEnabled && CameraRecorder.isAvailable) {
                playing = nil
            }
        }
    }

    private var home: some View {
        VStack(spacing: 0) {
            HStack {
                CloseButton(symbol: "house.fill") { dismiss() }
                Spacer()
                CloseButton(symbol: "questionmark") { showRules = true }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            ScrollView {
                VStack(spacing: 14) {
                    PanelTitle(emoji: "🎭", title: "Charades", subtitle: "Telefoon op je voorhoofd en raden maar")
                    Text("Spelinstellingen").font(.system(size: 15)).foregroundStyle(Theme.muted).padding(.top, 4)
                    settingsCard
                    Text("Pakketten").font(.system(size: 15)).foregroundStyle(Theme.muted).padding(.top, 4)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(packs) { pack in tile(pack) }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }

            Button("Spel starten") {
                Haptics.medium()
                playing = selected
            }
            .buttonStyle(BigButtonStyle())
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private var settingsCard: some View {
        WebCard {
            Button { showDuration = true } label: {
                CardRow(icon: "🕐", title: "Rondetijd") { RowValue(text: "\(duration) seconden") }
            }
            .buttonStyle(.plain)
            RowDivider()
            CardRow(icon: "📱", title: "Kantelen") { WebToggle(isOn: $tiltEnabled) }
            RowDivider()
            CardRow(icon: "🎥", title: "Camera opnemen") { WebToggle(isOn: $cameraEnabled) }
                .onChange(of: cameraEnabled) { _, on in
                    guard on else { return }
                    CameraRecorder.requestPermissions { granted in
                        cameraDenied = !granted
                        if !granted { cameraEnabled = false }
                    }
                }
            if cameraDenied {
                Text("Geen toegang tot de camera. Zet dit aan bij Instellingen > Vimposter.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.orange)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
        }
    }

    private func tile(_ pack: CharadesCategory) -> some View {
        let isSelected = pack.id == selected?.id
        let best = UserDefaults.standard.integer(forKey: "charades.best.\(pack.id).\(duration)")
        return Button {
            Haptics.tap()
            selectedID = pack.id
        } label: {
            VStack(spacing: 6) {
                Text(pack.emoji).font(.system(size: 30))
                Text(pack.name)
                    .font(.system(size: 16, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(pack.name.fittingLineLimit)
                    .minimumScaleFactor(0.5)
                Text(best > 0 ? "\(pack.words.count) kaarten · record \(best)" : "\(pack.words.count) kaarten")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 110)
            .padding(.horizontal, 10)
            .background(isSelected ? Theme.greenSelected : Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isSelected ? Theme.green : Theme.line, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                if isSelected {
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

    private var durationPanel: some View {
        VStack(spacing: 14) {
            HStack {
                CloseButton(symbol: "arrow.left") { showDuration = false }
                Spacer()
            }
            PanelTitle(emoji: "🕐", title: "Rondetijd", subtitle: "Hoe lang duurt één beurt?")
            WebCard {
                ForEach(Array(durations.enumerated()), id: \.element) { index, seconds in
                    if index > 0 { RowDivider() }
                    Button {
                        Haptics.tap()
                        duration = seconds
                    } label: {
                        HStack {
                            Text("\(seconds) seconden\(seconds == 60 ? " (Aanbevolen)" : "")")
                            Spacer()
                            if seconds == duration { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)) }
                        }
                        .font(.system(size: 17, weight: seconds == duration ? .bold : .regular))
                        .foregroundStyle(seconds == duration ? Theme.green : .white)
                        .padding(16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
            Button("Sluiten") { showDuration = false }.buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}
