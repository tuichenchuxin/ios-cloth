import SwiftUI
import SwiftData

/// 自己搭一套：按部位一行一行挑衣服，随时保存。
///
/// 这是 App 的**核心功能** —— 用户要的是「我自己挑衣服配成一套」，
/// 随机推荐只是不知道穿什么时的辅助。
///
/// 交互要点：
/// - 一行一个部位，点一下弹出该部位的候选（只列**在穿**的衣服）
/// - **一个部位可以放多件**，按点的顺序叠穿（打底 → 中间层 → 外套）
/// - 已选的部位显示叠放的缩略图和名称，再点可以加/减
/// - 选了连衣裙会自动隐藏并清空上装/下装（连衣裙自带上下身）
/// - 底部实时提示「还差什么」，凑齐才能保存
struct OutfitBuilderView: View {
    /// 参考温度：用来把候选按当前天气排序，方便先看到合适的
    let temperature: Double?
    let season: Season

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(filter: #Predicate<Clothing> { $0.statusRaw == "wearing" })
    private var wearingItems: [Clothing]

    @State private var selection: OutfitRules.Selection = [:]
    @State private var pickingSlot: OutfitSlot?
    @State private var name = ""

    var body: some View {
        ZStack {
            LuckyBackground()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    slotsCard
                    nameCard
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            saveBar
        }
        .presentationBackground(Theme.bg)
        .sheet(item: $pickingSlot) { slot in
            SlotPickerSheet(
                slot: slot,
                temperature: temperature,
                items: candidates(for: slot),
                selected: OutfitRules.items(in: slot, of: selection),
                onToggle: { item in
                    withAnimation(.easeOut(duration: 0.15)) {
                        selection = OutfitRules.toggling(item, in: slot, of: selection)
                    }
                },
                onClear: {
                    withAnimation(.easeOut(duration: 0.15)) {
                        selection = OutfitRules.clearing(slot, in: selection)
                    }
                },
                onDone: { pickingSlot = nil }
            )
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack {
            Button("取消") { dismiss() }
                .font(Theme.font(15, weight: .medium))
                .foregroundStyle(Theme.inkSoft)

            Spacer()

            VStack(spacing: 1) {
                Text("自己搭一套")
                    .font(Theme.font(17, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text("\(season.displayName)\(temperature.map { " · \(Int($0.rounded()))°C" } ?? "")")
                    .font(Theme.font(10))
                    .foregroundStyle(Theme.inkFaint)
            }

            Spacer()

            // 占位，让标题居中
            Text("取消").font(Theme.font(15)).opacity(0)
        }
        .padding(.top, 6)
    }

    // MARK: - 部位

    private var slotsCard: some View {
        let visibleSlots = OutfitRules.visibleSlots(for: selection)

        return VStack(spacing: 0) {
            if let hint = OutfitRules.missingHint(selection) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 13))
                    Text(hint)
                        .font(Theme.font(12, weight: .medium))
                    Spacer()
                }
                .foregroundStyle(Theme.goldDeep)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.goldLight)
                )
                .padding(.bottom, 10)
            }

