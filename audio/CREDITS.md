# 소리 출처와 라이선스

효과음(`sfx/`), 경기장 배경 소리(`ambience/`), 배경음악(`music/`)은 이 프로젝트의 코드가
**진짜 녹음 재료와 직접 합성한 소리를 섞어서** 만든 것입니다.

## 녹음 재료

1. **"Oculus Audio Pack 01"** by Oculus VR, LLC
   (https://developers.meta.com/vr/downloads/package/oculus-audio-pack-1/),
   licensed under CC BY 4.0 (`LICENSE-CC-BY-4.0.txt`).
   Files renamed to the UCS naming convention; OGG previews transcoded from the original WAVs
   (via github.com/facebookincubator/meta-open-sound).
   이 게임에서는 잘라 붙이고, 높낮이를 바꾸고, 합성 소리와 섞어서 씁니다 (칼 부딪힘, 주먹, 발소리,
   옷 스침, 휙 소리, 사슬, 탄피, 마법, 나무·쇠 부딪힘, 화면 버튼, 바람·새·호수·풍경 소리).
2. **VS Chamber Orchestra: Community Edition** — Versilian Studios (Sam Gossner, Simon Dalzell,
   샘플 편집 Elan Hickler/Soundemote), CC0 1.0 (퍼블릭 도메인). github.com/sgossner/VSCO-2-CE
   배경음악 전부(경기장 두 층, 처음 화면, 승리·패배)를 이 오케스트라 녹음(현악 합주, 호른·트롬본·
   트럼펫·튜바, 팀파니, 큰북, 심벌)으로 한 음씩 연주합니다. 원본은 만들 때만 고정된 버전
   (커밋 44030090)에서 받아 쓰고(`tools/audio/orch.py`, 목록 `tools/audio/vsco_files.txt`), 저장소와 게임에는
   만든 음악만 들어갑니다.

3. **Kenney "Impact Sounds", "RPG Audio"** — Kenney (www.kenney.nl), CC0 1.0 (퍼블릭 도메인).
   칼에 베이는 소리, 쇠·나무·판 부딪힘, 가죽·허리띠·칼 뽑기·걸쇠 소리. 원본은 `tools/audio/kenney/` 에
   그대로 두고(게임에는 안 실림), 가공한 결과만 게임에 들어갑니다.

종소리나 사인파처럼 '띵' 하고 우는 전자음은 쓰지 않고, 신호음(공격 신호, 숫자 세기, 필살기 준비 등)도
진짜 녹음으로 만듭니다.

Oculus·Meta 원본 녹음 파일은 저장소와 게임에 넣지 않고, 만들 때만 고정된 버전
(meta-open-sound 커밋 514c926e)을 받아 씁니다 (`tools/audio/samples.py`).

## 직접 만든 부분

무기·스킬마다 다른 개성 소리(쇠 울림, 낮은 울림, 마법 반짝임 등)는
`tools/audio/synth.py` 의 수학 함수로 직접 합성했습니다. 배경음악 악보는 전부 이 프로젝트의 오리지널입니다.

## 다시 만들기

```
pip install numpy scipy        # ffmpeg 도 필요
python3 tools/audio/make_music.py   # 음악 + sound_bank.gd 의 음악 목록
python3 tools/audio/make_ambience.py
python3 tools/audio/make_sfx.py   # 효과음 + scripts/audio/sound_bank.gd(소리 목록) 를 새로 씀
```

같은 시드로 돌리므로 항상 같은 소리가 나옵니다. 효과음을 다시 만들면 예전 소리와 같은 크기로 들리게
음량이 자동으로 맞춰집니다.
