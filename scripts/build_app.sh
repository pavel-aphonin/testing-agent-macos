#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="MarkovAgent"
APP_VERSION="0.17.2"
BUILD_NUMBER="175"
DIST_DIR="${MARKOV_DIST_DIR:-$ROOT_DIR/dist}"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ZIP_OUTPUT="$DIST_DIR/MarkovAgent-macos-arm64.zip"

echo "=== [1/5] Compiling ${APP_NAME} v${APP_VERSION} (Swift Release, arm64) ==="
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "ERROR: Compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "=== [2/5] Compiling Focus icon for macOS ==="
TMP_ICON_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_ICON_DIR"' EXIT
xcrun actool "$ROOT_DIR/Branding/AppIcon.icon" --compile "$TMP_ICON_DIR" \
    --platform macosx --target-device mac --minimum-deployment-target 26.0 \
    --app-icon AppIcon --output-partial-info-plist "$TMP_ICON_DIR/Info.plist" \
    --output-format human-readable-text --warnings --errors
test -s "$TMP_ICON_DIR/AppIcon.icns" && test -s "$TMP_ICON_DIR/Assets.car"
rm -rf "$APP_BUNDLE" "$ZIP_OUTPUT"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$TMP_ICON_DIR/AppIcon.icns" "$TMP_ICON_DIR/Assets.car" "$RESOURCES_DIR/"
cp -R "$ROOT_DIR/Sources/MarkovAgent/Focus" "$RESOURCES_DIR/"

ENGINE="${MARKOV_EXPLORER_DIR:-$ROOT_DIR/../testing-agent-explorer-integration}"
test -f "$ENGINE/explorer/demo_byok.py"
mkdir -p "$RESOURCES_DIR/explorer"
git -C "$ENGINE" ls-files -z 'explorer/*.py' | (cd "$ENGINE" && tar -cf - --null -T -) | tar -xf - -C "$RESOURCES_DIR/explorer"
test -f "$RESOURCES_DIR/explorer/explorer/local_demo.py"
cp "$ENGINE/explorer/personal_keys.py" "$ENGINE/explorer/ai_telemetry.py" "$RESOURCES_DIR/explorer/explorer/"
xcrun swiftc -O "$ROOT_DIR/scripts/PersonalKey.swift" -o "$MACOS_DIR/MarkovKeychain"
cp "$ENGINE/pyproject.toml" "$RESOURCES_DIR/explorer/"

echo "=== [3/5] Assembling ${APP_BUNDLE} & Info.plist ==="
cp "$BIN_PATH" "$MACOS_DIR/${APP_NAME}"
chmod +x "$MACOS_DIR/${APP_NAME}"
strip -rSTx "$MACOS_DIR/${APP_NAME}" 2>/dev/null || true

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ru</string>
    <key>CFBundleDisplayName</key>
    <string>Марков Агент</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>ai.markov.agent.macos</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Марков Агент</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSScreenCaptureUsageDescription</key>
    <string>Марков Агент использует ScreenCaptureKit для трансляции экрана iOS Simulator в веб-интерфейс в реальном времени.</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeRole</key>
            <string>Editor</string>
            <key>CFBundleURLName</key>
            <string>ai.markov.agent.url</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>markov</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

printf "APPL????" > "$CONTENTS_DIR/PkgInfo"

echo "=== [4/5] Ad-hoc Codesigning ${APP_BUNDLE} ==="
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo "=== [5/5] Packaging ${ZIP_OUTPUT} ==="
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_OUTPUT"

echo ""
echo "✅ Build complete!"
ls -lh "$MACOS_DIR/${APP_NAME}" "$ZIP_OUTPUT"
