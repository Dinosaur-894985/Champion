extends SceneTree
## 승리 연출과 전적 점검:
##  1) 이긴 판: 느린 화면 + 상대를 비추는 카메라 → "승리!" → 결과 화면(이번 판 숫자, 무기 전적, 연승)
##  2) 진 판: 느린 화면 → 결과 화면, 연승이 끊긴다
##  3) 전적 화면: 무기별·난이도별 줄
##  4) 3판 2선승: 첫 라운드를 이기면 점수 1:0 으로 다음 라운드가 열리고, 두 번 이기면 경기 승리 (전적엔 경기 하나)
## 실행: godot --headless --fixed-fps 60 -s res://tests/result_test.gd
## 사진: -- shots=폴더 (화면이 있는 환경에서)

const GAME := preload("res://scenes/main.tscn")

var _fail := []
var _game: Game
var _f := 0
var _part := 0
var _backup := ""
var _dir := ""
var _v := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	# 내 컴퓨터에서 돌려도 원래 기록이 남도록 잠깐 비켜 둔다
	if FileAccess.file_exists(Progress.PATH):
		_backup = FileAccess.get_file_as_string(Progress.PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	var b := CharacterBuild.preset("검객")
	b.weapon = "spear"
	Game.test_player_build = b
	Game.difficulty = "hard"
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	Game.rounds_override = 1   # 1~2부: 단판
	_next()


func _check(name: String, ok: bool, info := "") -> void:
	print("RESULT %-30s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _shot(n: String) -> void:
	if _dir != "":
		root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))


func _next() -> void:
	_part += 1
	_f = 0
	if _game:
		_game.queue_free()
		_game = null
	if _part == 3:
		# 진짜 흐름처럼 게임을 '지금 장면'으로 띄워야 라운드 사이에 다시 불러온다
		Engine.time_scale = 1.0
		paused = false
		Game.rounds_override = 2
		Game.reset_match()
		Game.next_mode = "duel"
		Game.current_opponent = null
		change_scene_to_packed(GAME)
		return
	if _part > 3:
		_finish()
		return
	Engine.time_scale = 1.0
	paused = false
	Game.reset_match()
	Game.next_mode = "duel"
	Game.current_opponent = null
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _part == 3:
		return _match_process()
	if _game == null:
		return false
	_f += 1
	var p := _game.player
	var d := _game.duelist
	if _f == 300:
		# 숫자 세기(나 VS 상대 + 3·2·1)가 끝나고 몇 대 주고받은 셈 치기
		# 어려움 상대는 받는 피해가 줄어든다 (Duelist.DIFFICULTY.hard.taken) → 30 을 때려도 21 쯤
		d.take_hit({"damage": 30, "react": "flinch", "guard": "normal", "dir": "side"}, Vector3.FORWARD, p)
		p._take_damage(12, Vector3.BACK)
		if _part == 1:
			d.hp = 1
			d.take_hit({"damage": 40, "react": "stagger", "guard": "normal", "dir": "side"}, Vector3.FORWARD, p)
		else:
			p._take_damage(500, Vector3.BACK)
	if _f == 315:
		_v.slow = Engine.time_scale
		_v.cam = _game._cine_cam != null and _game._cine_cam.current
		_v.bars = _game.hud._bars.size() == 2 and not _game.hud._crosshair.visible
	if _f == 340:
		_shot("result%d_cine" % _part)
	if _f == 660:
		var won := _part == 1
		var h := _game.hud
		_check("%s: 느린 화면" % ("승리" if won else "패배"), float(_v.slow) < 0.5, "time_scale=%.2f" % _v.slow)
		_check("%s: 검은 띠 + 막대 숨김" % ("승리" if won else "패배"), _v.bars)
		if won:
			_check("승리: 상대를 비추는 카메라", _v.cam)
		_check("%s: 결과 화면" % ("승리" if won else "패배"), h._menu_kind == ("win" if won else "lose") and Engine.time_scale == 1.0, h._menu_kind)
		var st: Dictionary = h.result.get("stats", {})
		_check("%s: 이번 판 숫자" % ("승리" if won else "패배"), int(st.get("dealt", 0)) >= 20 and int(st.get("taken", 0)) >= 12
			and float(h.result.get("time", 0.0)) > 0.5, str(st))
		var r := Records.load_all()
		if won:
			_check("승리: 전적 저장", r.weapons.get("spear", []) == [1, 0] and r.diffs.get("hard", []) == [1, 0]
				and r.streak == 1 and float(r.fastest.get("hard", 0.0)) > 0.0, str(r))
		else:
			_check("패배: 전적 저장, 연승 끊김", r.weapons.get("spear", []) == [1, 1] and r.streak == 0 and r.best_streak == 1, str(r))
			h.show_menu("records")
			_check("전적 화면", h._menu_kind == "records" and h._menu_title.text == "전적")
		_shot("result%d_menu" % _part)
	if _part == 2:
		_records_scroll()
	if _f == (710 if _part == 2 else 670):
		_next()
	return false


