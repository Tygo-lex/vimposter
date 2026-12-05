import SwiftUI
import UIKit

enum Theme {
    // Palet gelijk aan de webversie (imposter.lxls.nl)
    static let bg = Color(hex: "#0D0620")
    static let bgTop = Color(hex: "#140A2C")
    static let bgBottom = Color(hex: "#0D0620")
    static let card = Color(hex: "#1C1233")
    static let card2 = Color(hex: "#241A3D")
    static let line = Color(hex: "#2E2350")
    static let cardStroke = Color(hex: "#2E2350")
    static let muted = Color(hex: "#9B93B5")
    static let secondaryText = Color(hex: "#9B93B5")
    static let green = Color(hex: "#22C55E")
    static let greenDark = Color(hex: "#04240F")
    static let greenSelected = Color(hex: "#10301D")
    static let orange = Color(hex: "#F59E0B")
    static let purple = Color(hex: "#7C2FE0")
    static let grey = Color(hex: "#4B4560")
    static let burger = Color(hex: "#3B82F6")
    static let imposter = Color(hex: "#F43F5E")
    static let mrWhite = Color(hex: "#E5E7EB")
    static let civilian = Color(hex: "#22C55E")
    static let cyan = Color(hex: "#2EC4F1")
    static let gold = Color(hex: "#FACC15")
    static let correct = Color(hex: "#22C55E")
    static let pass = Color(hex: "#F59E0B")

    static let stageGradient = LinearGradient(colors: [Color(hex: "#8B21E8"), Color(hex: "#5B21B6")], startPoint: .top, endPoint: .bottom)
    static let revealGradient = LinearGradient(stops: [.init(color: Color(hex: "#A855F7"), location: 0),
                                                       .init(color: Color(hex: "#7C3AED"), location: 0.55),
                                                       .init(color: Color(hex: "#6D28D9"), location: 1)],
                                               startPoint: .top, endPoint: .bottom)
    static let outcomeBlue = LinearGradient(colors: [Color(hex: "#0EA5E9"), Color(hex: "#1D4ED8")], startPoint: .top, endPoint: .bottom)
    static let outcomeOrange = LinearGradient(colors: [Color(hex: "#FB923C"), Color(hex: "#E11D48")], startPoint: .top, endPoint: .bottom)

    static let imposterGradient = LinearGradient(colors: [Color(hex: "#A855F7"), Color(hex: "#6D28D9")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
    static let charadesGradient = LinearGradient(colors: [Color(hex: "#F7971E"), Color(hex: "#F107A3")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
    static let primaryGradient = LinearGradient(colors: [Color(hex: "#22C55E"), Color(hex: "#16A34A")],
                                                startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
        } else {
            r = 0.5; g = 0.5; b = 0.5
        }
        self.init(red: r, green: g, blue: b)
    }

    func darker(_ amount: Double = 0.25) -> Color {
        let ui = UIColor(self)
        var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
        ui.getHue(&h, saturation: &s, brightness: &br, alpha: &a)
        return Color(hue: Double(h), saturation: Double(s), brightness: max(0, Double(br) - amount))
    }
}

struct AppBackground: View {
    var body: some View {
        Theme.bg.ignoresSafeArea()
    }
}

/// Groene pil-knop (btn-primary uit de webversie).
struct BigButtonStyle: ButtonStyle {
    var fill: AnyShapeStyle = AnyShapeStyle(Theme.green)
    var foreground: Color = Theme.greenDark

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(fill, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Grijze pil-knop (btn-grey).
struct SecondaryButtonStyle: ButtonStyle {
    var fill: Color = Theme.grey
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(fill, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// Doorschijnende pil-knop op gekleurde achtergrond (btn-light).
struct LightButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.white.opacity(0.22), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

extension View {
    func cardStyle() -> some View { modifier(CardBackground()) }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .heavy))
            .foregroundStyle(Theme.secondaryText)
            .tracking(1.2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CloseButton: View {
    var symbol: String = "xmark"
    var light: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(light ? Color.white.opacity(0.2) : Theme.card2, in: Circle())
        }
        .accessibilityLabel(symbol == "xmark" ? "Sluiten" : "Terug")
    }
}

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func heavy() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func error() { UINotificationFeedbackGenerator().notificationOccurred(.error) }
}

func formatTime(_ seconds: Int) -> String {
    String(format: "%d:%02d", max(0, seconds) / 60, max(0, seconds) % 60)
}

extension String {
    /// Eén regel, tenzij de tekst echt lang is én uit meerdere woorden bestaat.
    /// Losse woorden worden nooit over regels verdeeld, maar kleiner gemaakt.
    var fittingLineLimit: Int {
        let words = split(whereSeparator: \.isWhitespace).count
        guard words > 1 else { return 1 }
        if count > 40 { return 3 }
        if count > 22 { return 2 }
        return 1
    }
}
