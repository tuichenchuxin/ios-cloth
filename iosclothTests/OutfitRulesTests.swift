import XCTest
import SwiftData
@testable import ioscloth

/// 「自己搭一套」的规则：完整性、缺失提示、区间推导、自动命名、部位互斥、**叠穿**。
final class OutfitRulesTests: XCTestCase {

    private func item(_ name: String, _ category: ClothingCategory) -> Clothing {
        Clothing(name: name, category: category)
    }

    private func selection(_ pairs: [(OutfitSlot, [Clothing])]) -> OutfitRules.Selection {
        Dictionary(uniqueKeysWithValues: pairs)
    }

    // MARK: - 完整性

    func testTopAndBottomIsComplete() {
        let pick = selection([
            (.top, [item("衬衫", .top)]),
            (.bottom, [item("牛仔裤", .bottom)]),
        ])
        XCTAssertTrue(OutfitRules.isComplete(pick))
        XCTAssertNil(OutfitRules.missingHint(pick))
    }

    func testDressAloneIsComplete() {
        XCTAssertTrue(OutfitRules.isComplete(selection([(.dress, [item("连衣裙", .dress)])])))
    }

    func testTopAloneIsIncomplete() {
        let pick = selection([(.top, [item("衬衫", .top)])])
        XCTAssertFalse(OutfitRules.isComplete(pick))
        XCTAssertEqual(OutfitRules.missingHint(pick), "还差：下装")
    }

    func testEmptySaysWhatIsMissing() {
        let hint = OutfitRules.missingHint([:])
        XCTAssertNotNil(hint)
        XCTAssertTrue(hint?.contains("上装") == true)
        XCTAssertTrue(hint?.contains("下装") == true)
    }

    /// 鞋和外套不强制：在家的搭配可能没有鞋
    func testShoesAndOuterwearAreOptional() {
        let pick = selection([
            (.top, [item("T恤", .top)]),
            (.bottom, [item("短裤", .bottom)]),
        ])
        XCTAssertTrue(OutfitRules.isComplete(pick))
    }

    // MARK: - 叠穿

    /// 一个部位放多件仍然算「有上装」，不该要求两件都满足什么
    func testMultipleTopsStillComplete() {
        let pick = selection([
            (.top, [item("打底衫", .top), item("毛衣", .top), item("衬衫外套", .top)]),
            (.bottom, [item("牛仔裤", .bottom)]),
        ])
        XCTAssertTrue(OutfitRules.isComplete(pick))
    }

    /// 多件下装也允许（打底裤 + 裙子）
    func testMultipleBottomsAllowed() {
        let pick = selection([
            (.top, [item("毛衣", .top)]),
            (.bottom, [item("打底裤", .bottom), item("半身裙", .bottom)]),
        ])
        XCTAssertTrue(OutfitRules.isComplete(pick))
    }

    /// 顺序 = 从里到外，加进去的顺序要保留
    func testTogglingAppendsInLayerOrder() {
        let inner = item("打底衫", .top)
        let middle = item("毛衣", .top)
        let outer = item("外套衬衫", .top)

        var pick: OutfitRules.Selection = [:]
        pick = OutfitRules.toggling(inner, in: .top, of: pick)
        pick = OutfitRules.toggling(middle, in: .top, of: pick)
        pick = OutfitRules.toggling(outer, in: .top, of: pick)

        XCTAssertEqual(OutfitRules.items(in: .top, of: pick).map(\.displayName), ["打底衫", "毛衣", "外套衬衫"])
    }

    /// 再点一次同一件 = 取消
    func testTogglingSameItemRemovesIt() {
        let shirt = item("衬衫", .top)
        var pick = OutfitRules.toggling(shirt, in: .top, of: [:])
        XCTAssertEqual(OutfitRules.items(in: .top, of: pick).count, 1)

        pick = OutfitRules.toggling(shirt, in: .top, of: pick)
        XCTAssertTrue(OutfitRules.items(in: .top, of: pick).isEmpty)
        XCTAssertNil(pick[.top], "清空后应该整条置空，不要留空数组")
    }

    /// 加第二件上装**不能**把第一件清掉 —— 那正是叠穿
    func testAddingSecondTopKeepsFirst() {
        let first = item("打底衫", .top)
        let second = item("毛衣", .top)
        var pick = OutfitRules.toggling(first, in: .top, of: [:])
        pick = OutfitRules.toggling(second, in: .top, of: pick)

        XCTAssertEqual(OutfitRules.items(in: .top, of: pick).count, 2)
    }

    func testClearingSlotRemovesAllLayers() {
        let pick: OutfitRules.Selection = [.top: [item("A", .top), item("B", .top)]]
        let cleared = OutfitRules.clearing(.top, in: pick)
        XCTAssertNil(cleared[.top])
    }

