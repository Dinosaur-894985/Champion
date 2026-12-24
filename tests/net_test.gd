extends SceneTree
## 온라인 대결 점검: 게임 두 개를 같은 컴퓨터에서 띄워 서로 이어 붙이고 한 경기를 해 본다.
## 혼자 돌리지 말고 tools/net_test.sh 로 둘을 함께 띄운다 (방장 host, 들어오는 쪽 guest).
##
##  1) 이어지기: 인사를 주고받고 상대 캐릭터(무기)를 제대로 받았나
##  2) 움직임: 상대가 걸어오면 내 화면의 상대 몸도 따라 움직이나
##  3) 판정: 공격하는 쪽 칼이 닿으면 맞는 쪽 컴퓨터가 막기로 정하고 결과가 돌아오나
##     (1라운드: 방장이 공격, 들어온 쪽이 처음 몇 번은 막고 그 뒤로는 맞는다)
##  4) 라운드: 방장이 정한 결과를 둘 다 똑같이 보나, 다음 라운드로 같이 넘어가나 (3판 2선승)
##  5) 끊김: 경기가 끝난 뒤 들어온 쪽이 나가면 방장이 알아채고 처음 화면으로 가나
##  6) 스킬: 방장이 붙인 표식이 손님 캐릭터에 걸리고, 손님이 쓴 시간 감속이 방장 캐릭터를 느리게 하나
##
##  7) weapon=무기: 둘 다 그 무기를 들고 기본·강공격·길게 누르기·필살기를 돌아가며 쓴다.
##     상대 화면의 내 몸도 그 동작을 하나, 방패는 던지면 손에서 사라졌다가 돌아오나 (방패와 한손검·대낫·쌍부채 확인용)
##
## 실행: godot --headless -s res://tests/net_test.gd -- role=host port=24690   (그리고 role=guest)
## 끝에 "NET host => OK ..." 처럼 한 줄과 RESULT 한 줄 (match_wins) 이 나온다.

var _going_down := false        # 높은 곳에 올라가 버려 내려가는 중
var _role := "host"
var _port := 24690
var _frame := 0
var _fail := []
var _game: Game
var _results := {}        # 내가 받은 공격 결과 (맞는 쪽)
var _puppet_moved := 0.0
var _puppet_start := Vector3.INF
var _weapon_ok := false
var _rounds_seen := {}
var _done_t := -1
var _lost_reason := ""
var _blocks_left := 4
var _start_ms := 0
var _via := "enet"        # enet: 바로 연결 / room: 소개 서버 + 방 코드 + WebRTC
var _codefile := "/tmp/champion_room_code.txt"
var _joined := false
var _my_build: CharacterBuild
var _shots_dir := ""      # shots=폴더: 이 쪽 화면을 몇 장 찍는다 (그림이 그려지는 실행에서만)
var _shot_names := {}
var _skill_used := false
var _emote_sent := false
var _seen_emote := false
var _seen_mark := false   # 손님: 방장이 붙인 표식이 내 캐릭터에 걸렸다
var _seen_slow := false   # 방장: 손님이 쓴 시간 감속에 내 캐릭터가 느려졌다
var _rw_used := false
var _map := "b"
var _weapon := ""          # weapon=무기: 새 무기의 고유 동작을 온라인에서 본다
var _rules := []           # rules=vampire: 변칙 규칙을 켠 방. 방장이 때린 만큼 되찾는지 본다
var _drained := 0
var _round_rules := []
var _step := 0
var _hold_t := 0
var _seen_moves := {}     # 상대 몸이 내 화면에서 한 동작
var _seen_away := false   # 상대 방패가 날아가 손에 없는 것을 봤다
var _seen_back := false
var _seen_rewind := false # 방장: 손님 몸이 되감기는 모습(시계 문양, 잔상)이 내 화면에 보였다


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("role="):
			_role = a.substr(5)
		elif a.begins_with("port="):
			_port = int(a.substr(5))
		elif a.begins_with("shots="):
			_shots_dir = a.substr(6)
		elif a.begins_with("via="):
			_via = a.substr(4)
		elif a.begins_with("signal="):
			NetRoom.server_url = a.substr(7)
		elif a.begins_with("codefile="):
			_codefile = a.substr(9)
		elif a.begins_with("map="):
			_map = a.substr(4)
		elif a.begins_with("weapon="):
			_weapon = a.substr(7)
		elif a.begins_with("rules="):
			_rules = Array(a.substr(6).split(",", false))
	seed(7 if _role == "host" else 11)
	Game.record_results = false
	Game.rounds_override = 2    # 2선승: 라운드가 넘어가는지까지 본다
	var b := CharacterBuild.preset("검객" if _role == "host" else "탱커")
	b.name = "방장" if _role == "host" else "손님"
	b.skills = ["mark", "wall"] if _role == "host" else ["time_slow", "rewind"]
	if _role == "guest":
		b.stats.vit = 6   # 스킬 두 개(6점)를 쓰려면 점수를 덜어 낸다 (30점 규칙)
	if _weapon != "":
		b.weapon = _weapon
	Game.test_player_build = b
	var net := Net.link()
	net.connected.connect(func():
		print("NET %s connected, remote=%s/%s ping=%.0f" % [_role, net.remote_build.name, net.remote_build.weapon, net.ping_ms])
		if _via == "quick":
			print("NET %s quick role=%s ranked=%s remote_rating=%d" % [_role, net.role, net.ranked, net.remote_rating])
			if net.role != _role or not net.ranked or net.remote_rating != (1150 if _role == "host" else 1000):
				_fail.append("quick match roles/ratings wrong")
		_weapon_ok = net.remote_build.weapon == (_weapon if _weapon != "" else ("greatsword" if _role == "host" else "sword"))
		if _via == "enet":
			net.begin_match())   # 방 코드로 이어지면 Net 이 알아서 시작한다
	net.disconnected.connect(func(r: String): _lost_reason = r)
	var err := OK
	if _via == "quick":
		# 빠른 대전: 둘 다 찾기만 누른다. 방장 쪽은 실버(1000), 손님 쪽은 골드(1150) — 등급이 달라
		# 처음엔 못 만나다가 찾는 범위가 넓어지면(NetRoom.WIDEN_NEAR) 만난다. 낮은 등급 쪽이 방장이 된다.
		net.status_changed.connect(func(t: String): print("NET %s status: %s (%.1fs)" % [_role, t, net.search_time()]))
		net.quick_match(b, {"map": _map, "wins": 2}, 1000 if _role == "host" else 1150)
	elif _via == "room":
		# 방 코드: 방장은 방을 열고 코드를 파일에 적는다. 손님은 그 파일을 기다렸다가 코드로 들어간다.
		if _role == "host":
			net.status_changed.connect(func(t: String):
				print("NET host status: %s %s" % [t, net.room_code])
				if t == "친구를 기다리는 중":
					var f := FileAccess.open(_codefile, FileAccess.WRITE)
					f.store_string(net.room_code))
			net.host_room(b, {"map": _map, "wins": 2, "rules": _rules, "rseed": 7})
		else:
			net.status_changed.connect(func(t: String): print("NET guest status: %s" % t))
		_my_build = b
	elif _role == "host":
		err = net.host_enet(b, {"map": _map, "wins": 2, "rules": _rules, "rseed": 7}, _port)
	else:
		err = net.join_enet(b, "127.0.0.1", _port)
	if err != OK:
		print("NET %s => FAIL [cannot open %s]" % [_role, error_string(err)])
		quit(1)
	_start_ms = Time.get_ticks_msec()


