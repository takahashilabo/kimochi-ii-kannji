#!/bin/bash
# ./build.sh          ビルドして build/iikanjikey.app を作る
# ./build.sh install  さらに ~/Library/Input Methods に入れる
set -euo pipefail
cd "$(dirname "$0")"
MODEL=../models/zenz-v3.2-small-Q5_K_M.gguf
swift build -c release
OUT=.build/out/Products/Release
APP=build/iikanjikey.app
rm -rf "$APP"
mkdir -p "$APP/Contents/"{MacOS,Frameworks,Resources/ja.lproj}
cp "$OUT/iikanjikey" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
cp Resources/InfoPlist.strings "$APP/Contents/Resources/ja.lproj/"
cp -R "$OUT"/*.bundle "$APP/Contents/Resources/"
cp -R "$OUT/ZenzBackend.framework" "$APP/Contents/Frameworks/"
cp "$MODEL" "$APP/Contents/Resources/zenz.gguf"
install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/iikanjikey"
codesign --force --deep --sign - "$APP"
"$APP/Contents/MacOS/iikanjikey" --check

if [ "${1:-}" = install ]; then
    DEST="$HOME/Library/Input Methods/iikanjikey.app"
    mkdir -p "$HOME/Library/Input Methods"
    # コピー途中のアプリが起動されて落ちないよう、別の場所にそろえてから一度で置き換える
    STAGE="$HOME/Library/.iikanjikey-staging.app"
    rm -rf "$STAGE"
    cp -R "$APP" "$STAGE"
    rm -rf "$DEST"
    mv "$STAGE" "$DEST"
    pkill -x iikanjikey || true
    echo "インストールしました: $DEST"
fi
