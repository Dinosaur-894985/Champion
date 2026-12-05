extends SceneTree
## 새 무기 사슬낫·활 점검.
##  1) 활 Q (속사): 10m 앞 AI 에게 화살이 날아가 맞는다 (화살 모양으로)
##  2) 활 시위 끝까지 당기기: 빠른 한 발보다 훨씬 세고, 막기를 깨뜨린다
##  3) 사슬낫 Q (사슬 끌어오기): 5.5m 앞 AI 를 맞혀 내 앞까지 끌어온다
##  4) 사슬낫 필살기 사슬 소용돌이: 5m 앞 AI 를 끌어당기고 끝에 벤다
##  5) 활 필살기 별빛 저격: 누르고 있으면 확대되고, 오래 조준할수록 세다
##  6) 별빛 저격은 막고 있는 상대도 꿰뚫는다 (빨리 놓은 한 발)
##  7) AI 사슬낫: 중간 거리에서 사슬을 던져 나를 끌어온다
##  8) AI 활: 멀리서 스스로 쏜다
##  9) 사슬 걸기: 공중에서 Q 로 벽/지붕에 사슬을 걸고 날아간다
## 실행: godot --headless --fixed-fps 60 -s res://tests/chain_bow_test.gd

const GAME := preload("res://scenes/main.tscn")
const PARTS := 9

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	if OS.get_environment("CB_FROM") != "":
		_part = int(OS.get_environment("CB_FROM")) - 1   # 이 번호부터만 (고칠 때)
	_next()


