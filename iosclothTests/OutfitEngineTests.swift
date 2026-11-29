import XCTest
@testable import ioscloth

final class OutfitEngineTests: XCTestCase {

    // MARK: - 固定种子必须可复现

    func testSameSeedProducesIdenticalOutfits() {
        let wardrobe = makeWardrobe()
        let request = OutfitRequest(temperature: 5, season: .winter, styles: [.commute], seed: 42)
        let candidates = OutfitEngine.candidates(from: wardrobe, request: request)

        let first = OutfitEngine.generate(from: candidates, request: request)
        let second = OutfitEngine.generate(from: candidates, request: request)

        XCTAssertEqual(first.count, second.count)
        for (a, b) in zip(first, second) {
            XCTAssertEqual(a.itemIDs, b.itemIDs, "固定种子下两次生成必须完全一样，否则测试没法信")
        }
    }

    // MARK: - 低温必须有外套

    func testColdWeatherAlwaysIncludesOuterwear() {
        let wardrobe = makeWardrobe()
        let request = OutfitRequest(temperature: -5, season: .winter, styles: [.casual], limit: 5, seed: 7)
        let candidates = OutfitEngine.candidates(from: wardrobe, request: request)
        let drafts = OutfitEngine.generate(from: candidates, request: request)

        XCTAssertFalse(drafts.isEmpty, "0°C 以下应该能搭出至少一套")
        for draft in drafts {
            XCTAssertFalse(draft.items(for: .outerwear).isEmpty, "低于 \(OutfitEngine.outerwearRequiredBelow)°C 必须有外套")
            XCTAssertFalse(draft.items(for: .top).isEmpty)
            XCTAssertFalse(draft.items(for: .bottom).isEmpty)
            XCTAssertFalse(draft.items(for: .shoes).isEmpty)
        }
    }

    func testHotWeatherDoesNotRequireOuterwear() {
        let wardrobe = makeWardrobe()
        let request = OutfitRequest(temperature: 30, season: .summer, styles: [.casual], limit: 3, seed: 3)
        let candidates = OutfitEngine.candidates(from: wardrobe, request: request)
        let drafts = OutfitEngine.generate(from: candidates, request: request)

        for draft in drafts {
            let hasTopAndBottom = !draft.items(for: .top).isEmpty && !draft.items(for: .bottom).isEmpty
            let hasDress = !draft.items(for: .dress).isEmpty
            XCTAssertTrue(hasTopAndBottom || hasDress, "上衣+下装 或 连衣裙，二者必居其一")
        }
    }

    // MARK: - 数量与去重

    func testGeneratesNoMoreThanRequestedLimit() {
        let request = OutfitRequest(temperature: 5, season: .winter, limit: 2, seed: 11)
        let candidates = OutfitEngine.candidates(from: makeWardrobe(), request: request)
        let drafts = OutfitEngine.generate(from: candidates, request: request)
        XCTAssertLessThanOrEqual(drafts.count, 2)
    }

    func testGeneratedOutfitsAreDistinct() {
        let request = OutfitRequest(temperature: 5, season: .winter, limit: 3, seed: 99)
        let candidates = OutfitEngine.candidates(from: makeWardrobe(), request: request)
        let drafts = OutfitEngine.generate(from: candidates, request: request)

        let signatures = drafts.map { $0.itemIDs }
        XCTAssertEqual(signatures.count, Set(signatures).count, "同一批里不该出现两套完全相同的搭配")
    }

    func testEmptyCandidatePoolReturnsNoOutfitsInsteadOfCrashing() {
        let request = OutfitRequest(temperature: 5, season: .winter, seed: 1)
        let drafts = OutfitEngine.generate(from: [ScoredClothing<TestItem>](), request: request)
        XCTAssertTrue(drafts.isEmpty)
    }

    func testIncompleteWardrobeReturnsNoOutfitsInsteadOfCrashing() {
        // 只有上衣，没有下装和鞋 → 搭不出来，但不该崩
        let onlyTops = [TestItem(name: "唯一上衣", seasons: [.winter], category: .top)]
        let request = OutfitRequest(temperature: 0, season: .winter, seed: 5)
        let candidates = OutfitEngine.candidates(from: onlyTops, request: request)
        XCTAssertTrue(OutfitEngine.generate(from: candidates, request: request).isEmpty)
    }

