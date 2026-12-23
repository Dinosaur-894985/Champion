class_name Weapons
extends RefCounted
## 무기 표. 무기마다 같은 동작(MoveSet.MOVES)을 다르게 바꾸고, 필살기를 하나씩 가진다.
## 플레이어와 AI 가 같은 표를 쓴다. 숫자를 바꾸고 싶으면 이 파일만 고치면 된다.
##
## 무기 항목
##   name, desc          : 화면에 보이는 이름과 설명
##   time                : 모든 공격의 준비/휘두르기/회복 시간 배율 (작을수록 빠름)
##   damage, cost        : 피해, 기력 소모 배율
##   reach               : 닿는 거리에 더하는 값 (m)
##   lunge               : 휘두르며 내딛는 힘 배율
##   speed               : 이동 속도 배율
##   block_cost          : 이 무기로 막을 때 줄어드는 기력 배율 (작을수록 튼튼한 막기)
##   pressure            : 이 무기에 막힌 상대가 잃는 기력 배율 (클수록 막기를 잘 무너뜨림)
##   parry               : 튕겨내기 타이밍 여유 배율
##   armor               : true 면 공격을 준비하는 동안 가벼운 공격(움찔)에 끊기지 않는다 (맞교환)
##   (동작 표에 더 쓰는 칸) wide 판정 상자 폭, gust 바람(막아도 튕기지 않음, 날아오는 것을 되돌림), bash 방패로 막으며 치기,
##                         rush 휘두르는 동안 달려드는 빠르기, pull 맞으면 끌어오기, hook_away 물러나는 상대에게 피해 배율
##   moves               : 동작마다 따로 바꾸는 값. {"동작": {"키": 값}} 은 그 값으로 덮어쓰고,
##                         "키_mult" 는 곱한다. 예: {"thrust": {"reach_add": 0.6, "damage_mult": 1.3}}
##   special             : 필살기 (게이지가 다 차면 V)
##   ai                  : AI 가 이 무기를 들었을 때의 버릇
##                         range 좋아하는 거리 배율, heavy/grab/thrust 그 행동을 고를 가능성 배율

const ORDER := ["sword", "greatsword", "hammer", "daggers", "spear", "staff", "shuriken", "fists", "kusarigama", "bow", "pistol", "magic",
		"shield", "scythe", "fan"]

## 필살기 게이지: 이만큼 모이면 쓸 수 있다
const GAUGE_MAX := 100.0
## 게이지가 모이는 양
const GAUGE := {
	"dealt": 1.25,      # 준 피해 1 당
	"taken": 0.9,       # 받은 피해 1 당
	"parry": 18.0,      # 튕겨내기 성공
	"block": 3.0,       # 막기 성공
	"dodge": 14.0,      # 아슬한 회피
	"regen": 1.2,       # 가만히 있어도 초당 조금씩
}

# ---- 맨몸 격투 자세 ----
# 1인칭 주먹 [회전(도), 위치]: 주먹은 화면 오른쪽 아래가 기준. 왼손 동작은 거울처럼 왼쪽에 나온다.
const F_STRAIGHT := {"windup": [Vector3(10, 6, 0), Vector3(0.03, -0.03, 0.14)],
		"strike": [Vector3(-6, -4, -10), Vector3(-0.24, 0.12, -0.6)]}
const F_HOOK := {"windup": [Vector3(0, 35, 10), Vector3(0.15, 0.02, 0.05)],
		"mid": [Vector3(-5, 0, -45), Vector3(0.0, 0.12, -0.36)],
		"strike": [Vector3(-5, -45, -85), Vector3(-0.4, 0.1, -0.3)]}
const F_UPPER := {"windup": [Vector3(35, 0, 10), Vector3(0.02, -0.24, 0.06)],
		"strike": [Vector3(-70, 0, -15), Vector3(-0.16, 0.26, -0.42)]}
const F_ELBOW := {"windup": [Vector3(70, 0, -10), Vector3(0.02, 0.28, 0.12)],
		"strike": [Vector3(-30, 0, 10), Vector3(-0.14, -0.2, -0.38)]}
const F_ELBOW_DROP := {"windup": [Vector3(70, 0, -10), Vector3(0.02, 0.28, 0.12)],
		"strike": [Vector3(-40, 0, 10), Vector3(-0.14, -0.3, -0.3)]}
const F_TUCK := {"windup": [Vector3(12, 0, 10), Vector3(-0.03, 0.08, 0.08)],
		"strike": [Vector3(18, 0, 15), Vector3(-0.05, 0.12, 0.1)]}   # 발차기 동안 주먹은 얼굴 앞에
const F_GRAB := {"windup": [Vector3(-20, 30, 0), Vector3(0.0, 0.0, 0.06)],
		"strike": [Vector3(-35, 40, 0), Vector3(-0.12, 0.06, -0.42)]}
# 3인칭 몸 [어깨, 손목, 허리 비틀기, 숙이기]
## 원거리 무기(권총·수리검·활·마법)의 가까이 치기: 칼처럼 팔을 옆으로 쭉 펴지 않고, 팔꿈치를 굽혀 짧고 날카롭게
## (공격 방향은 칼과 같다: slash1 은 오른쪽에서, slash2 는 왼쪽에서 들어온다)
const B_CLOSE1 := {"windup": [Vector3(50, -45, 25), Vector3(0, 90, 0), -0.45, -0.1, 1.7],
		"strike": [Vector3(85, 55, 0), Vector3(0, 90, 0), 0.4, 0.22, 0.5]}
const B_CLOSE2 := {"windup": [Vector3(50, 45, -25), Vector3(0, 90, 0), 0.4, -0.1, 1.7],
		"strike": [Vector3(85, -55, 0), Vector3(0, 90, 0), -0.45, 0.22, 0.5]}
const B_STRAIGHT := {"windup": [Vector3(50, 0, 10), Vector3(0, 0, 0), -0.35, 0.0, 1.8],
		"strike": [Vector3(92, 0, -10), Vector3(0, 0, 0), 0.45, 0.25, 0.08]}
const B_HOOK := {"windup": [Vector3(70, 0, 45), Vector3(0, 0, 0), -0.5, 0.0, 1.9],
		"strike": [Vector3(88, 0, -40), Vector3(0, 0, 0), 0.6, 0.2, 1.0]}
const B_UPPER := {"windup": [Vector3(20, 0, 10), Vector3(0, 0, 0), -0.3, 0.2, 1.9],
		"strike": [Vector3(120, 0, -10), Vector3(0, 0, 0), 0.3, -0.1, 1.2]}
const B_ELBOW := {"windup": [Vector3(150, 0, 10), Vector3(0, 0, 0), 0.0, -0.1, 2.3],
		"strike": [Vector3(70, 0, -15), Vector3(0, 0, 0), 0.0, 0.4, 2.4]}
const B_KICK := {"windup": [Vector3(45, 0, -12), Vector3(0, 0, 0), -0.3, -0.12, 1.95],
		"strike": [Vector3(50, 0, -18), Vector3(0, 0, 0), 0.4, -0.28, 2.0]}


