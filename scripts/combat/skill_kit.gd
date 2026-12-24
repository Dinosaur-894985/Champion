class_name SkillKit
extends RefCounted
## 특수 스킬의 쿨타임, 기력, 지속 효과(질풍, 질주 모드, 투명, 방벽, 표식, 느려짐, 되감기 기록)를 관리한다.
## 플레이어와 AI 가 같이 쓴다. 표식과 느려짐은 '당한 쪽'의 SkillKit 에 남는다 (상대가 넣어 준다).
## 실제로 무엇을 하는지(순간이동, 줄 걸기...)는 각자 몸을 움직이는 쪽(Player, Duelist)이 한다.
## 수치는 CharacterBuild.SKILLS 표에 있다.
##
## 주인(owner)에게 필요한 것: stamina 변수, spend_stamina(양) 함수, velocity (CharacterBody3D)

signal used(skill: String)
signal ended(skill: String)     # 질주 모드가 꺼졌다, 표식이 쓰였다, 세운 벽이 부서졌다 (온라인 상대 화면에 알린다)

var build: CharacterBuild
var _owner: Object
var _cd := {}            # 스킬 → 남은 쿨타임
var _haste_t := 0.0
var _double_jump_used := false

var sprint_on := false          # 질주 모드
var cloak_t := 0.0              # 분신: 투명한 남은 시간
var barrier_t := 0.0            # 반사 방벽 남은 시간
var marked_t := 0.0             # 상대가 나에게 붙인 표식 남은 시간
var slow_t := 0.0               # 느려진 남은 시간 (시간 감속, 질주 모드 끄기/맞기)
var slow_amt := 0.0             # 얼마나 느린가 (0.4 = 40% 느림)
var slow_kind := ""             # "time" 이면 시간 감속 (파란 빛)
var _hist: Array = []           # 되감기: [[나이, 위치, 체력, 몸 방향], ...] 오래된 것이 앞
var _hist_step := 0.0
const HIST_EVERY := 0.05

var last_used := ""             # 마지막에 쓴 스킬 (상대가 훔쳐 쓴다)
var loan := ""                  # 스킬 훔치기로 지금 한 번 빌려 쓸 수 있는 스킬
var loan_first := false         # 같은 스킬을 나도 가졌을 때 빌린 것을 먼저 쓴다 (플레이어가 훔치기 키를 눌렀다)
var _loan_sprint_t := 0.0       # 훔친 질주 모드는 이만큼만 (끌 키가 없으니 저절로 꺼진다)


func _init(owner: Object, b: CharacterBuild) -> void:
	_owner = owner
	build = b
	for s in b.skills:
		_cd[s] = 0.0


func tick(delta: float) -> void:
	for s in _cd:
		_cd[s] = maxf(_cd[s] - delta, 0.0)
	_haste_t = maxf(_haste_t - delta, 0.0)
	cloak_t = maxf(cloak_t - delta, 0.0)
	barrier_t = maxf(barrier_t - delta, 0.0)
	if marked_t > 0.0:
		marked_t = maxf(marked_t - delta, 0.0)
		if marked_t <= 0.0:
			ended.emit("mark")
	slow_t = maxf(slow_t - delta, 0.0)
	if slow_t <= 0.0:
		slow_amt = 0.0
		slow_kind = ""
	if _loan_sprint_t > 0.0:
		_loan_sprint_t -= delta
		if _loan_sprint_t <= 0.0 and sprint_on:
			sprint_on = false
			ended.emit("sprint")
	if build.has("rewind") or build.has("steal"):
		_record(delta)


func has(skill: String) -> bool:
	return build.has(skill) or (skill != "" and skill == loan)


## 이 스킬을 쓰면 훔친 것으로 쓰나 (내 쿨타임이 아니라 훔치기의 쿨타임·기력이 든다)
func _borrowed(skill: String) -> bool:
	return skill != "" and skill == loan and build.has("steal") and (loan_first or not build.has(skill) or _cd[skill] > 0.0)


## 상대가 나에게서 훔쳐 갈 스킬: 마지막에 쓴 것. 키로 쓰는 스킬이 아예 없으면 질풍 (훔치기가 헛되지 않게)
func stealable() -> String:
	if last_used != "":
		return last_used
	var act := build.active_skills()
	act.erase("steal")
	return "haste" if act.is_empty() else ""


static func info(skill: String) -> Dictionary:
	return CharacterBuild.SKILLS[skill]


