extends SceneTree
## 새 무기 망치·권총·마법 지팡이 점검.
##  1) 망치 연속기: 마우스 방향과 상관없이 늘 왼→오, 오→왼, 내려찍기 (끊기면 첫 타부터)
##  2) 망치 내려찍기: 앞 두 번을 맞히면 막고 있는 상대의 막기를 깨고 더 아프다
##  3) 권총 Q: 총알이 날아가 맞고, 여섯 발을 다 쓰면 장전한 뒤 다시 가득 (떨어진 총알은 없다)
##  4) 권총 조준 끝까지: 막기를 깨뜨린다
##  5) 마법 구슬: 비껴 선 상대도 따라가 맞는다
##  6) 낙뢰: 고리 안에 서 있으면 맞고 (막아도), 고리 밖으로 빠지면 안 맞는다
##  7) AI 권총·마법: 멀리서 스스로 쏜다
## 실행: godot --headless --fixed-fps 60 -s res://tests/hammer_gun_magic_test.gd

const GAME := preload("res://scenes/main.tscn")
const PARTS := 8

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(11)
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	_next()


func _weapon_for(part: int) -> Array:
	match part:
		1, 2:
			return ["hammer", "sword"]
		3, 4:
			return ["pistol", "sword"]
		5, 6, 7:
			return ["magic", "sword"]
		8:
			return ["sword", "pistol"]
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
		print("HAMMERGUNMAGIC => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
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


func _keep_blocking(ai: Duelist, dir: String) -> void:
	ai.guard_dir = dir
	if ai.state != "block" and ai.state != "stagger" and ai.state != "knockdown":
		ai.sm.go("block")
	ai._state_t = 0.4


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
		p.attack_started.connect(func(k): (_v.get_or_add("moves", []) as Array).append(k))
	match _part:
		1: _hammer_order(p, ai)
		2: _hammer_slam(p, ai)
		3: _pistol_reload(p, ai)
		4: _pistol_aim(p, ai)
		5: _orb(p, ai)
		6: _bolt(p, ai)
		7: _bolt_dodge(p, ai)
		8: _ai_shoots(p, ai)
	return false


# 1) 망치: 위·아래로 마우스를 움직여 눌러도 늘 같은 순서
func _hammer_order(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 2.2)
	var dirs := [AttackDir.HIGH, AttackDir.MID, AttackDir.HIGH, "", "", AttackDir.MID]
	for i in dirs.size():
		if _f == 5 + i * 16:
			p.attack_pressed(dirs[i], 0.0)
			p.attack_released()
	if _f == 220:
		var mv: Array = _v.get("moves", [])
		var want := ["slash1", "slash2", "slash3"]
		var ok := mv.size() >= 3 and mv.slice(0, 3) == want
		_check("hammer_order", ok, "moves=%s" % [mv])
		_next()


# 2) 망치: 두 번 맞히고 내려찍기 → 막기를 깬다
func _hammer_slam(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 2.2)
	if _f > 2 and _f < 200:
		ai.global_position = Vector3(0, 0.1, p.global_position.z - 2.2)   # 밀려도 다시 앞에
		ai.velocity = Vector3.ZERO
	# 첫 두 번은 맞고, 내려찍기 직전부터 위로 막는다
	if _f > 2 and _f < 200 and p._move == "slash3":
		_keep_blocking(ai, "high")
	for i in 3:
		if _f == 5 + i * 16:
			p.attack_pressed("", 0.0)
			p.attack_released()
	if _f == 200:
		var broke := int(ai.stats.get("res_guard_broken", 0)) + int(ai.stats.get("guard_broken", 0))
		_check("hammer_slam", p._chain_landed >= 2 and _ai_lost(ai) >= 30 and int(ai.stats.get("got_hit", 0)) >= 3,
				"landed=%d lost=%d got_hit=%d" % [p._chain_landed, _ai_lost(ai), int(ai.stats.get("got_hit", 0))])
		_next()


# 3) 권총: 여섯 발 → 장전 → 다시 가득
func _pistol_reload(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 9.0)
	if _f >= 5 and _f <= 5 + 6 * 24 and (_f - 5) % 24 == 0:
		p.sm.go("free")
		p._request_attack("heavy")
	if _f > 5 and _f < 160:
		for c in _game.get_children():
			if c is Projectile and (c as Projectile).info.get("shot", "") == "bullet":
				_v.bullet = true
				if (c as Projectile).info.get("no_pick", false):
					_v.no_pick = true
	if _f == 5 + 6 * 24 + 8:
		_v.empty = p.ammo
	if _f == 5 + 6 * 24 + 8 + 100:
		var n := int(ai.stats.get("got_hit", 0))
		_check("pistol_reload", n >= 4 and _v.get("bullet", false) and _v.get("no_pick", false) and int(_v.empty) == 0 and p.ammo == p.ammo_max,
				"got_hit=%d bullet=%s empty=%d after_reload=%d/%d" % [n, _v.get("bullet", false), int(_v.get("empty", -1)), p.ammo, p.ammo_max])
		_next()


# 4) 권총 조준 끝까지: 막기를 깬다
func _pistol_aim(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 6.0)
	if _f > 2 and _f < 100:
		_keep_blocking(ai, "mid")
	if _f == 5:
		Input.action_press("attack")
		p.attack_pressed("", 0.0)
	if _f == 75:
		_v.full = p._charge_full
		Input.action_release("attack")
		p.attack_released()
	if _f == 110:
		_check("pistol_aim", _v.full and _ai_lost(ai) >= 12 and int(ai.stats.get("got_hit", 0)) >= 1,
				"full=%s lost=%d got_hit=%d" % [_v.full, _ai_lost(ai), int(ai.stats.get("got_hit", 0))])
		_next()


# 5) 마력 구슬: 비껴 선 상대를 따라가 맞는다
func _orb(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 10.0, 1.6)
		p.rotation.y = 0.0
	if _f == 5:
		p._request_attack("heavy")
	if _f > 5 and _f < 90:
		for c in _game.get_children():
			if c is Projectile and (c as Projectile).info.get("shot", "") == "orb":
				_v.orb = true
	if _f == 100:
		_check("orb_homing", _v.get("orb", false) and int(ai.stats.get("got_hit", 0)) >= 1 and p.ammo == p.ammo_max - 1,
				"orb=%s got_hit=%d mana=%d/%d" % [_v.get("orb", false), int(ai.stats.get("got_hit", 0)), p.ammo, p.ammo_max])
		_next()


# 6) 낙뢰: 막고 서 있어도 맞는다
func _bolt(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 8.0)
		p.gauge = Weapons.GAUGE_MAX
	if _f > 2 and _f < 120:
		_keep_blocking(ai, "high")
	if _f == 5:
		p.try_special()
	if _f > 5 and _f < 60:
		for c in _game.get_children():
			if c is MagicFx:
				_v.ring = true
	if _f == 130:
		_check("bolt_hit", _v.get("ring", false) and _ai_lost(ai) >= 20,
				"ring=%s lost=%d" % [_v.get("ring", false), _ai_lost(ai)])
		_next()


# 7) 낙뢰: 고리가 멈춘 뒤 밖으로 빠지면 안 맞는다
func _bolt_dodge(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 8.0)
		p.gauge = Weapons.GAUGE_MAX
	if _f == 5:
		p.try_special()
	var sp := Weapons.move("magic", "special")
	var lock_f := 5 + int((float(sp.windup) + float(sp.track) + 0.05) * 60.0)
	if _f == lock_f:
		ai.global_position += Vector3(4.0, 0, 0)   # 옆으로 크게 빠진다
	if _f == 130:
		_check("bolt_dodge", _ai_lost(ai) == 0, "lost=%d (0 이어야)" % _ai_lost(ai))
		_next()


# 8) AI 권총: 멀리서 스스로 쏜다
func _ai_shoots(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 10.0)
		ai.active = true
	if _f > 2 and _f < 400:
		p.global_position = Vector3(0, 0.1, 5.0)
		for c in _game.get_children():
			if c is Projectile and (c as Projectile).info.get("shot", "") == "bullet":
				_v.shot = true
	if _f == 400:
		_check("ai_pistol", _v.get("shot", false), "shot=%s" % _v.get("shot", false))
		_next()
