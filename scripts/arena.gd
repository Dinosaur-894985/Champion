class_name Arena
extends Node3D
## 경기장: 하늘 위에 떠 있는 3층짜리 돌 경기장.
##   1층 (바닥 0m)   : 가운데 결투 원, 낮은 받침돌, 화분, 바람 발판
##   2층 (2.5~3.5m) : 서쪽 집, 동쪽 집, 북쪽 회랑, 남쪽 테라스, 부서지는 돌기둥
##   3층 (6.5m)     : 가운데 네 기둥과 그 위 다리 두 개, 동쪽 탑. 오르내리는 발판으로 올라간다.
## 가장자리에는 벽이 없다. 밀려 떨어지면 아래 허공으로 떨어진다 (VerticalKit 참고).
## 바닥은 네 겹 고리로 나뉘어 있고, 대결이 길어지면 바깥 고리부터 무너진다 (ArenaDirector 가 정한다).
##
## 모든 구조물은 아래 표(BLOCKS, RAMPS, LIFTS, ZIPLINES)에 적혀 있고,
## 표를 고치면 모양, 충돌, AI 길찾기가 함께 바뀐다.
##
## AI 길찾기
##   바닥에는 2.5m 간격으로 길목 점을 깔고, 구조물 위에도 점을 깐다.
##   점끼리는 "걷기", "점프"(낮은 턱), "벽 타기"(높은 벽, 벽을 탈 수 있는 캐릭터만), "뛰어내리기",
##   "발판"(오르내리는 발판 타기), "짚라인"(높은 곳에서 줄 타고 내려가기) 으로 잇는다.
##   find_path() 가 이 점들을 따라가는 길을 알려 준다. 무너질 고리의 점은 꺼서 그쪽으로 가지 않는다.

const HALF := 27.0              # 경기장 반 너비
const GRID := 2.5
## 바닥 고리: 가운데(0)부터 바깥(3)까지, 가운데에서 이 거리(가로·세로 중 큰 쪽)까지
const RINGS := [11.0, 17.0, 23.0, 27.0]
const TIER3 := 6.5
## 윗면 장식(띠, 판)은 몸통 윗면보다 이만큼 높게 둔다. 같은 높이에 색이 다른 면 두 장이 겹치면
## 화면을 돌릴 때 두 색이 번갈아 비치며 반짝인다 (특히 웹 버전).
const LIFT_TOP := 0.025

# ---- 우리 경기장 색 ----
const C_FLOOR_A := Color(0.70, 0.63, 0.53)
const C_FLOOR_B := Color(0.65, 0.58, 0.48)
const C_GROUT := Color(0.50, 0.43, 0.36)
const C_TEAL := Color(0.08, 0.42, 0.46)
const C_CORAL := Color(0.86, 0.38, 0.30)
const C_NAVY := Color(0.19, 0.23, 0.36)
const C_GOLD := Color(0.95, 0.74, 0.30)
const C_STONE := Color(0.88, 0.85, 0.79)
const C_STONE2 := Color(0.74, 0.69, 0.62)
const C_ROCK := Color(0.52, 0.46, 0.42)

