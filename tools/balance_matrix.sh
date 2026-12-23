#!/bin/bash
# 무기 밸런스 표: AI 둘을 맞붙여(tests/ai_duel_sim.gd) 무기마다 다른 무기 전부와 싸운 승률을 낸다.
# 실행:  tools/balance_matrix.sh [짝마다 판 수, 기본 12] [볼 무기들, 기본 전부] [ai_duel_sim 에 더 넘길 인자...]
#   예)  tools/balance_matrix.sh 12
#        tools/balance_matrix.sh 24 bow,fan diff=hard     (활과 쌍부채만 다른 무기 전부와)
# 기록은 $OUT (기본: 임시 파일). 동시에 돌릴 수는 PAR (기본 4). 전부 12판이면 4개 동시로 약 25분.
set -e
n=${1:-12}; only=${2:-}; shift $(( $# > 2 ? 2 : $# ))
cd "$(dirname "$0")/.."
out=${OUT:-$(mktemp)}; : > "$out"
python3 tools/balance/matrix.py pairs "$only" | xargs -P"${PAR:-4}" -L1 bash -c '
	godot --headless --fixed-fps 60 -s res://tests/ai_duel_sim.gd -- a=$1 b=$2 n='"$n"' '"$*"' 2>&1 | grep --line-buffered -E "^SIM |SCRIPT ERROR" >> '"$out"' || true' _
python3 tools/balance/matrix.py table "$out"
