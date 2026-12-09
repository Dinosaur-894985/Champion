# 자연 모델 출처 (나무·덤불·바위·꽃·풀)

- 이 폴더의 `.glb` 는 Quaternius 의 **Ultimate Stylized Nature** (https://quaternius.com) 모델을
  `tools/blender/make_nature.py` (블렌더 헤드리스)로 다듬은 것입니다.
  (세운 방향 맞추기, 재질 이름 통일, 그늘을 꼭짓점 색으로 굽기, 눈 덮인 소나무 만들기)
- 쓴 모델: NormalTree_5, BirchTree_4, MapleTree_1/2/4, PineTree_1/2/3/5, Bush 계열, Rock 계열,
  Grass_Large, Flower_3_Clump
- 잎·꽃 무늬 `.png` 는 같은 모음의 잎 그림을 흑백·512 크기로 줄인 것입니다.
- 라이선스: CC0 1.0 퍼블릭 도메인 (https://creativecommons.org/publicdomain/zero/1.0/). 누구나 자유롭게 쓸 수 있습니다.
- 다시 만들기: 원본 FBX 폴더를 받아 `python make_nature.py -- <원본 폴더> <저장소 폴더>` (README 참고).
