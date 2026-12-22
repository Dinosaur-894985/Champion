class_name FpFeel
extends RefCounted
## 1인칭 '손맛' 표: 무기마다 휘두르기·쏘기의 강약, 화면 반응, 손의 반동, 맞는 순간 연출이 다르다.
##
## 이 표도 '보이는 모습'만 바꾼다. 준비/휘두르기/회복 시간, 판정, 피해는 MoveSet / Weapons 그대로.
## 준비 시간 안에서 '당기는 빠르기'만, 회복 시간 안에서 '멈췄다 돌아오는 모양'만 나눈다.
##
##   load    : 준비 시간 중 몇 %에 당긴 자세에 닿나. 나머지 시간은 조금 더 당기며 힘을 모은다 (creep)
##   creep   : 힘 모으는 동안 더 당기는 양 (당긴 거리의 %)
##   tremble : 힘 모을 때 손이 떨리는 정도 (무거운 무기)
##   whip    : 휘두를 때 무기 끝이 '채찍처럼 더 나가는(+)' / '무게 때문에 늦게 따라오는(-)' 크기 (도)
##   hang    : 다 휘두른 뒤 그 자리에 잠깐 멈추는 시간 (회복 시간의 %)
##   follow  : 휘두른 방향으로 더 흘러가는 시간 (회복 시간의 %)
##   back    : 자세로 돌아오는 모양 "back" 툭 튕기며 / "expo" 휙 / "sine" 천천히 끌어올리며 / "cubic" 당겨 거두며
##   spring  : 손 반동 용수철 [빠르기, 멈춤]. 빠르기가 낮으면 묵직하게 출렁, 멈춤이 낮으면 오래 떨린다
##   cam     : 휘두를 때 화면 {"lean" 준비 때 반대로 기울기(도), "roll" 옆 베기 기울기 배율, "pitch" 내려베기 숙이기 배율, "fov" 찌르기 당겨짐 배율}
##   hit     : 맞혔을 때 {"shake" 흔들림, "kick" 화면 끄덕임(도, -는 아래로), "fov" 순간 당겨짐, "rot" 손 튕김(도), "pos" 손 밀림(m), "fx" 맞는 자리 연출}
##   shot    : 쏠 때 {"kick" 화면 들림(도), "yaw" 좌우 흔들림(도), "rot" 손 반동 [회전(도)], "pos" 손 반동 [위치(m)], "shake", "fov", "roll"(도), "flash" 총구 빛}
##
## 맞는 자리 연출 fx: "slash" 가는 베기 자국 / "cleave" 두꺼운 베기+파편 / "flurry" 짧은 X 자국 / "pierce" 꿰뚫는 불똥 /
##                    "blunt" 둥근 충격파 / "crush" 큰 충격파+돌가루 / "hook" 휘어 끌어당기는 자국 / "arcane" 마력 터짐

