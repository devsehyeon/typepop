#!/bin/zsh
# 소스에서 TypePop을 Release로 빌드해 /Applications/TypePop.app에 설치하고 다시 연다. 개발용이다.
# 배포판을 받아 설치하려면 저장소 맨 위의 install.sh를 쓴다.
#
# 키체인에 있는 "Apple Development" 인증서로 서명한다. 권한(입력 모니터링, 손쉬운 사용)은 앱의
# 번들 ID와 서명으로 기억되므로, 매번 같은 인증서로 서명해 같은 자리에 설치하면 다시 설치해도
# 권한이 유지된다. 배포판(Developer ID 서명)과 이 빌드를 오가며 설치하면 서명이 달라져서 권한을
# 다시 켜야 한다.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST="/Applications/TypePop.app"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

# 빌드 결과는 이름이 .noindex로 끝나는 폴더에 둔다. 그래야 Spotlight가 빌드 폴더 안의 복사본을
# 또 하나의 TypePop 앱으로 보여 주지 않는다.
DERIVED="build/dd.noindex"

# 설치할 때마다 빌드 번호(CFBundleVersion)를 바꾼다. 시스템은 앱 아이콘을 경로·수정 시각·버전으로
# 캐시해서, 같은 번호로 덮어쓰면 Spotlight나 Launchpad에 예전 아이콘(또는 빈 아이콘)이 남는다.
# 권한은 빌드 번호가 아니라 번들 ID와 서명으로 기억되므로 번호가 바뀌어도 풀리지 않는다.
BUILD_NUMBER=$(date +%Y%m%d%H%M)

xcodebuild -project TypePop.xcodeproj -scheme TypePop -configuration Release \
  -derivedDataPath "$DERIVED" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" build -quiet

BUILT="$DERIVED/Build/Products/Release/TypePop.app"
codesign --verify --strict "$BUILT"

# 돌고 있으면 끄고 바꿔 넣는다.
# 오늘 친 키 수를 저장하고 끝나도록 먼저 정상 종료를 요청하고, 안 끝나면 그때 강제로 끈다.
if pgrep -x TypePop >/dev/null; then
  osascript -e 'tell application id "dev.devsehyeon.typepop" to quit' >/dev/null 2>&1 || true
  for i in {1..20}; do pgrep -x TypePop >/dev/null || break; sleep 0.1; done
fi
pkill -x TypePop >/dev/null 2>&1 || true
sleep 0.5
rm -rf "$DEST"
ditto "$BUILT" "$DEST"
# ditto는 빌드 폴더의 수정 시각을 그대로 옮긴다. 지금 시각으로 바꾸고 다시 등록해서 아이콘을 새로 읽게 한다.
touch "$DEST"
"$LSREGISTER" -f "$DEST"

echo "서명: $(codesign -dvv "$DEST" 2>&1 | grep -E '^Authority=Apple Development' | head -1)"
echo "요구 사항: $(codesign -d -r- "$DEST" 2>&1 | grep designated)"
if [[ "${NO_OPEN:-}" != "1" ]]; then
  open "$DEST"
  sleep 2
  pgrep -x TypePop >/dev/null || open "$DEST"
fi
echo "설치 완료: $DEST (빌드 $BUILD_NUMBER)"
