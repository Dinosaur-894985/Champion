extends SceneTree
## 2대2 화면 사진: 온라인 메뉴, 대기방(방장·손님이 보는 모습), 경기, 구경, 결과. 혼자 방장이 되고 나머지는 AI.
## 실행: xvfb-run godot --rendering-driver opengl3 --fixed-fps 30 -s res://tests/team_shots.gd -- shots=폴더

var _dir := "/tmp/team_shots"
var _only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5)     # lobby: 대기방까지만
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
	net.host_team_enet(g.player.build, g._team_info(), 24811)
	net.room_code = "K7M2P"
	var t := net.team
	var b := CharacterBuild.preset("탱커")
	t.seats[2] = TeamNet._entry(2, "달토끼", Net.build_to_dict(b))
	t.seats[3] = TeamNet._entry(3, "초코우유", Net.build_to_dict(CharacterBuild.preset("암살자")))
	g.hud.show_menu("team_lobby")
	await _wait(25)
	await _shot("2_lobby_host")
	t.role = "guest"
	t.my_seat = 2
	g.hud.show_menu("team_lobby")
	await _wait(5)
	await _shot("3_lobby_guest")
	if _only == "lobby":
		quit()
		return
	t.role = "host"
	t.my_seat = 0
	t.seats[2] = {}
	t.seats[3] = {}
	t.start_match({"map": "b", "wins": 1, "mix": 7, "diff": "easy"})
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


func _face(g: Game) -> void:
	var to: Vector3 = g.player.opponent.global_position - g.player.global_position
	g.player.rotation.y = atan2(-to.x, -to.z)
