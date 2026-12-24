extends SceneTree
## 방패와 한손검 · 대낫 · 쌍부채 점검 (무기마다 기본 맞히기는 smoke_test only=weapons).
##   1) 방패 돌진: 돌진 중 앞에서 친 AI 공격은 막히고, 나는 다치지 않고 AI 를 때린다
##   2) 방패 던지기: 9m 앞 AI 에게 맞고 손으로 돌아온다. 없는 동안은 막기 기력이 많이 들고 돌진을 못 한다
##   3) 성벽 돌격: 5m 앞 AI 를 밀고 간다
##   4) AI 방패: 스스로 던지고 돌려받으며, 돌진 중 내 공격을 막는다
##   5) 대낫 넓은 베기: 비스듬히 옆에 선 AI 도 벤다 (한손검 폭으로는 안 닿는 자리)
##   6) 낚아채기: 5.0m 앞 AI 를 끌어온다. 물러나는 AI 는 더 아프다
##   7) 영혼 수확: 6m 앞 AI 를 끌어와 벤다. 체력이 깎인 상대는 더 아프다
##   8) 돌풍: AI 를 멀리 밀어낸다
##   9) 돌풍으로 날아오는 수리검을 던진 AI 에게 되돌린다. 던진 방패는 되돌리지 않고 주인에게 간다
##  10) 쌍부채 공중: 점프를 누르고 있으면 천천히 내려오고, 돌풍으로 한 번만 솟는다
##  11) 폭풍의 눈: 7m 앞 AI 를 여러 번 휩쓴다
##  12~14) AI 가 쓰는 필살기 셋이 나에게 맞는다
##  15) 돌아오는 방패: 갈 때 피한 상대도 올 때 한 번, 더 약하게 맞는다 (내가 던질 때, AI 가 던질 때)
## 실행: godot --headless --fixed-fps 60 -s res://tests/shield_scythe_fan_test.gd   (SSF_FROM=n 이면 n 번부터)

const GAME := preload("res://scenes/main.tscn")
## [내 무기, AI 무기]
const PARTS := [["shield", "sword"], ["shield", "sword"], ["shield", "sword"], ["sword", "shield"],
		["scythe", "sword"], ["scythe", "sword"], ["scythe", "sword"], ["fan", "sword"], ["fan", "shuriken"],
		["fan", "sword"], ["fan", "sword"], ["sword", "shield"], ["sword", "scythe"], ["sword", "fan"], ["shield", "shield"]]
