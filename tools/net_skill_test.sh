#!/bin/sh
# 온라인 스킬 점검: 자리 바꾸기·벽 세우기·스킬 훔치기를 1대1(둘)과 2대2(셋 + AI)에서 함께 띄워 본다 (tests/net_skill_test.gd).
GODOT=${GODOT:-godot}
PORT=${PORT:-24890}
OUT=$(mktemp -d)
FILTER='Parameter "(m|material)" is null|mesh_get_surface_count|material_get_instance_shader_parameters'
FAIL=0
one() {
  XDG_DATA_HOME="$OUT/$1$2" $GODOT --headless -s res://tests/net_skill_test.gd -- mode=$1 n=$2 port=$3 clock="$OUT/$1.clock" 2>&1 | grep -vE "$FILTER" > "$OUT/$1$2.log"
}
for m in duel:1 team:2; do
  mode=${m%:*}
  one $mode 0 $PORT &
  PIDS=$!
  sleep 2
  for i in $(seq 1 ${m#*:}); do
    one $mode $i $PORT &
    PIDS="$PIDS $!"
  done
  wait $PIDS
  for i in $(seq 0 ${m#*:}); do
    grep -E "^NETSKILL|SCRIPT ERROR|res://" "$OUT/$mode$i.log" | head -30
    grep -q "^NETSKILL $mode n=$i => OK" "$OUT/$mode$i.log" || FAIL=1
    grep -q "SCRIPT ERROR" "$OUT/$mode$i.log" && FAIL=1
  done
  PORT=$((PORT + 1))
done
if [ $FAIL -eq 0 ]; then echo "NETSKILLTEST => OK"; else echo "NETSKILLTEST => FAIL"; exit 1; fi
