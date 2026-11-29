import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var items: [Clothing]
    @Query private var outfits: [Outfit]

    /// 刚导出的备份包（文件夹），生成后可以分享或另存
    @State private var packageURL: URL?
    /// 正在把备份包交给系统「存储到文件」
    @State private var isExporting = false
    @State private var isWorking = false
    @State private var statusMessage: String?
    @State private var showDeleteConfirm = false
    @State private var isImporting = false
    @State private var showHealth = false
    /// 拍照/选图后是否自动去背景，默认开启
    @AppStorage(AppSettings.autoRemoveBackgroundKey) private var autoRemoveBackground = true

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                dataCard
                backupCard
                captureCard
                maintenanceCard
                aboutCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.folder, .json]
        ) { result in
            handleImport(result)
        }
        .sheet(isPresented: $isExporting) {
            if let packageURL {
                FolderExporter(url: packageURL) { isExporting = false }
                    .presentationDetents([.medium])
            }
        }
        .sheet(isPresented: $showHealth) {
            DataHealthView()
        }
        .alert("清空全部数据？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                do {
                    try BackupService.deleteEverything(in: context)
                    statusMessage = "已清空"
                } catch {
                    statusMessage = "清空失败：\(error.localizedDescription)"
                }
            }
        } message: {
            Text("衣物、搭配、穿着记录都会删除，且**无法撤销**。建议先导出备份。")
        }
        .alert("提示", isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button("好", role: .cancel) { statusMessage = nil }
        } message: {
            Text(statusMessage ?? "")
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("设置")
                    .font(Theme.title)
                    .foregroundStyle(Theme.ink)
                Text("好运衣橱 · v\(appVersion)")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer()

            CloverShape()
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                .frame(width: 34, height: 34)
                .opacity(0.8)
        }
    }

    // MARK: - 卡片

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "数据")

            HStack(spacing: 12) {
                statTile(value: "\(items.count)", unit: "件", label: "衣物")
                statTile(value: "\(outfits.count)", unit: "套", label: "搭配")
            }

            Text("所有数据都在这台手机上：没有账号、没有后端、不会上传。")
                .font(Theme.font(11))
                .foregroundStyle(Theme.inkFaint)
        }
        .luckyCard()
    }

    private func statTile(value: String, unit: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(Theme.font(26, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(unit)
                    .font(Theme.font(12, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
            }
            Text(label)
                .font(Theme.mini)
                .foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.bg)
        )
    }

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "备份")

            actionRow(isWorking ? "正在打包…" : "导出完整备份（含照片）", icon: "square.and.arrow.up") {
                exportPackage()
            }

            if let packageURL {
                ShareLink(item: packageURL) {
                    rowLabel("隔空投送 / 分享备份包", icon: "paperplane", tint: Theme.jade)
                }
            }

            actionRow("从备份导入", icon: "square.and.arrow.down") {
                isImporting = true
            }

            Text("备份是一个文件夹：数据 + 照片全在里面，换手机可以完整恢复。导入按 id 去重合并，不会覆盖已有数据；也兼容以前只含数据的 JSON。")
                .font(Theme.font(11))
                .foregroundStyle(Theme.inkFaint)
                .lineSpacing(2)
        }
        .luckyCard()
    }

    private var captureCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "录入")

            Toggle(isOn: $autoRemoveBackground) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("拍照后自动去背景")
                        .font(Theme.font(15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("用系统的主体识别把衣服抠出来放到白底上；识别不出来就保留原图。全部在本机处理，不联网。")
                        .font(Theme.font(11))
                        .foregroundStyle(Theme.inkFaint)
                        .lineSpacing(2)
                }
            }
            .tint(Theme.primary)
            .accessibilityIdentifier("auto-remove-background")
        }
        .luckyCard()
    }

    private var maintenanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "维护")

            actionRow("数据体检", icon: "stethoscope") {
                showHealth = true
            }

            Button {
                showDeleteConfirm = true
            } label: {
                rowLabel("清空全部数据", icon: "trash", tint: Theme.primaryDeep)
            }
            .buttonStyle(PressableStyle())
        }
        .luckyCard()
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "关于")
            infoRow("版本", appVersion)
            infoRow("最低系统", "iOS 18.0")
            infoRow("Bundle ID", "com.chuxinchen.ioscloth")
        }
        .luckyCard()
    }

    // MARK: - 行

    private func actionRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(title, icon: icon, tint: Theme.ink)
        }
        .buttonStyle(PressableStyle())
    }

    private func rowLabel(_ title: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint == Theme.ink ? Theme.primary : tint)
                .frame(width: 28, height: 28)
                .background(
                    Circle().fill(tint == Theme.ink ? Theme.primaryLight : tint.opacity(0.12))
                )

            Text(title)
                .font(Theme.font(15, weight: .medium))
                .foregroundStyle(tint)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(Theme.font(13))
                .foregroundStyle(Theme.inkSoft)
            Spacer()
            Text(value)
                .font(Theme.font(13, weight: .medium))
                .foregroundStyle(Theme.ink)
        }
    }

    // MARK: - 数据

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    private func exportPackage() {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let folder = try await BackupService.exportPackage(context: context)
                packageURL = folder
                isExporting = true
            } catch {
                statusMessage = "导出失败：\(error.localizedDescription)"
            }
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            isWorking = true
            Task {
                defer { isWorking = false }
                // fileImporter 给的 URL 在沙盒外，必须先申请访问权限
                let needsScope = url.startAccessingSecurityScopedResource()
                defer { if needsScope { url.stopAccessingSecurityScopedResource() } }

                do {
                    let outcome = try await BackupService.importPackage(at: url, into: context)
                    statusMessage = "导入完成：新增 \(outcome.added) 条，跳过 \(outcome.skipped) 条，图片 \(outcome.images) 张"
                } catch {
                    statusMessage = "导入失败：\(error.localizedDescription)"
                }
            }
        case .failure(let error):
            statusMessage = "选择文件失败：\(error.localizedDescription)"
        }
    }
}
