import SwiftUI
import SwiftData

/// 衣柜：整柜衣服的图墙 + 筛选 + 搜索。
struct ClosetView: View {
    @Environment(\.modelContext) private var context
    @Query private var allItems: [Clothing]

    @State private var filter = ClosetFilter()
    @State private var search = ""
    @State private var isCapturing = false
    @State private var isAddingBlank = false
    @State private var editingItem: Clothing?
    @State private var viewerItem: PhotoViewerItem?
    /// 单独新增/编辑时不需要继承上一件，给个空草稿即可
    @State private var blankSeed = ClothingEditView.Draft()

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                searchField
                filterBar

                if visibleItems.isEmpty {
                    emptyState
                } else {
                    grid
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .fullScreenCover(isPresented: $isCapturing) {
            // ⚠️ 录入**只有这一条路**。
            // 这里曾经另外挂过一个 `.photosPicker` + `.sheet(mode: .singlePhoto)`，
            // 结果相册走那条老路、拍照走 CaptureFlowView，两套代码行为不一致：
            // 相册会跳过裁切页、也没有「保存并继续」。
            // 新增录入方式时请一律加进 CaptureFlowView 的入口页，不要再在这里并行开一条。
            CaptureFlowView { isCapturing = false }
        }
        .fullScreenCover(item: $viewerItem) { item in
            PhotoViewerView(item: item)
        }
        .sheet(isPresented: $isAddingBlank) {
            ClothingEditView(
                seed: $blankSeed,
                onSaved: { _ in isAddingBlank = false },
                onCancel: { isAddingBlank = false }
            )
        }
        .sheet(item: $editingItem) { item in
            ClothingEditView(
                clothing: item,
                seed: $blankSeed,
                onSaved: { _ in editingItem = nil },
                onCancel: { editingItem = nil }
            )
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("衣柜")
                    .font(Theme.title)
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("closet-title")

                Text(allItems.isEmpty ? "还没有衣服" : "\(allItems.count) 件 · \(wearingCount) 件在穿")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer()

            addButton
        }
    }

    private var wearingCount: Int {
        allItems.filter { $0.status == .wearing }.count
    }

    /// 添加衣物的入口
    private var addButton: some View {
        Menu {
            Button {
                isCapturing = true
            } label: {
                Label("拍照 / 从相册录入", systemImage: "camera.fill")
            }

            Divider()

            Button {
                editingItem = nil
                isAddingBlank = true
            } label: {
                Label("手动新建（不拍照）", systemImage: "square.and.pencil")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(
                    Circle()
                        .fill(Theme.primary)
                        .shadow(color: Theme.primary.opacity(0.3), radius: 10, y: 4)
                )
        }
        .accessibilityIdentifier("添加")
        .accessibilityLabel("添加")
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)

            TextField("名称 / 颜色 / 品牌", text: $search)
                .font(Theme.font(14))
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()

            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.inkFaint)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            Capsule().fill(Theme.card)
        )
    }

    // MARK: - 筛选

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    Picker("状态", selection: $filter.status) {
                        Text("全部状态").tag(ClothingStatus?.none)
                        ForEach(ClothingStatus.allCases) { status in
                            Text(status.displayName).tag(ClothingStatus?.some(status))
                        }
                    }
                } label: {
                    FilterChip(
                        title: filter.status?.displayName ?? "状态",
                        isActive: filter.status != nil
                    )
                }

                Menu {
                    Picker("季节", selection: $filter.season) {
                        Text("全部季节").tag(Season?.none)
                        ForEach(Season.allCases) { season in
                            Text(season.displayName).tag(Season?.some(season))
                        }
                    }
                } label: {
                    FilterChip(
                        title: filter.season?.displayName ?? "季节",
                        isActive: filter.season != nil
                    )
                }

                Menu {
                    Picker("分类", selection: $filter.category) {
                        Text("全部分类").tag(ClothingCategory?.none)
                        ForEach(ClothingCategory.allCases) { category in
                            Text(category.displayName).tag(ClothingCategory?.some(category))
                        }
                    }
                } label: {
                    FilterChip(
                        title: filter.category?.displayName ?? "分类",
                        isActive: filter.category != nil
                    )
                }

                if filter.isActive {
                    Button {
                        filter = ClosetFilter()
                    } label: {
                        FilterChip(title: "清除", isActive: false)
                    }
                }
            }
        }
    }

    // MARK: - 图墙

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(visibleItems) { item in
                // 点 → 全屏看大图；长按 → 编辑（用户要的交互）
                ClothingGridCard(item: item)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewerItem = PhotoViewerItem(clothing: item)
                    }
                    .onLongPressGesture(minimumDuration: 0.4) {
                        editingItem = item
                    }
                    .accessibilityAction(named: "编辑") {
                        editingItem = item
                    }
            }
        }
    }

    private var emptyState: some View {
        LuckyEmptyState(
            title: allItems.isEmpty ? "衣柜还是空的" : "没有符合条件的衣服",
            message: allItems.isEmpty
                ? "点右上角的加号，先拍第一件。\n同一季可以连着拍，季节和温度会自动沿用上一件。"
                : "换个筛选条件，或清空搜索关键词。"
        ) {
            if allItems.isEmpty {
                Button("拍照录入") { isCapturing = true }
                    .buttonStyle(LuckyPrimaryButtonStyle())
                    .frame(width: 180)
            } else {
                Button("清除筛选") { filter = ClosetFilter() }
                    .buttonStyle(LuckySecondaryButtonStyle())
                    .frame(width: 180)
            }
        }
    }

    // MARK: - 计算后的可见列表

    private var visibleItems: [Clothing] {
        let keyword = search.trimmingCharacters(in: .whitespaces).lowercased()
        return allItems
            .filter { filter.matches($0) }
            .filter { item in
                guard !keyword.isEmpty else { return true }
                return item.displayName.lowercased().contains(keyword)
                    || item.colorName.lowercased().contains(keyword)
                    || item.brand.lowercased().contains(keyword)
                    || item.subcategory.lowercased().contains(keyword)
            }
            .sorted { $0.createdAt > $1.createdAt }
    }
}

// MARK: - 筛选条件

struct ClosetFilter {
    var status: ClothingStatus?
    var season: Season?
    var category: ClothingCategory?

    var isActive: Bool {
        status != nil || season != nil || category != nil
    }

    func matches(_ item: Clothing) -> Bool {
        if let status, item.status != status { return false }
        if let season, !item.seasons.contains(season) { return false }
        if let category, item.category != category { return false }
        return true
    }
}

// MARK: - 图墙卡片

/// 一件衣服的卡片：白底、大圆角，图片占主要面积。
struct ClothingGridCard: View {
    let item: Clothing

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            PhotoThumbnailView(thumbName: item.thumbFile, mainName: item.imageFile)
                .frame(height: 126)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.gold)
                            .padding(6)
                            .background(.white.opacity(0.9), in: Circle())
                            .padding(6)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if item.status != .wearing {
                        Text(item.status.displayName)
                            .font(Theme.font(9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Theme.ink.opacity(0.55), in: Capsule())
                            .padding(6)
                    }
                }

            Text(item.displayName)
                .font(Theme.font(13, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)

            Text("\(item.seasonLabel) · \(item.temperatureLabel)")
                .font(Theme.font(10))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Theme.card)
                .shadow(color: Theme.shadow.opacity(0.10), radius: 10, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Theme.line.opacity(0.7), lineWidth: 1)
        )
    }
}
