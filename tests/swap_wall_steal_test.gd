extends SceneTree
## 새 스킬 3종 점검 (자리 바꾸기, 벽 세우기, 스킬 훔치기)
##  1) 자리 바꾸기: 위치가 맞바뀌고 서로 마주 본다. AI 가 휘두르던 공격은 끊긴다
##  2) 못 바꾸는 때: AI 가 대시로 피하는 중이면 안 바뀐다. 벽에 가리면 쓰지 않는다 (쿨타임도 안 든다)
##  3) 벽: 화살을 막고, 벽 뒤의 AI 는 칼에 안 맞고 벽만 닳는다. 다 닳으면 무너진다
##  4) 벽: 발밑에 세우면 나를 태우고 솟는다. 시간이 지나면 사라진다. 필살기엔 한 번에 부서진다
##  5) 훔치기: 상대가 마지막에 쓴 스킬을 쓴다. 아직 없으면 안 써진다. 훔친 질주는 저절로 꺼진다
##  6~8) AI 가 세 스킬을 스스로 쓴다
##  9) AI 는 내가 세운 벽에 막혀 멈추지 않는다 (돌아오거나 부순다)
## 실행: godot --headless --fixed-fps 60 -s res://tests/swap_wall_steal_test.gd

const GAME := preload("res://scenes/main.tscn")
const PARTS := 9

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(23)
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	if OS.get_environment("NS_FROM") != "":
		_part = int(OS.get_environment("NS_FROM")) - 1
	_next()


