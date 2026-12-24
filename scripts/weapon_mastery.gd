class_name WeaponMastery
extends RefCounted
## 무기 숙련도 (2026-12): 한 무기로 경기를 오래 하면 칼빛 색과 이펙트 색이 열린다. 능력치는 하나도 바뀌지 않는다.
##
## 경험치: 경기를 끝까지 하면 치른 라운드마다 ROUND_XP, 경기를 이기면 WIN_XP. AI 대결·온라인·2대2 모두.
## 색은 두 가지를 따로 고른다 (캐릭터 만들기 화면, 무기마다 따로 기억한다):
##   "trail" 칼빛    휘두른 자취, 날아가는 것의 꼬리, 맞은 자리 불똥 (SwingTrail.look)
##   "fx"    이펙트  필살기 색 (UltFx.use → UltFx.style)
## 고른 색은 CharacterBuild.paint 에 담겨 다닌다: 온라인 상대 화면에도 내 색으로 보인다. AI 는 늘 기본 색.
## 저장: 기록 파일(Progress)의 [mastery] xp = {무기: 경험치}, picks = {무기: {"trail": 색, "fx": 색}}

const SECTION := "mastery"
const KINDS := ["trail", "fx"]
const KIND_NAMES := {"trail": "칼빛", "fx": "이펙트"}

const ROUND_XP := 50
const WIN_XP := 50
## 레벨이 되는 데 필요한 경험치 (1레벨부터). 3판 2선승이면 한 경기에 100~200
const LEVELS := [0, 200, 500, 900, 1400, 2000, 2700, 3500, 4400, 5400]

## head·tail 칼빛의 앞쪽·뒤쪽 색, c 이펙트의 빛, c2 튀는 불티의 두 번째 색(없으면 c), deep 이펙트의 연기·잔불
const COLORS := {
	"crimson": {"name": "진홍", "head": Color(1.0, 0.78, 0.68), "tail": Color(0.95, 0.07, 0.14), "c": Color(1.0, 0.12, 0.20), "deep": Color(0.26, 0.06, 0.08)},
	"jade": {"name": "비취", "head": Color(0.86, 1.0, 0.84), "tail": Color(0.04, 0.78, 0.36), "c": Color(0.14, 0.94, 0.46), "deep": Color(0.10, 0.30, 0.20)},
	"azure": {"name": "창공", "head": Color(0.80, 0.93, 1.0), "tail": Color(0.05, 0.32, 1.0), "c": Color(0.12, 0.42, 1.0), "deep": Color(0.12, 0.18, 0.40)},
	"violet": {"name": "자수정", "head": Color(0.94, 0.84, 1.0), "tail": Color(0.50, 0.12, 0.98), "c": Color(0.56, 0.18, 1.0), "deep": Color(0.18, 0.08, 0.32)},
	# 두 가지 색이 섞인 마지막 보상
	"aurora": {"name": "오로라", "head": Color(0.35, 1.0, 0.86), "tail": Color(1.0, 0.12, 0.72), "c": Color(0.10, 0.94, 0.84), "c2": Color(1.0, 0.10, 0.70), "deep": Color(0.72, 0.10, 0.56)},
}
const ORDER := ["crimson", "jade", "azure", "violet", "aurora"]

## 그 색이 열리는 레벨
const UNLOCKS := {
	"trail": {"crimson": 2, "jade": 3, "azure": 5, "violet": 7, "aurora": 10},
	"fx": {"crimson": 4, "jade": 6, "azure": 8, "violet": 9, "aurora": 10},
}


# ---------------- 경험치와 레벨 ----------------

static func xp(weapon: String) -> int:
	var all := _dict("xp")
	if all.has(weapon):
		return int(all[weapon])
	# 숙련도가 생기기 전에 싸운 판도 쳐 준다 (라운드 수는 안 남아 있어서 한 판을 두 라운드로 본다)
	var rec: Array = Records.load_all().weapons.get(weapon, [0, 0])
	return (int(rec[0]) + int(rec[1])) * ROUND_XP * 2 + int(rec[0]) * WIN_XP


static func level_of(points: int) -> int:
	var lv := 1
	for i in LEVELS.size():
		if points >= int(LEVELS[i]):
			lv = i + 1
	return lv


static func level(weapon: String) -> int:
	return level_of(xp(weapon))


## 지금 레벨에서 다음 레벨까지 얼마나 왔나 0~1 (끝 레벨이면 1)
static func ratio(points: int) -> float:
	var lv := level_of(points)
	if lv >= LEVELS.size():
		return 1.0
	return float(points - int(LEVELS[lv - 1])) / float(int(LEVELS[lv]) - int(LEVELS[lv - 1]))


## 경기 하나를 끝냈다. before: 이 경기 전의 xp(weapon) — 전적을 더하기 전에 재 둔 값.
## 결과 화면에 쓸 요약: {"weapon", "gain", "xp", "level", "up", "opened": [[종류, 색], ...]}
static func add_match(weapon: String, rounds: int, won: bool, before: int) -> Dictionary:
	var gain := maxi(rounds, 1) * ROUND_XP + (WIN_XP if won else 0)
	var all := _dict("xp")
	all[weapon] = before + gain
	Progress.set_value(SECTION, "xp", all)
	var a := level_of(before)
	var b := level_of(before + gain)
	var opened := []
	for kind in KINDS:
		for id in ORDER:
			var need := int(UNLOCKS[kind][id])
			if need > a and need <= b:
				opened.append([kind, id])
	return {"weapon": weapon, "gain": gain, "xp": before + gain, "level": b, "up": b > a, "opened": opened}


# ---------------- 색 고르기 ----------------

## 연습장에서만 써 보는 색 {"weapon": 무기, "paint": 색}. 안 열린 색도 된다. 저장하지 않고, 다른 모드로 가면 사라진다
static var trial := {}


## 게임을 새로 불러올 때: 연습장이면 써 보는 색을 입히고(true), 다른 모드면 지운다
static func apply_trial(b: CharacterBuild, mode: String) -> bool:
	if mode != "practice":
		trial = {}
	if trial.is_empty() or trial.weapon != b.weapon:
		return false
	b.paint = clean(trial.paint)
	return true


static func unlocked(weapon: String, kind: String, id: String) -> bool:
	return id == "" or (UNLOCKS[kind].has(id) and level(weapon) >= int(UNLOCKS[kind][id]))


## 이 무기에 고른 색 {"trail": "", "fx": ""} ("" = 기본 색). 안 열린 색은 기본으로 돌린다
static func picks(weapon: String) -> Dictionary:
	var p = _dict("picks").get(weapon, {})
	var out := clean(p)
	for kind in KINDS:
		if not unlocked(weapon, kind, out[kind]):
			out[kind] = ""
	return out


static func set_picks(weapon: String, paint: Dictionary) -> void:
	var all := _dict("picks")
	all[weapon] = clean(paint)
	Progress.set_value(SECTION, "picks", all)


## 아는 색만 남긴다 (저장 파일, 온라인으로 받은 값). 모르는 색은 기본 색
static func clean(p: Variant) -> Dictionary:
	var out := {}
	for kind in KINDS:
		var id := str(p.get(kind, "")) if p is Dictionary else ""
		out[kind] = id if COLORS.has(id) else ""
	return out


static func _dict(key: String) -> Dictionary:
	var d: Variant = Progress.get_value(SECTION, key, {})
	return d if d is Dictionary else {}
