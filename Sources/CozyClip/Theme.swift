import SwiftUI

enum CozyTheme {
    static let cream = Color(hex: 0xF6F1E9)
    static let oat = Color(hex: 0xFAF7F2)
    static let oatDeep = Color(hex: 0xEFE9DF)
    static let ink = Color(hex: 0x2B241E)
    static let inkSoft = Color(hex: 0x6F645A)
    static let terracotta = Color(hex: 0xD86E4A)
    static let terracottaDeep = Color(hex: 0xC45E3C)
    static let sage = Color(hex: 0x5A9B82)
    static let border = Color(hex: 0xE4D8C8)
    static let dash = Color(hex: 0xD9CBB8)
    static let pill = Color(hex: 0xF3EEE6)
    static let shadow = Color.black.opacity(0.08)

    static let emptySize = CGSize(width: 472, height: 364)
    static let loadedSize = CGSize(width: 876, height: 668)
    static let progressSize = CGSize(width: 472, height: 248)
    static let completeSize = CGSize(width: 472, height: 268)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

struct CozyCardBackground: ViewModifier {
    var radius: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .background(CozyTheme.oat)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(CozyTheme.border, lineWidth: 1)
            )
    }
}

extension View {
    func cozyCard(radius: CGFloat = 18) -> some View {
        modifier(CozyCardBackground(radius: radius))
    }
}
