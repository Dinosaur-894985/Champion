class_name HandShapes
## 무기마다 손가락 쥐는 모양 (직접 잡은 자세 표).
## 손가락 마디 세 개(뿌리·가운데·끝)를 얼마나 굽히는지 도(°)로 적는다. 0 = 쭉 편 손.
##   index 검지 / middle 가운뎃손가락 / ring 약지 / pinky 새끼 / thumb 엄지 (엄지 첫 값은 손바닥 쪽으로 모으는 정도)
##   spread: 손가락을 벌리는 정도 (가운뎃손가락 기준으로 바깥쪽)
## SkinModel.set_hand_shape 가 이 표로 손가락 뼈 회전을 만든다 (3인칭 몸, 1인칭 팔 모두).

const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]

const SHAPES := {
	# 자루를 감아쥔 손 (칼·창·봉·망치·지팡이). 새끼 쪽으로 갈수록 조금 더 감긴다
	"wrap": {"index": [58, 78, 40], "middle": [64, 84, 42], "ring": [70, 84, 42], "pinky": [76, 80, 40],
			"thumb": [34, 28, 30], "spread": 0},
	# 꽉 쥔 주먹 (맨몸). 엄지는 검지·중지 가운데 마디를 덮는다
	"fist": {"index": [88, 100, 62], "middle": [90, 102, 62], "ring": [92, 100, 60], "pinky": [94, 96, 58],
			"thumb": [48, 38, 34], "spread": 0},
	# 권총: 검지는 방아쇠에 걸치고 나머지는 손잡이를 꽉
	"trigger": {"index": [40, 64, 30], "middle": [66, 88, 44], "ring": [72, 88, 44], "pinky": [78, 84, 42],
			"thumb": [30, 22, 26], "spread": 0},
	# 활 시위 거는 손: 손가락 첫 마디는 거의 펴고 가운데·끝 마디로 시위를 건다, 엄지는 접어 둔다
	"hook": {"index": [22, 72, 38], "middle": [24, 78, 40], "ring": [30, 78, 40], "pinky": [44, 78, 42],
			"thumb": [40, 42, 36], "spread": 0},
	# 수리검 집는 손: 엄지와 검지 끝으로 집고, 나머지는 말아 둔다
	"pinch": {"index": [40, 52, 22], "middle": [58, 80, 44], "ring": [70, 88, 46], "pinky": [80, 88, 46],
			"thumb": [22, 18, 12], "spread": 2},
	# 마법을 쓰는 빈손: 손가락을 살짝 벌리고 조금만 굽힌다
	"spell": {"index": [16, 22, 12], "middle": [20, 26, 14], "ring": [24, 30, 16], "pinky": [30, 32, 18],
			"thumb": [6, 10, 6], "spread": 14},
	# 아무것도 안 든 손: 힘 뺀 자연스러운 손 (주먹 아님)
	"relaxed": {"index": [28, 40, 20], "middle": [34, 46, 22], "ring": [40, 50, 24], "pinky": [46, 52, 26],
			"thumb": [20, 12, 10], "spread": 3},
	# 감정 표현 (Emote): 쫙 편 손, 엄지 척, 손가락으로 가리키기
	"open": {"index": [2, 6, 4], "middle": [0, 6, 4], "ring": [2, 8, 4], "pinky": [6, 10, 6],
			"thumb": [-6, 2, 0], "spread": 9},
	"thumb_up": {"index": [84, 100, 60], "middle": [88, 102, 62], "ring": [90, 100, 60], "pinky": [92, 96, 58],
			"thumb": [-22, -8, -12], "spread": 0},
	"point": {"index": [2, 4, 2], "middle": [84, 98, 60], "ring": [90, 100, 60], "pinky": [92, 96, 58],
			"thumb": [40, 36, 30], "spread": 0},
}

## 무기 → [오른손, 왼손]
const WEAPON := {
	"sword": ["wrap", "relaxed"],
	"greatsword": ["wrap", "wrap"],
	"spear": ["wrap", "wrap"],
	"staff": ["wrap", "wrap"],
	"daggers": ["wrap", "wrap"],
	"shuriken": ["pinch", "pinch"],
	"kusarigama": ["wrap", "wrap"],
	"bow": ["wrap", "relaxed"],   # 쉴 때는 오른손에 활 (당길 때는 BOW_DRAW)
	"hammer": ["wrap", "wrap"],
	"pistol": ["trigger", "relaxed"],
	"magic": ["wrap", "spell"],
	"fists": ["fist", "fist"],
	"shield": ["wrap", "wrap"],
	"scythe": ["wrap", "wrap"],
	"fan": ["wrap", "wrap"],
}


## 활을 당길 때 (3인칭은 당기면 활이 왼손으로 넘어간다, 1인칭은 늘 이 모양): 오른손은 시위, 왼손은 활
const BOW_DRAW := ["hook", "wrap"]


## 그 무기를 든 손의 모양 이름. side "r" 또는 "l"
static func for_weapon(weapon: String, side: String) -> String:
	var pair: Array = WEAPON.get(weapon, ["wrap", "relaxed"])
	return pair[0] if side == "r" else pair[1]


static func shape(name: String) -> Dictionary:
	return SHAPES.get(name, SHAPES.wrap)