    // MARK: - 冲突规则

    func testAvoidRulesAreRespected() {
        let pants = TestItem(name: "条纹裤", seasons: [.winter], tempMin: -10, tempMax: 15, category: .bottom)
        let top = TestItem(
            name: "条纹上衣",
            seasons: [.winter],
            tempMin: -10,
            tempMax: 15,
            category: .top,
            avoidItemIDs: [pants.id]
        )
        let shoes = TestItem(name: "鞋", seasons: [.winter], tempMin: -20, tempMax: 20, category: .shoes)
        let outer = TestItem(name: "外套", seasons: [.winter], tempMin: -20, tempMax: 5, category: .outerwear)

        let wardrobe = [top, pants, shoes, outer]
        let request = OutfitRequest(temperature: 0, season: .winter, limit: 3, seed: 21)
        let candidates = OutfitEngine.candidates(from: wardrobe, request: request)
        let drafts = OutfitEngine.generate(from: candidates, request: request)

        for draft in drafts {
            let ids = draft.itemIDs
            XCTAssertFalse(
                ids.contains(top.id) && ids.contains(pants.id),
                "标了「别一起穿」的两件不该出现在同一套里"
            )
        }
    }

    // MARK: - 结构

    func testRequiredSlotsAlwaysIncludeTopBottomShoes() {
        let slots = OutfitEngine.requiredSlots(forTemperature: 20)
        XCTAssertEqual(Set(slots), Set([.top, .bottom, .shoes]))
    }

    func testOuterwearRequiredBelowThreshold() {
        XCTAssertLessThan(OutfitEngine.outerwearRequiredBelow, 12.1)
        XCTAssertGreaterThan(OutfitEngine.outerwearRequiredBelow, 11.9)
    }

    func testOrderedAssignmentsFollowDisplayOrder() {
        let request = OutfitRequest(temperature: -5, season: .winter, styles: [.casual], limit: 1, seed: 8)
        let candidates = OutfitEngine.candidates(from: makeWardrobe(), request: request)
        guard let draft = OutfitEngine.generate(from: candidates, request: request).first else {
            return XCTFail("低温下应该能搭出一套")
        }
        let orders = draft.orderedAssignments.map(\.slot.sortOrder)
        XCTAssertEqual(orders, orders.sorted(), "展示顺序必须是外套 → 上衣 → 下装 → 鞋")
    }

    // MARK: - 叠穿

    /// 冷天应该能搭出「打底 + 毛衣」的两层上装
    func testColdDayCanLayerTwoTops() {
        let wardrobe = layeredWardrobe()
        var found = false

        for seed in UInt64(1)...20 {
            let request = OutfitRequest(temperature: 5, season: .winter, limit: 5, seed: seed)
            let candidates = OutfitEngine.candidates(from: wardrobe, request: request)
            let drafts = OutfitEngine.generate(from: candidates, request: request)
            if drafts.contains(where: { $0.items(for: .top).count == 2 }) {
                found = true
                break
            }
        }
        XCTAssertTrue(found, "5°C 下应该至少能搭出一次两层上装")
    }

    /// 内层必须更薄：温度上限不低于外层
    func testInnerLayerIsThinner() {
        let wardrobe = layeredWardrobe()
        for seed in UInt64(1)...20 {
            let request = OutfitRequest(temperature: 5, season: .winter, limit: 5, seed: seed)
            let candidates = OutfitEngine.candidates(from: wardrobe, request: request)
            for draft in OutfitEngine.generate(from: candidates, request: request) {
                let tops = draft.items(for: .top)
                guard tops.count == 2 else { continue }
                XCTAssertGreaterThanOrEqual(tops[0].tempMax, tops[1].tempMax, "内层（数组第一个）应该更薄")
            }
        }
    }

