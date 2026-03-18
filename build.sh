#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
APP_NAME="ClipBoard"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "🔨 正在编译 $APP_NAME..."

# 清理
rm -rf "$APP_BUNDLE"

# 创建 .app 目录结构
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# 复制 Info.plist
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/"

# 编译 Swift 源文件
swiftc \
    -o "$APP_BUNDLE/Contents/MacOS/$APP_NAME" \
    -framework Cocoa \
    -framework Carbon \
    -framework SwiftUI \
    -target arm64-apple-macos13.0 \
    -O \
    "$PROJECT_DIR/Sources/main.swift" \
    "$PROJECT_DIR/Sources/AppDelegate.swift" \
    "$PROJECT_DIR/Sources/ClipboardManager.swift" \
    "$PROJECT_DIR/Sources/ClipboardPanel.swift" \
    "$PROJECT_DIR/Sources/ClipboardHistoryView.swift" \
    "$PROJECT_DIR/Sources/ClipboardTableView.swift"

# 代码签名
codesign -f -s - "$APP_BUNDLE"

echo "✅ 编译成功！"
echo "📦 应用位置: $APP_BUNDLE"
echo ""
echo "运行: open \"$APP_BUNDLE\""