func _process(_delta: float) -> bool:
	_frame += 1
	if _via == "room" and _role == "guest" and not _joined and FileAccess.file_exists(_codefile):
		var code := FileAccess.get_file_as_string(_codefile).strip_edges()
		if code.length() == NetRoom.CODE_LEN:
			_joined = true
			print("NET guest joining room %s" % code)
			Net.link().join_room(_my_build, code.to_lower())   # 소문자로 넣어도 된다
	if Time.get_ticks_msec() - _start_ms > 150000:
		_fail.append("timeout")
		_where()
		_finish()
		return true
	var g = current_scene
	if g is Game and g != _game:
		_game = g
		_layout_seen = g.arena.layout   # 방장이 고른 배치를 둘 다 쓰나
		_on_new_round()
	if _game == null or not is_instance_valid(_game):
		return false
	if _done_t >= 0:
		return _after_match()
	if not Net.online and _game.next_mode == "duel":
		_fail.append("lost connection mid-match: " + _lost_reason)
		_finish()
		return true
	_bot()
	if _game.round_over and Game.match_wins[0] + Game.match_wins[1] >= 2 \
			and (Game.match_wins[0] >= 2 or Game.match_wins[1] >= 2) and _game.hud.menu_kind() in ["win", "lose"]:
		_done_t = _frame
		print("RESULT %s match_wins=%s rounds=%s" % [_role, Game.match_wins, _rounds_seen.keys()])
	return false


## 시간이 다 됐을 때: 둘이 어디서 무엇을 하다 멈췄는지 남긴다
func _where() -> void:
	if _game == null or not is_instance_valid(_game):
		return
	for b in [_game.player, _game.duelist]:
		if is_instance_valid(b):
			print("NET %s   %s hp=%d state=%s at %s" % [_role, b.get_class() if b.name.is_empty() else b.name, b.hp, b.sm.state, b.global_position.snappedf(0.1)])
	print("NET %s   round=%d started=%s over=%s" % [_role, Game.match_round, _game.net_match.started, _game.round_over])


