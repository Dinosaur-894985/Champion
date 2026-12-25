extends SceneTree
## 함께 하는 보스전 점검: 게임 여러 개(방장 하나, 손님 하나~셋)를 같은 컴퓨터에서 띄워 거상과 싸운다.
## 혼자 돌리지 말고 tools/boss_team_test.sh 로 함께 띄운다.
##
##  1) 모두 한편이고 거상의 체력이 사람 수에 맞다. 손님 화면의 거상이 방장 것과 같은 일을 한다 (EVENTS 줄을 견준다)
##  2) 손님이 때리면 방장의 거상이 다친다. 거상의 공격은 맞은 사람 화면에서 다친다
##  3) 손님 1 이 쓰러진다 → 곁에 있던 방장이 일으킨다
##  4) 봉인을 부수고 단계를 넘겨 이긴다 → 모두 승리 화면 → 다시 도전 → 이번에는 모두 쓰러져 모두 패배
##     leave=1 인 손님은 1단계에서 나간다 → 거상의 체력이 줄고 남은 사람끼리 끝까지 간다
##
## 실행 인자: boss=colossus|imugi role=host|guest n=번호 humans=사람 수 via=enet|room leave=1

var _role := "host"
var _n := 0
var _humans := 2
var _via := "enet"
var _port := 24810
var _codefile := "/tmp/champion_boss_code.txt"
var _leaver := false
var _leaves := false
var _fail := []
var _frame := 0
var _start_ms := 0
var _joined := false
var _game: Game
var _boss: Boss
var _run := 0                    # 몇 번째 도전인가
var _script := 0                 # 지금 하는 순서
var _t := 0.0
var _seen := {}                  # 이번 도전에서 본 일
var _acts := []                  # 거상이 한 일 (모두 같아야 한다)
var _ends := []
var _lost := ""
var _full := 0
var _hurt := 0                   # 거상에게 다친 횟수
var _drift := 0.0                # 손님: 방장이 보낸 자리와 내 화면 자리의 차이
var _queue := ["slam", "sweep_low", "stomp", "throw", "charge", "sweep_high"]
var _shot_dir := ""
var _kind := "colossus"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"role": _role = kv[1]
			"boss": _kind = kv[1]
			"n": _n = int(kv[1])
			"humans": _humans = int(kv[1])
			"via": _via = kv[1]
			"port": _port = int(kv[1])
			"signal": NetRoom.server_url = kv[1]
			"codefile": _codefile = kv[1]
			"leave": _leaver = kv[1] == "1"
			"leaves": _leaves = kv[1] == "1"
			"shots": _shot_dir = kv[1]
	seed(100 + _n)
	if _kind == "imugi":
		_queue = ["bite", "orbs", "bolts", "ram", "coil", "breath"]
	Game.record_results = false
	var b := CharacterBuild.preset(["검객", "탱커", "암살자", "검객"][_n])
	b.name = _name()
	PlayerProfile.nickname = ["바람검", "달토끼", "초코우유", "번개손"][_n]
	PlayerProfile._loaded = true
	Game.test_player_build = b
	var net := Net.link()
	net.disconnected.connect(func(r: String): _lost = r)
	var info := {"mode": "boss", "map": "a", "wins": 1, "mix": 0, "diff": "easy", "rules": [], "boss": _kind}
	if _role == "host":
		if _via == "room":
			net.host_team_room(b, info)
		elif net.host_team_enet(b, info, _port) != OK:
			_fail.append("cannot open")
	elif _via == "enet":
		net.join_team_enet(b, "127.0.0.1", _port)
	_start_ms = Time.get_ticks_msec()


func _name() -> String:
	return "방장" if _role == "host" else "손님%d" % _n


func _team() -> TeamNet:
	return Net.link().team