const WEAPONS := {
	"sword": {
		"name": "한손검", "desc": "무난하고 빠른 기본 무기. 모든 동작이 고르다",
		"time": 1.0, "damage": 1.0, "cost": 1.0, "reach": 0.0, "lunge": 1.0,
		"speed": 1.0, "block_cost": 1.0, "pressure": 1.0, "parry": 1.0, "armor": false,
		"moves": {},
		"special": {
			"name": "맹세의 반격", "desc": "잠깐 받아치기 자세를 잡는다. 그 사이 상대가 치면 피해 없이 등 뒤로 넘어가 X자로 벤다. 아무도 안 치면 앞으로 초승달 검기를 날린다",
			"effect": "vow", "dir": "side", "counter_damage": 34, "wave_speed": 22.0, "wave_life": 0.75,
			"windup": 0.08, "active": 0.7, "recover": 0.35, "ai_windup": 0.4, "ai_recover": 0.55,
			"damage": 20, "cost": 0.0, "reach": 16.0, "lunge": 0.0, "push": 6.0, "lift": 2.5,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(20, -120, -60), Vector3(-0.25, 0.08, 0.15)],
					"strike": [Vector3(-20, 150, 80), Vector3(0.45, -0.05, -0.15)]},
			"body": {"windup": [Vector3(100, -110, 0), Vector3(0, 90, 0), -1.1, -0.05],
					"strike": [Vector3(90, 100, 0), Vector3(0, 90, 0), 1.4, 0.2]},
		},
		"ai": {"range": 1.0, "heavy": 1.0, "grab": 1.0, "thrust": 1.0, "overhead": 1.0},
	},
	"greatsword": {
		"name": "대검", "desc": "느리지만 한 방이 크다. 휘두르는 동안 잔매에 끊기지 않고, 막혀도 상대 기력을 크게 깎는다",
		"time": 1.32, "damage": 1.13, "cost": 1.3, "reach": 0.55, "lunge": 0.85,
		"speed": 0.92, "block_cost": 0.65, "pressure": 1.35, "parry": 0.8, "armor": true,
		"moves": {
			# 크게 휘두르는 마지막 베기와 내려찍기는 맞은 상대를 크게 밀어낸다
			"slash3": {"react": "stagger", "push_add": 3.0},
			"heavy": {"push_add": 3.5, "windup_mult": 1.1},
			"overhead": {"react": "stagger"},
			"grab": {"damage_mult": 0.7, "reach_add": -0.55},   # 큰 칼을 들고 있어 잡기는 서툴다
		},
		"special": {
			"name": "거인의 칼", "desc": "누르고 있으면 빛의 칼날이 세 단계로 커진다. 놓는 순간 앞쪽 일직선을 길게 벤다. 오래 모을수록 세고 멀리 닿지만 그동안 빈틈",
			"effect": "colossus", "dir": "high", "hold_max": 1.6, "len_min": 5.0, "len_max": 11.0, "damage_max": 40,
			"windup": 0.2, "active": 0.22, "recover": 0.6, "ai_windup": 1.0, "ai_recover": 0.85, "move_mult": 0.35,
			"damage": 22, "cost": 0.0, "reach": 11.0, "lunge": 1.5, "push": 6.0, "lift": 3.0,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(85, 8, -6), Vector3(-0.1, 0.3, 0.18)],
					"strike": [Vector3(-110, -6, 4), Vector3(-0.2, -0.32, -0.28)]},
			"body": {"windup": [Vector3(185, -10, 0), Vector3(0, 0, 0), 0.0, 0.25],
					"strike": [Vector3(25, 0, 0), Vector3(0, 0, 0), 0.0, 0.5]},
		},
		"ai": {"range": 1.15, "heavy": 2.0, "grab": 0.4, "thrust": 0.6, "overhead": 1.4,
				# AI 전용: 대검 AI 가 다른 무기보다 눈에 띄게 세서 준비 동작을 조금 길게 (2026-12 밸런스)
				"windup": 1.08,
				# 검 AI 와 비슷한 세기로 (무기 피해를 낮춘 만큼 AI 약화도 줄였다, 2026-12-23)
				"hard_damage": 0.92, "hard_taken": 1.1, "hard_late_read": 0.6},
	},
	"daggers": {
		"name": "쌍단검", "desc": "아주 빠르고 짧다. 계속 몰아치며 붙어서 잡기에 강하다. 막기는 약하다",
		"time": 0.68, "damage": 0.68, "cost": 0.62, "reach": -0.6, "lunge": 1.25,
		"speed": 1.08, "block_cost": 1.4, "pressure": 0.7, "parry": 1.3, "armor": false,
		"moves": {
			"slash3": {"next": "slash1", "react": "flinch"},     # 끝없이 이어지는 연속 베기 (기력이 허락하는 만큼)
			"grab": {"windup_mult": 0.6, "damage_mult": 1.6, "reach_add": 0.95, "recover_mult": 0.75},
			"counter": {"damage_mult": 1.9},                     # 회피 반격이 특히 아프다
			"thrust": {"damage_mult": 1.3},
		},
		"special": {
			"name": "그림자 연무", "desc": "몸이 그림자가 되어 둘레 상대들 사이를 번개처럼 오가며 다섯 번 벤다. 그동안은 맞지 않는다. 상대가 여럿이면 돌아가며 벤다",
			"effect": "dance", "dir": "mid", "jump": 9.0, "strikes": 5, "last_damage": 8,
			"windup": 0.08, "active": 0.8, "recover": 0.35, "ai_windup": 0.4, "ai_recover": 0.55,
			"damage": 4, "cost": 0.0, "reach": 9.0, "lunge": 0.0, "push": 1.0, "lift": 1.5,
			"react": "flinch", "guard": "unblockable", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(-10, 20, 10), Vector3(0.05, 0.0, 0.2)],
					"strike": [Vector3(-30, -10, 0), Vector3(-0.12, 0.04, -0.34)]},
			"body": {"windup": [Vector3(40, -60, 0), Vector3(0, 0, 0), -0.5, 0.0],
					"strike": [Vector3(90, 0, 0), Vector3(0, 0, 0), 0.3, 0.35]},
		},
		"ai": {"range": 0.75, "heavy": 0.4, "grab": 2.2, "thrust": 1.0, "overhead": 0.8,
				# 끝없는 연속 베기만 조금 덜 이어 간다. 나머지 약화는 뺐다 (2026-12-23 AI 끼리 측정에서 꼴찌였다)
				"hard_combo": 0.5},
	},
	"spear": {
		"name": "창", "desc": "멀리서 찌른다. 찌르기가 빠르고 강하지만, 가까이 붙으면 옆 베기가 굼뜨다",
		"time": 1.06, "damage": 1.0, "cost": 1.0, "reach": 0.8, "lunge": 0.9,
		"speed": 1.0, "block_cost": 0.9, "pressure": 1.0, "parry": 1.0, "armor": false,
		"moves": {
			"thrust": {"reach_add": 0.6, "damage_mult": 1.25, "windup_mult": 0.92, "next": "thrust"},
			"slash1": {"damage_mult": 0.85, "windup_mult": 1.2},
			"slash2": {"damage_mult": 0.85, "windup_mult": 1.2},
			"slash3": {"damage_mult": 0.9},
			"charge": {"dir": "mid"},                          # 힘을 모아 길게 찌른다
			"grab": {"reach_add": -0.9},                       # 긴 자루 때문에 잡기는 짧다
		},
		"special": {
			"name": "비상 투창", "desc": "창을 던지고, 꽂힌 자리로 날아가 내리찍는다. 상대에 꽂히면 멀리 밀어 넘어뜨린다. 벽이나 땅에 던져 그쪽으로 날아갈 수도 있다",
			"effect": "javelin", "dir": "mid", "throw_dist": 22.0, "slam_damage": 14, "slam_radius": 2.8,
			"windup": 0.22, "active": 1.4, "recover": 0.4, "ai_windup": 0.55, "ai_recover": 0.6,
			"damage": 18, "cost": 0.0, "reach": 22.0, "lunge": 0.0, "push": 7.0, "lift": 3.0,
			"react": "stagger", "guard": "break", "knockdown": true, "next": "", "warn": "special",
			"fp": {"windup": [Vector3(-5, 15, 0), Vector3(0.04, -0.06, 0.32)],
					"strike": [Vector3(-18, -4, 0), Vector3(-0.1, 0.02, -0.42)]},
			"body": {"windup": [Vector3(40, -60, 0), Vector3(0, 0, 0), -0.6, 0.0],
					"strike": [Vector3(90, 0, 0), Vector3(0, 0, 0), 0.3, 0.4]},
		},
		"ai": {"range": 1.4, "heavy": 0.7, "grab": 0.5, "thrust": 3.0, "overhead": 0.7},
	},
	"staff": {
		"name": "봉", "desc": "길고 단단한 나무 봉. 양 끝으로 치고 막기가 튼튼하다. 휩쓸고 넘어뜨리기에 강하다",
		"time": 0.92, "damage": 0.86, "cost": 0.9, "reach": 0.5, "lunge": 1.0,
		"speed": 1.02, "block_cost": 0.75, "pressure": 1.1, "parry": 1.15, "armor": false,
		"moves": {
			"slash3": {"push_add": 1.5},
			"spin": {"knockdown": true, "finisher": "풍차 돌리기", "damage_mult": 1.05},
			"thrust": {"reach_add": 0.3, "push_add": 2.0},          # 봉 끝으로 밀어 찌른다
			"sweep": {"reach_add": 0.4, "damage_mult": 1.25},       # 긴 봉으로 다리를 휩쓴다
			"heavy": {"knockdown": true},                           # 내려치면 넘어진다
			"grab": {"reach_add": -0.4},
		},
		"special": {
			"name": "회전 방벽", "desc": "봉을 앞에서 빙빙 돌리며 나아간다. 앞에서 오는 공격과 화살·총알을 모두 튕겨내고, 끝에 쳐올려 상대를 공중에 띄운다",
			"effect": "spinwall", "dir": "side", "tick": 0.3, "tick_damage": 3, "walk": 4.5,
			"windup": 0.12, "active": 1.8, "recover": 0.4, "ai_windup": 0.45, "ai_recover": 0.6,
			"damage": 15, "cost": 0.0, "reach": 3.0, "lunge": 0.0, "push": 2.0, "lift": 6.5,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(15, -95, -55), Vector3(-0.22, 0.1, 0.16)],
					"strike": [Vector3(-30, 115, 75), Vector3(0.42, -0.06, -0.16)]},
			"body": {"windup": [Vector3(100, -100, 0), Vector3(0, 90, 0), -0.9, -0.05],
					"strike": [Vector3(90, 90, 0), Vector3(0, 90, 0), 1.0, 0.2]},
		},
		"ai": {"range": 1.2, "heavy": 1.2, "grab": 0.6, "thrust": 1.4, "overhead": 1.0},
	},
	"shuriken": {
		"name": "수리검", "desc": "{heavy_attack} 로 던지고, 길게 누르면 세 장을 부채꼴로 던진다. 6장까지 들고, 빛나는 떨어진 것에 다가가면 끌려와 다시 찬다. 멀리 갈수록 약해진다. 붙으면 손에 쥔 칼날로 벤다",
		# 들고 있는 수리검 수. 다 던지면 떨어진 것을 줍거나(가까이 지나가기) 천천히 다시 찬다
		"ammo": 6, "ammo_regen": 4.0,
		# 멀리서 맞으면 약해진다: falloff[0] m 까지는 그대로, falloff[1] m 에서 falloff[2] 배
		"falloff": [7.0, 16.0, 0.45],
		"time": 0.78, "damage": 0.74, "cost": 0.72, "reach": -0.45, "lunge": 1.15,
		"speed": 1.06, "block_cost": 1.3, "pressure": 0.75, "parry": 1.2, "armor": false,
		"moves": {
			"slash1": {"body": B_CLOSE1},
			"slash2": {"body": B_CLOSE2},
			# 강공격 키 = 던지기 (한 장 쓴다). 찌르기 막기(가운데)로 막는다. 맞기 직전에 막으면 튕겨 돌려보낸다
			"heavy": {"windup": 0.09, "active": 0.06, "recover": 0.22, "ai_windup": 0.34, "ai_recover": 0.42,
					"damage": 7, "cost": 3.0, "reach": 18.0, "lunge": 0.0, "dir": "mid", "react": "flinch",
					"guard": "normal", "warn": "light", "next": "",
					"projectile": {"count": 1, "spread": 0.0, "speed": 34.0, "homing": 2.5},
					"fp": {"windup": [Vector3(45, -25, 10), Vector3(0.06, 0.16, 0.16)],
							"strike": [Vector3(-45, 15, -10), Vector3(-0.14, 0.02, -0.42)]},
					"body": {"windup": [Vector3(155, -30, 0), Vector3(0, 0, 0), -0.4, -0.05],
							"strike": [Vector3(85, 10, 0), Vector3(0, 0, 0), 0.35, 0.25]}},
			# 길게 눌렀다 놓으면 세 장을 한꺼번에 (끝까지 모으면 막기를 깨뜨린다)
			"charge": {"dir": "mid", "damage": 6, "damage_max": 11, "cost": 9.0, "lunge": 0.0, "reach": 18.0,
					"projectile": {"count": 3, "spread": 11.0, "speed": 38.0, "homing": 2.0},
					"fp": {"windup": [Vector3(55, -30, 10), Vector3(0.08, 0.2, 0.2)],
							"strike": [Vector3(-50, 20, -10), Vector3(-0.16, 0.0, -0.45)]},
					"body": {"windup": [Vector3(160, -40, 0), Vector3(0, 0, 0), -0.6, -0.1],
							"strike": [Vector3(85, 15, 0), Vector3(0, 0, 0), 0.45, 0.3]}},
			"grab": {"windup_mult": 0.8},
			"counter": {"damage_mult": 1.4},
		},
		"special": {
			"name": "칼날 궤도", "desc": "수리검 여섯 장이 4초 동안 몸 둘레를 돌며 닿는 상대를 벤다. 필살기 키를 다시 누르면 조준한 곳으로 한꺼번에 날아간다 (안 누르면 끝날 때 저절로)",
			"effect": "orbit", "dir": "mid", "count": 6, "life": 4.0, "tick_damage": 3, "shot_damage": 5,
			"windup": 0.1, "active": 0.25, "recover": 0.2, "ai_windup": 0.4, "ai_recover": 0.4,
			"damage": 5, "cost": 0.0, "reach": 20.0, "lunge": 0.0, "push": 1.5, "lift": 2.0,
			"react": "flinch", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(55, -30, 10), Vector3(0.08, 0.2, 0.2)],
					"strike": [Vector3(-50, 20, -10), Vector3(-0.16, 0.0, -0.45)]},
			"body": {"windup": [Vector3(160, -40, 0), Vector3(0, 0, 0), -0.6, -0.1],
					"strike": [Vector3(85, 15, 0), Vector3(0, 0, 0), 0.45, 0.3]},
		},
		"ai": {"range": 0.85, "heavy": 1.0, "grab": 1.0, "thrust": 1.0, "overhead": 0.9, "throw": 1.0},
	},
	"fists": {
		"name": "맨몸 격투", "desc": "주먹, 발차기, 호신술. 짧지만 가장 빠르고, 튕겨내기와 잡기가 강하다. 튕겨낸 상대는 오래 굳는다",
		"time": 0.8, "damage": 0.74, "cost": 0.7, "reach": -0.55, "lunge": 1.3,
		"speed": 1.12, "block_cost": 1.45, "pressure": 0.8, "parry": 1.45, "armor": false,
		"parry_stun": 1.6,
		"fp_poses": {
			"rest": [Vector3.ZERO, Vector3.ZERO],
			"block": [Vector3(-10, 25, 65), Vector3(-0.14, 0.22, 0.02)],
			"block_high": [Vector3(-25, 0, 85), Vector3(-0.16, 0.42, 0.02)],
			"block_mid": [Vector3(-25, 10, 20), Vector3(-0.12, 0.2, 0.04)],
		},
		"moves": {
			# 주먹: hand = 어느 손 (l 왼손, r 오른손). 발차기: limb = kick(앞/위), kick_round(돌려차기), kick_low(다리 걸기)
			"slash1": {"name": "왼손 훅", "hand": "l", "fp": F_HOOK, "body": B_HOOK},
			"slash2": {"name": "오른손 훅", "hand": "r", "fp": F_HOOK, "body": B_HOOK},
			"slash3": {"name": "돌려차기", "limb": "kick_round", "fp": F_TUCK, "body": B_KICK, "reach_add": 0.5, "damage_mult": 1.2},
			"spin": {"name": "뒤돌려차기", "finisher": "뒤돌려차기", "limb": "kick_round", "fp": F_TUCK, "body": B_KICK,
					"reach_add": 0.55, "damage_mult": 1.25},
			"overhead": {"name": "팔꿈치 내려찍기", "hand": "r", "limb": "elbow", "fp": F_ELBOW, "body": B_ELBOW},
			"thrust": {"name": "스트레이트", "hand": "r", "fp": F_STRAIGHT, "body": B_STRAIGHT},
			"thrust2": {"name": "왼손 잽", "hand": "l", "fp": F_STRAIGHT, "body": B_STRAIGHT},
			"rising": {"name": "어퍼컷", "hand": "r", "fp": F_UPPER, "body": B_UPPER, "damage_mult": 1.15},
			"cleave": {"name": "날아 팔꿈치", "finisher": "날아 팔꿈치", "hand": "r", "limb": "elbow", "fp": F_ELBOW, "body": B_ELBOW},
			"pierce": {"name": "옆차기", "finisher": "옆차기", "limb": "kick", "fp": F_TUCK, "body": B_KICK,
					"reach_add": 0.55, "push_add": 3.0},
			"heavy": {"name": "도끼차기", "limb": "kick", "fp": F_TUCK, "body": B_KICK, "reach_add": 0.5},
			"charge": {"name": "정권 지르기", "hand": "r", "dir": "mid", "fp": F_STRAIGHT, "body": B_STRAIGHT},
			"run_thrust": {"name": "날아 차기", "limb": "kick", "fp": F_TUCK, "body": B_KICK, "reach_add": 0.45},
			"sweep": {"name": "다리 걸기", "limb": "kick_low", "fp": F_TUCK, "reach_add": 0.4},
			"air_slash": {"name": "공중 차기", "limb": "kick", "fp": F_TUCK, "body": B_KICK, "reach_add": 0.4},
			"wall_slash": {"name": "벽 차고 돌려차기", "limb": "kick_round", "fp": F_TUCK, "body": B_KICK, "reach_add": 0.45},
			"ledge_slash": {"name": "올려차기", "limb": "kick", "fp": F_TUCK, "body": B_KICK, "reach_add": 0.4},
			"plunge": {"name": "내려찍기", "limb": "elbow", "fp": F_ELBOW_DROP},
			# 호신술: 잡기가 빠르고 멀리 닿고 크게 메친다. 아슬하게 피한 뒤 반격은 상대를 넘어뜨린다
			"grab": {"name": "업어치기", "hand": "both", "fp": F_GRAB, "windup_mult": 0.6, "damage_mult": 1.7,
					"reach_add": 0.9, "recover_mult": 0.7, "throw_speed_mult": 1.25},
			"counter": {"name": "되치기", "hand": "r", "fp": F_HOOK, "body": B_HOOK, "damage_mult": 1.4, "knockdown": true},
		},
		"special": {
			"name": "백열 연권", "desc": "번개처럼 파고들어 맞히면 상대를 띄워 공중에서 몰아치고, 마지막 발차기로 멀리 걷어찬다. 막을 수 없다. 빗나가면 빈틈",
			"effect": "meteor", "dir": "mid", "rush_speed": 14.0, "rush_time": 0.34, "strikes": 5, "gap": 0.12,
			"open_damage": 5, "last_damage": 9, "miss_recover": 0.8, "ai_miss_recover": 1.0,
			"windup": 0.14, "active": 0.34, "recover": 0.45, "ai_windup": 0.45, "ai_recover": 0.6,
			"damage": 3, "cost": 0.0, "reach": 1.8, "lunge": 0.0, "push": 0.4, "lift": 3.4,
			"react": "flinch", "guard": "unblockable", "next": "", "warn": "special", "hand": "both",
			"fp": F_GRAB,
			"body": {"windup": [Vector3(40, 0, 20), Vector3(0, 0, 0), -0.2, 0.35, 0.9],
					"strike": [Vector3(88, 0, -12), Vector3(0, 0, 0), 0.0, 0.5, 0.2]},
		},
		"ai": {"range": 0.7, "heavy": 0.8, "grab": 2.0, "thrust": 1.1, "overhead": 0.9,
				# 어려움 전용: 검 AI 와 비슷한 세기로 (2026-12 측정)
				"hard_damage": 0.95, "hard_taken": 1.05, "hard_late_read": 0.6},
	},
	"kusarigama": {
		"name": "사슬낫", "desc": "낫과 사슬 끝 쇠뭉치. 중간 거리에서 사슬로 치고, {heavy_attack} 로 사슬을 던져 상대를 끌어온다. 공중에서 {heavy_attack} (또는 위를 보고 {heavy_attack}) 는 지붕·발판에 사슬을 걸어 날아간다",
		"time": 0.96, "damage": 0.88, "cost": 0.95, "reach": 0.3, "lunge": 0.9,
		"speed": 1.03, "block_cost": 1.15, "pressure": 0.95, "parry": 1.05, "armor": false,
		# 사슬 걸기: 닿는 거리, 다시 쓰기까지 시간, 기력
		"hook": {"range": 15.0, "cooldown": 2.4, "cost": 10.0, "speed": 19.0},
		"moves": {
			# chain = 사슬(쇠뭉치)을 내던지는 동작: 손에서 사슬이 뻗어 나간다
			"slash3": {"name": "사슬 휘감기", "reach_add": 1.3, "chain": true},
			"spin": {"name": "사슬 회오리", "finisher": "사슬 회오리", "reach_add": 1.5, "chain": true},
			"thrust": {"name": "쇠뭉치 던지기", "reach_add": 2.4, "damage_mult": 0.8, "windup_mult": 1.2, "chain": true},
			"thrust2": {"name": "쇠뭉치 찌르기", "reach_add": 1.6, "chain": true},
			"pierce": {"reach_add": 1.4, "chain": true},
			"charge": {"name": "사슬 돌려 치기", "reach_add": 1.4, "chain": true},
			# 강공격 키 = 사슬 던져 끌어오기: 멀리 닿고, 맞으면 상대를 내 앞으로 끌어온다 (막으면 안 끌려온다)
			"heavy": {"name": "사슬 끌어오기", "windup": 0.3, "active": 0.16, "recover": 0.42, "ai_windup": 0.62, "ai_recover": 0.6,
					"damage": 8, "cost": 14.0, "reach": 6.8, "lunge": 0.0, "dir": "mid", "react": "flinch",
					"guard": "normal", "warn": "heavy", "next": "", "pull": 2.0, "chain": true,
					"fp": {"windup": [Vector3(-12, 22, 6), Vector3(0.04, -0.02, 0.22)],
							"strike": [Vector3(-25, -10, 0), Vector3(-0.18, 0.04, -0.4)]},
					"body": {"windup": [Vector3(60, -60, 0), Vector3(0, 0, 0), -0.55, -0.05],
							"strike": [Vector3(92, 10, 0), Vector3(0, 0, 0), 0.4, 0.3]}},
		},
		"special": {
			"name": "사슬 소용돌이", "desc": "사슬을 머리 위로 크게 돌리며 3초 동안 걸어 다닌다. 둘레 상대를 계속 안쪽으로 끌어당기고(막아도 끌려온다), 끝에 낫으로 둘레를 벤다",
			"effect": "vortex", "dir": "side", "life": 3.0, "pull_radius": 6.5, "tick_damage": 2, "pull_speed": 5.0,
			"windup": 0.15, "active": 3.0, "recover": 0.35, "ai_windup": 0.45, "ai_recover": 0.5, "move_mult": 0.7,
			"damage": 14, "cost": 0.0, "reach": 6.5, "lunge": 0.0, "push": 7.0, "lift": 3.0,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(-12, 30, 8), Vector3(0.06, 0.0, 0.24)],
					"strike": [Vector3(-30, -20, -30), Vector3(-0.2, 0.06, -0.42)]},
			"body": {"windup": [Vector3(60, -70, 0), Vector3(0, 0, 0), -0.6, -0.05],
					"strike": [Vector3(92, 10, 0), Vector3(0, 0, 0), 0.4, 0.3]},
		},
		"ai": {"range": 1.45, "heavy": 0.9, "grab": 0.8, "thrust": 2.0, "overhead": 0.8, "chain": 1.0},
	},
	"bow": {
		"name": "활", "desc": "하나뿐인 원거리 무기. 왼클릭을 길게 눌러 시위를 당기면 오래 당길수록 세고 빠르다 (끝까지 당기면 막기를 깨뜨린다). {heavy_attack} 는 빠른 한 발. 화살 10발, 떨어진 것은 지나가며 줍는다. 붙으면 활로 후려치지만 약하다",
		"ammo": 10, "ammo_regen": 2.6, "ammo_name": "화살", "shot": "arrow",
		"time": 1.0, "damage": 0.68, "cost": 0.85, "reach": -0.25, "lunge": 0.8,
		"speed": 1.0, "block_cost": 1.5, "pressure": 0.6, "parry": 0.85, "armor": false,
		"moves": {
			"slash1": {"body": B_CLOSE1},
			"slash2": {"body": B_CLOSE2},
			# 강공격 키 = 빠른 한 발 (화살 하나)
			"heavy": {"name": "속사", "windup": 0.16, "active": 0.06, "recover": 0.3, "ai_windup": 0.45, "ai_recover": 0.5,
					"damage": 9, "cost": 5.0, "reach": 40.0, "lunge": 0.0, "dir": "mid", "react": "flinch",
					"guard": "normal", "warn": "light", "next": "",
					"projectile": {"count": 1, "spread": 0.0, "speed": 46.0, "homing": 1.2},
					"fp": {"windup": [Vector3(0, 0, 0), Vector3(0.0, 0.0, 0.0)],
							"strike": [Vector3(3, 0, 0), Vector3(0.0, 0.0, 0.03)]},
					"body": {"windup": [Vector3(90, 0, 0), Vector3(0, 0, 0), -0.3, 0.0],
							"strike": [Vector3(92, 0, 0), Vector3(0, 0, 0), -0.2, 0.05]}},
			# 길게 눌러 시위 당기기: 오래 당길수록 세고 빠르다. 끝까지 당기면 막기를 깨고 크게 휘청이게 한다
			"charge": {"name": "시위 당기기", "dir": "mid", "windup": 0.85, "active": 0.06, "recover": 0.3,
					"ai_windup": 1.05, "ai_recover": 0.55, "damage": 10, "damage_max": 30, "ai_damage": 25,
					"cost": 8.0, "lunge": 0.0, "reach": 40.0, "react": "flinch", "react_full": "stagger",
					"ai_guard": "normal", "warn": "heavy",
					"projectile": {"count": 1, "spread": 0.0, "speed": 36.0, "speed_max": 72.0, "homing": 0.6},
					"fp": {"windup": [Vector3(0, 0, 0), Vector3(0.0, 0.0, 0.0)],
							"strike": [Vector3(3, 0, 0), Vector3(0.0, 0.0, 0.03)]},
					"body": {"windup": [Vector3(90, 0, 0), Vector3(0, 0, 0), -0.35, 0.0],
							"strike": [Vector3(92, 0, 0), Vector3(0, 0, 0), -0.2, 0.05]}},
			"grab": {"damage_mult": 1.3, "reach_add": 0.25},
			"counter": {"damage_mult": 1.5},
		},
		"special": {
			"name": "별빛 저격", "desc": "누르고 있으면 화면이 확대되며 조준한다 (최대 2.6초). 놓으면 벽과 막기를 꿰뚫는 빛줄기를 쏜다. 오래 조준할수록 세다",
			"effect": "snipe", "dir": "high", "hold_max": 2.6, "damage_max": 40, "range": 70.0,
			"windup": 0.15, "active": 0.12, "recover": 0.45, "ai_windup": 1.3, "ai_recover": 0.6, "move_mult": 0.4,
			"damage": 14, "cost": 0.0, "reach": 70.0, "lunge": 0.0, "push": 4.0, "lift": 2.5,
			"react": "stagger", "guard": "unblockable", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(0, 0, -8), Vector3(0.0, 0.02, 0.1)],
					"strike": [Vector3(6, 0, -4), Vector3(0.0, 0.03, 0.04)]},
			"body": {"windup": [Vector3(90, 0, 0), Vector3(0, 0, 0), -0.35, 0.0],
					"strike": [Vector3(92, 0, 0), Vector3(0, 0, 0), -0.3, 0.0]},
		},
		"ai": {"range": 2.0, "heavy": 0.5, "grab": 0.3, "thrust": 1.0, "overhead": 1.0, "throw": 1.5, "kite": 1.0},
	},
	# ---- 망치: 왼→오, 오→왼, 내려찍기 세 박자. 앞 두 번을 맞힐수록 내려찍기가 세진다 ----
	"hammer": {
		"name": "전쟁 망치", "desc": "두 손으로 휘두르는 쇠망치. 왼클릭 세 번이 늘 같은 순서: 왼쪽→오른쪽, 오른쪽→왼쪽, 내려찍기. 앞 두 번을 맞힐수록 내려찍기가 세지고, 둘 다 맞히면 막기를 깨고 넘어뜨린다. 연속이 끊기면 첫 타부터",
		"time": 1.14, "damage": 1.12, "cost": 1.15, "reach": 0.25, "lunge": 0.95,
		"speed": 0.95, "block_cost": 0.7, "pressure": 1.35, "parry": 0.85, "armor": true,
		# 연속기가 늘 1→2→3 (마우스 방향 갈래 없음)
		"fixed_combo": true,
		# 내려찍기(slam) 전에 맞힌 수마다 피해 +35%. 2번 다 맞히면 막기 깨기 + 넘어뜨리기
		"chain_bonus": 0.35,
		"moves": {
			"slash1": {"name": "왼쪽 휘두르기", "branch": {}, "windup_mult": 1.05,
					"fp": {"windup": [Vector3(5, -70, -45), Vector3(-0.2, 0.04, 0.08)],
							"mid": [Vector3(-25, 0, 0), Vector3(0.04, -0.06, -0.34)],
							"strike": [Vector3(-20, 85, 60), Vector3(0.34, -0.06, -0.12)]},
					"body": {"windup": [Vector3(100, -95, 0), Vector3(0, 90, 0), -0.75, -0.1],
							"strike": [Vector3(85, 85, 0), Vector3(0, 90, 0), 0.7, 0.25]}},
			"slash2": {"name": "오른쪽 휘두르기", "branch": {}, "windup_mult": 0.9,
					"fp": {"windup": [Vector3(5, 70, 45), Vector3(0.2, 0.04, 0.08)],
							"mid": [Vector3(-25, 0, 0), Vector3(-0.04, -0.06, -0.34)],
							"strike": [Vector3(-20, -85, -60), Vector3(-0.34, -0.06, -0.12)]},
					"body": {"windup": [Vector3(100, 85, 0), Vector3(0, 90, 0), 0.7, -0.1],
							"strike": [Vector3(85, -95, 0), Vector3(0, 90, 0), -0.75, 0.25]}},
			"slash3": {"name": "내려찍기", "finisher": "내려찍기", "slam": true, "dir": "high", "branch": {}, "next": "",
					"damage_mult": 1.05, "react": "stagger", "push_add": 2.5, "lunge_mult": 0.6, "windup_mult": 1.15,
					"fp": {"windup": [Vector3(95, 8, -6), Vector3(-0.08, 0.32, 0.18)],
							"mid": [Vector3(0, 0, 0), Vector3(-0.12, 0.05, -0.4)],
							"strike": [Vector3(-112, -6, 4), Vector3(-0.18, -0.36, -0.26)]},
					"body": {"windup": [Vector3(185, -8, 0), Vector3(0, 0, 0), 0.0, -0.15],
							"strike": [Vector3(25, 0, 0), Vector3(0, 0, 0), 0.0, 0.55]}},
			"heavy": {"guard": "break", "push_add": 2.0},
			"overhead": {"react": "stagger"},
			"thrust": {"name": "자루 끝 찌르기", "damage_mult": 0.8, "reach_add": -0.2},
			"grab": {"damage_mult": 0.8, "reach_add": -0.4},
		},
		"special": {
			"name": "천둥 낙하", "desc": "조준한 곳(또는 앞의 상대)으로 높이 뛰어올라 떨어지며 땅을 내리친다. 충격파가 둘레 상대를 공중에 띄운다. 뛰어올라 피하라",
			"effect": "leap", "dir": "high", "leap_range": 16.0, "radius": 4.2, "ground_only": true,
			"windup": 0.2, "active": 1.4, "recover": 0.5, "ai_windup": 0.55, "ai_recover": 0.7,
			"damage": 26, "cost": 0.0, "reach": 16.0, "lunge": 0.0, "push": 3.0, "lift": 7.5,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(95, 8, -6), Vector3(-0.08, 0.32, 0.18)],
					"strike": [Vector3(-112, -6, 4), Vector3(-0.18, -0.36, -0.26)]},
			"body": {"windup": [Vector3(185, -10, 0), Vector3(0, 0, 0), 0.0, -0.15],
					"strike": [Vector3(25, 0, 0), Vector3(0, 0, 0), 0.0, 0.55]},
		},
		"body_poses": {
			# 막기: 자루 양끝을 잡고 가로로 / 머리 위로 / 몸 앞에 세워 받는다
			"block": [Vector3(85, 40, 0), Vector3(0, 90, 0), -0.15, -0.05],
			"block_high": [Vector3(165, 20, 0), Vector3(0, 90, 0), 0.0, -0.1],
			"block_mid": [Vector3(75, 10, 0), Vector3(0, 0, 0), 0.0, -0.1],
		},
		"fp_poses": {
			"block": [Vector3(5, -15, 80), Vector3(-0.3, 0.24, 0.06)],
			"block_high": [Vector3(5, -85, 85), Vector3(-0.28, 0.4, 0.02)],
			"block_mid": [Vector3(30, -5, 5), Vector3(-0.25, 0.04, 0.02)],
		},
		"ai": {"range": 1.0, "heavy": 1.2, "grab": 0.5, "thrust": 0.3, "overhead": 0.5},
	},
	# ---- 권총: 빠른 총알, 적은 피해. 여섯 발을 다 쓰면 장전 ----
	"pistol": {
		"name": "권총", "desc": "{heavy_attack} 로 빠르게 한 발. 왼클릭을 길게 누르면 조준해서 센 한 발 (끝까지 조준하면 막기를 깨뜨린다). 여섯 발을 다 쓰면 잠깐 장전한다. 총알은 빠르지만 약하고, 멀수록 더 약하다. 막을 수 있고, 맞기 직전에 막으면 튕겨 돌려보낸다. 붙으면 총자루로 친다",
		"ammo": 6, "ammo_regen": 2.8, "reload": 1.7, "ammo_name": "총알", "shot": "bullet", "no_pickup": true,
		"falloff": [6.0, 14.0, 0.5],
		"time": 0.9, "damage": 0.7, "cost": 0.8, "reach": -0.45, "lunge": 1.1,
		"speed": 1.04, "block_cost": 1.4, "pressure": 0.7, "parry": 1.0, "armor": false,
		"moves": {
			"slash1": {"name": "총자루 치기", "body": B_CLOSE1},
			"slash2": {"name": "되받아 치기", "body": B_CLOSE2},
			"slash3": {"name": "발차기", "limb": "kick", "reach_add": 0.35, "damage_mult": 1.1, "push_add": 2.5,
					"fp": F_TUCK, "body": B_KICK},
			# 강공격 키 = 허리춤 사격 (한 발)
			"heavy": {"name": "속사", "windup": 0.1, "active": 0.05, "recover": 0.24, "ai_windup": 0.42, "ai_recover": 0.45,
					"damage": 8, "cost": 4.0, "reach": 40.0, "lunge": 0.0, "dir": "mid", "react": "flinch",
					"guard": "normal", "warn": "light", "next": "",
					"projectile": {"count": 1, "spread": 0.0, "speed": 58.0, "homing": 0.8},
					"fp": {"windup": [Vector3(4, 0, 0), Vector3(0.0, 0.0, 0.02)],
							"strike": [Vector3(22, 0, -4), Vector3(0.0, 0.03, 0.06)]},
					"body": {"windup": [Vector3(88, 0, 0), Vector3(0, 0, 0), -0.25, 0.0],
							"strike": [Vector3(100, 0, 0), Vector3(0, 0, 0), -0.25, -0.02]}},
			# 길게 눌러 조준: 오래 조준할수록 세다. 끝까지 조준하면 막기를 깨고 휘청이게 한다
			"charge": {"name": "조준 사격", "dir": "mid", "windup": 0.8, "active": 0.05, "recover": 0.32,
					"ai_windup": 1.0, "ai_recover": 0.5, "damage": 10, "damage_max": 32, "ai_damage": 20,
					"cost": 7.0, "lunge": 0.0, "reach": 40.0, "react": "flinch", "react_full": "stagger",
					"ai_guard": "normal", "warn": "heavy",
					"projectile": {"count": 1, "spread": 0.0, "speed": 80.0, "speed_max": 95.0, "homing": 0.4},
					"fp": {"windup": [Vector3(0, 2, 0), Vector3(0.1, 0.05, 0.02)],
							"strike": [Vector3(26, 2, -4), Vector3(0.1, 0.08, 0.06)]},
					"body": {"windup": [Vector3(92, 0, 0), Vector3(0, 0, 0), -0.35, 0.0],
							"strike": [Vector3(104, 0, 0), Vector3(0, 0, 0), -0.35, -0.02]}},
			"grab": {"damage_mult": 1.2},
			"counter": {"damage_mult": 1.4},
		},
		"special": {
			"name": "총잡이의 춤", "desc": "세 번 연달아 구르며, 구를 때마다 가장 가까운 상대에게 두 발씩 자동으로 쏜다. 구르는 순간엔 맞지 않고, 마지막 두 발은 막기를 깬다",
			"effect": "gundance", "dir": "mid", "rolls": 3, "roll_time": 0.3, "roll_speed": 11.0,
			"windup": 0.1, "active": 0.9, "recover": 0.3, "ai_windup": 0.4, "ai_recover": 0.5,
			"damage": 6, "cost": 0.0, "reach": 30.0, "lunge": 0.0, "push": 1.0, "lift": 1.5,
			"react": "flinch", "guard": "normal", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(-6, 0, 0), Vector3(0.0, -0.02, 0.06)],
					"strike": [Vector3(18, 0, -4), Vector3(0.0, 0.02, 0.04)]},
			"body": {"windup": [Vector3(85, 0, 0), Vector3(0, 0, 0), -0.25, 0.0],
					"strike": [Vector3(100, 0, 0), Vector3(0, 0, 0), -0.25, -0.02]},
		},
		"body_poses": {
			# 막기: 총을 쥔 팔뚝을 세워 얼굴과 몸을 가린다
			"block": [Vector3(95, 35, 0), Vector3(0, 0, 0), -0.1, -0.08],
			"block_high": [Vector3(150, 40, 0), Vector3(0, 0, 0), 0.0, -0.08],
			"block_mid": [Vector3(80, 20, 0), Vector3(0, 0, 0), 0.0, -0.1],
		},
		"fp_poses": {
			"block": [Vector3(20, -40, 60), Vector3(-0.2, 0.2, 0.08)],
			"block_high": [Vector3(30, -60, 80), Vector3(-0.2, 0.36, 0.04)],
			"block_mid": [Vector3(35, -20, 20), Vector3(-0.18, 0.1, 0.06)],
		},
		"ai": {"range": 1.6, "heavy": 0.5, "grab": 0.6, "thrust": 1.0, "overhead": 0.9, "throw": 1.4, "kite": 0.7},
	},
	# ---- 마법 지팡이: 느리게 따라오는 마력 구슬, 모아 쏘는 큰 구슬, 필살기 낙뢰 ----
	"magic": {
		"name": "마법 지팡이", "desc": "{heavy_attack} 로 마력 구슬을 쏜다 (느리지만 상대를 따라간다). 왼클릭을 길게 눌러 모으면 큰 구슬 (끝까지 모으면 막기를 깨뜨린다). 마력은 다섯 칸, 저절로 다시 찬다. 붙으면 지팡이로 치지만 약하다",
		"ammo": 5, "ammo_regen": 2.5, "ammo_name": "마력", "shot": "orb", "no_pickup": true,
		"time": 0.98, "damage": 0.78, "cost": 0.9, "reach": 0.2, "lunge": 0.9,
		"speed": 1.0, "block_cost": 1.3, "pressure": 0.8, "parry": 1.0, "armor": false,
		"moves": {
			"slash1": {"name": "지팡이 치기", "body": B_CLOSE1},
			"slash2": {"name": "되받아 치기", "body": B_CLOSE2},
			"slash3": {"name": "마력 밀쳐내기", "push_add": 4.0, "damage_mult": 0.9},
			# 강공격 키 = 마력 구슬 (느리게 상대를 따라간다)
			"heavy": {"name": "마력 구슬", "windup": 0.2, "active": 0.06, "recover": 0.3, "ai_windup": 0.5, "ai_recover": 0.5,
					"damage": 9, "cost": 6.0, "reach": 30.0, "lunge": 0.0, "dir": "mid", "react": "flinch",
					"guard": "normal", "warn": "light", "next": "",
					"projectile": {"count": 1, "spread": 0.0, "speed": 19.0, "homing": 4.2},   # 2026-12-04 유도 강화 (2.6 → 4.2)
					"fp": {"windup": [Vector3(-20, 0, 10), Vector3(0.0, 0.02, 0.12)],
							"strike": [Vector3(-55, 0, 0), Vector3(-0.05, 0.05, -0.2)]},
					"body": {"windup": [Vector3(120, 0, 0), Vector3(0, 0, 0), -0.3, -0.05],
							"strike": [Vector3(95, 0, 0), Vector3(0, 0, 0), 0.2, 0.15]}},
			# 길게 눌러 모으기: 큰 구슬. 끝까지 모으면 막기를 깨뜨린다
			"charge": {"name": "마력 모으기", "dir": "mid", "windup": 0.95, "active": 0.06, "recover": 0.36,
					"ai_windup": 1.1, "ai_recover": 0.55, "damage": 10, "damage_max": 26, "ai_damage": 20,
					"cost": 10.0, "lunge": 0.0, "reach": 30.0, "react": "flinch", "react_full": "stagger",
					"ai_guard": "normal", "warn": "heavy",
					"projectile": {"count": 1, "spread": 0.0, "speed": 16.0, "speed_max": 26.0, "homing": 2.8},
					"fp": {"windup": [Vector3(-35, 0, 15), Vector3(0.0, 0.06, 0.16)],
							"strike": [Vector3(-60, 0, 0), Vector3(-0.05, 0.06, -0.24)]},
					"body": {"windup": [Vector3(150, 0, 0), Vector3(0, 0, 0), -0.4, -0.08],
							"strike": [Vector3(95, 0, 0), Vector3(0, 0, 0), 0.25, 0.2]}},
			"grab": {"damage_mult": 0.9},
		},
		"special": {
			"name": "낙뢰", "desc": "상대가 선 자리에 빛의 고리를 그리고, 잠시 뒤 번개가 내리꽂힌다. 막을 수 없다. 고리가 보이면 바로 밖으로 빠져나가라",
			"effect": "bolt", "dir": "high", "delay": 0.7, "radius": 2.1, "track": 0.35,
			"windup": 0.25, "active": 0.2, "recover": 0.45, "ai_windup": 0.55, "ai_recover": 0.6,
			"damage": 30, "cost": 0.0, "reach": 24.0, "lunge": 0.0, "push": 4.0, "lift": 4.5,
			"react": "stagger", "guard": "unblockable", "knockdown": true, "next": "", "warn": "special",
			"fp": {"windup": [Vector3(-50, 0, 10), Vector3(0.0, 0.1, 0.1)],
					"strike": [Vector3(-80, 0, 0), Vector3(-0.04, 0.2, -0.16)]},
			"body": {"windup": [Vector3(170, 0, 0), Vector3(0, 0, 0), -0.2, -0.15],
					"strike": [Vector3(165, 0, 0), Vector3(0, 0, 0), 0.1, -0.1]},
		},
		"body_poses": {
			# 막기: 지팡이를 세워 들고 마력 막을 편다
			"block": [Vector3(90, 30, 0), Vector3(0, 0, 0), -0.1, -0.05],
			"block_high": [Vector3(165, 30, 0), Vector3(0, 90, 0), 0.0, -0.08],
			"block_mid": [Vector3(75, 0, 0), Vector3(0, 0, 0), 0.0, -0.08],
		},
		"ai": {"range": 1.8, "heavy": 0.5, "grab": 0.4, "thrust": 1.0, "overhead": 1.0, "throw": 1.4, "kite": 0.8},
	},
	"shield": {
		"name": "방패와 한손검", "desc": "가장 튼튼하게 막는 무기. {heavy_attack} 로 방패를 앞세워 막으면서 밀고 들어가고, 왼클릭을 길게 누르면 방패를 던진다. 돌아오는 방패에도 맞는다. 방패가 없는 동안은 막기가 약하다",
		"time": 1.02, "damage": 0.82, "cost": 1.0, "reach": -0.1, "lunge": 1.0,
		"speed": 0.97, "block_cost": 0.62, "pressure": 1.0, "parry": 1.0, "armor": false,
		# 방패를 던져 손에 없는 동안 막을 때 드는 기력 배율
		"bare_block_cost": 1.5,
		"moves": {
			# 강공격 키 = 방패 돌진: 준비할 때부터 앞에서 오는 보통 공격과 날아오는 것을 막으며 밀고 들어간다
			"heavy": {"name": "방패 돌진", "hand": "l", "bash": true, "rush": 10.5, "dir": "mid",
					"windup": 0.26, "active": 0.3, "recover": 0.48, "ai_windup": 0.62, "ai_recover": 0.8,
					"damage": 13, "cost": 22.0, "reach": 2.0, "lunge": 6.0, "react": "stagger", "guard": "break",
					"warn": "heavy", "next": "", "push_add": 8.0,
					"fp": {"windup": [Vector3(20, -18, 22), Vector3(0.1, -0.1, 0.12)],
							"strike": [Vector3(28, -24, 30), Vector3(0.14, -0.14, 0.16)]},
					"body": {"windup": [Vector3(25, -45, 0), Vector3(-40, 0, 0), 0.55, 0.05, 1.1],
							"strike": [Vector3(15, -60, 0), Vector3(-30, 0, 0), -0.6, 0.42, 0.9]}},
			# 길게 누르기 = 방패 던지기: 맞거나 벽에 닿으면 손으로 되돌아온다. 돌아오는 길에 있는 상대도 맞는다 (Projectile._strike_back)
			"charge": {"name": "방패 던지기", "hand": "l", "dir": "mid", "windup": 0.7, "active": 0.12, "recover": 0.36,
					"ai_windup": 0.7, "ai_recover": 0.55, "damage": 12, "damage_max": 24, "ai_damage": 15, "cost": 18.0,
					"reach": 16.0, "lunge": 0.0, "react": "flinch", "react_full": "stagger", "guard": "normal",
					"projectile": {"count": 1, "spread": 0.0, "speed": 21.0, "speed_max": 29.0, "homing": 2.4}, "shot": "shield",
					"fp": {"windup": [Vector3(24, -14, 20), Vector3(0.08, -0.06, 0.08)],
							"strike": [Vector3(30, -22, 30), Vector3(0.16, -0.12, 0.14)]},
					"body": {"windup": [Vector3(30, -40, 0), Vector3(-40, 0, 0), 0.75, 0.0, 1.1],
							"strike": [Vector3(20, -50, 0), Vector3(-30, 0, 0), -0.6, 0.3, 0.9]}},
			"grab": {"damage_mult": 0.9},
		},
		"special": {
			"name": "성벽 돌격", "desc": "거대한 빛의 방패를 앞세우고 달려 나간다. 앞에서 오는 공격은 모두 막고, 부딪힌 상대를 밀고 간다. 벽까지 밀어붙이면 더 아프다",
			"effect": "bulwark", "dir": "mid", "rush_speed": 9.5, "tick": 0.22, "tick_damage": 2, "wall_damage": 8, "width": 2.5,
			"windup": 0.15, "active": 1.25, "recover": 0.4, "ai_windup": 0.55, "ai_recover": 0.75, "hand": "l",
			"damage": 17, "cost": 0.0, "reach": 3.2, "lunge": 0.0, "push": 9.0, "lift": 4.5,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(20, -18, 22), Vector3(0.1, -0.1, 0.12)],
					"strike": [Vector3(28, -24, 30), Vector3(0.14, -0.14, 0.16)]},
			"body": {"windup": [Vector3(25, -45, 0), Vector3(-40, 0, 0), 0.5, 0.1, 1.1],
					"strike": [Vector3(15, -60, 0), Vector3(-30, 0, 0), -0.55, 0.45, 0.9]},
		},
		"fp_poses": {
			# 막기는 왼손 방패가 한다: 칼은 옆으로 비켜 든다
			"block": [Vector3(22, -14, 20), Vector3(0.1, -0.06, 0.06)],
			"block_high": [Vector3(18, -14, 24), Vector3(0.1, -0.08, 0.08)],
			"block_mid": [Vector3(26, -14, 16), Vector3(0.1, -0.04, 0.05)],
		},
		"body_poses": {
			"block": [Vector3(30, -40, 0), Vector3(-45, 0, 0), 0.3, 0.12, 1.1],
			"block_high": [Vector3(35, -35, 0), Vector3(-45, 0, 0), 0.25, 0.02, 1.15],
			"block_mid": [Vector3(28, -42, 0), Vector3(-45, 0, 0), 0.3, 0.2, 1.1],
		},
		"ai": {"range": 0.95, "heavy": 1.15, "grab": 0.9, "thrust": 1.2, "overhead": 0.9, "block": 1.2, "shield_throw": 0.8,
				"hard_damage": 0.97, "hard_taken": 1.05, "hard_late_read": 0.6},
	},
	"scythe": {
		"name": "대낫", "desc": "두 손으로 크게 휘두르는 낫. 한 번에 넓은 앞쪽을 모두 베고, {heavy_attack} 로 멀리 있는 상대를 걸어 끌어온다. 뒤로 빠지는 상대를 걸면 더 아프다",
		"time": 1.17, "damage": 1.08, "cost": 1.15, "reach": 0.55, "lunge": 0.85,
		"speed": 0.96, "block_cost": 0.95, "pressure": 1.1, "parry": 0.85, "armor": false,
		"moves": {
			# wide = 판정 상자의 폭(m). 넓게 베어 옆으로 피하는 상대와 여러 명을 한꺼번에 벤다
			"slash1": {"wide": 3.4}, "slash2": {"wide": 3.4},
			"slash3": {"name": "초승달 베기", "wide": 4.0},
			"spin": {"name": "거두어 베기", "finisher": "거두어 베기", "wide": 4.6, "reach_add": 0.2},
			"sweep": {"wide": 3.6}, "counter": {"wide": 3.4},
			"thrust": {"name": "낫등 밀치기", "damage_mult": 0.85, "reach_add": -0.2, "push_add": 1.5},
			# 강공격 키 = 낚아채기: 날 안쪽에 걸어 당겨 온다. 물러나던 상대(hook_away)는 더 아프고 휘청인다
			"heavy": {"name": "낚아채기", "dir": "side", "windup": 0.36, "active": 0.18, "recover": 0.46, "ai_windup": 0.68, "ai_recover": 0.7,
					"damage": 14, "cost": 18.0, "reach": 5.4, "wide": 2.8, "lunge": 0.0, "react": "flinch", "guard": "normal",
					"warn": "heavy", "next": "", "pull": 1.7, "hook_away": 1.35,
					"fp": {"windup": [Vector3(20, -70, -30), Vector3(-0.14, 0.12, -0.08)],
							"mid": [Vector3(-40, 0, 0), Vector3(0.04, -0.04, -0.44)],
							"strike": [Vector3(-10, 80, 40), Vector3(0.26, -0.1, 0.02)]},
					"body": {"windup": [Vector3(110, -85, 0), Vector3(0, 90, 0), -0.7, -0.08],
							"strike": [Vector3(72, 70, 0), Vector3(0, 90, 0), 0.75, 0.32]}},
			"grab": {"damage_mult": 0.8, "reach_add": -0.5},
		},
		"special": {
			"name": "영혼 수확", "desc": "커다란 빛의 낫이 앞쪽 7m 를 휩쓸어 모두 끌어모은 뒤 한꺼번에 거둔다. 체력이 많이 깎인 상대일수록 더 아프다. 휩쓰는 순간 뛰거나 대시로 피하라",
			"effect": "reap", "dir": "side", "radius": 7.0, "sweep_damage": 5, "gather": 1.5, "cut_at": 0.5, "cut_radius": 3.4, "damage_max": 32,
			"windup": 0.28, "active": 0.72, "recover": 0.5, "ai_windup": 0.65, "ai_recover": 0.8, "move_mult": 0.3,
			"damage": 17, "cost": 0.0, "reach": 7.0, "lunge": 0.0, "push": 6.0, "lift": 3.5,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(15, -95, -45), Vector3(-0.2, 0.14, -0.04)],
					"strike": [Vector3(-20, 105, 60), Vector3(0.36, -0.06, -0.1)]},
			"body": {"windup": [Vector3(120, -100, 0), Vector3(0, 90, 0), -1.0, -0.05],
					"strike": [Vector3(80, 90, 0), Vector3(0, 90, 0), 1.2, 0.25]},
		},
		"fp_poses": {
			# 자루를 눈앞에 가로로 들어 막는다
			"block": [Vector3(8, 4, 52), Vector3(-0.12, 0.2, -0.04)],
			"block_high": [Vector3(12, 0, 72), Vector3(-0.1, 0.36, -0.06)],
			"block_mid": [Vector3(14, 4, 30), Vector3(-0.14, 0.1, -0.04)],
		},
		"ai": {"range": 1.2, "heavy": 0.8, "grab": 0.5, "thrust": 0.5, "overhead": 0.9, "chain": 1.0},
	},
	"fan": {
		"name": "쌍부채", "desc": "양손에 든 칼날 부채. {heavy_attack} 는 돌풍: 상대를 멀리 밀치고 날아오는 것을 던진 쪽으로 되돌려 보낸다. 공중에서 쓰면 한 번 솟구치고, 점프를 누르고 있으면 천천히 내려온다",
		"time": 0.8, "damage": 0.84, "cost": 0.72, "reach": -0.15, "lunge": 1.15,
		"speed": 1.07, "block_cost": 1.2, "pressure": 0.8, "parry": 1.15, "armor": false,
		# 공중에서 점프를 누르고 있을 때 가장 빠르게 떨어지는 빠르기, 공중 돌풍으로 솟는 힘
		"glide": 2.6, "gust_hop": 7.6,
		"moves": {
			"spin": {"name": "부채춤", "finisher": "부채춤", "wide": 3.2},
			"air_slash": {"damage_mult": 1.35, "reach_add": 0.3},
			"plunge": {"damage_mult": 1.15},
			# 강공격 키 = 돌풍: 피해는 작지만 멀리 밀친다. 막아도 튕겨 나오지 않는다
			"heavy": {"name": "돌풍", "gust": true, "dir": "mid", "windup": 0.2, "active": 0.24, "recover": 0.34, "ai_windup": 0.45, "ai_recover": 0.55,
					"damage": 9, "cost": 16.0, "reach": 6.5, "wide": 4.2, "lunge": 0.0, "react": "flinch", "guard": "normal",
					"warn": "heavy", "next": "", "push": 11.0, "lift": 4.0,
					"fp": {"windup": [Vector3(35, -30, -25), Vector3(0.04, 0.12, 0.14)],
							"strike": [Vector3(-55, 22, 25), Vector3(-0.08, -0.06, -0.34)]},
					"body": {"windup": [Vector3(140, -30, 0), Vector3(0, 30, 0), 0.0, -0.18],
							"strike": [Vector3(75, 15, 0), Vector3(0, 30, 0), 0.0, 0.35]}},
			# 길게 누르기 = 회오리: 가까운 상대를 높이 띄운다 (띄운 뒤 뛰어올라 공중 베기로 잇는다)
			"charge": {"name": "회오리 치기", "gust": true, "dir": "mid", "windup": 0.7, "lunge": 3.0, "reach": 4.2, "wide": 3.4,
					"damage": 12, "damage_max": 22, "cost": 20.0, "push": 3.0, "lift": 9.0,
					"fp": {"windup": [Vector3(-60, 25, 20), Vector3(0.12, -0.24, 0.04)],
							"strike": [Vector3(55, -20, -15), Vector3(-0.1, 0.22, -0.26)]},
					"body": {"windup": [Vector3(20, -30, 0), Vector3(0, 0, 0), 0.3, 0.3],
							"strike": [Vector3(160, 15, 0), Vector3(0, 0, 0), -0.2, -0.12]}},
		},
		"special": {
			"name": "폭풍의 눈", "desc": "앞으로 천천히 나아가는 회오리를 보낸다. 닿은 상대를 휩쓸어 띄우고, 날아오는 것을 되돌려 보내다가 끝에 크게 터진다. 옆으로 크게 피하라",
			"effect": "tempest", "dir": "mid", "speed": 7.0, "life": 2.4, "radius": 2.3, "tick": 0.4, "tick_damage": 3,
			"windup": 0.18, "active": 0.3, "recover": 0.35, "ai_windup": 0.5, "ai_recover": 0.55,
			"damage": 14, "cost": 0.0, "reach": 14.0, "lunge": 0.0, "push": 8.0, "lift": 6.5,
			"react": "stagger", "guard": "break", "next": "", "warn": "special",
			"fp": {"windup": [Vector3(40, -40, -30), Vector3(0.06, 0.16, 0.16)],
					"strike": [Vector3(-60, 25, 30), Vector3(-0.1, -0.08, -0.38)]},
			"body": {"windup": [Vector3(150, -40, 0), Vector3(0, 30, 0), 0.0, -0.22],
					"strike": [Vector3(78, 10, 0), Vector3(0, 30, 0), 0.0, 0.4]},
		},
		"fp_poses": {
			# 두 부채를 앞에 펼쳐 겹친다
			"block": [Vector3(24, 4, 26), Vector3(-0.1, 0.06, -0.06)],
			"block_high": [Vector3(34, 4, 34), Vector3(-0.1, 0.22, -0.06)],
			"block_mid": [Vector3(20, 4, 14), Vector3(-0.12, -0.02, -0.08)],
		},
		"ai": {"range": 0.9, "heavy": 0.9, "grab": 1.0, "thrust": 0.9, "overhead": 0.9, "gust": 0.5,
				# AI 전용: 손이 빠른 장점을 AI 는 사람만큼 못 살려서 조금 보태 준다 (2026-12-23 AI 끼리 측정)
				"hard_damage": 1.2, "hard_taken": 0.9},
	},
}

