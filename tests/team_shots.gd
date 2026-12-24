extends SceneTree
## 2대2 화면 사진: 온라인 메뉴, 대기방(방장·손님이 보는 모습), 경기, 구경, 결과. 혼자 방장이 되고 나머지는 AI.
## 실행: xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s res://tests/team_shots.gd -- shots=폴더

var _dir := "/tmp/team_shots"
var _only := ""
var _mode := "duel"         # zone: 점령전 화면 (자리, 다투기, 쓰러졌을 때)
var _map := "b"
var _rules := []            # rules=moon,fling: 변칙 규칙을 켠 경기


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5)     # lobby: 대기방까지만, start: 경기 시작 화면만
		elif a.begins_with("mode="):
			_mode = a.substr(5)
		elif a.begins_with("map="):
			_map = a.substr(4)
		elif a.begins_with("rules="):
			_rules = Array(a.substr(6).split(",", false))
	DirAccess.make_dir_recursive_absolute(_dir)
	seed(5)
	Game.record_results = false
	Game.map_choice = "b"
	PlayerProfile.nickname = "바람검"
	PlayerProfile._loaded = true
	Game.test_player_build = CharacterBuild.preset("검객")
	_run.call_deferred()


func _shot(n: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("SHOT ", n)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _scene() -> Game:
	while not current_scene is Game or not (current_scene as Game).is_node_ready():
		await process_frame
	return current_scene


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	var g: Game = await _scene()
	if _only == "":
		await _wait(20)
		g.hud.show_menu("online")
		await _wait(20)
		await _shot("1_online")
	var net := Net.link()
	net.host_team_enet(g.player.build, g._team_info(), 24811 + _map.unicode_at(0))
	net.room_code = "K7M2P"
	var t := net.team
	var b := CharacterBuild.preset("탱커")
	t.seats[2] = TeamNet._entry(2, "달토끼", Net.build_to_dict(b))
	t.seats[3] = TeamNet._entry(3, "초코우유", Net.build_to_dict(CharacterBuild.preset("암살자")))
	if _only != "start":
		await _lobby_shots(g, t)
	if _only == "lobby":
		quit()
		return
	t.role = "host"
	t.my_seat = 0
	t.seats[2] = {}
	t.seats[3] = {}
	t.start_match({"map": _map, "wins": 1, "mix": 7, "diff": "easy", "mode": _mode, "rules": _rules, "rseed": 3})
	while current_scene == g:
		await process_frame
	g = await _scene()
	# 사진에는 친구 이름이 보이게
	for i in [1, 2]:
		g.team_match.bodies[i].set_meta("title", ["달토끼", "초코우유"][i - 1])
	g.hud.set_focus(g.duelist)
	while g.hud.is_loading():
		await process_frame
	await _wait(25)
	await _shot("4_versus")
	while not g.player.controls_enabled:
		await process_frame
	await _wait(12)
	await _shot("5_fight_start")
	if _only == "start":
		quit()
		return
	if _mode == "zone":
		await _zone_shots(g)
		quit()
		return
	g.hud._match_fx.clear()   # 그림이 느린 컴퓨터에서는 "싸워라!"가 오래 남는다 (실제 시간으로 사라지는 글자)
	for k in 3:
		await _wait(28)
		_face(g)
		await _shot("6_fight%d" % k)
	g.player.receive_attack({"move": "charge", "damage": 999, "react": "stagger", "guard": "unblockable", "dir": "side"}, g.duelist)
	await _wait(100)
	await _shot("7_spectate")
	g.hud.show_menu("pause")
	await _wait(12)
	await _shot("8_pause")
	g.hud.hide_menu()
	for d in g.duelists:
		if not d.dead:
			d.hp = 0
			d.hp_changed.emit(0, d.max_hp)
			d._die(Vector3.FORWARD)
	var n := 0
	while g.hud.menu_kind() != "win" and n < 900:
		n += 1
		await process_frame
	await _wait(25)
	await _shot("9_result")
	quit()


## 대기방(방장), 변칙 규칙 고르기, 규칙을 고른 대기방, 손님이 보는 대기방
func _lobby_shots(g: Game, t: TeamNet) -> void:
	var net := Net.link()
	g.hud.show_menu("team_lobby")
	await _wait(25)
	await _shot("2_lobby_host")
	for r in ["moon", "fling", "vampire"]:
		if not r in PartyRules.chosen():
			PartyRules.toggle(r)
	g._on_menu_choice("rules_open")
	await _wait(25)
	await _shot("2b_rules")
	g._on_menu_choice("rules_done")
	await _wait(25)
	await _shot("2c_lobby_rules")
	net.settings.rules = PartyRules.chosen()
	t.role = "guest"
	t.my_seat = 2
	g.hud.show_menu("team_lobby")
	await _wait(5)
	await _shot("3_lobby_guest")


func _face(g: Game) -> void:
	var to: Vector3 = g.player.opponent.global_position - g.player.global_position
	g.player.rotation.y = atan2(-to.x, -to.z)


## 점령전: 자리 밖에서 본 모습, 우리가 차지한 자리, 다투는 자리, 쓰러져 기다리는 화면
func _zone_shots(g: Game) -> void:
	g.hud._match_fx.clear()
	var z := g.team_match.conquest
	var home: Vector3 = Conquest.camp(g.arena, 0)[0]
	var side := home.normalized().rotated(Vector3.UP, 0.75)   # 진영 앞 구조물에 가리지 않는 쪽
	g.player.global_position = side * (z.radius + 3.5) + Vector3.UP * 0.2
	g.player.rotation.y = atan2(side.x, side.z)
	g.mate.global_position = Vector3(1.5, 0.2, 0.5)
	await _wait(3)
	await _shot("6_zone_outside")
	z.holder = 0
	z._changed()
	z.score = [21.0, 9.0]
	await _wait(14)
	g.player.global_position = side * (z.radius + 3.5) + Vector3.UP * 0.2
	g.player.rotation.y = atan2(side.x, side.z)
	await _shot("7_zone_ours")
	g.player.global_position = side * (z.radius - 0.8) + Vector3.UP * 0.2
	g.duelists[0].global_position = Vector3(0.6, 0.2, 0.0)
	z.score = [37.0, 28.0]
	await _wait(8)
	g.player.rotation.y = atan2(side.x, side.z)
	g.hud._match_fx.clear()
	await _shot("8_zone_contested")
	g.player.receive_attack({"move": "charge", "damage": 999, "react": "stagger", "guard": "unblockable", "dir": "side"}, g.duelist)
	await _wait(60)
	await _shot("9_zone_down")
	while g.player.dead:
		await _wait(5)
	await _wait(8)
	await _shot("10_zone_back")
