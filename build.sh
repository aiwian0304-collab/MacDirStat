#!/bin/bash
# 一键构建 MacDirStat.app（需要 macOS 自带 Command Line Tools，无需 Xcode 完整安装）
set -euo pipefail
cd "$(dirname "$0")"

APP="MacDirStat.app"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macos14.0"

echo "==> 清理旧产物"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> 编译 Swift 源码（${TARGET}）"
SDK="$(xcrun --show-sdk-path)"
swiftc -O -swift-version 5 -parse-as-library \
  -target "$TARGET" \
  -sdk "$SDK" \
  -framework SwiftUI -framework AppKit -framework CryptoKit -framework UniformTypeIdentifiers \
  -o "$APP/Contents/MacOS/MacDirStat" \
  Sources/*.swift

echo "==> 组装 App Bundle"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "==> 本机临时签名（ad-hoc）"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || codesign --force --deep --sign - "$APP"

echo "==> 完成：$(pwd)/$APP"