## 무기 + 동작 → 실제로 쓸 값. 한 번 만든 것은 기억해 둔다.
static var _cache := {}


static func valid(weapon: String) -> String:
	return weapon if WEAPONS.has(weapon) else "sword"


## 던지는 무기가 들고 있을 수 있는 수 (0 이면 던지는 무기가 아니다)
static func ammo_max(weapon: String) -> int:
	return int(get_weapon(weapon).get("ammo", 0))


## 던지는 것의 이름 (화면 글)
## 이 동작이 날려 보내는 것 ("" 수리검, arrow, bullet, orb, shield). 동작에 없으면 무기 것
static func shot(weapon: String, move_name := "") -> String:
	var m := move(weapon, move_name) if MoveSet.MOVES.has(move_name) else {}
	return str(m.get("shot", get_weapon(weapon).get("shot", "")))


static func ammo_name(weapon: String) -> String:
	return str(get_weapon(weapon).get("ammo_name", "수리검"))


## 날아간 거리에 따른 피해 배율
static func falloff_mult(weapon: String, dist: float) -> float:
	var f: Array = get_weapon(weapon).get("falloff", [])
	if f.size() < 3:
		return 1.0
	return lerpf(1.0, float(f[2]), clampf((dist - float(f[0])) / (float(f[1]) - float(f[0])), 0.0, 1.0))


