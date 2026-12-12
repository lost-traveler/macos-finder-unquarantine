#!/bin/zsh
set -euo pipefail

APP_DST="/Applications/UnquarantineOpen.app"
EXT_ID="com.luismercado.UnquarantineOpen.FinderExt"

echo "Disabling Finder extension..."
pluginkit -e ignore -i "$EXT_ID" || true

if [[ -d "$APP_DST" ]]; then
    pluginkit -r "$APP_DST/Contents/PlugIns/UnquarantineFinderExt.appex" || true
    rm -rf "$APP_DST"
fi

killall Finder || true
echo "Uninstalled."
