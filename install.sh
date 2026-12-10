#!/bin/bash
# GitHub의 최신 릴리스에서 TypePop을 받아 설치한다.
#
#   curl -fsSL https://raw.githubusercontent.com/devsehyeon/typepop/main/install.sh | bash
#
# 앱을 내려받아 이 프로젝트의 Developer ID로 서명되고 Apple 공증을 받았는지 확인한 뒤,
# /Applications(쓸 수 없으면 ~/Applications)에 넣고 연다. 다시 실행하면 최신 버전으로 바꿔 넣는다.
#
# 환경 변수:
#   INSTALL_DIR  /Applications 대신 설치할 폴더
set -euo pipefail

repo=devsehyeon/typepop
team=RN6SHJPKHL
bundle_id=dev.devsehyeon.typepop
app_name=TypePop.app
url=https://github.com/$repo/releases/latest/download/typepop.zip

fail() {
  printf '설치하지 못했어요: %s\n' "$*" >&2
  exit 1
}

[[ "$(uname -s)" == Darwin ]] || fail "macOS에서만 쓸 수 있는 앱이에요."
macos=$(sw_vers -productVersion)
(( ${macos%%.*} >= 14 )) || fail "macOS 14 이상이 필요해요. 이 Mac은 $macos예요."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "TypePop 최신 버전을 내려받는 중…"
curl -fsSL --retry 3 -o "$work/app.zip" "$url" || fail "내려받지 못했어요 ($url)."
ditto -x -k "$work/app.zip" "$work/unzipped" || fail "압축을 풀지 못했어요."
app="$work/unzipped/$app_name"
[[ -d "$app" ]] || fail "내려받은 파일에 $app_name이 없어요."

# 이 프로젝트가 서명하고 Apple이 공증한 앱만 설치한다.
codesign --verify --deep --strict "$app" 2>/dev/null || fail "앱 서명이 올바르지 않아요."
signature=$(codesign -dvv "$app" 2>&1)
grep -qx "TeamIdentifier=$team" <<<"$signature" || fail "이 프로젝트가 서명한 앱이 아니에요."
spctl --assess --type execute "$app" 2>/dev/null || fail "Apple 공증을 확인하지 못했어요."

dir=${INSTALL_DIR:-/Applications}
if [[ -z "${INSTALL_DIR:-}" && ! -w "$dir" ]]; then
  dir="$HOME/Applications"
fi
mkdir -p "$dir"
target="$dir/$app_name"

# 돌고 있으면 정상 종료를 먼저 요청해서 오늘 친 키 수를 저장하게 하고, 그래도 안 끝나면 끈다.
if pgrep -x TypePop >/dev/null; then
  osascript -e "tell application id \"$bundle_id\" to quit" >/dev/null 2>&1 || true
  for _ in {1..20}; do pgrep -x TypePop >/dev/null || break; sleep 0.1; done
  pkill -x TypePop 2>/dev/null || true
  sleep 0.5
fi
rm -rf "$target"
ditto "$app" "$target"
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$target/Contents/Info.plist")
echo "설치했어요: $target (버전 $version)"

open "$target"
cat <<'MSG'

처음 실행하면 안내 창이 열려요. 아래 두 권한은 macOS가 앱이나 스크립트가 대신 켜지 못하게
막아 두어서, 시스템 설정 › 개인정보 보호 및 보안에서 직접 켜야 해요.
  1. 입력 모니터링: 지금 친 키를 알아야 글자를 띄울 수 있어요. 켠 뒤에는 앱을 다시 열어요.
  2. 손쉬운 사용: 글자를 커서 바로 옆에 띄우려고 커서 위치를 읽어요.
그다음 아무 데서나 타자를 쳐 보세요. 친 내용은 저장하거나 어디로 보내지 않아요.
MSG
