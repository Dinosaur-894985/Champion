extends SceneTree
## 새 HUD 와 메뉴 모양 사진 (눈으로 확인용): 처음 화면, 상대 고르기, 싸우는 중 HUD,
## 라운드 승리 글자, 일시정지, 설정, 캐릭터 만들기.
## 실행: godot -s res://tests/hud_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Game
var _f := 0
var _dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	seed(3)
	var me := CharacterBuild.preset("검객")
	me.name = "오이지"
	Game.test_player_build = me
	Game.record_results = false
	Game.opponent_mode = "preset"
	Game.opponent_preset = "사냥꾼"
	Game.rounds_override = 2
	Game.reset_match()
	Game.match_wins = [1, 0]
	Game.match_round = 2
	Game.next_mode = ""
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	var hud = _game.hud
	if _f > 1000 and _f < 1230 and _game.player:
		_game.player.hp = _game.player.max_hp   # 사진 찍기 전에 쓰러지지 않게
	match _f:
		40:
			_shot("h1_start")
		45:
			hud.show_menu("opponent")
		55:
			_shot("h2_opponent")
		60:
			hud.open_settings()
		70:
			_shot("h3_settings")
		75:
			hud._settings.close_menu()
		80:
			hud.open_build_editor(_game.player.build)
		92:
			_shot("h4_editor")
		95:
			hud._editor.finished.emit(false)
		100:
			# 같은 게임으로 대결 화면을 띄운다 (2 라운드, 1:0)
			_game.queue_free()
			Game.next_mode = "duel"
			Game.current_opponent = null
			_game = GAME.instantiate()
			root.add_child(_game)
			_f = 1000
		1003:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		1230:
			_game.duelist.active = false
			# 몇 대 주고받은 상태: 흰 조각(잃은 체력)이 보이게
			var p: Player = _game.player
			p._take_damage(38, Vector3.BACK)
			p.gauge = Weapons.GAUGE_MAX * 0.64
			p.gauge_changed.emit(p.gauge, Weapons.GAUGE_MAX)
			p.skills._cd["haste"] = 7.4
		1239:
			# 사진 바로 전에 맞고 때리기: 맞은 방향 표시·붉은 테두리·상대 피해 숫자가 보이게
			var p: Player = _game.player
			p._take_damage(12, p.camera.global_transform.basis.x)   # 오른쪽에서 한 대
			_game.duelist.take_hit({"damage": 45, "react": "flinch", "guard": "normal", "dir": "side"}, Vector3.FORWARD, p)
		1240:
			_shot("h5_duel_hud")
		1245:
			hud.show_menu("pause")
		1255:
			_shot("h6_pause")
		1260:
			hud.hide_menu()
			_game.player.gauge = Weapons.GAUGE_MAX
			_game.player.gauge_changed.emit(Weapons.GAUGE_MAX, Weapons.GAUGE_MAX)
			hud.show_big("라운드 승리", Color(1.0, 0.85, 0.3), 30.0)   # 화면 없는 컴퓨터는 느려서 길게
			hud.show_big_sub("2 : 0", Color(1, 1, 1, 0.95), 30.0)
		1272:
			_shot("h7_round_win")
		1276:
			# 결과 화면 (가짜 숫자)
			hud.result = {"time": 74.0, "stats": {"dealt": 312, "taken": 148, "combo": 5, "perfect": 3, "dodged": 4}}
			hud.show_menu("win")
		1290:
			_shot("h8_result")
		1292:
			quit(0)
	return false


func _shot(n: String) -> void:
	if _dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))
