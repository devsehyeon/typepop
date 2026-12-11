#!/usr/bin/env bash
# GitHub 릴리스에 올릴 배포판을 만든다. Apple Silicon과 Intel 겸용으로 빌드해 Developer ID로
# 서명하고, Apple 공증을 받아 티켓을 붙인 뒤 build/typepop-<버전>.zip으로 묶는다. 같은 파일을
# install.sh가 받아 가는 이름 build/typepop.zip으로도 만든다.
# 앱 안의 Sparkle이 읽어 가는 업데이트 정보 build/appcast.xml도 만든다(최신 릴리스에 함께 올린다).
# 업데이트 주소(SUFeedURL)와 공개 키(SUPublicEDKey)는 배포판에만 넣어서, 직접 빌드한 앱은 스스로 업데이트하지 않는다.
# 공증받은 앱은 Gatekeeper 경고 없이 열리고, 버전이 바뀌어도 서명이 같아서 macOS가 입력 모니터링·
# 손쉬운 사용 권한을 업데이트 뒤에도 기억한다.
#
# 릴리스할 때마다: TypePop.xcodeproj의 MARKETING_VERSION을 올리고 이 스크립트를 실행한 뒤,
# 마지막에 출력되는 gh 명령으로 두 zip과 appcast.xml을 v<버전> 태그 릴리스에 올린다. 빌드 번호(CFBundleVersion)는
# 실행한 시각(YYYYMMDDHHMM)으로 정해진다.
#
# 처음 한 번 필요한 것 (유료 Apple Developer 계정):
#   1. 키체인에 "Developer ID Application" 인증서: Xcode › 설정 › Accounts › Manage Certificates ›
#      + › Developer ID Application. 다른 키체인 파일에 있으면 SIGN_KEYCHAIN으로 알려 준다.
#   2. 키체인에 저장한 공증 자격 증명: xcrun notarytool store-credentials typepop-notary
#      Apple ID와 앱 암호, 팀 ID를 묻는다(또는 App Store Connect API 키).
#   3. 업데이트에 서명하는 Sparkle 키: 로그인 키체인의 계정 이름 "typepop".
#        build/spm/artifacts/sparkle/Sparkle/bin/generate_keys --account typepop
#      공개 키가 아래 sparkle_public_key다. 비밀 키를 잃으면 이미 설치된 앱이 업데이트를 받을 수 없으니
#      백업해 둔다: generate_keys --account typepop -x <파일>
#
# 환경 변수:
#   SIGN_IDENTITY   서명 인증서. 기본값: 키체인의 첫 "Developer ID Application" 인증서
#   SIGN_KEYCHAIN   인증서가 로그인 키체인이 아닌 다른 키체인 파일에 있을 때 그 경로(잠금이 풀려 있어야 한다)
#   NOTARY_PROFILE  notarytool 자격 증명 이름. 기본값: typepop-notary
#   GITHUB_REPO     릴리스를 올릴 저장소. 기본값: devsehyeon/typepop
#   NOTARIZE=0      공증 없이 서명과 압축만 해 본다. 실수로 올리지 않도록 파일 이름이 -unnotarized로 끝난다.
set -euo pipefail
cd "$(dirname "$0")/.."

notarize=${NOTARIZE:-1}
identity=${SIGN_IDENTITY:-$(security find-identity -v -p codesigning ${SIGN_KEYCHAIN:+"$SIGN_KEYCHAIN"} | awk -F'"' '/Developer ID Application/ {print $2; exit}')}
if [[ -z "$identity" ]]; then
  echo "error: 키체인에 Developer ID Application 인증서가 없어요. $0 맨 위의 안내를 보세요." >&2
  exit 1
fi
keychain_args=(${SIGN_KEYCHAIN:+--keychain "$SIGN_KEYCHAIN"})
profile=${NOTARY_PROFILE:-typepop-notary}
repo=${GITHUB_REPO:-devsehyeon/typepop}
version=$(awk -F' = ' '/MARKETING_VERSION/ {gsub(/;/, "", $2); print $2; exit}' TypePop.xcodeproj/project.pbxproj)
build=$(date +%Y%m%d%H%M)
derived=build/release.noindex
app=$derived/Build/Products/Release/TypePop.app
slug=typepop
spm=build/spm
sparkle_bin=$spm/artifacts/sparkle/Sparkle/bin
sparkle_account=typepop
sparkle_public_key=Zz18Z2h4bJgXVwZ7GWCk5NzIjK5UoxLM8goNRGQBED8=
feed_url=https://github.com/$repo/releases/latest/download/appcast.xml