static func get_weapon(weapon: String) -> Dictionary:
	return WEAPONS[valid(weapon)]


static func display_name(weapon: String) -> String:
	return get_weapon(weapon).name


## 동작 표(MoveSet.MOVES)의 항목을 무기에 맞게 바꾼 것. "special" 은 그 무기의 필살기.
static func move(weapon: String, move_name: String) -> Dictionary:
	weapon = valid(weapon)
	var key := weapon + ":" + move_name
	if _cache.has(key):
		return _cache[key]
	var w: Dictionary = WEAPONS[weapon]
	var m: Dictionary
	if move_name == "special":
		m = w.special.duplicate(true)
		_cache[key] = m
		return m
	m = MoveSet.MOVES[move_name].duplicate(true)
	var tm: float = w.time
	for k in ["windup", "active", "recover", "ai_windup", "ai_recover"]:
		if m.has(k):
			# 휘두르는 순간(active)은 너무 짧아지면 맞추기 어려워 조금만 바꾼다
			m[k] = float(m[k]) * (lerpf(1.0, tm, 0.5) if k == "active" else tm)
	m.damage = int(round(float(m.damage) * float(w.damage)))
	if m.has("damage_max"):
		m.damage_max = int(round(float(m.damage_max) * float(w.damage)))
	m.cost = float(m.cost) * float(w.cost)
	m.reach = float(m.reach) + float(w.reach)
	m.lunge = float(m.lunge) * float(w.lunge)
	var over: Dictionary = w.moves.get(move_name, {})
	for k in over:
		var v = over[k]
		if k.ends_with("_mult"):
			var base: String = k.trim_suffix("_mult")
			m[base] = float(m[base]) * float(v)
			if base == "damage":
				m.damage = int(round(m.damage))
		elif k.ends_with("_add"):
			var base2: String = k.trim_suffix("_add")
			m[base2] = float(m.get(base2, 0.0)) + float(v)
		else:
			m[k] = v
	_cache[key] = m
	return m