    /// 暖天不该叠穿，穿一件就好
    func testWarmDayDoesNotLayer() {
        let wardrobe = makeWardrobe()
        let request = OutfitRequest(temperature: 26, season: .summer, limit: 5, seed: 9)
        let candidates = OutfitEngine.candidates(from: wardrobe, request: request)
        let drafts = OutfitEngine.generate(from: candidates, request: request)

        XCTAssertFalse(drafts.isEmpty)
        XCTAssertTrue(drafts.allSatisfy { $0.items(for: .top).count <= 1 }, "26°C 不该叠穿")
    }

    /// 冷天：偏暖的薄上装会以「内搭」身份进候选池，
    /// 但主上装仍必须是温度匹配的那件（5°C 不能把衬衫当外套穿）
    func testWarmerTopEntersPoolAsInnerLayerWhenCold() {
        let thin = TestItem(name: "衬衫", seasons: [.summer], tempMin: 15, tempMax: 28, category: .top)
        let winterTop = TestItem(name: "厚毛衣", seasons: [.winter], tempMin: -5, tempMax: 10, category: .top)
        let pants = TestItem(name: "羊毛裤", seasons: [.winter], tempMin: -5, tempMax: 10, category: .bottom)
        // 5°C 低于 outerwearRequiredBelow，必须有一件外套，否则整套搭不出来
        let coat = TestItem(name: "羽绒服", seasons: [.winter], tempMin: -15, tempMax: 5, category: .outerwear)

        let request = OutfitRequest(temperature: 5, season: .winter, limit: 5, seed: 3)
        let candidates = OutfitEngine.candidates(from: [thin, winterTop, pants, coat], request: request)
        XCTAssertEqual(candidates.count, 4, "薄衬衫应该以「内搭」身份进池")

        let drafts = OutfitEngine.generate(from: candidates, request: request)
        XCTAssertFalse(drafts.isEmpty)
        for draft in drafts {
            let tops = draft.items(for: .top)
            XCTAssertEqual(tops.last?.name, "厚毛衣", "主上装必须是温度匹配的那件")
            if tops.count == 2 {
                XCTAssertEqual(tops.first?.name, "衬衫", "衬衫只能当内层")
            }
        }
    }

    /// 暖天不会因为这个规则把冷天衣服硬塞进来
    func testColdOnlyOuterLayerNotForcedInWarmWeather() {
        let coat = TestItem(name: "大衣", seasons: [.winter], tempMin: -10, tempMax: 5, category: .top)

        let warm = OutfitRequest(temperature: 26, season: .summer)
        let ids = Set(OutfitEngine.candidates(from: [coat], request: warm).map(\.item.id))
        XCTAssertFalse(ids.contains(coat.id))
    }

    /// 叠穿的两件都要写进「穿过的」计数（保存逻辑依赖 allItems）
    func testDraftAllItemsIncludesEveryLayer() {
        let wardrobe = layeredWardrobe()
        let request = OutfitRequest(temperature: 5, season: .winter, limit: 5, seed: 4)
        let candidates = OutfitEngine.candidates(from: wardrobe, request: request)

        for draft in OutfitEngine.generate(from: candidates, request: request) {
            let expected = draft.assignments.values.reduce(0) { $0 + $1.count }
            XCTAssertEqual(draft.allItems.count, expected)
            XCTAssertEqual(draft.itemIDs.count, expected, "同一套里不该有重复衣物")
        }
    }

    private func layeredWardrobe() -> [TestItem] {
        [
            TestItem(name: "打底衫", seasons: [.winter], tempMin: 8, tempMax: 22, category: .top, isLayerable: true),
            TestItem(name: "厚毛衣", seasons: [.winter], tempMin: -5, tempMax: 10, category: .top),
            TestItem(name: "羊毛裤", seasons: [.winter], tempMin: -5, tempMax: 10, category: .bottom),
            TestItem(name: "羽绒服", seasons: [.winter], tempMin: -15, tempMax: 5, category: .outerwear),
            TestItem(name: "短靴", seasons: [.winter], tempMin: -5, tempMax: 15, category: .shoes),
        ]
    }
}