const FEEL := {
	# 한손검: 깔끔하고 날카롭게. 빠르게 당겨 휙 베고, 칼끝이 살짝 더 나갔다 툭 돌아온다
	"sword": {
		"load": 0.8, "creep": 0.05, "tremble": 0.0, "whip": 6.0,
		"hang": 0.04, "follow": 0.24, "back": "back", "spring": [22.0, 0.55],
		"cam": {"lean": 1.5, "roll": 1.0, "pitch": 1.0, "fov": 1.0},
		"hit": {"shake": 0.35, "kick": -0.6, "fov": -1.5, "rot": 6.0, "pos": 0.03, "fx": "slash"},
	},
	# 대검: 천천히 크게 들어 올려 힘을 모았다가, 칼이 늦게 따라오며 무겁게 쪼갠다. 끝에서 버티다 끌어올린다
	"greatsword": {
		"load": 0.55, "creep": 0.12, "tremble": 0.5, "whip": -7.0,
		"hang": 0.14, "follow": 0.3, "back": "sine", "spring": [11.0, 0.45],
		"cam": {"lean": 3.5, "roll": 1.5, "pitch": 1.5, "fov": 1.3},
		"hit": {"shake": 0.7, "kick": -2.0, "fov": -3.0, "rot": 12.0, "pos": 0.06, "fx": "cleave"},
	},
	# 망치: 가장 무겁다. 오래 모으고 떨리다가 쾅. 땅에 박힌 듯 오래 멈췄다가 천천히 들어 올린다
	"hammer": {
		"load": 0.5, "creep": 0.15, "tremble": 0.7, "whip": -9.0,
		"hang": 0.18, "follow": 0.3, "back": "sine", "spring": [9.0, 0.4],
		"cam": {"lean": 4.0, "roll": 1.4, "pitch": 1.8, "fov": 1.2},
		"hit": {"shake": 0.85, "kick": -3.0, "fov": -4.0, "rot": 14.0, "pos": 0.07, "fx": "crush"},
	},
	# 쌍단검: 거의 모으지 않고 튀어 나간다. 끝이 채찍처럼 더 나가고 휙 돌아온다. 맞아도 가볍게 톡
	"daggers": {
		"load": 0.9, "creep": 0.0, "tremble": 0.0, "whip": 9.0,
		"hang": 0.0, "follow": 0.18, "back": "expo", "spring": [30.0, 0.6],
		"cam": {"lean": 0.5, "roll": 0.6, "pitch": 0.6, "fov": 0.7},
		"hit": {"shake": 0.2, "kick": -0.3, "fov": -0.8, "rot": 3.0, "pos": 0.015, "fx": "flurry"},
	},
	# 창: 뒤로 끌어당겨 겨눴다가 곧게 쭉 찌른다. 화면이 앞으로 당겨지고, 끝에서 잠깐 뻗은 채 버텼다 거둔다
	"spear": {
		"load": 0.7, "creep": 0.08, "tremble": 0.0, "whip": 0.0,
		"hang": 0.08, "follow": 0.2, "back": "cubic", "spring": [18.0, 0.5],
		"cam": {"lean": 1.0, "roll": 0.7, "pitch": 0.8, "fov": 1.6},
		"hit": {"shake": 0.35, "kick": 0.0, "fov": -3.0, "rot": 2.0, "pos": 0.06, "fx": "pierce"},
	},
	# 봉: 빙글 돌리며 친다. 끝이 더 나가고 맞으면 나무 막대처럼 부르르 떨린다
	"staff": {
		"load": 0.75, "creep": 0.06, "tremble": 0.0, "whip": 8.0,
		"hang": 0.02, "follow": 0.3, "back": "back", "spring": [14.0, 0.28],
		"cam": {"lean": 2.0, "roll": 1.3, "pitch": 1.0, "fov": 0.9},
		"hit": {"shake": 0.45, "kick": -1.0, "fov": -1.5, "rot": 10.0, "pos": 0.03, "fx": "blunt"},
	},
	# 수리검: 손목을 젖혀 끼웠다가 튕기듯 던진다. 가볍고 빠르다
	"shuriken": {
		"load": 0.7, "creep": 0.1, "tremble": 0.0, "whip": 5.0,
		"hang": 0.0, "follow": 0.2, "back": "expo", "spring": [28.0, 0.6],
		"cam": {"lean": 1.0, "roll": 0.6, "pitch": 0.6, "fov": 0.6},
		"hit": {"shake": 0.2, "kick": -0.3, "fov": -0.8, "rot": 3.0, "pos": 0.015, "fx": "flurry"},
		"shot": {"kick": 0.3, "yaw": 0.0, "rot": Vector3(-10, 0, -8), "pos": Vector3(0, 0.0, -0.03), "shake": 0.04, "fov": 0.0, "roll": 1.2},
	},
	# 맨몸: 짧게 감았다 내지른다. 주먹이 꽂히면 손이 확 밀려 돌아오고 화면이 쿵
	"fists": {
		"load": 0.85, "creep": 0.05, "tremble": 0.0, "whip": 4.0,
		"hang": 0.03, "follow": 0.2, "back": "back", "spring": [26.0, 0.5],
		"cam": {"lean": 1.5, "roll": 0.8, "pitch": 0.9, "fov": 1.2},
		"hit": {"shake": 0.4, "kick": -1.2, "fov": -2.0, "rot": 5.0, "pos": 0.045, "fx": "blunt"},
	},
	# 사슬낫: 크게 돌려 휘두른다. 사슬처럼 끝이 가장 많이 더 나가고 오래 출렁인다. 맞으면 걸어 끌어당긴다
	"kusarigama": {
		"load": 0.65, "creep": 0.1, "tremble": 0.0, "whip": 12.0,
		"hang": 0.02, "follow": 0.32, "back": "back", "spring": [13.0, 0.25],
		"cam": {"lean": 2.5, "roll": 1.6, "pitch": 1.1, "fov": 0.8},
		"hit": {"shake": 0.35, "kick": -0.8, "fov": -1.2, "rot": 9.0, "pos": 0.03, "fx": "hook"},
	},
	# 활: 시위를 놓으면 활대가 앞으로 튀고 줄이 떨린다. 쏜 뒤 잠깐 겨눈 채 남는다
	"bow": {
		"load": 1.0, "creep": 0.0, "tremble": 0.0, "whip": 3.0,
		"hang": 0.1, "follow": 0.2, "back": "sine", "spring": [20.0, 0.3],
		"cam": {"lean": 0.5, "roll": 0.5, "pitch": 0.5, "fov": 0.5},
		"hit": {"shake": 0.3, "kick": -0.5, "fov": -1.0, "rot": 5.0, "pos": 0.03, "fx": "blunt"},
		"shot": {"kick": 0.6, "yaw": 0.0, "rot": Vector3(-4, 0, 3), "pos": Vector3(0, 0.0, -0.045), "shake": 0.06, "fov": 2.0, "roll": 0.0},
	},
	# 권총: 탕 하고 총구가 확 튀었다가 빠르게 다시 겨눈다. 쏜 뒤 겨눈 채 잠깐 버틴다
	"pistol": {
		"load": 1.0, "creep": 0.0, "tremble": 0.0, "whip": 0.0,
		"hang": 0.25, "follow": 0.15, "back": "cubic", "spring": [24.0, 0.5],
		"cam": {"lean": 0.3, "roll": 0.4, "pitch": 0.4, "fov": 0.4},
		"hit": {"shake": 0.3, "kick": -0.8, "fov": -1.2, "rot": 5.0, "pos": 0.03, "fx": "blunt"},
		"shot": {"kick": 3.2, "yaw": 0.8, "rot": Vector3(13, 0, 4), "pos": Vector3(0, 0.015, 0.06), "shake": 0.15, "fov": 1.0, "roll": 0.0, "flash": true},
	},
	# 마법 지팡이: 천천히 마력을 모아 앞으로 밀어낸다. 둥실 떠오르듯 부드럽게 돌아온다
	"magic": {
		"load": 0.6, "creep": 0.1, "tremble": 0.25, "whip": -4.0,
		"hang": 0.2, "follow": 0.2, "back": "sine", "spring": [10.0, 0.6],
		"cam": {"lean": 1.0, "roll": 0.8, "pitch": 0.8, "fov": 0.8},
		"hit": {"shake": 0.35, "kick": -0.8, "fov": -1.5, "rot": 6.0, "pos": 0.03, "fx": "arcane"},
		"shot": {"kick": -0.4, "yaw": 0.0, "rot": Vector3(-6, 0, 0), "pos": Vector3(0, 0.0, -0.06), "shake": 0.1, "fov": -2.5, "roll": 0.0, "flash": true},
	},
	# 방패와 한손검: 짧고 단단하게. 방패로 칠 때는 온몸으로 쿵
	"shield": {
		"load": 0.85, "creep": 0.05, "tremble": 0.0, "whip": 3.0,
		"hang": 0.02, "follow": 0.2, "back": "back", "spring": [22.0, 0.55],
		"cam": {"lean": 1.4, "roll": 0.9, "pitch": 1.0, "fov": 1.1},
		"hit": {"shake": 0.45, "kick": -1.2, "fov": -2.0, "rot": 5.0, "pos": 0.035, "fx": "slash"},
		"shot": {"kick": 1.0, "yaw": 0.6, "rot": Vector3(0, 0, 0), "pos": Vector3(0, 0, 0.02), "shake": 0.12, "fov": 1.5, "roll": -2.0},
	},
	# 대낫: 온몸으로 크게 감았다가 넓게 휩쓴다. 끝이 무거워 늦게 따라온다
	"scythe": {
		"load": 0.6, "creep": 0.1, "tremble": 0.1, "whip": -5.0,
		"hang": 0.04, "follow": 0.34, "back": "sine", "spring": [11.0, 0.4],
		"cam": {"lean": 3.0, "roll": 1.8, "pitch": 1.2, "fov": 1.0},
		"hit": {"shake": 0.45, "kick": -1.2, "fov": -2.0, "rot": 9.0, "pos": 0.04, "fx": "hook"},
	},
	# 부채: 손목으로 살랑 젖혔다가 휙. 춤추듯 부드럽게 돌아온다
	"fan": {
		"load": 0.7, "creep": 0.08, "tremble": 0.0, "whip": 9.0,
		"hang": 0.0, "follow": 0.3, "back": "sine", "spring": [18.0, 0.35],
		"cam": {"lean": 1.4, "roll": 1.0, "pitch": 0.8, "fov": 0.8},
		"hit": {"shake": 0.22, "kick": -0.4, "fov": -0.8, "rot": 5.0, "pos": 0.02, "fx": "flurry"},
	},
}

