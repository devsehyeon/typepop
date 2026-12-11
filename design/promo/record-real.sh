#!/bin/zsh
# 실제 화면에서 TypePop 소개 영상 장면을 녹화한다. 설치된 TypePop(/Applications)이 실제로 반응하는 모습을 찍는다.
#
# 하는 일
# - TypePop 설정을 백업해 두고 장면마다 설정을 바꿔 다시 켠다. 끝나면(중간에 멈춰도) 백업으로 되돌린다.
#   오늘 친 횟수도 백업 값으로 돌아가므로, 녹화하며 친 키는 기록에 남지 않는다.
# - Safari 개인정보 보호 창(검색 기록이 안 보이게)과 TextEdit 창을 정해진 자리에 띄우고, 진짜 키 입력을 보낸다.
# - 주 화면 전체를 녹화해 build/promo/real/<장면>.mp4로 저장한다. 자르기는 compose에서 한다.
#
# 녹화하는 동안(2~3분) 키보드와 마우스를 만지면 안 된다. 다른 창에 글자가 들어갈 수 있다.
# 접근성·화면 녹화 권한이 있는 터미널(또는 앱)에서 실행해야 한다. AppleScript는 쓰지 않는다(자동화 권한 창이 뜨지 않게).
#
# 사용: design/promo/record-real.sh [장면 ...]   장면: google password spot styles combo terminal (기본: 전부)
#       PROMO_LANG=en design/promo/record-real.sh   영어판: TypePop을 영어로 띄우고 영어로 친다 (build/promo/real-en)
cd "$(dirname "$0")/../.." || exit 1
PROMO_LANG=${PROMO_LANG:-ko}
if [[ $PROMO_LANG == en ]]; then OUT=build/promo/real-en; else OUT=build/promo/real; fi
BIN=build/promo/bin
BUNDLE=dev.devsehyeon.typepop
BACKUP=build/promo/typepop-defaults-backup.plist
mkdir -p $OUT $BIN

for tool in realtype screenrec axfind backdrop; do
  if [[ ! -x $BIN/$tool || design/promo/$tool.swift -nt $BIN/$tool ]]; then
    swiftc -O -suppress-warnings -o $BIN/$tool design/promo/$tool.swift || exit 1
  fi
done

