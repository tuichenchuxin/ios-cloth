import SwiftUI

/// 一张搭配卡，做成**签文**的样子：左侧朱砂竖条写「上上签」，
/// 右侧是这套衣服和推荐理由。
///
/// 为什么用签文：「今天穿什么」本质是一次小小的求签，
/// 这个形状比普通卡片更贴题，也让「就这套」变得有仪式感。
struct OutfitCardView: View {
    let draft: OutfitDraft<Clothing>
    var onSave: () -> Void
    var onRegenerate: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            slipSpine
            content
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.card)
                .shadow(color: Theme.shadow.opacity(0.12), radius: 14, x: 0, y: 6)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    /// 左侧竖排「上上签」
    private var slipSpine: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            ForEach(Array("上上签".enumerated()), id: \.offset) { _, character in
                Text(String(character))
                    .font(Theme.font(15, weight: .black))
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 0)
        }
        .frame(width: 38)
        .frame(maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Theme.primary, Theme.primaryDeep],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("\(draft.season.displayName) · \(Int(draft.temperature.rounded()))°C")
                    .font(Theme.mini)
                    .foregroundStyle(Theme.inkSoft)

                Spacer()

                TagChip(text: "今日签", color: Theme.goldDeep)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(draft.orderedAssignments, id: \.item.id) { entry in
                        VStack(spacing: 5) {
                            TappablePhoto(
                                mainName: entry.item.imageFile,
                                thumbName: entry.item.thumbFile,
                                title: entry.item.displayName,
                                size: 92,
                                cornerRadius: 16
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Theme.line, lineWidth: 1)
                            )

                            Text(layerLabel(for: entry))
                                .font(Theme.font(10, weight: .medium))
                                .foregroundStyle(Theme.inkFaint)

                            Text(entry.item.displayName)
                                .font(Theme.font(11))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .frame(width: 92)
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            VStack(alignment: .leading, spacing: 4) {
                ForEach(draft.orderedAssignments, id: \.item.id) { entry in
                    HStack(alignment: .top, spacing: 6) {
                        Circle()
                            .fill(Theme.gold.opacity(0.55))
                            .frame(width: 4, height: 4)
                            .offset(y: 6)
                        Text("\(entry.item.displayName)　\(OutfitEngine.buildReason(item: entry.item, request: request))")
                            .font(Theme.font(11))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(2)
                    }
                }
            }

            HStack(spacing: 10) {
                Button {
                    onRegenerate()
                } label: {
                    Label("换一套", systemImage: "shuffle")
                }
                .buttonStyle(LuckySecondaryButtonStyle())

                Button {
                    onSave()
                } label: {
                    Label("就这套", systemImage: "checkmark")
                }
                .buttonStyle(LuckyPrimaryButtonStyle())
            }
        }
        .padding(14)
    }

    private var request: OutfitRequest {
        OutfitRequest(temperature: draft.temperature, season: draft.season)
    }

    /// 同部位多件时标出层次，避免两行都写「上衣」看不出先后
    private func layerLabel(for entry: (slot: OutfitSlot, item: Clothing)) -> String {
        let members = draft.items(for: entry.slot)
        guard members.count > 1,
              let index = members.firstIndex(where: { $0.id == entry.item.id }) else {
            return entry.slot.displayName
        }
        if index == 0 { return "\(entry.slot.displayName) · 内" }
        if index == members.count - 1 { return "\(entry.slot.displayName) · 外" }
        return "\(entry.slot.displayName) · 中"
    }
}
