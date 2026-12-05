# 소개영상 · 로고 · 스팀 그림

모두 이 저장소의 게임 화면과 직접 그린 로고로 만든다 (다른 게임·회사 자료 없음).

## 로고
- `logo.html` — 칼에 벤 듯 비스듬히 갈라진 BOUND (O 자리는 갈고리 고리, 줄이 DUELIST 로 늘어짐). 브라우저로 열어 투명 PNG 로 찍는다.
- 글꼴: Anton, Chakra Petch Bold, 한글은 Black Han Sans. 모두 SIL Open Font License (Google Fonts) —
  그림·영상에 써도 되고 표기 의무 없음. 글꼴 파일은 저장소에 넣지 않는다.
- PNG 로 만들 때는 브라우저(Playwright/Chromium)로 SVG 를 열어 찍는다 (글꼴을 @font-face 로 불러온다).

## 스팀 그림 바탕
```
xvfb-run -a -s "-screen 0 3840x2160x24" godot --resolution 2560x1440 -s res://tests/keyart_shots.gd \
  -- out=/tmp/ka_wide.png res=2560x1440 frame=wide     # tall: 1500x1800, hero: 3840x1240
```
(클라우드에선 `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json` 필요)

## 소개영상
1. 장면 찍기 (장면 이름은 `tests/trailer_video.gd` 의 SHOTS):
   ```
   xvfb-run -a -s "-screen 0 1920x1080x24" godot --resolution 1920x1080 --fixed-fps 30 \
     --write-movie /tmp/hd/fp_sword.avi -s res://tests/trailer_video.gd -- shot=fp_sword res=1920x1080
   ```
2. 글자 그림(png): title_bg, title_logo, end_logo, c_* (1920x1080, 투명 배경).
3. 합치기: `python3 tools/trailer/make_trailer.py /tmp/hd /tmp/cap bound_duelist_trailer.mp4`
   - 어느 장면의 몇 번째 프레임을 쓸지는 `CUTS` 표에서 고친다.
   - 소리: 게임 효과음 + `audio/music/arena.ogg` (audio/CREDITS.md — 녹음 재료 일부가 CC BY 4.0 이라
     영상을 올릴 때 설명란에 "Sound: Oculus Audio Pack 01 by Oculus VR, LLC (CC BY 4.0)" 를 적는다).

## 보여주기용 플레이 영상 (자막·로고 없음)
`tests/trailer_video.gd` 의 sk_* (스킬), duo (1대2), duel_long, train (연습장) 장면을 더 찍은 뒤
`python3 tools/trailer/make_trailer.py play /tmp/hd bound_duelist_gameplay.mp4` (구간은 `PLAY_CUTS`).