# 창 자리: 모든 장면이 같은 자리(700×700pt)를 쓴다. compose도 이 자리를 자른다.
WIN=406,130,700,700
if (( $# )); then SCENES=("$@"); elif [[ $PROMO_LANG == en ]]; then SCENES=(spot styles combo terminal google password); else SCENES=(spot styles combo google password); fi

orig_input=$($BIN/axfind input)
safari_was_running=$(pgrep -xq Safari && echo 1 || echo 0)
textedit_was_running=$(pgrep -xq TextEdit && echo 1 || echo 0)
terminal_was_running=$(pgrep -xq Terminal && echo 1 || echo 0)
backdrop_pid=""
server_pid=""
# 녹화하는 동안 macOS가 메뉴 막대에 화면 녹화 표시를 띄워서, 자리가 모자라면 TypePop 항목이 넘침(«)으로 숨는다.
# FREE_MENUBAR에 앱 이름을 주면 녹화하는 동안만 그 앱을 껐다가 끝나면 다시 켠다 (예: FREE_MENUBAR=SomeMenuBarApp).
paused_app=""
if [[ -n $FREE_MENUBAR ]] && pgrep -xq $FREE_MENUBAR; then
  paused_app=$FREE_MENUBAR
  pkill -TERM -x $paused_app
  sleep 1
fi
opened_safari=0
opened_textedit=0
opened_terminal=0

if [[ -f $BACKUP ]]; then
  echo "지난번 녹화의 설정 백업이 남아 있어서, 그걸 원래 설정으로 써요."
else
  defaults export $BUNDLE $BACKUP
fi

tp_stop() {
  pkill -TERM -x TypePop 2>/dev/null || true
  for _ in {1..50}; do pgrep -xq TypePop || return 0; sleep 0.1; done
  pkill -KILL -x TypePop 2>/dev/null || true
}

tp_start() {
  # 막 끈 직후에는 실행이 실패할 때가 있어서(-600) 메뉴 막대 항목이 보일 때까지 다시 연다.
  for _ in 1 2 3; do
    open -b $BUNDLE 2>/dev/null
    for _ in {1..30}; do $BIN/axfind menubar >/dev/null 2>&1 && { sleep 0.6; return 0; }; sleep 0.1; done
    pgrep -xq TypePop && return 0
    sleep 0.5
  done
}

# 설정 도메인을 백업 그대로 되돌린다. import는 덮어쓰기만 해서, 녹화용으로 넣은 값이 남지 않게 먼저 통째로 지운다.
reset_defaults() {
  defaults delete $BUNDLE >/dev/null 2>&1
  defaults import $BUNDLE $BACKUP
}

# 원래 설정에서 시작해 모양 관련 값을 지우고(기본값), 받은 값을 쓴 뒤 다시 켠다.
# 사용: tp_config [keep] key=type:value ...   (keep이면 사용자의 모양 설정을 그대로 둔다)
# 메뉴 막대 숫자는 줄인 표시 그대로 둔다(전체 표시는 아이콘이 길어져 노치 옆으로 숨는다).
# 대신 오늘 횟수를 1,280으로 잠깐 바꿔, 만 단위로 줄지 않고 한 타마다 숫자가 올라가는 게 보이게 한다. 끝나면 백업으로 되돌린다.
tp_config() {
  tp_stop
  reset_defaults
  if [[ $1 == keep ]]; then
    shift
  else
    for k in style font glyphPlate glyphPlateOpacity glyphSize glyphScale effect colorMode position customSpotX customSpotY; do
      defaults delete $BUNDLE $k >/dev/null 2>&1 || true
    done
  fi
  defaults write $BUNDLE typingLog -dict-add "$(date +%Y-%m-%d)" -int 1280
  # 영어판은 TypePop 화면과 효과 낱말을 영어로 (이 앱에만 적용, 끝나면 백업으로 되돌린다)
  [[ $PROMO_LANG == en ]] && defaults write $BUNDLE AppleLanguages -array en
  for kv in "$@"; do
    local key=${kv%%=*} rest=${kv#*=}
    defaults write $BUNDLE $key -${rest%%:*} ${rest#*:}
  done
  tp_start
}

# 앱을 앞으로 가져오고, 정말 앞에 왔는지 확인한다 (아니면 엉뚱한 창에 치지 않게 멈춘다).
bring() {
  open -b $1
  for _ in {1..30}; do [[ $($BIN/axfind front) == $1 ]] && return 0; sleep 0.1; done
  die "앞에 있는 앱이 $($BIN/axfind front)라서 멈춰요."
}

type_into() {
  bring $1
  $BIN/realtype "$2" || die "타자기가 실패해서 멈춰요."
}

KOREAN=com.apple.inputmethod.Korean.2SetKorean
KO=$KOREAN
EN=com.apple.keylayout.ABC
# 영어판은 모든 장면을 영문 자판으로 친다.
[[ $PROMO_LANG == en ]] && KO=$EN

# 입력기 바꾸기. 앱이 앞에 있는 채로 바꾸면 그 앱에 안 먹을 때가 있어서(특히 Safari·비밀번호 칸을 지난 뒤),
# 잠깐 Finder로 갔다가 바꾸고 돌아온다.
use_input() {
  open -b com.apple.finder
  sleep 0.4
  $BIN/axfind select $1
  sleep 0.3
  bring $2
  sleep 0.3
}

# 녹화 전에 키 하나를 쳐 보고 정말 그 입력기로 들어가는지 확인한 뒤 지운다.
probe() {
  local app=$1 input=$2 expect
  [[ $input == $KOREAN ]] && expect="ㅎ" || expect="g"
  for attempt in 1 2; do
    $BIN/realtype "{kps 6}$expect"
    sleep 0.35
    local value=$($BIN/axfind value $app)
    $BIN/realtype "⌫"
    sleep 0.3
    [[ $value == *$expect* ]] && return 0
    echo "  입력기 확인 실패($attempt): [$value], 다시 맞춰요"
    use_input $input $app
  done
  die "입력기를 맞추지 못해서 멈춰요."
}

# 녹화: record <이름> <초> <앱> <입력기> <대본>
record() {
  local name=$1 secs=$2 app=$3 input=$4 script=$5
  # SKIP_INPUT=1이면 입력기를 미리 맞춰 둔 것으로 본다 (Finder를 앞으로 불러오지 않는다).
  [[ -z $SKIP_INPUT ]] && use_input $input $app
  probe $app $input
  sleep 1.0
  echo "$name menubar=$($BIN/axfind menubar 2>/dev/null)" >> $OUT/meta.txt
  $BIN/screenrec $OUT/$name.mp4 $secs > $OUT/$name.log 2>&1 &
  local rec=$!
  for _ in {1..40}; do grep -q "녹화 시작" $OUT/$name.log 2>/dev/null && break; sleep 0.1; done
  sleep 0.7
  [[ $($BIN/axfind front) == $app ]] || { kill $rec; die "앞에 있는 앱이 바뀌어서 멈춰요."; }
  $BIN/realtype "$script" || { kill $rec; die "타자기가 실패해서 멈춰요."; }
  wait $rec
  echo "$name: $(tail -1 $OUT/$name.log)"
}

restored=0
restore() {
  (( restored )) && return
  restored=1
  trap - INT TERM HUP
  echo "되돌리는 중…"
  bring() { open -b $1; for _ in {1..30}; do [[ $($BIN/axfind front) == $1 ]] && return 0; sleep 0.1; done; return 1; }
  # 창 닫기와 종료는 접근성 동작으로 한다 (키를 보내지 않으니 사용자가 다시 컴퓨터를 만져도 안전하다).
  if (( opened_safari )) && pgrep -xq Safari; then
    bring com.apple.Safari 2>/dev/null && $BIN/axfind close com.apple.Safari
    sleep 0.8
    $BIN/axfind press com.apple.Safari "닫기"
    [[ $safari_was_running == 0 ]] && { sleep 0.5; $BIN/axfind menu com.apple.Safari "Safari 종료"; }
  fi
  if (( opened_textedit )) && pgrep -xq TextEdit; then
    bring com.apple.TextEdit 2>/dev/null && $BIN/axfind close com.apple.TextEdit
    # 한국어 메뉴에서는 '텍스트 편집기 종료'로 나온다.
    [[ $textedit_was_running == 0 ]] && { sleep 0.5; $BIN/axfind menu com.apple.TextEdit "텍스트 편집기 종료" || $BIN/axfind menu com.apple.TextEdit "TextEdit 종료"; }
  fi
  if (( opened_terminal )) && pgrep -xq Terminal; then
    # 녹화용 셸(zsh -i)이 돌고 있어서 닫을 때 '실행 중인 프로세스를 종료하겠습니까?'가 뜬다. 그 창의 '종료'까지 누른다.
    bring com.apple.Terminal 2>/dev/null && $BIN/axfind close com.apple.Terminal
    sleep 0.8
    $BIN/axfind press com.apple.Terminal "종료" || $BIN/axfind press com.apple.Terminal "Terminate"
    [[ $terminal_was_running == 0 ]] && { sleep 0.8; $BIN/axfind menu com.apple.Terminal "터미널 종료" || $BIN/axfind menu com.apple.Terminal "Terminal 종료" || $BIN/axfind menu com.apple.Terminal "Quit Terminal"; }
  fi
  [[ -n $backdrop_pid ]] && kill $backdrop_pid 2>/dev/null
  [[ -n $server_pid ]] && kill $server_pid 2>/dev/null
  # 막 끈 앱은 바로 다시 열면 실패할 때가 있어서, 켜질 때까지 몇 번 연다.
  if [[ -n $paused_app ]]; then
    for _ in 1 2 3 4 5; do open -a $paused_app 2>/dev/null; sleep 1; pgrep -xq $paused_app && break; done
  fi
  tp_stop
  reset_defaults && mv $BACKUP $OUT/defaults-restored.plist
  open -b $BUNDLE
  $BIN/axfind select $orig_input
  echo "설정과 입력기를 원래대로 되돌렸어요."
}
# 어디서 멈추든 되돌린다: 실패는 die로, Ctrl-C·kill은 trap으로 받는다.
die() { echo "$1"; restore; exit 1; }
trap 'restore; exit 130' INT TERM HUP

: > $OUT/meta.txt

# MARK: Safari (구글 검색, 비밀번호 칸)

safari_window() {
  opened_safari=1
  bring com.apple.Safari
  sleep 1.5
  $BIN/realtype "{cmd shift n}"
  sleep 1.2
  $BIN/axfind window com.apple.Safari $WIN || die "Safari 창을 못 찾아서 멈춰요."
  sleep 0.5
}

goto() {
  use_input $EN com.apple.Safari
  type_into com.apple.Safari "{cmd l}{wait 0.3}{kps 14}$1⏎"
  sleep ${2:-3}
}

focus_field() {
  local n=${2:-0}
  if [[ $n == 0 ]] && $BIN/axfind focused-field $1; then return 0; fi
  local p=$($BIN/axfind field $1 $n)
  $BIN/realtype "{click $p}"
  sleep 0.5
}

if (( ${SCENES[(I)google]} || ${SCENES[(I)password]} )); then
  safari_window
fi

if (( ${SCENES[(I)google]} )); then
  tp_config style=string:sticker position=string:caret
  if [[ $PROMO_LANG == en ]]; then
    goto "google.com/?hl=en" 3.5
    focus_field com.apple.Safari
    screencapture -x -R $WIN $OUT/google-before.png
    record google 10 com.apple.Safari $EN "{kps 8}how to cetner{wait 0.5}⌫⌫⌫⌫{wait 0.3}nter a div{wait 0.8}⏎{wait 3}"
  else
    goto "google.com/?hl=ko" 3.5
    focus_field com.apple.Safari
    screencapture -x -R $WIN $OUT/google-before.png
    record google 10 com.apple.Safari $KO "{kps 8}점심 뭐 먹을가{wait 0.5}⌫⌫{wait 0.3}까?{wait 0.8}⏎{wait 3}"
  fi
fi

if (( ${SCENES[(I)password]} )); then
  tp_config style=string:sticker position=string:caret
  if [[ $PROMO_LANG == en ]]; then cp design/promo/login-en.html $OUT/login.html; else cp design/promo/login.html $OUT/login.html; fi
  python3 -m http.server 8765 --bind 127.0.0.1 --directory $OUT >/dev/null 2>&1 &
  server_pid=$!
  sleep 0.8
  goto "localhost:8765/login.html" 2
  focus_field com.apple.Safari 0
  screencapture -x -R $WIN $OUT/password-before.png
  record password 8 com.apple.Safari $EN "{kps 8}typepop{wait 0.5}⇥{wait 0.6}secret1234{wait 1.5}"
  # 칸을 비우고(Esc, login.html) 빈 페이지로 옮겨 둔다. 비밀번호가 남아 있으면 Safari가 '암호 저장'·'입력한 글이 사라집니다' 창을 띄워 정리를 막는다.
  type_into com.apple.Safari "⎋"
  sleep 0.5
  goto "about:blank" 1
  $BIN/axfind press com.apple.Safari "저장 안 함" 2>/dev/null
  $BIN/axfind press com.apple.Safari "안 함" 2>/dev/null
  $BIN/axfind press com.apple.Safari "지금 안 함" 2>/dev/null
  true
fi

# MARK: TextEdit (고정 위치, 스타일, 콤보)

if (( ${SCENES[(I)spot]} || ${SCENES[(I)styles]} || ${SCENES[(I)combo]} )); then
  cp design/promo/note.rtf "$OUT/메모.rtf"
  opened_textedit=1
  open -a TextEdit "$OUT/메모.rtf"
  sleep 1.5
  bring com.apple.TextEdit
  $BIN/axfind window com.apple.TextEdit $WIN
  sleep 0.5
  # 눈금자를 숨겨(⌘R) 창을 깔끔하게 한다. 서식 막대는 남는다. 이 문서에만 적용되고 TextEdit 설정은 바뀌지 않는다.
  type_into com.apple.TextEdit "{cmd r}"
  sleep 0.6
  screencapture -x -R $WIN $OUT/note-window.png
fi

# 메모를 비운다. clear_note <빈 줄 수>: 터지는 글자가 창 위 도구 막대에 걸리지 않게 몇 줄 내려서 친다.
clear_note() {
  local lines=""
  repeat ${1:-0} lines+="⏎"
  # 가운데 정렬(⌘⇧\\)로 쳐서, 줄 맨 앞에서 터지는 글자가 창 왼쪽 끝에 잘리지 않게 한다.
  # 자동 완성 말풍선이 떠 있으면 ⌘A가 먹지 않아서(앞 장면 글자가 남는다) 먼저 Esc로 닫는다.
  type_into com.apple.TextEdit "⎋{wait 0.2}{cmd a}⌫{cmd shift \\}{kps 12}$lines"
  sleep 1.8
}

if (( ${SCENES[(I)spot]} )); then
  # 사용자가 실제로 쓰는 모양(스타일·글꼴·받침) 그대로, 자리만 창 오른쪽 아래로 고정한다 (화면 비율 0.661, 0.21 = 1000,720pt).
  tp_config keep position=string:custom customSpotX=float:0.661 customSpotY=float:0.21
  clear_note 1
  screencapture -x -R $WIN $OUT/spot-before.png
  if [[ $PROMO_LANG == en ]]; then
    record spot 8 com.apple.TextEdit $EN "{kps 9}pinned to one spot{wait 1.4}"
  else
    record spot 8 com.apple.TextEdit $KO "{kps 9}발표할 땐 한 자리에서만{wait 1.4}"
  fi
fi

if (( ${SCENES[(I)styles]} )); then
  typeset -A WORDS
  if [[ $PROMO_LANG == en ]]; then
    WORDS=(sticker "pop pop" neon "neon sign" pixel "game over" terminal "hello world" glass "so smooth" gold "golden")
  else
    WORDS=(sticker "팡팡 터져요" neon "네온사인" pixel "레트로 게임" terminal "hello world" glass "유리처럼" gold "반짝반짝")
  fi
  for s in sticker neon pixel terminal glass gold; do
    tp_config style=string:$s position=string:caret
    clear_note 4
    local_input=$KO; [[ $s == terminal ]] && local_input=$EN
    record style-$s 4 com.apple.TextEdit $local_input "{kps 9}${WORDS[$s]}{wait 0.9}"
  done
fi

if (( ${SCENES[(I)combo]} )); then
  tp_config style=string:sticker position=string:caret
  clear_note 5
  if [[ $PROMO_LANG == en ]]; then
    # 한 줄로 치면 줄 끝(창 오른쪽 끝)에서 터지는 글자가 잘려서 두 줄로 나눠 친다. 30 콤보는 둘째 줄 가운데쯤에서 뜬다.
    record combo 8 com.apple.TextEdit $EN "{kps 15}The quick brown fox{wait 0.15}⏎jumps over the lazy dog{wait 0.3}⏎{wait 2.2}"
  else
    record combo 7 com.apple.TextEdit $KO "{kps 15}ㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋㅋ{wait 0.3}⏎{wait 2.2}"
  fi
fi

# MARK: Terminal (터미널 스타일로 git commit)

if (( ${SCENES[(I)terminal]} )); then
  # 녹화용 git 저장소와 깨끗한 셸: 사용자 셸 설정(~/.zshrc)과 이름이 나오는 프롬프트를 쓰지 않는다.
  demo=$PWD/$OUT/terminal-demo
  rm -rf $demo && mkdir -p $demo/repo $demo/zdot
  git -C $demo/repo init -q -b main
  git -C $demo/repo config user.name "TypePop Demo"
  git -C $demo/repo config user.email "demo@example.com"
  # 사용자 전역 git 설정(서명, 훅, 페이저)이 끼어들지 않게 이 저장소에서만 끈다.
  git -C $demo/repo config commit.gpgsign false
  git -C $demo/repo config core.hooksPath /dev/null
  git -C $demo/repo config core.pager cat
  print "# demo" > $demo/repo/README.md
  git -C $demo/repo add README.md
  # 첫 줄에서 치면 터지는 글자가 창 위로 넘어가서, 빈 줄 몇 개 아래에서 시작한다.
  print -r -- "PROMPT='%F{green}❯%f '; RPROMPT=''; cd '$demo/repo'; clear; print '\\n\\n\\n\\n\\n\\n\\n'" > $demo/zdot/.zshrc
  print -r -- "#!/bin/zsh
export SHELL_SESSIONS_DISABLE=1 ZDOTDIR='$demo/zdot'
exec zsh -i" > $demo/start.command
  chmod +x $demo/start.command
  tp_config style=string:terminal position=string:caret
  # 반투명한 터미널 창 뒤로 다른 화면이 비치지 않게 검은 판을 깐다. 순서가 중요하다:
  # 입력기를 맞추느라 Finder를 앞으로 부르면 Finder 창들이 올라오므로 그다음에 판을 깔고, 판이 뜬 걸 확인한 뒤에 터미널 창을 새로 연다.
  open -b com.apple.finder
  sleep 0.4
  $BIN/axfind select $EN
  sleep 0.3
  $BIN/backdrop 386,110,740,740 > $OUT/backdrop.log 2>&1 &
  backdrop_pid=$!
  for _ in {1..40}; do grep -q ready $OUT/backdrop.log 2>/dev/null && break; sleep 0.1; done
  opened_terminal=1
  open -a Terminal $demo/start.command
  sleep 2
  bring com.apple.Terminal
  $BIN/axfind window com.apple.Terminal $WIN || die "터미널 창을 못 찾아서 멈춰요."
  sleep 0.8
  [[ $($BIN/axfind top 756,480) == com.apple.Terminal ]] || { bring com.apple.Terminal; sleep 0.5; }
  [[ $($BIN/axfind top 756,480) == com.apple.Terminal ]] || die "터미널 창이 맨 위에 있지 않아서 멈춰요 (맨 위: $($BIN/axfind top 756,480))."
  echo "terminal caret=$($BIN/axfind caret com.apple.Terminal 2>/dev/null || echo 없음)" >> $OUT/meta.txt
  screencapture -x -R $WIN $OUT/terminal-before.png
  SKIP_INPUT=1 record terminal 9 com.apple.Terminal $EN '{kps 10}git commit -m "ship it"{wait 0.5}⏎{wait 1.4}{kps 10}git log --oneline{wait 0.4}⏎{wait 1.6}'
fi

echo "녹화 끝: $OUT"
restore
