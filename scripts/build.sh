#!/bin/bash
# CheckList.app 을 Xcode 프로젝트 없이 swiftc 로 빌드한다.
# 사용: ./scripts/build.sh   (출력: 프로젝트 루트의 CheckList.app)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/src"
APP="$ROOT/CheckList.app"
BIN_DIR="$APP/Contents/MacOS"
BIN="$BIN_DIR/CheckList"

BUNDLE_ID="com.okestro.checklist"
APP_NAME="CheckList"
VERSION="1.0.0"

echo "▶ 이전 빌드 제거"
rm -rf "$APP"
mkdir -p "$BIN_DIR" "$APP/Contents/Resources"

echo "▶ swiftc 컴파일 (arm64, swift 5 모드)"
swiftc \
  -swift-version 5 \
  -O \
  -o "$BIN" \
  "$SRC/Model.swift" \
  "$SRC/ContentView.swift" \
  "$SRC/AppDelegate.swift" \
  "$SRC/main.swift" \
  -framework AppKit \
  -framework SwiftUI \
  -framework ServiceManagement

echo "▶ Info.plist 생성"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>              <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>       <string>복약 체크리스트</string>
    <key>CFBundleExecutable</key>        <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>        <string>${BUNDLE_ID}</string>
    <key>CFBundlePackageType</key>       <string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key>           <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>    <string>13.0</string>
    <key>LSUIElement</key>               <true/>
    <key>NSHighResolutionCapable</key>   <true/>
    <key>NSPrincipalClass</key>          <string>NSApplication</string>
</dict>
</plist>
PLIST

echo "▶ 애드혹 코드서명 (로컬 실행/로그인아이템 안정화용)"
codesign --force --deep --sign - "$APP" 2>/dev/null || echo "  (codesign 생략 — 미설치/실패, 로컬 실행엔 무방)"

echo "✅ 빌드 완료: $APP"
