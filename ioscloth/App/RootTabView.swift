import SwiftUI
import SwiftData

/// 主容器：四个页面常驻（切换不丢状态），底部一块浮动胶囊标签栏。
///
/// 不用系统 `TabView` 的原因见 `LuckyTabBar` —— 系统标签栏样式改不动。
/// 为了让「筛选条件」「推荐结果」切回来还在，四个页面用 ZStack 常驻，
/// 靠 opacity 切换，而不是每次重建。
struct RootTabView: View {
    @State private var selection: AppTab = .outfit

    var body: some View {
        ZStack {
            LuckyBackground()

            page(.outfit) { OutfitTabView(onOpenCloset: { selection = .closet }) }
            page(.closet) { ClosetView() }
            page(.saved) { SavedOutfitsView() }
            page(.settings) { SettingsView() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LuckyTabBar(selection: $selection)
        }
        .tint(Theme.primary)
    }

    @ViewBuilder
    private func page<Content: View>(_ tab: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isActive = selection == tab

        content()
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
    }
}

#Preview {
    RootTabView()
        .modelContainer(PreviewData.container)
}
