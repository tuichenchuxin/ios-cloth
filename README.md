# ios-cloth 好运衣橱

一个 iPhone 衣柜 App：把衣服拍进手机，按**季节 + 温度区间**筛选，**自己挑几件搭成一套**（核心功能），
也可以在没主意时让 App 推荐一套。全部数据只存在本机。

设计文档见 [DESIGN.md](DESIGN.md) —— 数据模型、推荐算法、里程碑、取舍理由都在那里。

## 现在做到哪了

| 里程碑 | 状态 |
|---|---|
| M0 工程地基（XcodeGen + 签名 + 跑通模拟器） | ✅ 完成 |
| M1 数据层（SwiftData 模型 + 图片落盘 + 推荐引擎 + 单测） | ✅ 完成 |
| M2 录入流程（模板拍照/自由拍照/相册 + 自动去背景 + **保存并继续**批量录入） | ✅ 完成 |
| M3 衣柜浏览（图墙/筛选/搜索/大图查看已可用；温度筛选、批量改状态待做） | 🟡 部分 |
| M4 **自己搭一套**（按部位挑、缺件提示、自动命名）+ 规则推荐（打分/理由/换一套） | ✅ 完成 |
| M5 穿着记录与反馈（模型已有，界面未做） | ⬜ |
| M6 真机 | ✅ **已装到「陈出新的iPhone」** |
| 上架 App Store | 🟡 材料已备齐（见 [RELEASE.md](RELEASE.md)），等提交审核 |

## 环境（本机实测）

| 项 | 版本 |
|---|---|
| macOS | 26.6.2 (25G83), arm64 |
| Xcode | 26.4 (17E192) |
| Swift | 6.3（工程 `SWIFT_VERSION = 5.9`） |
| 模拟器 | iOS 26.4 (23E244)，常用设备 `iPhone 17 Pro Max` |
| 部署目标 | iOS 18.0 |
| XcodeGen | 2.45.4（`/opt/homebrew/bin/xcodegen`） |
| 依赖 | **零第三方依赖** |

## 跑起来

`.xcodeproj` 是**生成物**，不进版本库（见 `.gitignore`）。改完 `project.yml` 或增删源文件后先重新生成：

```bash
xcodegen generate
```

构建 + 跑测试：

```bash
xcodebuild test -project ioscloth.xcodeproj -scheme ioscloth \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max,OS=latest'
```

装到模拟器并启动：

```bash
xcodebuild -project ioscloth.xcodeproj -scheme ioscloth \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max,OS=latest' \
  -configuration Release build

APP=$(ls -d ~/Library/Developer/Xcode/DerivedData/ioscloth-*/Build/Products/Release-iphonesimulator/ioscloth.app | head -1)
xcrun simctl boot "iPhone 17 Pro Max"
xcrun simctl install "iPhone 17 Pro Max" "$APP"
xcrun simctl launch "iPhone 17 Pro Max" com.chuxinchen.ioscloth
```

> 用 `-configuration Release` 装模拟器：Xcode 17+ 的 Debug 产物带 `.debug.dylib`，
> `simctl launch` 会被 SBMainWorkspace 拒绝。

端到端 UI 测试（会真的点界面，约 2 分钟）：

```bash
xcodebuild test -project ioscloth.xcodeproj -scheme ioscloth \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max,OS=latest' \
  -only-testing:iosclothUITests
```

> UI 测试要求模拟器相册里有照片。空的就先塞一张：
> `xcrun simctl addmedia "iPhone 17 Pro Max" 某张图.png`

也可以直接 `open ioscloth.xcodeproj` 用 Xcode 跑。

## 装到真机

现在用的是**付费开发者团队**（`D82BAYDAY7`，和「好运罐」同一个账号），证书一年有效，
不再需要每 7 天重装一次。

快速把 Debug 包装到真机：

```bash
./scripts/install-to-device.sh
```

**一条命令装全部自用 App**（衣橱 + RSSReader）：

```bash
./scripts/renew-all-apps.sh
```

（RSSReader 仍是免费 Personal Team，7 天有效期；`renew-all-apps.sh` 主要是给它用的。）

### 如果报 `No Accounts` / `No profiles`

说明 Xcode 里的 Apple ID 登录态丢了，**重建证书必须人工登录**（要密码 + 双重验证）：

1. 打开 Xcode → `Settings…`（⌘,）→ `Accounts`
2. 点左下角 `+` → `Apple ID` → 登录 `你的AppleID@example.com`
3. 再跑上面的脚本

> 诊断方法：`defaults read com.apple.dt.Xcode DVTDeveloperAccountManagerAppleIDLists`
> 如果输出是 `{ "IDE.Identifiers.Prod" = (); }`（空列表），就是这个原因。

### 如果装完却打不开（提示需要信任）

重建 profile 后，手机上要**重新信任一次**开发者证书：

设置 → 通用 → VPN 与设备管理 → 开发者 App → 选「Apple Development: 你的AppleID@example.com」→ 信任

信任一次即可，不需要重装。

前提：手机连上 Mac、解锁、信任过这台电脑。免费账号还有两个限制：
- 同时最多装 3 个 App（你的 RSSReader 已占 1 个）；
- 换手机/重装系统后要重新配对。

想一次解决，就买 $99/年的 Apple Developer Program。

## 已知噪音（不是 bug）

跑测试时终端会刷一堆 `CoreData: error: ... Sandbox access to file-write-create denied`。
这是测试宿主 App 首次启动时沙盒目录还没建好的瞬时报错，**测试全部通过、App 也正常**。
实测 App 启动后 `Library/Application Support/default.store` 会正常创建。

## 目录结构

```
project.yml                  XcodeGen 声明（工程的唯一事实来源）
ioscloth/
  App/        入口 · RootTabView · 预览数据
  Models/     Clothing · Outfit · WearRecord · Enums
  Services/   OutfitEngine（推荐）· ImageStore（图片）· ClothingService · BackupService
  Features/   Closet（衣柜）· Outfit（搭配）· Settings（设置）· Capture（录入）
  Resources/  Assets.xcassets · PrivacyInfo.xcprivacy
iosclothTests/   140 个单测（规则/打分 / 图片落盘 / 持久化 / 备份 / 相机几何）
iosclothUITests/ 11 个 UI 端到端（录入流程、自己搭一套、设置、App Store 截图）
scripts/        装真机 · 生成 App Store 截图 · 打上架包
docs/           App Store 文案、截图、支持与隐私政策网页
```

## 隐私

全部数据（含照片）只在这台手机的沙盒里。没有账号、没有后端、没有统计 SDK。

唯一联网的是查天气：授权定位后把经纬度发给 Open-Meteo 换气温（不含任何衣物信息，位置不保存）。
拒绝定位也能用，手动拖温度条即可。自动去背景用的是系统 Vision 框架，同样在本机完成。
隐私清单在 `ioscloth/Resources/PrivacyInfo.xcprivacy`，网页版政策在 `docs/site/privacy.html`。

## 上架

上架清单、App Store Connect 元数据、截图、支持网页见 [RELEASE.md](RELEASE.md) 和
[docs/app-store/metadata.md](docs/app-store/metadata.md)；网页源码在 `docs/site/`。

```bash
./scripts/screenshots.sh          # 重新生成 docs/screenshots 里的 5 张截图
./scripts/archive-for-appstore.sh # 打上架用的 IPA
```

## License

[MIT](LICENSE)
