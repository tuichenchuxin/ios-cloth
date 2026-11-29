import SwiftUI

/// 「好运衣橱」的视觉基调。
///
/// 所有颜色、字号、圆角都从这里取，视图里不写死十六进制 ——
/// 想整体换风格只改这一个文件。
///
/// 配色取自中国年里的吉祥色：米白的纸、朱砂红的印、发财金的光，
/// 再用一点青玉做冷色平衡，避免整屏太"烫"。
enum Theme {
    // MARK: 底色

    /// 页面底色：米白，偏暖，像宣纸
    static let bg = Color(hex: 0xFDF6EA)
    static let bgDeep = Color(hex: 0xF7EAD3)

    // MARK: 文字

    static let ink = Color(hex: 0x3A2E24)
    static let inkSoft = Color(hex: 0x8B7A67)
    static let inkFaint = Color(hex: 0xB6A995)

    // MARK: 主色（朱砂红）

    static let primary = Color(hex: 0xC94B3F)
    static let primaryDeep = Color(hex: 0x9E352C)
    static let primaryLight = Color(hex: 0xFBE3DE)

    // MARK: 金色（点缀、印章、幸运物）

    static let gold = Color(hex: 0xE3A82B)
    static let goldDeep = Color(hex: 0xB8801A)
    static let goldLight = Color(hex: 0xFBF0D2)

    // MARK: 青玉（冷色平衡、成功态）

    static let jade = Color(hex: 0x3F7D6A)
    static let jadeLight = Color(hex: 0xE4F1EC)

    // MARK: 中性

    static let card = Color.white
    static let line = Color(hex: 0xEFE2CD)
    static let shadow = Color(hex: 0xB08968)

    /// 七种环形/标签用的渐层色，按顺序取用
    static let accents: [Color] = [primary, gold, jade, Color(hex: 0xE98C7D), Color(hex: 0x8F82C9)]

    // MARK: 圆角

    enum Radius {
        static let card: CGFloat = 24
        static let small: CGFloat = 14
        static let chip: CGFloat = 999
    }

    // MARK: 字体（全局圆体，更亲和）

    static func font(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static let title = font(28, weight: .bold)
    static let headline = font(17, weight: .bold)
    static let body = font(15)
    static let caption = font(13)
    static let mini = font(11, weight: .semibold)
}

// MARK: - 颜色工具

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

// MARK: - 通用布局

extension View {
    /// 页面统一底色
    func luckyBackground() -> some View {
        background(Theme.bg.ignoresSafeArea())
    }

    /// 白色大圆角卡片
    func luckyCard(padding: CGFloat = 16, radius: CGFloat = Theme.Radius.card) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: Theme.shadow.opacity(0.10), radius: 14, x: 0, y: 6)
            )
    }
}