func _on_new_round() -> void:
	_rounds_seen[Game.match_round] = true
	_blocks_left = 4
	_puppet_start = Vector3.INF
	_game.player.attack_received.connect(func(r: String): _results[r] = _results.get(r, 0) + 1)
	_round_rules = PartyRules.active
	if _role == "host" and "vampire" in _rules:
		_game.player.hp = 60   # 되찾을 자리를 비워 둔다
		var seen := [60]
		_game.player.hp_changed.connect(func(v: int, _m: int):
			_drained += maxi(v - seen[0], 0)
			seen[0] = v)
	print("NET %s round %d loaded (host=%s)" % [_role, Game.match_round, Net.is_host()])


## 자동 조종. 라운드마다 공격하는 쪽: 1·3라운드 방장, 2라운드 손님. 다른 쪽은 처음 몇 번 막고 그 뒤로는 맞는다.
func _bot() -> void:
	var player: Player = _game.player
	var puppet: NetDuelist = _game.duelist as NetDuelist
	if puppet == null or not is_instance_valid(puppet):
		return
	if puppet._has_snap:
		if _puppet_start == Vector3.INF:
			_puppet_start = puppet.global_position
		_puppet_moved = maxf(_puppet_moved, puppet.global_position.distance_to(_puppet_start))
	if not _game.net_match.started or not player.controls_enabled or player.dead:
		for a in ["move_forward", "block", "jump"]:
			Input.action_release(a)
		return
	var to := puppet.global_position - player.global_position
	to.y = 0
	var dist := to.length()
	if dist > 0.1:
		player.rotation.y = atan2(-to.x, -to.z)
	if not _emote_sent and Game.match_round == 1:
		_emote_sent = player.emotes.play("wave")   # 9) 인사: 상대 화면의 내 몸도 손을 흔든다
	if puppet.rig._emo_id == "wave":
		_seen_emote = true
	if player.skills.is_marked():
		_seen_mark = true
	if player.skills.slowed() and player.skills.slow_kind == "time":
		_seen_slow = true
	if Game.match_round == 1 and not _skill_used and _frame % 10 == 0:
		_skill_used = player.use_skill("mark" if _role == "host" else "time_slow")
	elif _role == "guest" and _skill_used and not _rw_used and _frame % 10 == 0 and player.hp < player.max_hp:
		_rw_used = player.use_skill("rewind")
	if puppet._rw_vis_t > 0.0 and is_instance_valid(puppet._rw_dial):
		_seen_rewind = true
	var attacker := (Game.match_round != 2) == (_role == "host")
	if puppet.state == "windup" and puppet._state_t > 0.12:
		_shot("r%d_enemy_windup" % Game.match_round)
	if puppet.state == "block":
		_shot("r%d_enemy_block" % Game.match_round)
	if dist < 3.0 and puppet.state == "idle":
		_shot("r%d_enemy_near" % Game.match_round)
	if _weapon != "":
		if puppet.state == "strike":
			_seen_moves[puppet._attack] = true
		if puppet.shield_away():
			_seen_away = true
		elif _seen_away:
			_seen_back = true
	if player.global_position.y - puppet.global_position.y > 1.5 and player.is_on_floor():
		# 돌풍에 날려 지붕 위에 올라섰다: 아래의 상대는 올라올 줄 모르니 상대 쪽으로 걸어 내려간다 (안 그러면 시간이 다 된다)
		Input.action_release("block")
		Input.action_press("move_forward")
		_going_down = true
		return
	if _going_down:
		_going_down = false
		Input.action_release("move_forward")
	if attacker and _weapon != "" and _weapon_bot(player, dist):
		return
	if attacker:
		var blocked := dist > 2.0 and not UltKit.clear(player, player.global_position + Vector3.UP, puppet.global_position + Vector3.UP)
		if blocked:
			# 돌풍 같은 것에 밀려 사이에 기둥이 생겼다: 곧장 걸으면 기둥만 민다 (team_test 와 같은 방법)
			var path := _game.arena.find_path(player.global_position, puppet.global_position, false)
			var face: Vector3 = path[1].pos - player.global_position if path.size() > 2 else to.rotated(Vector3.UP, 1.2 if Time.get_ticks_msec() / 3000 % 2 == 0 else -1.2)
			player.rotation.y = atan2(-face.x, -face.z)
		# 1.2m 상자는 길이 위로 나 있다: 걷기만 하면 상자 앞에 서 있게 된다
		Input.action_press("jump") if blocked and _frame % 40 < 20 else Input.action_release("jump")
		Input.action_press("move_forward") if dist > 2.0 else Input.action_release("move_forward")
		if dist < 2.6 and player.sm.state == "free" and _frame % 20 == 0:
			player.attack_pressed(["side", "high", "mid"][randi() % 3])
			player.attack_released()
		return
	# 막는 쪽: 상대(내 화면의 상대 몸)가 휘두르기 직전에 방향 맞춰 막는다. 몇 번 막은 뒤로는 그냥 맞는다.
	Input.action_release("move_forward")
	var threat := puppet.state == "windup"
	var adir := puppet.attack_dir()
	if _blocks_left > 0 and threat and adir in AttackDir.ALL and puppet._windup_len - puppet._state_t < 0.2:
		player.set_guard(adir)
		Input.action_press("block")
	elif _blocks_left > 0 and puppet.state == "strike":
		pass
	else:
		if player.blocking and puppet.state not in ["windup", "strike"]:
			_blocks_left -= 1
		Input.action_release("block")



