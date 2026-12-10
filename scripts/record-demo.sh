#!/bin/zsh
# 데모 창을 띄우고 TypePop 창만 녹화한다. 시안·시연 영상 만들 때만 쓴다.
# 다른 앱 창, 바탕화면, 마우스 포인터는 찍히지 않는다 (ScreenCaptureKit, scripts/screc.swift).
# 사용: scripts/record-demo.sh <style> <out.mp4> [seconds] [x,y,w,h] [script]
set -e
cd "$(dirname "$0")/.."
STYLE=${1:-sticker}
OUT=${2:-demo.mp4}
SECS=${3:-16}
FRAME=${4:-436,150,640,680}
APP=${APP:-"build/dd.noindex/Build/Products/Debug/TypePop.app/Contents/MacOS/TypePop"}
SCREC=build/screc
if [[ ! -x $SCREC || scripts/screc.swift -nt $SCREC ]]; then
  mkdir -p build
  swiftc -O -suppress-warnings -o $SCREC scripts/screc.swift
fi
# 녹화기가 창을 잡을 시간을 주고 나서 타자를 시작한다.
SCRIPT="{wait 0.8}${5:-}"
if [[ -n "$5" ]]; then
  "$APP" -demo "$STYLE" -demoFrame "$FRAME" -demoQuit YES -demoScript "$SCRIPT" >/dev/null 2>&1 &
else
  "$APP" -demo "$STYLE" -demoFrame "$FRAME" -demoQuit YES >/dev/null 2>&1 &
fi
PID=$!
$SCREC $PID "$OUT" "$SECS" "$FRAME"
wait $PID 2>/dev/null || true