## 모은 정도(0~1)에 따른 차지 공격 피해
static func charge_damage(weapon: String, level: float) -> int:
	var m := move(weapon, "charge")
	return int(lerpf(m.damage, m.damage_max, clampf(level, 0.0, 1.0)))


static func stat(weapon: String, key: String) -> float:
	return float(get_weapon(weapon)[key])


## 표에 없을 수도 있는 값 (없으면 dflt)
static func stat_or(weapon: String, key: String, dflt: float) -> float:
	return float(get_weapon(weapon).get(key, dflt))


## 공격하지 않을 때의 1인칭 자세. 무기마다 따로 정한 게 있으면 그걸 쓴다 (맨몸: 두 주먹을 올린 막기)
static func fp_pose(weapon: String, pose_name: String) -> Array:
	if pose_name == "rest":
		return AnimStyle.val(weapon, "fp_rest", MoveSet.FP_POSES.rest)   # 무기마다 서 있는 자세 (애니풍)
	var own: Dictionary = get_weapon(weapon).get("fp_poses", {})
	return own.get(pose_name, MoveSet.FP_POSES[pose_name])


## 3인칭 몸 자세 (막기 등). 무기마다 따로 정한 게 있으면 그걸 쓴다
static func body_pose(weapon: String, pose_name: String) -> Array:
	var own: Dictionary = get_weapon(weapon).get("body_poses", {})
	return own.get(pose_name, MoveSet.BODY_POSES[pose_name])


## 연속기가 마우스 방향과 상관없이 늘 1→2→3 인 무기 (망치)
static func fixed_combo(weapon: String) -> bool:
	return bool(get_weapon(weapon).get("fixed_combo", false))


## 망치 내려찍기: 앞에서 맞힌 수(landed)에 따라 판정을 세게 바꾼다. 내려찍기가 아니면 {} 
static func slam_bonus(weapon: String, move_name: String, landed: int) -> Dictionary:
	var w := get_weapon(weapon)
	if not w.has("chain_bonus") or not bool(move(weapon, move_name).get("slam", false)) or landed <= 0:
		return {}
	var out := {"damage_mult": 1.0 + float(w.chain_bonus) * float(mini(landed, 2))}
	if landed >= 2:
		out.guard = "break"
		out.knockdown = true
	return out


## 다 쓰면 한꺼번에 다시 채우는 시간 (권총 장전). 0 이면 한 발씩만 찬다
static func reload_time(weapon: String) -> float:
	return float(get_weapon(weapon).get("reload", 0.0))


## 날아간 것을 주워 다시 쓸 수 있나 (수리검·화살). 총알·마력은 못 줍는다
static func can_pick_up(weapon: String) -> bool:
	return not bool(get_weapon(weapon).get("no_pickup", false))


static func has_armor(weapon: String) -> bool:
	return bool(get_weapon(weapon).get("armor", false))


static func ai(weapon: String, key: String) -> float:
	return float(get_weapon(weapon).ai.get(key, 1.0))


# ---------------- 모양 ----------------
# 무기는 손잡이가 기준점이고 날은 +Y 로 뻗는다 (1인칭 칼과 같은 방향).
# 3인칭 몸에 붙일 때는 부르는 쪽이 -Z 로 돌려서 붙인다.
# opts (모두 없어도 된다)
#   accent : 포인트 색 (캐릭터 색. 손잡이 감개, 술, 보석)
#   glove  : 1인칭에서 무기를 쥔 손 재질 (있으면 손을 그린다)
#   sleeve : 1인칭 소매 재질
# 돌려주는 값: {"root": 무기 노드, "tip": 끝 노드, "mat": 빛나는 날 재질, "len": 날 길이, "grip2": 두 번째 손 자리(없으면 null)}

## 맞는 순간 멈춤(히트스톱) 길이 배율. 무거운 무기일수록 오래 멈춘다 (기본 0.045초, 큰 타격 0.075초)
const HITSTOP := {"sword": 1.0, "greatsword": 1.55, "daggers": 0.7, "spear": 1.0, "staff": 1.15,
		"shuriken": 0.6, "fists": 0.85, "kusarigama": 0.95, "bow": 0.7,
		"hammer": 1.7, "pistol": 0.6, "magic": 0.8,
		"shield": 1.1, "scythe": 1.35, "fan": 0.7}

static func hitstop_time(weapon: String, big: bool) -> float:
	return (0.075 if big else 0.045) * float(HITSTOP.get(weapon, 1.0))


## 무기마다 두 손으로 쥐는 자리 (손잡이 기준 +Y 거리). 없으면 한 손 무기.
const GRIP2 := {"greatsword": -0.12, "spear": 0.72, "staff": 0.42, "hammer": -0.32, "scythe": 0.42}