## 3인칭 몸 (상대·결과 화면): 같은 성격을 몸 전체로. 시간·판정은 그대로, 다가가는 빠르기와 모양만 바꾼다
##   wind    : 준비 자세로 가는 빠르기 배율 (단검은 휙, 망치는 천천히 크게)
##   raise   : 준비 때 허리를 더 비트는 양 (힘 모으기, 팔 모양은 그대로라 공격 방향은 똑같이 읽힌다)
##   tremble : 준비 끝 무렵 몸 떨림
##   snap    : 휘두르는 빠르기 배율
##   over    : 휘두른 끝을 더 지나가는 양 배율 (채찍처럼 / 무겁게 멈춤)
##   stomp   : 휘두를 때 내딛으며 낮아지는 무게 배율
##   settle  : 휘두른 뒤 몸이 원래대로 돌아오는 빠르기 (낮으면 무게가 오래 남는다)
##   back    : 기본 자세로 돌아가는 빠르기 배율
const BODY := {
	"sword": {"wind": 1.1, "raise": 0.1, "tremble": 0.0, "snap": 1.15, "over": 1.0, "stomp": 1.0, "settle": 2.5, "back": 1.1},
	"greatsword": {"wind": 1.0, "raise": 0.3, "tremble": 0.22, "snap": 0.8, "over": 0.6, "stomp": 1.6, "settle": 1.8, "back": 0.7},
	"hammer": {"wind": 1.0, "raise": 0.35, "tremble": 0.28, "snap": 0.75, "over": 0.5, "stomp": 1.9, "settle": 1.6, "back": 0.6},
	"daggers": {"wind": 1.5, "raise": 0.0, "tremble": 0.0, "snap": 1.5, "over": 1.5, "stomp": 0.6, "settle": 4.0, "back": 1.6},
	"spear": {"wind": 1.0, "raise": 0.15, "tremble": 0.0, "snap": 1.3, "over": 0.5, "stomp": 1.3, "settle": 2.5, "back": 0.9},
	"staff": {"wind": 1.1, "raise": 0.15, "tremble": 0.0, "snap": 1.2, "over": 1.4, "stomp": 0.9, "settle": 2.2, "back": 1.1},
	"shuriken": {"wind": 1.3, "raise": 0.2, "tremble": 0.0, "snap": 1.4, "over": 1.2, "stomp": 0.7, "settle": 3.5, "back": 1.4},
	"fists": {"wind": 1.3, "raise": 0.1, "tremble": 0.0, "snap": 1.3, "over": 1.0, "stomp": 1.1, "settle": 3.0, "back": 1.4},
	"kusarigama": {"wind": 1.0, "raise": 0.25, "tremble": 0.0, "snap": 1.1, "over": 1.7, "stomp": 0.9, "settle": 2.0, "back": 1.0},
	"bow": {"wind": 1.0, "raise": 0.0, "tremble": 0.0, "snap": 1.0, "over": 0.5, "stomp": 0.6, "settle": 2.5, "back": 1.0},
	"pistol": {"wind": 1.0, "raise": 0.0, "tremble": 0.0, "snap": 1.2, "over": 0.3, "stomp": 0.5, "settle": 3.5, "back": 1.2},
	"magic": {"wind": 1.0, "raise": 0.2, "tremble": 0.12, "snap": 0.9, "over": 0.6, "stomp": 0.8, "settle": 1.8, "back": 0.8},
	"shield": {"wind": 1.1, "raise": 0.1, "tremble": 0.0, "snap": 1.1, "over": 0.7, "stomp": 1.4, "settle": 2.5, "back": 1.0},
	"scythe": {"wind": 1.0, "raise": 0.3, "tremble": 0.1, "snap": 0.95, "over": 1.0, "stomp": 1.4, "settle": 1.8, "back": 0.8},
	"fan": {"wind": 1.4, "raise": 0.15, "tremble": 0.0, "snap": 1.4, "over": 1.4, "stomp": 0.6, "settle": 3.0, "back": 1.3},
}


