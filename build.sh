#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="UnquarantineOpen.app"
EXT_NAME="UnquarantineFinderExt.appex"

STAGING_DIR="$(mktemp -d /tmp/unquarantine_build.XXXXXX)"
trap 'rm -rf "$STAGING_DIR"' EXIT

STAGING_APP="$STAGING_DIR/$APP_NAME"
APP_CONTENTS="$STAGING_APP/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_PLUGINS="$APP_CONTENTS/PlugIns"

EXT_DIR="$APP_PLUGINS/$EXT_NAME"
EXT_CONTENTS="$EXT_DIR/Contents"
EXT_MACOS="$EXT_CONTENTS/MacOS"

SDK_PATH="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx13.0"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR" "$APP_MACOS" "$EXT_MACOS"

echo "Compilando app anfitriona ($TARGET)..."
swiftc \
    -O \
    -sdk "$SDK_PATH" \
    -target "$TARGET" \
    -framework Cocoa \
    "$ROOT_DIR/Sources/HostApp/main.swift" \
    -o "$APP_MACOS/UnquarantineOpen"

echo "Compilando extensión FinderSync ($TARGET)..."
swiftc \
    -O \
    -parse-as-library \
    -application-extension \
    -module-name UnquarantineFinderExt \
    -sdk "$SDK_PATH" \
    -target "$TARGET" \
    -framework Cocoa \
    -framework FinderSync \
    -Xlinker -e -Xlinker _NSExtensionMain \
    "$ROOT_DIR/Sources/FinderExtension/FinderSync.swift" \
    -o "$EXT_MACOS/UnquarantineFinderExt"

cp "$ROOT_DIR/Resources/HostApp-Info.plist" "$APP_CONTENTS/Info.plist"
cp "$ROOT_DIR/Resources/FinderExt-Info.plist" "$EXT_CONTENTS/Info.plist"

echo "Limpiando atributos extendidos y firmando..."
xattr -cr "$STAGING_APP"
codesign --force --sign - --entitlements "$ROOT_DIR/Resources/FinderExt.entitlements" "$EXT_DIR"
codesign --force --sign - "$STAGING_APP"

ditto "$STAGING_APP" "$BUILD_DIR/$APP_NAME"
echo "Build listo en: $BUILD_DIR/$APP_NAME"
