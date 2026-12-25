extends SceneTree
## 보스전 난이도 재기: 바닥 표시를 보고 피하고 약점을 때리는 봇이 한 판을 끝까지 한다 (CI 에는 없음)
## 실행: godot --headless --fixed-fps 60 -s res://tests/boss_sim.gd -- boss=colossus|imugi diff=normal seed=1 weapon=sword skill=0.75
## people=2~4: 함께 하는 보스전 흉내. 나머지 사람은 거상 둘레를 도는 허수아비이고, 봇이 준 만큼 똑같이 때린다 (사람 수 난이도 Colossus.PARTY)
##   down=1 이면 쓰러져도 8초 뒤 반쯤 찬 체력으로 일어나고, 몇 번 쓰러졌는지 센다 (people 이 2 이상이면 늘)
## skill = 피할 공격을 제때 피하는 비율. 결과 한 줄: 이겼나, 걸린 시간, 단계, 남은 체력, 봉인·휘청임 횟수, 맞은 공격

const GAME := preload("res://scenes/main.tscn")

var _o := {"diff": "normal", "seed": "1", "weapon": "sword", "skill": "0.75", "limit": "600", "people": "1", "down": "0", "boss": "colossus"}
var _game: Game
var p: Player
var b: Boss
var _rng := RandomNumberGenerator.new()
var _plan := ""                  # 이번 공격에 할 일
var _seen := ""
var _swing := 0.0
var _release := 0.0
var _jump_t := 0.0
var _side := 1.0
var _hits := {}
var _spot := Vector3.INF        # 이무기: 지금 가려는 자리
var _marks := {1: 0.0, 2: 0.0, 3: 0.0}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		_o[kv[0]] = kv[1]
	seed(int(_o.seed))
	_rng.seed = int(_o.seed)
	Game.record_results = false
	Game.difficulty = _o.diff
	BossFight.seen_intro = {"colossus": true, "imugi": true}
	BossBook.choose(_o.boss)
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = _o.weapon
	Game.next_mode = "boss"
	_game = GAME.instantiate()
	root.add_child(_game)


class Friend extends BossGhost:
	var net_puppet := true


var _others := []
var _downs := 0
var _dead_t := 0.0


func _add_people(n: int) -> void:
	if n <= 1 and _o.down != "1":
		return
	for c in p.died.get_connections():
		if (c.callable as Callable).get_object() == _game.boss_fight:
			p.died.disconnect(c.callable)
	p.died.connect(func(): _downs += 1)
	b.set_party(n)
	for i in n - 1:
		var f := Friend.new()
		_game.add_child(f)
		_others.append(f)
	_game.arena.set_fighters([p] + _others)
	b.dealt.connect(func(amount: int):
		var s := b.best_seal(p.camera.global_position, -p.camera.global_basis.z)
		for i in n - 1:
			if not b.dead:
				b.net_hit(s.id if s else "", amount, false))


func _hold(a: String, on: bool) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


func _physics_process(delta: float) -> bool:
	if _game.boss_fight == null or not _game.boss_fight.running:
		if _game.boss_fight and _game.boss_fight.over:
			_report()
			return true
		return false
	if p == null:
		p = _game.player
		b = _game.boss_fight.boss
		b._rng.seed = int(_o.seed)
		_add_people(int(_o.people))
		p.hp_changed.connect(func(v: int, _m: int):
			var k: String = b.attack if b.attack != "" else b.state
			if v < int(_marks.get("hp", p.max_hp)):
				_hits[k] = int(_hits.get(k, 0)) + int(_marks.get("hp", p.max_hp)) - v
			_marks["hp"] = v)
	_marks[b.phase] += delta
	for i in _others.size():
		var a := _game.boss_fight.time * 0.5 + TAU * (i + 1) / (_others.size() + 1)
		_others[i].global_position = b.global_position + Vector3(sin(a), 0, cos(a)) * 5.0
	if p.dead:
		_dead_t += delta
		if _dead_t > 8.0:
			_dead_t = 0.0
			p.revive(p.global_position, p.rotation.y)
			p.hp = p.max_hp / 2
			_marks["hp"] = p.hp
			p.controls_enabled = true
		return false
	if _game.boss_fight.time > float(_o.limit):
		_report()
		return true
	_think(delta)
	return false


