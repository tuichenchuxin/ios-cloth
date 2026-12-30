#!/usr/bin/env bash
# 打一个可以上传 App Store Connect 的 IPA：先 Archive，再导出。
# 产物：build/ioscloth.xcarchive、build/export/ioscloth.ipa
#
# 导出用「手动签名」：这台 Mac 的 Xcode 不需要登录 Apple 账号，
# 用本机钥匙串里的 Apple Distribution 证书 + 已安装的 App Store 描述文件即可。
# 描述文件不在本机时，在 App Store Connect → 证书/描述文件 里新建一个 App Store 的
# （Bundle ID com.chuxinchen.ioscloth），下载双击安装，然后重跑这个脚本。
set -euo pipefail
cd "$(dirname "$0")/.."

TEAM_ID=${TEAM_ID:-D82BAYDAY7}
BUNDLE_ID=com.chuxinchen.ioscloth
ARCHIVE="$PWD/build/ioscloth.xcarchive"
EXPORT="$PWD/build/export"

xcodegen generate >/dev/null
rm -rf "$ARCHIVE" "$EXPORT"
mkdir -p "$EXPORT"

# 1) 归档（自动签名，只需要能签出设备包；导出时会重新用 App Store 签名）
xcodebuild -project ioscloth.xcodeproj -scheme ioscloth -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" -derivedDataPath /tmp/ioscloth-archive-dd \
  -allowProvisioningUpdates archive 2>&1 | grep -E "(error:|ARCHIVE (SUCCEEDED|FAILED))" | tail -3

# 2) 找到本机已安装的 App Store 描述文件（按 Bundle ID 匹配）
PROFILE_UUID=${PROFILE_UUID:-}
if [ -z "$PROFILE_UUID" ]; then
  for f in "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles/"*.mobileprovision; do
    [ -e "$f" ] || continue
    if security cms -D -i "$f" 2>/dev/null | grep -q "D82BAYDAY7.$BUNDLE_ID"; then
      PROFILE_UUID=$(security cms -D -i "$f" 2>/dev/null | awk '/<key>UUID<\/key>/{getline; gsub(/[[:space:]]*<string>|<\/string>.*/,""); print; exit}')
      [ -n "$PROFILE_UUID" ] && break
    fi
  done
fi
if [ -z "$PROFILE_UUID" ]; then
  echo "❌ 没找到 $BUNDLE_ID 的 App Store 描述文件"
  echo "   去 App Store Connect → 证书 → 描述文件 新建 App Store 类型（Bundle ID $BUNDLE_ID），下载后双击安装"
  exit 1
fi
echo "使用描述文件: $PROFILE_UUID"

# 3) 手动签名导出 IPA
cat > "$EXPORT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>teamID</key><string>${TEAM_ID}</string>
  <key>signingStyle</key><string>manual</string>
  <key>provisioningProfiles</key>
  <dict>
    <key>${BUNDLE_ID}</key><string>${PROFILE_UUID}</string>
  </dict>
  <key>uploadSymbols</key><true/>
  <key>destination</key><string>export</string>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$EXPORT" \
  -exportOptionsPlist "$EXPORT/ExportOptions.plist" 2>&1 \
  | grep -E "(error:|EXPORT (SUCCEEDED|FAILED))" | tail -3

echo "IPA: $EXPORT/ioscloth.ipa"