static func build_model(parent: Node3D, weapon: String, left_hand := false, opts := {}) -> Dictionary:
	weapon = valid(weapon)
	var root := Node3D.new()
	parent.add_child(root)
	var accent_c: Color = opts.get("accent", Color(0.08, 0.55, 0.56))
	var steel := LowPoly.mat(Color(0.74, 0.77, 0.82), 0.26, 0.85)
	steel.emission_enabled = true
	steel.emission = Color(1.0, 0.72, 0.3)
	steel.emission_energy_multiplier = 0.0
	var edge := LowPoly.mat(Color(0.93, 0.95, 0.98), 0.16, 0.9)
	var fuller := LowPoly.mat(Color(0.52, 0.55, 0.6), 0.32, 0.85)
	# 청동 (결속 프레임). 이름은 예전 그대로 brass
	var brass := LowPoly.mat(Color(0.56, 0.39, 0.25), 0.42, 0.75)
	# 상아 (블렌더 모델의 자루·코등이·몸통)
	var ivory := LowPoly.mat(Color(0.86, 0.8, 0.67), 0.55)
	var leather := LowPoly.mat(Color(0.26, 0.15, 0.09), 0.9)
	var dark := LowPoly.mat(Color(0.17, 0.18, 0.21), 0.45, 0.65)
	var wood := LowPoly.mat(Color(0.47, 0.3, 0.16), 0.75)
	var wood_dark := LowPoly.mat(Color(0.3, 0.18, 0.1), 0.8)
	var accent := LowPoly.mat(accent_c, 0.75)
	var gem := LowPoly.mat(accent_c.lightened(0.25), 0.15, 0.3)
	gem.emission_enabled = true
	gem.emission = accent_c
	gem.emission_energy_multiplier = 0.35
	var tip_y := 0.6
	var blade_len := 0.7
	var glow_mat := steel
	var bow_parts := {}
	var part := weapon   # 모델 파일 이름 (방패는 왼손 것이 따로 있다)
	var extra := {}   # 무기마다 따로 만드는 재질 (블렌더 모델의 같은 이름 재질에 쓴다)
	match weapon:
		"sword":
			# 감개를 감은 손잡이, 보석 박힌 폼멜, 끝이 휜 코등이, 홈이 파인 날
			LowPoly.part(root, LowPoly.cyl(0.021, 0.024, 0.2, 6), leather)
			for i in 3:
				LowPoly.part(root, LowPoly.cyl(0.026, 0.026, 0.018, 6), accent, Vector3(0, -0.06 + i * 0.06, 0))
			LowPoly.part(root, LowPoly.sphere(0.036, 6, 4), brass, Vector3(0, -0.125, 0))
			LowPoly.part(root, LowPoly.sphere(0.016, 6, 3), gem, Vector3(0, -0.125, -0.03))
			LowPoly.part(root, LowPoly.box(Vector3(0.2, 0.032, 0.05)), brass, Vector3(0, 0.115, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.07, 0.03, 0.035)), brass, Vector3(0.12, 0.13, 0), Vector3(0, 0, 28))
			LowPoly.part(root, LowPoly.box(Vector3(0.07, 0.03, 0.035)), brass, Vector3(-0.12, 0.13, 0), Vector3(0, 0, -28))
			LowPoly.part(root, LowPoly.box(Vector3(0.05, 0.05, 0.03)), dark, Vector3(0, 0.15, 0))
			_blade(root, 0.064, 0.78, 0.016, 0.17, 0.13, steel, edge, fuller)
			tip_y = 0.98
			blade_len = 0.8
		"greatsword":
			# 두 손 손잡이, 넓은 날, 날 밑의 걸쇠 가시, 각진 코등이
			LowPoly.part(root, LowPoly.cyl(0.026, 0.03, 0.44, 6), leather, Vector3(0, -0.09, 0))
			for i in 4:
				LowPoly.part(root, LowPoly.cyl(0.032, 0.032, 0.02, 6), accent, Vector3(0, -0.26 + i * 0.1, 0))
			LowPoly.part(root, LowPoly.cyl(0.05, 0.035, 0.07, 6), dark, Vector3(0, -0.34, 0))
			LowPoly.part(root, LowPoly.sphere(0.022, 6, 3), gem, Vector3(0, -0.38, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.36, 0.055, 0.075)), dark, Vector3(0, 0.15, 0))
			LowPoly.part(root, LowPoly.prism(Vector3(0.09, 0.08, 0.07)), dark, Vector3(0.21, 0.15, 0), Vector3(0, 0, -90))
			LowPoly.part(root, LowPoly.prism(Vector3(0.09, 0.08, 0.07)), dark, Vector3(-0.21, 0.15, 0), Vector3(0, 0, 90))
			LowPoly.part(root, LowPoly.box(Vector3(0.09, 0.14, 0.03)), dark, Vector3(0, 0.24, 0))
			# 걸쇠 가시 (날 밑에서 옆으로)
			LowPoly.part(root, LowPoly.prism(Vector3(0.05, 0.07, 0.02)), steel, Vector3(0.075, 0.33, 0), Vector3(0, 0, -100))
			LowPoly.part(root, LowPoly.prism(Vector3(0.05, 0.07, 0.02)), steel, Vector3(-0.075, 0.33, 0), Vector3(0, 0, 100))
			_blade(root, 0.13, 1.05, 0.024, 0.31, 0.22, steel, edge, fuller)
			tip_y = 1.2
			blade_len = 1.05
		"daggers":
			# 짧고 살짝 휜 날, 손가락 보호대
			LowPoly.part(root, LowPoly.cyl(0.019, 0.022, 0.13, 6), leather)
			LowPoly.part(root, LowPoly.cyl(0.024, 0.024, 0.016, 6), accent, Vector3(0, 0.0, 0))
			LowPoly.part(root, LowPoly.sphere(0.027, 6, 4), dark, Vector3(0, -0.08, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.12, 0.024, 0.04)), dark, Vector3(0, 0.075, 0))
			# 손가락 보호대 (손잡이를 감싸는 고리)
			LowPoly.part(root, LowPoly.box(Vector3(0.012, 0.15, 0.014)), dark, Vector3(0.05, 0.0, 0), Vector3(0, 0, 4))
			LowPoly.part(root, LowPoly.box(Vector3(0.05, 0.012, 0.014)), dark, Vector3(0.03, -0.075, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.054, 0.2, 0.012)), steel, Vector3(0.004, 0.18, 0), Vector3(0, 0, -2))
			LowPoly.part(root, LowPoly.box(Vector3(0.048, 0.16, 0.012)), steel, Vector3(0.012, 0.35, 0), Vector3(0, 0, -7))
			LowPoly.part(root, LowPoly.box(Vector3(0.01, 0.34, 0.016)), edge, Vector3(0.034, 0.26, 0), Vector3(0, 0, -4))
			LowPoly.part(root, LowPoly.box(Vector3(0.016, 0.26, 0.014)), fuller, Vector3(0.0, 0.24, 0), Vector3(0, 0, -4))
			LowPoly.part(root, LowPoly.prism(Vector3(0.048, 0.1, 0.012)), steel, Vector3(0.03, 0.48, 0), Vector3(0, 0, -10))
			tip_y = 0.4
			blade_len = 0.38
		"spear":
			# 쇠띠를 두른 나무 자루, 잎 모양 창날과 가운데 등줄, 날개 돌기, 포인트 색 술
			LowPoly.part(root, LowPoly.cyl(0.022, 0.025, 1.72, 7), wood, Vector3(0, 0.25, 0))
			LowPoly.part(root, LowPoly.cyl(0.028, 0.028, 0.16, 7), leather, Vector3(0, 0.0, 0))
			LowPoly.part(root, LowPoly.cyl(0.027, 0.027, 0.12, 7), leather, Vector3(0, -0.45, 0))
			for y in [-0.3, 0.35, 0.7]:
				LowPoly.part(root, LowPoly.cyl(0.027, 0.027, 0.025, 7), dark, Vector3(0, y, 0))
			LowPoly.part(root, LowPoly.cyl(0.028, 0.012, 0.1, 6), dark, Vector3(0, -0.64, 0))
			LowPoly.part(root, LowPoly.cyl(0.032, 0.026, 0.12, 7), dark, Vector3(0, 1.13, 0))
			# 술
			for i in 6:
				var a := TAU * float(i) / 6.0
				LowPoly.part(root, LowPoly.cyl(0.012, 0.004, 0.16, 4), accent, Vector3(cos(a) * 0.03, 1.02, sin(a) * 0.03), Vector3(sin(a) * 18.0, 0, -cos(a) * 18.0))
			LowPoly.part(root, LowPoly.cyl(0.04, 0.03, 0.04, 7), accent, Vector3(0, 1.09, 0))
			# 날개 돌기
			LowPoly.part(root, LowPoly.prism(Vector3(0.05, 0.06, 0.018)), dark, Vector3(0.05, 1.2, 0), Vector3(0, 0, -95))
			LowPoly.part(root, LowPoly.prism(Vector3(0.05, 0.06, 0.018)), dark, Vector3(-0.05, 1.2, 0), Vector3(0, 0, 95))
			LowPoly.part(root, LowPoly.box(Vector3(0.08, 0.22, 0.016)), steel, Vector3(0, 1.32, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.016, 0.36, 0.026)), fuller, Vector3(0, 1.36, 0))
			LowPoly.part(root, LowPoly.prism(Vector3(0.08, 0.2, 0.016)), steel, Vector3(0, 1.53, 0))
			LowPoly.part(root, LowPoly.prism(Vector3(0.08, 0.06, 0.016)), steel, Vector3(0, 1.2, 0), Vector3(0, 0, 180))
			tip_y = 1.55
			blade_len = 0.45
		"staff":
			# 양 끝에 쇠 마개, 가운데 감개 두 곳, 나뭇결 띠. 손잡이(0)가 가운데라 위아래로 뻗는다
			LowPoly.part(root, LowPoly.cyl(0.026, 0.026, 1.9, 8), wood, Vector3(0, 0.05, 0))
			for y in [-0.62, -0.3, 0.42, 0.72]:
				LowPoly.part(root, LowPoly.cyl(0.0275, 0.0275, 0.05, 8), wood_dark, Vector3(0, y, 0))
			LowPoly.part(root, LowPoly.cyl(0.03, 0.03, 0.2, 8), accent, Vector3(0, 0.0, 0))
			LowPoly.part(root, LowPoly.cyl(0.03, 0.03, 0.16, 8), accent, Vector3(0, -0.5, 0))
			for y in [0.1, -0.1, -0.42, -0.58]:
				LowPoly.part(root, LowPoly.cyl(0.032, 0.032, 0.012, 8), leather, Vector3(0, y, 0))
			# 쇠 마개 (위쪽은 빛난다 = 때리는 쪽)
			LowPoly.part(root, LowPoly.cyl(0.033, 0.03, 0.14, 8), steel, Vector3(0, 0.95, 0))
			LowPoly.part(root, LowPoly.cyl(0.02, 0.033, 0.035, 8), steel, Vector3(0, 1.04, 0))
			LowPoly.part(root, LowPoly.cyl(0.036, 0.036, 0.02, 8), dark, Vector3(0, 0.87, 0))
			LowPoly.part(root, LowPoly.cyl(0.03, 0.033, 0.14, 8), steel, Vector3(0, -0.85, 0))
			LowPoly.part(root, LowPoly.cyl(0.033, 0.02, 0.035, 8), steel, Vector3(0, -0.94, 0))
			LowPoly.part(root, LowPoly.cyl(0.036, 0.036, 0.02, 8), dark, Vector3(0, -0.77, 0))
			tip_y = 1.0
			blade_len = 0.9
		"shuriken":
			# 손에 쥔 수리검 한 장 (네 갈래 별). 날은 +Y 쪽으로 한 갈래가 튀어나온다
			var star := Node3D.new()
			star.position = Vector3(0, 0.07, 0)
			star.rotation_degrees = Vector3(0, 0, 45)
			root.add_child(star)
			var sm := MeshInstance3D.new()
			sm.mesh = shuriken_mesh()
			# 평평한 날이 하늘빛에 어둡게 보이지 않도록 덜 반짝이는 쇠
			steel.albedo_color = Color(0.86, 0.88, 0.92)
			steel.metallic = 0.45
			steel.roughness = 0.35
			sm.material_override = steel
			sm.scale = Vector3.ONE * 1.5
			sm.rotation_degrees = Vector3(90, 0, 0)
			star.add_child(sm)
			# 손잡이 대신 감개를 감은 가운데 고리
			LowPoly.part(root, LowPoly.cyl(0.02, 0.02, 0.06, 6), leather, Vector3(0, 0.0, 0))
			LowPoly.part(root, LowPoly.cyl(0.024, 0.024, 0.015, 6), accent, Vector3(0, 0.02, 0))
			tip_y = 0.19
			blade_len = 0.2
		"kusarigama":
			# 낫: 감개를 감은 나무 자루 위에 옆으로 휜 날. 자루 끝 고리에서 사슬이 늘어진다 (쇠뭉치는 왼손)
			LowPoly.part(root, LowPoly.cyl(0.02, 0.023, 0.36, 7), wood, Vector3(0, 0.08, 0))
			for y in [-0.04, 0.04, 0.12]:
				LowPoly.part(root, LowPoly.cyl(0.025, 0.025, 0.022, 7), accent, Vector3(0, y, 0))
			LowPoly.part(root, LowPoly.cyl(0.026, 0.022, 0.05, 7), dark, Vector3(0, 0.27, 0))
			LowPoly.part(root, LowPoly.cyl(0.018, 0.026, 0.03, 7), brass, Vector3(0, -0.115, 0))
			LowPoly.part(root, LowPoly.sphere(0.012, 6, 3), gem, Vector3(0, 0.27, 0.025))
			# 날은 자루 끝에서 옆(-X)으로 뻗어 아래로 휜다 (YZ 평면에 그린 뒤 돌려 붙인다)
			var bl := Node3D.new()
			bl.rotation_degrees = Vector3(0, 90, 0)
			root.add_child(bl)
			var pts := [Vector3(0, 0.27, 0.01), Vector3(0, 0.285, -0.08), Vector3(0, 0.28, -0.17),
					Vector3(0, 0.25, -0.25), Vector3(0, 0.2, -0.31), Vector3(0, 0.14, -0.335)]
			for i in pts.size() - 1:
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[i + 1]
				var k := float(i) / float(pts.size() - 2)
				var w := lerpf(0.06, 0.02, k)
				_seg(bl, a, b, Vector3(0.012, w, 0.0), steel, Vector3(0, w * 0.15, 0))
				# 안쪽(아래)으로 밝은 날
				_seg(bl, a, b, Vector3(0.007, w * 0.3, 0.0), edge, Vector3(0, -w * 0.45, 0))
			LowPoly.part(bl, LowPoly.prism(Vector3(0.012, 0.05, 0.02)), steel, Vector3(0, 0.12, -0.345), Vector3(90, 0, 180))
			# 자루 끝 고리와 늘어진 사슬 몇 마디
			var ring := MeshInstance3D.new()
			ring.mesh = chain_link_mesh()
			ring.material_override = dark
			ring.position = Vector3(0, -0.145, 0)
			ring.scale = Vector3.ONE * 1.3
			ring.set_meta("keep", true)
			root.add_child(ring)
			for i in 4:
				var lk := MeshInstance3D.new()
				lk.mesh = chain_link_mesh()
				lk.material_override = steel
				lk.position = Vector3(0, -0.175 - i * 0.026, 0.0)
				lk.rotation_degrees = Vector3(0, 90 * (i % 2), 0)
				lk.set_meta("keep", true)
				root.add_child(lk)
			tip_y = 0.24
			blade_len = 0.34
		"bow":
			# 활: 가운데를 쥐고 두 활대가 위아래로 휘어 뻗는다. 앞(-Z)으로 불룩하고 시위는 뒤(+Z)
			var limb := LowPoly.mat(Color(0.86, 0.8, 0.67) if model_mesh("bow") != null else Color(0.32, 0.2, 0.12), 0.55)
			var horn := LowPoly.mat(Color(0.12, 0.1, 0.09), 0.5, 0.2)
			extra.limb = limb
			extra.horn = horn
			var prof := []
			for i in 8:
				var t := float(i) / 7.0
				# 가운데가 앞으로, 끝은 시위 쪽으로 돌아오다 마지막에 살짝 앞으로 젖혀진다 (반곡궁)
				var z := -0.075 + 0.085 * t * t - (0.05 * pow(maxf(t - 0.72, 0.0) / 0.28, 2.0))
				prof.append(Vector2(0.075 + t * 0.55, z))
			for sgn in [1.0, -1.0]:
				for i in prof.size() - 1:
					var p0: Vector2 = prof[i]
					var p1: Vector2 = prof[i + 1]
					var k := float(i) / float(prof.size() - 2)
					_seg(root, Vector3(0, p0.x * sgn, p0.y), Vector3(0, p1.x * sgn, p1.y),
							Vector3(lerpf(0.036, 0.018, k), 0.0, lerpf(0.022, 0.014, k)), horn if i >= prof.size() - 2 else limb)
				# 활대 가운데 띠 (포인트 색)
				LowPoly.part(root, LowPoly.box(Vector3(0.04, 0.03, 0.026)), accent, Vector3(0, 0.25 * sgn, -0.066))
			# 손잡이
			LowPoly.part(root, LowPoly.cyl(0.022, 0.022, 0.16, 7), leather, Vector3(0, 0, -0.075))
			LowPoly.part(root, LowPoly.box(Vector3(0.03, 0.03, 0.03)), brass, Vector3(0.022, 0.085, -0.075))
			LowPoly.part(root, LowPoly.sphere(0.012, 6, 3), gem, Vector3(0, 0.0, -0.1))
			var top3 := Vector3(0, (prof[7] as Vector2).x, (prof[7] as Vector2).y)
			var bot3 := Vector3(0, -top3.y, top3.z)
			var smat := LowPoly.mat(Color(0.9, 0.86, 0.74), 0.8)
			var s1 := MeshInstance3D.new()
			s1.mesh = LowPoly.box(Vector3(0.005, 0.005, 1.0))
			s1.material_override = smat
			root.add_child(s1)
			var s2 := MeshInstance3D.new()
			s2.mesh = s1.mesh
			s2.material_override = smat
			root.add_child(s2)
			var nock := Node3D.new()
			root.add_child(nock)
			for keep in [s1, s2, nock]:
				keep.set_meta("keep", true)
			var arrow := build_arrow(nock, accent_c)
			arrow.position = Vector3(0, 0, -0.03)
			bow_parts = {"top": top3, "bot": bot3, "s1": s1, "s2": s2, "nock": nock, "arrow": arrow, "rest_z": top3.z}
			glow_mat = limb
			limb.emission_enabled = true
			limb.emission = Color(1.0, 0.72, 0.3)
			limb.emission_energy_multiplier = 0.0
			tip_y = top3.y
			blade_len = 0.6
		"hammer":
			# 전쟁 망치: 쇠띠를 두른 긴 자루, 한쪽은 넓은 때리는 면, 다른 쪽은 짧은 뿔. 가운데에 빛나는 보석
			LowPoly.part(root, LowPoly.cyl(0.025, 0.029, 1.22, 7), wood_dark, Vector3(0, 0.17, 0))
			LowPoly.part(root, LowPoly.cyl(0.031, 0.031, 0.2, 7), leather, Vector3(0, 0.0, 0))
			LowPoly.part(root, LowPoly.cyl(0.031, 0.031, 0.16, 7), leather, Vector3(0, -0.32, 0))
			for y in [-0.12, 0.3, 0.55]:
				LowPoly.part(root, LowPoly.cyl(0.032, 0.032, 0.025, 7), dark, Vector3(0, y, 0))
			LowPoly.part(root, LowPoly.cyl(0.045, 0.03, 0.07, 7), brass, Vector3(0, -0.46, 0))
			LowPoly.part(root, LowPoly.sphere(0.018, 6, 3), gem, Vector3(0, -0.5, 0))
			# 머리 (자루 끝, X 쪽으로 길다). 머리만 따로 묶어 크게
			var hy := 0.86
			var hd := Node3D.new()
			hd.position = Vector3(0, hy, 0)
			hd.scale = Vector3.ONE * 1.3
			root.add_child(hd)
			LowPoly.part(hd, LowPoly.box(Vector3(0.2, 0.17, 0.17)), steel)
			# 넓은 때리는 면 (+X) 과 테두리
			LowPoly.part(hd, LowPoly.box(Vector3(0.1, 0.22, 0.22)), steel, Vector3(0.14, 0, 0))
			LowPoly.part(hd, LowPoly.box(Vector3(0.025, 0.235, 0.235)), dark, Vector3(0.2, 0, 0))
			LowPoly.part(hd, LowPoly.box(Vector3(0.02, 0.18, 0.18)), edge, Vector3(0.215, 0, 0))
			# 반대쪽 짧은 뿔 (-X)
			LowPoly.part(hd, LowPoly.box(Vector3(0.06, 0.13, 0.13)), dark, Vector3(-0.12, 0, 0))
			LowPoly.part(hd, LowPoly.prism(Vector3(0.1, 0.12, 0.1)), steel, Vector3(-0.2, 0, 0), Vector3(0, 0, 90))
			# 포인트 색 띠와 보석 (앞뒤 두 면)
			LowPoly.part(hd, LowPoly.box(Vector3(0.05, 0.18, 0.18)), accent, Vector3(0.04, 0, 0))
			for z in [-0.09, 0.09]:
				LowPoly.part(hd, LowPoly.sphere(0.03, 8, 5), gem, Vector3(-0.02, 0, z))
			# 머리 위 꼭지
			LowPoly.part(hd, LowPoly.cyl(0.02, 0.035, 0.05, 6), brass, Vector3(0, 0.1, 0))
			tip_y = hy
			blade_len = 0.3
		"pistol":
			# 회전식 권총: 손잡이(+Y 가 위)를 쥐고, 총열은 주먹 위에서 앞(-Z)으로. 황동 테와 포인트 색 손잡이
			var gy := 0.075   # 총열 높이
			var grip := LowPoly.part(root, LowPoly.box(Vector3(0.036, 0.13, 0.05)), wood_dark, Vector3(0, -0.005, 0.012))
			grip.rotation_degrees = Vector3(-14, 0, 0)
			LowPoly.part(root, LowPoly.box(Vector3(0.04, 0.03, 0.054)), accent, Vector3(0, -0.06, 0.026), Vector3(-14, 0, 0))
			LowPoly.part(root, LowPoly.sphere(0.012, 6, 3), gem, Vector3(0.02, 0.0, 0.012))
			# 몸통과 탄창 (회전하는 원통)
			LowPoly.part(root, LowPoly.box(Vector3(0.042, 0.05, 0.11)), dark, Vector3(0, gy - 0.005, 0.0))
			LowPoly.part(root, LowPoly.cyl(0.032, 0.032, 0.06, 8), steel, Vector3(0, gy - 0.008, -0.03), Vector3(90, 0, 0))
			LowPoly.part(root, LowPoly.cyl(0.034, 0.034, 0.012, 8), brass, Vector3(0, gy - 0.008, -0.003), Vector3(90, 0, 0))
			# 총열 (위에 가늠쇠 줄)
			LowPoly.part(root, LowPoly.cyl(0.014, 0.016, 0.17, 8), steel, Vector3(0, gy, -0.145), Vector3(90, 0, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.01, 0.012, 0.17)), dark, Vector3(0, gy + 0.016, -0.145))
			LowPoly.part(root, LowPoly.cyl(0.018, 0.018, 0.018, 8), brass, Vector3(0, gy, -0.228), Vector3(90, 0, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.006, 0.014, 0.01)), brass, Vector3(0, gy + 0.024, -0.22))
			# 공이치기 (뒤) 와 방아쇠울
			LowPoly.part(root, LowPoly.box(Vector3(0.012, 0.03, 0.02)), dark, Vector3(0, gy + 0.02, 0.06), Vector3(-30, 0, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.008, 0.008, 0.06)), dark, Vector3(0, gy - 0.06, -0.02))
			LowPoly.part(root, LowPoly.box(Vector3(0.008, 0.04, 0.008)), dark, Vector3(0, gy - 0.045, -0.05))
			tip_y = gy
			blade_len = 0.12
		"magic":
			# 마법 지팡이: 비틀린 나무 자루, 세 갈래 손이 감싼 빛나는 수정. 수정은 캐릭터 색으로 빛난다
			LowPoly.part(root, LowPoly.cyl(0.02, 0.026, 1.4, 7), wood, Vector3(0, 0.26, 0))
			LowPoly.part(root, LowPoly.cyl(0.029, 0.029, 0.18, 7), leather, Vector3(0, 0.0, 0))
			for y in [0.42, 0.62, 0.82]:
				LowPoly.part(root, LowPoly.cyl(0.027, 0.027, 0.018, 7), brass, Vector3(0, y, 0))
			LowPoly.part(root, LowPoly.cyl(0.03, 0.012, 0.08, 6), brass, Vector3(0, -0.48, 0))
			# 비틀린 덩굴 (자루를 감아 오른다)
			for i in 6:
				var a := float(i) * 1.1
				LowPoly.part(root, LowPoly.box(Vector3(0.012, 0.09, 0.012)), wood_dark,
						Vector3(cos(a) * 0.026, 0.12 + i * 0.1, sin(a) * 0.026), Vector3(0, -rad_to_deg(a), 22))
			# 세 갈래 손과 수정
			var cy := 1.1
			LowPoly.part(root, LowPoly.cyl(0.04, 0.026, 0.06, 7), brass, Vector3(0, 0.97, 0))
			for i in 3:
				var a2 := TAU * float(i) / 3.0
				var prong := LowPoly.part(root, LowPoly.box(Vector3(0.018, 0.2, 0.018)), brass,
						Vector3(cos(a2) * 0.07, cy - 0.03, sin(a2) * 0.07))
				prong.rotation = Vector3(sin(a2) * 0.3, 0, -cos(a2) * 0.3)
			var crystal := LowPoly.mat(accent_c.lightened(0.35), 0.1, 0.2)
			crystal.emission_enabled = true
			crystal.emission = accent_c.lightened(0.2)
			crystal.emission_energy_multiplier = 1.4
			extra.crystal = crystal
			LowPoly.part(root, LowPoly.cyl(0.0, 0.07, 0.14, 6), crystal, Vector3(0, cy + 0.07, 0))
			LowPoly.part(root, LowPoly.cyl(0.07, 0.0, 0.1, 6), crystal, Vector3(0, cy - 0.05, 0))
			# 수정 둘레를 도는 작은 고리
			LowPoly.part(root, LowPoly.cyl(0.095, 0.095, 0.012, 12), brass, Vector3(0, cy, 0), Vector3(12, 0, 8))
			# 공격할 때는 황동 장식이 달아오른다 (수정은 늘 빛난다)
			brass.emission_enabled = true
			brass.emission = Color(1.0, 0.72, 0.3)
			brass.emission_energy_multiplier = 0.0
			glow_mat = brass
			tip_y = cy
			blade_len = 0.4
		"fists":
			# 붕대를 감은 주먹. 앞(-Z)이 주먹 머리. 손잡이 기준점 = 손목
			var skin := LowPoly.mat(opts.get("skin", Color(0.86, 0.66, 0.5)), 0.7)
			var wrap := LowPoly.mat(Color(0.93, 0.9, 0.84), 0.9)
			_fist(root, skin, wrap, accent)
			glow_mat = wrap
			wrap.emission_enabled = true
			wrap.emission = Color(1.0, 0.72, 0.3)
			wrap.emission_energy_multiplier = 0.0
			tip_y = 0.0
			blade_len = 0.1
		"shield":
			# 오른손: 넓고 짧은 돌격검 / 왼손: 육각 방패 (손잡이 막대를 쥐면 앞면(-Z)이 주먹 앞을 본다)
			if left_hand:
				part = "shield_l"
				LowPoly.part(root, LowPoly.cyl(0.016, 0.016, 0.16, 6), leather)
				LowPoly.part(root, LowPoly.cyl(0.3, 0.3, 0.03, 6), ivory, Vector3(0, -0.02, -0.08), Vector3(90, 0, 0))
				LowPoly.part(root, LowPoly.cyl(0.08, 0.08, 0.05, 6), gem, Vector3(0, -0.02, -0.1), Vector3(90, 0, 0))
				brass.emission_enabled = true
				brass.emission = accent_c
				brass.emission_energy_multiplier = 0.0
				glow_mat = brass
				tip_y = 0.3
				blade_len = 0.6
			else:
				LowPoly.part(root, LowPoly.cyl(0.02, 0.022, 0.16, 6), leather)
				LowPoly.part(root, LowPoly.box(Vector3(0.18, 0.03, 0.04)), brass, Vector3(0, 0.08, 0))
				_blade(root, 0.07, 0.62, 0.016, 0.14, 0.12, steel, edge, fuller)
				tip_y = 0.78
				blade_len = 0.66
		"scythe":
			# 긴 자루 끝에서 옆(-X)으로 뻗은 큰 초승달 날
			LowPoly.part(root, LowPoly.cyl(0.021, 0.024, 1.85, 8), wood, Vector3(0, 0.28, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.1, 0.12, 0.05)), brass, Vector3(0, 1.155, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.4, 0.1, 0.016)), steel, Vector3(-0.22, 1.18, 0))
			LowPoly.part(root, LowPoly.box(Vector3(0.36, 0.08, 0.012)), steel, Vector3(-0.56, 1.03, 0), Vector3(0, 0, 45))
			tip_y = 1.1
			blade_len = 0.8
		"fan":
			# 활짝 편 쇠살 부채
			LowPoly.part(root, LowPoly.cyl(0.018, 0.018, 0.14, 6), leather)
			for i in 7:
				var fa := deg_to_rad(-60.0 + 20.0 * i)
				LowPoly.part(root, LowPoly.box(Vector3(0.09, 0.32, 0.012)), ivory if i % 2 == 0 else accent,
						Vector3(sin(fa) * 0.22, 0.07 + cos(fa) * 0.22, 0), Vector3(0, 0, -rad_to_deg(fa)))
			tip_y = 0.5
			blade_len = 0.38
	_use_model(root, part, {"steel": steel, "edge": edge, "fuller": fuller, "brass": brass, "leather": leather, "dark": dark,
			"wood": wood, "wood_dark": wood_dark, "ivory": ivory, "accent": accent, "gem": gem, "crystal": extra.get("crystal", gem),
			"limb": extra.get("limb", wood), "horn": extra.get("horn", dark)})
	var grip2: Node3D = null
	if GRIP2.has(weapon):
		grip2 = Node3D.new()
		grip2.position = Vector3(0, float(GRIP2[weapon]), 0)
		root.add_child(grip2)
	if opts.has("glove") and weapon == "bow":
		_bow_hand(root, opts.glove, opts.get("sleeve", leather))
	elif opts.has("glove") and weapon != "fists":
		_grip_hand(root, 0.0, opts.glove, opts.get("sleeve", leather))
		if grip2 != null:
			_grip_hand(root, float(GRIP2[weapon]) + (0.0 if weapon == "greatsword" else 0.0), opts.glove, null)
	if left_hand and part == weapon:
		root.scale = Vector3(-1, 1, 1)
	var tip := Node3D.new()
	tip.position = Vector3(0, tip_y, 0) if weapon != "fists" else Vector3(0, 0, -0.1)
	if weapon == "kusarigama":
		tip.position = Vector3(-0.3, 0.17, 0)   # 낫 날 끝
	elif weapon == "pistol":
		tip.position = Vector3(0, 0.075, -0.24)   # 총구
	elif weapon == "scythe":
		tip.position = Vector3(-0.72, 0.86, 0)   # 낫 날 끝
	root.add_child(tip)
	var out := {"root": root, "tip": tip, "mat": glow_mat, "len": blade_len, "grip2": grip2}
	if not bow_parts.is_empty():
		out.bow = bow_parts
		set_bow_draw(out, 0.0)
	return out