func _think(delta: float) -> void:
	_swing -= delta
	_release -= delta
	if _release <= 0.0 and _release + delta > 0.0:
		p.attack_released()
	_jump_t -= delta
	var now := "%s/%d" % [b.attack, 0 if b.state != "attack" else 1]
	if now != _seen:
		_seen = now
		_plan = b.attack if _rng.randf() < float(_o.skill) else "miss"
		_side = 1.0 if _rng.randf() < 0.5 else -1.0
	var goal := b.global_position
	var target := b.best_seal(p.camera.global_position, (b.global_position - p.global_position).normalized())
	if target:
		var best := INF
		for s in b.open_seals():
			var d: float = s.center().distance_to(p.global_position + Vector3.UP) + (6.0 if s.center().y > 3.4 else 0.0)
			if d < best:
				best = d
				target = s
		goal = target.center()
	if b is Imugi:
		_think_imugi(target, delta)
		return
	var flat := goal - p.global_position
	var high := flat.y
	flat.y = 0
	# 바라보기
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-flat.x, -flat.z), minf(delta * 9.0, 1.0))
	p.head.rotation.x = clampf(atan2(high - 1.6, maxf(flat.length(), 0.5)), -1.2, 1.2)
	var ranged: bool = p.weapon in ["bow", "pistol", "magic", "shuriken"]
	var near := (12.0 if ranged else 1.7)
	var move := Vector2.ZERO
	if flat.length() > near:
		move.y = 1.0
	# 피하기
	var t := b._t
	var duck := false
	match _plan:
		"slam":
			if b._step in [1, 2] and p.global_position.distance_to(b._aim) < 4.0:
				move = Vector2(_side, -0.4)
			if b._step == 3 and t < 0.12:
				_jump()
		"stomp":
			if b._step == 0 and p.global_position.distance_to(b._aim) < 4.6:
				move = Vector2(0, -1)
		"sweep_low":
			if b._step == 1 and t < 0.1:
				_jump()
		"sweep_high":
			duck = b._step <= 1
		"charge", "throw":
			move = Vector2(_side, 0.0)
		"beam":
			move = Vector2(_side, 0.2)
		"quake":
			move = Vector2(_side * 0.6, -1) if b._step == 0 else Vector2(_side, 0)
	if _plan != "miss" and _plan != "":
		for w in _game.arena.get_children():
			if w is BossDebris.Wave and not w._done.has(p):
				var gap: float = Vector2(p.global_position.x - w.global_position.x, p.global_position.z - w.global_position.z).length() - w._r
				if gap > 0.3 and gap < 1.9:
					_jump()
			elif w is BossMark and w.scale.x < 2.4:
				var to: Vector3 = p.global_position - w.global_position
				to.y = 0
				if to.length() < w.scale.x + 0.4:
					var l := p.global_basis.inverse() * (to.normalized() if to.length() > 0.1 else p.global_basis.x)
					move = Vector2(l.x, -l.z)
	_hold("jump", _jump_t > 0.0)
	_hold("crouch", duck)
	_hold("move_forward", move.y > 0.3)
	_hold("move_back", move.y < -0.3)
	_hold("move_right", move.x > 0.3)
	_hold("move_left", move.x < -0.3)
	# 때리기
	if target and _swing <= 0.0 and (flat.length() < near + 0.8) and (ranged or absf(high - 1.2) < 2.0) and not duck:
		_swing = 0.55
		if ranged:
			p._request_attack("heavy")   # 원거리 무기는 강공격 키가 쏘기
		else:
			p.attack_pressed()
			_release = 0.1
	if p.gauge >= Weapons.GAUGE_MAX and target and flat.length() < 3.5 and high < 3.0:
		p.try_special()