## [내 스킬, AI 스킬]
func _setup_for(part: int) -> Array:
	match part:
		1, 2: return [["swap"], ["wall"]]
		3, 4, 9: return [["barricade"], ["wall"]]
		5: return [["steal"], ["blink", "sprint"]]
		6: return [["wall"], ["swap"]]
		7: return [["wall"], ["barricade"]]
		8: return [["blink"], ["steal"]]
	return [[], []]


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > PARTS:
		print("SWAPWALLSTEAL => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	var s := _setup_for(_part)
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = "sword"
	Game.test_player_build.skills = s[0]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.skills = s[1]
	Game.current_opponent.weapon = "sword"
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
	p.stamina = p.max_stamina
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


func _ready_again(k: SkillKit) -> void:
	for s in k._cd:
		k._cd[s] = 0.0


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
		ai.hp = 100000
		ai.max_hp = 100000
	match _part:
		1: _swap(p, ai)
		2: _swap_denied(p, ai)
		3: _wall(p, ai)
		4: _pillar(p, ai)
		5: _steal(p, ai)
		6, 7, 8: _ai_uses(p, ai)
		9: _ai_blocked(p, ai)
	return false


func _faces(a: Node3D, b: Node3D) -> bool:
	var to := b.global_position - a.global_position
	to.y = 0
	return (-a.global_basis.z).dot(to.normalized()) > 0.9


func _swap(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 5.0)
		ai._start_attack("heavy")
		ai.active = false
	if _f == 6:
		_v.windup = ai.sm.state
		_v.a = p.global_position
		_v.b = ai.global_position
		_v.used = p.use_skill("swap")
		_v.state = ai.sm.state
	if _f == 20:   # 몇 순간 뒤에도 그 자리에 있나 (겹친 몸이 튕겨 나가지 않게)
		var ok: bool = p.global_position.distance_to(_v.b) < 0.3 and ai.global_position.distance_to(_v.a) < 0.3
		_check("swap", _v.used and ok and _faces(p, ai) and _v.windup == "windup" and _v.state != "windup" and p.skills.cooldown_left("swap") > 5.0,
				"used=%s swapped=%s facing=%s ai %s -> %s" % [_v.used, ok, _faces(p, ai), _v.windup, _v.state])
		_next()


func _swap_denied(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 5.0)
	if _f == 4:
		_v.a = p.global_position
		ai._iframes = 0.3
		_v.used = p.use_skill("swap")
		_v.stay = p.global_position.distance_to(_v.a) < 0.1
		_ready_again(p.skills)
		ai._iframes = 0.0
		SkillWall.raise(ai, SkillWall.spot(ai, -ai.global_basis.z, 0.0))
	if _f == 30:
		_v.behind = p.use_skill("swap")
		_v.free = p.skills.cooldown_left("swap") <= 0.0
		_check("swap_denied", _v.used and _v.stay and not _v.behind and _v.free,
				"dodge: used=%s stayed=%s | behind wall: used=%s no_cooldown=%s" % [_v.used, _v.stay, _v.behind, _v.free])
		_next()


func _wall(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 4.0)
	if _f == 4:
		_v.used = p.use_skill("barricade")
		_v.up = is_instance_valid(p.skill_wall)
	if _f == 24 and _v.up:
		ai.global_position = p.skill_wall.global_position + Vector3(0, 0.05, -0.75)   # 벽 바로 뒤
		_v.ai0 = ai.hp
		_v.w0 = p.skill_wall.hp
		_v.me0 = p.hp
		var from := Vector3(0, 1.3, -9)
		Projectile.launch(_game, from, Vector3(0, 0, 1), 30.0, {"move": "heavy", "damage": 10, "react": "flinch", "guard": "normal", "dir": "side"}, ai, p)
		ai.global_position.x += 0.01
	if _f == 60 and _v.up:
		_v.arrow = p.hp == _v.me0
		_v.w1 = p.skill_wall.hp if is_instance_valid(p.skill_wall) else 0
		p.global_position = p.skill_wall.global_position + Vector3(0, 0.05, 0.9)
		p._request_attack("light")
	if _f == 100 and _v.up:
		_v.w2 = p.skill_wall.hp if is_instance_valid(p.skill_wall) else 0
		_v.safe = ai.hp == _v.ai0
		p.skill_wall.take_hit({"move": "heavy", "damage": 200}, Vector3.FORWARD, p)
	if _f == 104:
		var gone: bool = not is_instance_valid(p.skill_wall) or p.skill_wall.broken
		_check("wall", _v.used and _v.up and _v.arrow and _v.w1 < _v.w0 and _v.w2 < _v.w1 and _v.safe and gone,
				"used=%s arrow_stopped=%s wall_hp %d -> %d (arrow) -> %d (sword) ai_behind_safe=%s broke=%s" % [_v.used, _v.arrow, _v.w0, _v.w1, _v.w2, _v.safe, gone])
		_next()


func _pillar(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 9.0)
		p.head.rotation.x = -1.3
	if _f == 6:
		_v.y0 = p.global_position.y
		_v.used = p.use_skill("barricade")
	if _f == 80:
		_v.rise = p.global_position.y - _v.y0
		_v.on = p.is_on_floor() and is_instance_valid(p.skill_wall) and p.skill_wall.holds(p)
	if _f == 6 + 60 * 7:
		_v.gone = not is_instance_valid(p.skill_wall)
		_v.down = p.global_position.y - _v.y0 < 0.3
		p.head.rotation.x = 0.0
		_ready_again(p.skills)
		p.stamina = p.max_stamina
		p.use_skill("barricade")
		if is_instance_valid(p.skill_wall):
			p.skill_wall.take_hit({"move": "special", "damage": 5}, Vector3.FORWARD, ai)
			_v.ult = p.skill_wall.broken
	if _f == 10 + 60 * 7:
		_check("pillar", _v.used and _v.rise > 2.4 and _v.on and _v.gone and _v.down and _v.get("ult", false),
				"used=%s rise=%.2f standing=%s expired=%s back_down=%s ult_breaks=%s" % [_v.used, _v.rise, _v.on, _v.gone, _v.down, _v.get("ult", false)])
		_next()


func _steal(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 9.0)
	if _f == 4:
		ai.skills.last_used = ""   # 시작하자마자 AI 가 썼을 수 있다
		_v.empty = not p.use_skill("steal") and p.skills.cooldown_left("steal") <= 0.0
		ai.skills.use("blink")
		_v.preview = p.steal_preview()
		_v.at = p.global_position
		_v.used = p.use_skill("steal")
		_v.cd = p.skills.cooldown_left("steal")
		_v.again = p.use_skill("blink")   # 빌린 것은 한 번뿐이다
	if _f == 40:
		_v.moved = p.global_position.distance_to(_v.at)
		_ready_again(p.skills)
		p.stamina = p.max_stamina
		ai.skills.last_used = "sprint"
		p.use_skill("steal")
		_v.sprint = p.skills.sprint_on
	if _f == 40 + 60 * 5:
		_v.off = not p.skills.sprint_on
		_check("steal", _v.empty and _v.preview == "blink" and _v.used and _v.cd > 5.0 and not _v.again and _v.moved > 2.0 and _v.sprint and _v.off,
				"nothing_yet_free=%s preview=%s used=%s moved=%.1f twice=%s | sprint on=%s ends=%s" % [_v.empty, _v.preview, _v.used, _v.moved, _v.again, _v.sprint, _v.off])
		_next()


func _ai_uses(p: Player, ai: Duelist) -> void:
	var sk: String = ["swap", "barricade", "steal"][_part - 6]
	if _f == 2:
		_place(p, ai, 9.0)
	if _f % 60 == 0:
		_ready_again(ai.skills)
		ai.stamina = ai.max_stamina
		p.skills.last_used = "blink" if _part == 8 else ""
	if _f % 240 == 0:
		_place(p, ai, 9.0)
	if _part == 7 and _f % 60 == 30:
		var from := p.global_position + Vector3.UP * 1.3
		Projectile.launch(_game, from, ai.global_position + Vector3.UP * 1.15 - from, 24.0, {"move": "heavy", "damage": 10, "react": "flinch", "guard": "normal", "dir": "side"}, p, ai)
	if _part == 6 and _f % 60 == 45:
		p._request_attack("heavy")   # 큰 공격을 보면 자리를 바꿔 끊는다
	var n := int(ai.stats.get("skill_" + sk, 0))
	if n >= 2 or _f > 60 * 40:
		_check("ai_" + sk, n >= 2, "%s=%d t=%.1f ok=%d" % [sk, n, _f / 60.0, int(ai.stats.get("swap_ok", 0))])
		_next()


## 사이에 벽을 계속 세워도 AI 가 나에게 온다
func _ai_blocked(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_v.got = 0
		_v.tries = 0
		_v.worst = 0.0
	var t := (_f - 2) % 360
	if t == 0 and _f > 2 and _v.has("came"):
		_v.got += int(_v.came)
	if t == 0:
		_v.tries += 1
		_v.came = false
		_place(p, ai, 8.0)
		_ready_again(p.skills)
		p.stamina = p.max_stamina
		_v.up = p.use_skill("barricade")
		ai._wall_seen = null
	if t > 20 and not _v.came and p.global_position.distance_to(ai.global_position) < 2.8 and SkillWall.between(p, ai) == null:
		_v.came = true
		_v.worst = maxf(_v.worst, t / 60.0)
	if OS.has_environment("NS_LOG") and t % 30 == 0:
		print("%d t=%d d=%.1f %s break=%s goal=%s between=%s wall=%s" % [_v.get("tries", 0), t, p.global_position.distance_to(ai.global_position), ai.sm.state, ai._wall_break, ai._wall_goal != null, SkillWall.between(p, ai) != null, is_instance_valid(p.skill_wall)])
	if _v.get("tries", 0) > 6:
		_check("ai_vs_wall", _v.got >= 5, "reached=%d/6 slowest=%.1fs broke_wall_hits=%d" % [_v.got, _v.worst, int(ai.stats.get("hit_wall", 0))])
		_next()
