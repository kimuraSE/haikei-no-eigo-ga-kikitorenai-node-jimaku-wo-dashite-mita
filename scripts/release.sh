#!/bin/bash
# 配布物（GitHub Releases の zip）を作り、Release を下書きで作る。
#
# 使い方（リポジトリのどこからでも）:
#   ./scripts/release.sh               zip を作り、v<版> の Release を下書きで作る
#   ./scripts/release.sh --no-upload   zip を作るところまで（試しに作るとき用）
#
# 配布物は、配布専用の自作証明書で署名する。証明書の名前は環境変数
# KIKIJIMA_RELEASE_IDENTITY で渡す（既定: "Kikijima Release"）。
# 署名や中身に個人を特定できる情報が混ざっていたら、配布物を作らずに止める。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IDENTITY="${KIKIJIMA_RELEASE_IDENTITY:-Kikijima Release}"
OUT="${ROOT}/build/release"
UPLOAD=1

for arg in "$@"; do
  case "$arg" in
    --no-upload) UPLOAD=0 ;;
    *) echo "エラー: 知らない引数です: $arg" >&2; exit 2 ;;
  esac
done

fail() {
  echo "エラー: $*" >&2
  exit 1
}

cd "${ROOT}"

# MARK: - 前提の確認

VERSION="$(xcodebuild -project Kikijima.xcodeproj -scheme Kikijima -configuration Release -showBuildSettings 2>/dev/null \
  | awk '$1 == "MARKETING_VERSION" { print $3; exit }')"
[ -n "${VERSION}" ] || fail "版（MARKETING_VERSION）を読めません。"
TAG="v${VERSION}"
NAME="Kikijima-${VERSION}"

if [ "${UPLOAD}" = 1 ]; then
  command -v gh >/dev/null || fail "gh（GitHub CLI）がありません。"
  [ -z "$(git status --porcelain)" ] || fail "コミットしていない変更があります。"
  [ "$(git branch --show-current)" = "main" ] || fail "main ブランチで実行してください。"
  git fetch -q origin main
  [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || fail "main が origin/main と一致していません（push してから実行してください）。"
  if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null || git ls-remote --exit-code --tags origin "refs/tags/${TAG}" >/dev/null 2>&1; then
    fail "タグ ${TAG} はすでにあります。MARKETING_VERSION を上げてください。"
  fi
fi

# 証明書は名前か SHA-1 で指定できる。署名には SHA-1 を使い、同じ名前の証明書があっても取り違えないようにする。
if [[ "${IDENTITY}" =~ ^[0-9A-Fa-f]{40}$ ]]; then
  MATCHES="$(security find-identity -p codesigning | grep -iE "^ *[0-9]+\) ${IDENTITY} \"" || true)"
else
  MATCHES="$(security find-identity -p codesigning | grep -F "\"${IDENTITY}\"" || true)"
fi
SIGN_HASHES="$(printf '%s\n' "${MATCHES}" | awk 'NF { print $2 }' | sort -u)"
case "$(printf '%s\n' "${SIGN_HASHES}" | grep -c .)" in
  0) fail "配布用の証明書「${IDENTITY}」がキーチェーンにありません（作り方は AGENTS.md の「リリース」を参照）。" ;;
  1) ;;
  *) fail "「${IDENTITY}」という名前の証明書が複数あります。不要なものを消すか、SHA-1 で指定してください。" ;;
esac
SIGN_HASH="${SIGN_HASHES}"
CERT_NAME="$(printf '%s\n' "${MATCHES}" | head -1 | sed -E 's/^[^"]*"(.*)".*$/\1/')"

# MARK: - ビルドと署名

echo "==> ${NAME} を Release でビルドしています…"
rm -rf "${OUT}"
mkdir -p "${OUT}"
# 開発用の証明書（Config/Local.xcconfig）が紛れ込まないよう、いったん ad-hoc でビルドする。
xcodebuild -project Kikijima.xcodeproj -scheme Kikijima -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath "${OUT}/DerivedData" -quiet \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build