func _process(delta: float) -> bool:
	_frame += 1
	var now := Time.get_ticks_msec()
	if _frame == 1:
		change_scene_to_file("res://scenes/main.tscn")
	if now - _start_ms > 230000:
		_fail.append("timeout (run %d step %d)" % [_run, _script])
		return _finish()
	if _via == "room":
		_room_code(now)
	if _lost != "":
		if _role == "host" or _ends.size() < 2:
			_fail.append("lost: " + _lost)
		return _finish()
	var g = current_scene
	if not g is Game or _team() == null:
		return false
	if not Net.online:
		return _lobby(delta)
	if g != _game and g.team_match != null:
		_game = g
		_begin()
	if _game == null or not is_instance_valid(_game) or _game != g:
		return false
	return _fight(delta)


func _room_code(now: int) -> void:
	var net := Net.link()
	if _role == "host":
		if not _joined and net.room and net.room._opened:
			_joined = true
			FileAccess.open(_codefile, FileAccess.WRITE).store_string(net.room_code)
	elif not _joined and FileAccess.file_exists(_codefile) and now - _start_ms > 1000 * _n:
		_joined = true
		net.join_room(Game.test_player_build, FileAccess.get_file_as_string(_codefile).strip_edges())


func _lobby(delta: float) -> bool:
	if _role != "host" or _team().humans() < _humans:
		return false
	_t += delta
	if _t > 2.0:
		_t = 0.0
		_team().start_match({"mode": "boss", "map": "a", "wins": 1, "mix": 0, "diff": "easy", "boss": _kind})
	return false


func _begin() -> void:
	_run += 1
	_script = 0
	_t = 0.0
	_seen = {}
	_boss = _game.boss_fight.boss
	_full = _boss.max_hp
	var n := _team().humans()
	if _boss.max_hp != int(int(_boss.tune.easy.hp) * Boss.PARTY[n].hp):
		_fail.append("hp %d for %d" % [_boss.max_hp, n])
	if _boss.puppet != (_role == "guest"):
		_fail.append("puppet wrong")
	for b in _game.team_match.bodies:
		if b != null and b != _game.player and not _game.player.is_ally(b):
			_fail.append("not on one side")
	if _boss.kind != _kind:
		_fail.append("wrong boss %s" % _boss.kind)
	_boss.phase_changed.connect(func(p: int): _acts.append("phase%d" % p))
	_boss.seal_broken.connect(func(s: BossSeal): _acts.append(s.id))
	_boss.died.connect(func(): _acts.append("died"))
	_boss.downed.connect(func(_s: float): _seen.down = true)
	for p in _game.arena.props:
		p.smashed.connect(func(who: AltarProp):
			_seen.smash = true
			_acts.append("p%d" % _game.arena.props.find(who)))
	_game.arena.child_entered_tree.connect(func(c: Node):
		if c is BossDebris:
			_seen.debris = true
		elif c is BossDebris.Wave:
			_seen.wave = true
		elif c is BossSpark:
			_seen.spark = true
		elif c is BossBoulder:
			_seen.boulder = true)
	_game.player.attack_received.connect(func(_r: String): _hurt += 1)
	_boss.net.pickup.connect(func(_k: String, _i: String): _seen.pick = true)