static func body(weapon: String) -> Dictionary:
	return BODY.get(weapon, BODY.sword)


## 쏘는 무기가 아닌데 던지기를 하는 경우 (예: 강공격 던지기) 쓰는 기본 반동
const SHOT_DEFAULT := {"kick": 0.4, "yaw": 0.0, "rot": Vector3(-8, 0, 0), "pos": Vector3(0, 0, -0.03), "shake": 0.05, "fov": 0.0, "roll": 0.0}


static func get_feel(weapon: String) -> Dictionary:
	return FEEL.get(weapon, FEEL.sword)


static func val(weapon: String, key: String, dflt = null):
	return get_feel(weapon).get(key, dflt)


static func shot(weapon: String) -> Dictionary:
	return get_feel(weapon).get("shot", SHOT_DEFAULT)


static func back_trans(weapon: String) -> Array:
	match str(val(weapon, "back", "back")):
		"expo":
			return [Tween.TRANS_EXPO, Tween.EASE_OUT]
		"sine":
			return [Tween.TRANS_SINE, Tween.EASE_IN_OUT]
		"cubic":
			return [Tween.TRANS_CUBIC, Tween.EASE_IN_OUT]
	return [Tween.TRANS_BACK, Tween.EASE_OUT]


## 휘두르는 방향 (준비 → 휘두르기 회전 차이, 단위 벡터). 손 반동과 화면 기울기에 쓴다
static func swing_dir(fp: Dictionary) -> Vector3:
	if not fp.has("windup") or not fp.has("strike"):
		return Vector3.ZERO
	var d: Vector3 = fp.strike[0] - fp.windup[0]
	return d.normalized() if d.length() > 1.0 else Vector3.ZERO