## 지금 쓸 수 있나 (가지고 있고, 쿨타임이 끝났고, 기력이 충분)
func can_use(skill: String) -> bool:
	if not has(skill) or not info(skill).active:
		return false
	if skill == "sprint" and sprint_on:
		return true   # 켜져 있으면 언제든 끌 수 있다
	if skill == "rewind" and _hist.is_empty():
		return false
	var from := "steal" if _borrowed(skill) else skill
	return _cd[from] <= 0.0 and float(_owner.stamina) >= float(info(from).stamina)


## 쓸 수 있으면 기력과 쿨타임을 쓰고 true. 실제 효과는 부른 쪽이 낸다.
func use(skill: String) -> bool:
	if not can_use(skill):
		return false
	var d := info(skill)
	var from := "steal" if _borrowed(skill) else skill
	if float(info(from).stamina) > 0.0:
		_owner.spend_stamina(float(info(from).stamina))
	_cd[from] = PartyRules.cooldown(float(info(from).cooldown))
	if from == "steal":
		loan = ""
		used.emit("steal")
	if skill != "steal":
		last_used = skill
	match skill:
		"haste":
			_haste_t = float(d.duration)
		"decoy":
			cloak_t = float(d.cloak)
		"reflect":
			barrier_t = float(d.duration)
		"sprint":
			sprint_on = true
			if from == "steal":
				_loan_sprint_t = float(info("steal").sprint_time)
			else:
				_loan_sprint_t = 0.0
				_cd[skill] = 0.0   # 끌 때 쿨타임이 생긴다
	used.emit(skill)
	return true


func cooldown_left(skill: String) -> float:
	return _cd.get(skill, 0.0)


## 0 = 쓸 수 있음, 1 = 막 썼음
func cooldown_ratio(skill: String) -> float:
	var full := PartyRules.cooldown(float(info(skill).cooldown))
	return cooldown_left(skill) / full if full > 0.0 else 0.0


# ---------------- 이중 점프 ----------------

## 공중에서 한 번 더 뛴다. 땅에 닿으면 다시 쓸 수 있다.
func try_double_jump(jump_velocity: float = 5.2) -> bool:
	if not has("double_jump") or _double_jump_used:
		return false
	var cost := float(info("double_jump").stamina)
	if float(_owner.stamina) < cost * 0.5:
		return false
	_double_jump_used = true
	_owner.spend_stamina(cost)
	var v: Vector3 = _owner.velocity
	v.y = jump_velocity
	_owner.velocity = v
	used.emit("double_jump")
	return true


func double_jump_left() -> bool:
	return has("double_jump") and not _double_jump_used


func landed() -> void:
	_double_jump_used = false


# ---------------- 질풍 ----------------

func haste_active() -> bool:
	return _haste_t > 0.0


func haste_left() -> float:
	return _haste_t


func speed_mult() -> float:
	var m := float(info("haste").speed_mult) if _haste_t > 0.0 else 1.0
	if sprint_on:
		m *= float(info("sprint").speed_mult)
	if PartyRules.on("speed"):
		m *= PartyRules.MOVE_MULT
	return m * (1.0 - slow_amt)


## AI 가 멀리서 달려갈 때 빠르기 배율: 질주 모드와 느려짐만 (가속은 예전처럼 달리기 빠르기엔 안 붙는다.
## 붙이면 돌다리 같은 징검다리에서 너무 빨라 뛰어넘어 버린다)
func run_mult() -> float:
	return (float(info("sprint").speed_mult) if sprint_on else 1.0) * (PartyRules.RUN_MULT if PartyRules.on("speed") else 1.0) * (1.0 - slow_amt)


## 공격 준비·휘두르기 시간 배율 (작을수록 빠르다)
func attack_mult() -> float:
	var m := float(info("haste").attack_mult) if _haste_t > 0.0 else 1.0
	if sprint_on:
		m *= float(info("sprint").attack_mult)
	if PartyRules.on("speed"):
		m *= PartyRules.ATTACK_MULT
	return m / maxf(1.0 - slow_amt, 0.2)


## 시간 감속을 당해 내가 던진 것도 느리게 나는가 (1 = 보통)
func time_mult() -> float:
	return 1.0 - slow_amt if slow_kind == "time" else 1.0


## 막기 빠르기 배율 (작을수록 빠르다): 질주 모드면 튕겨내기 시간이 길고, 휘두른 뒤 더 일찍 막을 수 있고,
## AI 는 더 빨리 반응한다
func guard_mult() -> float:
	return float(info("sprint").guard_mult) if sprint_on else 1.0


