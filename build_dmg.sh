#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="BudsPop"
VERSION="${1:-1.0.1}"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
STAGE_DIR="$BUILD_DIR/dmg-staging"
DMG_PATH="$BUILD_DIR/${APP_NAME}-${VERSION}-macOS.dmg"
LATEST_DMG_PATH="$BUILD_DIR/${APP_NAME}-macOS.dmg"
SHA_PATH="$BUILD_DIR/SHA256SUMS.txt"

echo "==> 1. 构建 $APP_NAME.app ($VERSION) ..."
"$ROOT_DIR/build_app.sh" "$VERSION"

echo "==> 2. 准备 DMG 镜像内容（含 Applications 快捷替身）..."
rm -rf "$STAGE_DIR" "$DMG_PATH" "$LATEST_DMG_PATH"
mkdir -p "$STAGE_DIR"
cp -R "$APP_BUNDLE" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

echo "==> 3. 生成压缩 DMG 安装镜像 ..."
hdiutil create \
  -volname "$APP_NAME $VERSION" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH" >/dev/null

cp "$DMG_PATH" "$LATEST_DMG_PATH"
rm -rf "$STAGE_DIR"

echo "==> 4. 生成 SHA256 校验文件 ..."
(cd "$BUILD_DIR" && shasum -a 256 "$(basename "$DMG_PATH")" "$(basename "$LATEST_DMG_PATH")" > "$SHA_PATH")

echo "==> DMG 打包完成："
echo "    $DMG_PATH"
cat "$SHA_PATH"
