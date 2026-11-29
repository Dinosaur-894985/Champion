#!/bin/sh
# Windows 버전의 온라인 연결 부품(godot webrtc-native, MIT)을 받아 webrtc/ 폴더에 넣는다.
# 웹 버전은 브라우저에 WebRTC 가 있어서 필요 없다 (웹 내보내기에서는 webrtc/ 를 뺀다).
# 저장소에는 넣지 않고(.gitignore), 빌드할 때마다 이 스크립트로 받는다. 받은 파일이 맞는지 해시로 확인한다.
set -e
VER=1.1.0-stable
SHA=5a0b01b279a1d04b36dde7273469fcf00839d6cdb1f274a32960d94acf347c77
URL=https://github.com/godotengine/webrtc-native/releases/download/$VER/godot-extension-webrtc.zip
TMP=/tmp/godot-webrtc-$VER.zip
[ -f "$TMP" ] || curl -sSfL -o "$TMP" "$URL"
echo "$SHA  $TMP" | sha256sum -c -
unzip -o -q "$TMP" 'webrtc/webrtc.gdextension' 'webrtc/LICENSE*' \
  'webrtc/lib/libwebrtc_native.linux.template_*.x86_64.so' \
  'webrtc/lib/libwebrtc_native.windows.template_*.x86_64.dll' -d .
ls webrtc/lib