            ForEach(Array(visibleSlots.enumerated()), id: \.element) { index, slot in
                slotRow(slot)

                if index < visibleSlots.count - 1 {
                    Divider()
                        .background(Theme.line)
                        .padding(.leading, 66)
                }
            }
        }
        .luckyCard(padding: 14)
    }

    private func slotRow(_ slot: OutfitSlot) -> some View {
        let picked = OutfitRules.items(in: slot, of: selection)

        return Button {
            pickingSlot = slot
        } label: {
            HStack(spacing: 12) {
                stackedThumbnails(picked)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(slot.displayName)
                            .font(Theme.font(10, weight: .medium))
                            .foregroundStyle(Theme.inkFaint)

                        if picked.count > 1 {
                            Text("\(picked.count) 件")
                                .font(Theme.font(9, weight: .bold))
                                .foregroundStyle(Theme.primary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Theme.primaryLight))
                        }
                    }

                    Text(picked.isEmpty ? "点一下挑，可叠穿" : picked.map(\.displayName).joined(separator: "、"))
                        .font(Theme.font(15, weight: picked.isEmpty ? .regular : .semibold))
                        .foregroundStyle(picked.isEmpty ? Theme.inkFaint : Theme.ink)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
            .padding(.vertical, 9)
            // 关键：让整行都可点。否则中间那段 Spacer 不接收点击，
            // 用户点在行的空白处会没反应（自己测的时候也踩到了）。
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("slot-\(slot.rawValue)")
    }

    /// 同部位多件时叠放展示，最多露 3 张
    private func stackedThumbnails(_ items: [Clothing]) -> some View {
        ZStack(alignment: .leading) {
            if items.isEmpty {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Theme.bg)
                    .frame(width: 52, height: 52)
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    )
                    .overlay {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.inkFaint)
                    }
            } else {
                ForEach(Array(items.prefix(3).enumerated()), id: \.offset) { index, item in
                    PhotoThumbnailView(thumbName: item.thumbFile, mainName: item.imageFile)
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Theme.ink.opacity(0.12), lineWidth: 1)
                        )
                        .offset(x: CGFloat(index) * 9)
                        .zIndex(Double(index))
                }
            }
        }
        .frame(width: 52 + 18, height: 52, alignment: .leading)
    }

    // MARK: - 名字

    private var nameCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "给这套起个名字", trailing: "可留空")

            TextField(OutfitRules.autoName(selection), text: $name)
                .font(Theme.font(15))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Theme.bg)
                )
        }
        .luckyCard()
    }

    // MARK: - 保存栏

    private var saveBar: some View {
        let complete = OutfitRules.isComplete(selection)

        return VStack(spacing: 0) {
            Button {
                save()
            } label: {
                Label("保存这套", systemImage: "checkmark")
            }
            .buttonStyle(LuckyPrimaryButtonStyle())
            .disabled(!complete)
            .opacity(complete ? 1 : 0.45)
            .accessibilityIdentifier("保存")
            .accessibilityLabel("保存")
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 8)
        }
        .background(
            LinearGradient(
                colors: [Theme.bg.opacity(0), Theme.bg.opacity(0.95), Theme.bg],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // MARK: - 数据

    /// 该部位的候选：只列在穿的、分类能对上的
    private func candidates(for slot: OutfitSlot) -> [Clothing] {
        wearingItems
            .filter { $0.category.slot == slot }
            .sorted { lhs, rhs in
                // 先把符合当前温度的排在前面，其次是最近录入的
                let lhsFit = temperature.map { lhs.matches(temperature: $0, tolerance: 5) } ?? false
                let rhsFit = temperature.map { rhs.matches(temperature: $0, tolerance: 5) } ?? false
                if lhsFit != rhsFit { return lhsFit }
                return lhs.createdAt > rhs.createdAt
            }
    }

    // MARK: - 保存

    private func save() {
        guard OutfitRules.isComplete(selection) else { return }

        let outfit = Outfit(
            name: name.trimmingCharacters(in: .whitespaces),
            seasons: [season]
        )
        let range = OutfitRules.temperatureRange(of: OutfitRules.allItems(selection))
        outfit.tempMin = range.min
        outfit.tempMax = range.max
        context.insert(outfit)

        // 同一部位可能有多件：layerIndex 记住从里到外的顺序
        for slot in OutfitRules.visibleSlots(for: selection) {
            for (layer, item) in OutfitRules.items(in: slot, of: selection).enumerated() {
                let outfitItem = OutfitItem(slot: slot, clothing: item, layer: layer)
                outfitItem.outfit = outfit
                context.insert(outfitItem)
            }
        }

        try? context.save()
        dismiss()
    }
}

// MARK: - 部位候选选择

/// 某个部位的候选衣物网格。
///
/// 这里是**多选**：点一件加入（再点取消），点「完成」收起。
/// 一个部位放多件 = 叠穿，比如上装里同时选打底衫和毛衣。
private struct SlotPickerSheet: View {
    let slot: OutfitSlot
    let temperature: Double?
    let items: [Clothing]
    let selected: [Clothing]
    let onToggle: (Clothing) -> Void
    let onClear: () -> Void
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 10)]

    var body: some View {
        NavigationStack {
            ZStack {
                LuckyBackground()

                if items.isEmpty {
                    LuckyEmptyState(
                        title: "这个部位还没有衣服",
                        message: "先去衣柜里加几件「\(slot.displayName)」，\n并且状态是「在穿」。"
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(items) { item in
                                Button {
                                    onToggle(item)
                                } label: {
                                    candidateCard(item)
                                }
                                .buttonStyle(PressableStyle())
                                .accessibilityIdentifier("candidate-\(item.displayName)")
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle(selected.isEmpty ? "选\(slot.displayName)" : "选\(slot.displayName) · 已选 \(selected.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("清空") { onClear() }
                        .tint(Theme.inkSoft)
                        .disabled(selected.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { onDone() }
                        .font(Theme.font(15, weight: .bold))
                        .tint(Theme.primary)
                        .accessibilityIdentifier("picker-done")
                }
            }
        }
        .presentationBackground(Theme.bg)
    }

    private func candidateCard(_ item: Clothing) -> some View {
        let position = selected.firstIndex(where: { $0.id == item.id })

        return VStack(alignment: .leading, spacing: 5) {
            PhotoThumbnailView(thumbName: item.thumbFile, mainName: item.imageFile)
                .frame(height: 108)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(position == nil ? Theme.line : Theme.primary, lineWidth: position == nil ? 1 : 2.5)
                }
                .overlay(alignment: .topTrailing) {
                    if let position {
                        // 显示叠穿顺序：第 1 件是最里层
                        Text("\(position + 1)")
                            .font(Theme.font(11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Theme.primary))
                            .padding(6)
                    }
                }

            Text(item.displayName)
                .font(Theme.font(13, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)

            Text(item.temperatureLabel)
                .font(Theme.font(10))
                .foregroundStyle(Theme.inkFaint)
        }
    }
}
