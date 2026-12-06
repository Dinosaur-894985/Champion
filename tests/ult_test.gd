extends SceneTree
## 무기별 필살기 (2026-12 개편) 점검. 사슬낫·활은 chain_bow_test, 무기마다 기본 맞히기는 smoke_test only=weapons.
##  1) 한손검 맹세의 반격: 자세 중에 AI 가 치면 피해 없이 받아치고 AI 가 크게 맞는다
##  2) 한손검: 아무도 안 치면 초승달 검기가 8m 앞 AI 에게 닿는다
##  3) AI 한손검: AI 자세 중에 내가 치면 받아쳐서 내가 맞는다
##  4) 대검 거인의 칼: 빨리 놓으면 9m 앞에 안 닿고, 오래 모으면 닿는다
##  5) 쌍단검 그림자 연무: 여러 번 베고, 그동안 나는 맞지 않는다
##  6) 창 비상 투창: 14m 앞 AI 에 꽂히고 나는 그 앞까지 날아간다
##  7) 봉 회전 방벽: 도는 동안 앞에서 친 공격은 막힌다
##  8) 수리검 칼날 궤도: 몸 둘레 날이 베고, 다시 누르면 멀리 날아가 맞는다
##  9) 맨몸 백열 연권: 띄워서 여러 번 친다
## 10) 망치 천둥 낙하: 10m 앞 AI 쪽으로 뛰어가 내리친다
## 11) 권총 총잡이의 춤: 옆으로 구르며 여러 발 맞힌다
## 실행: godot --headless --fixed-fps 60 -s res://tests/ult_test.gd

