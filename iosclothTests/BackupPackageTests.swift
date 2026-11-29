import XCTest
import SwiftData
import UIKit
@testable import ioscloth

/// 完整备份包（数据 + 图片）的往返测试。
///
/// 这个测试存在的理由：用户真的用它换过一次手机，
/// 结果导出只有数据、照片一张没过去 —— **备份不能用，比没有备份更糟**。
@MainActor
final class BackupPackageTests: XCTestCase {

    private var container: ModelContainer!
    private var context: ModelContext!
    private var imageRoot: URL!
    private var imageStore: ImageStore!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let schema = Schema([Clothing.self, Outfit.self, OutfitItem.self, WearRecord.self])
        container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        context = container.mainContext

        imageRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("backup-test-\(UUID().uuidString)", isDirectory: true)
        imageStore = ImageStore(root: imageRoot)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: imageRoot)
        context = nil
        container = nil
        try super.tearDownWithError()
    }

    // MARK: - 导出

    func testExportPackageContainsDataAndImages() async throws {
        let item = try await makeItem(named: "白色衬衫")
        XCTAssertFalse(item.imageFile.isEmpty)

        let folder = try await BackupService.exportPackage(context: context, imageStore: imageStore)

        // 清单
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: folder.appendingPathComponent(BackupService.manifestName).path
            ),
            "必须有 wardrobe.json"
        )
        // 主图
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: folder.appendingPathComponent("Images/\(item.imageFile)").path
            ),
            "主图必须打包进去"
        )
        // 缩略图
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: folder.appendingPathComponent("Thumbs/\(item.thumbFile)").path
            ),
            "缩略图必须打包进去（和主图同名，必须分目录）"
        )
    }

    /// 主图和缩略图同名，放同一层会互相覆盖
    func testMainAndThumbDoNotCollide() async throws {
        let item = try await makeItem(named: "毛衣")
        let folder = try await BackupService.exportPackage(context: context, imageStore: imageStore)

        let main = try Data(contentsOf: folder.appendingPathComponent("Images/\(item.imageFile)"))
        let thumb = try Data(contentsOf: folder.appendingPathComponent("Thumbs/\(item.thumbFile)"))

        XCTAssertEqual(item.imageFile, item.thumbFile, "同名才需要分目录")
        XCTAssertLessThan(thumb.count, main.count, "缩略图应该明显更小，说明没被主图覆盖")
    }

    // MARK: - 导入

    func testImportPackageRestoresDataAndImages() async throws {
        _ = try await makeItem(named: "牛仔外套")
        _ = try await makeItem(named: "黑色长裤")
        let folder = try await BackupService.exportPackage(context: context, imageStore: imageStore)

        // 换一台"新手机"
        let schema = Schema([Clothing.self, Outfit.self, OutfitItem.self, WearRecord.self])
        let freshContainer = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        let freshContext = freshContainer.mainContext
        let freshRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("backup-new-\(UUID().uuidString)", isDirectory: true)
        let freshStore = ImageStore(root: freshRoot)
        defer { try? FileManager.default.removeItem(at: freshRoot) }

        let outcome = try await BackupService.importPackage(
            at: folder,
            into: freshContext,
            imageStore: freshStore
        )

        XCTAssertEqual(outcome.added, 2)
        XCTAssertGreaterThan(outcome.images, 0, "必须真的把图片拷过来了")

        let restored = try freshContext.fetch(FetchDescriptor<Clothing>())
        XCTAssertEqual(restored.count, 2)

        for item in restored {
            let image = await freshStore.load(named: item.imageFile)
            XCTAssertNotNil(image, "\(item.displayName) 的照片没恢复")
        }
    }

    func testImportIsIdempotent() async throws {
        _ = try await makeItem(named: "白T")
        let folder = try await BackupService.exportPackage(context: context, imageStore: imageStore)

        let first = try await BackupService.importPackage(at: folder, into: context, imageStore: imageStore)
        let second = try await BackupService.importPackage(at: folder, into: context, imageStore: imageStore)

        XCTAssertEqual(first.added, 0, "同一份数据导回自己身上，不该新增")
        XCTAssertEqual(second.added, 0)
        XCTAssertGreaterThan(first.skipped, 0)
    }

    /// 老备份（只有 json，没有图片）仍然能导
    func testLegacyJSONStillImports() async throws {
        _ = try await makeItem(named: "老数据")
        let json = try BackupService.exportToFile(context: context)

        let schema = Schema([Clothing.self, Outfit.self, OutfitItem.self, WearRecord.self])
        let freshContainer = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        let outcome = try await BackupService.importPackage(
            at: json,
            into: freshContainer.mainContext,
            imageStore: ImageStore(root: FileManager.default.temporaryDirectory.appendingPathComponent("legacy-\(UUID())"))
        )

        XCTAssertEqual(outcome.added, 1)
        XCTAssertEqual(outcome.images, 0, "老格式没有图片，如实返回 0")
    }

    func testImportRejectsFolderWithoutManifest() async throws {
        let empty = FileManager.default.temporaryDirectory.appendingPathComponent("empty-\(UUID())", isDirectory: true)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: empty) }

        do {
            _ = try await BackupService.importPackage(at: empty, into: context, imageStore: imageStore)
            XCTFail("没有 wardrobe.json 的文件夹应该报错")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("wardrobe.json"))
        }
    }

    // MARK: - 工具

    @discardableResult
    private func makeItem(named name: String) async throws -> Clothing {
        let item = Clothing(name: name, category: .top)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 2000)).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2000, height: 2000))
        }
        let saved = try await imageStore.save(image, id: item.id)
        item.imageFile = saved.main
        item.thumbFile = saved.thumb
        context.insert(item)
        try context.save()
        return item
    }
}
