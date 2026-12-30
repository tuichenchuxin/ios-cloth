import Foundation
import SwiftData
import UIKit

/// SwiftUI 预览用的内存数据库（Xcode 预览不该碰真实数据）
enum PreviewData {
    @MainActor
    static let container: ModelContainer = {
        let schema = Schema([Clothing.self, Outfit.self, OutfitItem.self, WearRecord.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        seed(container.mainContext)
        return container
    }()

    @MainActor
    static func seed(_ context: ModelContext) {
        let samples: [(String, ClothingCategory, String, [Season], Double, Double, [StyleTag], Bool)] = [
            ("黑色羊毛大衣", .outerwear, "大衣", [.winter], -5, 10, [.commute, .formal], false),
            ("米色高领毛衣", .top, "毛衣", [.winter, .autumn], 0, 14, [.commute], true),
            ("牛仔直筒裤", .bottom, "牛仔裤", [.spring, .autumn, .winter], 5, 22, [.casual], false),
            ("白色衬衫", .top, "衬衫", [.spring, .summer, .autumn], 15, 28, [.commute, .formal], true),
            ("灰色阔腿裤", .bottom, "阔腿裤", [.spring, .summer, .autumn], 16, 30, [.commute], false),
            ("藏青风衣", .outerwear, "风衣", [.spring, .autumn], 8, 20, [.commute, .casual], false),
            ("白色运动鞋", .shoes, "球鞋", [.spring, .summer, .autumn], 10, 32, [.casual, .sporty], true),
            ("黑色短靴", .shoes, "靴子", [.autumn, .winter], -5, 15, [.casual, .commute], false),
            ("碎花连衣裙", .dress, "连衣裙", [.summer], 22, 34, [.date, .casual], false),
        ]

        for sample in samples {
            let item = Clothing(
                name: sample.0,
                category: sample.1,
                subcategory: sample.2,
                seasons: sample.3,
                tempMin: sample.4,
                tempMax: sample.5,
                isLayerable: sample.7,
                styleTags: sample.6
            )
            context.insert(item)
        }

        try? context.save()
    }

    /// 演示数据（`-uitest-seed-demo`）：有插画、有现成的搭配，给截图和看排版用。
    /// 只在测试/截图时灌入；正常启动永远不会触发，插画也现画，不占安装包。
    @MainActor
    static func seedDemo(_ context: ModelContext) async {
        let samples: [(name: String, category: ClothingCategory, sub: String, seasons: [Season],
                       low: Double, high: Double, layerable: Bool, styles: [StyleTag],
                       color: String, art: DemoArtwork.Kind)] = [
            ("白色衬衫", .top, "衬衫", [.spring, .summer, .autumn], 15, 28, true, [.commute, .formal], "白色", .shirt),
            ("米色高领毛衣", .top, "毛衣", [.autumn, .winter], 0, 14, true, [.commute], "米色", .sweater),
            ("藏青风衣", .outerwear, "风衣", [.spring, .autumn], 8, 20, false, [.commute, .casual], "藏青", .trench),
            ("黑色羊毛大衣", .outerwear, "大衣", [.winter], -5, 10, false, [.commute, .formal], "黑色", .coat),
            ("牛仔直筒裤", .bottom, "牛仔裤", [.spring, .summer, .autumn, .winter], 5, 22, false, [.casual], "蓝色", .jeans),
            ("灰色阔腿裤", .bottom, "阔腿裤", [.spring, .summer, .autumn], 16, 30, false, [.commute], "灰色", .widePants),
            ("白色运动鞋", .shoes, "球鞋", [.spring, .summer, .autumn], 10, 32, true, [.casual, .sporty], "白色", .sneaker),
            ("黑色短靴", .shoes, "靴子", [.autumn, .winter], -5, 15, true, [.casual, .commute], "黑色", .boots),
            ("碎花连衣裙", .dress, "连衣裙", [.summer], 22, 34, false, [.date, .casual], "粉色", .dress),
            ("棕色托特包", .bag, "托特包", [.spring, .summer, .autumn, .winter], 0, 35, false, [.commute, .casual], "棕色", .tote),
        ]

        var byName: [String: Clothing] = [:]
        for sample in samples {
            let item = Clothing(
                name: sample.name,
                category: sample.category,
                subcategory: sample.sub,
                seasons: sample.seasons,
                tempMin: sample.low,
                tempMax: sample.high,
                isLayerable: sample.layerable,
                colorName: sample.color,
                styleTags: sample.styles
            )
            if let files = try? await ImageStore.shared.save(DemoArtwork.image(for: sample.art), id: item.id) {
                item.imageFile = files.main
                item.thumbFile = files.thumb
            }
            context.insert(item)
            byName[sample.name] = item
        }

        let outfits: [(name: String, members: [(OutfitSlot, String, Int)],
                       styles: [StyleTag], seasons: [Season], favorite: Bool)] = [
            ("风衣通勤", [(.outerwear, "藏青风衣", 0), (.top, "白色衬衫", 0),
                          (.bottom, "牛仔直筒裤", 0), (.shoes, "白色运动鞋", 0)],
             [.commute], [.spring, .autumn], true),
            ("大衣叠穿", [(.outerwear, "黑色羊毛大衣", 1), (.top, "米色高领毛衣", 0),
                          (.bottom, "灰色阔腿裤", 0), (.shoes, "黑色短靴", 0), (.bag, "棕色托特包", 0)],
             [.commute, .formal], [.autumn, .winter], false),
        ]

        for sample in outfits {
            let picked = sample.members.compactMap { byName[$0.1] }
            let range = OutfitRules.temperatureRange(of: picked)
            let outfit = Outfit(name: sample.name, styleTags: sample.styles, seasons: sample.seasons)
            outfit.tempMin = range.min
            outfit.tempMax = range.max
            outfit.isFavorite = sample.favorite
            context.insert(outfit)

            for member in sample.members {
                guard let item = byName[member.1] else { continue }
                let outfitItem = OutfitItem(slot: member.0, clothing: item, layer: member.2)
                outfitItem.outfit = outfit
                context.insert(outfitItem)
                outfit.items.append(outfitItem)
            }
        }

        try? context.save()
    }
}