## 전적 줄이 화면보다 길어도 제목과 '뒤로'가 화면 안에 있고, 마우스 휠로 맨 아래까지 내려간다
func _records_scroll() -> void:
	if _f == 661:
		root.size = Vector2i(1600, 900)   # 화면 없이 돌리면 창이 정사각형이라 실제 화면 비율로 맞춘다
	if _f < 662 or _f > 700:
		return
	var h := _game.hud
	var sc := h._menu_buttons.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	if _f == 680:
		_shot("result3_records")
		var view := root.get_visible_rect()
		var back := h._menu_buttons.get_child(-1) as Control
		_check("전적: 제목과 뒤로 버튼이 화면 안", view.encloses(h._menu_title.get_global_rect()) and view.encloses(back.get_global_rect()),
			"%s %s" % [h._menu_title.get_global_rect(), back.get_global_rect()])
	if _f > 680 and _f < 698:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN
			e.pressed = down
			e.position = sc.get_global_rect().get_center()
			e.global_position = e.position
			root.push_input(e, true)
	if _f == 700:
		var bar := sc.get_v_scroll_bar()
		_check("전적: 휠로 맨 아래까지", sc.scroll_vertical > 0 and sc.scroll_vertical >= int(bar.max_value - bar.page) - 1,
			"%d / %d" % [sc.scroll_vertical, int(bar.max_value - bar.page)])
		_shot("result3_records_bottom")


## 4부: 3판 2선승. 라운드마다 장면이 새로 불러와지니 current_scene 을 본다
var _round_seen := 0


func _match_process() -> bool:
	var g := current_scene as Game
	if g == null or not g.is_node_ready():
		return false
	_f += 1
	if _v.has("home_f"):
		if _f - int(_v.home_f) == 30:
			_check("3판: 처음 화면으로 가면 점수 지움", Game.match_wins == [0, 0] and Game.match_round == 1
				and g.hud.menu_kind() == "start", "%s %s" % [Game.match_wins, g.hud.menu_kind()])
			_part += 1
			_finish()
		return false
	if g.duelist == null:
		return false
	var key: int = Game.match_round
	if key != _round_seen:
		_round_seen = key
		_v["start_%d" % key] = _f
	var t: int = _f - int(_v["start_%d" % key])
	if t == 250:
		if key == 1:
			_shot("result4_hud")
		g.duelist.hp = 1
		g.duelist.take_hit({"damage": 40, "react": "stagger", "guard": "normal", "dir": "side"}, Vector3.FORWARD, g.player)
	if key == 1 and t > 250 and g._pose_target != null and not _v.has("round_pose"):
		_v.round_pose = 0
	if key == 1 and int(_v.get("round_pose", -1)) >= 0:
		_v.round_pose += 1
		if _v.round_pose == 10:
			g.player._ult_cleanup()   # 필살기로 이기면 승리 포즈 도중에 필살기가 끝나며 무기를 다시 켠다
		if _v.round_pose == 20:
			var cam := g.get_viewport().get_camera_3d()
			var chest: Vector3 = g.player.global_position + Vector3.UP * 1.1
			_check("3판: 라운드 승리에도 내 모습이 화면에", g._pose_rig != null and g._pose_rig.is_visible_in_tree()
				and cam == g._cine_cam and cam.is_position_in_frustum(chest) and cam.global_position.distance_to(chest) > 1.0,
				"거리 %.1f" % cam.global_position.distance_to(chest))
			var left := g.player.camera.get_children().filter(func(c): return c is Node3D and c.is_visible_in_tree())
			_check("3판: 1인칭 무기·팔은 숨김 (필살기가 끝나도)", left.is_empty(), str(left))
			_v.round_pose_ok = true
			_shot("result4_round_pose")
	if key == 1 and t == 330:
		_check("3판: 첫 라운드 뒤엔 결과 화면 안 뜸", g.hud._menu_kind == "", g.hud._menu_kind)
	if key == 2 and t == 5:
		_check("3판: 라운드 승리 포즈가 나왔음", _v.has("round_pose_ok"))
		_check("3판: 다음 라운드 1:0", Game.match_wins == [1, 0] and g.hud._board.wins == [1, 0], str(Game.match_wins))
		var r0 := Records.load_all()
		_check("3판: 라운드만으론 전적 안 늘어남", r0.weapons.get("spear", []) == [1, 1], str(r0.weapons))
	if key == 2 and t == 90:
		_shot("result4_round2")
	if key == 2 and t == 560:
		var h = g.hud
		_check("3판: 두 번 이기면 경기 승리", h._menu_kind == "win" and Game.match_wins == [2, 0], "%s %s" % [h._menu_kind, Game.match_wins])
		_check("3판: 결과에 경기 점수", "2 : 0" in h._menu_sub.text, h._menu_sub.text)
		var r := Records.load_all()
		_check("3판: 전적엔 경기 하나", r.weapons.get("spear", []) == [2, 1], str(r.weapons))
		_check("3판: 처음 화면 버튼", h._home_button.visible)
		_shot("result4_menu")
	if key == 2 and t == 570:
		var h2 = g.hud
		_v.home_f = _f
		h2.menu_choice.emit("home")
	return false


func _finish() -> void:
	Engine.time_scale = 1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	if _backup != "":
		var f := FileAccess.open(Progress.PATH, FileAccess.WRITE)
		f.store_string(_backup)
		f.close()
	print("RESULTS => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