func regen_mult() -> float:
	return 1.6 if _haste_t > 0.0 else 1.0


# ---------------- 질주 모드 ----------------

## 스스로 끈다: 잠깐 느려지고 짧은 쿨타임
func sprint_off_manual() -> void:
	if not sprint_on:
		return
	var d := info("sprint")
	sprint_on = false
	apply_slow(float(d.off_slow), float(d.off_time))
	_cd["sprint"] = PartyRules.cooldown(float(d.off_cooldown))
	ended.emit("sprint")


## 켠 채 맞았다: 크게 느려지고 강제로 꺼지고 긴 쿨타임. 받는 피해 배율은 hit_mult.
func sprint_hit() -> void:
	if not sprint_on:
		return
	var d := info("sprint")
	sprint_on = false
	apply_slow(float(d.hit_slow), float(d.hit_time))
	_cd["sprint"] = PartyRules.cooldown(float(d.cooldown))
	ended.emit("sprint")


## 라운드가 끝나거나 죽으면 그냥 끈다 (벌칙 없이)
func reset_toggles() -> void:
	sprint_on = false
	cloak_t = 0.0
	barrier_t = 0.0


## 맞을 때 피해 배율 (질주 모드를 켠 채 맞으면 1.5배)
func damage_taken_mult() -> float:
	return float(info("sprint").hit_mult) if sprint_on else 1.0


# ---------------- 느려짐 (시간 감속, 질주 모드 벌칙) ----------------

## amt 만큼 t 초 동안 느려진다. 더 센 쪽이 남는다.
func apply_slow(amt: float, t: float, kind := "") -> void:
	if amt >= slow_amt or slow_t <= 0.0:
		slow_amt = amt
		slow_kind = kind
	slow_t = maxf(slow_t, t)


func slowed() -> bool:
	return slow_t > 0.0 and slow_amt > 0.0


# ---------------- 분신, 방벽, 표식 ----------------

func cloaked() -> bool:
	return cloak_t > 0.0


## 공격하면 투명이 풀린다
func break_cloak() -> void:
	if cloak_t > 0.0:
		cloak_t = 0.0
		ended.emit("cloak")


func barrier_up() -> bool:
	return barrier_t > 0.0


## 방벽이 칼을 한 번 막고 깨진다
func break_barrier() -> void:
	barrier_t = 0.0


func is_marked() -> bool:
	return marked_t > 0.0


func set_mark(t: float) -> void:
	marked_t = t


## 표식이 붙은 상대를 때렸다: 피해 배율을 돌려주고 표식을 지운다 (없으면 1)
func consume_mark() -> float:
	if marked_t <= 0.0:
		return 1.0
	marked_t = 0.0
	ended.emit("mark")
	return float(info("mark").bonus)


# ---------------- 되감기 ----------------

func _record(delta: float) -> void:
	for h in _hist:
		h[0] += delta
	var back := float(info("rewind").back)
	while _hist.size() > 1 and float(_hist[1][0]) >= back:
		_hist.pop_front()
	_hist_step -= delta
	if _hist_step <= 0.0 and _owner is Node3D and (_owner as Node3D).is_inside_tree():
		_hist_step = HIST_EVERY
		var o := _owner as Node3D
		_hist.append([0.0, o.global_position, int(_owner.hp), o.rotation.y])


## 되감을 기록 {pos, hp, path(지나온 점들, 오래된 것부터), yaws(그때 몸 방향), hps}. 기록이 없으면 {}
func rewind_point() -> Dictionary:
	if _hist.is_empty():
		return {}
	var path: Array = []
	var yaws: Array = []
	var hps: Array = []
	for h in _hist:
		path.append(h[1])
		yaws.append(float(h[3]) if h.size() > 3 else 0.0)
		hps.append(int(h[2]))
	return {"pos": _hist[0][1], "hp": int(_hist[0][2]), "path": path, "yaws": yaws, "hps": hps}


func clear_history() -> void:
	_hist.clear()


## 다시 나왔다 (점령전): 걸려 있던 효과와 되감기 기록을 지운다. 쿨타임은 그대로
func refresh() -> void:
	reset_toggles()
	clear_history()
	loan = ""
	loan_first = false
	_loan_sprint_t = 0.0
	_haste_t = 0.0
	marked_t = 0.0
	slow_t = 0.0
	slow_amt = 0.0
	slow_kind = ""
