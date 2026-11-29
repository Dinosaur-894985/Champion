#!/bin/sh
# 온라인 대결 점검: 같은 컴퓨터에서 게임 두 개(방장, 손님)를 띄워 한 경기를 시킨다 (tests/net_test.gd).
# 둘 다 "=> OK" 이고 서로 본 점수가 맞아야 통과.
# 실행: sh tools/net_test.sh   (GODOT=godot 경로를 바꾸려면 GODOT=... sh tools/net_test.sh)
GODOT=${GODOT:-godot}
PORT=${PORT:-24690}
FILTER='Parameter "m" is null|mesh_get_surface_count'
$GODOT --headless -s res://tests/net_test.gd -- role=host port=$PORT 2>&1 | grep -vE "$FILTER" > net_host.log &
HOST=$!
sleep 2
$GODOT --headless -s res://tests/net_test.gd -- role=guest port=$PORT 2>&1 | grep -vE "$FILTER" > net_guest.log
wait $HOST
echo "---- host ----"; grep -E "NET|RESULT|SCRIPT ERROR|at: " net_host.log | head -40
echo "---- guest ----"; grep -E "NET|RESULT|SCRIPT ERROR|at: " net_guest.log | head -40
if grep -q "NET host => OK" net_host.log && grep -q "NET guest => OK" net_guest.log; then
  echo "NETTEST => OK"
else
  echo "NETTEST => FAIL"
  exit 1
fi
