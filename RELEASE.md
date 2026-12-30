# 好运衣橱 · 上架清单

App：好运衣橱（Good Luck Closet）
Bundle ID：`com.chuxinchen.ioscloth`
定价：免费，无 App 内购买

## 一、App Store Connect 要做的事

1. **付费开发者账号**（$99/年，团队 `D82BAYDAY7`，和「好运罐」同一个）。
2. **Bundle ID**：`com.chuxinchen.ioscloth` 已在开发者账号里注册（名字 `GoodLuckCloset`，id `C27Y4YK359`）。
3. **创建 App 记录**（网页后台才能建）：名称「好运衣橱」、Bundle ID 选上面那个、SKU `ioscloth001`、主语言简体中文。
4. **协议**：免费 App 不需要内购协议，但开发者账号的 Paid Applications 已签过即可。
5. **隐私政策 URL**：`https://tuichenchuxin.github.io/ioscloth-site/privacy.html`
   （源码在 `docs/site/`，GitHub 仓库 `tuichenchuxin/ioscloth-site`）。
6. **App 隐私标签**：位置（粗略位置）→ 仅 App 功能，不关联身份、不追踪；无其他数据收集。
   和工程里的 `ioscloth/Resources/PrivacyInfo.xcprivacy` 保持一致。
7. **年龄分级**：4+。
8. **出口合规**：`project.yml` 里已写 `ITSAppUsesNonExemptEncryption: NO`，提交时不用再回答。
9. **截图**：6.9 寸竖屏（1320×2868）必需，用 `docs/screenshots/01-home.png`～`05-closet.png`。
10. **上架文案**：见 `docs/app-store/metadata.md`（名称、副标题、描述、关键词、审核备注，可直接复制）。
11. **中国区**：上架中国大陆区前需要完成 App 备案（在云服务商/工信部 App 备案系统里提交 App 名称、
    包名、签名等）；只上架海外区不需要。
12. **版本号**：`project.yml` 已是 `MARKETING_VERSION: 1.0.0`、`CURRENT_PROJECT_VERSION: 1`。
    发下一版时加 build 号、重新 Archive、上传。

## 二、打包与上传

```bash
./scripts/archive-for-appstore.sh
# 产物 build/export/ioscloth.ipa（App Store 配置签名）
```

上传二选一：

- **命令行（App Store Connect API Key）**：

```bash
xcrun altool --upload-app -f build/export/ioscloth.ipa -t ios \
  --api-key <KEY_ID> --api-issuer <ISSUER_ID> --verbose
```

  本机已有的密钥是 `~/Documents/AuthKey_CQ8QZFM22S.p8`（key id `CQ8QZFM22S`，
  issuer `d0b7f1ba-9d15-4131-9d83-58f8acb6f4d4`），扫描 Web 上的密钥页面复制对应 issuer。

- **Xcode Organizer**：打开 `build/ioscloth.xcarchive` → Distribute App → App Store Connect → Upload。

上传后等几分钟处理完，在 App Store Connect 的 TestFlight 里能看到构建号。

## 三、截图

截图是**用 UI 测试跑出来的**（数据来自 `-uitest-seed-demo`：现画的衣服插画 + 两套搭配，
不碰真实衣物数据，也不往安装包里塞演示图）：

```bash
./scripts/screenshots.sh
```

5 张图在 `docs/screenshots/`：01 首页 / 02 自己搭一套 / 03 我的搭配 / 04 搭配详情 / 05 衣柜。

## 四、提交前自检

- [ ] `xcodegen generate` 后 `xcodebuild test` 全绿（本机 140 单测 + 11 UI 测试）
- [ ] 真机装新包测试一遍：录入（拍照 / 相册 / 自动去背景）、衣柜筛选、自己搭一套（含叠穿）、
      抽一签、保存搭配、导出 / 导入备份、定位授权与拒绝后手动温度
- [ ] App Store Connect 里构建号已处理完成
- [ ] 隐私政策链接能打开
- [ ] 截图按顺序上传（6.9 寸）