func _weapon_for(part: int) -> Array:
	match part:
		1, 2, 5, 6:
			return ["bow", "sword"]
		3, 4, 9:
			return ["kusarigama", "sword"]
		7:
			return ["sword", "kusarigama"]
		8:
			return ["sword", "bow"]
	return ["sword", "sword"]


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	for a in ["attack", "block"]:
		Input.action_release(a)
	if _part > PARTS:
		print("CHAINBOW => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	var w := _weapon_for(_part)
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = w[0]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = w[1]
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _check(name: String, ok: bool, detail: String) -> void:
	print("%-14s %s  => %s" % [name, detail, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _place(p: Player, ai: Duelist, gap: float, side := 0.0) -> void:
	p.global_position = Vector3(0, 0.1, gap * 0.5)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0
	p.velocity = Vector3.ZERO
	p.stamina = p.max_stamina
	ai.global_position = Vector3(side, 0.1, -gap * 0.5)
	ai.rotation.y = PI
	ai.velocity = Vector3.ZERO
	ai._push = Vector3.ZERO


func _hold_ai(ai: Duelist) -> void:
	ai.active = false
	ai.hp = 100000
	ai.max_hp = 100000
	ai.parry_chance = 0.0
	ai.block_chance = 0.0
	ai.dodge_chance = 0.0
	ai.counter_chance = 0.0
	ai.sm.go("idle")


func _ai_lost(ai: Duelist) -> int:
	return int(ai.max_hp) - int(ai.hp)


func _process(_delta: float) -> bool:
	if _part > PARTS or _game == null:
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
		p.hp = 100000
		p.max_hp = 100000
		p.attack_received.connect(func(r): _v["me_" + r] = int(_v.get("me_" + r, 0)) + 1)
	match _part:
		1: _quick_shot(p, ai)
		2: _full_draw(p, ai)
		3: _chain_pull(p, ai)
		4: _vortex(p, ai)
		5: _snipe_hold(p, ai)
		6: _snipe_block(p, ai)
		7: _ai_chain(p, ai)
		8: _ai_bow(p, ai)
		9: _hook(p, ai)
	return false


# 1) 활 Q: 빠른 한 발
func _quick_shot(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 10.0)
	if _f == 5:
		p._request_attack("heavy")
	if _f > 5 and _f < 40:
		for c in _game.get_children():
			if c is Projectile and (c as Projectile).info.get("shot", "") == "arrow":
				_v.arrow = true
	if _f == 50:
		var n := int(ai.stats.get("got_hit", 0))
		_v.quick = _ai_lost(ai)
		_check("quick_shot", n >= 1 and _v.get("arrow", false) and p.ammo == p.ammo_max - 1,
				"ai_got_hit=%d arrow=%s ammo=%d/%d dmg=%d" % [n, _v.get("arrow", false), p.ammo, p.ammo_max, _v.quick])
		_next()


# 2) 시위 끝까지: 세고, 막기를 깬다
func _full_draw(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 10.0)
		ai.block_chance = 1.0
		ai.guard_dir = "mid"
		ai.sm.go("block")
	if _f > 2 and _f < 80 and ai.state != "block" and ai.state != "stagger":
		ai.sm.go("block")
	if _f > 2:
		ai._state_t = 0.4   # 계속 막고 있게
	if _f == 5:
		Input.action_press("attack")
		p.attack_pressed("", 0.0)
	if _f == 30:
		_v.charging = p.sm.state
	if _f == 60 and OS.get_environment("CB_DEBUG") != "":
		print("bow draw=%.2f hand=%s nock=%s lvl=%.2f" % [p._bow_draw, p._bow_hand.visible, p._bow_model.bow.nock.position, p._charge_level])
	if _f == 75:
		_v.full = p._charge_full
		Input.action_release("attack")
		p.attack_released()
	if _f == 110:
		var lost := _ai_lost(ai)
		var broke := int(ai.stats.get("got_hit", 0))
		_check("full_draw", _v.charging == "charge" and _v.full and lost >= 10 and broke >= 1,
				"state=%s full=%s lost=%d got_hit=%d (막기 깸)" % [_v.charging, _v.full, lost, broke])
		_next()


# 3) 사슬 끌어오기
func _chain_pull(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 5.6)
	if _f == 5:
		p._request_attack("heavy")
	if _f > 5 and _f < 60:
		if ai.is_pulled():
			_v.pulled = true
		if is_instance_valid(p._chain_fx):
			_v.chain = true
	if _f == 60:
		var d := Vector2(ai.global_position.x - p.global_position.x, ai.global_position.z - p.global_position.z).length()
		_check("chain_pull", int(ai.stats.get("got_hit", 0)) >= 1 and _v.get("pulled", false) and d < 3.0 and _v.get("chain", false),
				"hit=%d pulled=%s dist_after=%.1f chain_drawn=%s" % [int(ai.stats.get("got_hit", 0)), _v.get("pulled", false), d, _v.get("chain", false)])
		_next()


# 4) 사슬 소용돌이: 끌어당기고 끝에 벤다
func _vortex(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 5.0)
		p.gauge = Weapons.GAUGE_MAX
	if _f == 5:
		p.try_special()
	if _f == 160:
		# 끝 베기 전: 끌려와 있다
		_v.d = Vector2(ai.global_position.x - p.global_position.x, ai.global_position.z - p.global_position.z).length()
	if _f == 240:
		var lost := _ai_lost(ai)
		_check("vortex", lost >= 20 and float(_v.d) < 3.0 and p.sm.state != "special", "lost=%d dist_before_end=%.1f state=%s" % [lost, _v.d, p.sm.state])
		_next()


# 5) 별빛 저격: 누르고 있으면 확대, 오래 조준하면 세다
func _snipe_hold(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		p.gauge = Weapons.GAUGE_MAX
	if _f == 5:
		Input.action_press("special")
		p.try_special()
	if _f == 95:
		_v.fov = p.camera.fov
		_v.still = p.sm.state == "special" and p._sp_phase == "windup"
	if _f == 110:
		Input.action_release("special")
	if _f == 160:
		var lost := _ai_lost(ai)
		_check("snipe_hold", lost >= 25 and float(_v.fov) < 60.0 and _v.still, "lost=%d fov_while_aiming=%.0f still_aiming=%s" % [lost, _v.fov, _v.still])
		_next()


# 6) 별빛 저격은 막기를 꿰뚫는다
func _snipe_block(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 12.0)
		ai.active = true
		ai.guard_dir = "high"
		ai.sm.go("block")
		ai.active = false
		p.gauge = Weapons.GAUGE_MAX
	if _f == 5:
		p.try_special()
	if _f == 60:
		var lost := _ai_lost(ai)
		_check("snipe_block", lost >= 10 and int(ai.stats.get("got_blocked", 0)) == 0, "lost=%d ai_state=%s" % [lost, ai.state])
		_next()


# 7) AI 사슬낫이 나를 끌어온다
func _ai_chain(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 5.5)
		p.controls_enabled = false
	if p.is_pulled():
		_v.pulled = true
	if _f > 2 and not p.is_pulled() and not _v.get("pulled", false):
		p.global_position = Vector3(0, 0.1, 2.75)
		p.velocity = Vector3.ZERO
		if ai.state in ["approach", "circle", "idle"]:
			ai.global_position = Vector3(0, ai.global_position.y, -2.75)   # 중간 거리를 지키게
	if _f == 420 or (_v.get("pulled", false) and _f > 30 and not _v.has("done")):
		_v.done = true
		_check("ai_chain", _v.get("pulled", false), "heavy=%d pulled=%s" % [int(ai.stats.get("move_heavy", 0)), _v.get("pulled", false)])
		_next()


# 8) AI 활은 멀리서 쏜다
func _ai_bow(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 14.0)
		p.controls_enabled = false
	if _f > 2:
		p.global_position = Vector3(0, 0.1, 7.0)
		p.velocity = Vector3.ZERO
	if _f == 300:
		var shot := int(ai.stats.get("move_heavy", 0)) + int(ai.stats.get("move_charge", 0))
		var got := int(_v.get("me_hit", 0)) + int(_v.get("me_guard_broken", 0))
		_check("ai_bow", shot >= 1 and got >= 1, "shots=%d me_hit=%d" % [shot, got])
		_next()


# 9) 사슬 걸기: 위를 보고 Q
func _hook(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		ai.global_position = Vector3(30, 0.1, 30)
		p.global_position = Vector3(0, 0.1, 0)
		p.velocity = Vector3.ZERO
	if _f == 4:
		# 가장 가까운 높은 벽/지붕을 찾아 그쪽 위를 본다
		var best := Vector3.ZERO
		var best_d := 99.0
		for a in 24:
			var yaw := TAU * float(a) / 24.0
			for pitch in [0.35, 0.6, 0.85]:
				var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
				var from := p.global_position + Vector3.UP * 1.6
				var q := PhysicsRayQueryParameters3D.create(from, from + dir * 14.0, 1, [p.get_rid()])
				var h := p.get_world_3d().direct_space_state.intersect_ray(q)
				if not h.is_empty():
					var d := from.distance_to(h.position)
					if d > 4.0 and d < best_d:
						best_d = d
						best = Vector3(yaw, pitch, 0)
		_v.found = best_d < 99.0
		p.rotation.y = best.x
		p.head.rotation.x = best.y
	if _f == 6:
		p._request_attack("heavy")
		_v.state = p.sm.state
		_v.hooking = p._hooking
	if _f == 60:
		_check("hook", not _v.found or (_v.state == "grapple" and _v.hooking and p._hook_cd > 0.0),
				"found_target=%s state=%s hooking=%s" % [_v.found, _v.state, _v.hooking])
		_next()