## 격투가 손목 보호대 (assets/weapons/fists.glb): 상아 팔 덮개 + 손등 결속 보석 + 청동 너클 띠.
## 손 공간(+Y 팔꿈치 쪽, +X 손등)에 붙인다. glow = 힘을 모으면 달아오르는 재질 (상아 자리에 쓴다). 모델이 없으면 null.
static func gauntlet(hand: Node3D, pos: Vector3, glow: Material, accent_c: Color, left := false, size := 1.0) -> MeshInstance3D:
	var mesh := model_mesh("fists")
	if mesh == null:
		return null
	var gem := LowPoly.mat(accent_c.lightened(0.25), 0.15, 0.3)
	gem.emission_enabled = true
	gem.emission = accent_c
	gem.emission_energy_multiplier = 0.35
	var mats := {"ivory": glow, "brass": LowPoly.mat(Color(0.56, 0.39, 0.25), 0.42, 0.75),
			"leather": LowPoly.mat(Color(0.26, 0.15, 0.09), 0.9), "gem": gem}
	var mi := MeshInstance3D.new()
	mi.name = "Gauntlet"
	mi.mesh = mesh
	for i in mesh.get_surface_count():
		var sm := mesh.surface_get_material(i)
		var key := sm.resource_name if sm else ""
		if mats.has(key):
			mi.set_surface_override_material(i, mats[key])
	mi.position = pos
	mi.scale = Vector3(-size if left else size, size, size)
	hand.add_child(mi)
	return mi


