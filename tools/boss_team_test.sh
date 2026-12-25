#!/bin/sh
# 함께 하는 보스전 점검: 같은 컴퓨터에서 게임을 여러 개 띄워 거상 하나와 싸운다 (tests/boss_team_test.gd).
#   BOSS=colossus (기본) / imugi
#   HUMANS=2 (기본): 사람 수 (2~4)
#   VIA=enet (기본) / VIA=room : 방 코드 + WebRTC
#   LEAVE=1 : 마지막 손님이 싸우는 도중 나간다 (거상의 체력이 남은 사람 수에 맞게 줄고 끝까지 가는지)
#   SIM="lag=200 jitter=50 loss=0.05" : 첫 손님 쪽에 느린 인터넷 흉내
# 모두 "=> OK" 이고, 거상에게 일어난 일(봉인, 단계, 부서진 기물)의 차례가 모두 같아야 통과.
GODOT=${GODOT:-godot}
HUMANS=${HUMANS:-2}
VIA=${VIA:-enet}
PORT=${PORT:-24810}
SIG=${SIG:-9137}
LEAVE=${LEAVE:-0}
OUT=$(mktemp -d)
FILTER='Parameter "(m|material)" is null|mesh_get_surface_count|material_get_instance_shader_parameters'
ARGS="boss=${BOSS:-colossus} via=$VIA port=$PORT humans=$HUMANS leaves=$LEAVE signal=ws://127.0.0.1:$SIG/peerjs codefile=$OUT/code.txt"
if [ "$VIA" = "room" ]; then
  $GODOT --headless -s res://tests/signal_server.gd -- port=$SIG seconds=240 > "$OUT/signal.txt" 2>&1 &
  SIGPID=$!
  sleep 2
fi
run() {
  LOG="$OUT/$2.log"
  $GODOT --headless -s res://tests/boss_team_test.gd -- "$@" $ARGS 2>&1 | grep -vE "$FILTER" > "$LOG"
}
run role=host n=0 &
PIDS=$!
sleep 3
i=1
while [ $i -lt "$HUMANS" ]; do
  EXTRA=""
  [ $i -eq 1 ] && EXTRA="$SIM"
  [ "$LEAVE" != "0" ] && [ $i -eq $((HUMANS - 1)) ] && EXTRA="$EXTRA leave=1"
  run role=guest n=$i $EXTRA &
  PIDS="$PIDS $!"
  i=$((i + 1))
done
wait $PIDS
[ -n "$SIGPID" ] && kill $SIGPID 2>/dev/null
FAIL=0
for f in "$OUT"/n=*.log; do
  echo "---- $f ----"
  grep -E "BOSSTEAM|BOSSEVENTS|SCRIPT ERROR|ERROR:|at: " "$f" | head -40
  grep -q "^BOSSTEAM .* => OK" "$f" || FAIL=1
  grep -q "SCRIPT ERROR" "$f" && FAIL=1
done
KINDS=$(grep -h "^BOSSEVENTS" "$OUT"/n=*.log | grep -v "(left)" | cut -d' ' -f3- | sort -u | wc -l)
[ "$KINDS" -eq 1 ] || { echo "거상에게 일어난 일이 서로 다르다"; FAIL=1; }
if [ $FAIL -eq 0 ]; then echo "BOSSTEAMTEST => OK"; else echo "BOSSTEAMTEST => FAIL"; exit 1; fi