echo "TypePop $version ($build) 빌드 중…"
rm -rf "$derived"
xcodebuild -project TypePop.xcodeproj -scheme TypePop -configuration Release -derivedDataPath "$derived" \
  -clonedSourcePackagesDirPath "$spm" -destination "generic/platform=macOS" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
  CURRENT_PROJECT_VERSION="$build" build -quiet

# 배포판에만 업데이트 주소와 공개 키를 넣는다. 서명하기 전에 넣어야 서명에 포함된다.
info=$app/Contents/Info.plist
/usr/libexec/PlistBuddy -c "Add :SUFeedURL string $feed_url" -c "Add :SUPublicEDKey string $sparkle_public_key" \
  -c "Add :SUEnableAutomaticChecks bool true" "$info"

# 안쪽부터 서명한다: Sparkle의 도우미들, Sparkle, 그리고 앱. 공증에는 hardened runtime과 보안 타임스탬프가 필요하다.
sign() { codesign --force --options runtime --timestamp --sign "$identity" "${keychain_args[@]}" "$@"; }
sparkle=$app/Contents/Frameworks/Sparkle.framework
sign "$sparkle/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$sparkle/Versions/B/XPCServices/Downloader.xpc"
sign "$sparkle/Versions/B/Autoupdate"
sign "$sparkle/Versions/B/Updater.app"
sign "$sparkle"
sign --entitlements Config/TypePop.entitlements "$app"
codesign --verify --strict --verbose=2 "$app"
lipo -archs "$app/Contents/MacOS/TypePop"

if [[ "$notarize" == 1 ]]; then
  zip=build/$slug-$version.zip
  rm -f "$zip"
  ditto -c -k --keepParent "$app" "$zip"
  echo "공증 받는 중 (보통 몇 분 걸려요)…"
  result=$(xcrun notarytool submit "$zip" --keychain-profile "$profile" --wait --output-format json)
  status=$(plutil -extract status raw -o - - <<<"$result")
  if [[ "$status" != Accepted ]]; then
    echo "error: 공증 결과가 $status예요." >&2
    id=$(plutil -extract id raw -o - - <<<"$result")
    xcrun notarytool log "$id" --keychain-profile "$profile" >&2
    exit 1
  fi
  # 티켓을 앱에 붙여서, 처음 열 때 Apple에 묻지 않아도 열리게 한 뒤 다시 묶는다.
  xcrun stapler staple "$app"
  spctl --assess --type execute --verbose=2 "$app"
  rm "$zip"
else
  zip=build/$slug-$version-unnotarized.zip
  rm -f "$zip"
fi

ditto -c -k --keepParent "$app" "$zip"

# 업데이트 정보: 이번 버전 하나만 Sparkle 키로 서명해 적는다. 릴리스마다 자기 appcast.xml을 함께 올리고,
# 앱은 늘 최신 릴리스의 것을 읽는다.
feed=build/appcast.xml
[[ "$notarize" == 1 ]] || feed=build/appcast-unnotarized.xml
signature=$("$sparkle_bin/sign_update" --account "$sparkle_account" "$zip")
min_os=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$info")
cat > "$feed" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>TypePop</title>
    <item>
      <title>$version</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$min_os</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>https://github.com/$repo/releases/tag/v$version</sparkle:fullReleaseNotesLink>
      <enclosure url="https://github.com/$repo/releases/download/v$version/$slug-$version.zip"
                 type="application/octet-stream" $signature/>
    </item>
  </channel>
</rss>
XML

shasum -a 256 "$zip"
echo "배포판: $zip"
echo "업데이트 정보: $feed"
if [[ "$notarize" == 1 ]]; then
  # 버전 없는 이름으로도 둔다. .../releases/latest/download/typepop.zip이 늘 최신판을 가리킨다(install.sh).
  latest=build/$slug.zip
  cp "$zip" "$latest"
  echo "올리기: gh release create v$version $zip $latest $feed --repo $repo --title \"TypePop $version\" --notes-file <노트>"
  # Homebrew 설치(brew install --cask devsehyeon/tap/typepop)도 새 버전을 가리키게 tap의 cask를 고친다.
  echo "Homebrew: devsehyeon/homebrew-tap의 Casks/typepop.rb를 version \"$version\", sha256 \"$(shasum -a 256 "$zip" | cut -d' ' -f1)\"로 바꿔 올리기"
fi
