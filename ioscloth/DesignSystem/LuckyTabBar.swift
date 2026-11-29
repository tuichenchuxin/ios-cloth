import SwiftUI

/// 四个主 Tab。顺序即展示顺序。
enum AppTab: String, CaseIterable, Identifiable {
    case outfit
    case closet
    case saved
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .outfit: "搭配"
        case .closet: "衣柜"
        case .saved: "我的搭配"
        case .settings: "设置"
        }
    }

    var icon: String {
        switch self {
        case .outfit: "sparkles"
        case .closet: "tshirt.fill"
        case .saved: "heart.fill"
        case .settings: "gearshape.fill"
        }
    }
}

/// 浮动胶囊标签栏。
///
/// 为什么不用系统 `TabView` 的 tabItem：
/// 系统标签栏的样式改不动，做不出「白胶囊浮在米白纸面上」的效果。
/// 代价是选中状态得自己管，所以由 `RootTabView` 持有 `selection`。
struct LuckyTabBar: View {
    @Binding var selection: AppTab
    /// 用户点了当前已选中的 Tab（用来滚回顶部之类的）
    var onReselect: (AppTab) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                item(tab)
            }
        }
        .padding(6)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.card)
                .shadow(color: Theme.shadow.opacity(0.16), radius: 16, x: 0, y: 8)
        )
        .padding(.horizontal, 22)
        .padding(.bottom, 6)
        .background(
            // 底部渐隐：内容滚到胶囊下面时会被米白吃掉，不会从缝隙里露出来
            LinearGradient(
                colors: [Theme.bg.opacity(0), Theme.bg.opacity(0.92), Theme.bg],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        )
    }

    private func item(_ tab: AppTab) -> some View {
        let isSelected = selection == tab

        return Button {
            if isSelected {
                onReselect(tab)
            } else {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                    selection = tab
                }
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(height: 20)

                Text(tab.title)
                    .font(Theme.font(10, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? .white : Theme.inkSoft)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? Theme.primary : .clear)
                    .shadow(color: isSelected ? Theme.primary.opacity(0.28) : .clear, radius: 8, y: 3)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("tab-\(tab.id)")
        .accessibilityLabel(tab.title)
    }
}

#Preview {
    VStack {
        Spacer()
        LuckyTabBar(selection: .constant(.outfit))
    }
    .background(Theme.bg)
}
