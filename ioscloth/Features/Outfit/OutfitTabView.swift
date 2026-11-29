import SwiftUI
import SwiftData

/// 「今天穿什么」—— 默认 Tab，最高频的场景（DESIGN.md §6）。
///
/// 运势感来自三处：顶部的问候与日期、今日幸运色、以及把推荐结果做成「签文」。
struct OutfitTabView: View {
    @Environment(\.modelContext) private var context

    @Query(filter: #Predicate<Clothing> { $0.statusRaw == "wearing" })
    private var wearingItems: [Clothing]

    @State private var temperature: Double = 18
    @State private var season: Season = .current()
    @State private var styles: [StyleTag] = [.commute, .casual]
    @State private var drafts: [OutfitDraft<Clothing>] = []
    @State private var savedMessage: String?
    /// 自己搭一套
    @State private var isBuilding = false

    /// 衣柜空的时候，引导用户去衣柜 Tab
    var onOpenCloset: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header

                if wearingItems.isEmpty {
                    emptyState
                } else {
                    weatherCard
                    LuckyColorCard(color: luckyColor.color, name: luckyColor.name, note: luckyColor.note)
                    buildCTA
                    recommendationSection
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .overlay(alignment: .top) {
            if let savedMessage {
                Text(savedMessage)
                    .font(Theme.font(13, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.goldLight))
                    .shadow(color: Theme.shadow.opacity(0.15), radius: 10, y: 4)
                    .padding(.top, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $isBuilding) {
            OutfitBuilderView(temperature: temperature, season: season)
        }
        .onChange(of: temperature) { _, _ in generate() }
        .onChange(of: season) { _, _ in generate() }
        .onAppear { if drafts.isEmpty { generate() } }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.dateText)
                    .font(Theme.font(12, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)

                Text("\(Self.greeting)，今天穿什么")
                    .font(Theme.title)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 8)

            SealStamp(text: "好运", size: 46)
        }
        .padding(.top, 4)
    }

    private static var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: .now)
    }

    private static var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<11: "早上好"
        case 11..<14: "中午好"
        case 14..<18: "下午好"
        default: "晚上好"
        }
    }

    /// 今日幸运色：由当天在一年中的序号决定，同一天内不变
    private var luckyColor: (color: Color, name: String, note: String) {
        let options: [(Color, String, String)] = [
            (Theme.primary, "朱砂红", "有喜事的日子，穿红最提气"),
            (Theme.gold, "发财金", "适合戴点亮的东西出门"),
            (Theme.jade, "青玉绿", "心平气和，适合安静的一天"),
            (Color(hex: 0xE98C7D), "桃粉", "人缘不错，适合见朋友"),
            (Color(hex: 0x8F82C9), "藕荷紫", "适合做点自己想做的事"),
            (Color(hex: 0x4F9AA8), "湖水蓝", "脑子清楚，适合谈事情"),
        ]
        let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 0
        let pick = options[day % options.count]
        return (pick.0, pick.1, pick.2)
    }

    // MARK: - 天气卡
    //
    // v1 手动输入温度。接天气 API 需要付费开发者账号，等确认后再说（DESIGN.md D5）。

    private var weatherCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(Int(temperature.rounded()))")
                    .font(Theme.font(44, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text("°C")
                    .font(Theme.font(18, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .offset(y: -14)

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("今天体感")
                        .font(Theme.mini)
                        .foregroundStyle(Theme.inkFaint)
                    Text(season.displayName)
                        .font(Theme.font(13, weight: .bold))
                        .foregroundStyle(Theme.primary)
                }
            }

            Slider(value: $temperature, in: -15...38, step: 1)
                .tint(Theme.primary)

            HStack(spacing: 8) {
                ForEach(Season.allCases) { item in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { season = item }
                    } label: {
                        FilterChip(title: item.displayName, isActive: season == item)
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 0)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(StyleTag.allCases) { tag in
                        Button {
                            toggle(tag)
                        } label: {
                            FilterChip(
                                title: tag.displayName,
                                isActive: styles.contains(tag),
                                color: Theme.jade
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .luckyCard(padding: 16)
    }

    // MARK: - 自己搭一套（主功能）

    /// 主入口：自己挑衣服配一套。
    ///
    /// 刻意做成整块大卡片而不是普通按钮 —— 「自己搭」是这个 App 最主要的用法，
    /// 随机推荐只是「不知道穿什么」时的辅助。
    private var buildCTA: some View {
        Button {
            isBuilding = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.white.opacity(0.22))
                        .frame(width: 52, height: 52)
                    Image(systemName: "hanger")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("自己搭一套")
                        .font(Theme.font(18, weight: .bold))
                        .foregroundStyle(.white)
                    Text("从衣柜里挑上装、下装、鞋…")
                        .font(Theme.font(12))
                        .foregroundStyle(.white.opacity(0.85))
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.primary, Theme.primaryDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Theme.primary.opacity(0.32), radius: 16, x: 0, y: 8)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("自己搭一套")
    }

    // MARK: - 推荐

    private var recommendationSection: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "不知道穿什么？抽一签", trailing: "\(candidateCount) 件候选")

                Button {
                    withAnimation(.easeOut(duration: 0.2)) { generate() }
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.primary)
                        .padding(7)
                        .background(Circle().fill(Theme.primaryLight))
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("换一批")
                .accessibilityLabel("换一批")
            }

            if drafts.isEmpty {
                LuckyEmptyState(
                    title: "暂时搭不出来",
                    message: "这个温度下没有合适的衣服。\n可能是温度区间没标对，或者衣服还在「已收纳」状态。"
                )
            } else {
                ForEach(Array(drafts.enumerated()), id: \.offset) { index, draft in
                    OutfitCardView(
                        draft: draft,
                        onSave: { save(draft) },
                        onRegenerate: { regenerate(at: index) }
                    )
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            LuckyEmptyState(
                title: "衣柜是空的",
                message: "先去衣柜添几件衣服，\n这里就会开始给你搭。"
            ) {
                Button("去衣柜添加") { onOpenCloset() }
                    .buttonStyle(LuckyPrimaryButtonStyle())
                    .frame(width: 190)
            }
        }
        .padding(.top, 20)
    }

    // MARK: - 动作

    private var candidateCount: Int {
        OutfitEngine.candidates(from: wearingItems, request: currentRequest()).count
    }

    private func currentRequest(seed: UInt64? = nil) -> OutfitRequest {
        OutfitRequest(temperature: temperature, season: season, styles: styles, limit: 3, seed: seed)
    }

    private func toggle(_ tag: StyleTag) {
        if let index = styles.firstIndex(of: tag) {
            styles.remove(at: index)
        } else {
            styles.append(tag)
        }
    }

    private func generate() {
        let candidates = OutfitEngine.candidates(from: wearingItems, request: currentRequest())
        drafts = OutfitEngine.generate(from: candidates, request: currentRequest())
    }

    private func regenerate(at index: Int) {
        let candidates = OutfitEngine.candidates(from: wearingItems, request: currentRequest())
        // 生成几套候选，挑一个和当前这套成员不完全一样的
        let alternatives = OutfitEngine.generate(
            from: candidates,
            request: OutfitRequest(temperature: temperature, season: season, styles: styles, limit: 5)
        )
        let currentIDs = Set(drafts[index].itemIDs.map(\.uuidString))
        if let replacement = alternatives.first(where: { Set($0.itemIDs.map(\.uuidString)) != currentIDs }) {
            drafts[index] = replacement
        } else if let first = alternatives.first {
            drafts[index] = first
        }
    }

    private func save(_ draft: OutfitDraft<Clothing>) {
        let outfit = Outfit(
            name: "",
            styleTags: styles,
            seasons: [season],
            isGenerated: true
        )
        outfit.tempMin = draft.allItems.map(\.tempMin).min() ?? temperature
        outfit.tempMax = draft.allItems.map(\.tempMax).max() ?? temperature

        context.insert(outfit)
        for (slot, items) in draft.assignments {
            // 同一部位可能是叠穿的多件，数组顺序就是从里到外
            for (layer, item) in items.enumerated() {
                let outfitItem = OutfitItem(slot: slot, clothing: item, layer: layer)
                outfitItem.outfit = outfit
                context.insert(outfitItem)
                item.wearCount += 1
                item.lastWorn = .now
            }
        }

        try? context.save()
        withAnimation { savedMessage = "已存入「我的搭配」" }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation { savedMessage = nil }
        }
        generate()
    }
}
