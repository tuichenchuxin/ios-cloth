import SwiftUI

// MARK: - 卡片

/// 白色大圆角卡片：全 App 的基础容器
struct LuckyCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content.luckyCard(padding: padding)
    }
}

/// 区块标题：左边一个小金点，右边可选计数
struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(Theme.gold)
                .frame(width: 7, height: 7)
                .offset(y: -2)

            Text(title)
                .font(Theme.headline)
                .foregroundStyle(Theme.ink)

            Spacer()

            if let trailing {
                Text(trailing)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }
        }
    }
}

// MARK: - 标签

/// 胶囊标签
struct TagChip: View {
    let text: String
    var color: Color = Theme.primary

    var body: some View {
        Text(text)
            .font(Theme.mini)
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.12)))
    }
}

/// 筛选胶囊：选中时填充，未选中时描边
struct FilterChip: View {
    let title: String
    let isActive: Bool
    var color: Color = Theme.primary

    var body: some View {
        Text(title)
            .font(Theme.font(14, weight: isActive ? .bold : .medium))
            .foregroundStyle(isActive ? .white : Theme.inkSoft)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isActive ? color : Theme.card)
                    .overlay(
                        Capsule().strokeBorder(isActive ? .clear : Theme.line, lineWidth: 1)
                    )
            )
    }
}

// MARK: - 按钮

/// 主按钮：朱砂红胶囊
struct LuckyPrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(16, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                Capsule(style: .continuous)
                    .fill(color)
                    .shadow(color: color.opacity(0.28), radius: 10, x: 0, y: 5)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 次按钮：白底描边
struct LuckySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(16, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.card)
                    .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 点按轻微缩一下（卡片、格子、列表行共用）
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - 印章

/// 朱砂印章：两三个字的方块，微微倾斜，像盖上去的
struct SealStamp: View {
    let text: String
    var color: Color = Theme.primary
    var size: CGFloat = 44

    var body: some View {
        Text(text)
            .font(Theme.font(size * 0.34, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .fill(color)
            )
            .rotationEffect(.degrees(-6))
            .accessibilityHidden(true)
    }
}

// MARK: - 四叶草（幸运符号）

/// 四叶草轮廓：四片叶子 + 一根茎。用来做空状态插画和图标母题。
struct CloverShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()

        // 比例照抄 App 图标：叶径 ≈ 0.42 宽、叶心距中心 0.29 宽
        let width = rect.width
        let center = CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.42)
        let leaf = width * 0.42
        let distance = width * 0.29

        for angle in stride(from: 45.0, to: 360.0, by: 90.0) {
            let radians = angle * .pi / 180
            let point = CGPoint(
                x: center.x + cos(radians) * distance,
                y: center.y + sin(radians) * distance
            )
            path.addEllipse(in: CGRect(
                x: point.x - leaf / 2,
                y: point.y - leaf / 2,
                width: leaf,
                height: leaf
            ))
        }

        // 茎：从叶子下方弯到框底
        path.move(to: CGPoint(x: center.x, y: center.y + leaf * 0.45))
        path.addQuadCurve(
            to: CGPoint(x: center.x + width * 0.05, y: rect.maxY),
            control: CGPoint(x: center.x - width * 0.03, y: rect.maxY - rect.height * 0.18)
        )

        return path
    }
}

// MARK: - 空状态

/// 空状态：四叶草线稿 + 一句安慰 + 可选的行动按钮
struct LuckyEmptyState<Action: View>: View {
    let title: String
    let message: String
    @ViewBuilder var action: Action

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.goldLight)
                    .frame(width: 92, height: 92)
                CloverShape()
                    .stroke(Theme.gold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .frame(width: 46, height: 46)
            }

            Text(title)
                .font(Theme.font(17, weight: .bold))
                .foregroundStyle(Theme.ink)

            Text(message)
                .font(Theme.caption)
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            action.padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
    }
}

extension LuckyEmptyState where Action == EmptyView {
    init(title: String, message: String) {
        self.init(title: title, message: message) { EmptyView() }
    }
}

// MARK: - 背景

/// 页面背景：米白纸 + 顶部暖光 + 极淡的云纹，给整屏一点"年画"的底子。
///
/// 云纹用固定形状画，不随时间变化，开销可以忽略。
struct LuckyBackground: View {
    var body: some View {
        ZStack {
            Theme.bg

            // 顶部暖光
            RadialGradient(
                colors: [Theme.gold.opacity(0.16), .clear],
                center: .top,
                startRadius: 8,
                endRadius: 420
            )

            // 云纹：右下角两朵，淡到几乎看不见，只是让空白不那么死
            GeometryReader { proxy in
                let w = proxy.size.width
                cloudPath
                    .stroke(Theme.gold.opacity(0.10), lineWidth: 3)
                    .frame(width: w * 0.9, height: w * 0.5)
                    .position(x: w * 0.72, y: proxy.size.height * 0.82)
            }
        }
        .ignoresSafeArea()
    }

    /// 三叠云：由三段同心圆弧 + 一条底线组成
    private var cloudPath: Path {
        var path = Path()
        for index in 0..<3 {
            let offset = CGFloat(index) * 0.16
            let radius = 0.20 + offset * 0.5
            path.addArc(
                center: CGPoint(x: 0.10 + offset, y: 0.62),
                radius: radius,
                startAngle: .degrees(200),
                endAngle: .degrees(340),
                clockwise: false
            )
            path.addArc(
                center: CGPoint(x: 0.34 + offset, y: 0.62),
                radius: radius * 0.82,
                startAngle: .degrees(200),
                endAngle: .degrees(340),
                clockwise: false
            )
        }
        return path
    }
}

// MARK: - 幸运色卡

/// 今日幸运色：由日期决定，每天一个颜色。
///
/// 纯装饰，不参与推荐 —— 但给每天一个"今天穿这个色"的小理由，
/// 是这个 App 里唯一和"好运"直接挂钩的仪式感。
struct LuckyColorCard: View {
    let color: Color
    let name: String
    let note: String

    var body: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(color)
                .frame(width: 42, height: 42)
                .overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 2))
                .shadow(color: color.opacity(0.35), radius: 8, y: 3)

            VStack(alignment: .leading, spacing: 3) {
                Text("今日幸运色 · \(name)")
                    .font(Theme.font(15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(note)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer(minLength: 0)

            SealStamp(text: "宜", color: Theme.gold, size: 34)
        }
        .luckyCard(padding: 14)
    }
}
