import Foundation

/// 手动搭配的规则。全部是纯函数，便于单测。
///
/// 和 `OutfitEngine` 的分工：
/// - `OutfitEngine` 负责「推荐」（打分、随机组合）
/// - `OutfitRules` 负责「自己搭」时的校验、命名、区间推导
///
/// 一个部位可以放**多件**：真实穿搭就是要叠穿，
/// 比如「打底衫 + 毛衣 + 大衣」同属上装方向，只是层次不同。
/// 所以选择的数据结构是 `[部位: [衣物]]`，数组顺序就是**从里到外**的顺序。
enum OutfitRules {

    /// 选择结果：部位 → 该部位的衣物（数组顺序 = 从里到外）
    typealias Selection = [OutfitSlot: [Clothing]]

    // MARK: - 完整性

    /// 一套搭配要成立，至少满足其中一组：
    /// - 上装 + 下装
    /// - 连衣裙（自带上下身）
    ///
    /// 鞋、外套、包、配饰都不强制 —— 在家的搭配可能没有鞋，
    /// 强制要求只会让人烦。
    static func isComplete(_ selection: Selection) -> Bool {
        if !items(in: .dress, of: selection).isEmpty { return true }
        return !items(in: .top, of: selection).isEmpty && !items(in: .bottom, of: selection).isEmpty
    }

    /// 还缺什么。完整时返回 nil。
    static func missingHint(_ selection: Selection) -> String? {
        if isComplete(selection) { return nil }

        let hasTop = !items(in: .top, of: selection).isEmpty
        let hasBottom = !items(in: .bottom, of: selection).isEmpty
        if !hasTop, !hasBottom { return "还差：上装 + 下装（或一条连衣裙）" }
        if !hasTop { return "还差：上装" }
        if !hasBottom { return "还差：下装" }
        return "还差：上装 + 下装（或一条连衣裙）"
    }

    // MARK: - 成员

    static func items(in slot: OutfitSlot, of selection: Selection) -> [Clothing] {
        selection[slot] ?? []
    }

    /// 这套里的全部衣物（按部位顺序、部位内按叠穿顺序）
    static func allItems(_ selection: Selection) -> [Clothing] {
        orderedMembers(selection).map(\.item)
    }

    /// 按展示顺序排好的成员：先按部位，再按部位内的叠穿顺序
    static func orderedMembers(_ selection: Selection) -> [(slot: OutfitSlot, item: Clothing)] {
        selection
            .flatMap { slot, clothes in clothes.map { (slot: slot, item: $0) } }
            .sorted { lhs, rhs in
                if lhs.slot.sortOrder != rhs.slot.sortOrder {
                    return lhs.slot.sortOrder < rhs.slot.sortOrder
                }
                return false // 同部位保持传入顺序（稳定排序）
            }
    }

    // MARK: - 增删

    /// 在某部位加入一件：已经在里面就**移除**（点一下加、再点一下取消）。
    ///
    /// 同时处理连衣裙与上装/下装的互斥：加了裙子就清掉上下装，
    /// 加了上装或下装就清掉裙子。
    static func toggling(_ item: Clothing, in slot: OutfitSlot, of selection: Selection) -> Selection {
        var result = selection

        if items(in: slot, of: selection).contains(where: { $0.id == item.id }) {
            result[slot] = items(in: slot, of: selection).filter { $0.id != item.id }
            if result[slot]?.isEmpty == true { result[slot] = nil }
            return result
        }

        for other in slotsToClear(whenPicking: slot) {
            result[other] = nil
        }
        result[slot] = items(in: slot, of: selection) + [item]
        return result
    }

    /// 清空一个部位
    static func clearing(_ slot: OutfitSlot, in selection: Selection) -> Selection {
        var result = selection
        result[slot] = nil
        return result
    }

    /// 选了某个部位的内容时，需要连带清掉的部位（连衣裙 ↔ 上装/下装 互斥）
    ///
    /// 注意：只在**第一次往这个部位放衣服**时清；
    /// 往已有上装的部位继续加第二件，不能把别的上装清掉（那正是叠穿）。
    static func slotsToClear(whenPicking slot: OutfitSlot) -> [OutfitSlot] {
        switch slot {
        case .dress: [.top, .bottom]
        case .top, .bottom: [.dress]
        default: []
        }
    }

    // MARK: - 温度与命名

    /// 由成员衣物推导整段的适配温度区间：取各件下限的最小、上限的最大。
    ///
    /// 这个区间代表「这套衣服整体能穿的天气跨度」，用于在列表里按天气筛选和展示。
    static func temperatureRange(of items: [Clothing]) -> (min: Double, max: Double) {
        guard !items.isEmpty else { return (0, 0) }
        let mins = items.map(\.tempMin)
        let maxes = items.map(\.tempMax)
        return (mins.min() ?? 0, maxes.max() ?? 0)
    }

    /// 自动命名：按部位顺序取前 3 件，例如「黑色大衣 + 米色高领毛衣 + 牛仔裤」。
    static func autoName(_ selection: Selection) -> String {
        let names = orderedMembers(selection).prefix(3).map(\.item.displayName)
        guard !names.isEmpty else { return "我的搭配" }
        return names.joined(separator: " + ")
    }

    // MARK: - 可见部位

    /// 当前这套里哪些部位还有意义。
    ///
    /// 选了连衣裙就不该再让用户填上装/下装（连衣裙自带上下身），
    /// 反过来选了上装/下装也不该再显示连衣裙。
    static func visibleSlots(for selection: Selection) -> [OutfitSlot] {
        let bases: [OutfitSlot] = [.outerwear, .top, .bottom, .dress, .shoes, .bag, .accessory]
        if !items(in: .dress, of: selection).isEmpty {
            return bases.filter { $0 != .top && $0 != .bottom }
        }
        if !items(in: .top, of: selection).isEmpty || !items(in: .bottom, of: selection).isEmpty {
            return bases.filter { $0 != .dress }
        }
        return bases
    }
}
