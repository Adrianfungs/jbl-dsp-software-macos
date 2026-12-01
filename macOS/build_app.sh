#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="JBL DSP Software"
APP_BUNDLE="$PROJECT_ROOT/${APP_NAME}.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

# macOS 27 Command Line Tools MacOSX27.0.sdk references SwiftUIMacros.StateMacro
# which is only bundled inside full Xcode.app; fall back to MacOSX15.2.sdk / MacOSX26.5.sdk when needed.
SDK_FLAGS=()
if [[ -z "${SDKROOT:-}" ]]; then
    CLT_SDKS="/Library/Developer/CommandLineTools/SDKs"
    ACTIVE_DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
    if [[ "$ACTIVE_DEV_DIR" == "/Library/Developer/CommandLineTools" ]]; then
        if [[ -d "$CLT_SDKS/MacOSX15.2.sdk" ]]; then
            export SDKROOT="$CLT_SDKS/MacOSX15.2.sdk"
        elif [[ -d "$CLT_SDKS/MacOSX26.5.sdk" ]]; then
            export SDKROOT="$CLT_SDKS/MacOSX26.5.sdk"
        fi
    fi
fi

SCRATCH_PATH="/tmp/jbl-dsp-swiftbuild"

echo "[1/4] Building arm64 release binary via SwiftPM (SDK: ${SDKROOT:-default})..."
cd "$SCRIPT_DIR"
swift build -c release --arch arm64 --build-system native --disable-sandbox --scratch-path "$SCRATCH_PATH"

BIN_DIR="$(swift build -c release --arch arm64 --build-system native --disable-sandbox --scratch-path "$SCRATCH_PATH" --show-bin-path)"
BIN_PATH="$BIN_DIR/JBLDSPSoftware"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: compiled binary not found at $BIN_PATH"
    exit 1
fi

echo "[2/4] Assembling app bundle at $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Copy app icon
cp "$SCRIPT_DIR/AppIcon.icns" "$RES_DIR/AppIcon.icns"

# Copy PNG resources directly to Contents/Resources (Bundle.main fallback) AND SwiftPM resource bundle
cp "$SCRIPT_DIR/Sources/JBLDSPSoftware/Resources/"*.png "$RES_DIR/"
for b in "$BIN_DIR"/*.bundle; do
    if [[ -d "$b" ]]; then
        cp -R "$b" "$RES_DIR/"
    fi
done

echo "[3/4] Writing Info.plist..."
cat > "$CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>JBL DSP Software</string>
    <key>CFBundleDisplayName</key>
    <string>JBL DSP Software</string>
    <key>CFBundleIdentifier</key>
    <string>com.jbl.dsp.software.macos</string>
    <key>CFBundleVersion</key>
    <string>1.0.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>JBL DSP Software</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSArchitecturePriority</key>
    <array>
        <string>arm64</string>
    </array>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "[4/4] Ad-hoc signing app bundle..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Done! App bundle ready at: $APP_BUNDLE"
