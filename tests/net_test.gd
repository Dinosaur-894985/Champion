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
##
## 실행: godot --headless -s res://tests/net_test.gd -- role=host port=24690   (그리고 role=guest)
## 끝에 "NET host => OK ..." 처럼 한 줄과 RESULT 한 줄 (match_wins) 이 나온다.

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
	# 중계 서버 목록 읽기 (Metered 가 주는 모양)
	var ice := NetRoom.parse_ice('[{"urls":"stun:stun.relay.metered.ca:80"},{"urls":"turn:global.relay.metered.ca:80","username":"u","credential":"p"},{"urls":["turns:global.relay.metered.ca:443?transport=tcp"],"username":"u","credential":"p"},{"urls":"http://bad"}]')
	if ice.size() != 3 or ice[1].username != "u" or not (ice[2].urls is Array):
		_fail.append("parse_ice %s" % [ice])
	seed(7 if _role == "host" else 11)
	Game.record_results = false
	Game.rounds_override = 2    # 2선승: 라운드가 넘어가는지까지 본다
	var b := CharacterBuild.preset("검객" if _role == "host" else "탱커")
	b.name = "방장" if _role == "host" else "손님"
	Game.test_player_build = b
	var net := Net.link()
	net.connected.connect(func():
		print("NET %s connected, remote=%s/%s ping=%.0f" % [_role, net.remote_build.name, net.remote_build.weapon, net.ping_ms])
		_weapon_ok = net.remote_build.weapon == ("greatsword" if _role == "host" else "sword")
		if _via != "room":
			net.begin_match())   # 방 코드로 이어지면 Net 이 알아서 시작한다
	net.disconnected.connect(func(r: String): _lost_reason = r)
	var err := OK
	if _via == "room":
		# 방 코드: 방장은 방을 열고 코드를 파일에 적는다. 손님은 그 파일을 기다렸다가 코드로 들어간다.
		if _role == "host":
			net.status_changed.connect(func(t: String):
				print("NET host status: %s %s" % [t, net.room_code])
				if t == "친구를 기다리는 중":
					var f := FileAccess.open(_codefile, FileAccess.WRITE)
					f.store_string(net.room_code))
			net.host_room(b, {"arena": "sky", "wins": 2})
		else:
			net.status_changed.connect(func(t: String): print("NET guest status: %s" % t))
		_my_build = b
	elif _role == "host":
		err = net.host_enet(b, {"arena": "sky", "wins": 2}, _port)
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
		_finish()
		return true
	var g = current_scene
	if g is Game and g != _game:
		_game = g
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


func _on_new_round() -> void:
	_rounds_seen[Game.match_round] = true
	_blocks_left = 4
	_puppet_start = Vector3.INF
	_game.player.attack_received.connect(func(r: String): _results[r] = _results.get(r, 0) + 1)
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
		for a in ["move_forward", "block"]:
			Input.action_release(a)
		return
	var to := puppet.global_position - player.global_position
	to.y = 0
	var dist := to.length()
	if dist > 0.1:
		player.rotation.y = atan2(-to.x, -to.z)
	var attacker := (Game.match_round != 2) == (_role == "host")
	if puppet.state == "windup" and puppet._state_t > 0.12:
		_shot("r%d_enemy_windup" % Game.match_round)
	if puppet.state == "block":
		_shot("r%d_enemy_block" % Game.match_round)
	if dist < 3.0 and puppet.state == "idle":
		_shot("r%d_enemy_near" % Game.match_round)
	if attacker:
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


func _finish() -> void:
	var net := Net.link()
	if not _weapon_ok:
		_fail.append("remote build not received")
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
	if _role == "host" and _lost_reason == "":
		_fail.append("disconnect not noticed")
	print("NET %s judged=%s ping=%.0fms lost='%s'" % [_role, _results, net.ping_ms, _lost_reason])
	print("NET %s => %s %s" % [_role, "OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
