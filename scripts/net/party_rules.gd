class_name PartyRules
extends RefCounted
## 변칙 규칙: 친구와 하는 방(방 코드 1대1, 2대2)에서 방장이 골라 켜는 재미 규칙.
##
##  - 고른 규칙은 경기 설정(Net.settings.rules)에 이름 목록으로 실려 모두에게 간다. 모르는 이름은 버린다.
##  - 라운드 장면을 만들기 직전에 Game 이 begin_round() 를 부르고, 게임 곳곳은 on("이름") 만 본다.
##    방이 아니면(AI 대결, 연습장, 빠른 대전) 늘 비어 있어 아무것도 바뀌지 않는다.
##  - 라운드마다 바뀌는 것(깜짝 규칙, 무기 뽑기)은 방장이 정한 씨앗(rseed)과 라운드 번호로 정한다:
##    따로 주고받지 않아도 모든 컴퓨터가 같은 것을 뽑는다.
##  - 맞은 뒤 일어나는 일(날리기, 흡혈)은 Fighter.party_hit 이 맞은 쪽 컴퓨터에서 처리한다.
##
## 새 규칙은 INFO 에 한 줄 더하고, 바꿀 자리에서 on("이름") 을 본다.

const INFO := {
	"moon": ["달나라", "높이 뛰고 천천히 떨어져요"],
	"fling": ["날려 버리기", "맞으면 멀리 날아가요"],
	"speed": ["빨리 감기", "움직임도 공격도 빨라져요"],
	"onehit": ["한 방 승부", "한 대만 맞아도 쓰러져요"],
	"ult": ["필살기 두 배", "게이지가 두 배로 차요"],
	"skills": ["스킬 난사", "스킬을 세 배 자주 써요"],
	"roulette": ["무기 뽑기", "라운드마다 무기가 바뀌어요"],
	"vampire": ["흡혈", "때린 만큼 체력을 되찾아요"],
	"tireless": ["지치지 않기", "기력이 줄지 않아요"],
	"surprise": ["깜짝 규칙", "라운드마다 규칙 두 개를 무작위로 뽑아요"],
}
## 같이 켜면 뜻이 없는 것들 (한 방이면 되찾을 체력도, 날아갈 틈도 없다)
const CLASH := {"onehit": ["vampire", "fling"], "vampire": ["onehit"], "fling": ["onehit"]}
const SURPRISE_COUNT := 2

const MOON_GRAVITY := 0.45
const MOVE_MULT := 1.3
const RUN_MULT := 1.2            # AI 가 멀리서 달릴 때 (더 빠르면 징검다리를 뛰어넘어 버린다)
const ATTACK_MULT := 0.77        # 공격 시간 (작을수록 빠르다)
const COOLDOWN_MULT := 0.34
const DRAIN := 0.4               # 흡혈: 준 피해의 이만큼

## 이번 라운드에 켜진 규칙
static var active: Array = []
## 점검에서 방 없이 켜 볼 때
static var test_rules: Array = []


static func on(rule: String) -> bool:
	return rule in active


## 이번 라운드 규칙을 정한다 (Game._ready 맨 앞)
static func begin_round() -> void:
	active = clean(test_rules)
	if Net.online and not Net.link().ranked and Game.next_mode == "duel":
		active = clean(Net.link().settings.get("rules", []))
	if on("surprise"):
		active = surprise(_seed(), Game.match_round)


## 아는 이름만, 한 번씩, 서로 부딪히지 않게
static func clean(list) -> Array:
	var out := []
	if not (list is Array):
		return out
	for r in list:
		if r is String and INFO.has(r) and not (r in out) and not _clashes(r, out):
			out.append(r)
	return ["surprise"] if "surprise" in out else out


static func _clashes(rule: String, others: Array) -> bool:
	return CLASH.get(rule, []).any(func(o): return o in others)


# ---------------- 방장이 고른 것 (저장된다) ----------------

static func chosen() -> Array:
	return clean(Array(str(Progress.get_value("party", "rules", "")).split(",", false)))


static func _save(list: Array) -> void:
	Progress.set_value("party", "rules", ",".join(PackedStringArray(clean(list))))


## 규칙 하나를 켜고 끈다. 새로 켜면 같이 쓸 수 없는 것은 꺼진다
static func toggle(rule: String) -> void:
	var list := chosen()
	if rule in list:
		list.erase(rule)
	elif rule == "surprise":
		list = ["surprise"]
	elif INFO.has(rule):
		list = list.filter(func(r): return r != "surprise" and not (r in CLASH.get(rule, [])))
		list.append(rule)
	_save(list)


static func clear() -> void:
	_save([])


## 경기 설정에 실을 것: 고른 규칙과 뽑기 씨앗
static func for_match() -> Dictionary:
	return {"rules": chosen(), "rseed": randi_range(1, 999999)}


# ---------------- 글 ----------------

static func title(rule: String) -> String:
	return INFO[rule][0]


## "달나라 · 흡혈" (없으면 "")
static func names(list: Array) -> String:
	return "  ·  ".join(PackedStringArray(clean(list).map(title)))


# ---------------- 라운드마다 뽑기 ----------------

static func _seed() -> int:
	return hash("%d/%d" % [int(Net.link().settings.get("rseed", 0)), Net.link().match_no])


static func _shuffled(list: Array, seed_no: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


## 깜짝 규칙: 섞어 둔 순서대로 두 개씩. 한 경기에서는 다 나올 때까지 같은 것이 다시 나오지 않는다
static func surprise(seed_no: int, round_no: int) -> Array:
	var got := []
	var deck := []
	for r in round_no:
		got = []
		for pass_no in 2:
			for c in deck.duplicate():
				if got.size() < SURPRISE_COUNT and not (c in got) and not _clashes(c, got):
					got.append(c)
					deck.erase(c)
			if got.size() < SURPRISE_COUNT:
				deck = _shuffled(INFO.keys().filter(func(k): return k != "surprise"), hash("%d:%d" % [seed_no, r]))
	return got


## 무기 뽑기: 이 자리(0~3)가 이번 라운드에 들 무기. 한 라운드에 같은 무기는 없다
static func weapon_for(seat: int, seed_no: int, round_no: int) -> String:
	var order := _shuffled(Weapons.ORDER, seed_no)
	return order[((round_no - 1) * TeamNet.SEATS + seat) % order.size()]


## 무기 뽑기가 켜져 있으면 뽑은 무기를 든 캐릭터를 돌려준다 (저장된 캐릭터는 그대로)
static func arm(b: CharacterBuild, seat: int) -> CharacterBuild:
	if not on("roulette"):
		return b
	var out := b.duplicate_build()
	out.weapon = weapon_for(seat, _seed(), Game.match_round)
	return out


# ---------------- 바뀌는 값 ----------------

static func gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity")) * (MOON_GRAVITY if on("moon") else 1.0)


static func max_hp(b: CharacterBuild) -> int:
	return 1 if on("onehit") else b.max_hp()


static func gauge(amount: float) -> float:
	return amount * 2.0 if on("ult") else amount


static func stamina(amount: float) -> float:
	return 0.0 if on("tireless") else amount


static func cooldown(seconds: float) -> float:
	return seconds * COOLDOWN_MULT if on("skills") else seconds


## 날려 버리기: 아플수록 멀리, 높이
static func fling(damage: int) -> Vector2:
	return Vector2(clampf(3.5 + damage * 0.22, 4.0, 14.0), clampf(2.0 + damage * 0.1, 2.5, 7.0))
