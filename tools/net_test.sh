#!/bin/sh
# 온라인 대결 점검: 같은 컴퓨터에서 게임 두 개(방장, 손님)를 띄워 한 경기를 시킨다 (tests/net_test.gd).
#   VIA=room (기본): 점검용 소개 서버(tests/signal_server.gd)를 띄우고 방 코드로 WebRTC 연결 — 실제 게임과 같은 길
#                    (webrtc/ 부품이 있어야 한다: sh tools/get_webrtc.sh)
#   VIA=quick      : 빠른 대전 (등급이 다른 두 사람이 찾는 범위가 넓어져 만나는지, 점수가 걸리는지까지)
#   VIA=enet       : 바로 연결 (부품 없이도 된다)
#   SIM="lag=200 jitter=50 loss=0.05" : 손님 쪽에 느린 인터넷 흉내를 켠다 (scripts/net/net_sim.gd, 핑이 lag 만큼 늘어난다)
#   WEAPON=shield : 둘 다 그 무기를 들고 고유 동작을 돌아가며 쓴다 (방패와 한손검·대낫·쌍부채)
#   RULES=vampire : 변칙 규칙을 켠 방 (scripts/net/party_rules.gd)
# 둘 다 "=> OK" 이고 서로 본 점수가 맞아야 통과.
GODOT=${GODOT:-godot}
PORT=${PORT:-24690}
SIG=${SIG:-9123}
VIA=${VIA:-room}
CODEFILE=/tmp/champion_room_code_$$.txt
rm -f "$CODEFILE"
FILTER='Parameter "m" is null|mesh_get_surface_count'
ARGS="via=$VIA port=$PORT signal=ws://127.0.0.1:$SIG/peerjs codefile=$CODEFILE"
[ -n "$RULES" ] && ARGS="$ARGS rules=$RULES"
[ -n "$WEAPON" ] && ARGS="$ARGS weapon=$WEAPON"
if [ "$VIA" != "enet" ]; then
  $GODOT --headless -s res://tests/signal_server.gd -- port=$SIG seconds=170 > net_signal.log 2>&1 &
  SIGPID=$!
  sleep 2
fi
$GODOT --headless -s res://tests/net_test.gd -- role=host $ARGS 2>&1 | grep -vE "$FILTER" > net_host.log &
HOST=$!
sleep 2
$GODOT --headless -s res://tests/net_test.gd -- role=guest $ARGS $SIM 2>&1 | grep -vE "$FILTER" > net_guest.log
wait $HOST
[ -n "$SIGPID" ] && kill $SIGPID 2>/dev/null
rm -f "$CODEFILE"
echo "---- host ----"; grep -E "NET|RESULT|SCRIPT ERROR|at: " net_host.log | head -40
echo "---- guest ----"; grep -E "NET|RESULT|SCRIPT ERROR|at: " net_guest.log | head -40
if grep -q "NET host => OK" net_host.log && grep -q "NET guest => OK" net_guest.log; then
  echo "NETTEST => OK"
else
  echo "NETTEST => FAIL"
  [ -f net_signal.log ] && tail -20 net_signal.log
  exit 1
fi