# ---------------- 맞는 자리 연출 ----------------

## 무기마다 다른 '맞는 순간' 모양. pos 맞은 자리, dir 때린 방향(나 → 상대), axis 휘두른 방향(화면 기준을 세상으로 옮긴 것)
static func impact(world: Node, pos: Vector3, dir: Vector3, axis: Vector3, weapon: String, big: bool, accent: Color) -> void:
	if world == null:
		return
	var st: Dictionary = SwingTrail.STYLES.get(weapon, SwingTrail.STYLES.sword)
	var head: Color = st.head
	var tail: Color = st.tail
	var k := 1.35 if big else 1.0
	if axis.length() < 0.1:
		axis = dir.cross(Vector3.UP)
	axis = axis.normalized()
	match str(val(weapon, "hit", {}).get("fx", "slash")):
		"slash":
			_cut(world, pos, dir, axis, 1.1 * k, 0.03 * k, head, 0.14)
			_shards(world, pos, axis, 50.0, int(12 * k), 7.0, head, 0.28)
		"cleave":
			_cut(world, pos, dir, axis, 1.6 * k, 0.07 * k, head, 0.2)
			_cut(world, pos - dir * 0.05, dir, axis, 1.2 * k, 0.03 * k, tail, 0.26)
			_shards(world, pos, axis, 55.0, int(18 * k), 8.0, head, 0.3)
			_shards(world, pos, -dir + Vector3.UP * 0.6, 45.0, int(8 * k), 4.0, tail.darkened(0.2), 0.45, true)
		"flurry":
			var up := axis.cross(dir).normalized()
			_cut(world, pos, dir, (axis + up * 0.8).normalized(), 0.6 * k, 0.018, head, 0.1)
			_cut(world, pos, dir, (axis - up * 0.8).normalized(), 0.6 * k, 0.018, tail, 0.12)
			_shards(world, pos, -dir, 60.0, int(7 * k), 6.0, head, 0.22)
		"pierce":
			# 꿰뚫고 나가는 불똥: 때린 방향으로 좁고 빠르게
			_shards(world, pos, dir, 14.0, int(14 * k), 13.0, head, 0.22)
			_cut(world, pos, axis, dir, 0.9 * k, 0.025, head, 0.12)
			_ring(world, pos, dir, 0.35 * k, head, 0.16)
		"blunt":
			_ring(world, pos, dir, 0.7 * k, head, 0.22)
			_shards(world, pos, -dir + Vector3.UP * 0.5, 50.0, int(10 * k), 4.0, Color(0.95, 0.9, 0.8), 0.4, true)
		"crush":
			_ring(world, pos, dir, 1.1 * k, head, 0.3)
			_ring(world, pos, Vector3.UP, 1.4 * k, tail, 0.34)
			_shards(world, pos, Vector3.UP - dir * 0.4, 55.0, int(16 * k), 5.0, Color(0.85, 0.76, 0.6), 0.5, true)
			_shards(world, pos, Vector3.UP, 60.0, int(12 * k), 8.0, head, 0.32)
		"hook":
			# 낫이 걸려 끌려오는 자국: 휘두른 방향으로 휘고, 불똥은 내 쪽으로
			_cut(world, pos, dir, (axis + Vector3.UP * 0.35).normalized(), 1.0 * k, 0.03, head, 0.14)
			_cut(world, pos + axis * 0.15, dir, (axis - Vector3.UP * 0.25).normalized(), 0.7 * k, 0.022, tail, 0.18)
			_shards(world, pos, -dir + axis * 0.5, 45.0, int(12 * k), 7.0, head, 0.28)
		"arcane":
			_ring(world, pos, dir, 0.8 * k, accent.lightened(0.3), 0.24)
			_shards(world, pos, -dir, 70.0, int(14 * k), 6.0, accent.lightened(0.4), 0.3)


