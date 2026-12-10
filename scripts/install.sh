#!/bin/bash
# Kikijima を Release でビルドし、/Applications に入れる（入れ直しにも使う）。
# 以後は Launchpad・Finder・Spotlight のアイコンをクリックするだけで起動できる。
#
# 使い方（リポジトリのどこからでも）: ./scripts/install.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Kikijima"
BUILT_APP="$ROOT/build/DerivedData/Build/Products/Release/$APP_NAME.app"
DEST="/Applications/$APP_NAME.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

if [ ! -w /Applications ]; then
  echo "エラー: /Applications に書き込めません。管理者のユーザーで実行してください。" >&2
  exit 1
fi

echo "==> Release でビルドしています…"
xcodebuild -project "$ROOT/Kikijima.xcodeproj" -scheme Kikijima -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath "$ROOT/build/DerivedData" -quiet build

# ad-hoc 署名はビルドのたびに変わるため、入れ直すたびに録音の許可が外れる。
if codesign -dv "$BUILT_APP" 2>&1 | grep -q "Signature=adhoc"; then
  cat >&2 <<'EOF'

警告: ad-hoc 署名でビルドされています。入れ直すたびに録音の許可が外れ、許可し直す必要があります。
      自分の証明書で署名すると許可が保たれます。Config/Local.xcconfig（git 管理外）を作り、
      次のように書いてください（証明書は `security find-identity -v -p codesigning` で確認できます）:

        CODE_SIGN_IDENTITY = <証明書の SHA-1、または一意に決まる証明書名>

EOF
fi

# 起動中なら終了してから置き換える（開発用のビルドから起動したものも同じアプリとして終了する）。
if pgrep -x "$APP_NAME" >/dev/null; then
  echo "==> 起動中の $APP_NAME を終了しています…"
  pkill -TERM -x "$APP_NAME" || true
  for _ in $(seq 1 50); do
    pgrep -x "$APP_NAME" >/dev/null || break
    sleep 0.1
  done
  if pgrep -x "$APP_NAME" >/dev/null; then
    pkill -KILL -x "$APP_NAME" || true
    sleep 0.5
  fi
fi

echo "==> $DEST に入れています…"
rm -rf "$DEST"
ditto "$BUILT_APP" "$DEST"
# Launchpad や Finder にすぐ新しいアイコンが出るよう、LaunchServices に登録し直す。
"$LSREGISTER" -f "$DEST" >/dev/null 2>&1 || true

echo
echo "インストールしました: $DEST"
echo "Launchpad・Finder の「アプリケーション」・Spotlight から $APP_NAME のアイコンをクリックすると起動します。"
