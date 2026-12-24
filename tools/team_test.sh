#!/bin/sh
# 2대2 방 점검: 같은 컴퓨터에서 게임을 여러 개 띄워 한 방에 모은다 (tests/team_test.gd).
#   HUMANS=4 (기본): 사람 수 (2~4). 나머지 자리는 AI
#   VIA=enet (기본): 바로 연결 / VIA=room: 점검용 소개 서버 + 방 코드 + WebRTC (webrtc/ 부품이 있어야 한다)
#   MODE=zone      : 점령전 (자리 지키기, 다시 나오기)
#   RULES=surprise : 변칙 규칙 (scripts/net/party_rules.gd 의 이름을 쉼표로). 모두 같은 규칙·무기인지도 견준다
#   LEAVE=1        : 마지막 손님이 2라운드에 나간다 (그 자리를 AI 가 잇는지)
#   LEAVE=2        : 라운드가 바뀌는 참에 나간다 (방장이 다음 라운드를 늦게 불러오는 동안)
#   SIM="lag=200 jitter=50 loss=0.05" : 첫 손님 쪽에 느린 인터넷 흉내
# 모두 "=> OK" 이고 라운드 결과(ROUNDS)가 모두 같아야 통과. 기록은 새 임시 폴더에 남는다.
GODOT=${GODOT:-godot}
HUMANS=${HUMANS:-4}
VIA=${VIA:-enet}
PORT=${PORT:-24790}
SIG=${SIG:-9133}
LEAVE=${LEAVE:-0}
MODE=${MODE:-duel}
RULES=${RULES:-}
OUT=$(mktemp -d)
CODEFILE="$OUT/code.txt"
FILTER='Parameter "(m|material)" is null|mesh_get_surface_count|material_get_instance_shader_parameters'
ARGS="via=$VIA port=$PORT humans=$HUMANS leaves=$LEAVE mode=$MODE rules=$RULES signal=ws://127.0.0.1:$SIG/peerjs codefile=$CODEFILE"
if [ "$VIA" = "room" ]; then
  $GODOT --headless -s res://tests/signal_server.gd -- port=$SIG seconds=240 > "$OUT/signal.txt" 2>&1 &
  SIGPID=$!
  sleep 2
fi
run() {
  LOG="$OUT/$2.log"
  $GODOT --headless -s res://tests/team_test.gd -- "$@" $ARGS 2>&1 | grep -vE "$FILTER" > "$LOG"
}
run role=host n=0 &
PIDS=$!
sleep 3
i=1
while [ $i -lt "$HUMANS" ]; do
  EXTRA=""
  [ $i -eq 1 ] && EXTRA="$SIM"
  # 나갈 손님은 마지막에 들어온다: 늘 방장과 같은 팀에 앉아, 다른 손님이 그 자리를 이은 AI 를 쓰러뜨려야 끝난다
  [ "$LEAVE" != "0" ] && [ $i -eq $((HUMANS - 1)) ] && sleep 6 && EXTRA="$EXTRA leave=$LEAVE"
  run role=guest n=$i $EXTRA &
  PIDS="$PIDS $!"
  i=$((i + 1))
done
wait $PIDS
[ -n "$SIGPID" ] && kill $SIGPID 2>/dev/null
FAIL=0
for f in "$OUT"/n=*.log; do
  echo "---- $f ----"
  grep -E "TEAM|ROUNDS|SCRIPT ERROR|ERROR:|at: " "$f" | head -60
  grep -q "^TEAM .* => OK" "$f" || FAIL=1
  grep -q "SCRIPT ERROR" "$f" && FAIL=1
done
# 나간 사람 말고는 모두 같은 라운드 결과를 봤나
KINDS=$(grep -h "^ROUNDS" "$OUT"/n=*.log | grep -v "(left)" | cut -d' ' -f3- | sort -u | wc -l)
[ "$KINDS" -eq 1 ] || { echo "라운드 결과가 서로 다르다"; FAIL=1; }
if [ $FAIL -eq 0 ]; then echo "TEAMTEST => OK"; else echo "TEAMTEST => FAIL"; exit 1; fi
