import SwiftUI

struct CharadesHomeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("charades.duration") private var duration = 60
    @AppStorage("charades.tilt") private var tiltEnabled = true
    @AppStorage("charades.camera") private var cameraEnabled = false
    @State private var cameraDenied = false
    @State private var selected: CharadesCategory?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    private var categories: [CharadesCategory] { WordData.charadesCategories }

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                HStack {
                    CloseButton { dismiss() }
                    Spacer()
                    Text("🎭 Charades")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                    Spacer()
                    Color.clear.frame(width: 38, height: 38)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)

                ScrollView {
                    VStack(spacing: 18) {
                        optionsCard
                        HStack {
                            SectionTitle(text: "Kies een categorie")
                        }
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(categories) { category in
                                CategoryCard(category: category, best: UserDefaults.standard.integer(forKey: "charades.best.\(category.id).\(duration)")) {
                                    Haptics.medium()
                                    selected = category
                                }
                            }
                            CategoryCard(category: WordData.charadesMix,
                                         best: UserDefaults.standard.integer(forKey: "charades.best.mix.\(duration)")) {
                                Haptics.medium()
                                selected = WordData.charadesMix
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
        }
        .fullScreenCover(item: $selected) { category in
            CharadesPlayView(game: CharadesGame(category: category, duration: duration), tiltEnabled: tiltEnabled,
                             cameraEnabled: cameraEnabled && CameraRecorder.isAvailable) {
                selected = nil
            }
        }
    }

    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Text("⏱️").font(.system(size: 22))
                Text("Rondetijd").font(.system(size: 17, weight: .bold, design: .rounded))
            }
            HStack(spacing: 8) {
                ForEach([30, 60, 90, 120], id: \.self) { seconds in
                    Button {
                        Haptics.tap()
                        duration = seconds
                    } label: {
                        Text("\(seconds) s")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(duration == seconds ? AnyShapeStyle(Theme.charadesGradient) : AnyShapeStyle(Color.white.opacity(0.08)),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(.white)
                    }
                }
            }
            Divider().overlay(Theme.cardStroke)
            Toggle(isOn: $tiltEnabled) {
                HStack(spacing: 10) {
                    Text("📱").font(.system(size: 22))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kantelen").font(.system(size: 17, weight: .bold, design: .rounded))
                        Text("Omlaag = goed, omhoog = overslaan. Tikken werkt altijd.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
            }
            .tint(Theme.civilian)
            Divider().overlay(Theme.cardStroke)
            Toggle(isOn: $cameraEnabled) {
                HStack(spacing: 10) {
                    Text("🎥").font(.system(size: 22))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Camera opnemen").font(.system(size: 17, weight: .bold, design: .rounded))
                        Text(cameraDenied ? "Geen toegang. Zet de camera aan bij Instellingen > Vimposter."
                                          : "Film je vrienden tijdens het uitbeelden en kijk het terug.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(cameraDenied ? Theme.orange : Theme.secondaryText)
                    }
                }
            }
            .tint(Theme.civilian)
            .onChange(of: cameraEnabled) { _, on in
                guard on else { return }
                CameraRecorder.requestPermissions { granted in
                    cameraDenied = !granted
                    if !granted { cameraEnabled = false }
                }
            }
        }
        .cardStyle()
    }
}

struct CategoryCard: View {
    let category: CharadesCategory
    let best: Int
    let action: () -> Void

    var body: some View {
        let base = Color(hex: category.color)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Text(category.emoji).font(.system(size: 46))
                    Spacer()
                    if best > 0 {
                        Label("\(best)", systemImage: "trophy.fill")
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(.black.opacity(0.2), in: Capsule())
                    }
                }
                Spacer(minLength: 4)
                Text(category.name)
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.leading)
                Text("\(category.words.count) kaarten")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 165, alignment: .leading)
            .background(
                LinearGradient(colors: [base, base.darker(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.18), lineWidth: 1.5))
            .shadow(color: base.opacity(0.4), radius: 12, y: 8)
        }
        .buttonStyle(PressableStyle())
    }
}