const FULL := 100000

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(5)
	if OS.get_environment("SSF_FROM") != "":
		_part = int(OS.get_environment("SSF_FROM")) - 1
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	for a in ["attack", "block", "jump", "special"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	if _part > PARTS.size():
		print("SHIELDSCYTHEFAN => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = PARTS[_part - 1][0]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = PARTS[_part - 1][1]
	Game.opponent_mode = "preset"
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
	ai.parry_chance = 0.0
	ai.block_chance = 0.0
	ai.dodge_chance = 0.0
	ai.counter_chance = 0.0
	ai.ult_sense = 0.0
	ai.sm.go("idle")


func _ai_do(ai: Duelist, kind: String) -> void:
	ai.active = true
	ai.stamina = ai.max_stamina
	ai._start_attack(kind)
	ai._feint_checked = true
	ai._late_checked = true


func _lost(d) -> int:
	return int(d.max_hp) - int(d.hp)


func _flat(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


func _process(_delta: float) -> bool:
	if _part > PARTS.size() or _game == null:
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
			d.hp = FULL
			d.max_hp = FULL
		p.attack_received.connect(func(r): _v["me_" + r] = int(_v.get("me_" + r, 0)) + 1)
		_hold_ai(ai)
	if _f == 2:
		p.gauge = Weapons.GAUGE_MAX
	match _part:
		1: _bash(p, ai)
		2: _throw(p, ai)
		3: _bulwark(p, ai)
		4: _ai_shield(p, ai)
		5: _wide(p, ai)
		6: _hook(p, ai)
		7: _reap(p, ai)
		8: _gust(p, ai)
		9: _deflect(p, ai)
		10: _air(p, ai)
		11: _tempest(p, ai)
		15: _throw_back(p, ai)
		_: _ai_ult(p, ai)
	return false


func _bash(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.4)
	if _f == 5:
		_ai_do(ai, "slash1")
		_v.wind = int(ai._windup_len * 60.0)
	if _f > 5 and not _v.has("go") and ai.sm.state == "windup" and ai._state_t > ai._windup_len - 0.2:
		_v.go = true
		p._request_attack("heavy")
	# 막은 뒤 상대가 스스로 이어 때리는 것은 이 점검과 상관없다 (난수에 따라 달라진다)
	if int(_v.get("me_blocked", 0)) >= 1 and not _v.has("held"):
		_v.held = true
		_hold_ai(ai)
	if _f == 90:
		_check("bash", _lost(p) == 0 and int(_v.get("me_blocked", 0)) == 1, "me_lost=%d blocked=%d" % [_lost(p), int(_v.get("me_blocked", 0))])
		ai.active = false
		_hold_ai(ai)
		_place(p, ai, 4.0)
	if _f == 92:
		_v.at = ai.global_position
		p._request_attack("heavy")
	if _f == 140:
		var pushed: float = ai.global_position.distance_to(_v.at)
		_check("bash_hit", _lost(ai) >= 10 and pushed > 1.0, "ai_lost=%d pushed=%.1f" % [_lost(ai), pushed])
		_next()


func _throw(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 9.0)
	if _f == 5:
		Input.action_press("attack")
		p.attack_pressed()
	if _f == 75:
		Input.action_release("attack")
		p.attack_released()
	if _f > 75 and p.shield_away() and not _v.has("away"):
		_v.away = _f
		_v.bare = p.block_cost_mult()
		_v.hidden = false
	if _v.has("away") and _f == int(_v.away) + 3:
		_v.hidden = not p._shield_node.visible
		_v.no_bash = p.needs_shield(p._mv("heavy"))
	if _v.has("away") and not _v.has("back") and not p.shield_away():
		_v.back = _f
	if _f == 260:
		var t := int(_v.get("back", 999)) - int(_v.get("away", 0))
		_check("throw", _lost(ai) >= 15 and t > 10 and t < 150 and _v.get("hidden", false) and _v.get("no_bash", false)
				and float(_v.get("bare", 0.0)) > 1.0 and p.block_cost_mult() < 0.75 and p._shield_node.visible,
				"ai_lost=%d back_after=%d hidden=%s bare_cost=%.2f" % [_lost(ai), t, _v.get("hidden", false), float(_v.get("bare", 0.0))])
		_next()


## 나가는 방패는 무적으로 흘려보내고, 돌아올 때 한 번만 맞는지 본다
func _throw_back(p: Player, ai: Duelist) -> void:
	var info := {"move": "charge", "damage": 20, "react": "stagger", "guard": "normal", "dir": "mid", "shot": "shield"}
	if _f == 2:
		_place(p, ai, 6.0)
	if _f == 5:
		p._throw_shuriken(1, 0.0, 25.0, 2.4, info)
	if _f >= 5 and _f < 200 and is_instance_valid(p.shield_fly):
		ai._iframes = 0.0 if p.shield_fly._returning else 0.2
		_v.passed = _v.get("passed", false) or p.shield_fly.global_position.z < ai.global_position.z - 1.0
	if _f == 200:
		var n := int(ai.stats.get("got_hit", 0))
		_check("throw_back", _v.get("passed", false) and _lost(ai) >= 8 and _lost(ai) <= 16 and n == 1 and not p.shield_away(),
				"passed=%s ai_lost=%d hits=%d" % [_v.get("passed", false), _lost(ai), n])
		_hold_ai(ai)
		_place(p, ai, 6.0)
	if _f == 205:
		var from := ai.global_position + Vector3.UP * 1.4
		ai.shield_fly = Projectile.launch(p.get_parent(), from, p.global_position + Vector3.UP * 1.15 - from, 25.0, info, ai, p, 2.4)
	if _f >= 205 and is_instance_valid(ai.shield_fly):
		p._iframes = 0.0 if ai.shield_fly._returning else 0.2
	if _f == 400:
		var n := int(_v.get("me_hit", 0))
		_check("ai_throw_back", _lost(p) >= 8 and _lost(p) <= 16 and n == 1 and int(_v.get("me_dodged", 0)) == 1 and not ai.shield_away(),
				"me_lost=%d hits=%d dodged=%d" % [_lost(p), n, int(_v.get("me_dodged", 0))])
		_next()


func _bulwark(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 5.0)
		_v.at = p.global_position
		_v.ai_at = ai.global_position
	if _f == 5:
		p.try_special()
	if _f == 130:
		var moved: float = p.global_position.distance_to(_v.at)
		var pushed: float = ai.global_position.distance_to(_v.ai_at)
		_check("bulwark", _lost(ai) >= 18 and moved > 5.0 and pushed > 3.0 and not is_instance_valid(p._ult_wall),
				"ai_lost=%d moved=%.1f pushed=%.1f" % [_lost(ai), moved, pushed])
		_next()


func _ai_shield(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 9.0)
	if _f == 5:
		_ai_do(ai, "charge")
	if _f > 5 and ai.shield_away():
		_v.away = true
		ai.active = false
		if ai.rig._holder_l != null and not ai.rig._holder_l.visible:
			_v.hidden = true
	if _f == 200:
		_check("ai_throw", _lost(p) >= 8 and _v.get("away", false) and _v.get("hidden", false) and not ai.shield_away(),
				"me_lost=%d away=%s hidden=%s" % [_lost(p), _v.get("away", false), _v.get("hidden", false)])
		_hold_ai(ai)
		_place(p, ai, 2.4)
		_v.before = _lost(ai)
	if _f == 205:
		_ai_do(ai, "heavy")
	if _f > 205 and not _v.has("hit") and ai.sm.state == "windup" and ai._state_t > ai._windup_len * 0.6:
		_v.hit = true
		p._start_attack("slash1")
	if _f == 270:
		_check("ai_bash", _lost(ai) == int(_v.before), "ai_lost=%d" % (_lost(ai) - int(_v.before)))
		_next()


func _wide(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.0, 1.55)
	if _f == 5:
		p._start_attack("slash1")
	if _f == 60:
		_check("wide", _lost(ai) >= 8, "ai_lost=%d" % _lost(ai))
		_next()


func _hook(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 5.0)
	if _f == 5:
		p._request_attack("heavy")
	if _f == 90:
		_v.still = _lost(ai)
		_check("hook", _lost(ai) >= 9 and _flat(p, ai) < 3.0, "ai_lost=%d gap=%.1f" % [_lost(ai), _flat(p, ai)])
		_hold_ai(ai)
		_place(p, ai, 3.6)
	if _f == 95:
		p._request_attack("heavy")
	if _f > 95 and _f < 125:
		ai.velocity = Vector3(0, 0, -2.5)   # 물러나는 중
	if _f == 170:
		var got: int = _lost(ai) - int(_v.still)
		_check("hook_away", got > int(_v.still), "still=%d away=%d" % [int(_v.still), got])
		_next()


func _reap(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 6.0)
	if _f == 5:
		p.try_special()
	if _f == 110:
		_v.full = _lost(ai)
		_check("reap", _lost(ai) >= 18 and _flat(p, ai) < 6.0, "ai_lost=%d gap=%.1f" % [_lost(ai), _flat(p, ai)])
		_hold_ai(ai)
		_place(p, ai, 6.0)
		ai.hp = FULL / 5
		_v.low = ai.hp
		p.gauge = Weapons.GAUGE_MAX
	if _f == 115:
		p.try_special()
	if _f == 220:
		var got: int = int(_v.low) - int(ai.hp)
		_check("reap_low", got > int(_v.full) + 6, "full=%d low=%d" % [int(_v.full), got])
		_next()


func _gust(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.5)
	if _f == 5:
		p._request_attack("heavy")
	if _f == 70:
		_check("gust", _lost(ai) >= 3 and _flat(p, ai) > 5.0, "ai_lost=%d gap=%.1f" % [_lost(ai), _flat(p, ai)])
		_next()


func _star(p: Player, ai: Duelist, shot: String) -> Projectile:
	var from := ai.global_position + Vector3.UP * 1.4
	var info := {"move": "heavy", "damage": 20, "react": "flinch", "guard": "normal", "dir": "mid"}
	if shot != "":
		info.shot = shot
	return Projectile.launch(p.get_parent(), from, p.global_position + Vector3.UP * 1.3 - from, 20.0, info, ai, null, 0.0)


func _deflect(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 9.0)
	if _f == 5:
		_star(p, ai, "")
		p._request_attack("heavy")
	if _f == 70:
		_check("deflect", _lost(p) == 0 and _lost(ai) >= 15, "me_lost=%d ai_lost=%d" % [_lost(p), _lost(ai)])
		_place(p, ai, 9.0)
		_v.before = _lost(ai)
	if _f == 75:
		ai.shield_fly = _star(p, ai, "shield")
		p._request_attack("heavy")
	if _f == 170:
		_check("deflect_shield", _lost(p) == 0 and _lost(ai) == int(_v.before) and not ai.shield_away(),
				"me_lost=%d ai_lost=%d away=%s" % [_lost(p), _lost(ai) - int(_v.before), ai.shield_away()])
		_next()


func _air(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 14.0)
		p.global_position.y = 9.0
		Input.action_press("jump")
	if _f > 2 and _f <= 60:
		_v.fall = minf(float(_v.get("fall", 0.0)), p.velocity.y)
	if _f == 60:
		_v.y = p.global_position.y
		p._request_attack("heavy")
	if _f > 60 and _f <= 100:
		_v.up = maxf(float(_v.get("up", -9.0)), p.velocity.y)
	if _f == 125:
		_v.high = not p.is_on_floor()
		p._request_attack("heavy")
		_v.up2 = -9.0
	if _f > 125 and _f < 155:
		_v.up2 = maxf(float(_v.up2), p.velocity.y)
	if _f == 155:
		_check("air", float(_v.fall) > -4.0 and float(_v.up) > 5.0 and _v.high and float(_v.up2) < 1.0,
				"fall=%.1f hop=%.1f again=%.1f still_air=%s" % [float(_v.fall), float(_v.up), float(_v.up2), _v.high])
		_next()


func _tempest(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 7.0)
	if _f == 5:
		p.try_special()
	if _f == 220:
		_check("tempest", _lost(ai) >= 12, "ai_lost=%d hits=%d" % [_lost(ai), int(ai.stats.get("got_hit", 0))])
		_next()


func _ai_ult(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 5.0)
	if _f == 5:
		_ai_do(ai, "special")
	if _f > 20 and (ai._attack != "special" or ai.sm.state == "recover"):
		ai.active = false   # 필살기 한 번만
	if _f == 240:
		_check("ai_" + str(Weapons.move(ai.weapon, "special").effect), _lost(p) >= 15 and not is_instance_valid(ai._ult_wall) and ai.sm.state != "strike",
				"me_lost=%d state=%s" % [_lost(p), ai.sm.state])
		_next()
