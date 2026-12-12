#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_SRC="$ROOT_DIR/build/UnquarantineOpen.app"
APP_DST="/Applications/UnquarantineOpen.app"
EXT_ID="com.luismercado.UnquarantineOpen.FinderExt"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

if [[ ! -d "$APP_SRC" ]]; then
    "$ROOT_DIR/build.sh"
fi

echo "Installing to $APP_DST..."
rm -rf "$APP_DST"
ditto "$APP_SRC" "$APP_DST"
xattr -cr "$APP_DST"

echo "Signing and verifying bundle in /Applications..."
codesign --force --sign - --entitlements "$ROOT_DIR/Resources/FinderExt.entitlements" "$APP_DST/Contents/PlugIns/UnquarantineFinderExt.appex"
codesign --force --sign - "$APP_DST"
codesign -vvv --deep --strict "$APP_DST"

echo "Registering app and Finder extension..."
"$LSREGISTER" -f -R -trusted "$APP_DST"
open -a "$APP_DST"
sleep 2

pluginkit -a "$APP_DST/Contents/PlugIns/UnquarantineFinderExt.appex" || true
pluginkit -e use -i "$EXT_ID" || true

echo "Restarting Finder..."
killall Finder || true

echo ""
echo "Installation complete."
echo "If the option does not appear right away, enable it in:"
echo "System Settings -> General -> Login Items & Extensions -> Finder Extensions"