STAGE="${OUT}/${NAME}"
APP="${STAGE}/Kikijima.app"
mkdir -p "${STAGE}"
ditto "${OUT}/DerivedData/Build/Products/Release/Kikijima.app" "${APP}"
cp LICENSE THIRD_PARTY_NOTICES.md "${STAGE}/"

echo "==> 証明書「${CERT_NAME}」で署名しています…"
codesign --force --sign "${SIGN_HASH}" --timestamp=none \
  --entitlements App/Kikijima.entitlements "${APP}"

# MARK: - 個人情報の検査（ひとつでも当たれば配布物を作らない）

echo "==> 署名と中身を検査しています…"
codesign --verify --strict --deep "${APP}" || fail "署名の検証に通りません。"

SIGN_INFO="$(codesign -dvv "${APP}" 2>&1)"
AUTHORITIES="$(printf '%s\n' "${SIGN_INFO}" | sed -n 's/^Authority=//p')"
[ "${AUTHORITIES}" = "${CERT_NAME}" ] \
  || fail "署名が配布用ではありません（署名者: $(printf '%s' "${AUTHORITIES}" | tr '\n' ' ')）。配布用の証明書だけで署名してください。"
printf '%s\n' "${SIGN_INFO}" | grep -qx "TeamIdentifier=not set" \
  || fail "署名にチーム ID が入っています。配布用の自作証明書で署名してください。"

CERT_DIR="$(mktemp -d)"
trap 'rm -rf "${CERT_DIR}"' EXIT
(cd "${CERT_DIR}" && codesign -d --extract-certificates "${APP}" 2>/dev/null)
SUBJECT="$(openssl x509 -inform DER -in "${CERT_DIR}/codesign0" -noout -subject -nameopt RFC2253 | sed 's/^subject=//')"
# 名前（CN）だけか、名前と国（C。証明書アシスタントでは空にできない）だけを許す。
case "${SUBJECT}" in
  "CN=${CERT_NAME}" | C=[A-Z][A-Z],"CN=${CERT_NAME}") ;;
  *) fail "証明書に名前と国以外の項目があります（${SUBJECT}）。名前だけの証明書を作り直してください。" ;;
esac

if find "${STAGE}" -type f -exec strings -a {} \; 2>/dev/null | grep -qiE "/Users/|$(id -un)"; then
  fail "配布物の中にホームのパスかユーザー名が含まれています。"
fi

# MARK: - zip

ZIP="${OUT}/${NAME}.zip"
(cd "${OUT}" && ditto -c -k --sequesterRsrc --keepParent "${NAME}" "${ZIP}")
SHA="$(shasum -a 256 "${ZIP}" | awk '{ print $1 }')"

echo
echo "配布物: ${ZIP}"
echo "SHA-256: ${SHA}"

if [ "${UPLOAD}" = 0 ]; then
  echo "（--no-upload のため、Release は作りません）"
  exit 0
fi

# MARK: - Release（下書き）

NOTES="${OUT}/notes.md"
cat > "${NOTES}" <<EOF
## Kikijima ${VERSION}

### 入れ方

1. 下の \`${NAME}.zip\` をダウンロードして展開し、\`Kikijima.app\` を「アプリケーション」フォルダに入れる。
2. 初回だけ、開こうとすると macOS に止められます。README の「初めて開くとき」の手順で「このまま開く」を選んでください。

### SHA-256

\`\`\`
${SHA}  ${NAME}.zip
\`\`\`
EOF

echo "==> Release ${TAG} を下書きで作っています…"
gh release create "${TAG}" "${ZIP}" --draft --target main --title "Kikijima ${VERSION}" --notes-file "${NOTES}"
echo "下書きを作りました。GitHub で中身を確かめてから公開してください。"
