#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="release"
if [[ "${1:-}" == "--debug" ]]; then
    CONFIG="debug"
fi

APP_NAME="GlassNotch"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "Building $APP_NAME ($CONFIG)..."
cd "$ROOT_DIR"
BUILD_FLAGS=(-c "$CONFIG")
if [[ -n "${SWIFTPM_EXTRA_FLAGS:-}" ]]; then
    # shellcheck disable=SC2206
    BUILD_FLAGS+=($SWIFTPM_EXTRA_FLAGS)
fi
swift build "${BUILD_FLAGS[@]}" --product "$APP_NAME"

BIN_DIR="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path)"
EXECUTABLE="$BIN_DIR/$APP_NAME"

if [[ ! -f "$EXECUTABLE" ]]; then
    echo "Error: executable not found at $EXECUTABLE" >&2
    exit 1
fi

echo "Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$EXECUTABLE" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS/Info.plist"

if [[ -f "$ROOT_DIR/scripts/make-icon.swift" ]]; then
    if [[ -n "${SWIFT_MODULE_CACHE_PATH:-}" ]]; then
        ICON_CMD=(swift -module-cache-path "$SWIFT_MODULE_CACHE_PATH" "$ROOT_DIR/scripts/make-icon.swift" "$RESOURCES_DIR/AppIcon.icns")
    else
        ICON_CMD=(swift "$ROOT_DIR/scripts/make-icon.swift" "$RESOURCES_DIR/AppIcon.icns")
    fi
    if "${ICON_CMD[@]}" >/dev/null 2>&1; then
        echo "Generated AppIcon.icns"
    fi
fi

echo "Ad-hoc signing $APP_BUNDLE..."
codesign --force --deep --sign - --identifier "com.glassnotch.app" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "Done! App bundle ready at: $APP_BUNDLE"
