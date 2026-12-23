extends SceneTree
## 밸런스 측정: 화면 없이 AI 둘을 맞붙여 무기와 스킬의 세기를 잰다 (사람 자리 없이 양쪽 모두 Duelist).
## smoke_test 의 자동 조종(bot=)과 달리 고유 동작·필살기·특수 스킬을 양쪽이 다 쓴다.
## 한 실행 안에서 여러 판을 잇달아 하고, 판마다 처음 서는 자리와 판단 순서를 바꿔 공평하게 한다.
##
##   godot --headless --fixed-fps 60 -s res://tests/ai_duel_sim.gd -- a=sword b=bow n=12 seed=1
##   a= b=        무기. 쉼표로 여러 개를 적으면 모든 짝을 붙인다 (같은 무기끼리는 건너뛴다. same=1 이면 붙인다)
##   as= bs=      특수 스킬 (+ 로 둘). 스킬 값만큼 능력치 총점을 깎아 공평하게 맞춘다
##   av= bv=      능력치 "힘,체력,민첩,기술,지구력" (없으면 고르게 나눈다)
##   raw=1        AI 전용 약화(무기 표 ai 칸의 hard_*)를 빼고 무기 자체만 견준다
##   diff=normal  map=a  maxs=120(초)
## 많이 돌리고 표로 보려면 tools/balance_matrix.sh

var _n := 12
var _pairs: Array = []
var _pi := 0
var _gi := 0
var _seed := 1
var _diff := "normal"
var _max_f := 7200
var _sk := [[], []]
var _st := ["", ""]
var _tag := ""
var _raw := false

var _arena: Arena
var _ring: Node3D
var _f: Array = [null, null]       # 0 = a, 1 = b
var _was := ["", ""]
var _frame := 0
var _wait := 0
var _dist_sum := 0.0


func _initialize() -> void:
	var map := "a"
	var ws := [["sword"], ["sword"]]
	var same := false
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"a": ws[0] = Array(kv[1].split(","))
			"b": ws[1] = Array(kv[1].split(","))
			"as": _sk[0] = Array(kv[1].split("+", false))
			"bs": _sk[1] = Array(kv[1].split("+", false))
			"av": _st[0] = kv[1]
			"bv": _st[1] = kv[1]
			"n": _n = int(kv[1])
			"seed": _seed = int(kv[1])
			"diff": _diff = kv[1]
			"map": map = kv[1]
			"maxs": _max_f = int(kv[1]) * 60
			"same": same = kv[1] == "1"
			"tag": _tag = kv[1]
			"raw": _raw = kv[1] == "1"
	for x in ws[0]:
		for y in ws[1]:
			if x != y or same:
				_pairs.append([x, y])
	Game.map_choice = map
	Game.record_results = false
	_arena = Arena.new()
	_arena.theme = Game.arena_theme()
	_arena.layout = Game.arena_layout()
	root.add_child(_arena)


func _process(_delta: float) -> bool:
	_frame += 1
	if _wait > 0:
		_wait -= 1
		return false
	if _ring == null:
		if _pi >= _pairs.size():
			quit()
			return true
		_start()
		return false
	_arena.director.time = 0.0   # 바닥이 무너지지 않게: 무기와 스킬만 본다
	for i in 2:
		_watch(i)
	var a: Duelist = _f[0]
	var b: Duelist = _f[1]
	_dist_sum += a.global_position.distance_to(b.global_position)
	if a.dead or b.dead or _frame > _max_f:
		_finish(a, b)
	return false


## 능력치: 정해 주지 않으면 총점에서 스킬 값을 뺀 만큼을 다섯 칸에 고르게
func _build(i: int, weapon: String) -> CharacterBuild:
	var b := CharacterBuild.new()
	b.weapon = weapon
	b.skills = _sk[i].duplicate()
	if _st[i] != "":
		var parts: PackedStringArray = _st[i].split(",")
		for k in 5:
			b.stats[CharacterBuild.STAT_ORDER[k]] = int(parts[k])
		return b
	var left := CharacterBuild.POINTS
	for s in b.skills:
		left -= int(CharacterBuild.SKILLS[s].cost)
	for k in 5:
		b.stats[CharacterBuild.STAT_ORDER[k]] = left / 5
	# 나머지 점수는 판마다 다른 칸에
	for k in left % 5:
		b.stats[CharacterBuild.STAT_ORDER[(_gi + k * 2) % 5]] += 1
	return b


func _start() -> void:
	seed(hash([_seed, _pi, _gi]))
	_ring = Node3D.new()
	root.add_child(_ring)
	var flip := _gi % 2 == 1
	var side_flip := (_gi / 2) % 2 == 1
	for k in 2:
		var i := 1 - k if flip else k   # 먼저 판단하는 쪽을 번갈아
		var d := Duelist.new()
		d.build = _build(i, _pairs[_pi][i])
		d.difficulty = _diff
		var front := (i == 0) != side_flip
		d.position = _arena.place(Vector3(0, 0.1, 6.0 if front else -6.0))
		d.rotation.y = _arena.yaw(0.0 if front else PI)
		d.arena = _arena
		_ring.add_child(d)
		_f[i] = d
		if _raw and _diff in ["normal", "hard"]:
			d.late_read /= maxf(d._style("hard_late_read"), 0.01)
			d._damage_scale /= d._style("hard_damage")
			d._taken_scale /= d._style("hard_taken")
			d.combo_chance /= maxf(d._style("hard_combo"), 0.01)
	for i in 2:
		var me: Duelist = _f[i]
		var foe: Duelist = _f[1 - i]
		me.target = foe
		me.attack_began.connect(func(kind: String, _t: float): foe.on_target_attack(kind))
		me.ult_event.connect(func(kind: String): foe.on_target_ult_event(kind))
		me.active = true
		me.set_process(false)   # 몸 그림·효과는 건너뛴다: 결과는 똑같고 두 배 넘게 빠르다
	_arena.set_fighters(_f)
	_arena.director.items = false
	_was = ["", ""]
	_frame = 0
	_dist_sum = 0.0


## 준비하던 공격을 거두면 상대에게 속임수로 보인다 (TeamMatch 와 같은 규칙)
func _watch(i: int) -> void:
	var d: Duelist = _f[i]
	if _was[i] == "windup" and d.state not in ["windup", "strike", "stagger", "dead"]:
		(_f[1 - i] as Duelist).on_target_feint()
	_was[i] = d.state


func _finish(a: Duelist, b: Duelist) -> void:
	var win := "time"
	if a.dead != b.dead:
		win = "b" if a.dead else "a"
	var tag := _tag if _tag != "" else "%s:%s" % _pairs[_pi]
	print("SIM %s win=%s a_hp=%.2f b_hp=%.2f t=%.1f dist=%.1f A{%s} B{%s}" % [tag, win, maxf(a.hp, 0) / a.max_hp,
			maxf(b.hp, 0) / b.max_hp, _frame / 60.0, _dist_sum / maxi(_frame, 1), _brief(a), _brief(b)])
	_ring.queue_free()
	_ring = null
	_f = [null, null]
	_wait = 3
	_gi += 1
	if _gi >= _n:
		_gi = 0
		_pi += 1


## 무슨 동작·스킬을 몇 번 썼나
func _brief(d: Duelist) -> String:
	var out := []
	for k in d.stats:
		if str(k).begins_with("move_") or str(k).begins_with("skill_") or str(k).begins_with("res_"):
			out.append("%s=%d" % [k, d.stats[k]])
	return " ".join(out)
