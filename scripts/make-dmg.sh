#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="GlassNotch"
VERSION="${1:-1.0.0}"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
DMG_STAGING="$BUILD_DIR/dmg-staging"
TEMP_ASIF="$BUILD_DIR/$APP_NAME-temp.asif"
MOUNT_DIR="$BUILD_DIR/dmg-mount"
DMG_PATH="$BUILD_DIR/$APP_NAME-$VERSION.dmg"
ATTACHED_DEV=""

cleanup() {
    if [[ -n "$ATTACHED_DEV" ]]; then
        diskutil eject "$ATTACHED_DEV" >/dev/null 2>&1 || true
        ATTACHED_DEV=""
    elif [[ -d "$MOUNT_DIR" ]] && mount | grep -Fq " on $MOUNT_DIR "; then
        diskutil eject "$MOUNT_DIR" >/dev/null 2>&1 || true
    fi
    rm -rf "$MOUNT_DIR" "$TEMP_ASIF" "$DMG_STAGING"
}
trap cleanup EXIT

create_with_diskutil() {
    local staging_mb image_mb attach_output
    staging_mb="$(du -sm "$DMG_STAGING" | awk '{print $1}')" || return 1
    image_mb=$(( staging_mb + (staging_mb / 4) + 32 ))
    if (( image_mb < 64 )); then
        image_mb=64
    fi

    rm -rf "$TEMP_ASIF" "$MOUNT_DIR" || return 1
    mkdir -p "$MOUNT_DIR" || return 1

    diskutil image create blank \
        --format ASIF \
        --size "${image_mb}M" \
        --volumeName "$APP_NAME" \
        -fs APFS \
        "$TEMP_ASIF" || return 1

    attach_output="$(diskutil image attach --mountPoint "$MOUNT_DIR" "$TEMP_ASIF")" || return 1
    ATTACHED_DEV="$(printf '%s\n' "$attach_output" | awk '{for (i = 1; i <= NF; i++) if ($i ~ /^((\/dev\/)?disk[0-9]+)$/) {print $i; exit}}')"
    if [[ -z "$ATTACHED_DEV" ]]; then
        ATTACHED_DEV="$MOUNT_DIR"
    fi

    ditto "$APP_BUNDLE" "$MOUNT_DIR/$APP_NAME.app" || return 1
    ln -s /Applications "$MOUNT_DIR/Applications" || return 1

    sync
    diskutil eject "$ATTACHED_DEV" || return 1
    ATTACHED_DEV=""

    diskutil image create from \
        --format UDZO \
        "$TEMP_ASIF" \
        "$DMG_PATH" || return 1
}

create_with_hdiutil() {
    hdiutil create \
        -volname "$APP_NAME" \
        -srcfolder "$DMG_STAGING" \
        -ov \
        -format UDZO \
        "$DMG_PATH"
}

if [[ ! -d "$APP_BUNDLE" ]]; then
    echo "App bundle not found at $APP_BUNDLE — building first..."
    "$ROOT_DIR/scripts/build-app.sh"
fi

echo "Staging DMG contents..."
rm -rf "$DMG_STAGING" "$TEMP_ASIF" "$MOUNT_DIR" "$DMG_PATH"
mkdir -p "$DMG_STAGING"

ditto "$APP_BUNDLE" "$DMG_STAGING/$APP_NAME.app"
ln -s /Applications "$DMG_STAGING/Applications"

if command -v diskutil >/dev/null 2>&1 && diskutil image create --help 2>&1 | grep -q "blank"; then
    echo "Creating compressed DMG with diskutil image at $DMG_PATH..."
    if ! create_with_diskutil; then
        echo "Warning: diskutil image create failed; falling back to hdiutil create..." >&2
        if [[ -n "$ATTACHED_DEV" ]]; then
            diskutil eject "$ATTACHED_DEV" >/dev/null 2>&1 || true
            ATTACHED_DEV=""
        fi
        rm -rf "$MOUNT_DIR" "$TEMP_ASIF" "$DMG_PATH"
        create_with_hdiutil
    fi
else
    echo "Creating compressed DMG with hdiutil at $DMG_PATH..."
    create_with_hdiutil
fi

echo "Done! DMG ready at: $DMG_PATH"
ls -lh "$DMG_PATH"