## weapon= 점검: 공격하는 쪽이 고유 동작을 차례로 쓴다. 지금 이 함수가 조종하는 중이면 true
func _weapon_bot(player: Player, dist: float) -> bool:
	if _hold_t > 0:
		_hold_t -= 1
		if _hold_t == 0:
			player.attack_released()
		return true
	if dist > 2.6 or player.sm.state != "free" or _frame % 20 != 0:
		return false
	_step += 1
	match _step % 4:
		1:
			player._request_attack("heavy")
		2:
			player.attack_pressed("side")
			_hold_t = 70
		3:
			player.gauge = Weapons.GAUGE_MAX
			player.try_special()
		_:
			return false
	return true


## 경기가 끝난 뒤: 손님이 먼저 나가고, 방장은 끊김을 알아채는지 본다
func _shot(name: String) -> void:
	if _shots_dir == "" or _shot_names.has(name):
		return
	_shot_names[name] = true
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("%s/%s_%s.png" % [_shots_dir, _role, name])


func _after_match() -> bool:
	if _role == "guest":
		if _frame - _done_t == 30:
			Net.link().close()
		if _frame - _done_t > 60:
			_finish()
			return true
		return false
	if _lost_reason != "" and not Net.online:
		_finish()
		return true
	if _frame - _done_t > 900:
		_fail.append("host did not notice guest leaving")
		_finish()
		return true
	return false


var _layout_seen := ""


func _finish() -> void:
	var net := Net.link()
	if _via == "quick" and _game and not (_game.hud.result as Dictionary).has("rank"):
		_fail.append("quick match result has no rank change")
	elif _via == "quick" and _game:
		print("NET %s rank %s" % [_role, _game.hud.result.rank])
	if _layout_seen != _map:
		_fail.append("layout %s, expected %s (host setting)" % [_layout_seen, _map])
	if not _weapon_ok:
		_fail.append("remote build not received")
	if not _seen_emote:
		_fail.append("emote not received (sent=%s)" % _emote_sent)
	if _puppet_moved < 2.0:
		_fail.append("remote body did not move (%.2f)" % _puppet_moved)
	var mine: Array = Game.match_wins
	var expect := [2, 1] if _role == "host" else [1, 2]
	if mine != expect:
		_fail.append("match_wins %s, expected %s" % [mine, expect])
	if _rounds_seen.size() < 3:
		_fail.append("rounds seen %s" % [_rounds_seen.keys()])
	var got_hit: int = _results.get("hit", 0) + _results.get("wrong_guard", 0)
	var got_guard: int = _results.get("blocked", 0) + _results.get("parried", 0) + _results.get("wrong_guard", 0)
	if got_hit < 3:
		_fail.append("too few hits judged here: %s" % [_results])
	if got_guard < 1:
		_fail.append("no guarded attacks judged here: %s" % [_results])
	if PartyRules.clean(_rules) != _round_rules:
		_fail.append("party rules here %s" % [_round_rules])
	if _role == "host" and "vampire" in _rules and _drained <= 0:
		_fail.append("vampire: nothing drained")
	if _role == "guest" and not _seen_mark:
		_fail.append("mark from host not received (used=%s)" % _skill_used)
	if _role == "host" and not _seen_slow:
		_fail.append("time slow from guest not received")
	if _role == "host" and not _seen_rewind:
		_fail.append("rewind from guest not shown")
	if _role == "guest" and not _rw_used:
		_fail.append("guest never rewound")
	if _weapon != "":
		print("NET %s saw %s shield away=%s back=%s" % [_role, _seen_moves.keys(), _seen_away, _seen_back])
		for m in ["heavy", "charge", "special"]:
			if not _seen_moves.has(m):
				_fail.append("never saw remote %s" % m)
		if _weapon == "shield" and not (_seen_away and _seen_back):
			_fail.append("remote shield throw not shown")
	if _role == "host" and _lost_reason == "":
		_fail.append("disconnect not noticed")
	print("NET %s judged=%s ping=%.0fms lost='%s'" % [_role, _results, net.ping_ms, _lost_reason])
	print("NET %s => %s %s" % [_role, "OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