## 이무기: 층을 벗어나지 않게 탑 둘레를 따라 움직인다 (각도와 반지름으로)
func _think_imugi(target: BossSeal, _delta: float) -> void:
	var im := b as Imugi
	var sp := im.spire
	var me := p.global_position
	var t := sp.tier_of(me)
	var deg := SpireLayout.deg_of(me)
	var r := Vector2(me.x, me.z).length()
	var goal := target.center() if target else im.global_position
	var step := im._step
	var way := Vector3.ZERO
	var out := SpireLayout.at(deg, 1.0)
	var side := SpireLayout.at(deg + 90.0, 1.0)
	# 봉인이 칠 만한 곳에 있으면 그 둘레로 돌아간다
	var reach := absf(goal.y - me.y - 1.2)
	var ranged: bool = p.weapon in ["bow", "pistol", "magic", "shuriken"]
	var to := goal - me
	to.y = 0.0
	var near := 11.0 if ranged else 1.8
	if reach < 3.0 and to.length() > near:
		var turn := wrapf(SpireLayout.deg_of(goal) - deg, -180.0, 180.0)
		if absf(turn) > 28.0 and to.length() > 5.0:
			way = side * signf(turn)
		else:
			way = to.normalized()
	var aim := goal
	match _plan:
		"bite":
			if step in [2, 3] and me.distance_to(im._floor) < 4.2:
				way = side * _side
			elif step in [0, 1]:
				way = Vector3.ZERO
			if step == 4 and im._t < 0.15 and me.distance_to(im._floor) > 2.8:
				_jump()
		"ram":
			if step >= 1:
				var off := (me - im._aim).dot(SpireLayout.at(SpireLayout.deg_of(im._aim), 1.0))
				way = SpireLayout.at(SpireLayout.deg_of(im._aim), 1.0) * (1.0 if off > 0.0 or t == 0 else -1.0) if absf(off) < 2.6 else Vector3.ZERO
		"coil":
			if step in [1, 2]:
				if t == 0:
					way = out if r < 14.5 else Vector3.ZERO
				elif me.y < float(SpireLayout.TIERS[t]) + 1.0 and r < 13.0:
					var best := INF
					for d in SpireLayout.PADS:
						if d[0] == t:
							var turn := wrapf(float(d[1]) - deg, -180.0, 180.0)
							if absf(turn) < best:
								best = absf(turn)
								_spot = SpireLayout.at(d[1], d[2], me.y)
					way = (_spot - me).normalized() if best < 30.0 else side * signf(wrapf(SpireLayout.deg_of(_spot) - deg, -180.0, 180.0))
		"breath", "orbs", "bolts":
			way = side * _side
	if _plan != "miss" and _plan != "":
		for w in _game.arena.get_children():
			if w is BossDebris.Wave and not w._done.has(p) and absf(w.global_position.y - me.y) < 1.5:
				var gap: float = Vector2(me.x - w.global_position.x, me.z - w.global_position.z).length() - w._r
				if gap > 0.3 and gap < 1.9:
					_jump()
			elif w is BossMark and _plan != "bolts" and w.scale.x < 2.4 and absf(w.global_position.y - me.y) < 2.0:
				var away: Vector3 = me - w.global_position
				away.y = 0
				if away.length() < w.scale.x + 0.4:
					way = away.normalized() if away.length() > 0.1 else side * _side
	# 층 밖으로 나가지 않게
	if way != Vector3.ZERO and p.is_on_floor() and r < 14.0:
		var next := me + way * 1.3
		var under := sp.floor_under(next + Vector3.UP * 0.3)
		if Vector2(under.x - next.x, under.z - next.z).length() > 0.3 or absf(under.y - me.y) > 1.6:
			if t > 0:
				var d2 := deg + (3.0 if way.dot(side) >= 0.0 else -3.0)
				if not SpireLayout.has_deck(t, d2 + (9.0 if way.dot(side) >= 0.0 else -9.0)):
					_side = -_side
					d2 = deg
				way = (SpireLayout.at(d2, SpireLayout.R_MID, me.y) - me).normalized()
			else:
				way = side * _side if r < 6.0 else -out
	elif t == 0 and r > 17.5:
		way = -out
	var look := aim - p.camera.global_position
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-look.x, -look.z), 0.12)
	p.head.rotation.x = clampf(atan2(look.y, Vector2(look.x, look.z).length()), -1.3, 1.3)
	var l := p.global_basis.inverse() * way
	_hold("jump", _jump_t > 0.0)
	_hold("move_forward", l.z < -0.3)
	_hold("move_back", l.z > 0.3)
	_hold("move_right", l.x > 0.3)
	_hold("move_left", l.x < -0.3)
	if target and _swing <= 0.0 and (look.length() < 20.0 if ranged else to.length() < near + 0.9 and reach < 2.0):
		_swing = 1.1 if ranged else 0.55
		if ranged:
			p._request_attack("heavy")
		else:
			p.attack_pressed()
			_release = 0.1
	if p.gauge >= Weapons.GAUGE_MAX and target and to.length() < 3.5 and reach < 2.0:
		p.try_special()


func _jump() -> void:
	if _jump_t < -0.5:
		_jump_t = 0.08


func _report() -> void:
	print("RESULT %s people=%s downs=%d  diff=%s weapon=%s skill=%s seed=%s  %s  %.0f초  %d단계  내 체력 %d  거상 %d/%d  봉인 %d 휘청 %d 탑 %d  단계별 %s  맞은 것 %s" % [_o.boss, _o.people, _downs, _o.diff, _o.weapon, _o.skill, _o.seed,
			"승" if b.dead else ("패" if p.dead else "시간"), _game.boss_fight.time, b.phase, p.hp, b.hp, b.max_hp, b.stats.seals, b.stats.topples, b.stats.get("lured", 0),
			[roundi(_marks[1]), roundi(_marks[2]), roundi(_marks[3])], _hits])
	quit(0)