## 빛나는 가는 자국: 휘두른 방향으로 길게 그어졌다가 얇아지며 사라진다
static func _cut(world: Node, pos: Vector3, facing: Vector3, axis: Vector3, length: float, width: float, color: Color, life: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(length, width)
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _glow_mat(color)
	mi.material_override = m
	world.add_child(mi)
	# 판의 가로(X)를 휘두른 방향에, 앞면을 나에게 (facing 반대)
	var x := axis.normalized()
	var z := -facing.normalized()
	z = (z - x * z.dot(x)).normalized()
	if z.length() < 0.1:
		z = Vector3.UP.cross(x).normalized()
	var y := z.cross(x).normalized()
	mi.global_transform = Transform3D(Basis(x, y, z), pos - facing.normalized() * 0.25)
	mi.scale = Vector3(0.35, 1.0, 1.0)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.0, 1.0, 1.0), life * 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale:y", 0.15, life).set_delay(life * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_delay(life * 0.3)
	tw.chain().tween_callback(mi.queue_free)


## 둥글게 퍼지는 충격파 고리
static func _ring(world: Node, pos: Vector3, normal: Vector3, radius: float, color: Color, life: float) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.42
	t.outer_radius = 0.5
	t.rings = 24
	t.ring_segments = 6
	mi.mesh = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _glow_mat(color)
	mi.material_override = m
	world.add_child(mi)
	var n := normal.normalized()
	var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(n).normalized()
	mi.global_transform = Transform3D(Basis(x, n, z), pos - (normal.normalized() * 0.2 if normal.y < 0.9 else Vector3.ZERO))
	mi.scale = Vector3.ONE * 0.2 * radius
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.0, 0.4, 1.0) * radius, life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## 불똥·파편: 입자 노드(CPUParticles3D)는 만들 때 전역 난수를 써서 AI 점검 순서가 바뀐다.
## 그래서 작은 조각 몇 개를 직접 날린다 (방향은 정해진 흩뿌림 표, 난수 없음). heavy 면 무겁게 떨어지는 덩어리
static var _shard_n := 0
static var _shard_mesh: BoxMesh
static var _chunk_mesh: BoxMesh

