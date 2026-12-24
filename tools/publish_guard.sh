#!/bin/sh
# 이 빌드를 공개해도 되는지 본다. main 에 잇달아 합치면 먼저 시작한 빌드가 늦게 끝나기도 해서,
# 그냥 올리면 옛 버전이 새 버전을 덮는다 (2026-12-24 에 349번이 350번을 덮었음).
#   쓰는 법: GH_TOKEN=... sh tools/publish_guard.sh <이 빌드 번호> <저장소>
#   마지막 줄: publish=yes (올리기) 또는 publish=no (더 새 버전이 이미 나와 있음)
# 지금 나와 있는 번호를 알 수 없으면 실패로 끝난다 (모르는 채로 덮지 않게).
set -eu
mine="$1"
repo="$2"

id=$(gh api "repos/$repo/releases/tags/latest" --jq '[.assets[] | select(.name == "version.json") | .id][0] // ""')
if [ -z "$id" ]; then
  echo "아직 공개된 version.json 이 없음" >&2
  echo "publish=yes"
  exit 0
fi
live=$(gh api -H "Accept: application/octet-stream" "repos/$repo/releases/assets/$id" | jq -er '.build | tonumber | floor')
echo "공개된 빌드 $live, 이 빌드 $mine" >&2
if [ "$live" -gt "$mine" ]; then
  echo "publish=no"
else
  echo "publish=yes"
fi
