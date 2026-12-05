import SwiftUI
import UIKit

enum Theme {
    static let bgTop = Color(hex: "#2A1B5C")
    static let bgBottom = Color(hex: "#14122B")
    static let card = Color(hex: "#2B2459")
    static let cardStroke = Color.white.opacity(0.08)
    static let imposter = Color(hex: "#FF3B5C")
    static let civilian = Color(hex: "#3DDC97")
    static let cyan = Color(hex: "#2EC4F1")
    static let gold = Color(hex: "#FFC83D")
    static let purple = Color(hex: "#8D5CF6")
    static let correct = Color(hex: "#34C759")
    static let pass = Color(hex: "#FF9500")
    static let secondaryText = Color.white.opacity(0.65)

    static let imposterGradient = LinearGradient(colors: [Color(hex: "#FF3B5C"), Color(hex: "#B5179E")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
    static let charadesGradient = LinearGradient(colors: [Color(hex: "#F7971E"), Color(hex: "#F107A3")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
    static let primaryGradient = LinearGradient(colors: [Color(hex: "#8D5CF6"), Color(hex: "#5B3FD9")],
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
        ZStack {
            LinearGradient(colors: [Theme.bgTop, Theme.bgBottom], startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(Theme.purple.opacity(0.25))
                .frame(width: 420, height: 420)
                .blur(radius: 120)
                .offset(x: -140, y: -320)
            Circle()
                .fill(Theme.imposter.opacity(0.15))
                .frame(width: 360, height: 360)
                .blur(radius: 120)
                .offset(x: 160, y: 360)
        }
        .ignoresSafeArea()
    }
}

struct BigButtonStyle: ButtonStyle {
    var fill: AnyShapeStyle = AnyShapeStyle(Theme.primaryGradient)
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 20, weight: .heavy, design: .rounded))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(fill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.cardStroke))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Theme.card.opacity(0.85), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.cardStroke))
    }
}

extension View {
    func cardStyle() -> some View { modifier(CardBackground()) }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .heavy, design: .rounded))
            .foregroundStyle(Theme.secondaryText)
            .tracking(1.2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CloseButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Color.white.opacity(0.12), in: Circle())
        }
        .accessibilityLabel("Sluiten")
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
