#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="BudsPop"
BUNDLE_ID="com.budspop.app"
VERSION="${1:-1.0.3}"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "==> 1. 编译 Release 可执行文件..."
cd "$ROOT_DIR"
swift build -c release --disable-sandbox

BIN_PATH="$(swift build -c release --disable-sandbox --show-bin-path)/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "未找到编译产物: $BIN_PATH" >&2
  exit 1
fi

echo "==> 2. 组装 $APP_BUNDLE ..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# 如果存在 1024px 图标源文件，自动生成标准 macOS AppIcon.icns
ICON_SRC="$ROOT_DIR/Resources/AppIcon-1024.png"
ICON_ICNS="$ROOT_DIR/Resources/AppIcon.icns"
if [[ -f "$ICON_SRC" ]]; then
  echo "==> 2.5 生成 macOS AppIcon.icns ..."
  ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
  rm -rf "$ICONSET_DIR"
  mkdir -p "$ICONSET_DIR"
  for sz in 16 32 128 256 512; do
    sips -z $sz $sz "$ICON_SRC" --out "$ICONSET_DIR/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z $sz2 $sz2 "$ICON_SRC" --out "$ICONSET_DIR/icon_${sz}x${sz}@2x.png" >/dev/null
  done
  if ! iconutil -c icns "$ICONSET_DIR" -o "$ICON_ICNS" 2>/dev/null; then
    python3 - "$ICONSET_DIR" "$ICON_ICNS" <<'PY'
import os, struct, sys

iconset_dir, out_icns = sys.argv[1], sys.argv[2]
# macOS 标准 PNG-based ICNS chunk 映射
chunks_map = [
    (b"icp4", "icon_16x16.png"),
    (b"ic11", "icon_16x16@2x.png"),
    (b"icp5", "icon_32x32.png"),
    (b"ic12", "icon_32x32@2x.png"),
    (b"ic07", "icon_128x128.png"),
    (b"ic13", "icon_128x128@2x.png"),
    (b"ic08", "icon_256x256.png"),
    (b"ic14", "icon_256x256@2x.png"),
    (b"ic09", "icon_512x512.png"),
    (b"ic10", "icon_512x512@2x.png"),
]
body = bytearray()
for tag, fname in chunks_map:
    p = os.path.join(iconset_dir, fname)
    with open(p, "rb") as f:
        data = f.read()
    body += tag + struct.pack(">I", len(data) + 8) + data

with open(out_icns, "wb") as f:
    f.write(b"icns" + struct.pack(">I", len(body) + 8) + body)
PY
  fi
  rm -rf "$ICONSET_DIR"
fi

if [[ -f "$ICON_ICNS" ]]; then
  cp "$ICON_ICNS" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

if [[ -d "$ROOT_DIR/Resources/Themes" ]]; then
  cp -R "$ROOT_DIR/Resources/Themes" "$APP_BUNDLE/Contents/Resources/Themes"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>BudsPop</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>4</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>用于监听 OPPO / OnePlus / realme 与 Sony 耳机连接状态，显示原生电量弹窗与降噪控制。</string>
    <key>NSBluetoothPeripheralUsageDescription</key>
    <string>用于读取耳机电量与控制降噪、EQ、空间音频等功能。</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "==> 3. 进行本地 Ad-Hoc 签名..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> 完成！应用已生成："
echo "    $APP_BUNDLE"
echo "    运行命令: open \"$APP_BUNDLE\""
