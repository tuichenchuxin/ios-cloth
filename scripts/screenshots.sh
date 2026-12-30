#!/usr/bin/env bash
#
# 重新生成 App Store 用的 5 张截图（6.9 寸，1320×2868）。
#
# 截图要真的点界面（自己搭一套、打开搭配详情），simctl 冷启截不了，
# 所以交给 UI 测试 AppStoreScreenshots 去点，再把测试附件导出来。
#
# 数据用 -uitest-seed-demo：现画的衣服插画，不碰真实衣物数据，
# 也不往安装包里塞演示图片。
#
# 用法：./scripts/screenshots.sh

set -euo pipefail

cd "$(dirname "$0")/.."

DEVICE="${DEVICE:-iPhone 17 Pro Max}"
OUT="$(pwd)/docs/screenshots"
RESULT="$PWD/build/screenshots.xcresult"

rm -rf "$RESULT" "$OUT"
mkdir -p "$OUT"

echo "==> 生成工程…"
xcodegen generate >/dev/null

echo "==> 跑截图测试（$DEVICE）…"
xcodebuild test -project ioscloth.xcodeproj -scheme ioscloth \
  -destination "platform=iOS Simulator,name=$DEVICE,OS=latest" \
  -only-testing:iosclothUITests/AppStoreScreenshots \
  -resultBundlePath "$RESULT" 2>&1 \
  | grep -E "TEST (SUCCEEDED|FAILED)|error:" | tail -2

echo "==> 导出截图…"
TMP="$(mktemp -d)"
xcrun xcresulttool export attachments --path "$RESULT" --output-path "$TMP" >/dev/null

python3 - "$TMP" "$OUT" <<'PY'
import json, pathlib, shutil, sys

src, dst = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
manifest = json.load(open(src / "manifest.json"))

rename = {
    "01-today": "01-home",
    "02-builder": "02-builder",
    "03-outfits": "03-outfits",
    "04-outfit-detail": "04-outfit-detail",
    "05-closet": "05-closet",
}

found = set()

def walk(node):
    if isinstance(node, dict):
        name = node.get("suggestedHumanReadableName") or ""
        file = node.get("exportedFileName")
        if name and file:
            key = name.split("_")[0]
            if key in rename:
                shutil.copy(src / file, dst / f"{rename[key]}.png")
                found.add(key)
        for value in node.values():
            walk(value)
    elif isinstance(node, list):
        for item in node:
            walk(item)

walk(manifest)

missing = set(rename) - found
if missing:
    sys.exit(f"缺少截图：{sorted(missing)}")
PY

rm -rf "$TMP"

echo
ls -lh "$OUT"
echo "✅ 完成：$OUT"
