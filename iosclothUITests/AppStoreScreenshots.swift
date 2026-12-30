import XCTest

/// 生成 App Store 用的 5 张截图（6.9 英寸，1320×2868）。
///
/// 数据来自 `-uitest-seed-demo`：现画的衣服插画 + 两套现成搭配。
/// 不碰真实衣物数据，也不往安装包里塞演示图片。
/// 用法见 scripts/screenshots.sh。
final class AppStoreScreenshots: XCTestCase {
    func testCaptureAll() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uitest-reset-data", "-uitest-seed-demo"]
        app.launch()
        // 等演示数据写入磁盘（10 件衣服 + 2 套搭配 + 图片编码）
        sleep(4)

        capture(app, "01-today")

        // 自己搭一套：挑一件上衣、一条裤子、一双鞋
        app.buttons["自己搭一套"].firstMatch.tap()
        sleep(1)
        for (slot, name) in [("top", "白色衬衫"), ("bottom", "灰色阔腿裤"), ("shoes", "白色运动鞋")] {
            app.buttons["slot-\(slot)"].firstMatch.tap()
            sleep(1)
            app.buttons["candidate-\(name)"].firstMatch.tap()
            sleep(1)
            app.buttons["picker-done"].firstMatch.tap()
            sleep(1)
        }
        capture(app, "02-builder")
        app.buttons["保存"].firstMatch.tap()
        sleep(2)

        app.buttons["tab-saved"].firstMatch.tap()
        sleep(1)
        capture(app, "03-outfits")

        // 打开第一套的详情
        let firstCard = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'outfit-'")).firstMatch
        firstCard.tap()
        sleep(1)
        capture(app, "04-outfit-detail")
        app.buttons["完成"].firstMatch.tap()
        sleep(1)

        app.buttons["tab-closet"].firstMatch.tap()
        sleep(1)
        capture(app, "05-closet")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
