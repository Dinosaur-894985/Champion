extends SceneTree
## 새 특수 스킬 6개 점검 (분신, 시간 감속, 반사 방벽, 되감기, 표식, 질주 모드).
##  1) 분신: 내가 분신을 남기면 AI 가 분신을 베고 휘청인다. 나는 안 맞는다
##  2) AI 분신: 내가 AI 분신을 베면 내가 휘청이고 분신이 깨진다
##  3) 시간 감속: AI 의 이동·공격이 3초 동안 느려졌다 돌아온다. AI 가 쏜 것도 느리게 난다
##  4) 반사 방벽: 날아온 화살이 AI 에게 되돌아가 맞는다. 칼은 한 번 막고 방벽이 깨진다
##  5) 되감기: 3초 전 자리로 1.8초 만에 감겨 돌아가고 (무기는 손에서 떨어져 가까이 떠 있다 끌려온다) 잃은 체력의 절반을 되찾는다
##  6) 표식: 붙인 상대가 벽 너머로 보이고(xray), 다음 한 방이 35% 세다. 한 번 쓰면 사라진다
##  7) 질주 모드: 켜면 30% 빠르다. 스스로 끄면 1초 느려짐, 켠 채 맞으면 1.5배 피해 + 크게 느려짐 + 5초 쿨타임
##  8~11) AI 가 새 스킬을 스스로 쓴다 (표식·질주, 시간 감속·되감기, 분신, 반사)
##  12) 갈고리 그네: 머리 위 높은 곳에 걸면 줄 길이를 지키며 앞으로 휙 날아가고, 한 번 더 누르면 빠르기 그대로 놓는다
##  13) 기둥 돌기: 달리다 옆 기둥에 걸면 끌려가지 않고 빠르기를 지킨 채 기둥을 휘어 돌고, 돌고 난 쪽으로 날아간다
##  14) 땅에 걸기: 서서 앞 땅에 걸면 미끄러지듯 끌려가 튕겨 나가고, 달리며 옆 땅에 걸면 그 점을 축으로 휘어 돈다. 박고 점프하면 슈퍼 점프
##  15) 가는 기둥: 조준이 살짝 빗나가도 가는 기둥(조형물)에 걸린다
##  16) 낙하 피해 없음: 날려져 높은 곳에서 떨어져도 체력이 그대로
##  17) 웹스윙: 공중에서 들보 밑에 걸면 진자처럼 아래로 휘어 빨라지며 걸린 곳을 지나 앞으로 솟고, 줄은 천천히만 짧아진다.
##      점프 키를 누르고 있으면 빨리 감아 올라간다
## 실행: godot --headless --fixed-fps 60 -s res://tests/new_skills_test.gd

const GAME := preload("res://scenes/main.tscn")
const PARTS := 17

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(11)
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	if OS.get_environment("NS_FROM") != "":
		_part = int(OS.get_environment("NS_FROM")) - 1
	_next()