## 구조물: 이름, 가운데 (x, z), 크기 (x, z), 밑면 높이, 높이, 모양
##   on: 이 구조물 위에 얹혀 있음 / float: 공중에 떠 있는 다리 (밑으로 지나갈 수 있음)
##   no_climb: 벽 타기 불가 / pickup: 아이템이 생기는 자리 이름
const BLOCKS := [
	# ---- 가운데 (끝까지 남는 곳) ----
	{"id": "spire_nw", "c": Vector2(-7, -7), "s": Vector2(2.4, 2.4), "base": 0.0, "h": TIER3, "style": "pillar", "pickup": "기둥 꼭대기"},
	{"id": "spire_ne", "c": Vector2(7, -7), "s": Vector2(2.4, 2.4), "base": 0.0, "h": TIER3, "style": "pillar", "pickup": "기둥 꼭대기"},
	{"id": "spire_sw", "c": Vector2(-7, 7), "s": Vector2(2.4, 2.4), "base": 0.0, "h": TIER3, "style": "pillar", "pickup": "기둥 꼭대기"},
	{"id": "spire_se", "c": Vector2(7, 7), "s": Vector2(2.4, 2.4), "base": 0.0, "h": TIER3, "style": "pillar", "pickup": "기둥 꼭대기"},
	{"id": "bridge_n", "c": Vector2(0, -7), "s": Vector2(11.6, 1.8), "base": TIER3 - 0.5, "h": 0.5, "style": "bridge", "float": true, "pickup": "북쪽 다리"},
	{"id": "bridge_s", "c": Vector2(0, 7), "s": Vector2(11.6, 1.8), "base": TIER3 - 0.5, "h": 0.5, "style": "bridge", "float": true, "pickup": "남쪽 다리"},
	{"id": "plinth_w", "c": Vector2(-4.2, 0), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "plinth_e", "c": Vector2(4.2, 0), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "plinth"},
	# ---- 2층 (세 번째로 무너짐) ----
	{"id": "west_house", "c": Vector2(-14, 0), "s": Vector2(5, 9), "base": 0.0, "h": 3.5, "style": "house", "pickup": "서쪽 지붕"},
	{"id": "east_house", "c": Vector2(14, 0), "s": Vector2(5, 9), "base": 0.0, "h": 3.0, "style": "house"},
	{"id": "east_tower", "c": Vector2(15.0, 1.5), "s": Vector2(3.0, 3.0), "base": 3.0, "h": TIER3 - 3.0, "style": "tower", "on": "east_house", "pickup": "동쪽 탑"},
	{"id": "gallery", "c": Vector2(0, -14), "s": Vector2(14, 3.5), "base": 0.0, "h": 3.0, "style": "gallery", "pickup": "북쪽 회랑"},
	{"id": "terrace", "c": Vector2(0, 14), "s": Vector2(10, 4), "base": 0.0, "h": 2.5, "style": "terrace"},
	# ---- 바깥 둘째 고리 (두 번째로 무너짐) : 부서지는 돌기둥과 발판 ----
	{"id": "obelisk_nw", "c": Vector2(-19.5, -12), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "돌기둥 위"},
	{"id": "obelisk_se", "c": Vector2(19.5, 12), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "돌기둥 위"},
	{"id": "obelisk_ne", "c": Vector2(12, -19.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "돌기둥 위"},
	{"id": "obelisk_sw", "c": Vector2(-12, 19.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "돌기둥 위"},
	{"id": "step1", "c": Vector2(-19.5, 19.5), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 1.1, "style": "step"},
	{"id": "step2", "c": Vector2(-17.0, 21.0), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "step3", "c": Vector2(-14.6, 19.6), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 3.3, "style": "step"},
	{"id": "runwall_w", "c": Vector2(-5.5, 20), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "runwall_e", "c": Vector2(5.5, 20), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "planter_b1", "c": Vector2(19.5, -19.5), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_b2", "c": Vector2(-20, -20), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	# ---- 맨 바깥 고리 (가장 먼저 무너짐) ----
	{"id": "planter_a1", "c": Vector2(-25, -6), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a2", "c": Vector2(25, 6), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a3", "c": Vector2(8, 25), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a4", "c": Vector2(-8, -25), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
]

## 계단/경사로: 아래 끝, 위 끝, 너비, 올라가면 닿는 구조물
const RAMPS := [
	{"from": Vector3(-14, 0, 9.6), "to": Vector3(-14, 3.5, 4.5), "w": 3.0, "top": "west_house", "stairs": true},
	{"from": Vector3(13.0, 0, -9.6), "to": Vector3(13.0, 3.0, -4.5), "w": 3.0, "top": "east_house", "stairs": true},
	{"from": Vector3(12.8, 0, -14), "to": Vector3(7.0, 3.0, -14), "w": 3.0, "top": "gallery", "stairs": false},
	{"from": Vector3(-12.8, 0, -14), "to": Vector3(-7.0, 3.0, -14), "w": 3.0, "top": "gallery", "stairs": false},
	{"from": Vector3(-9.6, 0, 14), "to": Vector3(-5.0, 2.5, 14), "w": 2.6, "top": "terrace", "stairs": true},
	{"from": Vector3(9.6, 0, 14), "to": Vector3(5.0, 2.5, 14), "w": 2.6, "top": "terrace", "stairs": true},
]

## 오르내리는 발판: 가운데 (x, z), 올라가는 높이, 위에서 닿는 구조물, 처음 자리
const LIFTS := [
	{"c": Vector2(0, -9.45), "top": TIER3, "reach": "bridge_n", "start": "bottom"},
	{"c": Vector2(0, 9.45), "top": TIER3, "reach": "bridge_s", "start": "top"},
]

## 짚라인: 높은 끝, 낮은 끝 (줄 높이), 출발 구조물, 도착 구조물
const ZIPLINES := [
	{"id": "zip_east", "a": Vector3(14.0, TIER3 + 2.45, 1.5), "b": Vector3(-12.6, 3.5 + 2.3, -0.5), "from": "east_tower", "to": "west_house"},
	{"id": "zip_south", "a": Vector3(6.6, TIER3 + 2.45, 7.7), "b": Vector3(1.2, 2.5 + 2.3, 14.2), "from": "spire_se", "to": "terrace"},
]

## 발판끼리, 또는 발판에서 기둥으로 점프로 잇는 길
const JUMP_LINKS := [["step1", "step2"], ["step2", "step3"], ["step3", "obelisk_sw"]]
## 높이가 같아 걸어서 이어지는 구조물 (다리 ↔ 기둥)
const TOP_LINKS := [["bridge_n", "spire_nw"], ["bridge_n", "spire_ne"], ["bridge_s", "spire_sw"], ["bridge_s", "spire_se"]]

## 바람 발판: 가운데 (x, z), 내려앉는 곳(발 높이), 궤적 꼭대기 높이, 내려앉는 구조물(길찾기)
##   안쪽 둘은 기둥 꼭대기로 솟구치고, 바깥 둘은 집 지붕 위를 넘어 경기장 한가운데로 날아든다.
const LAUNCH_PADS := [
	{"id": "pad_sw", "c": Vector2(-10.5, 7.5), "to": Vector3(-7.0, TIER3, 7.0), "apex": 8.6, "area": "spire_sw"},
	{"id": "pad_ne", "c": Vector2(10.5, -7.5), "to": Vector3(7.0, TIER3, -7.0), "apex": 8.6, "area": "spire_ne"},
	{"id": "pad_w", "c": Vector2(-20.5, 0.0), "to": Vector3(-2.4, 0.0, 0.0), "apex": 9.0, "area": "ground"},
	{"id": "pad_e", "c": Vector2(20.5, -1.5), "to": Vector3(2.4, 0.0, -1.5), "apex": 9.0, "area": "ground"},
]

## 움직이는 장치 (scripts/arena/sky_motion.gd): 둘레를 도는 떠다니는 돌판, 바람 기둥, 결투 원 위 하늘 고리
const FERRIES := [
	{"r": 13.0, "y": 7.5, "period": 44.0, "phase": 0.0},
	{"r": 13.0, "y": 7.5, "period": 44.0, "phase": 0.5},
]
const UPDRAFTS := [
	{"c": Vector2(-20.0, 7.5), "top": 10.0},
	{"c": Vector2(20.0, -7.5), "top": 10.0},
]
const SKY_RING := {"y": 11.5}

## 낭떠러지에 떨어진 뒤 다시 서는 자리
const SAFE_SPOTS := [Vector3(0, 0.1, 4.5), Vector3(0, 0.1, -4.5), Vector3(-2.2, 0.1, 0), Vector3(2.2, 0.1, 0)]

# ---------------- 배치 B: 미래 경기장 ----------------
## 가운데는 넓게 비우고, 남북의 높은 탑 두 개(오르내리는 발판으로 오른다)에서 짚라인으로
## 동서의 낮은 단상에 내려앉는다. 바깥은 계단 달린 높은 단, 벽 달리기 벽, 부서지는 기둥, 바람 발판.
## 경기장 한가운데를 중심으로 점대칭 (어느 쪽에서 시작해도 똑같다).
const B_TOP := 6.5
const B_BLOCKS := [
	{"id": "tower_n", "c": Vector2(0, -10), "s": Vector2(3, 3), "base": 0.0, "h": B_TOP, "style": "pillar", "pickup": "북쪽 탑"},
	{"id": "tower_s", "c": Vector2(0, 10), "s": Vector2(3, 3), "base": 0.0, "h": B_TOP, "style": "pillar", "pickup": "남쪽 탑"},
	{"id": "deck_w", "c": Vector2(-8, 0), "s": Vector2(3, 6), "base": 0.0, "h": 1.2, "style": "plinth", "pickup": "서쪽 단상"},
	{"id": "deck_e", "c": Vector2(8, 0), "s": Vector2(3, 6), "base": 0.0, "h": 1.2, "style": "plinth", "pickup": "동쪽 단상"},
	{"id": "dais_ne", "c": Vector2(13.5, -13.5), "s": Vector2(5, 5), "base": 0.0, "h": 3.0, "style": "terrace", "pickup": "북동쪽 단"},
	{"id": "dais_sw", "c": Vector2(-13.5, 13.5), "s": Vector2(5, 5), "base": 0.0, "h": 3.0, "style": "terrace", "pickup": "남서쪽 단"},
	{"id": "runwall_n", "c": Vector2(-13, -15), "s": Vector2(6, 0.6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "runwall_s", "c": Vector2(13, 15), "s": Vector2(6, 0.6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "obelisk_w", "c": Vector2(-20, 6), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "기둥 위"},
	{"id": "obelisk_e", "c": Vector2(20, -6), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "기둥 위"},
	{"id": "obelisk_n", "c": Vector2(6, -20), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "기둥 위"},
	{"id": "obelisk_s", "c": Vector2(-6, 20), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "기둥 위"},
	{"id": "step_n1", "c": Vector2(-19.5, -19.5), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 1.1, "style": "step"},
	{"id": "step_n2", "c": Vector2(-17.2, -20.6), "s": Vector2(2.0, 2.0), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "step_s1", "c": Vector2(19.5, 19.5), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 1.1, "style": "step"},
	{"id": "step_s2", "c": Vector2(17.2, 20.6), "s": Vector2(2.0, 2.0), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "planter_b1", "c": Vector2(-20, -12), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_b2", "c": Vector2(20, 12), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a1", "c": Vector2(-25, 8), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a2", "c": Vector2(25, -8), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a3", "c": Vector2(-10, -25), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "planter_a4", "c": Vector2(10, 25), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
]
const B_RAMPS := [
	{"from": Vector3(13.5, 0, -5.6), "to": Vector3(13.5, 3.0, -11.0), "w": 3.0, "top": "dais_ne", "stairs": true},
	{"from": Vector3(-13.5, 0, 5.6), "to": Vector3(-13.5, 3.0, 11.0), "w": 3.0, "top": "dais_sw", "stairs": true},
]
const B_LIFTS := [
	{"c": Vector2(-3.05, -10), "top": B_TOP, "reach": "tower_n", "start": "bottom"},
	{"c": Vector2(3.05, 10), "top": B_TOP, "reach": "tower_s", "start": "top"},
]
const B_ZIPLINES := [
	{"id": "zip_n", "a": Vector3(1.0, B_TOP + 2.45, -9.0), "b": Vector3(7.6, 1.2 + 2.3, -1.4), "from": "tower_n", "to": "deck_e"},
	{"id": "zip_s", "a": Vector3(-1.0, B_TOP + 2.45, 9.0), "b": Vector3(-7.6, 1.2 + 2.3, 1.4), "from": "tower_s", "to": "deck_w"},
]
const B_JUMP_LINKS := [["step_n1", "step_n2"], ["step_s1", "step_s2"]]
## 항구 기중기 (경기장 남북 끝 바다 위): 팔 끝에 매달린 짐 캡슐(윗면 y, 탑 꼭대기와 거의 같은 높이)이 반지름 r 호를 그리며 swing 도만큼 오간다
## (HarborMotion). 북쪽 캡슐은 북쪽 탑 앞(가운데) ↔ 북동쪽 단 / 북서쪽 벽 쪽을 지난다. 두 기중기는 반대로 휘두른다.
const B_CRANES := [
	{"pivot": Vector2(0, -33), "r": 19.2, "y": 6.6, "swing": 46.0, "period": 20.0, "phase": 0.0},
	{"pivot": Vector2(0, 33), "r": 19.2, "y": 6.6, "swing": 46.0, "period": 20.0, "phase": 0.5},
]
## 짐 컨베이어: a 에서 b 쪽으로 실어 나른다 (끝에 바람 발판 pad_w / pad_e)
const B_BELTS := [
	{"a": Vector2(-24.5, -15.0), "b": Vector2(-24.5, -4.4), "speed": 4.5},
	{"a": Vector2(24.5, 15.0), "b": Vector2(24.5, 4.4), "speed": 4.5},
]
const B_PADS := [
	{"id": "pad_nw", "c": Vector2(-12.5, -6.5), "to": Vector3(-0.6, B_TOP, -10.0), "apex": 9.4, "area": "tower_n"},
	{"id": "pad_se", "c": Vector2(12.5, 6.5), "to": Vector3(0.6, B_TOP, 10.0), "apex": 9.4, "area": "tower_s"},
	{"id": "pad_w", "c": Vector2(-24.5, -2.0), "to": Vector3(-2.4, 0.0, -2.0), "apex": 9.0, "area": "ground"},
	{"id": "pad_e", "c": Vector2(24.5, 2.0), "to": Vector3(2.4, 0.0, 2.0), "apex": 9.0, "area": "ground"},
]

# ---------------- 배치 C: 노을 숲 (예전 수정 숲) ----------------
## 가운데 위로 통나무 다리가 지나가고, 그 양 끝은 바위 기둥이다 (돌계단 셋을 밟고 오른다).
## 기둥에서 짚라인을 타면 남북의 무너진 옛 건물 지붕으로 간다. 엄폐물(바위·덤불)이 많고 길이 꼬불꼬불하다.
## 점대칭.
const C_TOP := 4.5
const C_BLOCKS := [
	{"id": "rock_w", "c": Vector2(-6.5, 0), "s": Vector2(2.2, 2.2), "base": 0.0, "h": C_TOP, "style": "pillar", "pickup": "서쪽 바위 위"},
	{"id": "rock_e", "c": Vector2(6.5, 0), "s": Vector2(2.2, 2.2), "base": 0.0, "h": C_TOP, "style": "pillar", "pickup": "동쪽 바위 위"},
	{"id": "log", "c": Vector2(0, 0), "s": Vector2(10.8, 1.6), "base": C_TOP - 0.5, "h": 0.5, "style": "bridge", "float": true, "pickup": "통나무 다리"},
	{"id": "stone_w1", "c": Vector2(-6.5, 2.6), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 1.1, "style": "step"},
	{"id": "stone_w2", "c": Vector2(-9.0, 2.6), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "stone_w3", "c": Vector2(-8.9, 0.0), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 3.3, "style": "step"},
	{"id": "stone_e1", "c": Vector2(6.5, -2.6), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 1.1, "style": "step"},
	{"id": "stone_e2", "c": Vector2(9.0, -2.6), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "stone_e3", "c": Vector2(8.9, 0.0), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 3.3, "style": "step"},
	{"id": "ruin_n", "c": Vector2(0, -14), "s": Vector2(9, 4), "base": 0.0, "h": 3.0, "style": "gallery", "pickup": "북쪽 옛 건물"},
	{"id": "ruin_s", "c": Vector2(0, 14), "s": Vector2(9, 4), "base": 0.0, "h": 3.0, "style": "gallery", "pickup": "남쪽 옛 건물"},
	{"id": "bush_1", "c": Vector2(-3.5, -6.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_2", "c": Vector2(3.5, 6.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "runwall_w", "c": Vector2(-14.5, -6), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "runwall_e", "c": Vector2(14.5, 6), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "crystal_nw", "c": Vector2(-12.5, -12.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "비석 위"},
	{"id": "crystal_se", "c": Vector2(12.5, 12.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "비석 위"},
	{"id": "crystal_w", "c": Vector2(-20, -8), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "비석 위"},
	{"id": "crystal_e", "c": Vector2(20, 8), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "비석 위"},
	{"id": "bush_3", "c": Vector2(-19, 4), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_4", "c": Vector2(19, -4), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_5", "c": Vector2(4, -19.5), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_6", "c": Vector2(-4, 19.5), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "boulder_1", "c": Vector2(-19.5, 19.5), "s": Vector2(2.4, 2.4), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "boulder_2", "c": Vector2(19.5, -19.5), "s": Vector2(2.4, 2.4), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "bush_7", "c": Vector2(-25, -12), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_8", "c": Vector2(25, 12), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_9", "c": Vector2(12, -25), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "bush_10", "c": Vector2(-12, 25), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
]
const C_RAMPS := [
	{"from": Vector3(-9.4, 0, -14), "to": Vector3(-4.5, 3.0, -14), "w": 2.6, "top": "ruin_n", "stairs": true},
	{"from": Vector3(9.4, 0, 14), "to": Vector3(4.5, 3.0, 14), "w": 2.6, "top": "ruin_s", "stairs": true},
]
const C_ZIPLINES := [
	{"id": "zip_w", "a": Vector3(-6.3, C_TOP + 2.45, 0.6), "b": Vector3(-2.0, 3.0 + 2.3, 12.8), "from": "rock_w", "to": "ruin_s"},
	{"id": "zip_e", "a": Vector3(6.3, C_TOP + 2.45, -0.6), "b": Vector3(2.0, 3.0 + 2.3, -12.8), "from": "rock_e", "to": "ruin_n"},
]
const C_JUMP_LINKS := [["stone_w1", "stone_w2"], ["stone_w2", "stone_w3"], ["stone_w3", "rock_w"],
	["stone_e1", "stone_e2"], ["stone_e2", "stone_e3"], ["stone_e3", "rock_e"]]
const C_TOP_LINKS := [["log", "rock_w"], ["log", "rock_e"]]
const C_PADS := [
	{"id": "pad_ne", "c": Vector2(10.5, -8.0), "to": Vector3(-2.0, C_TOP, 0.0), "apex": 8.2, "area": "log"},
	{"id": "pad_sw", "c": Vector2(-10.5, 8.0), "to": Vector3(2.0, C_TOP, 0.0), "apex": 8.2, "area": "log"},
	{"id": "pad_w", "c": Vector2(-24.5, -3.0), "to": Vector3(-2.4, 0.0, -3.0), "apex": 9.0, "area": "ground"},
	{"id": "pad_e", "c": Vector2(24.5, 3.0), "to": Vector3(2.4, 0.0, 3.0), "apex": 9.0, "area": "ground"},
]
## 그네 통나무 (ForestMotion): 남북 바깥 고리 위에서 동서로 흔들린다. 두 끝 윗면 5.1m, 가운데 3.0m.
## 경기장 밖 큰 가지 나무가 매달고, 둘은 서로 반대로 흔들린다. 튀어 오르는 버섯이 그네 바깥 밑과 북서·남동 비석 옆에 있다.
const C_SWINGS := [
	{"a": Vector2(-5.8, -21.5), "b": Vector2(5.8, -21.5), "top": 3.0, "rope": 9.0, "period": 7.0, "phase": 0.0},
	{"a": Vector2(5.8, 21.5), "b": Vector2(-5.8, 21.5), "top": 3.0, "rope": 9.0, "period": 7.0, "phase": 0.5},
]
const C_MUSHROOMS := [
	{"c": Vector2(0, -25.2), "h": 6.5}, {"c": Vector2(0, 25.2), "h": 6.5},
	{"c": Vector2(-16.0, -16.5), "h": 6.5}, {"c": Vector2(16.0, 16.5), "h": 6.5},
]

# ---------------- 배치 D: 설산 사원 (설산 사원 경기장 전용) ----------------
## 남북 하늘에 하늘 제단(떠 있는 판)이 걸려 있고, 공중에 뜬 바위 디딤돌 다섯 개를 빙 돌며 밟고 오른다.
## 제단에서 짚라인을 타면 동서의 사원 본전 지붕으로 간다. 본전 위에는 탑, 바깥 모서리에는 종탑.
## 가운데 결투 원 양옆에는 얼음 연못이 있어 위에서는 미끄러진다 (밀리면 더 멀리 밀려난다).
## 점대칭.
const D_SKY := 5.25            # 하늘 제단 윗면
const D_BLOCKS := [
	{"id": "altar_n", "c": Vector2(0, -13), "s": Vector2(6, 3), "base": D_SKY - 0.5, "h": 0.5, "style": "bridge", "float": true, "pickup": "북쪽 하늘 제단"},
	{"id": "altar_s", "c": Vector2(0, 13), "s": Vector2(6, 3), "base": D_SKY - 0.5, "h": 0.5, "style": "bridge", "float": true, "pickup": "남쪽 하늘 제단"},
	# 떠 있는 디딤돌: 첫 돌만 땅에 박혀 있고, 나머지는 빙 돌며 0.85m 씩 높아진다
	{"id": "fly_n0", "c": Vector2(-9.1, -13.0), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.0, "style": "float_step"},
	{"id": "fly_n1", "c": Vector2(-8.34, -14.84), "s": Vector2(1.6, 1.6), "base": 1.35, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_n2", "c": Vector2(-6.5, -15.6), "s": Vector2(1.6, 1.6), "base": 2.2, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_n3", "c": Vector2(-4.66, -14.84), "s": Vector2(1.6, 1.6), "base": 3.05, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_n4", "c": Vector2(-3.9, -13.0), "s": Vector2(1.6, 1.6), "base": 3.9, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_s0", "c": Vector2(9.1, 13.0), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.0, "style": "float_step"},
	{"id": "fly_s1", "c": Vector2(8.34, 14.84), "s": Vector2(1.6, 1.6), "base": 1.35, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_s2", "c": Vector2(6.5, 15.6), "s": Vector2(1.6, 1.6), "base": 2.2, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_s3", "c": Vector2(4.66, 14.84), "s": Vector2(1.6, 1.6), "base": 3.05, "h": 0.5, "style": "float_step", "float": true},
	{"id": "fly_s4", "c": Vector2(3.9, 13.0), "s": Vector2(1.6, 1.6), "base": 3.9, "h": 0.5, "style": "float_step", "float": true},
	# 사원 본전과 그 위 탑
	{"id": "hall_w", "c": Vector2(-15, 4), "s": Vector2(5, 8), "base": 0.0, "h": 3.0, "style": "house", "pickup": "서쪽 본전 지붕"},
	{"id": "hall_e", "c": Vector2(15, -4), "s": Vector2(5, 8), "base": 0.0, "h": 3.0, "style": "house", "pickup": "동쪽 본전 지붕"},
	{"id": "pagoda_w", "c": Vector2(-15.5, 6.0), "s": Vector2(3, 3), "base": 3.0, "h": 3.5, "style": "tower", "on": "hall_w", "pickup": "서쪽 탑"},
	{"id": "pagoda_e", "c": Vector2(15.5, -6.0), "s": Vector2(3, 3), "base": 3.0, "h": 3.5, "style": "tower", "on": "hall_e", "pickup": "동쪽 탑"},
	# 바깥 모서리 종탑 (벽 타기로만 오른다)
	{"id": "bell_nw", "c": Vector2(-19, -19), "s": Vector2(2.6, 2.6), "base": 0.0, "h": 6.0, "style": "pillar", "pickup": "종탑 위"},
	{"id": "bell_se", "c": Vector2(19, 19), "s": Vector2(2.6, 2.6), "base": 0.0, "h": 6.0, "style": "pillar", "pickup": "종탑 위"},
	# 석등과 눈 둔덕 (숨거나 뛰어넘는다), 부서지는 돌기둥, 벽 달리기 벽
	{"id": "lamp_w", "c": Vector2(-10, -4), "s": Vector2(1.4, 1.4), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "lamp_e", "c": Vector2(10, 4), "s": Vector2(1.4, 1.4), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "drift_n", "c": Vector2(-4, -21), "s": Vector2(3.4, 1.4), "base": 0.0, "h": 1.1, "style": "drift"},
	{"id": "drift_s", "c": Vector2(4, 21), "s": Vector2(3.4, 1.4), "base": 0.0, "h": 1.1, "style": "drift"},
	{"id": "drift_w", "c": Vector2(-21, 10), "s": Vector2(1.4, 3.4), "base": 0.0, "h": 1.1, "style": "drift"},
	{"id": "drift_e", "c": Vector2(21, -10), "s": Vector2(1.4, 3.4), "base": 0.0, "h": 1.1, "style": "drift"},
	{"id": "obelisk_w", "c": Vector2(-20, 2), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "돌기둥 위"},
	{"id": "obelisk_e", "c": Vector2(20, -2), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "돌기둥 위"},
	{"id": "runwall_n", "c": Vector2(10, -20), "s": Vector2(6, 0.6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "runwall_s", "c": Vector2(-10, 20), "s": Vector2(6, 0.6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
]
const D_RAMPS := [
	{"from": Vector3(-15, 0, -4.6), "to": Vector3(-15, 3.0, 0.0), "w": 3.0, "top": "hall_w", "stairs": true},
	{"from": Vector3(15, 0, 4.6), "to": Vector3(15, 3.0, 0.0), "w": 3.0, "top": "hall_e", "stairs": true},
]
const D_ZIPLINES := [
	{"id": "zip_n", "a": Vector3(2.4, D_SKY + 2.45, -13.0), "b": Vector3(13.6, 3.0 + 2.3, -2.2), "from": "altar_n", "to": "hall_e"},
	{"id": "zip_s", "a": Vector3(-2.4, D_SKY + 2.45, 13.0), "b": Vector3(-13.6, 3.0 + 2.3, 2.2), "from": "altar_s", "to": "hall_w"},
]
const D_JUMP_LINKS := [["fly_n0", "fly_n1"], ["fly_n1", "fly_n2"], ["fly_n2", "fly_n3"], ["fly_n3", "fly_n4"], ["fly_n4", "altar_n"],
	["fly_s0", "fly_s1"], ["fly_s1", "fly_s2"], ["fly_s2", "fly_s3"], ["fly_s3", "fly_s4"], ["fly_s4", "altar_s"]]
const D_PADS := [
	{"id": "pad_w", "c": Vector2(-24.5, -2.0), "to": Vector3(-2.4, 0.0, -2.0), "apex": 9.0, "area": "ground"},
	{"id": "pad_e", "c": Vector2(24.5, 2.0), "to": Vector3(2.4, 0.0, 2.0), "apex": 9.0, "area": "ground"},
]
## 하늘 등불 발판 (TempleMotion): 땅 가까이 → 하늘 제단 옆 → 본전 지붕 옆 → 다시 땅. 자리마다 멈춘다 (wait 초).
## 북동과 남서에 하나씩, 반 바퀴 어긋나게 돈다.
const D_LANTERNS := [
	{"stops": [{"at": Vector3(9.5, 1.15, -9.5), "wait": 1.6}, {"at": Vector3(4.5, D_SKY, -13.0), "wait": 2.0},
		{"at": Vector3(11.1, 3.0, -5.5), "wait": 1.6}], "phase": 0.0},
	{"stops": [{"at": Vector3(-9.5, 1.15, 9.5), "wait": 1.6}, {"at": Vector3(-4.5, D_SKY, 13.0), "wait": 2.0},
		{"at": Vector3(-11.1, 3.0, 5.5), "wait": 1.6}], "phase": 0.5},
]
## 얼음 연못: 가운데 (x, z), 크기 (x, z). 위에서는 잘 멈추지 못하고 미끄러진다
const D_ICE := [
	{"c": Vector2(6.5, 7.5), "s": Vector2(6, 5)},
	{"c": Vector2(-6.5, -7.5), "s": Vector2(6, 5)},
]
## 얼음 위에서 발이 땅을 붙잡는 정도 (1 = 보통 바닥)
const ICE_GRIP := 0.2


## 배치(= 지형과 구조물 모양). 맵(MAPS)마다 하나씩 쓴다.
const LAYOUTS := {
	"a": {"name": "A 고대 유적", "blocks": BLOCKS, "ramps": RAMPS, "lifts": LIFTS, "ziplines": ZIPLINES,
		"jump_links": JUMP_LINKS, "top_links": TOP_LINKS, "pads": LAUNCH_PADS, "safe_spots": SAFE_SPOTS,
		"ferries": FERRIES, "updrafts": UPDRAFTS, "sky_ring": SKY_RING},
	"b": {"name": "B 미래 경기장", "blocks": B_BLOCKS, "ramps": B_RAMPS, "lifts": B_LIFTS, "ziplines": B_ZIPLINES,
		"jump_links": B_JUMP_LINKS, "top_links": [], "pads": B_PADS, "safe_spots": SAFE_SPOTS,
		"cranes": B_CRANES, "belts": B_BELTS},
	"c": {"name": "C 노을 숲", "blocks": C_BLOCKS, "ramps": C_RAMPS, "lifts": [], "ziplines": C_ZIPLINES,
		"jump_links": C_JUMP_LINKS, "top_links": C_TOP_LINKS, "pads": C_PADS, "safe_spots": SAFE_SPOTS,
		"swings": C_SWINGS, "mushrooms": C_MUSHROOMS},
	"d": {"name": "D 설산 사원", "blocks": D_BLOCKS, "ramps": D_RAMPS, "lifts": [], "ziplines": D_ZIPLINES,
		"jump_links": D_JUMP_LINKS, "top_links": [], "pads": D_PADS, "safe_spots": SAFE_SPOTS, "ice": D_ICE,
		"lanterns": D_LANTERNS},
	"e": RailLayout.LAYOUT,    # 달리는 열차 지붕 (scripts/arena/rail_layout.gd)
	"f": ClockLayout.LAYOUT,   # 거대한 시계탑 안 (scripts/arena/clock_layout.gd)
	# 연습장 전용 (scripts/arena/practice_layout.gd). 맵 고르기에는 나오지 않는다
	"p": PracticeLayout.LAYOUT,
	# 보스전 전용 (scripts/arena/colossus_layout.gd). 역시 맵 고르기에는 나오지 않는다
	"boss": ColossusLayout.LAYOUT,
	"spire": SpireLayout.LAYOUT,   # 하늘을 나는 보스전 (scripts/arena/spire_layout.gd)
}

# ---------------- 맵 ----------------
## 맵 = 지형(배치) + 테마(색·빛·풍경·소리) 한 벌. 메뉴에서는 맵 하나만 고른다.
## 맵마다 지형지물(구조물 배치·장치)도 테마도 다르다.
const MAPS := {
	"a": {"name": "A 하늘 유적", "theme": "sky", "layout": "a"},
	"b": {"name": "B 미래 항구", "theme": "city", "layout": "b"},
	"c": {"name": "C 노을 숲", "theme": "garden", "layout": "c"},
	"d": {"name": "D 설산 사원", "theme": "snow", "layout": "d"},
	"e": {"name": "E 달리는 열차", "theme": "rail", "layout": "e"},
	"f": {"name": "F 거대 시계탑", "theme": "clock", "layout": "f"},
}
const MAP_ORDER := ["a", "b", "c", "d", "e", "f"]

# ---------------- 경기장 종류 ----------------
## "sky"    하늘 경기장: 한낮, 하늘 위에 뜬 돌 경기장 (처음 경기장)
## "garden" 노을 정원: 해 질 녘 호수 위 절벽 정원. 같은 뼈대를 90도 돌려 놓아 길이 다르고,
##          색·빛·풍경(호수, 꽃나무, 떠다니는 등불)이 다르다.
## "city"   미래 항구: 맑은 오후, 바다 위에 뜬 하얀 미래 도시 착륙장. 멀리 바다 위 하얀 고층 건물,
##          경기장 둘레를 도는 하늘 열차와 날아다니는 비행정 (B 맵).
## "snow"   설산 사원: 맑은 아침, 구름바다 위로 솟은 눈 덮인 봉우리 꼭대기의 사원. 눈이 내리고,
##          구조물 윗면에 눈이 쌓여 있다. 붉은 옻칠 나무와 석등 (노을 정원과 같은 사원 모양).
## "rail"   달리는 열차: 맑은 아침 푸른 초원의 높은 다리 위를 달리는 거대 특급 열차 지붕 (E 맵, RailLayout).
## "clock"  거대 시계탑: 톱니바퀴와 빛나는 시계판으로 둘러싸인 탑 안 (F 맵, ClockLayout).
## "altar"  거상의 제단: 옥빛 분화구 호수 위의 넓은 제단 (보스전 전용, ColossusLayout).
## "spire"  승천의 탑: 폭풍 구름 위로 솟은 상아색 탑 (이무기 보스전 전용, SpireLayout).
## 색 이름은 역할 이름이다 (teal = 첫째 강조색, coral = 둘째, navy = 짙은 색, gold = 반짝이 장식).
const THEMES := {
	# 하늘 유적 색: 따뜻한 상아색 돌 + 녹슨 구리(녹청) 하나를 주인공으로, 금속은 바랜 청동, 붉은 흙색은 길 표시에만.
	# (원색을 여러 개 섞으면 장식이 따로 놀아 보인다)
	"sky": {"name": "하늘 경기장", "turn": 0,
		"pal": {"floor_a": C_FLOOR_A, "floor_b": C_FLOOR_B, "grout": C_GROUT, "teal": Color(0.24, 0.50, 0.47),
			"coral": Color(0.76, 0.42, 0.30), "navy": Color(0.20, 0.27, 0.31), "gold": Color(0.83, 0.66, 0.36),
			"stone": Color(0.90, 0.86, 0.78), "stone2": Color(0.77, 0.71, 0.62), "rock": C_ROCK,
			"leaf": Color(0.36, 0.60, 0.38), "sand": Color(0.86, 0.76, 0.60), "window": Color(0.12, 0.17, 0.19)}},
	"garden": {"name": "노을 정원", "turn": 1,
		# C 노을 숲 (Aicron 시안 참고): 이끼 낀 회갈색 옛 돌, 따뜻한 나무, 옥빛 등. 분홍은 떨어지는 꽃잎에만
		"pal": {"floor_a": Color(0.71, 0.68, 0.57), "floor_b": Color(0.66, 0.63, 0.52), "grout": Color(0.48, 0.46, 0.37),
			"teal": Color(0.30, 0.62, 0.52), "coral": Color(0.95, 0.56, 0.38), "navy": Color(0.30, 0.24, 0.30),
			"gold": Color(0.98, 0.80, 0.42), "stone": Color(0.74, 0.71, 0.63), "stone2": Color(0.62, 0.59, 0.52),
			"rock": Color(0.52, 0.47, 0.42), "leaf": Color(0.50, 0.62, 0.32), "sand": Color(0.88, 0.80, 0.66),
			"window": Color(0.20, 0.17, 0.16)}},
	"train": TRAIN_THEME,
	"rail": RailLayout.THEME,
	"clock": ClockLayout.THEME,
	"altar": ColossusLayout.THEME,
	"spire": SpireLayout.THEME,
	"snow": {"name": "설산 사원", "turn": 3,
		"pal": {"floor_a": Color(0.80, 0.81, 0.85), "floor_b": Color(0.75, 0.76, 0.81), "grout": Color(0.56, 0.57, 0.64),
			"teal": Color(0.22, 0.44, 0.64), "coral": Color(0.80, 0.22, 0.20), "navy": Color(0.16, 0.18, 0.28),
			"gold": Color(0.95, 0.76, 0.34), "stone": Color(0.86, 0.86, 0.89), "stone2": Color(0.68, 0.69, 0.75),
			"rock": Color(0.42, 0.42, 0.49), "leaf": Color(0.20, 0.38, 0.30), "sand": Color(0.92, 0.94, 0.97),
			"window": Color(0.18, 0.20, 0.30)}},
	"city": {"name": "미래 항구", "turn": 0,
		"pal": {"floor_a": Color(0.86, 0.88, 0.91), "floor_b": Color(0.80, 0.83, 0.87), "grout": Color(0.50, 0.58, 0.67),
			"teal": Color(0.08, 0.56, 0.72), "coral": Color(0.98, 0.50, 0.22), "navy": Color(0.13, 0.19, 0.31),
			"gold": Color(0.98, 0.80, 0.34), "stone": Color(0.93, 0.94, 0.96), "stone2": Color(0.73, 0.78, 0.84),
			"rock": Color(0.44, 0.49, 0.58), "leaf": Color(0.30, 0.62, 0.48), "sand": Color(0.90, 0.89, 0.86),
			"window": Color(0.12, 0.22, 0.34)}},
}
## "train"  협곡 훈련장 (연습장 전용): 늦은 아침, 붉은 사암 협곡 한가운데 메사 꼭대기. 모래빛 바닥,
##          옥빛·주황 깃발, 매와 연이 나는 하늘 (scripts/arena/practice_layout.gd)
const TRAIN_THEME := {"name": "협곡 훈련장", "turn": 0,
	"pal": {"floor_a": Color(0.88, 0.77, 0.62), "floor_b": Color(0.84, 0.72, 0.57), "grout": Color(0.64, 0.48, 0.38),
		"teal": Color(0.10, 0.56, 0.52), "coral": Color(0.93, 0.47, 0.22), "navy": Color(0.22, 0.20, 0.34),
		"gold": Color(1.0, 0.80, 0.30), "stone": Color(0.95, 0.89, 0.79), "stone2": Color(0.82, 0.69, 0.56),
		"rock": Color(0.70, 0.38, 0.27), "leaf": Color(0.50, 0.62, 0.34), "sand": Color(0.96, 0.85, 0.64),
		"window": Color(0.22, 0.18, 0.24)}}
const THEME_ORDER := ["sky", "city", "garden", "snow", "rail", "clock"]
## 하늘과 빛 (Game._build_environment 가 쓴다). 웹은 거기서 따로 조금 눌러 준다.
## grade_lo / grade_hi: 색보정 (그늘 / 밝은 곳에 더할 빛깔, RenderFinish.grade_lut)
const ENV := {
	"rail": RailLayout.ENV,
	"clock": ClockLayout.ENV,
	"altar": ColossusLayout.ENV,
	"spire": SpireLayout.ENV,
	# 하늘 결투 신전: 늦은 오후. 낮은 해의 따뜻한 빛과 긴 그림자, 그늘은 푸르게 (밝은 곳과 어두운 곳의 차이)
	"sky": {"top": Color(0.30, 0.55, 0.80), "horizon": Color(1.0, 0.84, 0.66), "ground_h": Color(0.99, 0.86, 0.76),
		"ground_b": Color(0.74, 0.68, 0.82), "ambient": Color(0.72, 0.74, 0.86), "fog": Color(0.98, 0.87, 0.78),
		"fog_density": 0.004, "sun_rot": Vector3(-33, -38, 0), "sun": Color(1.0, 0.86, 0.66), "sun_energy": 1.18,
		"saturation": 1.05, "fill": Color(0.52, 0.64, 0.92),
		"grade_lo": Color(-0.035, -0.005, 0.06), "grade_hi": Color(0.05, 0.025, -0.03)},
	# 노을 숲: 낮게 비치는 금빛 해, 숲 사이 옅은 안개
	"garden": {"top": Color(0.34, 0.44, 0.76), "horizon": Color(1.0, 0.76, 0.50), "ground_h": Color(0.96, 0.72, 0.50),
		"ground_b": Color(0.36, 0.34, 0.30), "ambient": Color(0.90, 0.84, 0.78), "fog": Color(0.98, 0.80, 0.60),
		"fog_density": 0.0045, "sun_rot": Vector3(-28, 115, 0), "sun": Color(1.0, 0.80, 0.58), "sun_energy": 1.12,
		"saturation": 1.16, "exposure_web": 0.52,
		"grade_lo": Color(0.03, -0.015, 0.05), "grade_hi": Color(0.05, 0.02, -0.035)},
	"snow": {"top": Color(0.20, 0.42, 0.84), "horizon": Color(0.84, 0.91, 0.98), "ground_h": Color(0.88, 0.92, 0.97),
		"ground_b": Color(0.56, 0.63, 0.74), "ambient": Color(0.84, 0.88, 0.97), "fog": Color(0.88, 0.92, 0.99),
		"fog_density": 0.0035, "sun_rot": Vector3(-38, 160, 0), "sun": Color(1.0, 0.95, 0.88), "sun_energy": 1.0,
		"saturation": 1.06, "exposure": 0.76, "exposure_web": 0.5, "clouds": 0.3, "fill": Color(0.58, 0.72, 1.0),
		"grade_lo": Color(-0.03, 0.0, 0.06), "grade_hi": Color(0.0, 0.01, 0.015)},
	"city": {"top": Color(0.16, 0.48, 0.92), "horizon": Color(0.80, 0.92, 0.98), "ground_h": Color(0.70, 0.86, 0.93),
		"ground_b": Color(0.18, 0.40, 0.56), "ambient": Color(0.84, 0.89, 0.95), "fog": Color(0.82, 0.92, 0.98),
		"fog_density": 0.003, "sun_rot": Vector3(-50, 62, 0), "sun": Color(1.0, 0.96, 0.90), "sun_energy": 1.0,
		"saturation": 1.1, "exposure": 0.8, "exposure_web": 0.56, "clouds": 0.35, "fill": Color(0.55, 0.80, 1.0),
		"grade_lo": Color(-0.03, 0.02, 0.05), "grade_hi": Color(0.02, 0.01, 0.0)},
	"train": {"top": Color(0.20, 0.48, 0.86), "horizon": Color(0.98, 0.88, 0.74), "ground_h": Color(0.95, 0.78, 0.60),
		"ground_b": Color(0.62, 0.40, 0.30), "ambient": Color(0.92, 0.86, 0.80), "fog": Color(0.98, 0.88, 0.76),
		"fog_density": 0.0026, "sun_rot": Vector3(-48, 40, 0), "sun": Color(1.0, 0.93, 0.82), "sun_energy": 1.0,
		"saturation": 1.1, "exposure": 0.8, "exposure_web": 0.56, "clouds": 0.25, "fill": Color(0.62, 0.76, 1.0),
		"grade_lo": Color(0.02, -0.01, 0.04), "grade_hi": Color(0.04, 0.02, -0.03)},
}

var theme := "sky"              # Game 이 add_child 전에 정한다
var layout := "a"               # 배치와 모양 (LAYOUTS). Game 이 add_child 전에 정한다
var _pal := {}                  # 지금 경기장 색
var _lay := {}                  # 지금 경기장 표 (BLOCKS 등을 돌려 놓은 것)
var edge_half := HALF           # 이 경기장 반 너비 (연습장은 더 넓다: PracticeLayout.HALF)
var rings: Array = RINGS        # 이 경기장 바닥 고리

var fighters: Array = []        # 플레이어와 AI (Game 이 넣어 준다)
var spawn_rule := Callable()    # 떨어진 몸이 다시 설 자리를 따로 정할 때 (점령전: 자기 진영)
var director: ArenaDirector
var lifts: Array[ArenaLift] = []
var pads: Array[LaunchPad] = []
var ziplines: Array[Zipline] = []
var props: Array[AltarProp] = []  # 거상이 부수는 기물 (보스전 맵만)
var breakables := {}            # id -> BreakablePillar
var alive_ring := 3             # 이 번호까지의 고리가 남아 있다 (경고가 뜬 고리는 이미 빠진다)

var _mats := {}
var _blocks := {}               # id -> 표 항목
var _rings: Array[Node3D] = []
var _halves := {}               # 고리 번호 -> [북쪽 노드, 남쪽 노드] (칸이 따로 떨어져 나가는 열차 맵만)
var _ring_bodies := {}          # 고리 번호 -> [StaticBody3D]
var _ring_warn := {}            # 고리 번호 -> 경고 줄무늬 MeshInstance3D
var _cur: Node3D                # 지금 만드는 것을 붙일 곳 (고리 노드)
# 길찾기
var _astar_climb := AStar3D.new()   # 벽을 탈 수 있는 캐릭터용
var _astar_walk := AStar3D.new()    # 못 타는 캐릭터용
var _node_pos := PackedVector3Array()
var _node_area := PackedStringArray()
var _node_ring := PackedInt32Array()
var _edge_kind := {}                # "a>b" -> "walk" / "jump" / "climb" / "drop" / "lift" / "zip"
var _edge_ref := {}                 # "a>b" -> 발판/짚라인 번호
var _obstacles := []                # 바닥에서 지나갈 수 없는 사각형 (Rect2)


func _ready() -> void:
	_setup_theme()
	_make_materials()
	for b in _lay.blocks:
		_blocks[b.id] = b
	for i in rings.size():
		var r := Node3D.new()
		r.name = "Ring%d" % i
		add_child(r)
		_rings.append(r)
		_ring_bodies[i] = []
		if i > 0 and not _lay.floors.is_empty():
			_halves[i] = []
			for side in 2:
				var h := Node3D.new()
				h.name = "Half%d" % side
				h.set_meta("no_merge", true)   # 남북이 따로 떨어져 나가니 따로 합친다
				r.add_child(h)
				_halves[i].append(h)
	_build_floor()
	for b in _lay.blocks:
		_cur = ring_node(block_ring(b), b.c.y)
		_build_block(b)
	_fill_slots()
	ColossusLayout.build_props(self)
	for r in _lay.ramps:
		_cur = ring_node(ring_at(r.from), r.from.z)
		_build_ramp(r)
	_cur = _rings[0]
	for l in _lay.lifts:
		_build_lift(l)
	for z in _lay.ziplines:
		var zl := Zipline.new()
		add_child(zl)
		zl.setup(z.id, z.a, z.b, _mats)
		ziplines.append(zl)
	for pd in _lay.pads:
		var pad := LaunchPad.new()
		var c: Vector2 = pd.c
		ring_node(ring_at(Vector3(c.x, 0, c.y)), c.y).add_child(pad)
		pad.setup(pd.id, Vector3(c.x, 0, c.y), pd.to, pd.apex, _mats)
		pads.append(pad)
		# 발판은 지나가는 바닥이 아니다: AI 는 탈 때만 밟는다
		_obstacles.append(Rect2(c - Vector2.ONE * LaunchPad.RADIUS, Vector2.ONE * LaunchPad.RADIUS * 2.0))
	_build_ice()
	motion = SkyMotion.build(self)   # 떠다니는 돌판·바람 기둥·하늘 고리 (A 하늘 결투 신전)
	harbor = HarborMotion.build(self)   # 항구 기중기·짐 컨베이어 (B 미래 항구)
	forest = ForestMotion.build(self)   # 그네 통나무·튀어 오르는 버섯 (C 노을 숲)
	temple = TempleMotion.build(self)   # 하늘 등불 발판 (D 설산 사원)
	rail = RailMotion.build(self)       # 옆 선로 화물차·터널·낮은 신호판 (E 달리는 열차)
	clock = ClockMotion.build(self)     # 시곗바늘 다리·톱니 승강기·종 계단·큰 추 (F 거대 시계탑)
	spire = SpireMotion.build(self)     # 층층 발코니·나선 돌판·차오르는 폭풍 (승천의 탑)
	for u in _lay.get("updrafts", []):
		_obstacles.append(Rect2(u.c - Vector2.ONE * Updraft.RADIUS, Vector2.ONE * Updraft.RADIUS * 2.0))
	if clock:
		_obstacles.append_array(ClockMotion.nav_obstacles(self))
	ArenaDressing.dress(self)   # 벽 밑 소품 무리·가장자리 화로·깃발 줄 (scripts/arena/set_dressing.gd)
	_build_backdrop()
	FarScenery.build(self, theme)   # 아주 먼 산맥·섬·도시 윤곽 (scripts/arena/far_scenery.gd)
	_build_sky_life()
	_build_nav()
	# 고리마다 움직이지 않는 구조물·장식을 겉모습(재질)별로 한 덩어리로 합친다.
	# 고리는 무너질 때 통째로 떨어지니 안쪽 조각은 따로 움직이지 않는다. 발판·승강기·부서지는 기둥처럼
	# 스크립트가 붙은 것은 그대로 둔다. 그리는 횟수가 줄어 내장 그래픽·웹에서 가벼워진다 (tests/perf_test.gd)
	for r in _rings:
		LowPoly.merge_static(r, _ring_warn.values())
	for hs in _halves.values():
		for h in hs:
			LowPoly.merge_static(h)
	director = ArenaDirector.new()
	director.arena = self
	add_child(director)


func set_fighters(list: Array) -> void:
	fighters = list
	director.fighters = list
	for l in lifts:
		l.fighters = list
	for pd in pads:
		pd.fighters = list
	if motion:
		motion.set_fighters(list)
	if harbor:
		harbor.set_fighters(list)
	if forest:
		forest.set_fighters(list)
	if rail:
		rail.set_fighters(list)
	if clock:
		clock.set_fighters(list)
	if spire:
		spire.set_fighters(list)


## 경기장 종류에 맞게 색과 표를 준비한다. 표는 가운데를 축으로 90도씩 돌린다 (turn).
## 판 바꾸기(mix_seed)가 켜져 있으면 좌우를 뒤집고(mirrored), 빈 바닥에 기둥·담·바위를 새로 세운다.
func _setup_theme() -> void:
	if not THEMES.has(theme):
		theme = "sky"
	if not LAYOUTS.has(layout):
		layout = "a"
	var t: Dictionary = THEMES[theme]
	var lay: Dictionary = LAYOUTS[layout]
	edge_half = float(lay.get("half", HALF))
	rings = lay.get("rings", RINGS)
	_pal = t.pal
	var turn: int = t.turn
	var rng := RandomNumberGenerator.new()
	rng.seed = mix_seed
	mirrored = mix_seed != 0 and mix_mirror(mix_seed)
	rng.randf()   # mix_mirror 가 쓴 첫 수를 건너뛴다
	_lay = {"turn": turn, "mirror": mirrored}
	var blocks := []
	for b in lay.blocks:
		var nb: Dictionary = b.duplicate()
		nb.c = _xf2(b.c)
		if turn % 2 == 1:
			nb.s = Vector2(b.s.y, b.s.x)
		blocks.append(nb)
	var ramps := []
	for r in lay.ramps:
		var nr: Dictionary = r.duplicate()
		nr.from = place(r.from)
		nr.to = place(r.to)
		ramps.append(nr)
	var lifts_t := []
	for l in lay.lifts:
		var nl: Dictionary = l.duplicate()
		nl.c = _xf2(l.c)
		lifts_t.append(nl)
	var zips := []
	for z in lay.ziplines:
		var nz: Dictionary = z.duplicate()
		nz.a = place(z.a)
		nz.b = place(z.b)
		zips.append(nz)
	var pads_t := []
	for pd in lay.pads:
		var np: Dictionary = pd.duplicate()
		np.c = _xf2(pd.c)
		np.to = place(pd.to)
		pads_t.append(np)
	var safe := []
	for sp in lay.safe_spots:
		safe.append(place(sp))
	var drafts := []
	for u in lay.get("updrafts", []):
		var nu: Dictionary = u.duplicate()
		nu.c = _xf2(u.c)
		drafts.append(nu)
	var cranes := []
	for c in lay.get("cranes", []):
		var nc: Dictionary = c.duplicate()
		nc.pivot = _xf2(c.pivot)
		cranes.append(nc)
	var belts := []
	for bt in lay.get("belts", []):
		var nbt: Dictionary = bt.duplicate()
		nbt.a = _xf2(bt.a)
		nbt.b = _xf2(bt.b)
		belts.append(nbt)
	var swings := []
	for sw in lay.get("swings", []):
		var nsw: Dictionary = sw.duplicate()
		nsw.a = _xf2(sw.a)
		nsw.b = _xf2(sw.b)
		swings.append(nsw)
	var shrooms := []
	for mu in lay.get("mushrooms", []):
		var nmu: Dictionary = mu.duplicate()
		nmu.c = _xf2(mu.c)
		shrooms.append(nmu)
	var lanterns := []
	for ln in lay.get("lanterns", []):
		var nln: Dictionary = ln.duplicate()
		nln.stops = []
		for st in ln.stops:
			var q := _xf2(Vector2(st.at.x, st.at.z))
			nln.stops.append({"at": Vector3(q.x, st.at.y, q.y), "wait": st.wait})
		lanterns.append(nln)
	var floors := []
	for fl in lay.get("floors", []):
		var nfl: Dictionary = fl.duplicate()
		nfl.c = _xf2(fl.c)
		floors.append(nfl)
	var ice := []
	for ic in lay.get("ice", []):
		var sz: Vector2 = ic.s if turn % 2 == 0 else Vector2(ic.s.y, ic.s.x)
		ice.append(Rect2(_xf2(ic.c) - sz * 0.5, sz))
	_lay.merge({"blocks": blocks, "ramps": ramps, "lifts": lifts_t, "ziplines": zips, "pads": pads_t,
		"safe_spots": safe, "jump_links": lay.jump_links, "top_links": lay.top_links, "ice": ice,
		"updrafts": drafts, "ferries": lay.get("ferries", []), "cranes": cranes, "belts": belts,
		"swings": swings, "mushrooms": shrooms, "lanterns": lanterns, "floors": floors})
	_lay.props = lay.get("props", [])
	if lay.has("sky_ring"):
		_lay.sky_ring = lay.sky_ring
	if mix_seed != 0:
		_add_mix(rng)


## 위에서 볼 때 가운데를 축으로 90도씩 돌린다 ((x, z) → (-z, x))
static func _rot2(v: Vector2, turn: int) -> Vector2:
	for i in turn:
		v = Vector2(-v.y, v.x)
	return v


static func _rot3(v: Vector3, turn: int) -> Vector3:
	var f := _rot2(Vector2(v.x, v.z), turn)
	return Vector3(f.x, v.y, f.y)


## 판 바꾸기 번호로 이번 판에 좌우를 뒤집을지 (점검에서도 같은 답이 나오게 따로 둔다)
static func mix_mirror(seed_v: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	return rng.randf() < 0.5


## 기준 표의 자리 (x, z) → 이 경기장의 자리 (뒤집기 → 돌리기)
func _xf2(v: Vector2) -> Vector2:
	if mirrored:
		v.x = -v.x
	return _rot2(v, _lay.turn)


## 하늘 경기장 기준 자리 → 이 경기장의 같은 자리 (시작 자리, 허수아비 자리 등)
func place(v: Vector3) -> Vector3:
	var f := _xf2(Vector2(v.x, v.z))
	return Vector3(f.x, v.y, f.y)


## 하늘 경기장 기준 바라보는 방향(rotation.y) → 이 경기장
func yaw(a: float) -> float:
	return (-a if mirrored else a) - int(_lay.turn) * PI * 0.5


# ---------------- 판 바꾸기: 매 판 새로 세우는 기둥과 엄폐물 ----------------

## 세울 수 있는 것: 모양(style), 크기, 높이, 뽑힐 비율(w), 한 판에 최대 몇 쌍(max)
##   낮은 담·화분은 숨거나 뛰어넘고, 바위는 한 번 뛰어 오르고, 큰 기둥은 타고 올라 내려다보고,
##   돌기둥은 부서진다 (위에 선 사람이 떨어진다).
const MIX_KINDS := [
	{"style": "plinth", "s": Vector2(3.0, 1.0), "h": 1.1, "w": 3.0, "turnable": true},
	{"style": "planter", "s": Vector2(1.6, 1.6), "h": 1.1, "w": 1.5},
	{"style": "step", "s": Vector2(2.2, 2.2), "h": 2.2, "w": 2.0},
	{"style": "pillar", "s": Vector2(2.0, 2.0), "h": 4.4, "w": 2.0, "max": 2, "pickup": "새 기둥 위"},
	{"style": "obelisk", "s": Vector2(1.6, 1.6), "h": 4.6, "w": 1.0, "max": 1, "pickup": "돌기둥 위"},
]
const MIX_GAP := 2.2        # 다른 것과 이만큼은 떨어뜨린다 (사람과 AI 가 지나갈 길)
const MIX_REACH := 21.0     # 가운데에서 이 거리 안에만 (맨 바깥 고리는 먼저 무너지니 빼고)
const MIX_PAIRS := Vector2i(2, 4)

var slots := 0                 # 메운 좁은 틈 수 (점검용)
var ride_map: RideMap = null   # AI 가 장치를 타는 데 쓰는 표
var motion: SkyMotion = null   # 움직이는 장치 (없는 배치는 null)
var harbor: HarborMotion = null # 항구 기중기·짐 컨베이어 (B 미래 항구, 없는 배치는 null)
var forest: ForestMotion = null # 그네 통나무·튀어 오르는 버섯 (C 노을 숲, 없는 배치는 null)
var rail: RailMotion = null     # 옆 선로 화물차·터널·낮은 신호판 (E 달리는 열차, 없는 배치는 null)
var clock: ClockMotion = null   # 시곗바늘 다리·톱니 승강기·종 계단·큰 추 (F 거대 시계탑, 없는 배치는 null)
var spire: SpireMotion = null   # 층층 발코니·나선 돌판·폭풍 (승천의 탑, 없는 배치는 null)
var temple: TempleMotion = null # 하늘 등불 발판 (D 설산 사원, 없는 배치는 null)
var mix_seed := 0               # 0 이면 바꾸지 않는다 (튜토리얼, 점검). Game 이 add_child 전에 정한다
var mirrored := false           # 이번 판 좌우를 뒤집었나
var mix_ids: Array[String] = [] # 이번 판에 새로 세운 것 (점검용)


## 빈 바닥에 점대칭으로 한 쌍씩 세운다 (어느 쪽에서 시작해도 공평하게)
func _add_mix(rng: RandomNumberGenerator) -> void:
	var want := rng.randi_range(MIX_PAIRS.x, MIX_PAIRS.y)
	var used := {}
	var total_w := 0.0
	var kinds: Array = LAYOUTS[layout].get("mix_kinds", MIX_KINDS)
	for k in kinds:
		total_w += float(k.w)
	var pairs := 0
	for attempt in 400:
		if pairs >= want:
			break
		var pick := rng.randf() * total_w
		var kind: Dictionary = kinds[0]
		for k in kinds:
			pick -= float(k.w)
			if pick <= 0.0:
				kind = k
				break
		if int(used.get(kind.style, 0)) >= int(kind.get("max", 99)):
			continue
		var sz: Vector2 = kind.s
		if kind.get("turnable", false) and rng.randf() < 0.5:
			sz = Vector2(sz.y, sz.x)
		var reach := 12.0 if not _lay.floors.is_empty() else MIX_REACH   # 열차 맵은 가운데 칸에만
		var c := Vector2(rng.randf_range(-reach, reach), rng.randf_range(-reach, reach)).snapped(Vector2(0.5, 0.5))
		if absf(c.x) + sz.x * 0.5 > MIX_REACH or absf(c.y) + sz.y * 0.5 > MIX_REACH:
			continue
		# 짝이 될 자리(-c)와도 길이 남아야 한다
		if Rect2(c - sz * 0.5, sz).grow(float(LAYOUTS[layout].get("mix_gap", MIX_GAP))).intersects(Rect2(-c - sz * 0.5, sz)):
			continue
		if not (_mix_free(c, sz) and _mix_free(-c, sz)):
			continue
		for side in 2:
			var b := {"id": "mix_%d_%d" % [pairs, side], "c": c if side == 0 else -c, "s": sz, "base": 0.0,
				"h": kind.h, "style": kind.style, "mix": true}
			if kind.has("pickup"):
				b.pickup = kind.pickup
			_lay.blocks.append(b)
			mix_ids.append(b.id)
		used[kind.style] = int(used.get(kind.style, 0)) + 1
		pairs += 1


## c 에 sz 크기를 세워도 길·발판·짚라인·시작 자리를 막지 않나
func _mix_free(c: Vector2, sz: Vector2) -> bool:
	var gap := float(LAYOUTS[layout].get("mix_gap", MIX_GAP))
	var r := Rect2(c - sz * 0.5, sz).grow(gap)
	if not _lay.floors.is_empty():
		# 떨어진 칸 맵: 한 칸 안에 넉넉히 들어가고, 낮은 신호판이 지나가는 가운데 길은 비운다
		var inside := false
		for fl in _lay.floors:
			if fl.kind == "car" and Rect2(fl.c - fl.s * 0.5, fl.s).encloses(Rect2(c - sz * 0.5, sz).grow(0.5)):
				inside = true
		if not inside or absf(c.x) - sz.x * 0.5 < RailMotion.LANE_HALF:
			return false
	for q in ClockLayout.keep_clear(self):
		if r.grow(-1.0).intersects(q):
			return false
	for b in _lay.blocks:
		if r.intersects(Rect2(b.c - b.s * 0.5, b.s)):
			return false
	# 계단·경사로와 그 아래 들어가는 곳
	for rp in _lay.ramps:
		var a := Vector2(rp.from.x, rp.from.z)
		var e := Vector2(rp.to.x, rp.to.z)
		var into := a - (e - a).normalized() * 2.5
		if r.intersects(Rect2(a, Vector2.ZERO).expand(e).expand(into).grow(float(rp.w) * 0.5)):
			return false
	for l in _lay.lifts:
		if r.grow(1.6).has_point(l.c):
			return false
	for ic in _lay.get("ice", []):
		if r.intersects(ic):
			return false
	for u in _lay.get("updrafts", []):
		if r.grow(Updraft.RADIUS + 0.6).has_point(u.c):
			return false
	# 짐 컨베이어 위와 그 둘레
	for bt in _lay.get("belts", []):
		if r.intersects(Rect2(bt.a, Vector2.ZERO).expand(bt.b).grow(HarborMotion.BELT_W * 0.5 + 0.6)):
			return false
	# 그네가 흔들리는 자리 (발판 크기만큼 넓게)와 튀어 오르는 버섯
	for sw in _lay.get("swings", []):
		if r.intersects(Rect2(sw.a, Vector2.ZERO).expand(sw.b).grow(ForestSwing.SIZE.x * 0.5 + 0.8)):
			return false
	for mu in _lay.get("mushrooms", []):
		if r.grow(BounceMushroom.CAP_R + 1.0).has_point(mu.c):
			return false
	# 등불 발판이 지나가는 길 (멈추는 자리 사이)
	for ln in _lay.get("lanterns", []):
		for i in ln.stops.size():
			var a: Vector3 = ln.stops[i].at
			var e: Vector3 = ln.stops[(i + 1) % ln.stops.size()].at
			for k in 9:
				var q := a.lerp(e, k / 8.0)
				if r.grow(LanternFerry.RADIUS + 0.6).has_point(Vector2(q.x, q.z)):
					return false
	# 바람 발판과 날아가는 길 (낮게 나는 처음과 끝)
	for pd in _lay.pads:
		var a: Vector2 = pd.c
		var e := Vector2(pd.to.x, pd.to.z)
		if r.grow(1.5).has_point(a) or r.grow(1.0).has_point(e):
			return false
		for k in 11:
			if r.has_point(a.lerp(e, k / 10.0)):
				return false
	# 짚라인 밑 (매달린 다리가 걸린다)
	for z in _lay.ziplines:
		for k in 13:
			var q: Vector3 = (z.a as Vector3).lerp(z.b, k / 12.0)
			if _lay.floors.is_empty() and r.grow(0.3).has_point(Vector2(q.x, q.z)):   # 열차 맵 짐은 낮아서 줄 밑에 있어도 된다
				return false
	# 시작 자리, 연습 허수아비 자리, 다시 서는 자리
	var spots := [Vector3(0, 0, 6), Vector3(0, 0, -6), Vector3(0, 0, 7.5), Vector3(-3.2, 0, -2.2), Vector3(0, 0, -1), Vector3(3.2, 0, -2.2)]
	for sp in spots:
		var q := place(sp)
		if r.grow(0.8).has_point(Vector2(q.x, q.z)):
			return false
	for sp in _lay.safe_spots:
		if r.has_point(Vector2(sp.x, sp.z)):
			return false
	return true


## 지금 경기장 이름 (메뉴, 점검용)
static func theme_name(t: String) -> String:
	return str(THEMES.get(t, THEMES.sky).name)


## 배치 이름 (점검용)
static func layout_name(l: String) -> String:
	return str(LAYOUTS.get(l, LAYOUTS.a).name)


## 맵 이름 (메뉴)
static func map_name(m: String) -> String:
	return str(MAPS.get(m, MAPS.a).name)


func _make_materials() -> void:
	_mats.stone = LowPoly.mat(_pal.stone, 0.9)
	_mats.stone2 = LowPoly.mat(_pal.stone2, 0.9)
	_mats.teal = LowPoly.mat(_pal.teal, 0.75)
	_mats.coral = LowPoly.mat(_pal.coral, 0.8)
	_mats.navy = LowPoly.mat(_pal.navy, 0.7)
	_mats.gold = LowPoly.mat(_pal.gold, 0.55, 0.3)   # 너무 매끈하면 작은 금장식이 화면을 돌릴 때 번쩍거린다
	_mats.sand = LowPoly.mat(_pal.sand, 0.9)
	_mats.rock = LowPoly.mat(_pal.rock, 0.95)
	_mats.rock2 = LowPoly.mat(_pal.rock.darkened(0.15), 0.95)
	_mats.window = LowPoly.mat(_pal.window, 0.25, 0.2)
	_mats.leaf = LowPoly.mat(_pal.leaf, 0.9)
	_mats.snow = LowPoly.mat(Color(0.95, 0.97, 1.0), 0.7)   # 설산 사원: 쌓인 눈
	var glow := StandardMaterial3D.new()   # 안에서 빛나는 등불 (노을 정원)
	glow.albedo_color = Color(1.0, 0.80, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.64, 0.34)
	glow.emission_energy_multiplier = 1.4
	_mats.glow = glow
	# 하늘 결투 신전: 녹청(오래된 청동) + 돌등의 옥빛
	_mats.verdigris = LowPoly.mat(Color(0.40, 0.60, 0.52), 0.7, 0.25)
	var jade := StandardMaterial3D.new()
	jade.albedo_color = Color(0.62, 1.0, 0.72)
	jade.emission_enabled = true
	jade.emission = Color(0.42, 0.95, 0.58)
	jade.emission_energy_multiplier = 1.6
	_mats.jade_glow = jade
	var vc := StandardMaterial3D.new()
	vc.vertex_color_use_as_albedo = true
	vc.vertex_color_is_srgb = true
	vc.roughness = 0.88
	vc.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats.vcolor = RenderStyle.finish(vc)
	# 바닥 타일: 옅은 대리석 결 (판 이음매가 타일 줄눈과 맞게 4m)
	_mats.floor = RenderStyle.surface((_mats.vcolor as StandardMaterial3D).duplicate(), "marble", 4.0)
	# 구조물 모양(ArenaDeco)이 쓰는 재질. 배치마다 모양이 다르다 (a 고대 유적, b 미래, c 수정 숲)
	_mats.deco = "a" if layout in ["p", "boss", "spire"] else layout   # 연습장·보스전 맵은 돌 유적 모양에 자기 색
	_mats.theme = theme
	var garden := theme == "garden"
	_mats.carve = LowPoly.mat(_pal.stone2.darkened(0.18), 0.95)
	# 청회색 돌: 하늘 신전의 어두운 바탕 (지붕판, 받침 맨 아래, 문장판). 다른 맵은 stone2 와 같게
	_mats.slate = LowPoly.mat(Color(0.42, 0.40, 0.37), 0.9) if theme == "sky" else _mats.stone2
	_mats.brass = LowPoly.mat(Color(0.80, 0.62, 0.32), 0.5, 0.45)
	if theme == "sky":
		_mats.brass = LowPoly.mat(Color(0.70, 0.55, 0.34), 0.58, 0.5)   # 바랜 청동 (번쩍이는 금색 대신)
	_mats.lacquer = LowPoly.mat(Color(0.70, 0.20, 0.16), 0.55)
	_mats.wood = LowPoly.mat(Color(0.58, 0.40, 0.25), 0.85)
	_mats.wood2 = LowPoly.mat(Color(0.50, 0.34, 0.21), 0.85)
	_mats.wood_dark = LowPoly.mat(Color(0.28, 0.18, 0.12), 0.85)
	_mats.white = LowPoly.mat(Color(0.90, 0.91, 0.93) if not garden else Color(0.95, 0.91, 0.88), 0.32)
	_mats.white2 = LowPoly.mat(Color(0.78, 0.80, 0.84) if not garden else Color(0.86, 0.80, 0.78), 0.4)
	_mats.metal = LowPoly.mat(Color(0.22, 0.24, 0.30) if not garden else Color(0.30, 0.22, 0.30), 0.45, 0.4)
	_mats.glass = LowPoly.mat(Color(0.10, 0.14, 0.20), 0.15, 0.3)
	_mats.glass_light = LowPoly.mat(Color(0.55, 0.78, 0.86), 0.08, 0.35)   # 미래 항구 유리벽 (밝은 옥빛 유리)
	_mats.rubber = LowPoly.mat(Color(0.12, 0.13, 0.16), 0.8)              # 미래 항구 귀 고무·문
	var tech_col := Color(0.30, 0.92, 1.0) if not garden else Color(1.0, 0.62, 0.48)
	var tg := StandardMaterial3D.new()
	tg.albedo_color = tech_col
	tg.emission_enabled = true
	tg.emission = tech_col
	tg.emission_energy_multiplier = 1.8
	_mats.tech_glow = tg
	var wg := StandardMaterial3D.new()
	wg.albedo_color = Color(1.0, 0.45, 0.25)
	wg.emission_enabled = true
	wg.emission = Color(1.0, 0.4, 0.2)
	wg.emission_energy_multiplier = 1.4
	_mats.warn_glow = wg
	var cry_col := Color(0.55, 0.85, 1.0) if not garden else Color(1.0, 0.62, 0.86)
	var cry := LowPoly.mat(cry_col, 0.12, 0.15)
	cry.emission_enabled = true
	cry.emission = cry_col.darkened(0.2)
	cry.emission_energy_multiplier = 0.9
	_mats.crystal = cry
	_mats.moss = LowPoly.mat(Color(0.40, 0.49, 0.30) if theme == "sky" else (Color(0.36, 0.55, 0.26) if not garden else Color(0.46, 0.55, 0.30)), 0.95)
	_mats.leaf_dark = LowPoly.mat(Color(0.20, 0.38, 0.18), 0.95)
	_mats.bark = LowPoly.mat(Color(0.36, 0.26, 0.19), 0.95)
	_mats.bamboo = LowPoly.mat(Color(0.60, 0.68, 0.34), 0.7)
	_mats.paper = LowPoly.mat(Color(0.96, 0.92, 0.82), 0.9)
	_mats.rope = LowPoly.mat(Color(0.62, 0.50, 0.34), 0.95)
	# 노을 숲 조각 (scripts/arena/forest_kit.gd): 잎 덩어리, 튀어 오르는 버섯
	_mats.canopy = LowPoly.mat(Color(0.36, 0.48, 0.22), 0.95)
	_mats.mush_cap = LowPoly.mat(Color(0.90, 0.42, 0.28), 0.7)
	_mats.mush_stem = LowPoly.mat(Color(0.94, 0.89, 0.78), 0.85)
	_mats.roof_tile = LowPoly.mat(Color(0.25, 0.28, 0.35), 0.55, 0.15)   # 설산 사원 기와 (scripts/arena/temple_kit.gd)
	_mats.petal = LowPoly.mat(Color(0.98, 0.70, 0.80) if garden else Color(0.96, 0.62, 0.72), 0.8)
	# 기둥·벽·바위에 표면 무늬 (돌 블록, 바위 결, 대리석, 나무 판, 금속 판)
	for k in ["stone", "stone2"]:
		RenderStyle.surface(_mats[k], "stone")
	RenderStyle.surface(_mats.carve, "stone", 1.6)
	if theme == "sky":
		RenderStyle.surface(_mats.slate, "stone", 0.7)
		# 청동: 리벳 박은 판 + 녹청 (Aicron 재질 시안 참고). 용은 매끈한 청동 그대로
		_mats.brass_plain = (_mats.brass as StandardMaterial3D).duplicate()
		RenderStyle.surface(_mats.brass, "bronze")
		RenderStyle.surface(_mats.verdigris, "bronze", 1.2)
	for k in ["rock", "rock2"]:
		RenderStyle.surface(_mats[k], "rock")
	for k in ["white", "white2"]:
		RenderStyle.surface(_mats[k], "marble")
	for k in ["wood", "wood2", "wood_dark"]:
		RenderStyle.surface(_mats[k], "wood")
	if garden:
		# 노을 숲: 나무껍질·이끼에도 거친 결 (블렌더 조각 고목·통나무·뿌리 벽)
		_mats.bark = LowPoly.mat(Color(0.42, 0.31, 0.22), 0.95)
		RenderStyle.surface(_mats.bark, "rock", 1.2)
		RenderStyle.surface(_mats.moss, "rock", 1.6)
	RenderStyle.surface(_mats.metal, "metal")
	if theme == "rail":
		RailMotion.setup_mats(_mats)
	elif theme == "clock":
		ClockLayout.setup_mats(_mats)
	elif theme == "altar":
		ColossusLayout.setup_mats(_mats)
	elif theme == "spire":
		SpireLayout.setup_mats(_mats)
	var warn := StandardMaterial3D.new()
	warn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warn.albedo_color = Color(1.0, 0.25, 0.15, 0.0)
	_mats.warn = warn


# ---------------- 고리 ----------------

## 위치가 속한 바닥 고리 (0 가운데 ~ 3 맨 바깥)
static func ring_of(p: Vector3) -> int:
	var d := maxf(absf(p.x), absf(p.z))
	for i in RINGS.size():
		if d <= RINGS[i] + 0.01:
			return i
	return RINGS.size() - 1


## ring_of 와 같지만 이 경기장 크기(rings)로 센다 (연습장은 더 넓다)
func ring_at(p: Vector3) -> int:
	if not _lay.floors.is_empty():
		# 떨어진 칸 맵: 가장 가까운 칸의 고리
		var best := 0
		var best_d := INF
		for fl in _lay.floors:
			var q: Vector2 = (Vector2(p.x, p.z) - fl.c).abs() - fl.s * 0.5
			var fd := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()
			if fd < best_d - 0.001:
				best_d = fd
				best = fl.ring
		return best
	var d := maxf(absf(p.x), absf(p.z))
	for i in rings.size():
		if d <= rings[i] + 0.01:
			return i
	return rings.size() - 1


## 높은 구조물 둘 사이가 몸 하나(0.76m)보다 좁게 벌어져 있으면 보이지 않는 벽으로 메운다.
## 위에서 떨어진 몸이 틈에 박혀 못 나오던 것을 막는다 (C 노을 숲의 돌계단과 바위 사이 0.4m)
func _fill_slots() -> void:
	var tall: Array = _lay.blocks.filter(func(b): return float(b.base) == 0.0 and float(b.h) > 1.2 \
			and not b.get("float", false) and not b.style in ["runwall", "gear"] and not breakables.has(b.id))
	for i in tall.size():
		for j in range(i + 1, tall.size()):
			var a: Dictionary = tall[i]
			var b: Dictionary = tall[j]
			if block_ring(a) != block_ring(b):
				continue
			var ra := Rect2(a.c - a.s * 0.5, a.s)
			var rb := Rect2(b.c - b.s * 0.5, b.s)
			for ax in 2:
				var gap: float = maxf(ra.position[ax], rb.position[ax]) - minf(ra.end[ax], rb.end[ax])
				var lo: float = maxf(ra.position[1 - ax], rb.position[1 - ax])
				var hi: float = minf(ra.end[1 - ax], rb.end[1 - ax])
				if gap < 0.03 or gap > 0.8 or hi - lo < 0.3:
					continue
				var h := minf(a.h, b.h) - 0.02
				var c := Vector2.ZERO
				c[ax] = minf(ra.end[ax], rb.end[ax]) + gap * 0.5
				c[1 - ax] = (lo + hi) * 0.5
				var size := Vector2.ZERO
				size[ax] = gap
				size[1 - ax] = hi - lo
				_cur = ring_node(block_ring(a), c.y)
				_static_box(Vector3(c.x, h * 0.5, c.y), Vector3(size.x, h, size.y))
				slots += 1


## 고리 r 에 속한 것을 붙일 노드 (열차 맵은 z 가 북쪽이냐 남쪽이냐에 따라 나뉜다)
func ring_node(r: int, z: float) -> Node3D:
	return _halves[r][0 if z < 0.0 else 1] if _halves.has(r) else _rings[r]


## 점 p (x, z) 밑에 바닥이 있나 (떨어진 칸 맵만 따진다. 다른 맵은 가장자리 안이면 바닥)
func on_floor_rect(p: Vector2) -> bool:
	if _lay.floors.is_empty():
		return maxf(absf(p.x), absf(p.y)) <= edge_half
	for fl in _lay.floors:
		if fl.kind != "lane" and Rect2(fl.c - fl.s * 0.5, fl.s).grow(0.01).has_point(p):
			return true
	return false


## a 에서 b 로 곧장 걸어가는 길에 바닥이 끊긴 곳이 없나 (AI 가 칸 사이 틈으로 걸어 들어가지 않게)
func walk_clear(a: Vector3, b: Vector3) -> bool:
	if _lay.floors.is_empty():
		return true
	var n := maxi(2, int(a.distance_to(b) / 0.6))
	for k in n + 1:
		var q := a.lerp(b, float(k) / n)
		if not on_floor_rect(Vector2(q.x, q.z)) and not (rail and rail.on_side(Vector2(q.x, q.z))):
			return false
	return true


func block_ring(b: Dictionary) -> int:
	if b.has("on"):
		return block_ring(_blocks[b.on])
	return ring_at(Vector3(b.c.x, 0, b.c.y))


## 고리가 곧 무너진다: 붉게 깜빡이고, AI 는 그쪽으로 가지 않는다
func warn_ring(r: int) -> void:
	alive_ring = mini(alive_ring, r - 1)
	for i in _node_pos.size():
		if _node_ring[i] >= r:
			_astar_climb.set_point_disabled(i, true)
			_astar_walk.set_point_disabled(i, true)
	if _ring_warn.has(r):
		var m: MeshInstance3D = _ring_warn[r]
		m.visible = true
		var mat: StandardMaterial3D = m.material_override
		var tw := create_tween().set_loops(5)
		tw.tween_property(mat, "albedo_color:a", 0.55, 0.5)
		tw.tween_property(mat, "albedo_color:a", 0.15, 0.5)
	# 바닥이 흔들린다
	var ring := _rings[r]
	var shake := create_tween().set_loops(25)
	shake.tween_property(ring, "position", Vector3(randf_range(-0.03, 0.03), -0.02, randf_range(-0.03, 0.03)), 0.1)
	shake.tween_property(ring, "position", Vector3.ZERO, 0.1)


## 고리가 무너진다: 충돌이 사라지고 아래로 떨어진다
func collapse_ring(r: int) -> void:
	for body in _ring_bodies[r]:
		if is_instance_valid(body):
			(body as CollisionObject3D).collision_layer = 0
	for bp in breakables.values():
		if is_instance_valid(bp) and _rings[r].is_ancestor_of(bp):
			(bp as BreakablePillar).collision_layer = 0
	for z in ziplines:
		if z.alive and (ring_at(z.a) >= r or ring_at(z.b) >= r):
			z.remove()
	if rail:
		rail.on_collapse(r)
	if clock:
		clock.on_collapse(r)
	var ring := _rings[r]
	if _ring_warn.has(r):
		(_ring_warn[r] as MeshInstance3D).visible = false
	if _halves.has(r):
		return   # 열차 맵: 칸이 앞뒤로 떨어져 나가는 모습은 RailMotion 이 보여 준다
	# 부서진 조각이 튄다
	for k in 10:
		var a := TAU * k / 10.0
		var d: float = (rings[r] + rings[r - 1]) * 0.5
		var p: Vector3 = Vector3(cos(a), 0, sin(a)) * d
		p.x = clampf(p.x, -rings[r], rings[r])
		p.z = clampf(p.z, -rings[r], rings[r])
		Fx.impact(self, p + Vector3.UP * 0.2, Vector3.UP, _pal.floor_a, 12)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "position:y", -60.0, 3.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(ring, "rotation:x", deg_to_rad(randf_range(-4, 4)), 3.2).set_ease(Tween.EASE_IN)
	tw.tween_property(ring, "rotation:z", deg_to_rad(randf_range(-4, 4)), 3.2).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ring.hide)


func _ring_strips(r: int) -> Array:
	## 고리 하나를 덮는 사각형들 [가운데(x,z), 크기(x,z)]
	var d1: float = rings[r]
	if r == 0:
		return [[Vector2.ZERO, Vector2(d1 * 2.0, d1 * 2.0)]]
	var d0: float = rings[r - 1]
	var w := d1 - d0
	var m := (d0 + d1) * 0.5
	return [
		[Vector2(0, -m), Vector2(d1 * 2.0, w)],
		[Vector2(0, m), Vector2(d1 * 2.0, w)],
		[Vector2(-m, 0), Vector2(w, d0 * 2.0)],
		[Vector2(m, 0), Vector2(w, d0 * 2.0)],
	]


# ---------------- 바닥 ----------------

## 고리마다 바닥을 한 덩어리(그리기 한 번)로 만든다: 큰 타일과 줄눈.
## 고리 경계에는 산호색 띠를 둘러 '여기부터 무너진다'를 보여준다.
func _build_floor() -> void:
	if not _lay.floors.is_empty():
		RailLayout.build_floor(self)
		return
	if theme == "spire":
		SpireLayout.build_floor(self)
		return
	var tile := 2.0
	var n := int(edge_half * 2.0 / tile)
	var sts := []
	for r in rings.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		sts.append(st)
	var temple := RuinKit.ok(_mats) and theme == "sky"
	if temple:
		TempleFloor.build(self, sts)   # 하늘 결투 신전: 칠 대신 진짜 돌 바닥 + 풀 (scripts/arena/temple_floor.gd)
		n = 0
	if theme == "clock":
		ClockLayout.paint_floor(self, sts)
		n = 0
	elif theme == "altar":
		ColossusLayout.paint_floor(self, sts)
		n = 0
	for ix in n:
		for iz in n:
			var x0 := -edge_half + ix * tile
			var z0 := -edge_half + iz * tile
			var r := ring_at(Vector3(x0 + tile * 0.5, 0, z0 + tile * 0.5))
			var st: SurfaceTool = sts[r]
			var h := (ix * 7 + iz * 13) % 5
			var c: Color = _pal.floor_a if (ix + iz) % 2 == 0 else _pal.floor_b
			c = c.darkened(h * 0.008 + r * 0.012)
			if theme == "snow":
				# 바깥으로 갈수록 눈이 덮인 타일이 많다 (가운데 결투 원은 쓸어 놓아 깨끗하다)
				var drift := (ix * 37 + iz * 61 + ix * iz * 3) % 11
				if drift < r * 2 + 1 or (r == 0 and drift == 0):
					c = c.lerp(Color(0.93, 0.95, 0.99), 0.75 if drift % 2 == 0 else 0.55)
			elif theme == "train":
				# 협곡 훈련장: 구역마다 바닥 빛깔이 조금 다르다 (북서 옥빛, 북동 금빛, 남서 주황, 남동 남색)
				var cx := x0 + tile * 0.5
				var cz := z0 + tile * 0.5
				if absf(cx) > 6.0 and absf(cz) > 6.0:
					var tint: Color = _pal.teal if cx < 0 and cz < 0 else (_pal.gold if cx > 0 and cz < 0 else (_pal.coral if cx < 0 else _pal.navy))
					c = c.lerp(tint, 0.13 if (ix + iz) % 2 == 0 else 0.10)
				elif (ix * 3 + iz * 5) % 7 == 0:
					c = c.lerp(_pal.sand, 0.5)
			elif theme == "city":
				# 미래 항구: 하얀 판 사이사이 푸른 회색 판 (착륙장 바닥 무늬)
				if (ix * 5 + iz * 3) % 9 == 0 or (ix % 6 == 0 and iz % 6 == 0):
					c = c.lerp(_pal.stone2, 0.55)
			# 줄눈과 타일은 같은 높이에 겹치지 않게 나란히 깐다 (겹쳐 깔면 멀리서 깜빡인다)
			var g := 0.05
			_quad(st, Vector3(x0 + g, 0, z0 + g), Vector3(x0 + tile - g, 0, z0 + tile - g), c)
			_quad(st, Vector3(x0, 0, z0), Vector3(x0 + tile, 0, z0 + g), _pal.grout)
			_quad(st, Vector3(x0, 0, z0 + tile - g), Vector3(x0 + tile, 0, z0 + tile), _pal.grout)
			_quad(st, Vector3(x0, 0, z0 + g), Vector3(x0 + g, 0, z0 + tile - g), _pal.grout)
			_quad(st, Vector3(x0 + tile - g, 0, z0 + g), Vector3(x0 + tile, 0, z0 + tile - g), _pal.grout)
	# 고리 경계 띠 (바깥 고리에 속해서 같이 무너진다)
	for r in range(1, rings.size() if not temple else 1):
		var d: float = rings[r - 1]
		var st: SurfaceTool = sts[r]
		var w := 0.28
		_quad(st, Vector3(-d - w, 0.012, -d - w), Vector3(d + w, 0.012, -d), _pal.coral)
		_quad(st, Vector3(-d - w, 0.012, d), Vector3(d + w, 0.012, d + w), _pal.coral)
		_quad(st, Vector3(-d - w, 0.012, -d), Vector3(-d, 0.012, d), _pal.coral)
		_quad(st, Vector3(d, 0.012, -d), Vector3(d + w, 0.012, d), _pal.coral)
	# 맨 바깥 가장자리: 금색 테두리 (벽이 없다는 표시)
	var o: float = edge_half
	var edge: SurfaceTool = sts[rings.size() - 1]
	if temple:
		o = 0.0   # 신전은 돌 띠가 대신한다 (아래 칠은 크기 0)
	var edge_c: Color = _pal.teal.lightened(0.25) if theme == "city" else _pal.gold   # 항구: 노란 대신 옥빛 (색 하나를 주인공으로)
	_quad(edge, Vector3(-o, 0.012, -o), Vector3(o, 0.012, -o + 0.35), edge_c)
	_quad(edge, Vector3(-o, 0.012, o - 0.35), Vector3(o, 0.012, o), edge_c)
	_quad(edge, Vector3(-o, 0.012, -o), Vector3(-o + 0.35, 0.012, o), edge_c)
	_quad(edge, Vector3(o - 0.35, 0.012, -o), Vector3(o, 0.012, o), edge_c)
	# 가운데 결투 원
	var core: SurfaceTool = sts[0]
	if not temple and theme != "altar":
		_paint_core(core)

	for r in rings.size():
		var mi := MeshInstance3D.new()
		mi.mesh = (sts[r] as SurfaceTool).commit()
		mi.material_override = _mats.floor
		# 바닥은 맨 위 땅이라 그림자를 드리워도 보이는 곳이 없다: 그림자 그리기에서 빼서 가볍게 (렉 줄이기)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rings[r].add_child(mi)
		_floor_under(r)
	_floor_tail()


func _paint_core(core: SurfaceTool) -> void:
	if theme == "city":
		_paint_core_harbor(core)
		return
	if theme == "clock":
		return   # 바닥 전체가 시계판 (ClockLayout.paint_floor)
	if ForestKit.ok(_mats):
		_paint_core_forest(core)
		return
	if TempleKit.ok(_mats):
		_paint_core_temple(core)
		return
	_ring_mesh(core, 0.0, 8.0, 0.012, _pal.floor_a, 48)
	_ring_mesh(core, 7.4, 8.0, 0.024, _pal.coral, 48)
	_ring_mesh(core, 6.9, 7.05, 0.024, _pal.navy, 48)
	_ring_mesh(core, 2.4, 2.7, 0.024, _pal.gold, 32)
	for k in 8:
		var a := TAU * k / 8.0 + PI / 8.0
		var dd := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dd.z, 0, dd.x) * 0.09
		var p1 := dd * 2.9
		var p2 := dd * 6.7
		var up := Vector3.UP * 0.024
		_tri(core, p1 - side + up, p2 - side + up, p2 + side + up, _pal.teal)
		_tri(core, p1 - side + up, p2 + side + up, p1 + side + up, _pal.teal)
	_ring_mesh(core, 0.0, 1.2, 0.024, _pal.navy, 8)
	_ring_mesh(core, 0.0, 0.5, 0.036, _pal.gold, 8)


## 미래 항구 결투 원: 겹겹이 놓인 육각 (착륙장 표시, Aicron 시안 참고). 주황 둘레, 옥빛 육각 셋, 짙은 가운데
func _paint_core_harbor(core: SurfaceTool) -> void:
	var y1 := Vector3.UP * 0.024
	var glow: Color = _pal.teal.lightened(0.25)
	_ring_mesh(core, 0.0, 8.0, 0.012, _pal.floor_a, 48)
	_ring_mesh(core, 7.4, 8.0, 0.024, _pal.coral, 48)
	_ring_mesh(core, 6.15, 6.45, 0.024, glow, 6)
	_ring_mesh(core, 4.9, 5.0, 0.024, _pal.navy, 6)
	_ring_mesh(core, 2.9, 3.2, 0.024, glow, 6)
	# 바깥 육각의 꼭짓점에서 안쪽 육각으로 이어지는 옥빛 줄 여섯
	for k in 6:
		var a := TAU * k / 6.0
		var dd := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dd.z, 0, dd.x) * 0.07
		var p1 := dd * 3.2
		var p2 := dd * 6.15
		_tri(core, p1 - side + y1, p2 - side + y1, p2 + side + y1, glow)
		_tri(core, p1 - side + y1, p2 + side + y1, p1 + side + y1, glow)
	_ring_mesh(core, 0.0, 1.7, 0.024, _pal.navy, 6)
	_ring_mesh(core, 1.25, 1.4, 0.036, glow, 6)
	_ring_mesh(core, 0.0, 0.55, 0.036, _pal.coral, 6)


## 설산 사원 결투 원: 짙은 청회색 돌판 위 팔각 문양 (Aicron 시안 참고). 바깥 붉은 테, 놋쇠 팔각 둘, 가운데 팔각 돌
func _paint_core_temple(core: SurfaceTool) -> void:
	var y1 := Vector3.UP * 0.024
	var slate := Color(0.42, 0.45, 0.53)
	var dark := Color(0.30, 0.33, 0.41)
	var brass := Color(0.86, 0.68, 0.36)
	_ring_mesh(core, 0.0, 8.0, 0.012, _pal.floor_a, 48)
	_ring_mesh(core, 7.4, 8.0, 0.024, _pal.coral, 48)
	_ring_mesh(core, 0.0, 5.2, 0.018, slate, 8)
	_ring_mesh(core, 4.8, 5.2, 0.024, dark, 8)
	_ring_mesh(core, 4.5, 4.62, 0.024, brass, 8)
	# 팔각 안 돌판 이음 (가운데에서 꼭짓점으로)
	for k in 8:
		var a := TAU * k / 8.0
		var dd := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dd.z, 0, dd.x) * 0.05
		var p1 := dd * 2.35
		var p2 := dd * 4.5
		_tri(core, p1 - side + y1, p2 - side + y1, p2 + side + y1, dark)
		_tri(core, p1 - side + y1, p2 + side + y1, p1 + side + y1, dark)
	_ring_mesh(core, 2.2, 2.35, 0.036, brass, 8)
	_ring_mesh(core, 0.0, 2.2, 0.03, dark, 8)
	_ring_mesh(core, 0.0, 0.7, 0.04, slate.lightened(0.2), 8)


## 노을 숲 결투 원: 이끼 낀 돌 원판 위 옥빛 팔각 (Aicron 시안 참고). 바깥 이끼 테, 옥빛 팔각 둘, 짙은 돌 가운데
func _paint_core_forest(core: SurfaceTool) -> void:
	var y1 := Vector3.UP * 0.024
	var jade := Color(0.46, 0.92, 0.72)
	var moss: Color = (_mats.moss as StandardMaterial3D).albedo_color
	_ring_mesh(core, 0.0, 8.0, 0.012, _pal.floor_a, 48)
	_ring_mesh(core, 7.3, 8.0, 0.024, moss, 48)
	_ring_mesh(core, 6.9, 7.05, 0.024, _pal.coral, 48)
	_ring_mesh(core, 4.55, 4.95, 0.024, _pal.stone2, 8)
	_ring_mesh(core, 4.25, 4.45, 0.024, jade, 8)
	_ring_mesh(core, 0.0, 4.25, 0.018, _pal.floor_b, 8)
	# 팔각 꼭짓점에서 바깥 테로 뻗는 돌 이음 여덟 (걷는 길처럼)
	for k in 8:
		var a := TAU * k / 8.0
		var dd := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dd.z, 0, dd.x) * 0.08
		var p1 := dd * 4.95
		var p2 := dd * 6.9
		_tri(core, p1 - side + y1, p2 - side + y1, p2 + side + y1, _pal.grout)
		_tri(core, p1 - side + y1, p2 + side + y1, p1 + side + y1, _pal.grout)
	_ring_mesh(core, 1.6, 1.78, 0.036, jade, 8)
	_ring_mesh(core, 0.0, 0.6, 0.036, _pal.gold, 8)


## 고리 하나의 충돌, 바닥 밑 바위, 무너지기 전 경고 줄무늬
func _floor_under(r: int) -> void:
	if true:
		# 충돌과 바닥 밑 바위
		for s in _ring_strips(r):
			var c: Vector2 = s[0]
			var sz: Vector2 = s[1]
			var body := _static_box_in(_rings[r], Vector3(c.x, -0.5, c.y), Vector3(sz.x, 1.0, sz.y))
			_ring_bodies[r].append(body)
			var rock := LowPoly.part(_rings[r], LowPoly.box(Vector3(sz.x - 0.1, 2.4, sz.y - 0.1), ), _mats.white2 if theme == "city" else _mats.rock,
					Vector3(c.x, -1.33, c.y), Vector3.ZERO, 0.12, r * 10 + int(c.x + c.y))   # 울퉁불퉁(0.12)해도 바닥 위로 튀어나오지 않게
			rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if r > 0:
			# 무너지기 전 경고 줄무늬 (평소엔 숨김)
			var wst := SurfaceTool.new()
			wst.begin(Mesh.PRIMITIVE_TRIANGLES)
			wst.set_normal(Vector3.UP)
			for s in _ring_strips(r):
				var c: Vector2 = s[0]
				var sz: Vector2 = s[1]
				_quad(wst, Vector3(c.x - sz.x * 0.5, 0.05, c.y - sz.y * 0.5), Vector3(c.x + sz.x * 0.5, 0.05, c.y + sz.y * 0.5), Color.WHITE)
			var wm := MeshInstance3D.new()
			wm.mesh = wst.commit()
			wm.material_override = (_mats.warn as Material).duplicate()
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wm.visible = false
			_rings[r].add_child(wm)
			_ring_warn[r] = wm


## 가운데 밑 큰 바위, 가장자리 깃대
func _floor_tail() -> void:
	if theme == "clock":
		ClockLayout.floor_tail(self)
		return
	if theme == "altar":
		ColossusLayout.floor_tail(self)
		return
	# 가운데 밑의 큰 바위 기둥 (바깥이 다 무너진 뒤에 보인다)
	if theme == "city":
		# 미래 항구: 바위 대신 매끈한 하얀 받침 기둥과 빛나는 띠, 맨 밑 뜨게 하는 푸른 빛
		var pylon := LowPoly.part(_rings[0], LowPoly.cyl(14.5, 3.2, 20.0, 16, 2), _mats.white2, Vector3(0, -12.4, 0))
		pylon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 3:
			var ry := -4.0 - k * 5.0
			var rr := lerpf(14.5, 3.2, (-ry - 2.4) / 20.0) + 0.12
			LowPoly.part(_rings[0], LowPoly.cyl(rr, rr, 0.35, 24), _mats.tech_glow, Vector3(0, ry, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		LowPoly.part(_rings[0], LowPoly.cyl(2.6, 1.6, 0.8, 16), _mats.tech_glow, Vector3(0, -22.6, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif theme != "train":   # 협곡 훈련장은 풍경(PracticeLayout)의 큰 메사가 받친다
		var mesa := LowPoly.part(_rings[0], LowPoly.cyl(14.5, 4.0, 22.0, 9, 3), _mats.rock2, Vector3(0, -13.4, 0), Vector3.ZERO, 0.9, 5)
		mesa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 가장자리 깃대 (충돌 없음, 장식)
	for side in 4:
		var kn := int(edge_half / 7.5 - 0.1)
		for k in range(-kn, kn + 1):
			var along := k * 7.5
			var sgn := -1.0 if side % 2 == 0 else 1.0
			var p := Vector3(along, 0, sgn * (edge_half - 0.4)) if side < 2 else Vector3(sgn * (edge_half - 0.4), 0, along)
			if theme == "garden" or theme == "snow":
				# 노을 정원, 설산 사원: 깃대 대신 돌 등불
				var lamp := Node3D.new()
				lamp.position = p
				_rings[3].add_child(lamp)
				LowPoly.part(lamp, LowPoly.box(Vector3(0.5, 0.25, 0.5)), _mats.stone2, Vector3(0, 0.12, 0))
				LowPoly.part(lamp, LowPoly.box(Vector3(0.22, 1.1, 0.22)), _mats.stone, Vector3(0, 0.8, 0))
				LowPoly.part(lamp, LowPoly.box(Vector3(0.46, 0.4, 0.46)), _mats.glow, Vector3(0, 1.55, 0))
				LowPoly.part(lamp, LowPoly.prism(Vector3(0.8, 0.35, 0.8)), _mats.navy, Vector3(0, 1.93, 0))
				continue
			if theme == "city":
				# 미래 항구: 깃대 대신 가느다란 빛 기둥 (푸른 빛 막대, 번갈아 주황 꼭지)
				var post := Node3D.new()
				post.position = p
				_rings[3].add_child(post)
				LowPoly.part(post, LowPoly.cyl(0.22, 0.28, 0.2, 10), _mats.metal, Vector3(0, 0.1, 0))
				LowPoly.part(post, LowPoly.cyl(0.07, 0.09, 2.4, 8), _mats.white, Vector3(0, 1.3, 0))
				LowPoly.part(post, LowPoly.box(Vector3(0.14, 0.9, 0.14)), _mats.tech_glow, Vector3(0, 2.9, 0))
				LowPoly.part(post, LowPoly.cyl(0.1, 0.12, 0.12, 8), _mats.coral if (k + side) % 2 == 0 else _mats.white, Vector3(0, 3.42, 0))
				continue
			if RuinKit.ok(_mats):
				# 하늘 유적: 청동 깃대에 문장 깃발 (블렌더 조각, 모두 같은 색·문장)
				var st := Node3D.new()
				st.position = p
				st.rotation.y = 0.0 if side < 2 else PI * 0.5
				_rings[3].add_child(st)
				RuinKit.standard(st, _mats)
				continue
			var color: Material = _mats.coral if (k + side) % 2 == 0 else _mats.teal
			var flag := Node3D.new()
			flag.position = p
			flag.rotation.y = 0.0 if side < 2 else PI * 0.5
			_rings[3].add_child(flag)
			LowPoly.part(flag, LowPoly.cyl(0.06, 0.07, 3.6, 6), _mats.navy, Vector3(0, 1.8, 0))
			LowPoly.part(flag, LowPoly.box(Vector3(0.9, 1.3, 0.04)), color, Vector3(0.48, 2.9, 0))
			LowPoly.part(flag, LowPoly.prism(Vector3(0.9, 0.35, 0.04)), color, Vector3(0.48, 2.08, 0), Vector3(0, 0, 180))
			LowPoly.part(flag, LowPoly.sphere(0.1, 6, 3), _mats.gold, Vector3(0, 3.65, 0))


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Color) -> void:
	var p1 := Vector3(a.x, a.y, a.z)
	var p2 := Vector3(b.x, a.y, a.z)
	var p3 := Vector3(b.x, a.y, b.z)
	var p4 := Vector3(a.x, a.y, b.z)
	_tri(st, p1, p2, p3, c)
	_tri(st, p1, p3, p4, c)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


func _ring_mesh(st: SurfaceTool, r0: float, r1: float, y: float, col: Color, seg: int) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var o0 := Vector3(cos(a0) * r1, y, sin(a0) * r1)
		var o1 := Vector3(cos(a1) * r1, y, sin(a1) * r1)
		var i0 := Vector3(cos(a0) * r0, y, sin(a0) * r0)
		var i1 := Vector3(cos(a1) * r0, y, sin(a1) * r0)
		_tri(st, i0, o0, o1, col)
		if r0 > 0.0:
			_tri(st, i0, o1, i1, col)


# ---------------- 구조물 ----------------

func _part(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, jitter := 0.0, seed_value := 0) -> MeshInstance3D:
	return LowPoly.part(_cur, mesh, m, pos, rot, jitter, seed_value)


func _build_block(b: Dictionary) -> void:
	var size := Vector3(b.s.x, b.h, b.s.y)
	var center := Vector3(b.c.x, b.base + b.h * 0.5, b.c.y)
	if b.base < 2.1 and not b.has("on"):
		# 바닥에 놓였거나, 머리가 닿을 만큼 낮게 떠 있으면 바닥 길이 지나가지 못한다
		_obstacles.append(Rect2(b.c - b.s * 0.5, b.s))
	if b.style == "obelisk":
		var bp := BreakablePillar.new()
		_cur.add_child(bp)
		bp.setup(b.id, center, size, _mats)
		bp.arena = self
		bp.broken.connect(_on_pillar_broken)
		breakables[b.id] = bp
		return
	if b.style == "gear":
		ClockLayout.gear_block(self, center, size, b)
		return
	var body := _static_box(center, size)
	if b.get("no_climb", false):
		body.set_meta("no_climb", true)
	if theme == "rail" and RailLayout.block(self, center, size, b):
		return
	if theme == "clock" and ClockLayout.block(self, center, size, b):
		return
	if theme == "altar" and ColossusLayout.block(self, center, size, b):
		return
	if CanyonKit.ok(_mats) and _canyon_block(center, size, b):
		return
	if TempleKit.ok(_mats) and _temple_block(center, size, b):
		if b.style != "plinth":
			_snow_cap(center, size, b)
		return
	# 밟고 뛰는 구조물은 배치마다 모양이 다르다 (scripts/arena/arena_deco.gd)
	match b.style:
		"pillar", "tower":
			ArenaDeco.pillar(_cur, center, size, _mats)
		"house", "gallery", "terrace":
			if layout in ["a", "d", "p"]:
				match b.style:
					"house": _style_house(center, size, b)
					"gallery": _style_gallery(center, size)
					"terrace": _style_terrace(center, size)
			else:
				var f := _face_in(b.c, size)
				ArenaDeco.building(_cur, center, size, _mats, f.dir, f.half)
		"bridge":
			ArenaDeco.bridge(_cur, center, size, _mats)
		"plinth":
			ArenaDeco.plinth(_cur, center, size, _mats)
		"step":
			ArenaDeco.step(_cur, center, size, _mats, int(b.h / 1.1 + 0.1) + int(absf(b.c.x)))
		"planter":
			ArenaDeco.planter(_cur, center, size, _mats, int(absf(b.c.x * 7.0 + b.c.y * 13.0)))
		"runwall":
			ArenaDeco.runwall(_cur, center, size, _mats)
		"float_step":
			_float_step(center, size, b)
		"drift":
			_snow_drift(center, size, b)
	if theme == "snow" and b.style != "drift":
		_snow_cap(center, size, b)


## D 설산 사원: 블렌더 조각 (scripts/arena/temple_kit.gd). 맡지 않는 모양이면 false (예전 모양으로)
func _temple_block(center: Vector3, size: Vector3, b: Dictionary) -> bool:
	var bottom := center.y - size.y * 0.5
	match b.style:
		"house":
			var f := _face_in(b.c, size)
			var skip := []
			for r in _lay.ramps:
				if r.get("top", "") == b.id:
					var d := Vector3(r.from.x - center.x, 0, r.from.z - center.z)
					skip.append(Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z)))
			TempleKit.hall(_cur, center, size, _mats, f.dir, skip)
			_holds(center, size, bottom + 1.3, int(size.y) - 1)
		"tower":
			TempleKit.pagoda(_cur, center, size, _mats)
			_holds(center, size, bottom + 0.4, 3)
		"pillar":
			TempleKit.bell_tower(_cur, center, size, _mats)
			_holds(center, size, bottom + 0.8, int(size.y) - 1)
		"bridge":
			TempleKit.altar(_cur, center, size, _mats)
		"plinth":
			TempleKit.lantern_small(_cur, center, size, _mats)
		_:
			return false
	return true


## 협곡 훈련장: 흙벽 집·상자 더미·물탱크 탑·망루 기둥과 바닥·밧줄 다리·바위 (scripts/arena/canyon_kit.gd)
func _canyon_block(center: Vector3, size: Vector3, b: Dictionary) -> bool:
	var bottom := center.y - size.y * 0.5
	match b.style:
		"house":
			var f := _face_in(b.c, size)
			CanyonKit.adobe(_cur, center, size, _mats, f.dir, _ramp_faces(center, b), int(absf(b.c.x + b.c.y)))
			_holds(center, size, bottom + 1.3, int(size.y) - 1)
		"crates":
			CanyonKit.crates(_cur, center, size, _mats)
		"tank":
			CanyonKit.tank_tower(_cur, center, size, _mats, _face_in(b.c, size).dir)
		"post":
			CanyonKit.post(_cur, center, size, _mats)
		"deck":
			CanyonKit.deck(_cur, center, size, _mats, false)
		"plank":
			CanyonKit.deck(_cur, center, size, _mats, true)
		"rock":
			CanyonKit.rock(_cur, center, size, _mats)
			_holds(center, size, bottom + 0.8, int(size.y) - 1)
		_:
			return false
	return true


## 계단이 닿는 면 방향들 (그 면에는 문·처마를 두지 않는다)
func _ramp_faces(center: Vector3, b: Dictionary) -> Array:
	var skip := []
	for r in _lay.ramps:
		if r.get("top", "") == b.id:
			var d := Vector3(r.from.x - center.x, 0, r.from.z - center.z)
			skip.append(Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z)))
	return skip


## 공중에 뜬 바위 디딤돌: 윗면은 다듬은 돌판, 밑은 거꾸로 선 바위 뿌리, 둘레에 빛나는 얼음 조각이 맴돈다.
## 땅에 박힌 첫 돌은 밑동이 땅에 묻혀 있다.
func _float_step(center: Vector3, size: Vector3, b: Dictionary) -> void:
	var top := center.y + size.y * 0.5
	var seed_v := int(absf(center.x * 11.0 + center.z * 5.0))
	_part(LowPoly.box(size + Vector3(0.1, 0, 0.1)), _mats.rock, center, Vector3(0, seed_v % 30, 0), 0.06, seed_v)
	_part(LowPoly.box(Vector3(size.x + 0.12, 0.14, size.z + 0.12)), _mats.stone, Vector3(center.x, top - 0.07 + LIFT_TOP, center.z))
	if b.get("float", false):
		var root_h := 1.1
		_part(LowPoly.cyl(size.x * 0.5, 0.12, root_h, 6), _mats.rock2, Vector3(center.x, center.y - size.y * 0.5 - root_h * 0.5 + 0.02, center.z),
				Vector3(0, seed_v * 17 % 60, 0), 0.08, seed_v + 3)
		for k in 3:
			var a := TAU * k / 3.0 + seed_v
			_part(LowPoly.prism(Vector3(0.16, 0.42, 0.16)), _mats.crystal,
					Vector3(center.x + cos(a) * (size.x * 0.5 + 0.35), center.y - 0.2 - k * 0.15, center.z + sin(a) * (size.z * 0.5 + 0.35)), Vector3(180, 0, 0))
	else:
		_part(LowPoly.box(Vector3(size.x + 0.4, 0.3, size.z + 0.4)), _mats.rock2, Vector3(center.x, 0.15, center.z), Vector3(0, 20, 0), 0.08, seed_v + 5)


## 눈 둔덕: 둥글게 쌓인 눈 더미 (낮은 엄폐물)
func _snow_drift(center: Vector3, size: Vector3, b: Dictionary) -> void:
	var seed_v := int(absf(center.x * 7.0 + center.z * 3.0))
	var long_x := size.x >= size.z
	var n := 3
	for k in n:
		var t := (k + 0.5) / n - 0.5
		var off := Vector3(t * size.x * 0.75, 0, 0) if long_x else Vector3(0, 0, t * size.z * 0.75)
		var r := minf(size.x, size.z) * (0.62 if k == 1 else 0.52)
		var lump := _part(LowPoly.sphere(r, 9, 6), _mats.snow, Vector3(center.x, 0.0, center.z) + off + Vector3.UP * (size.y * (0.55 if k == 1 else 0.4)),
				Vector3(0, seed_v + k * 40, 0), 0.06, seed_v + k)
		lump.scale = Vector3(1.0, 0.85, 1.0)
	_part(LowPoly.box(Vector3(size.x - 0.3, size.y - 0.1, size.z - 0.3)), _mats.snow, Vector3(center.x, (size.y - 0.1) * 0.5, center.z), Vector3.ZERO, 0.04, seed_v + 9)


## 설산 사원: 구조물 윗면에 소복이 쌓인 눈. 밟는 높이(충돌)는 그대로, 눈은 발목까지만 덮는다.
func _snow_cap(center: Vector3, size: Vector3, b: Dictionary) -> void:
	var top := center.y + size.y * 0.5
	var seed_v := int(absf(center.x * 13.0 + center.z * 7.0))
	var cap := _part(LowPoly.box(Vector3(size.x - 0.12, 0.12, size.z - 0.12)), _mats.snow,
			Vector3(center.x, top + 0.06 + LIFT_TOP * 3.0, center.z), Vector3.ZERO, 0.03, seed_v)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 가장자리로 흘러내린 눈 덩이 몇 개
	if size.x > 1.2 and size.z > 1.2:
		for k in 3:
			var a := TAU * k / 3.0 + seed_v
			var q := Vector3(center.x + cos(a) * (size.x * 0.5 - 0.25), top + 0.08, center.z + sin(a) * (size.z * 0.5 - 0.25))
			_part(LowPoly.sphere(0.28, 6, 4), _mats.snow, q, Vector3.ZERO, 0.05, seed_v + k).scale = Vector3(1.0, 0.45, 1.0)


func _style_pillar(center: Vector3, size: Vector3) -> void:
	_part(LowPoly.box(size), _mats.stone, center)
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	_part(LowPoly.box(Vector3(size.x + 0.2, 0.5, size.z + 0.2)), _mats.stone2, Vector3(center.x, bottom + 0.25, center.z))
	for y in [2.0, 4.0]:
		_part(LowPoly.box(Vector3(size.x + 0.06, 0.3, size.z + 0.06)), _mats.coral, Vector3(center.x, bottom + y, center.z))
	_part(LowPoly.box(Vector3(size.x + 0.16, 0.35, size.z + 0.16)), _mats.navy, Vector3(center.x, top - 0.175 + LIFT_TOP, center.z))
	_part(LowPoly.cyl(0.45, 0.5, 0.06, 8), _mats.gold, Vector3(center.x, top + 0.03 + LIFT_TOP * 2.0, center.z))
	_holds(center, size, bottom + 0.8, int(size.y) - 1)


## 구조물에서 경기장 가운데를 보는 면: {"dir": 바깥에서 가운데로 향하는 축 방향, "half": 그 면까지 거리}
static func _face_in(c: Vector2, size: Vector3) -> Dictionary:
	if absf(c.x) >= absf(c.y):
		return {"dir": Vector3(-signf(c.x), 0, 0), "half": size.x * 0.5}
	return {"dir": Vector3(0, 0, -signf(c.y)), "half": size.z * 0.5}


## x 를 따라 놓을 크기를, along_x 가 아니면 z 를 따라 놓도록 바꾼다
static func _axis(along_x: bool, v: Vector3) -> Vector3:
	return v if along_x else Vector3(v.z, v.y, v.x)


## 벽에 박힌 작은 돌 손잡이: 이 벽은 타고 오를 수 있다는 표시
func _holds(center: Vector3, size: Vector3, from_y: float, rows: int) -> void:
	if RuinKit.ok(_mats):
		ArenaDeco.holds(_cur, center, size, from_y, rows, _mats)   # 돌을 깎아 낸 발판 (색 조각 대신)
		return
	for f in 4:
		var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5))
		var along := Vector3(-d.z, 0, d.x)
		var half := size.x * 0.5 if f % 2 == 0 else size.z * 0.5
		for k in rows:
			for j in 2:
				var off := (j - 0.5) * 0.7 + (0.25 if k % 2 == 0 else -0.25)
				var p := Vector3(center.x, from_y + k * 1.0 + j * 0.45, center.z) + d * (half + 0.03) + along * off
				var hold := _part(LowPoly.box(Vector3(0.22, 0.14, 0.1)), _mats.coral if (k + j) % 3 == 0 else _mats.navy, p, Vector3.ZERO, 0.02, k * 7 + j + f * 31)
				hold.rotation.y = f * PI * 0.5 + PI * 0.5


func _style_house(center: Vector3, size: Vector3, b: Dictionary) -> void:
	if RuinKit.ok(_mats):
		_kit_house(center, size, b)
		return
	ArenaDeco._soft(_cur, size, 0.32, _mats.stone, center)   # 모서리를 둥글게 (사각 상자처럼 안 보이게)
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	ArenaDeco._soft(_cur, Vector3(size.x + 0.12, 0.6, size.z + 0.12), 0.38, _mats.stone2, Vector3(center.x, bottom + 0.3, center.z))
	ArenaDeco._soft(_cur, Vector3(size.x + 0.1, 0.35, size.z + 0.1), 0.37, _mats.teal, Vector3(center.x, top - 0.175 + LIFT_TOP, center.z))
	_part(LowPoly.box(Vector3(size.x - 1.2, 0.02, size.z - 1.2)), _mats.stone2, Vector3(center.x, top + 0.01 + LIFT_TOP * 2.0, center.z))
	# 지붕 모서리 장식 (낮아서 걸리지 않는다)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_part(LowPoly.box(Vector3(0.45, 0.25, 0.45)), _mats.gold, Vector3(center.x + sx * (size.x * 0.5 - 0.22), top + 0.12, center.z + sz * (size.z * 0.5 - 0.22)))
	# 창문과 문: 경기장 가운데를 보는 면
	var f := _face_in(b.c, size)
	var face: Vector3 = f.dir
	var x_face := face.x != 0.0     # 벽면이 x 쪽을 보나 (그러면 창은 z 를 따라 늘어선다)
	var along := Vector3.BACK if x_face else Vector3.RIGHT
	var fp: Vector3 = Vector3(center.x, 0, center.z) + face * (float(f.half) + 0.02)
	for k in [-2.6, 0.0, 2.6]:
		var wy := top - 1.2
		_part(LowPoly.box(_axis(x_face, Vector3(0.06, 0.8, 1.0))), _mats.window, fp + along * k + Vector3.UP * wy)
		_part(LowPoly.box(_axis(x_face, Vector3(0.1, 0.12, 1.3))), _mats.coral, fp + face * 0.05 + along * k + Vector3.UP * (wy + 0.5))
	_part(LowPoly.box(_axis(x_face, Vector3(0.06, 1.9, 1.3))), _mats.navy, fp - along * 1.3 + Vector3.UP * (bottom + 0.95))
	var aw := _part(LowPoly.box(_axis(x_face, Vector3(0.9, 0.08, 1.8))), _mats.coral, fp + face * 0.4 - along * 1.3 + Vector3.UP * (bottom + 2.05))
	if x_face:
		aw.rotation.z = face.x * deg_to_rad(-15)
	else:
		aw.rotation.x = face.z * deg_to_rad(15)
	# 바깥쪽 벽에도 손잡이 (벽 타기로 오를 수 있다)
	_holds(center, size, bottom + 0.6, int(size.y) - 1)


func _style_tower(center: Vector3, size: Vector3) -> void:
	ArenaDeco._soft(_cur, size, 0.32, _mats.stone2, center)   # 모서리를 둥글게 (사각 상자처럼 안 보이게)
	var top := center.y + size.y * 0.5
	ArenaDeco._soft(_cur, Vector3(size.x + 0.1, 0.3, size.z + 0.1), 0.37, _mats.coral, Vector3(center.x, top - 0.15 + LIFT_TOP, center.z))
	_part(LowPoly.cyl(0.5, 0.55, 0.06, 8), _mats.gold, Vector3(center.x, top + 0.03 + LIFT_TOP * 2.0, center.z))
	_holds(center, size, center.y - size.y * 0.5 + 0.4, 3)


func _style_gallery(center: Vector3, size: Vector3) -> void:
	if RuinKit.ok(_mats):
		_kit_gallery(center, size)
		return
	ArenaDeco._soft(_cur, size, 0.32, _mats.stone, center)   # 모서리를 둥글게 (사각 상자처럼 안 보이게)
	var top := center.y + size.y * 0.5
	ArenaDeco._soft(_cur, Vector3(size.x + 0.08, 0.3, size.z + 0.08), 0.36, _mats.navy, Vector3(center.x, top - 0.15 + LIFT_TOP, center.z))
	# 경기장 가운데를 보는 면에 아치 문
	var f := _face_in(Vector2(center.x, center.z), size)
	var face: Vector3 = f.dir
	var x_face := face.x != 0.0
	var along := Vector3.BACK if x_face else Vector3.RIGHT
	var fp: Vector3 = Vector3(center.x, 0, center.z) + face * (float(f.half) + 0.02)
	for k in range(-2, 3):
		var p := fp + along * (k * 2.4)
		_part(LowPoly.box(_axis(not x_face, Vector3(1.3, 1.3, 0.05))), _mats.teal, p + Vector3.UP * 0.9)
		_part(LowPoly.cyl(0.65, 0.65, 0.05, 8), _mats.teal, p + Vector3.UP * 1.55, Vector3(0, 0, 90) if x_face else Vector3(90, 0, 0))
	_holds(center, Vector3(size.x, size.y, size.z), 0.6, 2)


func _style_terrace(center: Vector3, size: Vector3) -> void:
	if RuinKit.ok(_mats):
		_kit_terrace(center, size)
		return
	ArenaDeco._soft(_cur, size, 0.32, _mats.stone, center)   # 모서리를 둥글게 (사각 상자처럼 안 보이게)
	var top := center.y + size.y * 0.5
	ArenaDeco._soft(_cur, Vector3(size.x + 0.1, 0.3, size.z + 0.1), 0.37, _mats.coral, Vector3(center.x, top - 0.15 + LIFT_TOP, center.z))
	_part(LowPoly.box(Vector3(size.x - 1.0, 0.02, size.z - 1.0)), _mats.sand, Vector3(center.x, top + 0.01 + LIFT_TOP * 2.0, center.z))
	var f := _face_in(Vector2(center.x, center.z), size)
	var face: Vector3 = f.dir
	var x_face := face.x != 0.0
	var along := Vector3.BACK if x_face else Vector3.RIGHT
	var fp: Vector3 = Vector3(center.x, 0, center.z) + face * (float(f.half) + 0.02)
	for k in range(-1, 2):
		_part(LowPoly.box(_axis(not x_face, Vector3(1.6, 1.0, 0.05))), _mats.navy, fp + along * (k * 3.0) + Vector3.UP * 1.0)


func _style_bridge(center: Vector3, size: Vector3) -> void:
	ArenaDeco._soft(_cur, size, 0.22, _mats.stone, center)   # 모서리를 둥글게 (사각 상자처럼 안 보이게)
	var top := center.y + size.y * 0.5
	var bottom := center.y - size.y * 0.5
	var lx := size.x >= size.z      # 다리가 x 를 따라 길다
	var long_ax := Vector3.RIGHT if lx else Vector3.BACK
	var short_ax := Vector3.BACK if lx else Vector3.RIGHT
	var long_len := size.x if lx else size.z
	var short_len := size.z if lx else size.x
	var c0 := Vector3(center.x, 0, center.z)
	# 가장자리 산호색 띠: 난간이 없다는 표시
	for s in [-1.0, 1.0]:
		_part(LowPoly.box(_axis(lx, Vector3(long_len, 0.06, 0.16))), _mats.coral, c0 + short_ax * s * (short_len * 0.5 - 0.08) + Vector3.UP * (top + 0.02))
	# 밑을 받치는 들보와 아래로 드리운 천 (밑에서 올려다볼 때 보기 좋게)
	for k in range(-2, 3):
		_part(LowPoly.box(_axis(lx, Vector3(0.3, 0.3, short_len + 0.1))), _mats.navy, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 0.15))
	for k in [-1, 1]:
		var m: Material = _mats.teal if k < 0 else _mats.coral
		var banner := _part(LowPoly.box(_axis(lx, Vector3(1.2, 1.6, 0.04))), m, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 0.9))
		banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_part(LowPoly.prism(Vector3(1.2, 0.4, 0.04)), m, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 1.9), Vector3(0, 0 if lx else 90, 180))


# ---------------- A 하늘 유적: 블렌더 건축 조각 (scripts/arena/ruin_kit.gd) ----------------

## 집: 각진 벽 + 처마 돌림띠(청록) + 굽 + 귀돌, 가운데를 보는 면에 아치 문 하나와 아치 창 둘
func _kit_house(center: Vector3, size: Vector3, b: Dictionary) -> void:
	_part(LowPoly.box(size - Vector3(0.02, 0, 0.02)), _mats.stone, center)
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	RuinKit.trim(_cur, center, size, _mats, _mats.teal, bottom < 0.05)
	RuinKit.gargoyles(_cur, center, size, _mats)
	_part(LowPoly.box(Vector3(size.x - 0.6, 0.02, size.z - 0.6)), _mats.slate, Vector3(center.x, top + 0.01 + LIFT_TOP * 2.0, center.z))
	var f := _face_in(b.c, size)
	var face: Vector3 = f.dir
	var along := RuinKit.face_basis(face).x
	var fp: Vector3 = Vector3(center.x, 0, center.z) + face * float(f.half)
	var face_len := size.z if face.x != 0.0 else size.x
	RuinKit.door(_cur, fp + along * RuinKit.DOOR_OFF + Vector3.UP * bottom, face, _mats)
	if top - bottom > 2.9:
		RuinKit.medallion(_cur, fp + along * RuinKit.DOOR_OFF + Vector3.UP * (top - RuinKit.CORNICE_H - 0.42), face, _mats)
	# 벽 기둥: 문과 창 사이 (굽 위부터 처마 밑까지)
	var pil_h := (top - RuinKit.CORNICE_H + 0.05) - (bottom + RuinKit.BASE_MOLD_H - 0.05)
	if face_len >= 6.0:
		for s in [-1.0, 1.0]:
			RuinKit.pilaster(_cur, fp + along * (s * 1.25) + Vector3.UP * (bottom + RuinKit.BASE_MOLD_H - 0.05), face, pil_h, _mats)
	var wx := minf(2.4, face_len * 0.5 - 1.55)
	var wy := maxf(bottom + 0.9, top - RuinKit.CORNICE_H - 1.55)
	if wx > 1.3:
		for s in [-1.0, 1.0]:
			RuinKit.window(_cur, fp + along * (s * wx) + Vector3.UP * wy, face, _mats)
	# 뒤쪽 면에도 창 하나 (벽 타며 보이는 면이 밋밋하지 않게)
	RuinKit.window(_cur, Vector3(center.x, 0, center.z) - face * float(f.half) + Vector3.UP * wy, -face, _mats)
	_holds(center, size, bottom + 0.6, int(size.y) - 1)


## 회랑: 처마(남색) + 굽 + 귀돌, 가운데를 보는 면에 아치 창이 줄지어
func _kit_gallery(center: Vector3, size: Vector3) -> void:
	_part(LowPoly.box(size - Vector3(0.02, 0, 0.02)), _mats.stone, center)
	RuinKit.trim(_cur, center, size, _mats, _mats.navy)
	RuinKit.gargoyles(_cur, center, size, _mats)
	var f := _face_in(Vector2(center.x, center.z), size)
	var face: Vector3 = f.dir
	var along := RuinKit.face_basis(face).x
	var fp: Vector3 = Vector3(center.x, 0, center.z) + face * float(f.half)
	for k in range(-2, 3):
		RuinKit.window(_cur, fp + along * (k * 2.4) + Vector3.UP * 0.75, face, _mats)
	_holds(center, size, 0.6, 2)


## 테라스: 처마(산호색) + 굽 + 귀돌, 앞면에 낮은 아치 창 셋
func _kit_terrace(center: Vector3, size: Vector3) -> void:
	_part(LowPoly.box(size - Vector3(0.02, 0, 0.02)), _mats.stone, center)
	var top := center.y + size.y * 0.5
	RuinKit.trim(_cur, center, size, _mats, _mats.teal)
	_part(LowPoly.box(Vector3(size.x - 1.0, 0.02, size.z - 1.0)), _mats.sand, Vector3(center.x, top + 0.01 + LIFT_TOP * 2.0, center.z))
	var f := _face_in(Vector2(center.x, center.z), size)
	var face: Vector3 = f.dir
	var along := RuinKit.face_basis(face).x
	var fp: Vector3 = Vector3(center.x, 0, center.z) + face * float(f.half)
	for k in range(-1, 2):
		RuinKit.window(_cur, fp + along * (k * 3.0) + Vector3.UP * 0.6, face, _mats)


func _style_runwall(center: Vector3, size: Vector3) -> void:
	_part(LowPoly.box(size), _mats.coral, center)
	var top := center.y + size.y * 0.5
	_part(LowPoly.box(Vector3(size.x + 0.08, 0.25, size.z + 0.08)), _mats.navy, Vector3(center.x, top - 0.125 + LIFT_TOP, center.z))
	var thin_x := size.x <= size.z   # 벽이 x 쪽으로 얇다 (z 를 따라 길다)
	var n_ax := Vector3.RIGHT if thin_x else Vector3.BACK
	var l_ax := Vector3.BACK if thin_x else Vector3.RIGHT
	var half_n := (size.x if thin_x else size.z) * 0.5
	for side in [-1.0, 1.0]:
		for k in range(-2, 3):
			var p: Vector3 = Vector3(center.x, 1.9, center.z) + n_ax * side * (half_n + 0.02) + l_ax * (k * 1.1)
			var chev := _part(LowPoly.prism(Vector3(0.7, 0.5, 0.04)), _mats.stone, p)
			chev.rotation = Vector3(0, PI * 0.5, PI * 0.5) if thin_x else Vector3(0, 0, PI * 0.5)


## 화분: 돌 화분에 네모나게 다듬은 덤불. 밟고 올라설 수 있는 낮은 엄폐물.
func _style_planter(center: Vector3, size: Vector3, b: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var pot_h := size.y - 0.4
	_part(LowPoly.box(Vector3(size.x, pot_h, size.z)), _mats.stone2, Vector3(center.x, bottom + pot_h * 0.5, center.z))
	_part(LowPoly.box(Vector3(size.x + 0.1, 0.14, size.z + 0.1)), _mats.coral, Vector3(center.x, bottom + pot_h - 0.05, center.z))
	var seed_v := int(absf(b.c.x * 7.0 + b.c.y * 13.0))
	# 꽃 핀 덤불 (블렌더로 다듬은 모델)
	ArenaDeco.bush(_cur, Vector3(center.x, bottom + pot_h - 0.06, center.z), size, _mats, seed_v)


func _build_lift(l: Dictionary) -> void:
	var lift := ArenaLift.new()
	var c: Vector2 = l.c
	# 자리를 먼저 정하고 넣는다 (넣은 뒤에 옮기면 물리 쪽 위치가 원점에 남는다)
	lift.setup(Vector3(c.x, 0, c.y), l.top, _mats, l.start)
	_rings[0].add_child(lift)
	lifts.append(lift)
	_obstacles.append(Rect2(c - Vector2.ONE * ArenaLift.SIZE * 0.5, Vector2.ONE * ArenaLift.SIZE))
	# 발판이 오가는 길을 보여주는 기둥 (장식, 충돌 없음)
	var h: float = l.top + 1.0
	var to_reach: Vector2 = (_blocks[l.reach] as Dictionary).c - c
	var along_x := absf(to_reach.y) >= absf(to_reach.x)   # 기둥은 닿는 곳과 나란히 선다 (사이를 막지 않게)
	var ax := Vector3.RIGHT if along_x else Vector3.BACK
	ArenaDeco.lift_rails(_cur, c, h, ax, ArenaLift.SIZE, _mats)


func _on_pillar_broken(pid: String) -> void:
	for i in _node_pos.size():
		if _node_area[i] == pid:
			_astar_climb.set_point_disabled(i, true)
			_astar_walk.set_point_disabled(i, true)
	# 기둥이 서 있던 바닥은 다시 지나갈 수 있다
	var b: Dictionary = _blocks[pid]
	var rect := Rect2(b.c - b.s * 0.5, b.s)
	_obstacles.erase(rect)


func _build_ramp(r: Dictionary) -> void:
	var from: Vector3 = r.from
	var to: Vector3 = r.to
	var w: float = r.w
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var run := flat.length()
	var dir := flat / run
	var rise := to.y - from.y
	var side := Vector3(-dir.z, 0, dir.x)
	var basis := Basis(side, Vector3.UP, -dir)   # 로컬 -z 가 올라가는 방향
	var steps := int(ceil(rise / 0.25)) if r.stairs else 1
	# 배치 모양에 따른 재질: [칸1, 칸2, 맨 위 칸, 옆면, 가장자리]
	var rm: Array = {"a": [_mats.stone, _mats.stone2, _mats.teal, _mats.stone2, _mats.teal],
		"b": [_mats.white, _mats.white2, _mats.tech_glow, _mats.white2 if theme == "city" else _mats.metal, _mats.tech_glow],
		"c": [_mats.stone2, _mats.rock, _mats.moss, _mats.rock2, _mats.moss],
		"d": [_mats.stone, _mats.stone2, _mats.coral, _mats.wood_dark, _mats.coral],
		"e": [_mats.metal, _mats.navy, _mats.coral, _mats.navy, _mats.brass],
		"f": [_mats.wood, _mats.wood2, _mats.brass, _mats.wood_dark, _mats.brass],
		"p": [_mats.stone, _mats.sand, _mats.teal, _mats.stone2, _mats.coral]}[layout]
	var d := run / steps
	var h := rise / steps
	if r.stairs:
		for i in steps:
			var top_y := from.y + (i + 1) * h
			var mid := from + dir * (d * (i + 0.5))
			var m: Material = rm[0] if i % 2 == 0 else rm[1]
			if i == steps - 1:
				m = rm[2]
			var step := _part(LowPoly.box(Vector3(w, top_y - from.y, d + 0.01)), m, Vector3(mid.x, (from.y + top_y) * 0.5, mid.z))
			step.basis = basis
		var mid_all := from + dir * run * 0.5
		for s in [-1.0, 1.0]:
			var sw := MeshInstance3D.new()
			sw.mesh = _ramp_side_mesh(run, rise)
			sw.material_override = rm[3]
			sw.basis = basis
			sw.position = Vector3(mid_all.x, from.y, mid_all.z) + side * s * (w * 0.5 + 0.03)
			_cur.add_child(sw)
		# 걷는 경사는 맨 위 칸이 시작되는 곳에서 꼭대기 높이에 닿는다 (턱이 생기지 않게)
		var start := from - dir * d * 0.5
		var stop := from + dir * (run - d) + Vector3.UP * rise
		_slope(start, stop, w, side)
		var last := from + dir * (run - d * 0.5)
		var lb := _static_box(Vector3(last.x, to.y - 0.15, last.z), Vector3(w, 0.3, d))
		lb.basis = basis
	else:
		var start := from
		var stop := Vector3(to.x, to.y, to.z)
		var mid := (start + stop) * 0.5
		var length := start.distance_to(stop)
		var ang := atan2(rise, run)
		var slab := _part(LowPoly.box(Vector3(w, 0.3, length)), rm[1], mid - Vector3.UP * 0.15)
		slab.basis = basis * Basis(Vector3.RIGHT, ang)
		var sw := MeshInstance3D.new()
		sw.mesh = _ramp_side_mesh(run, rise, w)
		sw.material_override = rm[0]
		sw.basis = basis
		sw.position = Vector3((from.x + to.x) * 0.5, from.y, (from.z + to.z) * 0.5)
		_cur.add_child(sw)
		for s in [-1.0, 1.0]:
			var edge := _part(LowPoly.box(Vector3(0.12, 0.12, length)), rm[4], mid + side * s * (w * 0.5 - 0.06) + Vector3.UP * 0.05)
			edge.basis = slab.basis
		_slope(start, stop, w, side)
	var corners := [from + side * w * 0.5, from - side * w * 0.5, to + side * w * 0.5, to - side * w * 0.5]
	var rect := Rect2(Vector2(corners[0].x, corners[0].z), Vector2.ZERO)
	for c in corners:
		rect = rect.expand(Vector2(c.x, c.z))
	_obstacles.append(rect)


## 경사로 옆면 (직각삼각형). 두께 w 를 주면 속이 찬 삼각 기둥.
func _ramp_side_mesh(run: float, rise: float, w: float = 0.05) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var a := Vector3(0, 0, run * 0.5)
	var b := Vector3(0, 0, -run * 0.5)
	var c := Vector3(0, rise, -run * 0.5)
	for s in [-1.0, 1.0]:
		var o := Vector3(s * hw, 0, 0)
		st.add_vertex(a + o)
		st.add_vertex(b + o)
		st.add_vertex(c + o)
	if w > 0.1:
		var l := Vector3(-hw, 0, 0)
		var r := Vector3(hw, 0, 0)
		for q in [[b, c], [c, a], [a, b]]:
			st.add_vertex(q[0] + l)
			st.add_vertex(q[0] + r)
			st.add_vertex(q[1] + r)
			st.add_vertex(q[0] + l)
			st.add_vertex(q[1] + r)
			st.add_vertex(q[1] + l)
	st.generate_normals()
	return st.commit()


func _slope(start: Vector3, stop: Vector3, w: float, side: Vector3) -> void:
	var mid := (start + stop) * 0.5
	var along := (stop - start)
	var length := along.length()
	var fwd := along / length
	var up := fwd.cross(side).normalized()
	if up.y < 0:
		up = -up
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, 0.4, length)
	col.shape = shape
	body.add_child(col)
	body.basis = Basis(side, up, -fwd).orthonormalized()
	body.position = mid - up * 0.2
	body.set_meta("no_climb", true)
	_cur.add_child(body)
	_register_body(body)


func _static_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := _static_box_in(_cur, pos, size)
	_register_body(body)
	return body


func _static_box_in(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.position = pos
	body.add_child(col)
	parent.add_child(body)
	return body


func _register_body(body: StaticBody3D) -> void:
	var idx := _rings.find(_cur)
	for r in _halves:
		if _halves[r].has(_cur):
			idx = r
	if idx >= 0:
		_ring_bodies[idx].append(body)


# ---------------- 바깥 풍경 (아래로 멀리 보이는 골짜기) ----------------

const VALLEY_Y := -34.0


func _build_backdrop() -> void:
	if theme == "rail":
		return   # 스쳐 지나가는 풍경은 RailMotion 이 움직인다
	if theme == "clock":
		ClockLayout.build_backdrop(self)
		return
	if theme == "altar":
		ColossusLayout.build_backdrop(self)
		return
	if theme == "spire":
		SpireLayout.build_backdrop(self)
		return
	if theme == "city":
		_build_harbor()
		return
	if theme == "garden":
		if ForestKit.ok(_mats):
			ForestKit.backdrop(self, _mats, _flora_at(self))   # 노을 숲: 절벽 위 공터를 둘러싼 고목 숲
			_flush_flora()
		else:
			_build_lake()
		return
	if theme == "snow":
		_build_peaks()
		return
	if theme == "train":
		PracticeLayout.build_backdrop(self)
		return
	# 하늘 결투 신전 (Aicron 하늘 시안): 발밑은 끝없는 구름바다, 둘레에는 작은 신전 폐허를 얹은 떠 있는 바위섬
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cloud_lit := LowPoly.mat(Color(1.0, 0.90, 0.82), 1.0)
	var cloud_mid := LowPoly.mat(Color(0.95, 0.80, 0.76), 1.0)
	var cloud_shade := LowPoly.mat(Color(0.74, 0.68, 0.82), 1.0)
	var clouds := Node3D.new()   # 구름은 한 덩어리로 합친다 (재질 셋 = 그리기 셋)
	add_child(clouds)
	var sea := LowPoly.part(clouds, LowPoly.cyl(340, 340, 0.2, 32), cloud_mid, Vector3(0, CLOUD_SEA_Y_SKY, 0))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 90:
		var a := rng.randf() * TAU
		var r := rng.randf_range(34.0, 190.0)
		var big := rng.randf_range(7.0, 16.0) * (1.0 + r / 160.0)
		var lit := cloud_lit if sin(a + 0.7) > -0.2 else cloud_shade
		var puff := LowPoly.part(clouds, LowPoly.sphere(big, 10, 6), lit if i % 3 else cloud_mid,
				Vector3(cos(a) * r, CLOUD_SEA_Y_SKY + rng.randf_range(-1.5, 2.5), sin(a) * r), Vector3.ZERO, 0.3, i + 300)
		puff.scale = Vector3(1.5, rng.randf_range(0.42, 0.6), 1.2)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	LowPoly.merge_static(clouds)
	var grass := LowPoly.mat(Color(0.58, 0.70, 0.42), 0.95)
	# 신전 폐허 섬 (멀리, 경기장보다 낮거나 높게). 모두 한 덩어리로 합친다
	var ruins := Node3D.new()
	add_child(ruins)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(56.0, 82.0)
		var w := rng.randf_range(5.0, 8.5)
		var p := Vector3(cos(a) * r, rng.randf_range(-12.0, 6.0), sin(a) * r)
		var isl := Node3D.new()
		isl.position = p
		isl.rotation.y = rng.randf() * TAU
		ruins.add_child(isl)
		LowPoly.part(isl, LowPoly.cyl(w, 0.6, w * 2.2, 8, 3), _mats.rock, Vector3(0, -w * 1.1, 0), Vector3.ZERO, 0.45, i + 60)
		LowPoly.part(isl, LowPoly.cyl(w + 0.2, w, 0.7, 8), grass, Vector3(0, 0.3, 0), Vector3.ZERO, 0.15, i + 70)
		_ruin(isl, w, i)
		_column_tops.append(p + Vector3.UP)
	_no_shadow(ruins)
	LowPoly.merge_static(ruins)


## 하늘 풍경: 경기장 둘레를 천천히 도는 열기구와 둥실 떠 있는 바위섬.
## 싸우다 고개를 들거나 높이 날아오를 때 '하늘 위 경기장'이라는 느낌이 나게 한다. 충돌은 없다.
func _build_sky_life() -> void:
	if theme in ["rail", "clock", "altar", "spire"]:
		return
	if theme == "city":
		_build_skyway()
		return
	if theme == "garden":
		_build_lanterns()
		return
	if theme == "snow":
		_build_snowfall()
		return
	if theme == "train":
		PracticeLayout.build_sky_life(self)
		PracticeLayout.build_props(self)
		return
	var bark := LowPoly.mat(Color(0.45, 0.33, 0.24), 0.95)
	var grass := LowPoly.mat(Color(0.56, 0.72, 0.42), 0.95)
	var cream := LowPoly.mat(Color(0.96, 0.92, 0.84), 0.85)
	var balloons := [
		[_mats.coral, _mats.gold, 38.0, 14.0, 0.0, 0.035],
		[_mats.teal, cream, 46.0, 20.0, 2.2, -0.028],
		[_mats.navy, _mats.coral, 42.0, 8.0, 4.1, 0.03],
	]
	for i in balloons.size():
		var bd: Array = balloons[i]
		var orbit := Node3D.new()
		orbit.rotation.y = bd[4]
		add_child(orbit)
		var b := Node3D.new()
		b.position = Vector3(bd[2], bd[3], 0)
		orbit.add_child(b)
		var env := LowPoly.part(b, LowPoly.sphere(3.0, 10, 7), bd[0], Vector3(0, 4.2, 0), Vector3.ZERO, 0.08, i)
		env.scale = Vector3(1, 1.18, 1)
		# 가운데 띠와 꼭대기 덮개 (다른 색)
		LowPoly.part(b, LowPoly.cyl(3.2, 3.2, 1.0, 10), bd[1], Vector3(0, 4.4, 0))
		LowPoly.part(b, LowPoly.cyl(1.2, 2.2, 0.9, 10), bd[1], Vector3(0, 7.55, 0))
		LowPoly.part(b, LowPoly.cyl(1.0, 0.7, 0.9, 8), bd[1], Vector3(0, 0.8, 0))
		LowPoly.part(b, LowPoly.box(Vector3(1.3, 0.9, 1.3)), bark, Vector3(0, -1.6, 0), Vector3.ZERO, 0.04, i + 9)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				LowPoly.part(b, LowPoly.box(Vector3(0.05, 2.3, 0.05)), bark, Vector3(sx * 0.6, -0.15, sz * 0.6))
		LowPoly.merge_children(b, false)
		# 천천히 경기장 둘레를 돌며 위아래로 흔들린다
		var spin := create_tween().set_loops()
		spin.tween_property(orbit, "rotation:y", orbit.rotation.y + TAU * signf(bd[5]), absf(TAU / bd[5]))
		spin.tween_callback(func(): orbit.rotation.y -= TAU * signf(bd[5]))
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(b, "position:y", bd[3] + 1.6, 5.0 + i)
		bob.tween_property(b, "position:y", bd[3], 5.0 + i)
	# 떠 있는 바위섬: 거꾸로 선 바위 + 풀 덮인 윗면 + 작은 나무
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var r := rng.randf_range(36.0, 48.0)
		var isl := Node3D.new()
		isl.position = Vector3(cos(a) * r, rng.randf_range(-6.0, 6.0), sin(a) * r)
		isl.rotation.y = rng.randf() * TAU
		add_child(isl)
		var w := rng.randf_range(3.0, 5.5)
		LowPoly.part(isl, LowPoly.cyl(w, 0.4, w * 1.6, 7, 2), _mats.rock, Vector3(0, -w * 0.8, 0), Vector3.ZERO, 0.35, i + 30)
		LowPoly.part(isl, LowPoly.cyl(w + 0.15, w, 0.5, 7), grass, Vector3(0, 0.2, 0), Vector3.ZERO, 0.12, i + 40)
		LowPoly.merge_children(isl, false)
		var paint := {"bark": (bark as StandardMaterial3D).albedo_color, "leaves": _pal.leaf}
		Nature.place(isl, TREES[i % 2], paint, Vector3(w * 0.3, 0.4, 0), i * 1.1, Nature.scale_to(TREES[i % 2], 3.6), false)
		Nature.place(isl, BUSHES[i % BUSHES.size()], paint, Vector3(-w * 0.35, 0.4, w * 0.2), i * 0.8, 1.3, false)
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(isl, "position:y", isl.position.y + 1.2, 4.0 + i * 0.7)
		bob.tween_property(isl, "position:y", isl.position.y, 4.0 + i * 0.7)


# ---------------- 미래 항구 풍경 ----------------

const SEA_Y := -30.0
## 풍경 모델 (assets/nature)
const TREES := ["tree_round_1", "tree_round_2", "tree_maple_1", "tree_maple_2", "tree_maple_3"]
const BUSHES := ["bush_1", "bush_flowers_1", "bush_2", "bush_flowers_2", "bush_3"]
const ROCKS := ["rock_1", "rock_2", "rock_3", "rock_4", "rock_5"]
var _column_tops: Array = []
const CLOUD_SEA_Y_SKY := -18.0


## 떠 있는 섬 위 작은 신전 폐허: 둥근 단, 기둥 고리(몇 개는 부러짐), 청동 둥근 지붕 또는 아치
func _ruin(isl: Node3D, w: float, i: int) -> void:
	var rr := minf(w * 0.45, 3.0)
	LowPoly.part(isl, LowPoly.cyl(rr + 0.5, rr + 0.7, 0.5, 12), _mats.stone2, Vector3(0, 0.85, 0))
	var n := 8
	var dome := i % 2 == 0
	for k in n:
		var a := TAU * k / n
		var h := 3.6 if dome or k % 3 != 1 else 1.4 + (k % 2) * 0.8
		LowPoly.part(isl, LowPoly.cyl(0.24, 0.28, h, 8), _mats.stone, Vector3(cos(a) * rr, 1.1 + h * 0.5, sin(a) * rr))
	if dome:
		LowPoly.part(isl, LowPoly.cyl(rr + 0.45, rr + 0.45, 0.4, 12), _mats.stone2, Vector3(0, 4.9, 0))
		var d := LowPoly.part(isl, LowPoly.sphere(rr + 0.2, 12, 6), _mats.brass, Vector3(0, 5.1, 0))
		d.scale = Vector3(1, 0.7, 1)
		LowPoly.part(isl, LowPoly.cyl(0.08, 0.16, 0.8, 6), _mats.brass, Vector3(0, 5.1 + (rr + 0.2) * 0.7 + 0.3, 0))
	else:
		LowPoly.part(isl, LowPoly.box(Vector3(rr * 2.2, 0.5, 0.7)), _mats.stone2, Vector3(0, 4.95, 0))
var _flora := {}   # 부모 노드 -> Nature.Batch (풍경 나무를 모아 한 번에 그린다)


## 바다 위 고층 건물 한 채. kind 0 = 층층이 좁아지는 네모 탑, 1 = 둥근 탑 + 돔, 2 = 쌍둥이 탑과 이음 다리.
## 하얀 벽, 짙은 유리 띠, 꼭대기 푸른 빛. parent 에 붙이고 합치는 건 부르는 쪽이 한다.
func _tower(parent: Node3D, p: Vector3, h: float, w: float, kind: int, seed_v: int) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = seed_v * 0.9
	parent.add_child(t)
	# 바다 위 받침 섬
	LowPoly.part(t, LowPoly.cyl(w * 1.5, w * 1.7, 2.0, 12), _mats.white2, Vector3(0, 0.6, 0))
	match kind:
		0:
			var y := 1.6
			var ww := w
			for k in 3:
				var hh := h * (0.5 if k == 0 else 0.28 if k == 1 else 0.22)
				LowPoly.part(t, LowPoly.box(Vector3(ww, hh, ww)), _mats.white, Vector3(0, y + hh * 0.5, 0))
				for b in int(hh / 4.0):
					LowPoly.part(t, LowPoly.box(Vector3(ww + 0.08, 0.9, ww + 0.08)), _mats.glass, Vector3(0, y + 2.0 + b * 4.0, 0))
				y += hh
				ww *= 0.72
			LowPoly.part(t, LowPoly.box(Vector3(ww * 1.1, 0.4, ww * 1.1)), _mats.tech_glow, Vector3(0, y + 0.2, 0))
			LowPoly.part(t, LowPoly.cyl(0.08, 0.14, 5.0, 6), _mats.white2, Vector3(0, y + 2.9, 0))
		1:
			LowPoly.part(t, LowPoly.cyl(w * 0.55, w * 0.62, h, 14), _mats.white, Vector3(0, 1.6 + h * 0.5, 0))
			for b in int(h / 5.0):
				LowPoly.part(t, LowPoly.cyl(w * 0.6, w * 0.6, 1.1, 14), _mats.glass, Vector3(0, 4.0 + b * 5.0, 0))
			LowPoly.part(t, LowPoly.cyl(w * 0.72, w * 0.72, 0.5, 16), _mats.tech_glow, Vector3(0, 1.6 + h, 0))
			LowPoly.part(t, LowPoly.sphere(w * 0.55, 14, 7), _mats.white2, Vector3(0, 1.85 + h, 0))
		_:
			for sx in [-1.0, 1.0]:
				var hh := h * (1.0 if sx > 0 else 0.82)
				LowPoly.part(t, LowPoly.box(Vector3(w * 0.6, hh, w * 0.8)), _mats.white, Vector3(sx * w * 0.55, 1.6 + hh * 0.5, 0))
				LowPoly.part(t, LowPoly.box(Vector3(w * 0.64, hh * 0.8, w * 0.3)), _mats.glass, Vector3(sx * w * 0.55, 1.6 + hh * 0.5, w * 0.3))
				LowPoly.part(t, LowPoly.box(Vector3(w * 0.66, 0.35, w * 0.86)), _mats.tech_glow, Vector3(sx * w * 0.55, 1.6 + hh, 0))
			LowPoly.part(t, LowPoly.box(Vector3(w * 0.6, 1.4, w * 0.5)), _mats.glass, Vector3(0, 1.6 + h * 0.62, 0))


## 풍경은 그림자를 드리우지 않는다 (먼 건물·하늘 열차 그림자가 경기장 바닥을 덮지 않게, 그리기도 가볍게)
func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


## 미래 항구: 맑은 오후의 넓은 바다 한가운데 하얀 받침 기둥 위 착륙장.
## 둘레 바다에 하얀 고층 건물이 겹겹이 서 있고, 가까이엔 등대와 떠 있는 작은 착륙장들. 충돌 없음.
func _build_harbor() -> void:
	var sea := LowPoly.mat(Color(0.16, 0.50, 0.66), 0.06, 0.2)
	var sea_near := LowPoly.mat(Color(0.30, 0.68, 0.76), 0.08, 0.15)   # 건물 섬 둘레 얕은 물
	var ocean := LowPoly.part(self, LowPoly.cyl(320, 320, 0.2, 32), sea, Vector3(0, SEA_Y, 0))
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var scenery := Node3D.new()
	add_child(scenery)
	# 겹겹이 선 고층 건물 (가까운 줄은 낮고 먼 줄은 높게 → 경기장을 둘러싼 도시)
	for i in 34:
		var a := TAU * i / 34.0 + rng.randf_range(-0.06, 0.06)
		var far := i % 2 == 0
		var r := rng.randf_range(130.0, 170.0) if far else rng.randf_range(82.0, 110.0)
		var h := rng.randf_range(48.0, 88.0) if far else rng.randf_range(26.0, 50.0)
		var w := rng.randf_range(6.0, 10.0)
		var p := Vector3(cos(a) * r, SEA_Y, sin(a) * r)
		_tower(scenery, p, h, w, rng.randi() % 3, i)
		LowPoly.part(scenery, LowPoly.cyl(w * 2.3, w * 2.3, 0.1, 14), sea_near, p + Vector3.UP * 0.06)
	# 가까운 등대 둘 (하얀 탑 + 주황 띠 + 빛나는 꼭대기)
	for k in 2:
		var a := 0.7 + k * PI
		var p := Vector3(cos(a) * 58.0, SEA_Y, sin(a) * 58.0)
		LowPoly.part(scenery, LowPoly.cyl(5.0, 6.0, 2.0, 12), _mats.white2, p + Vector3.UP * 0.6)
		LowPoly.part(scenery, LowPoly.cyl(1.5, 2.4, 34.0, 12), _mats.white, p + Vector3.UP * 18.0)
		for b in 3:
			LowPoly.part(scenery, LowPoly.cyl(1.9 - b * 0.2, 2.0 - b * 0.2, 2.2, 12), _mats.coral, p + Vector3.UP * (8.0 + b * 9.0))
		LowPoly.part(scenery, LowPoly.cyl(1.7, 1.7, 2.4, 12), _mats.tech_glow, p + Vector3.UP * 36.2)
		LowPoly.part(scenery, LowPoly.cyl(0.3, 2.0, 1.6, 12), _mats.navy, p + Vector3.UP * 38.2)
	LowPoly.merge_static(scenery)
	_no_shadow(scenery)


## 둥근 상자(LowPoly.rounded_box)는 이미 다 만든 모양이라 LowPoly.part 를 거치지 않고 바로 붙인다
func _round_part(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


## 미래 항구 하늘: 경기장 둘레를 도는 하늘 열차(고리 선로 위), 날아다니는 작은 비행정,
## 둥실 떠 있는 작은 착륙장. 싸우다 고개를 들면 도시가 움직이는 느낌. 충돌 없음.
func _build_skyway() -> void:
	# 고리 선로: 경기장 둘레 반지름 64m, 조금 기울어져 있다 (한쪽은 높고 한쪽은 낮게 보인다)
	const TRACK_R := 64.0
	var track := Node3D.new()
	track.position = Vector3(0, 4.0, 0)
	track.rotation_degrees = Vector3(4.0, 0, 0)
	add_child(track)
	var rail := Node3D.new()
	track.add_child(rail)
	var seg := 56
	for k in seg:
		var a := TAU * k / seg
		var pos := Vector3(cos(a) * TRACK_R, 0, sin(a) * TRACK_R)
		var len_s := TAU * TRACK_R / seg + 0.15
		LowPoly.part(rail, LowPoly.box(Vector3(1.6, 0.5, len_s)), _mats.white, pos, Vector3(0, -rad_to_deg(a), 0))
		LowPoly.part(rail, LowPoly.box(Vector3(1.7, 0.12, len_s)), _mats.tech_glow, pos + Vector3.DOWN * 0.3, Vector3(0, -rad_to_deg(a), 0))
	LowPoly.merge_children(rail, false)
	# 열차: 네 칸, 둥근 앞머리, 창 띠. 선로를 따라 한 바퀴 70초
	var orbit := Node3D.new()
	track.add_child(orbit)
	for c in 4:
		var a := -c * 0.085
		var car := Node3D.new()
		car.position = Vector3(cos(a) * TRACK_R, 1.2, sin(a) * TRACK_R)
		car.rotation.y = -a
		orbit.add_child(car)
		_round_part(car, LowPoly.rounded_box(Vector3(2.0, 1.8, 5.0), 0.7), _mats.white, Vector3.ZERO)
		LowPoly.part(car, LowPoly.box(Vector3(2.06, 0.5, 4.2)), _mats.glass, Vector3(0, 0.25, 0))
		LowPoly.part(car, LowPoly.box(Vector3(2.08, 0.12, 4.6)), _mats.coral, Vector3(0, -0.45, 0))
		LowPoly.merge_children(car, false)
	_no_shadow(track)
	var spin := create_tween().set_loops()
	spin.tween_property(orbit, "rotation:y", -TAU, 70.0).from(0.0)
	# 날아다니는 비행정: 납작한 몸통 + 짧은 날개 + 뒤쪽 푸른 불빛. 서로 다른 높이와 빠르기로 돈다
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 7:
		var o := Node3D.new()
		o.rotation.y = rng.randf() * TAU
		add_child(o)
		var ship := Node3D.new()
		var r := rng.randf_range(34.0, 56.0)
		var y := rng.randf_range(8.0, 26.0)
		ship.position = Vector3(r, y, 0)
		var dir := 1.0 if i % 2 == 0 else -1.0
		ship.rotation.y = PI if dir > 0 else 0.0   # 앞머리(-z)가 도는 쪽을 바라본다
		o.add_child(ship)
		var body_m: Material = _mats.white if i % 3 != 0 else _mats.coral
		_round_part(ship, LowPoly.rounded_box(Vector3(1.1, 0.6, 3.0), 0.28), body_m, Vector3.ZERO)
		LowPoly.part(ship, LowPoly.box(Vector3(3.2, 0.1, 0.9)), _mats.white2, Vector3(0, -0.05, 0.4))
		LowPoly.part(ship, LowPoly.box(Vector3(0.8, 0.3, 0.9)), _mats.glass, Vector3(0, 0.3, -0.6))
		var jet := LowPoly.part(ship, LowPoly.cyl(0.26, 0.2, 0.3, 10), _mats.tech_glow, Vector3(0, 0, 1.6), Vector3(90, 0, 0))
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		LowPoly.merge_children(ship, false)
		_no_shadow(ship)
		var period := rng.randf_range(26.0, 44.0)
		var turn := create_tween().set_loops()
		turn.tween_property(o, "rotation:y", o.rotation.y - TAU * dir, period).from(o.rotation.y)
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(ship, "position:y", y + 1.5, 3.0 + i * 0.4)
		bob.tween_property(ship, "position:y", y, 3.0 + i * 0.4)
	# 떠 있는 작은 착륙장 셋 (밑에 빛나는 뜨는 장치, 위에 서 있는 비행정)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var pad := Node3D.new()
		pad.position = Vector3(cos(a) * 44.0, -3.0 + i * 4.0, sin(a) * 44.0)
		add_child(pad)
		LowPoly.part(pad, LowPoly.cyl(4.2, 3.2, 0.8, 16), _mats.white, Vector3.ZERO)
		LowPoly.part(pad, LowPoly.cyl(4.3, 4.3, 0.12, 16), _mats.tech_glow, Vector3(0, 0.36, 0))
		LowPoly.part(pad, LowPoly.cyl(1.4, 0.6, 1.4, 12), _mats.metal, Vector3(0, -1.1, 0))
		LowPoly.part(pad, LowPoly.cyl(0.7, 0.7, 0.2, 12), _mats.tech_glow, Vector3(0, -1.85, 0))
		_round_part(pad, LowPoly.rounded_box(Vector3(1.4, 0.8, 3.4), 0.34), _mats.coral if i == 1 else _mats.white2, Vector3(0.6, 0.85, 0), Vector3(0, 30 * i, 0))
		LowPoly.merge_children(pad, false)
		_no_shadow(pad)
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(pad, "position:y", pad.position.y + 1.0, 4.5 + i * 0.6)
		bob.tween_property(pad, "position:y", pad.position.y, 4.5 + i * 0.6)


# ---------------- 설산 사원 풍경 ----------------

const CLOUD_SEA_Y := -22.0


## 눈 덮인 봉우리 하나: 바위 몸통 + 위쪽을 덮은 눈 고깔. parent 에 붙이고 합치는 건 부르는 쪽이 한다.
func _peak(parent: Node3D, p: Vector3, r: float, h: float, seed_v: int, rock: Material, snow: Material) -> void:
	var sides := 6 + seed_v % 3
	LowPoly.part(parent, LowPoly.cyl(r * 0.08, r, h, sides, 3), rock, p + Vector3.UP * (h * 0.5), Vector3(0, seed_v * 23, 0), r * 0.06, seed_v)
	var cap_h := h * 0.42
	LowPoly.part(parent, LowPoly.cyl(r * 0.09, r * 0.46, cap_h, sides, 2), snow, p + Vector3.UP * (h - cap_h * 0.5 + 0.2),
			Vector3(0, seed_v * 23, 0), r * 0.025, seed_v + 500)


## 눈 쌓인 전나무 (줄기 + 세 겹 잎 + 잎 끝의 눈)
func _pine(parent: Node3D, p: Vector3, sc: float, seed_v: int, bark: Material, needles: Material, snow: Material) -> void:
	var paint := {"bark": (bark as StandardMaterial3D).albedo_color, "leaves": (needles as StandardMaterial3D).albedo_color,
			"snow": (snow as StandardMaterial3D).albedo_color}
	_flora_at(parent).add_h("pine_%d_snow" % (1 + seed_v % 4), p, seed_v * 0.9, 3.6 * sc, 1.0, paint)


## 설산 사원: 구름바다 위로 솟은 눈 봉우리들. 가까운 바위 봉우리 하나에는 작은 사원과 전나무,
## 멀리는 겹겹이 선 큰 설산. 발밑으로는 하얀 구름바다가 깔려 있다. 충돌 없음.
func _build_peaks() -> void:
	var rock := LowPoly.mat(_pal.rock, 0.95)
	var rock_far := [LowPoly.mat(Color(0.52, 0.56, 0.68), 0.95), LowPoly.mat(Color(0.60, 0.64, 0.76), 0.95)]
	var snow: Material = _mats.snow
	var snow_far := LowPoly.mat(Color(0.90, 0.93, 1.0), 0.8)
	var cloud := LowPoly.mat(Color(0.97, 0.98, 1.0), 0.95)
	var needles := LowPoly.mat(Color(0.16, 0.32, 0.26), 0.9)
	var bark := LowPoly.mat(Color(0.34, 0.25, 0.20), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var scenery := Node3D.new()
	add_child(scenery)
	# 발밑 구름바다: 넓은 판 + 뭉게뭉게 솟은 덩어리
	var sea := LowPoly.part(scenery, LowPoly.cyl(320, 320, 0.2, 24), cloud, Vector3(0, CLOUD_SEA_Y, 0))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(30.0, 150.0)
		var w := rng.randf_range(4.0, 11.0)
		var puff := LowPoly.part(scenery, LowPoly.sphere(w, 8, 5), cloud,
				Vector3(cos(a) * r, CLOUD_SEA_Y + rng.randf_range(-1.0, 1.5), sin(a) * r), Vector3.ZERO, 0.4, i + 300)
		puff.scale = Vector3(1.6, 0.45, 1.2)
	# 멀리 겹겹이 선 큰 설산
	for i in 18:
		var a := TAU * i / 18.0 + rng.randf_range(-0.12, 0.12)
		var r := rng.randf_range(150.0, 210.0)
		var h := rng.randf_range(55.0, 95.0)
		_peak(scenery, Vector3(cos(a) * r, CLOUD_SEA_Y - 8.0, sin(a) * r), rng.randf_range(28.0, 42.0), h, i,
				rock_far[i % 2], snow_far)
	# 가까운 바위 봉우리 (구름 위로 경기장보다 조금 낮게 또는 높게)
	var temple_at := -1
	for i in 6:
		var a := TAU * i / 6.0 + 0.3 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(50.0, 72.0)
		var h := rng.randf_range(24.0, 44.0)
		var base := Vector3(cos(a) * r, CLOUD_SEA_Y - 4.0, sin(a) * r)
		var w := rng.randf_range(7.0, 11.0)
		_peak(scenery, base, w, h, i + 40, rock, snow)
		# 봉우리 둘레 전나무
		for k in 5:
			var ta := rng.randf() * TAU
			var tr := w * rng.randf_range(0.45, 0.8)
			var ty := h * (1.0 - tr / w) * 0.95
			_pine(scenery, base + Vector3(cos(ta) * tr, ty - 0.6, sin(ta) * tr), rng.randf_range(1.6, 2.6), i * 7 + k, bark, needles, snow)
		if temple_at < 0 and h < 34.0:
			temple_at = i
			_temple(scenery, base + Vector3.UP * (h * 0.62), a)
	if temple_at < 0:
		_temple(scenery, Vector3(cos(0.3) * 60.0, -8.0, sin(0.3) * 60.0), 0.3)
	_flush_flora()
	LowPoly.merge_static(scenery)


## 봉우리에 얹힌 작은 사원: 돌 단, 붉은 기둥, 두 겹 검푸른 지붕(눈 덮임), 빛나는 창
func _temple(parent: Node3D, p: Vector3, face_a: float) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = -face_a + PI * 0.5
	t.scale = Vector3.ONE * 1.6
	parent.add_child(t)
	LowPoly.part(t, LowPoly.box(Vector3(9.0, 1.4, 7.0)), _mats.stone2, Vector3(0, 0.7, 0), Vector3.ZERO, 0.04, 3)
	LowPoly.part(t, LowPoly.box(Vector3(6.6, 3.0, 4.6)), _mats.paper, Vector3(0, 2.9, 0))
	for sx in [-3.2, -1.1, 1.1, 3.2]:
		for sz in [-2.2, 2.2]:
			LowPoly.part(t, LowPoly.cyl(0.18, 0.2, 3.2, 8), _mats.coral, Vector3(sx, 3.0, sz))
	for sx in [-2.2, 0.0, 2.2]:
		LowPoly.part(t, LowPoly.box(Vector3(1.2, 1.4, 0.1)), _mats.glow, Vector3(sx, 2.9, 2.32))
	for k in 2:
		var w := 9.0 - k * 2.6
		var y := 4.7 + k * 1.9
		LowPoly.part(t, LowPoly.prism(Vector3(w, 1.5, w * 0.8)), _mats.navy, Vector3(0, y, 0))
		LowPoly.part(t, LowPoly.prism(Vector3(w * 0.86, 0.9, w * 0.62)), _mats.snow, Vector3(0, y + 0.5, 0))
		if k == 0:
			LowPoly.part(t, LowPoly.box(Vector3(4.2, 1.0, 3.0)), _mats.paper, Vector3(0, 6.0, 0))
	LowPoly.part(t, LowPoly.sphere(0.35, 8, 5), _mats.gold, Vector3(0, 9.0, 0))


## 설산 하늘: 천천히 내리는 눈송이 (경기장 위를 덮는 한 덩어리 입자), 멀리 맴도는 새 두 마리. 충돌 없음.
func _build_snowfall() -> void:
	var flakes := CPUParticles3D.new()
	flakes.name = "Snowfall"
	flakes.amount = 900
	flakes.lifetime = 16.0
	flakes.preprocess = 16.0
	flakes.local_coords = false
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(40, 1, 40)
	flakes.position = Vector3(0, 22, 0)
	flakes.direction = Vector3(0.25, -1, 0.1)
	flakes.spread = 12.0
	flakes.initial_velocity_min = 1.1
	flakes.initial_velocity_max = 1.8
	flakes.gravity = Vector3(0, -0.15, 0)
	flakes.scale_amount_min = 0.6
	flakes.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	flakes.mesh = q
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flakes.visibility_aabb = AABB(Vector3(-45, -40, -45), Vector3(90, 70, 90))
	add_child(flakes)
	# 멀리 맴도는 큰 새 (날개 두 장 + 몸)
	var dark := LowPoly.mat(Color(0.20, 0.20, 0.26), 0.9)
	for i in 2:
		var orbit := Node3D.new()
		orbit.rotation.y = i * PI
		orbit.position.y = 16.0 + i * 5.0
		add_child(orbit)
		var bird := Node3D.new()
		bird.position = Vector3(44.0 + i * 10.0, 0, 0)
		bird.rotation = Vector3(0, PI if i == 0 else 0.0, deg_to_rad(-12.0 if i == 0 else 12.0))
		orbit.add_child(bird)
		LowPoly.part(bird, LowPoly.box(Vector3(0.35, 0.3, 1.3)), dark, Vector3.ZERO)
		for sx in [-1.0, 1.0]:
			LowPoly.part(bird, LowPoly.prism(Vector3(2.4, 0.08, 0.9)), dark, Vector3(sx * 1.2, 0.05, 0.1), Vector3(0, 0, sx * 6.0))
		LowPoly.merge_children(bird, false)
		var spin := create_tween().set_loops()
		var dir := 1.0 if i == 0 else -1.0
		spin.tween_property(orbit, "rotation:y", orbit.rotation.y + TAU * dir, 70.0 + i * 15.0)
		spin.tween_callback(func(): orbit.rotation.y -= TAU * dir)


# ---------------- 노을 정원 풍경 ----------------

const LAKE_Y := -16.0


## 꽃나무 한 그루 (줄기 + 분홍 꽃 덩어리 셋). parent 에 붙이고 합치는 건 부르는 쪽이 한다.
func _blossom_tree(parent: Node3D, p: Vector3, sc: float, seed_v: int, bark: Material, petals: Array) -> void:
	var paint := {"bark": (bark as StandardMaterial3D).albedo_color,
			"leaves": (petals[seed_v % petals.size()] as StandardMaterial3D).albedo_color}
	_flora_at(parent).add_h(TREES[seed_v % 2], p - Vector3.UP * 0.1, seed_v * 0.7, 4.0 * sc, 1.0, paint)


## 풍경 나무 모음 (부모마다 하나). 다 놓은 뒤 _flush_flora 로 그린다
func _flora_at(parent: Node3D) -> Nature.Batch:
	if not _flora.has(parent):
		_flora[parent] = Nature.Batch.new(parent, {})
	return _flora[parent]


func _flush_flora() -> void:
	for b in _flora.values():
		(b as Nature.Batch).done()
	_flora.clear()


## 노을 정원: 해 질 녘 잔잔한 호수 한가운데 솟은 절벽 위 정원.
## 둘레에는 꽃나무가 핀 작은 섬들과 바위 기둥, 멀리 보랏빛 산이 겹겹이 있다. 충돌 없음.
func _build_lake() -> void:
	var water := LowPoly.mat(Color(0.56, 0.66, 0.86), 0.08, 0.15)   # 하늘빛이 비친 물
	var water_deep := LowPoly.mat(Color(0.38, 0.46, 0.72), 0.12, 0.1)
	var bark := LowPoly.mat(Color(0.40, 0.28, 0.26), 0.95)
	var moss := LowPoly.mat(Color(0.55, 0.66, 0.48), 0.95)
	var petals := [LowPoly.mat(Color(0.98, 0.70, 0.78), 0.9), LowPoly.mat(Color(1.0, 0.86, 0.88), 0.9), LowPoly.mat(Color(0.93, 0.55, 0.66), 0.9)]
	var far := [LowPoly.mat(Color(0.50, 0.50, 0.72), 0.95), LowPoly.mat(Color(0.60, 0.58, 0.78), 0.95), LowPoly.mat(Color(0.43, 0.43, 0.66), 0.95)]
	var lake := LowPoly.part(self, LowPoly.cyl(300, 300, 0.2, 24), water, Vector3(0, LAKE_Y, 0))
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 경기장 절벽 둘레의 짙은 물 (물이 깊어 보이게)
	var deep := LowPoly.part(self, LowPoly.cyl(30, 30, 0.2, 16), water_deep, Vector3(0, LAKE_Y + 0.03, 0))
	deep.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var scenery := Node3D.new()
	add_child(scenery)
	# 멀리 겹겹이 선 산 (가까울수록 진하게)
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(140.0, 190.0)
		var h := rng.randf_range(28.0, 62.0)
		var m: Material = far[i % far.size()]
		LowPoly.part(scenery, LowPoly.cyl(rng.randf_range(2.0, 6.0), rng.randf_range(26.0, 40.0), h, 6, 2), m,
				Vector3(cos(a) * r, LAKE_Y + h * 0.5 - 1.0, sin(a) * r), Vector3.ZERO, 1.2, i)
	# 바위 기둥 몇 개 (꼭대기에 꽃나무)
	for i in 6:
		var a := TAU * i / 6.0 + 0.5 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(48.0, 70.0)
		var h := rng.randf_range(16.0, 26.0)
		var p := Vector3(cos(a) * r, LAKE_Y + h * 0.5, sin(a) * r)
		LowPoly.part(scenery, LowPoly.cyl(rng.randf_range(3.0, 5.0), rng.randf_range(5.0, 7.0), h, 7, 2), _mats.rock, p, Vector3.ZERO, 0.6, i + 20)
		LowPoly.part(scenery, LowPoly.cyl(rng.randf_range(3.2, 5.2), rng.randf_range(3.0, 5.0), 1.0, 7), moss, p + Vector3.UP * (h * 0.5 + 0.3), Vector3.ZERO, 0.3, i + 60)
		_blossom_tree(scenery, p + Vector3.UP * (h * 0.5 + 0.7), rng.randf_range(1.6, 2.2), i, bark, petals)
	# 물 위의 작은 섬: 풀 덮인 돌 + 꽃나무 한두 그루
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(36.0, 110.0)
		var p := Vector3(cos(a) * r, LAKE_Y, sin(a) * r)
		var w := rng.randf_range(2.5, 6.0)
		LowPoly.part(scenery, LowPoly.cyl(w * 0.8, w, 1.4, 7), _mats.rock, p + Vector3.UP * 0.3, Vector3.ZERO, 0.3, i + 80)
		LowPoly.part(scenery, LowPoly.cyl(w * 0.75, w * 0.85, 0.4, 7), moss, p + Vector3.UP * 1.1, Vector3.ZERO, 0.15, i + 120)
		for k in (1 if w < 4.0 else 2):
			_blossom_tree(scenery, p + Vector3(k * w * 0.4, 1.3, -k * w * 0.2), rng.randf_range(1.2, 1.9), i * 3 + k, bark, petals)
		# 섬 가장자리 바위와 꽃덤불
		_flora_at(scenery).add(ROCKS[i % ROCKS.size()], p + Vector3(-w * 0.7, 0.9, w * 0.3), i * 1.7, rng.randf_range(1.2, 2.0), 1.0, {"rock": _pal.rock})
		_flora_at(scenery).add("bush_flowers_%d" % (1 + i % 2), p + Vector3(w * 0.2, 1.25, w * 0.45), i * 0.9, 1.5, 1.0,
				{"leaves": (moss as StandardMaterial3D).albedo_color.darkened(0.15)})
	_flush_flora()
	LowPoly.merge_static(scenery)


## 노을 정원 하늘: 둥실 떠오르는 종이 등불 (안에서 빛난다), 꽃나무 바위섬 셋. 충돌 없음.
func _build_lanterns() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.78, 0.52)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.62, 0.32)
	glow.emission_energy_multiplier = 1.6
	glow.roughness = 0.7
	var cap := LowPoly.mat(_pal.navy, 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf_range(-0.15, 0.15)
		var r := rng.randf_range(32.0, 54.0)
		var l := Node3D.new()
		l.position = Vector3(cos(a) * r, rng.randf_range(-4.0, 14.0), sin(a) * r)
		add_child(l)
		var sc := rng.randf_range(0.9, 1.5)
		var body := LowPoly.part(l, LowPoly.cyl(0.55 * sc, 0.45 * sc, 1.1 * sc, 8), glow, Vector3.ZERO)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		LowPoly.part(l, LowPoly.cyl(0.35 * sc, 0.58 * sc, 0.12 * sc, 8), cap, Vector3(0, 0.6 * sc, 0))
		LowPoly.part(l, LowPoly.cyl(0.5 * sc, 0.4 * sc, 0.1 * sc, 8), cap, Vector3(0, -0.58 * sc, 0))
		LowPoly.merge_children(l, false)
		# 천천히 떠오르고 가라앉는다
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(l, "position:y", l.position.y + rng.randf_range(1.5, 3.0), rng.randf_range(4.0, 7.0))
		bob.tween_property(l, "position:y", l.position.y, rng.randf_range(4.0, 7.0))
	if ForestKit.ok(_mats):
		return   # 노을 숲은 떠 있는 꽃나무 섬 대신 둘레의 고목 숲 (ForestKit.backdrop)
	var bark := LowPoly.mat(Color(0.40, 0.28, 0.26), 0.95)
	var moss := LowPoly.mat(Color(0.58, 0.70, 0.50), 0.95)
	var petals := [LowPoly.mat(Color(0.98, 0.70, 0.78), 0.9), LowPoly.mat(Color(1.0, 0.86, 0.88), 0.9)]
	for i in 3:
		var a := TAU * i / 3.0 + 1.1
		var isl := Node3D.new()
		isl.position = Vector3(cos(a) * 40.0, 4.0 + i * 3.0, sin(a) * 40.0)
		add_child(isl)
		var w := 3.5 + i
		LowPoly.part(isl, LowPoly.cyl(w, 0.4, w * 1.6, 7, 2), _mats.rock, Vector3(0, -w * 0.8, 0), Vector3.ZERO, 0.35, i + 30)
		LowPoly.part(isl, LowPoly.cyl(w + 0.15, w, 0.5, 7), moss, Vector3(0, 0.2, 0), Vector3.ZERO, 0.12, i + 40)
		_blossom_tree(isl, Vector3(w * 0.25, 0.4, 0), 1.3, i, bark, petals)
		LowPoly.merge_children(isl, true)
		_flush_flora()
		var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		bob.tween_property(isl, "position:y", isl.position.y + 1.2, 4.0 + i * 0.7)
		bob.tween_property(isl, "position:y", isl.position.y, 4.0 + i * 0.7)


func _hill_height(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	var hill := clampf((d - 40.0) / 80.0, 0.0, 1.0)
	return VALLEY_Y + (sin(x * 0.07) * cos(z * 0.06) * 3.0 + sin(x * 0.03 + z * 0.025) * 5.0) * (0.3 + hill) + hill * hill * 26.0


func _bumpy_ground(src: PlaneMesh) -> ArrayMesh:
	var arrays := src.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		v.y = _hill_height(v.x, v.z)
		verts[i] = v
	arrays[Mesh.ARRAY_VERTEX] = verts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return LowPoly.flat(am)


# ---------------- 아이템 자리, 다시 서는 자리 ----------------

## 지금 아이템이 생길 수 있는 높은 자리들: [{"id", "pos", "ring", "name"}]
func pickup_spots() -> Array:
	if spire:
		return spire.pickup_spots()
	var out := []
	for b in _lay.blocks:
		if not b.has("pickup"):
			continue
		var ring := block_ring(b)
		if ring > alive_ring:
			continue
		if breakables.has(b.id) and (breakables[b.id] as BreakablePillar).is_broken():
			continue
		var pos := Vector3(b.c.x, b.base + b.h, b.c.y)
		if b.id == "west_house":
			pos += _rot3(Vector3(0, 0, -2.5), _lay.turn)
		else:
			# 위에 다른 것(탑)이 얹혀 있으면 그것과 먼 빈 지붕 쪽에 둔다
			for o in _lay.blocks:
				if o.get("on", "") == b.id:
					var away: Vector2 = (b.c - o.c).normalized() * minf(b.s.x, b.s.y) * 0.5
					pos += Vector3(away.x, 0, away.y)
		out.append({"id": b.id, "pos": pos, "ring": ring, "name": b.pickup})
	return out


## 낭떠러지에 떨어진 몸이 다시 설 자리: 다른 사람에게서 가장 먼 곳
func safe_spawn(me: Node3D) -> Vector3:
	if spawn_rule.is_valid():
		return spawn_rule.call(me)
	if spire:
		return spire.perch(me.global_position) + Vector3.UP * 0.1
	var best := _lay.safe_spots[0] as Vector3
	var best_d := -1.0
	for s in _lay.safe_spots:
		var d := 99.0
		for f in fighters:
			if is_instance_valid(f) and f != me:
				d = minf(d, (f as Node3D).global_position.distance_to(s))
		if d > best_d:
			best_d = d
			best = s
	return best


## 발밑이 얼마나 미끄럽지 않은가 (1 보통, 얼음 연못 위는 ICE_GRIP). 무너진 고리의 얼음은 없다.
func grip(p: Vector3) -> float:
	if p.y > 0.4 or _lay.get("ice", []).is_empty():
		return 1.0
	var q := Vector2(p.x, p.z)
	for r in _lay.ice:
		if (r as Rect2).has_point(q) and ring_at(p) <= alive_ring:
			return ICE_GRIP
	return 1.0


## 얼음 연못: 바닥 위 얇은 푸른 얼음판 + 하얀 가장자리 + 금 간 줄무늬 (충돌 없음, 미끄러움은 grip)
func _build_ice() -> void:
	var ice_m := LowPoly.mat(Color(0.70, 0.86, 0.98), 0.06, 0.1)
	var crack := LowPoly.mat(Color(0.92, 0.97, 1.0), 0.4)
	for r in _lay.get("ice", []):
		var rect: Rect2 = r
		var c := rect.get_center()
		_cur = _rings[ring_at(Vector3(c.x, 0, c.y))]
		var slab := _part(LowPoly.box(Vector3(rect.size.x, 0.04, rect.size.y)), ice_m, Vector3(c.x, 0.03, c.y))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sx in [-1.0, 1.0]:
			_part(LowPoly.box(Vector3(0.3, 0.1, rect.size.y + 0.3)), _mats.snow, Vector3(c.x + sx * rect.size.x * 0.5, 0.05, c.y))
			_part(LowPoly.box(Vector3(rect.size.x, 0.1, 0.3)), _mats.snow, Vector3(c.x, 0.05, c.y + sx * rect.size.y * 0.5))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(c.x * 13 + c.y * 7))
		for k in 5:
			var a := rng.randf() * PI
			var ln := rng.randf_range(1.2, 2.6)
			var off := Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.2, 1.2))
			_part(LowPoly.box(Vector3(ln, 0.012, 0.05)), crack, Vector3(c.x, 0.056, c.y) + off, Vector3(0, rad_to_deg(a), 0))


## 이 위치가 곧 무너지거나 이미 무너진 바닥인가
func is_doomed(p: Vector3) -> bool:
	return ring_at(p) > alive_ring


## 짚라인 중간: 발 위치에서 손이 닿는 줄이 있으면 [줄, 위치, 방향], 없으면 [].
## 방향은 바라보는 쪽 look 에 가까운 쪽 (양방향)
func zipline_near(feet: Vector3, look: Vector3, skip: Zipline = null) -> Array:
	for z in ziplines:
		# 무너져 사라진 줄은 건너뛴다 (사라진 뒤에 부르면 게임이 멈출 수 있다)
		if not is_instance_valid(z) or z == skip:
			continue
		var s := z.side_for(look)
		var t := z.grab_t(feet, s)
		if t >= 0.0:
			return [z, t, s]
	return []


## 짚라인 끝: 끝 아래에 서 있으면 [줄, 위치, 방향] (F 로 타기), 없으면 []
func zipline_end(feet: Vector3) -> Array:
	for z in ziplines:
		if not is_instance_valid(z):
			continue
		var e := z.end_near(feet)
		if not e.is_empty():
			return [z, e[0], e[1]]
	return []


# ---------------- 길찾기 ----------------

func _add_node(p: Vector3, area: String, ring: int = -1) -> int:
	var id := _node_pos.size()
	_node_pos.append(p)
	_node_area.append(area)
	if ring < 0:
		ring = ring_at(p) if area == "ground" else block_ring(_blocks[area]) if _blocks.has(area) else ring_at(p)
	_node_ring.append(ring)
	_astar_climb.add_point(id, p)
	_astar_walk.add_point(id, p)
	return id


func _link(a: int, b: int, kind: String, both_ways: bool = true, ref: int = -1) -> void:
	if kind != "climb":
		_astar_walk.connect_points(a, b, false)
	_astar_climb.connect_points(a, b, false)
	_edge_kind["%d>%d" % [a, b]] = kind
	if ref >= 0:
		_edge_ref["%d>%d" % [a, b]] = ref
	if both_ways:
		var back := kind
		if kind == "climb" or kind == "jump":
			back = "drop"
		_astar_walk.connect_points(b, a, false)
		_astar_climb.connect_points(b, a, false)
		_edge_kind["%d>%d" % [b, a]] = back
		if ref >= 0:
			_edge_ref["%d>%d" % [b, a]] = ref


func _blocked(p: Vector2, margin: float) -> bool:
	if absf(p.x) > edge_half - margin or absf(p.y) > edge_half - margin:
		return true
	if not _lay.floors.is_empty():
		for o in [Vector2.ZERO, Vector2(margin, 0), Vector2(-margin, 0), Vector2(0, margin), Vector2(0, -margin)]:
			if not on_floor_rect(p + o):
				return true
	for r in _obstacles:
		if (r as Rect2).grow(margin).has_point(p):
			return true
	return false


func _top_y(b: Dictionary) -> float:
	return b.base + b.h


func _build_nav() -> void:
	# 1) 바닥 격자
	var n := int(ceil(edge_half * 2.0 / GRID))
	var grid := {}
	for ix in n:
		for iz in n:
			# 돌리거나 뒤집은 경기장은 격자도 같이 돌린다 (하늘 경기장과 똑같은 길목이 되게)
			var p := _xf2(Vector2(-edge_half + GRID * (ix + 0.5), -edge_half + GRID * (iz + 0.5)))
			if _blocked(p, 0.9):
				continue
			grid[Vector2i(ix, iz)] = _add_node(Vector3(p.x, 0, p.y), "ground")
	for key in grid:
		for off in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			var other: Vector2i = key + off
			if not grid.has(other):
				continue
			var a: Vector3 = _node_pos[grid[key]]
			var b: Vector3 = _node_pos[grid[other]]
			var clear := true
			for t in [0.25, 0.5, 0.75]:
				var q := Vector2(lerpf(a.x, b.x, t), lerpf(a.z, b.z, t))
				if _blocked(q, 0.5):
					clear = false
			if clear:
				_link(grid[key], grid[other], "walk")

	# 2) 구조물 위
	var tops := {}
	for b in _lay.blocks:
		if b.style == "runwall":
			continue
		var ids := []
		var cnt := Vector2i(maxi(1, int(b.s.x / 2.2)), maxi(1, int(b.s.y / 2.2)))
		for ix in cnt.x:
			for iz in cnt.y:
				var lx: float = b.c.x + (ix + 0.5 - cnt.x * 0.5) * (b.s.x - 1.2) / maxf(cnt.x, 1) if cnt.x > 1 else b.c.x
				var lz: float = b.c.y + (iz + 0.5 - cnt.y * 0.5) * (b.s.y - 1.2) / maxf(cnt.y, 1) if cnt.y > 1 else b.c.y
				var p := Vector3(lx, _top_y(b), lz)
				if _covered_by_other(p, b.id):
					continue
				ids.append(_add_node(p, b.id))
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				if _node_pos[ids[i]].distance_to(_node_pos[ids[j]]) < 3.6:
					_link(ids[i], ids[j], "walk")
		tops[b.id] = ids

	# 3) 구조물 옆면: 낮으면 점프, 높으면 벽 타기. 위에서 아래로는 뛰어내리기.
	#    떠 있는 다리는 밑에서 오를 수 없고 뛰어내리기만 한다.
	for b in _lay.blocks:
		if b.style == "runwall":
			continue
		var top_y: float = _top_y(b)
		var base_area: String = b.get("on", "ground")
		var height: float = b.h
		var floating: bool = b.get("float", false)
		for f in 4:
			var normal := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)][f] as Vector2
			var along := Vector2(-normal.y, normal.x)
			var half_n: float = (b.s.x if normal.x != 0.0 else b.s.y) * 0.5
			var half_a: float = (b.s.y if normal.x != 0.0 else b.s.x) * 0.5
			var count := maxi(1, int(half_a * 2.0 / 4.0))
			for k in count:
				var t := (k + 0.5) / count * 2.0 - 1.0
				var off_a := along * t * (half_a - 0.8)
				var out2: Vector2 = b.c + normal * (half_n + 1.0) + off_a
				var in2: Vector2 = b.c + normal * (half_n - 0.7) + off_a
				var top_p := Vector3(in2.x, top_y, in2.y)
				if _covered_by_other(top_p, b.id):
					continue
				# 벽을 타는 줄 위에 다른 구조물(다리 끝 등)이 걸쳐 있으면 머리가 막혀 못 오른다
				if not floating and height > 1.3 and _overhang(b.c + normal * (half_n + 0.4) + off_a, float(b.base), top_y, b.id):
					continue
				var base_id := -1
				if base_area == "ground":
					if _blocked(out2, 0.5):
						continue
					base_id = _add_node(Vector3(out2.x, 0, out2.y), "ground")
					_connect_nearest(base_id, "ground", 3.6, 3)
					if _astar_walk.get_point_connections(base_id).is_empty():
						_connect_clear(base_id, 5.2)   # 좁은 틈: 조금 더 멀리, 막히지 않은 쪽으로 잇는다
				else:
					var below: Dictionary = _blocks[base_area]
					var r := Rect2(below.c - below.s * 0.5, below.s).grow(-0.4)
					if not r.has_point(out2):
						continue
					base_id = _add_node(Vector3(out2.x, _top_y(below), out2.y), base_area)
					_connect_nearest(base_id, base_area, 3.6, 3)
				var top_id := _add_node(top_p, b.id)
				_connect_nearest(top_id, b.id, 3.6, 3)
				if floating:
					_link(top_id, base_id, "drop", false)
				else:
					_link(base_id, top_id, "jump" if height <= 1.3 else "climb")

	# 4) 계단과 경사로
	for r in _lay.ramps:
		var from: Vector3 = r.from
		var to: Vector3 = r.to
		var flat := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		var ring := ring_at(from)
		var bottom := _add_node(from - flat * 0.9, "ground", ring)
		_connect_nearest(bottom, "ground", 3.6, 3)
		var mid := _add_node((from + to) * 0.5, "ramp", ring)
		var top := _add_node(to + flat * 0.8, r.top)
		_connect_nearest(top, r.top, 3.6, 3)
		_link(bottom, mid, "walk")
		_link(mid, top, "walk")

	# 5) 발판끼리 점프
	for pair in _lay.jump_links:
		var best_j := [tops[pair[0]][0], tops[pair[1]][0]]
		var best_jd := INF
		for ia in tops[pair[0]]:
			for ib in tops[pair[1]]:
				var d := _node_pos[ia].distance_to(_node_pos[ib])
				if d < best_jd:
					best_jd = d
					best_j = [ia, ib]
		_link(best_j[0], best_j[1], "jump")

	# 6) 다리와 기둥 꼭대기를 잇는다 (가장 가까운 점끼리)
	for pair in _lay.top_links:
		var best := [-1, -1]
		var best_d := INF
		for ia in tops[pair[0]]:
			for ib in tops[pair[1]]:
				var d := _node_pos[ia].distance_to(_node_pos[ib])
				if d < best_d:
					best_d = d
					best = [ia, ib]
		if best[0] >= 0:
			_link(best[0], best[1], "walk")

	# 7) 오르내리는 발판: 바닥 점 ↔ 위 점
	for i in _lay.lifts.size():
		var l: Dictionary = _lay.lifts[i]
		var c: Vector2 = l.c
		var low := _add_node(Vector3(c.x, 0.0, c.y), "ground", 0)
		_connect_nearest(low, "ground", 3.4, 4)
		var high := _add_node(Vector3(c.x, l.top, c.y), "lift_top", 0)
		_connect_nearest(high, l.reach, 3.4, 2)
		_link(low, high, "lift", true, i)
		# 발판은 내려올 때까지 기다려야 해서 실제로는 오래 걸린다: 벽을 탈 수 있으면 타는 쪽을 고르게 비싸게 친다
		_astar_climb.set_point_weight_scale(high, 3.0)

	# 8) 바람 발판: 발판 위 점 → 내려앉는 곳 (한쪽으로만)
	for i in _lay.pads.size():
		var pd: Dictionary = _lay.pads[i]
		var c: Vector2 = pd.c
		var on_pad := _add_node(Vector3(c.x, 0.0, c.y), "ground")
		_connect_nearest(on_pad, "ground", 3.6, 3)
		var land := _nearest_in_area(pd.to, pd.area)
		if land >= 0:
			_link(on_pad, land, "launch", false, i)

	# 9) 짚라인: 두 끝 구조물 위를 양쪽으로 잇는다 (올라가는 쪽도 탄다)
	for i in _lay.ziplines.size():
		var z: Dictionary = _lay.ziplines[i]
		var start := _nearest_in_area(Vector3(z.a.x, z.a.y - Zipline.HANG, z.a.z), z.from)
		var end := _nearest_in_area(Vector3(z.b.x, z.b.y - Zipline.HANG, z.b.z), z.to)
		if start >= 0 and end >= 0:
			_link(start, end, "zip", true, i)

	if rail:
		rail.build_nav()    # 옆 선로 화물차로 건너뛰는 길
	if clock:
		clock.build_nav()   # 시곗바늘 다리·종 계단 (종이 울릴 때마다 길이 바뀐다)
	ride_map = RideMap.build(self)   # AI 가 탈 움직이는 장치의 시간표 (scripts/arena/ride_map.gd)


## 길찾기 점들을 켜고 끈다 (시계탑: 종이 울리면 길이 바뀐다)
func set_nodes_enabled(ids: Array, on: bool) -> void:
	for i in ids:
		var off := not on or _node_ring[i] > alive_ring
		_astar_climb.set_point_disabled(i, off)
		_astar_walk.set_point_disabled(i, off)


func _nearest_in_area(p: Vector3, area: String) -> int:
	var best := -1
	var best_d := INF
	for i in _node_pos.size():
		if _node_area[i] != area:
			continue
		var d := _node_pos[i].distance_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


## 벽 바로 앞 (p) 의 높이 y0~y1 사이를 다른 구조물이 덮고 있나 (벽 타기 길을 막는지)
func _overhang(p: Vector2, y0: float, y1: float, self_id: String) -> bool:
	for o in _lay.blocks:
		if o.id == self_id:
			continue
		if float(o.base) > y0 + 0.5 and float(o.base) < y1 + 1.8:
			var r := Rect2(o.c - o.s * 0.5, o.s).grow(0.45)
			if r.has_point(p):
				return true
	return false


func _covered_by_other(p: Vector3, self_id: String) -> bool:
	for o in _lay.blocks:
		if o.id == self_id:
			continue
		if o.get("on", "") == self_id or (o.base <= p.y + 0.01 and _top_y(o) > p.y + 0.01):
			var r := Rect2(o.c - o.s * 0.5, o.s).grow(0.5)
			if r.has_point(Vector2(p.x, p.z)):
				return true
	return false


func _connect_nearest(id: int, area: String, max_d: float, count: int) -> void:
	var p := _node_pos[id]
	var found := []
	for i in _node_pos.size():
		if i == id or _node_area[i] != area:
			continue
		var d := _node_pos[i].distance_to(p)
		if d <= max_d and (area != "ground" or walk_clear(p, _node_pos[i])):
			found.append([d, i])
	found.sort_custom(func(x, y): return x[0] < y[0])
	for k in mini(count, found.size()):
		_link(id, found[k][1], "walk")


## 바닥 점 id 를 max_d 안의 가장 가까운 바닥 점 둘과 잇는다. 가는 길이 구조물에 막히지 않는 것만.
func _connect_clear(id: int, max_d: float) -> void:
	var p := _node_pos[id]
	var found := []
	for i in _node_pos.size():
		if i == id or _node_area[i] != "ground":
			continue
		var q := _node_pos[i]
		var d := p.distance_to(q)
		if d > max_d:
			continue
		var clear := true
		for t in [0.2, 0.4, 0.6, 0.8]:
			if _blocked(Vector2(lerpf(p.x, q.x, t), lerpf(p.z, q.z, t)), 0.3):
				clear = false
		if clear:
			found.append([d, i])
	found.sort_custom(func(x, y): return x[0] < y[0])
	for k in mini(2, found.size()):
		_link(id, found[k][1], "walk")


## 어떤 위치에서 가장 가까운 길목 점. 높이 차이는 크게 따진다. 꺼진 점(무너질 곳)은 건너뛴다.
func nearest_node(p: Vector3) -> int:
	var best := -1
	var best_c := INF
	for i in _node_pos.size():
		if _astar_climb.is_point_disabled(i):
			continue
		var q := _node_pos[i]
		var dy := p.y - q.y
		var c := Vector2(p.x - q.x, p.z - q.z).length() + (absf(dy) * 3.0 if dy > -0.4 else 50.0)
		if c < best_c:
			best_c = c
			best = i
	return best


func area_of(p: Vector3) -> String:
	var i := nearest_node(p)
	return _node_area[i] if i >= 0 else "ground"


## from 에서 to 로 가는 길. [{"pos": Vector3, "kind": "walk"/"jump"/"climb"/"drop"/"lift"/"zip"/"launch", "ref": 번호}, ...]
func find_path(from: Vector3, to: Vector3, can_climb: bool) -> Array:
	var a := nearest_node(from)
	var b := nearest_node(to)
	if a < 0 or b < 0:
		return []
	var astar := _astar_climb if can_climb else _astar_walk
	var ids := astar.get_id_path(a, b)
	var out := []
	for i in ids.size():
		var kind := "walk"
		var ref := -1
		if i > 0:
			var key := "%d>%d" % [ids[i - 1], ids[i]]
			kind = _edge_kind.get(key, "walk")
			ref = _edge_ref.get(key, -1)
		out.append({"pos": _node_pos[ids[i]], "kind": kind, "ref": ref})
	return out


func node_count() -> int:
	return _node_pos.size()