## 블렌더로 만든 무기 모델 (assets/weapons/<무기>.glb, tools/blender/make_weapons.py). 있으면 기본 도형으로 조립한
## 모양을 지우고(시위·화살·사슬처럼 움직이는 것은 남긴다) 모델 하나로 바꾼다. 모델의 재질 이름대로 게임 재질을 입혀
## 캐릭터 포인트 색과 공격 때 달아오르는 빛이 그대로 산다.
static var _models := {}

static func model_mesh(weapon: String) -> Mesh:
	if not _models.has(weapon):
		var path := "res://assets/weapons/%s.glb" % weapon
		var mesh: Mesh = null
		if ResourceLoader.exists(path):
			var inst := (load(path) as PackedScene).instantiate()
			var found := inst.find_children("*", "MeshInstance3D", true, false)
			if not found.is_empty():
				mesh = (found[0] as MeshInstance3D).mesh
			inst.free()
		_models[weapon] = mesh
	return _models[weapon]


static func _use_model(root: Node3D, weapon: String, mats: Dictionary) -> void:
	var mesh := model_mesh(weapon)
	if mesh == null:
		return
	for c in root.get_children():
		if not c.has_meta("keep"):
			root.remove_child(c)
			c.free()
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = mesh
	for i in mesh.get_surface_count():
		var sm := mesh.surface_get_material(i)
		var key := sm.resource_name if sm else ""
		if mats.has(key):
			mi.set_surface_override_material(i, mats[key])
	root.add_child(mi)
	root.move_child(mi, 0)
	if weapon == "hammer":
		# 때리는 면이 휘두르는 쪽을 보게 (서 있을 땐 왼쪽)
		var tw := HammerTwist.new()
		tw.model = mi
		tw.root = root
		root.add_child(tw)


## 1인칭 손 재질: 옷차림(BodyRig.OUTFIT)에 맞춘 장갑, 소매, 그리고 맨몸 발차기 다리의 신발/바지
static func fp_hand_mats(_weapon: String, b: CharacterBuild) -> Dictionary:
	# 무기와 상관없이 캐릭터가 고른 팔/다리/신발 모양을 따른다 (3인칭 몸과 같은 재질)
	var m := BodyRig.make_mats(b)
	var arm: Array = BodyRig.ARM_LOOK.get(b.part("arms"), BodyRig.ARM_LOOK.knight)
	var leg: Array = BodyRig.LEG_LOOK.get(b.part("legs"), BodyRig.LEG_LOOK.knight)
	return {"glove": m[arm[2]], "sleeve": m[arm[1]], "boot": m[BodyRig.FEET_LOOK.get(b.part("feet"), "leather")],
			"pants": m[leg[0]], "wrap": m.cloth}


## 홈이 파인 곧은 칼날. y0 = 날이 시작하는 높이
static func _blade(root: Node3D, w: float, length: float, t: float, y0: float, tip_len: float,
		steel: Material, edge: Material, fuller: Material) -> void:
	var body_len := length - tip_len
	var cy := y0 + body_len * 0.5
	LowPoly.part(root, LowPoly.box(Vector3(w * 0.72, body_len, t)), steel, Vector3(0, cy, 0))
	# 양날 (조금 얇고 밝다)
	for s in [-1.0, 1.0]:
		LowPoly.part(root, LowPoly.box(Vector3(w * 0.16, body_len, t * 0.6)), edge, Vector3(w * 0.42 * s, cy, 0))
	# 가운데 홈
	LowPoly.part(root, LowPoly.box(Vector3(w * 0.2, body_len * 0.78, t * 1.12)), fuller, Vector3(0, y0 + body_len * 0.42, 0))
	LowPoly.part(root, LowPoly.prism(Vector3(w, tip_len, t)), steel, Vector3(0, y0 + body_len + tip_len * 0.5, 0))


## 1인칭: 손잡이(+Y 축)를 감아쥔 장갑 손. sleeve 가 있으면 손목 소매도
static func _grip_hand(root: Node3D, y: float, glove: Material, sleeve: Variant) -> void:
	var h := Node3D.new()
	h.position = Vector3(0, y, 0)
	root.add_child(h)
	# 손바닥 + 손가락 마디 (손잡이를 앞에서 감싼다)
	LowPoly.part(h, LowPoly.box(Vector3(0.075, 0.095, 0.06)), glove, Vector3(0.0, 0.0, 0.032))
	for i in 4:
		LowPoly.part(h, LowPoly.box(Vector3(0.068, 0.022, 0.03)), glove, Vector3(-0.004, 0.035 - i * 0.023, -0.03), Vector3(0, 0, 0))
	LowPoly.part(h, LowPoly.box(Vector3(0.032, 0.05, 0.03)), glove, Vector3(-0.045, 0.03, 0.0), Vector3(0, 0, -25))
	if sleeve != null:
		LowPoly.part(h, LowPoly.cyl(0.05, 0.045, 0.06, 7), glove, Vector3(0.0, -0.06, 0.04), Vector3(-20, 0, 0))
		LowPoly.part(h, LowPoly.cyl(0.058, 0.052, 0.22, 7), sleeve, Vector3(0.0, -0.18, 0.08), Vector3(-20, 0, 0))


## 1인칭 활 쥔 왼손: 손잡이를 감아쥐고, 팔뚝은 화면 왼쪽 아래(나)로 빠진다
static func _bow_hand(root: Node3D, glove: Material, sleeve: Material) -> void:
	var h := Node3D.new()
	h.position = Vector3(0, 0, -0.075)
	root.add_child(h)
	LowPoly.part(h, LowPoly.box(Vector3(0.07, 0.095, 0.06)), glove, Vector3(-0.012, 0.0, 0.03))
	for i in 4:
		LowPoly.part(h, LowPoly.box(Vector3(0.06, 0.021, 0.028)), glove, Vector3(0.012, 0.034 - i * 0.023, -0.03))
	LowPoly.part(h, LowPoly.box(Vector3(0.03, 0.045, 0.028)), glove, Vector3(0.03, 0.05, 0.0), Vector3(0, 0, -25))
	# 팔뚝: 손에서 뒤(+Z)·아래·왼쪽으로
	var axis := Vector3(-0.8, -0.45, 0.4).normalized()
	var arm := LowPoly.part(h, LowPoly.cyl(0.05, 0.044, 0.34, 7), sleeve, Vector3(-0.012, 0.0, 0.03) + axis * 0.2)
	arm.basis = Basis(Quaternion(Vector3.UP, axis))
	var cuff := LowPoly.part(h, LowPoly.cyl(0.048, 0.046, 0.05, 7), glove, Vector3(-0.012, 0.0, 0.03) + axis * 0.05)
	cuff.basis = Basis(Quaternion(Vector3.UP, axis))


## 붕대 감은 주먹 (앞 = -Z). 손목에서 팔뚝이 뒤(+Z)로 이어진다
static func _fist(root: Node3D, skin: Material, wrap: Material, accent: Material) -> void:
	LowPoly.part(root, LowPoly.box(Vector3(0.09, 0.085, 0.1)), wrap, Vector3(0, 0, -0.05))
	for i in 4:
		LowPoly.part(root, LowPoly.box(Vector3(0.022, 0.04, 0.034)), skin, Vector3(-0.033 + i * 0.022, 0.012, -0.105), Vector3(0, 0, 0))
	LowPoly.part(root, LowPoly.box(Vector3(0.094, 0.03, 0.03)), wrap, Vector3(0, 0.028, -0.104))
	LowPoly.part(root, LowPoly.box(Vector3(0.035, 0.03, 0.06)), skin, Vector3(-0.05, -0.025, -0.07), Vector3(0, 15, 0))
	LowPoly.part(root, LowPoly.cyl(0.045, 0.05, 0.1, 7), wrap, Vector3(0, -0.005, 0.03), Vector3(90, 0, 0))
	LowPoly.part(root, LowPoly.cyl(0.047, 0.047, 0.02, 7), accent, Vector3(0, -0.005, 0.07), Vector3(90, 0, 0))
	LowPoly.part(root, LowPoly.cyl(0.05, 0.058, 0.3, 7), skin, Vector3(0, -0.01, 0.22), Vector3(90, 0, 0))


## 수리검 별 모양 (XZ 평면, 가운데 구멍). 던지는 수리검도 같은 모양을 쓴다
static var _star_mesh: ArrayMesh = null

static func shuriken_mesh() -> ArrayMesh:
	if _star_mesh != null:
		return _star_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := 4
	var r_out := 0.085
	var r_in := 0.026
	var t := 0.007
	var ring := []
	for i in points * 2:
		var a := TAU * float(i) / float(points * 2)
		var r := r_out if i % 2 == 0 else r_in
		ring.append(Vector3(cos(a) * r, 0, sin(a) * r))
	var top := Vector3(0, t, 0)
	var bot := Vector3(0, -t, 0)
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		# 가운데가 도톰한 날: 위아래 두 면
		for tri in [[top, b, a], [bot, a, b]]:
			var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
			for v in tri:
				st.set_normal(n)
				st.add_vertex(v)
	_star_mesh = st.commit()
	return _star_mesh


## YZ 평면에서 두 점 사이를 잇는 길쭉한 상자 하나. off.y: 곡선 안쪽/바깥쪽으로 조금 옮기기
static func _seg(root: Node3D, a: Vector3, b: Vector3, size: Vector3, m: Material, off := Vector3.ZERO) -> void:
	var d := b - a
	var l := d.length()
	# 길이 방향이 Y. 옆 두께는 size.x, 앞뒤(곡선 안쪽 바깥쪽) 폭은 size.y (없으면 size.z)
	var sz := Vector3(size.x, l + 0.004, size.y if size.y > 0.0 else size.z)
	var ang := rad_to_deg(atan2(d.z, d.y))
	var c := (a + b) * 0.5 + Basis.from_euler(Vector3(deg_to_rad(ang), 0, 0)) * Vector3(off.x, off.z, off.y)
	LowPoly.part(root, LowPoly.box(sz), m, c, Vector3(ang, 0, 0))


## 활 시위를 당긴 정도 (0 = 놓음, 1 = 끝까지). 시위 두 줄과 화살 끝(오늬)을 옮긴다
static func set_bow_draw(model: Dictionary, amt: float, nocked := true) -> void:
	if not model.has("bow"):
		return
	var bp: Dictionary = model.bow
	var nock: Node3D = bp.nock
	var rest := Vector3(0, 0, float(bp.rest_z) + 0.005)
	# pull_to: 끝까지 당겼을 때 오늬 자리 (활 기준). 없으면 활 면에 곧게 0.5 뒤로 (3인칭)
	var full: Vector3 = bp.get("pull_to", rest + Vector3(0, 0, 0.5))
	nock.position = rest.lerp(full, amt)
	(bp.arrow as Node3D).visible = nocked
	for pair in [[bp.s1, bp.top], [bp.s2, bp.bot]]:
		var s: MeshInstance3D = pair[0]
		var e: Vector3 = pair[1]
		var d := nock.position - e
		var l := maxf(d.length(), 0.01)
		s.transform = Transform3D(Basis.looking_at(d / l, Vector3.RIGHT), (e + nock.position) * 0.5)
		var w := float(bp.get("string_w", 1.0))   # 1인칭은 시위가 눈앞을 지나니 가늘게
		s.scale = Vector3(w, w, l)


## 유도 화살: 상대가 가까우면 덜 퍼지고 덜 솟고 더 세게 꺾여 날아든다 (가까운 상대 머리 위로 넘어가지 않게).
## 퍼짐·솟음에 곱하고, 유도 세기는 이 값으로 나눈다
static func volley_near(dist: float) -> float:
	return clampf(dist / 10.0, 0.3, 1.0)


## 화살 하나 (앞 = -Z, 길이 0.78). 날아가는 화살과 시위에 건 화살이 같이 쓴다
static func build_arrow(parent: Node3D, accent_c: Color) -> Node3D:
	var a := Node3D.new()
	parent.add_child(a)
	var shaft := LowPoly.mat(Color(0.62, 0.46, 0.28), 0.7)
	var head := LowPoly.mat(Color(0.72, 0.75, 0.8), 0.25, 0.85)
	var fl := LowPoly.mat(accent_c.lightened(0.15), 0.85)
	LowPoly.part(a, LowPoly.cyl(0.0055, 0.0055, 0.74, 5), shaft, Vector3(0, 0, -0.37), Vector3(90, 0, 0))
	LowPoly.part(a, LowPoly.prism(Vector3(0.03, 0.07, 0.006)), head, Vector3(0, 0, -0.77), Vector3(-90, 0, 0))
	LowPoly.part(a, LowPoly.cyl(0.008, 0.006, 0.02, 5), head, Vector3(0, 0, -0.735), Vector3(90, 0, 0))
	for i in 3:
		var f := LowPoly.part(a, LowPoly.box(Vector3(0.002, 0.026, 0.1)), fl, Vector3(0, 0, -0.07))
		f.rotation_degrees = Vector3(0, 0, 120.0 * i)
		f.position += f.transform.basis * Vector3(0, 0.014, 0)
	LowPoly.part(a, LowPoly.cyl(0.007, 0.007, 0.012, 5), LowPoly.mat(Color(0.15, 0.12, 0.1), 0.7), Vector3(0, 0, -0.006), Vector3(90, 0, 0))
	return a


## 쇠뭉치 (사슬낫 왼손). 사슬 몇 마디가 위로 이어진다
static func build_weight(parent: Node3D, accent_c: Color) -> Node3D:
	var w := Node3D.new()
	parent.add_child(w)
	var iron := LowPoly.mat(Color(0.2, 0.21, 0.24), 0.45, 0.75)
	var steel := LowPoly.mat(Color(0.7, 0.73, 0.78), 0.3, 0.85)
	LowPoly.part(w, LowPoly.cyl(0.03, 0.03, 0.07, 8), iron, Vector3(0, 0, 0))
	LowPoly.part(w, LowPoly.cyl(0.0, 0.03, 0.025, 8), iron, Vector3(0, 0.047, 0))
	LowPoly.part(w, LowPoly.cyl(0.03, 0.0, 0.025, 8), iron, Vector3(0, -0.047, 0))
	LowPoly.part(w, LowPoly.cyl(0.032, 0.032, 0.014, 8), LowPoly.mat(accent_c, 0.7), Vector3(0, 0, 0))
	for i in 5:
		var lk := MeshInstance3D.new()
		lk.mesh = chain_link_mesh()
		lk.material_override = steel
		lk.position = Vector3(0, 0.075 + i * 0.026, 0)
		lk.rotation_degrees = Vector3(0, 90 * (i % 2), 0)
		w.add_child(lk)
	return w


## 사슬 고리 한 마디 (세로로 긴 고리, 높이 약 0.032)
static var _link_mesh: Mesh = null

static func chain_link_mesh() -> Mesh:
	if _link_mesh != null:
		return _link_mesh
	var t := TorusMesh.new()
	t.inner_radius = 0.007
	t.outer_radius = 0.0115
	t.rings = 8
	t.ring_segments = 5
	# 세로로 세우고 길쭉하게 (Y 방향 고리)
	var st := SurfaceTool.new()
	st.create_from(t, 0)
	var arr := st.commit_to_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = Vector3(v[i].x, v[i].z * 1.45, v[i].y)
		n[i] = Vector3(n[i].x, n[i].z / 1.45, n[i].y).normalized()
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_link_mesh = am
	return am