static func _shards(world: Node, pos: Vector3, dir: Vector3, spread_deg: float, count: int, speed: float, color: Color, life: float, heavy := false) -> void:
	if count <= 0:
		return
	if _shard_mesh == null:
		_shard_mesh = BoxMesh.new()
		_shard_mesh.size = Vector3(0.016, 0.016, 0.11)
		_chunk_mesh = BoxMesh.new()
		_chunk_mesh.size = Vector3(0.045, 0.045, 0.045)
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var a := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := d.cross(a).normalized()
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = pos
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	if not heavy:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var vels: Array[Vector3] = []
	var nodes: Array[MeshInstance3D] = []
	_shard_n += 1
	for i in count:
		# 해바라기 씨 배치처럼 고르게 퍼진 방향 (부를 때마다 조금씩 돌린다)
		var t := (float(i) + 0.5) / float(count)
		var ang := float(i) * 2.39996 + float(_shard_n) * 1.3
		var off := deg_to_rad(spread_deg) * sqrt(t)
		var v := (d * cos(off) + (a * cos(ang) + b * sin(ang)) * sin(off)).normalized()
		v *= speed * (0.6 + 0.4 * fposmod(float(i) * 0.618 + float(_shard_n) * 0.37, 1.0))
		var mi := MeshInstance3D.new()
		mi.mesh = _chunk_mesh if heavy else _shard_mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		vels.append(v)
		nodes.append(mi)
	var g := Vector3(0, -16.0 if heavy else -9.0, 0)
	var tw := root.create_tween()
	tw.tween_method(func(tt: float):
		for i in nodes.size():
			var p := vels[i] * tt + g * (0.5 * tt * tt)
			var mi := nodes[i]
			mi.position = p
			var vel := vels[i] + g * tt
			if not heavy and vel.length() > 0.1:
				mi.look_at(root.global_position + p + vel, Vector3.UP if absf(vel.normalized().y) < 0.95 else Vector3.RIGHT)
			else:
				mi.rotation = Vector3(tt * 9.0, tt * 7.0, 0)
		, 0.0, life, life)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, life * 0.6).set_delay(life * 0.4)
	tw.tween_callback(root.queue_free)


static func _glow_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(color.r, color.g, color.b, 0.95)
	return m
