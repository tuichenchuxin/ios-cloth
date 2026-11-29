import SwiftUI
import SwiftData

/// 「我的搭配」—— 存下来的搭配 + 数据体检入口。
struct SavedOutfitsView: View {
    @Environment(\.modelContext) private var context
    @Query private var outfits: [Outfit]

    @State private var showHealthCheck = false
    @State private var detail: Outfit?

    var body: some View {
        VStack(spacing: 12) {
            header
                .padding(.horizontal, 18)
                .padding(.top, 8)

            if outfits.isEmpty {
                LuckyEmptyState(
                    title: "还没有存过搭配",
                    message: "在「搭配」里看到满意的一套，\n点「就这套」就会存到这里。"
                )
                Spacer()
            } else {
                list
            }
        }
        .sheet(isPresented: $showHealthCheck) {
            DataHealthView()
                .presentationBackground(Theme.bg)
        }
        .sheet(item: $detail) { outfit in
            OutfitDetailView(outfit: outfit)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("我的搭配")
                    .font(Theme.title)
                    .foregroundStyle(Theme.ink)
                Text(outfits.isEmpty ? "还没有收藏" : "\(outfits.count) 套 · 收藏 \(favoriteCount) 套")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer()

            Button {
                showHealthCheck = true
            } label: {
                Image(systemName: "stethoscope")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.primary)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.card))
                    .overlay(Circle().strokeBorder(Theme.line, lineWidth: 1))
            }
            .buttonStyle(PressableStyle())
            .accessibilityIdentifier("数据体检")
            .accessibilityLabel("数据体检")
        }
    }

    private var favoriteCount: Int {
        outfits.filter(\.isFavorite).count
    }

    private var list: some View {
        List {
            ForEach(sortedOutfits) { outfit in
                Button {
                    detail = outfit
                } label: {
                    OutfitRow(outfit: outfit)
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("outfit-\(outfit.displayName)")
                    .listRowInsets(EdgeInsets(top: 6, leading: 18, bottom: 6, trailing: 18))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private var sortedOutfits: [Outfit] {
        outfits.sorted { lhs, rhs in
            if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private func delete(at offsets: IndexSet) {
        let targets = offsets.map { sortedOutfits[$0] }
        for outfit in targets {
            context.delete(outfit)
        }
        try? context.save()
    }
}

/// 一套搭配按部位分好组，用来「上衣一排、下装一排」
struct OutfitSlotGroup: Identifiable {
    let slot: OutfitSlot
    let items: [OutfitItem]

    var id: String { slot.rawValue }

    /// 同部位多件时标层次
    func label(for item: OutfitItem) -> String {
        guard items.count > 1,
              let index = items.firstIndex(where: { $0.id == item.id }) else {
            return slot.displayName
        }
        if index == 0 { return "\(slot.displayName) · 内" }
        if index == items.count - 1 { return "\(slot.displayName) · 外" }
        return "\(slot.displayName) · 中"
    }
}

extension Outfit {
    /// 按部位分组，顺序沿用 `orderedItems`（部位 → 层）
    var slotGroups: [OutfitSlotGroup] {
        var groups: [OutfitSlotGroup] = []
        for item in orderedItems {
            if let index = groups.firstIndex(where: { $0.slot == item.slot }) {
                groups[index] = OutfitSlotGroup(slot: item.slot, items: groups[index].items + [item])
            } else {
                groups.append(OutfitSlotGroup(slot: item.slot, items: [item]))
            }
        }
        return groups
    }
}

private struct OutfitRow: View {
    @Environment(\.modelContext) private var context
    let outfit: Outfit

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(outfit.displayName)
                        .font(Theme.font(16, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.inkFaint)
                }

                Text("\(outfit.temperatureLabel) · \(outfit.seasons.map(\.displayName).joined(separator: "/"))")
                    .font(Theme.font(11))
                    .foregroundStyle(Theme.inkFaint)

                // 上衣一排、下装一排、鞋一排 —— 没有的部位不预留
                ForEach(outfit.slotGroups) { group in
                    HStack(alignment: .center, spacing: 10) {
                        Text(group.slot.displayName)
                            .font(Theme.font(11, weight: .medium))
                            .foregroundStyle(Theme.inkFaint)
                            .frame(width: 40, alignment: .leading)

                        HStack(spacing: 6) {
                            ForEach(group.items) { item in
                                TappablePhoto(
                                    mainName: item.clothing?.imageFile ?? "",
                                    thumbName: item.clothing?.thumbFile ?? "",
                                    title: item.clothing?.displayName ?? group.slot.displayName,
                                    size: 66,
                                    cornerRadius: 18
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(Theme.line, lineWidth: 1)
                                )
                            }
                        }

                        Spacer(minLength: 0)
                    }
                }
            }

            Button {
                outfit.isFavorite.toggle()
                try? context.save()
            } label: {
                Image(systemName: outfit.isFavorite ? "star.fill" : "star")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(outfit.isFavorite ? Theme.gold : Theme.inkFaint)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(PressableStyle())
        }
        .luckyCard(padding: 14, radius: 22)
    }
}

/// 点开一套搭配：大图、按部位一排一排摆
struct OutfitDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let outfit: Outfit

    @State private var showDeleteConfirm = false

    var body: some View {
        ZStack {
            LuckyBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    ForEach(outfit.slotGroups) { group in
                        groupSection(group)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
        }
        .presentationBackground(Theme.bg)
        .alert("删除这套搭配？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                context.delete(outfit)
                try? context.save()
                dismiss()
            }
        } message: {
            Text("只是删掉这套组合，衣服本身不会少。")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(outfit.displayName)
                        .font(Theme.font(24, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    Text("\(outfit.temperatureLabel) · \(outfit.seasons.map(\.displayName).joined(separator: "/"))")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.inkSoft)
                }

                Spacer()

                Button("完成") { dismiss() }
                    .font(Theme.font(15, weight: .semibold))
                    .foregroundStyle(Theme.primary)
            }

            HStack(spacing: 10) {
                Button {
                    outfit.isFavorite.toggle()
                    try? context.save()
                } label: {
                    Label(
                        outfit.isFavorite ? "已收藏" : "收藏",
                        systemImage: outfit.isFavorite ? "star.fill" : "star"
                    )
                }
                .buttonStyle(LuckySecondaryButtonStyle())

                Button {
                    showDeleteConfirm = true
                } label: {
                    Label("删除", systemImage: "trash")
                }
                .buttonStyle(LuckySecondaryButtonStyle())
            }
            .padding(.top, 2)
        }
        .padding(.top, 10)
    }

    private func groupSection(_ group: OutfitSlotGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: group.slot.displayName)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(group.items) { item in
                        VStack(spacing: 6) {
                            TappablePhoto(
                                mainName: item.clothing?.imageFile ?? "",
                                thumbName: item.clothing?.thumbFile ?? "",
                                title: item.clothing?.displayName ?? group.slot.displayName,
                                size: 116,
                                cornerRadius: 20
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Theme.line, lineWidth: 1)
                            )

                            Text(item.clothing?.displayName ?? "已删除的衣物")
                                .font(Theme.font(12, weight: .medium))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .frame(width: 116)

                            if group.items.count > 1 {
                                Text(group.label(for: item))
                                    .font(Theme.font(10))
                                    .foregroundStyle(Theme.inkFaint)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .luckyCard(padding: 14)
    }
}

/// 数据体检：把「录得不完整的地方」列出来，方便一点点补齐（DESIGN.md §6）。
struct DataHealthView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [Clothing]

    @State private var orphanCount = 0
    @State private var diskUsage: Int64 = 0

    var body: some View {
        NavigationStack {
            List {
                Section("待完善") {
                    healthRow("没有照片", items.filter { $0.imageFile.isEmpty && $0.thumbFile.isEmpty }.count)
                    healthRow("没有标季节", items.filter(\.seasons.isEmpty).count)
                    healthRow("没有标场景", items.filter(\.styleTags.isEmpty).count)
                    healthRow("超过 60 天没穿", items.filter { item in
                        guard let last = item.lastWorn else { return false }
                        let days = Calendar.current.dateComponents([.day], from: last, to: .now).day ?? 0
                        return days > 60
                    }.count)
                }

                Section("存储") {
                    healthRow("衣物总数", items.count)
                    LabeledContent("图片占用", value: ByteCountFormatter.string(fromByteCount: diskUsage, countStyle: .file))
                    LabeledContent("幽灵图片", value: "\(orphanCount) 个")
                }

                Section {
                    Text("幽灵图片 = 磁盘上存在、但数据库里已经没有引用的文件（多半是中途失败留下的）。")
                        .font(Theme.font(11))
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("数据体检")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .tint(Theme.primary)
                }
            }
            .task { await refresh() }
        }
    }

    private func healthRow(_ title: String, _ value: Int) -> some View {
        LabeledContent(title, value: "\(value)")
    }

    private func refresh() async {
        diskUsage = await ImageStore.shared.diskUsage()
        var known = Set<String>()
        for item in items {
            if !item.imageFile.isEmpty { known.insert(item.imageFile) }
            if !item.thumbFile.isEmpty { known.insert(item.thumbFile) }
            if !item.cutoutFile.isEmpty { known.insert(item.cutoutFile) }
        }
        orphanCount = await ImageStore.shared.orphanedFiles(knownNames: known).count
    }
}
