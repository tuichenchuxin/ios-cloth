import SwiftUI
import SwiftData

/// 「我的搭配」—— 存下来的搭配 + 数据体检入口。
struct SavedOutfitsView: View {
    @Environment(\.modelContext) private var context
    @Query private var outfits: [Outfit]

    @State private var showHealthCheck = false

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
                OutfitRow(outfit: outfit)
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

private struct OutfitRow: View {
    @Environment(\.modelContext) private var context
    let outfit: Outfit

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: -10) {
                ForEach(Array(outfit.orderedItems.prefix(4).enumerated()), id: \.offset) { index, item in
                    TappablePhoto(
                        mainName: item.clothing?.imageFile ?? "",
                        thumbName: item.clothing?.thumbFile ?? "",
                        title: item.clothing?.displayName ?? item.slot.displayName,
                        size: 46,
                        cornerRadius: 14
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Theme.card, lineWidth: 2)
                    )
                    .zIndex(Double(4 - index))
                }
            }
            .frame(width: 120, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text(outfit.displayName)
                    .font(Theme.font(15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)

                Text("\(outfit.temperatureLabel) · \(outfit.seasons.map(\.displayName).joined(separator: "/"))")
                    .font(Theme.font(11))
                    .foregroundStyle(Theme.inkFaint)
            }

            Spacer(minLength: 0)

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
        .luckyCard(padding: 12, radius: 20)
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