func _fight(delta: float) -> bool:
	var fight := _game.boss_fight
	if fight.over:
		return _after(delta)
	if not fight.running:
		return false
	_t += delta
	_seen[_boss.state] = true
	_seen["a_" + _boss.attack] = true
	if _role == "guest" and not _boss.net._states.is_empty():
		_drift = maxf(_drift, _boss.global_position.distance_to(_boss.net._states[-1][1][0]))
	var p := _game.player
	var bm: BossMatch = _game.team_match
	if _run == 2:
		# 두 번째 도전: 차례로 모두 쓰러진다
		if _t > 1.0 + _n * 0.7 and not p.dead:
			p._take_damage(9999, Vector3.ZERO)
		return false
	if _role == "host":
		_direct()
	if _leaver and _t > 9.0:
		Net.link().close()
		return _finish(true)
	match _script:
		0:
			# 맞지 않게 떨어져 있다가, 손님 1 이 쓰러진다
			if _t > 13.0:
				_step()
		1:
			if _n == 1 and not p.dead and not _seen.has("fell"):
				_seen.fell = true
				p._take_damage(9999, Vector3.ZERO)
			if _role == "host":
				for b in bm.bodies:
					if b is NetDuelist and b.dead and not bm.left_seats.has(b.seat):
						_seen.saw_fall = true
						p.global_position = b.global_position + Vector3(1.0, 0.1, 0)
						p.velocity = Vector3.ZERO
			if _n == 1 and _seen.has("fell") and not p.dead:
				_seen.saved = true
				if bm.down_for.size() > 0 or p.hp > p.max_hp * 0.6:
					_fail.append("after rescue: %s hp %d" % [bm.down_for, p.hp])
			if _t > 8.0:
				_step()
		2:
			# 모두 봉인을 때린다 (손님의 피해가 방장에게 간다)
			if _frame % 12 == 0 and not p.dead:
				for s in _boss.open_seals():
					s.take_hit({"damage": 34, "react": "stagger", "move": "slash1", "guard": "normal"}, Vector3.FORWARD, p)
	return false


## 방장: 거상이 정해진 차례대로 공격한다 (모든 공격을 한 번씩 보게)
func _direct() -> void:
	if _script == 2 or _boss.state != "idle":
		return
	if _queue.is_empty():
		_boss.active = false
		return
	_boss._gap = 99.0
	if _boss._t > 0.4:
		_boss.start(_queue.pop_front())


func _step() -> void:
	_script += 1
	_t = 0.0
	if _script == 2:
		_boss.active = true


func _after(delta: float) -> bool:
	if not _seen.has("over"):
		_seen.over = true
		_t = 0.0
		_ends.append("win" if _game.boss_fight._won else "lose")
		if _run == 1:
			_check_first()
	_t += delta
	var kind: String = _game.hud.menu_kind()
	if not kind in ["boss_win", "boss_lose"]:
		if _t > 20.0:
			_fail.append("no result menu (%s)" % kind)
			return _finish()
		return false
	if (kind == "boss_win") != (_ends[-1] == "win"):
		_fail.append("menu %s" % kind)
	if not _seen.has("menu"):
		_seen.menu = true
		_t = 0.0
	if _role == "host" and _t > 2.0:
		if _run == 1:
			_t = -99.0
			_game._on_menu_choice("team_again")
		else:
			return _finish()
	return false


func _check_first() -> void:
	for k in (["a_bite", "a_orbs", "a_bolts", "a_ram", "a_coil", "wave", "spark", "down"] if _kind == "imugi" else ["a_slam", "a_sweep_low", "a_stomp", "a_throw", "a_charge", "wave", "boulder", "down", "smash", "debris"]):
		if not _seen.has(k):
			_fail.append("never saw " + k)
	if _n == 1 and not _seen.has("saved"):
		_fail.append("not rescued")
	if _role == "host" and not _seen.has("saw_fall"):
		_fail.append("did not see the fall")
	if _role == "guest":
		if _drift > (8.0 if _kind == "imugi" else 3.0):   # 이무기는 훨씬 빠르게 난다
			_fail.append("drift %.1f" % _drift)
		if _boss.stats.seals < 4:
			_fail.append("seals %d" % _boss.stats.seals)
	if _game.stats.dealt <= 0:
		_fail.append("dealt nothing")
	if _leaves and _role == "host" and _boss.max_hp != int(int(_boss.tune.easy.hp) * Boss.PARTY[_humans - 1].hp):
		_fail.append("hp after leaving %d" % _boss.max_hp)


func _finish(left := false) -> bool:
	print("BOSSEVENTS %s%s %s %s" % [_name(), " (left)" if left else "", ",".join(PackedStringArray(_ends)), ",".join(PackedStringArray(_acts))])
	print("BOSSTEAM %s => %s drift %.2f hurt %d %s" % [_name(), "OK" if _fail.is_empty() else "FAIL", _drift, _hurt, _fail])
	Net.link().close()
	quit()
	return true