    // MARK: - 温度区间

    func testTemperatureRangeCoversAllLayers() {
        let base = Clothing(name: "打底", category: .top, tempMin: 10, tempMax: 26)
        let sweater = Clothing(name: "毛衣", category: .top, tempMin: -5, tempMax: 12)
        let coat = Clothing(name: "大衣", category: .outerwear, tempMin: -10, tempMax: 8)

        let range = OutfitRules.temperatureRange(of: [base, sweater, coat])
        XCTAssertEqual(range.min, -10, accuracy: 0.01, "取所有成员里最低的下限")
        XCTAssertEqual(range.max, 26, accuracy: 0.01, "取所有成员里最高的上限")
    }

    func testTemperatureRangeOfEmptyIsZero() {
        let range = OutfitRules.temperatureRange(of: [])
        XCTAssertEqual(range.min, 0)
        XCTAssertEqual(range.max, 0)
    }

    // MARK: - 自动命名

    func testAutoNameFollowsSlotOrder() {
        let pick = selection([
            (.shoes, [item("短靴", .shoes)]),
            (.top, [item("米色毛衣", .top)]),
            (.outerwear, [item("黑色大衣", .outerwear)]),
        ])
        // 顺序：外套 → 上装 → 鞋
        XCTAssertEqual(OutfitRules.autoName(pick), "黑色大衣 + 米色毛衣 + 短靴")
    }

    /// 同部位多件时，按叠穿顺序取名
    func testAutoNameKeepsLayerOrder() {
        let pick: OutfitRules.Selection = [
            .top: [item("打底衫", .top), item("毛衣", .top)],
        ]
        XCTAssertEqual(OutfitRules.autoName(pick), "打底衫 + 毛衣")
    }

    func testAutoNameCapsAtThreeItems() {
        let pick = selection([
            (.outerwear, [item("大衣", .outerwear)]),
            (.top, [item("毛衣", .top), item("衬衫", .top)]),
            (.bottom, [item("裤子", .bottom)]),
            (.shoes, [item("鞋", .shoes)]),
        ])
        let name = OutfitRules.autoName(pick)
        XCTAssertEqual(name.components(separatedBy: " + ").count, 3, "最多取 3 件，太长没法看")
    }

    func testAutoNameOfEmpty() {
        XCTAssertEqual(OutfitRules.autoName([:]), "我的搭配")
    }

    // MARK: - 部位互斥

    func testDressHidesTopAndBottom() {
        let slots = OutfitRules.visibleSlots(for: [.dress: [item("连衣裙", .dress)]])
        XCTAssertFalse(slots.contains(.top))
        XCTAssertFalse(slots.contains(.bottom))
        XCTAssertTrue(slots.contains(.shoes))
    }

    func testTopHidesDress() {
        let slots = OutfitRules.visibleSlots(for: [.top: [item("衬衫", .top)]])
        XCTAssertFalse(slots.contains(.dress))
        XCTAssertTrue(slots.contains(.bottom))
    }

    /// 选连衣裙要清掉**所有**上下装（含叠穿的多件）
    func testPickingDressClearsAllTopAndBottomLayers() {
        var pick: OutfitRules.Selection = [
            .top: [item("打底", .top), item("毛衣", .top)],
            .bottom: [item("打底裤", .bottom), item("裙子", .bottom)],
        ]
        pick = OutfitRules.toggling(item("连衣裙", .dress), in: .dress, of: pick)

        XCTAssertNil(pick[.top])
        XCTAssertNil(pick[.bottom])
        XCTAssertEqual(OutfitRules.items(in: .dress, of: pick).count, 1)
    }

    func testSelectingTopClearsDress() {
        XCTAssertEqual(OutfitRules.slotsToClear(whenPicking: .top), [.dress])
        XCTAssertEqual(OutfitRules.slotsToClear(whenPicking: .bottom), [.dress])
    }

    func testOtherSlotsClearNothing() {
        XCTAssertTrue(OutfitRules.slotsToClear(whenPicking: .shoes).isEmpty)
        XCTAssertTrue(OutfitRules.slotsToClear(whenPicking: .bag).isEmpty)
        XCTAssertTrue(OutfitRules.slotsToClear(whenPicking: .outerwear).isEmpty)
    }

    func testVisibleSlotsIncludesAllWhenEmpty() {
        let slots = OutfitRules.visibleSlots(for: [:])
        XCTAssertTrue(slots.contains(.top))
        XCTAssertTrue(slots.contains(.bottom))
        XCTAssertTrue(slots.contains(.dress))
        XCTAssertEqual(slots.count, 7)
    }
}
