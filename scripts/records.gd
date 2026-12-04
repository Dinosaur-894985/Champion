class_name Records
extends RefCounted
## 전적: AI 와 싸운 결과를 무기별·난이도별로 모아 기록 파일(scripts/progress.gd)에 저장한다.
##   weapons: {무기: [이긴 수, 진 수]}   diffs: {난이도: [이긴 수, 진 수]}
##   streak: 지금 연승(진 뒤로는 0)       best_streak: 가장 긴 연승
##   fastest: {난이도: 가장 빨리 이긴 시간(초)}
##   chars: {저장 칸 번호(글자): [이긴 수, 진 수]}  (캐릭터 3개 저장. 칸을 지우면 그 칸 전적도 지운다)
##   skills: {특수 스킬: [이긴 수, 진 수]}  (그 스킬을 들고 싸운 판)
##   squads: {"2"/"3": [이긴 수, 진 수]}  (AI 여럿과 싸운 판: 1대2, 1대3. 가장 빠른 승리는 1대1 만 잰다)

const SECTION := "record"
const KEY := "data"


static func load_all() -> Dictionary:
	var d: Variant = Progress.get_value(SECTION, KEY, {})
	var out: Dictionary = d if d is Dictionary else {}
	for k in ["weapons", "diffs", "fastest", "chars", "skills", "squads"]:
		if not out.get(k) is Dictionary:
			out[k] = {}
	out["streak"] = int(out.get("streak", 0))
	out["best_streak"] = int(out.get("best_streak", 0))
	return out


## 한 판 결과를 더하고 저장한다. 결과 화면에 쓸 요약을 돌려준다.
## slot: 내 캐릭터 저장 칸 (-1 이면 캐릭터 전적은 남기지 않는다)
static func add_result(weapon: String, difficulty: String, won: bool, seconds: float, slot := -1, skills: Array = [], squad := 1) -> Dictionary:
	var r := load_all()
	var sq: Array = r.squads.get(str(squad), [0, 0])
	if squad > 1:
		sq[0 if won else 1] = int(sq[0 if won else 1]) + 1
		r.squads[str(squad)] = sq
	for sk in skills:
		var sr: Array = r.skills.get(str(sk), [0, 0])
		sr[0 if won else 1] = int(sr[0 if won else 1]) + 1
		r.skills[str(sk)] = sr
	var cr: Array = r.chars.get(str(slot), [0, 0])
	var wr: Array = r.weapons.get(weapon, [0, 0])
	var dr: Array = r.diffs.get(difficulty, [0, 0])
	var i := 0 if won else 1
	wr[i] = int(wr[i]) + 1
	dr[i] = int(dr[i]) + 1
	r.weapons[weapon] = wr
	r.diffs[difficulty] = dr
	if slot >= 0:
		cr[i] = int(cr[i]) + 1
		r.chars[str(slot)] = cr
	var new_fastest := false
	if won:
		r.streak += 1
		r.best_streak = maxi(r.best_streak, r.streak)
		var best := float(r.fastest.get(difficulty, 0.0))
		if squad <= 1 and (best <= 0.0 or seconds < best):
			# 첫 승은 기록만 하고 '새 기록'이라고 하진 않는다
			new_fastest = best > 0.0
			r.fastest[difficulty] = snappedf(seconds, 0.1)
	else:
		r.streak = 0
	Progress.set_value(SECTION, KEY, r)
	return {"weapon": wr, "diff": dr, "char": cr if slot >= 0 else [], "streak": r.streak, "best_streak": r.best_streak,
		"new_fastest": new_fastest, "fastest": float(r.fastest.get(difficulty, 0.0)),
		"squad": squad, "squad_rec": sq if squad > 1 else []}


## 캐릭터 칸을 지웠을 때 그 칸 전적도 지운다 (새 캐릭터가 이어받지 않게)
static func forget_character(slot: int) -> void:
	var r := load_all()
	if r.chars.has(str(slot)):
		r.chars.erase(str(slot))
		Progress.set_value(SECTION, KEY, r)


## [이긴 수, 진 수] 의 합계
static func totals(r: Dictionary) -> Vector2i:
	var t := Vector2i.ZERO
	for v in r.weapons.values():
		t += Vector2i(int(v[0]), int(v[1]))
	return t


## "7승 3패 · 70%"
static func line(rec: Array) -> String:
	var w := int(rec[0])
	var l := int(rec[1])
	if w + l == 0:
		return "기록 없음"
	return "%d승 %d패 · %d%%" % [w, l, roundi(100.0 * w / float(w + l))]


## 0:42 처럼
static func clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]