const GAME := preload("res://scenes/main.tscn")
const WEAPONS := ["sword", "sword", "sword", "greatsword", "daggers", "spear", "staff", "shuriken", "fists", "hammer", "pistol"]

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(11)
	if OS.get_environment("ULT_FROM") != "":
		_part = int(OS.get_environment("ULT_FROM")) - 1
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	Input.action_release("special")
	if _part > WEAPONS.size():
		print("ULT => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = WEAPONS[_part - 1]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = "sword"
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _check(name: String, ok: bool, detail: String) -> void:
	print("%-12s %s  => %s" % [name, detail, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _place(p: Player, ai: Duelist, gap: float) -> void:
	p.global_position = Vector3(0, 0.1, gap * 0.5)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0
	p.velocity = Vector3.ZERO
	ai.global_position = Vector3(0, 0.1, -gap * 0.5)
	ai.rotation.y = PI
	ai.velocity = Vector3.ZERO
	ai._push = Vector3.ZERO


func _hold_ai(ai: Duelist) -> void:
	ai.active = false
	ai.parry_chance = 0.0
	ai.block_chance = 0.0
	ai.dodge_chance = 0.0
	ai.counter_chance = 0.0
	ai.sm.go("idle")


func _lost(d) -> int:
	return int(d.max_hp) - int(d.hp)


func _flat(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


func _process(_delta: float) -> bool:
	if _part > WEAPONS.size() or _game == null:
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if not p.controls_enabled and not _v.has("start"):
		return false
	_f += 1
	if _f == 1:
		_v.start = true
		_game.arena.director.running = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for d in [p, ai]:
			d.hp = 100000
			d.max_hp = 100000
		p.attack_received.connect(func(r): _v["me_" + r] = int(_v.get("me_" + r, 0)) + 1)
		_hold_ai(ai)
	if _f == 2:
		p.gauge = Weapons.GAUGE_MAX
	match _part:
		1: _vow_counter(p, ai)
		2: _vow_wave(p, ai)
		3: _ai_vow(p, ai)
		4: _colossus(p, ai)
		5: _dance(p, ai)
		6: _javelin(p, ai)
		7: _spinwall(p, ai)
		8: _orbit(p, ai)
		9: _meteor(p, ai)
		10: _leap(p, ai)
		11: _gundance(p, ai)
	return false


func _vow_counter(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.2)
	if _f == 5:
		p.try_special()
	if _f == 12:
		ai.active = true
		ai._start_attack("slash1")
	if _f == 70:
		_check("vow_counter", _lost(p) == 0 and int(_v.get("me_parried", 0)) >= 1 and _lost(ai) >= 25,
				"me_lost=%d parried=%d ai_lost=%d" % [_lost(p), int(_v.get("me_parried", 0)), _lost(ai)])
		_next()


func _vow_wave(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 8.0)
	if _f == 5:
		p.try_special()
	if _f == 100:
		_check("vow_wave", _lost(ai) >= 12, "ai_lost=%d" % _lost(ai))
		_next()


func _ai_vow(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.2)
		ai.active = true
		ai.gauge = Weapons.GAUGE_MAX
		ai._start_attack("special")
	if ai.state == "strike" and not _v.has("hit"):
		_v.hit = true
		var r: String = ai.take_hit({"move": "slash1", "damage": 10, "react": "flinch", "guard": "normal", "dir": "side"}, Vector3(0, 0, -1), p)
		_v.r = r
	if _f == 90:
		_check("ai_vow", str(_v.get("r", "")) == "parried" and _lost(ai) == 0 and _lost(p) >= 20,
				"result=%s ai_lost=%d me_lost=%d" % [_v.get("r", ""), _lost(ai), _lost(p)])
		_next()


func _colossus(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 9.0)
	if _f == 5:
		p.try_special()   # 누르지 않음 → 바로 짧게
	if _f == 60:
		_v.quick = _lost(ai)
		p.gauge = Weapons.GAUGE_MAX
		_place(p, ai, 9.0)
	if _f == 75:
		Input.action_press("special")
		p.try_special()
	if _f == 165:
		Input.action_release("special")
	if _f == 210:
		_check("colossus", int(_v.quick) == 0 and _lost(ai) >= 35, "quick_lost=%d held_lost=%d" % [_v.quick, _lost(ai)])
		_next()


func _dance(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 5.0)
	if _f == 5:
		p.try_special()
	if _f == 15:
		ai.active = true
		ai._start_attack("slash1")
	if _f == 80:
		_check("dance", int(ai.stats.get("got_hit", 0)) >= 4 and _lost(p) == 0, "ai_hits=%d me_lost=%d" % [int(ai.stats.get("got_hit", 0)), _lost(p)])
		_next()


func _javelin(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 14.0)
	if _f == 5:
		p.try_special()
	if _f == 100:
		var d := _flat(p, ai)
		_check("javelin", _lost(ai) >= 15 and d < 6.0, "ai_lost=%d dist_after=%.1f" % [_lost(ai), d])
		_next()


func _spinwall(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.4)
	if _f == 5:
		p.try_special()
	if _f == 25:
		var r := p.receive_attack({"move": "heavy", "damage": 20, "react": "stagger", "guard": "break", "dir": "high"}, ai)
		_v.r = r
	if _f == 150:
		_check("spinwall", str(_v.r) == "blocked" and _lost(p) == 0 and _lost(ai) >= 15,
				"result=%s me_lost=%d ai_lost=%d" % [_v.r, _lost(p), _lost(ai)])
		_next()


func _orbit(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 1.8)
	if _f == 5:
		p.try_special()
	if _f == 60:
		_v.near = int(ai.stats.get("got_hit", 0))
		_place(p, ai, 10.0)
	if _f == 64:
		p.try_special()   # 다시 누름 → 날린다
	if _f == 130:
		var far := int(ai.stats.get("got_hit", 0)) - int(_v.near)
		_check("orbit", int(_v.near) >= 1 and far >= 3,
				"near_hits=%d far_hits=%d" % [_v.near, far])
		_next()


func _meteor(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 3.5)
	if _f == 5:
		p.try_special()
	if _f > 5:
		_v.top = maxf(float(_v.get("top", 0.0)), ai.global_position.y)
	if _f == 120:
		_check("meteor", int(ai.stats.get("got_hit", 0)) >= 6 and float(_v.top) > 1.2,
				"ai_hits=%d ai_top_y=%.1f" % [int(ai.stats.get("got_hit", 0)), _v.top])
		_next()


func _leap(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 10.0)
	if _f == 5:
		p.try_special()
	if _f == 110:
		var d := _flat(p, ai)
		_check("leap", _lost(ai) >= 20 and d < 5.0, "ai_lost=%d dist_after=%.1f" % [_lost(ai), d])
		_next()


func _gundance(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 8.0)
		_v.x0 = p.global_position.x
	if _f == 5:
		p.try_special()
	if _f == 80:
		var moved := absf(p.global_position.x - float(_v.x0))
		_check("gundance", int(ai.stats.get("got_hit", 0)) >= 4 and moved > 1.0,
				"ai_hits=%d moved_side=%.1f" % [int(ai.stats.get("got_hit", 0)), moved])
		_next()