## [내 스킬, AI 스킬, AI 무기]
func _setup_for(part: int) -> Array:
	match part:
		1: return [["decoy", "wall"], ["wall"], "sword"]
		2: return [["wall"], ["decoy"], "sword"]
		3: return [["time_slow"], ["wall"], "bow"]
		4: return [["reflect"], ["wall"], "bow"]
		5: return [["rewind"], ["wall"], "sword"]
		6: return [["mark"], ["wall"], "sword"]
		7: return [["sprint"], ["wall"], "sword"]
		8: return [["wall"], ["mark", "sprint"], "sword"]
		9: return [["wall"], ["time_slow", "rewind"], "sword"]
		10: return [["wall"], ["decoy"], "sword"]
		11: return [["wall"], ["reflect"], "sword"]
		12: return [["grapple"], ["wall"], "sword"]
		13: return [["grapple"], ["wall"], "sword"]
		14, 15, 17: return [["grapple"], ["wall"], "sword"]
	return [[], [], "sword"]


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	for a in ["attack", "block", "move_left"]:
		Input.action_release(a)
	if _part > PARTS:
		print("NEWSKILLS => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	var s := _setup_for(_part)
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = "sword"
	Game.test_player_build.skills = s[0]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.skills = s[1]
	Game.current_opponent.weapon = s[2]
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
	ai.hp = 100000
	ai.max_hp = 100000
	ai.parry_chance = 0.0
	ai.block_chance = 0.0
	ai.dodge_chance = 0.0
	ai.counter_chance = 0.0
	ai.sm.go("idle")


func _hit_info(dmg: int) -> Dictionary:
	return {"move": "slash1", "damage": dmg, "react": "flinch", "guard": "normal", "dir": "side"}


func _process(_delta: float) -> bool:
	if _part > PARTS or _game == null:
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if is_instance_valid(ai):
		ai._taken_scale = 1.0   # 기술 점검은 난이도 보정(받는 피해·휘청 시간) 없이 기본 수치로 잰다
		ai._stun_scale = 1.0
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
		1: _decoy(p, ai)
		2: _ai_decoy(p, ai)
		3: _time_slow(p, ai)
		4: _reflect(p, ai)
		5: _rewind(p, ai)
		6: _mark(p, ai)
		7: _sprint(p, ai)
		8, 9, 10, 11: _ai_uses(p, ai)
		12: _swing(p, ai)
		13: _orbit(p, ai)
		14: _ground_grapple(p, ai)
		15: _thin_post(p, ai)
		16: _no_fall_damage(p, ai)
		17: _web_swing(p, ai)
	return false


# 1) 분신: AI 가 분신을 벤다
func _decoy(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 2.4)
		ai.hp = 100000
		ai.max_hp = 100000
		ai.aggression = 1.0
	if _f == 4:
		_v.hp0 = p.hp
		_v.used = p.use_skill("decoy")
		_v.cloak = p.skills.cloaked()
		_v.decoy = is_instance_valid(p.decoy)
		# AI 가 분신을 꿰뚫어 볼 확률(난수)은 빼고, 속았을 때를 본다
		ai._decoy_seen = p.decoy
		ai._decoy_wise = false
	if _f > 4 and _f < 200 and ai._fooled():
		_v.fooled = true
	if _f == 200:
		var trapped := int(ai.stats.get("decoy_trapped", 0))
		_check("decoy", _v.used and _v.cloak and _v.decoy and _v.get("fooled", false) and trapped >= 1 and not is_instance_valid(p.decoy),
				"used=%s cloak=%s decoy=%s fooled=%s ai_trapped=%d me_hit=%d" % [_v.used, _v.cloak, _v.decoy, _v.get("fooled", false), trapped, int(_v.get("me_hit", 0))])
		_next()


# 2) AI 분신을 베면 내가 휘청인다
func _ai_decoy(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 2.2)
	if _f == 4:
		ai.active = true
		ai._use_decoy()
		ai.active = false
		_v.ai_cloak = ai.skills.cloaked()
		_v.decoy = is_instance_valid(ai.decoy)
		ai.global_position += Vector3(3.0, 0, 0)   # 옆으로 빠졌다
	if _f == 6:
		p._request_attack("light")
	if _f > 6 and p.sm.state == "stagger":
		_v.stag = true
	if _f == 60:
		_check("ai_decoy", _v.ai_cloak and _v.decoy and _v.get("stag", false) and not is_instance_valid(ai.decoy) and _v.get("rig_hidden", true),
				"ai_cloak=%s decoy=%s me_staggered=%s decoy_gone=%s" % [_v.ai_cloak, _v.decoy, _v.get("stag", false), not is_instance_valid(ai.decoy)])
		_next()


# 3) 시간 감속
func _time_slow(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 6.0)
	if _f == 4:
		_v.used = p.use_skill("time_slow")
		_v.sp = ai.skills.speed_mult()
		_v.atk = ai.skills.attack_mult()
		# AI 가 쏜 화살도 느리게 난다
		var pr := Projectile.launch(_game, ai.global_position + Vector3(2, 1.2, 0), Vector3.RIGHT, 30.0, _hit_info(5), ai)
		_v.pr = pr
		_v.pr0 = pr.global_position
	if _f == 14:
		_v.flown = (_v.pr as Projectile).global_position.distance_to(_v.pr0) if is_instance_valid(_v.pr) else -1.0
	if _f == 200:
		# 감속 구역(7m) 안에 서 있으면 3초가 지나도 구역이 남아 있는 동안 계속 느리다
		_v.in_field = ai.skills.slowed()
	if _f == 270:
		var after := ai.skills.speed_mult()
		# 10 프레임(1/6초) 동안 30m/s 면 5m, 42% 느리면 약 2.9m
		_check("time_slow", _v.used and _v.sp < 0.62 and _v.atk > 1.6 and absf(after - 1.0) < 0.01 and _v.flown > 1.5 and _v.flown < 3.8 and _v.in_field,
				"used=%s speed=%.2f attack_time=%.2f in_field=%s after=%.2f arrow_10f=%.2fm" % [_v.used, _v.sp, _v.atk, _v.in_field, after, _v.flown])
		_next()


# 4) 반사 방벽
func _reflect(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 10.0)
	if _f == 4:
		_v.used = p.use_skill("reflect")
		var from := ai.global_position + Vector3.UP * 1.3
		var info := _hit_info(18)
		info.move = "heavy"
		Projectile.launch(_game, from, (p.global_position + Vector3.UP * 1.15 - from), 32.0, info, ai, p)
	if _f == 70:
		_v.ai_hit = int(ai.stats.get("got_hit", 0))
		_v.lost = int(ai.max_hp) - int(ai.hp)
		# 칼: 한 번 막고 깨진다
		p.skills.use("reflect") if p.skills.can_use("reflect") else null
		p.skills._cd["reflect"] = 0.0
		p.stamina = p.max_stamina
		p.use_skill("reflect")
		_v.melee1 = p.receive_attack(_hit_info(20), ai)
		_v.melee2 = p.receive_attack(_hit_info(20), ai)
		_check("reflect", _v.used and int(_v.get("me_reflected", 0)) >= 1 and _v.ai_hit >= 1 and _v.lost >= 10 \
				and _v.melee1 == "blocked" and _v.melee2 != "blocked",
				"used=%s reflected=%d ai_got_hit=%d ai_lost=%d melee=%s,%s" % [_v.used, int(_v.get("me_reflected", 0)), _v.ai_hit, _v.lost, _v.melee1, _v.melee2])
		_next()


# 5) 되감기
func _rewind(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 8.0)
		p.max_hp = 100
		p.hp = 100
		p.skills.clear_history()
	if _f == 150:
		_v.pos0 = p.global_position
		p.receive_attack(_hit_info(40), ai)
		_v.hp_hit = p.hp
	if _f == 160:
		p.global_position += Vector3(5, 0, 0)
		p.sm.go("free")
	if _f == 175:
		_v.used = p.use_skill("rewind")
		_v.moving = p.rewind_run != null
	if _f == 178:
		_v.mid = p.global_position.distance_to(_v.pos0)   # 감기 시작: 아직 출발한 자리 근처
	if _f == 195:
		# 감는 중에는 맞지 않는다
		var hp0 := p.hp
		p.receive_attack(_hit_info(30), ai)
		_v.immune = p.hp == hp0
		# 무기가 손에서 떨어져 끌려오는 중: 손의 진짜 무기는 숨고 복사본이 떠 있다
		var w: Array = p._fp_weapon_nodes()
		_v.dropped = not w.is_empty() and not (w[0] as Node3D).visible and is_instance_valid(p._rw_weapon)
	if _f == 260:
		_v.still = p.rewind_run != null   # 1.8초 동안 감는다: 아직 감는 중
	if _f == 305:
		_v.back = p.global_position.distance_to(_v.pos0)
		var w: Array = p._fp_weapon_nodes()
		var back_in_hand: bool = not w.is_empty() and (w[0] as Node3D).visible and p._rw_weapon == null
		_check("rewind", _v.used and _v.moving and _v.mid > 0.3 and _v.immune and _v.still and p.rewind_run == null \
				and _v.back < 0.8 and p.hp >= _v.hp_hit + 15 and p.hp <= 100 and _v.dropped and back_in_hand,
				"used=%s travel=%s mid=%.2f immune=%s still=%s dist_to_3s_ago=%.2f hp %d -> %d dropped=%s back=%s" % [
					_v.used, _v.moving, _v.mid, _v.immune, _v.still, _v.back, _v.hp_hit, p.hp, _v.dropped, back_in_hand])
		_next()


# 6) 표식
func _mark(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 12.0)
	if _f == 4:
		_v.used = p.use_skill("mark")
		_v.marked = ai.skills.is_marked()
	if _f == 6:
		_v.xray = ai.rig.xray and ai._mark_fx.visible
		var hp0 := ai.hp
		ai.take_hit(_hit_info(20), Vector3.FORWARD, p)
		_v.d1 = hp0 - ai.hp
		hp0 = ai.hp
		ai.sm.go("idle")
		ai.take_hit(_hit_info(20), Vector3.FORWARD, p)
		_v.d2 = hp0 - ai.hp
	if _f == 10:
		_check("mark", _v.used and _v.marked and _v.xray and _v.d1 == 27 and _v.d2 == 20 and not ai.skills.is_marked(),
				"used=%s marked=%s xray=%s dmg %d then %d" % [_v.used, _v.marked, _v.xray, _v.d1, _v.d2])
		_next()


# 7) 질주 모드
func _sprint(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 8.0)
		p.max_hp = 200
		p.hp = 200
	if _f == 4:
		_v.on = p.use_skill("sprint") and p.skills.sprint_on
		_v.sp = p.skills.speed_mult()
		_v.atk = p.skills.attack_mult()
		_v.guard = p.skills.guard_mult()
	if _f == 6:
		p.use_skill("sprint")   # 스스로 끄기
		_v.off_slow = p.skills.slow_amt
		_v.off_cd = p.skills.cooldown_left("sprint")
	if _f == 140:
		_v.slow_gone = not p.skills.slowed()
		p.skills._cd["sprint"] = 0.0
		_v.on2 = p.use_skill("sprint")
		var hp0 := p.hp
		p.receive_attack(_hit_info(20), ai)
		_v.dmg = hp0 - p.hp
		_v.forced_off = not p.skills.sprint_on
		_v.hit_slow = p.skills.slow_amt
		_v.hit_cd = p.skills.cooldown_left("sprint")
	if _f == 142:
		_check("sprint", _v.on and absf(_v.sp - 1.4) < 0.01 and _v.guard < 0.8 and _v.atk < 0.8 and absf(_v.off_slow - 0.3) < 0.01 and _v.off_cd > 1.5 \
				and _v.slow_gone and _v.on2 and _v.dmg == 30 and _v.forced_off and absf(_v.hit_slow - 0.5) < 0.01 and _v.hit_cd > 4.5,
				"on=%s speed=%.2f atk=%.2f | off: slow=%.2f cd=%.1f | hit: dmg=%d off=%s slow=%.2f cd=%.1f" % [
					_v.on, _v.sp, _v.atk, _v.off_slow, _v.off_cd, _v.dmg, _v.forced_off, _v.hit_slow, _v.hit_cd])
		_next()


# 12) 갈고리 그네
func _swing(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		ai.global_position = Vector3(12, 0.1, 12)
		# 경기장 물건에 부딪히지 않게 하늘 높이 시험용 바닥을 깐다
		var floor := CSGBox3D.new()
		floor.size = Vector3(30.0, 1.0, 60.0)
		floor.use_collision = true
		floor.collision_layer = 1
		_game.add_child(floor)
		floor.global_position = Vector3(0, 59.5, -10.0)
		p.global_position = Vector3(0, 60.1, 10.0)
		var beam := CSGBox3D.new()
		beam.size = Vector3(8.0, 0.6, 2.0)
		beam.use_collision = true
		beam.collision_layer = 1
		_game.add_child(beam)
		beam.global_position = p.global_position + Vector3(0, 9.0, -7.0)
		_v.start = p.global_position
	if _f == 6:
		p.head.rotation.x = atan2(7.4, 7.0)
	if _f == 8:
		_v.used = p.use_skill("grapple")
		_v.swing = p._swing
		_v.len = p._swing_len
		_v.over = 0.0
	if _f > 8 and _f < 60 and p._swing:
		var d := (p.global_position + Vector3.UP - p._grap_point).length()
		_v.over = maxf(_v.over, d - p._swing_len)
		_v.top = maxf(float(_v.get("top", 0.0)), Vector2(p.velocity.x, p.velocity.z).length())
		if OS.get_environment("SWING_TRACE") != "":
			print("f=%d z=%.1f y=%.1f v=%s len=%.1f" % [_f, p.global_position.z, p.global_position.y, p.velocity, p._swing_len])
	if _f == 50:
		_v.fwd = _v.start.z - p.global_position.z
		_v.up = p.global_position.y - _v.start.y
		_v.still = p._swing
		p.use_skill("grapple")   # 한 번 더: 놓기
		_v.freed = p.sm.state == "free"
		_v.speed = Vector2(p.velocity.x, p.velocity.z).length()
	if _f == 52:
		_check("swing", _v.used and _v.swing and _v.still and _v.over < 0.6 and _v.fwd > 4.0 and _v.up > 0.5 and _v.freed and _v.speed > 5.0,
				"used=%s swing=%s len=%.1f over=%.2f fwd=%.1f up=%.1f released=%s speed=%.1f" % [
					_v.used, _v.swing, _v.len, _v.over, _v.fwd, _v.up, _v.freed, _v.speed])
		_next()


# 13) 기둥 돌기
func _orbit(p: Player, ai: Duelist) -> void:
	var c := Vector3(3.5, 62.0, 6.0)
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		ai.global_position = Vector3(12, 0.1, 12)
		var floor := CSGBox3D.new()
		floor.size = Vector3(40.0, 1.0, 60.0)
		floor.use_collision = true
		floor.collision_layer = 1
		_game.add_child(floor)
		floor.global_position = Vector3(0, 59.5, -10.0)
		var pillar := CSGBox3D.new()
		pillar.size = Vector3(2.4, 8.0, 2.4)
		pillar.use_collision = true
		pillar.collision_layer = 1
		_game.add_child(pillar)
		pillar.global_position = c
		p.global_position = Vector3(0, 60.1, 10.0)
	if _f == 8:
		# 앞(-z)으로 달리면서 오른쪽 앞 기둥 옆면을 본다
		p.rotation.y = atan2(-c.x, -(c.z - 10.0))
		p.head.rotation.x = 0.0
		p.velocity = Vector3(0, 0, -9.0)
		_v.used = p.use_skill("grapple")
		_v.orbit = p._orbit
		_v.near = 99.0
		_v.min_spd = 99.0
		_v.v0 = Vector3(0, 0, -1)
	if _f > 8 and p.sm.state == "grapple" and p._orbit:
		var d := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
		_v.near = minf(_v.near, d)
		_v.turn = p._orbit_turn
		if _f > 12:
			_v.min_spd = minf(_v.min_spd, Vector2(p.velocity.x, p.velocity.z).length())
		if OS.get_environment("SWING_TRACE") != "":
			print("f=%d pos=%s v=%s r=%.2f turn=%.0f" % [_f, p.global_position, p.velocity, d, rad_to_deg(p._orbit_turn)])
	if _f > 8 and not _v.has("freed_f") and p.sm.state != "grapple":
		_v.freed_f = _f
		var fv := Vector3(p.velocity.x, 0, p.velocity.z)
		_v.out_spd = fv.length()
		_v.out_ang = rad_to_deg(fv.angle_to(_v.v0))
		_v.flying = p._flying
	if _f == 150:
		var ok: bool = _v.used and _v.orbit and _v.near > 1.6 and float(_v.get("turn", 0.0)) > deg_to_rad(120.0) \
				and _v.min_spd > 7.0 and _v.has("freed_f") and float(_v.get("out_spd", 0.0)) > 8.0 and float(_v.get("out_ang", 0.0)) > 90.0
		_check("orbit", ok, "used=%s orbit=%s near=%.2f turn=%.0f min_spd=%.1f out_spd=%.1f out_ang=%.0f flying=%s" % [
				_v.used, _v.orbit, _v.near, rad_to_deg(float(_v.get("turn", 0.0))), _v.min_spd,
				float(_v.get("out_spd", 0.0)), float(_v.get("out_ang", 0.0)), _v.get("flying", false)])
		_next()


## 하늘 높이 시험용 바닥 (경기장 물건에 부딪히지 않게)
func _sky_floor(size: Vector3) -> void:
	var floor := CSGBox3D.new()
	floor.size = size
	floor.use_collision = true
	floor.collision_layer = 1
	_game.add_child(floor)
	floor.global_position = Vector3(0, 59.5, -10.0)


# 14) 땅에 걸기
func _ground_grapple(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		ai.global_position = Vector3(12, 0.1, 12)
		_sky_floor(Vector3(40.0, 1.0, 60.0))
		p.global_position = Vector3(0, 60.1, 10.0)
	# 가) 서서 앞쪽 땅(약 9m)을 보고 건다
	if _f == 8:
		p.head.rotation.x = -atan2(1.6, 9.0)
		_v.z0 = p.global_position.z
		_v.used = p.use_skill("grapple")
		_v.ground = p._ground and not p._orbit and not p._swing
	if _f > 8 and _f < 100 and not _v.has("freed") and p.sm.state != "grapple":
		_v.freed = _f
		_v.out = Vector2(p.velocity.x, p.velocity.z).length()
	if _f == 100:
		_v.moved = _v.z0 - p.global_position.z
		_check("ground_pull", _v.used and _v.ground and _v.moved > 6.0 and _v.has("freed") and float(_v.get("out", 0.0)) > 6.0,
				"used=%s ground=%s moved=%.1f out_spd=%.1f" % [_v.used, _v.ground, _v.moved, float(_v.get("out", 0.0))])
		# 나) 달리면서 오른쪽 앞 땅에 건다 → 그 점을 축으로 돈다
		p.global_position = Vector3(0, 60.1, 14.0)
		p.skills._cd["grapple"] = 0.0
		p.stamina = p.max_stamina
		p.rotation.y = atan2(-4.0, 7.0)   # 오른쪽 앞(+x, -z)을 본다
		p.head.rotation.x = -atan2(1.6, 8.0)
		p.velocity = Vector3(0, 0, -9.0)
	if _f == 101:
		p.velocity = Vector3(0, 0, -9.0)
		_v.used2 = p.use_skill("grapple")
		_v.orbit = p._orbit and p._ground
		_v.r0 = p._orbit_r
		_v.rmin = 99.0
	if _f > 101 and p.sm.state == "grapple" and p._orbit:
		_v.rmin = minf(_v.rmin, p._orbit_r)
		_v.turn = p._orbit_turn
	if _f == 220:
		_check("ground_orbit", _v.used2 and _v.orbit and float(_v.get("turn", 0.0)) > deg_to_rad(120.0) and _v.rmin < _v.r0 - 1.0,
				"used=%s orbit=%s r %.1f -> %.1f turn=%.0f" % [_v.used2, _v.orbit, _v.r0, _v.rmin, rad_to_deg(float(_v.get("turn", 0.0)))])
		# 다) 땅에 박고 점프: 줄이 풀리지 않고 끌려가다가, 점프를 누르면 높이 튀어 오른다 (슈퍼 점프)
		p.sm.go("free")
		p.global_position = Vector3(0, 60.1, 10.0)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0.0
		p.skills._cd["grapple"] = 0.0
		p.stamina = p.max_stamina
		p.head.rotation.x = -atan2(1.6, 9.0)
	if _f == 226:
		_v.used3 = p.use_skill("grapple") and p._ground
		_v.top = p.global_position.y
	if _f == 234:
		_v.held = p.sm.state == "grapple"
		Input.action_press("jump")
	if _f == 236:
		Input.action_release("jump")
		_v.jumped = p.sm.state != "grapple" and p.velocity.y > 8.0
	if _f > 226 and _f < 330:
		_v.top = maxf(_v.top, p.global_position.y)
	if _f == 330:
		_check("ground_super_jump", _v.used3 and _v.held and _v.jumped and _v.top > 60.1 + 4.0,
				"used=%s held=%s jumped=%s rise=%.1f" % [_v.used3, _v.held, _v.jumped, _v.top - 60.1])
		_next()


# 15) 가는 기둥: 조준선이 기둥 옆 0.3m 를 지나가도 걸린다
func _thin_post(p: Player, ai: Duelist) -> void:
	var c := Vector3(0.0, 61.5, -2.0)
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		ai.global_position = Vector3(12, 0.1, 12)
		_sky_floor(Vector3(40.0, 1.0, 60.0))
		var post := CSGCylinder3D.new()
		post.radius = 0.15
		post.height = 3.0
		post.use_collision = true
		post.collision_layer = 1
		_game.add_child(post)
		post.global_position = c
		p.global_position = Vector3(0, 60.1, 10.0)
	if _f == 8:
		# 기둥 가운데에서 0.45m 옆(가장자리에서 0.3m)을 겨눈다
		var eye := p.camera.global_position
		var want := c + Vector3(0.45, 0.0, 0.0) - eye
		p.rotation.y = atan2(-want.x, -want.z)
		p.head.rotation.x = atan2(want.y, Vector2(want.x, want.z).length())
	if _f == 10:
		_v.used = p.use_skill("grapple")
		_v.pt = p._grap_point
		_v.state = p.sm.state
	if _f == 60:
		var off := Vector2(_v.pt.x - c.x, _v.pt.z - c.z).length()
		var near := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
		_check("thin_post", _v.used and off < 0.4 and near < 3.0,
				"used=%s hook_off_axis=%.2f body_to_post=%.1f" % [_v.used, off, near])
		_next()


# 17) 웹스윙 (진자)
func _web_swing(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		ai.global_position = Vector3(12, 0.1, 12)
		_sky_floor(Vector3(40.0, 1.0, 60.0))
		var beam := CSGBox3D.new()
		beam.size = Vector3(8.0, 0.6, 2.0)
		beam.use_collision = true
		beam.collision_layer = 1
		_game.add_child(beam)
		beam.global_position = Vector3(0, 75.0, 0.0)
		p.global_position = Vector3(0, 66.0, 8.0)
		p.velocity = Vector3.ZERO
	if _f == 4:
		p.global_position = Vector3(0, 66.0, 8.0)
		p.velocity = Vector3.ZERO
		p.head.rotation.x = atan2(74.7 - 67.6, 8.0)
		_v.used = p.use_skill("grapple")
		_v.swing = p._swing
		_v.len0 = p._swing_len
		_v.over = 0.0
		_v.top = 0.0
		_v.minz = 99.0
		_v.low = 99.0
	if _f > 4 and p._swing and _f <= 94:
		var d := (p.global_position + Vector3.UP - p._grap_point).length()
		_v.over = maxf(_v.over, d - p._swing_len)
		_v.top = maxf(_v.top, Vector2(p.velocity.x, p.velocity.z).length())
		_v.low = minf(_v.low, p.global_position.y)
		_v.len1 = p._swing_len
	if _f > 4 and _f <= 94:
		_v.minz = minf(_v.minz, p.global_position.z)
	if OS.get_environment("SWING_TRACE") != "" and _f > 4 and _f < 160:
		print("w f=%d z=%.2f y=%.2f v=%s len=%.2f swing=%s st=%s" % [_f, p.global_position.z, p.global_position.y, p.velocity, p._swing_len, p._swing, p.sm.state])
	# 다시 걸고 점프 키를 누르고 있으면 빨리 감긴다
	if _f == 120:
		p.global_position = Vector3(0, 66.0, 8.0)
		p.velocity = Vector3.ZERO
		p.rotation.y = 0.0
		p.head.rotation.x = atan2(74.7 - 67.6, 8.0)
		p.skills._cd["grapple"] = 0.0
		p.stamina = p.max_stamina
		if p.sm.state != "free":
			p.sm.go("free")
	if _f == 122:
		p.use_skill("grapple")
		_v.swing2 = p._swing
		_v.len2 = p._swing_len
		Input.action_press("jump")
	if _f == 152:
		_v.len3 = p._swing_len
		Input.action_release("jump")
		var slow: bool = _v.len0 - _v.len1 < 3.5      # 1.5초에 3.5m 덜 짧아진다 (예전엔 약 10m)
		var fast: bool = _v.len2 - _v.len3 > 2.5      # 점프 키 0.5초에 2.5m 넘게
		_check("web_swing", _v.used and _v.swing and _v.over < 0.6 and _v.top > 9.0 and _v.minz < -1.5 and slow and _v.swing2 and fast,
				"swing=%s len %.1f -> %.1f (1.5s) over=%.2f top=%.1f past_anchor_z=%.1f low_y=%.1f | hold jump: %.1f -> %.1f" % [
					_v.swing, _v.len0, _v.len1, _v.over, _v.top, _v.minz, _v.low, _v.len2, _v.len3])
		_next()


# 16) 낙하 피해 없음
func _no_fall_damage(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_hold_ai(ai)
		_place(p, ai, 20.0)
		ai.global_position = Vector3(12, 0.1, 12)
		_sky_floor(Vector3(40.0, 1.0, 60.0))
		p.max_hp = 100
		p.hp = 100
		ai.hp = 100
		ai.max_hp = 100
		p.global_position = Vector3(0, 72.0, 6.0)
		ai.global_position = Vector3(6, 72.0, 6.0)
	if _f == 3:
		p.apply_knockback(Vector3(0, 2.0, 3.0))
		ai.vkit.knock()
	if _f == 120:
		_check("no_fall_dmg", p.hp == 100 and ai.hp == 100 and p.is_on_floor(),
				"me hp=%d ai hp=%d landed=%s" % [p.hp, ai.hp, p.is_on_floor()])
		_next()


# 8~10) AI 가 스스로 새 스킬을 쓴다
func _ai_uses(p: Player, ai: Duelist) -> void:
	if _f == 2:
		_place(p, ai, 9.0)
		ai.hp = 100000
		ai.max_hp = 100000
	if _part == 9 and _f > 2 and _f % 90 == 0 and _f < 700:
		# 가끔 크게 맞아서 되감기를 쓸 이유를 만든다
		ai.max_hp = 100
		ai.hp = mini(ai.hp, 100)
		if ai.hp < 40:
			ai.hp = 100
		ai.take_hit(_hit_info(22), Vector3.FORWARD, p)
	if _part >= 10 and _f > 2 and _f % 30 == 15:
		# 쿨타임·기력을 채워 줘서 기회를 여러 번 준다 (AI 판단은 확률이라)
		for k in ai.skills._cd:
			ai.skills._cd[k] = 0.0
		ai.stamina = ai.max_stamina
	if _part >= 10 and _f > 2 and _f % 30 == 0 and _f < 1180:
		# 분신: 가까이서 휘두르기, 반사: 화살
		if _part == 11 and _f % 60 == 0:
			# 멀리서 쏜다 (가까우면 반응하기 전에 맞는다)
			var away := p.global_position - ai.global_position
			away.y = 0
			if away.length() < 7.0:
				p.global_position = ai.global_position + away.normalized() * 9.0
			var from := p.global_position + Vector3.UP * 1.3
			var info := _hit_info(10)
			info.move = "heavy"
			Projectile.launch(_game, from, ai.global_position + Vector3.UP * 1.15 - from, 30.0, info, p, ai)
		elif _part == 10 and p.global_position.distance_to(ai.global_position) < 3.4:
			p._request_attack("light")
	if _part == 10 and _f > 2 and _f % 240 == 120:
		# 가끔 거리를 벌린다: AI 는 다가오다가도 분신을 쓴다 (막다가 쓰는 것만 기다리면 확률이 낮다)
		var back := p.global_position - ai.global_position
		back.y = 0
		p.global_position = ai.global_position + back.normalized() * 6.5
	if _part == 10 and _f > 2:
		# 나는 AI 쪽으로 다가가 붙어 있는다
		var to := ai.global_position - p.global_position
		to.y = 0
		if to.length() > 2.2:
			p.global_position += to.normalized() * 0.05
		p.rotation.y = atan2(-to.x, -to.z)
	if _f == (1200 if _part >= 10 else 720):
		var st := ai.stats
		var want: Array = ai.build.skills
		var used := []
		for s in want:
			used.append("%s=%d" % [s, int(st.get("skill_" + s, 0))])
		var ok := true
		for s in want:
			ok = ok and int(st.get("skill_" + s, 0)) >= 1
		_check("ai_" + "_".join(want), ok, " ".join(used))
		if not ok or OS.get_environment("NS_DEBUG") != "":
			print("   ai stats: ", st)
		_next()
