extends SceneTree
## 조명·재질 확인 사진: 경기장마다 (1) 넓게 본 모습 (2) 상대 결투사를 가까이서.
## 실행: godot -s res://tests/render_shots.gd -- shots=폴더 [tag=이름]
## 웹 모양은 --rendering-driver opengl3 를 붙인다.

const GAME := preload("res://scenes/main.tscn")

var _game: Game
var _f := 0
var _dir := ""
var _tag := ""
var _themes := ["a", "b", "c", "d"]   # 맵
var _i := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		if a.begins_with("tag="):
			_tag = a.substr(4)
		if a.begins_with("q="):   # 화질 (클라우드 CPU 그림은 저절로 '낮음'이 된다)
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
		if a.begins_with("maps="):
			_themes = a.substr(5).split(",")
	var me := CharacterBuild.preset("검객")
	Game.test_player_build = me
	Game.record_results = false
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	Game.rounds_override = 1
	_next()


func _next() -> void:
	_i += 1
	_f = 0
	if _game:
		_game.queue_free()
		_game = null
	if _i >= _themes.size():
		quit(0)
		return
	Game.map_choice = _themes[_i]
	Game.next_mode = "duel"
	Game.current_opponent = null
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _game == null:
		return false
	_f += 1
	var p := _game.player
	var d := _game.duelist
	if _f == 3:
		_game.hud.visible = false
		d.active = false
	if _f < 200:
		p.hp = p.max_hp
		d.active = false
	match _f:
		60:
			# 넓게: 경기장 가장자리 높은 곳에서 가운데를 본다
			var cam := Camera3D.new()
			cam.fov = 70
			_game.add_child(cam)
			cam.global_position = _game.arena.place(Vector3(9, 7, 14))
			cam.look_at(_game.arena.place(Vector3(0, 1, -2)))
			cam.current = true
			_game.set_meta("shot_cam", cam)
		80:
			_shot("%s_%s_wide" % [_tag, _themes[_i]])
			print("PRIMS %s %d draws %d" % [_themes[_i], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		85:
			var cam2: Camera3D = _game.get_meta("shot_cam")
			# 상대를 비스듬히 앞에서 (햇빛 쪽 + 그늘 쪽이 다 보이게)
			d.global_position = _game.arena.place(Vector3(0, 0.1, 0))
			var at := d.global_position + Vector3.UP * 1.1
			cam2.global_position = at + _game.arena.place(Vector3(1.6, 0.25, 2.6)) - _game.arena.place(Vector3.ZERO)
			cam2.look_at(at)
			cam2.fov = 50
		110:
			_shot("%s_%s_char" % [_tag, _themes[_i]])
		115:
			_next()
	return false


func _shot(n: String) -> void:
	if _dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))
