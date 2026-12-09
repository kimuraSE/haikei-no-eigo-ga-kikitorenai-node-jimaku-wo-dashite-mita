#!/bin/bash
# 層の依存ルールを検査する（design D1）。
#  1. 内側の層（Domain / Application / Presentation）が許可リスト外のモジュールを import していないか
#  2. パッケージ内ターゲットの宣言外 import（逆向き依存など）がないか
#     （SwiftPM は既定では宣言外 import を見逃すため、明示的なチェックを有効にしてビルドする）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$ROOT/Packages/KikijimaKit"
status=0

allowed_for() {
  case "$1" in
    Domain)       echo "Foundation" ;;
    Application)  echo "Foundation Domain" ;;
    Presentation) echo "Foundation Observation Domain Application" ;;
  esac
}

for layer in Domain Application Presentation; do
  allowed=" $(allowed_for "$layer") "
  while IFS= read -r -d '' file; do
    # "import X" / "@testable import X" / "import struct X.Y" / "public import X" を拾う
    while IFS= read -r module; do
      [ -z "$module" ] && continue
      if [[ "$allowed" != *" $module "* ]]; then
        echo "NG: $layer は $module を import できません: ${file#$ROOT/}" >&2
        status=1
      fi
    done < <(sed -nE 's/^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*((public|package|internal|private|fileprivate)[[:space:]]+)?import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*).*/\6/p' "$file")
  done < <(find "$PKG/Sources/$layer" -name '*.swift' -print0)
done

if [ "$status" -ne 0 ]; then
  exit "$status"
fi

(cd "$PKG" && swift build --explicit-target-dependency-import-check error >/dev/null) || {
  echo "NG: パッケージ内ターゲットの宣言外 import があります（上のエラーを参照）" >&2
  exit 1
}

echo "OK: 層の import ルールを満たしています"
