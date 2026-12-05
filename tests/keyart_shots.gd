extends SceneTree
## 스팀 상점 그림(캡슐)용 바탕 그림: 두 결투사가 맞부딪히는 순간을 낮은 곳에서 올려다본다.
## 실행: xvfb-run -a -s "-screen 0 3840x2160x24" godot --resolution 2560x1440 -s res://tests/keyart_shots.gd \
##        -- out=/tmp/keyart.png res=2560x1440 frame=wide|tall|hero map=a
## 글자(로고)는 넣지 않는다. 로고는 나중에 겹친다 (tools/trailer/)

const GAME := preload("res://scenes/main.tscn")

var _out := "/tmp/keyart.png"
var _res := Vector2i(2560, 1440)
var _frame_kind := "wide"
var _game: Node
var _f := 0
var _cam: Camera3D
var _rigs: Array[BodyRig] = []


func _initialize() -> void:
	Game.map_choice = "a"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
		elif a.begins_with("res="):
			var r := a.substr(4).split("x")
			_res = Vector2i(int(r[0]), int(r[1]))
		elif a.begins_with("frame="):
			_frame_kind = a.substr(6)
		elif a.begins_with("map="):
			Game.map_choice = a.substr(4)
	GameSettings.ensure_loaded()
	GameSettings.resolution = _res
	GameSettings.window_mode = "windowed"
	GameSettings.quality = "ultra"
	Game.mix_override = 0
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)


func _spawn(b: CharacterBuild, at: Vector3, yaw: float) -> BodyRig:
	var h := Node3D.new()
	_game.add_child(h)
	h.global_position = _game.arena.place(at)
	h.rotation.y = _game.arena.yaw(0.0) + yaw
	var r := BodyRig.new()
	r.build = b
	r.weapon = b.weapon
	h.add_child(r)
	return r


func _process(_d: float) -> bool:
	_f += 1
	if _f == 3:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_game.player.visible = false
		_game.player._weapon_root.visible = false
		var hero := CharacterBuild.new()
		hero.weapon = "sword"
		hero.color = 0
		hero.wear_set("guard")
		hero.parts["back"] = "cape"
		hero.parts["head"] = "visor"
		var rival := CharacterBuild.new()
		rival.weapon = "greatsword"
		rival.color = 1
		rival.skin = 2
		rival.wear_set("mech")
		rival.parts["back"] = "tails"
		rival.parts["head"] = "fox"
		# 서로 마주 본다: 왼쪽(영웅)은 오른쪽을, 오른쪽(맞수)은 왼쪽을
		_rigs.append(_spawn(hero, Vector3(-0.95, 0.1, 0.0), -PI / 2))
		_rigs.append(_spawn(rival, Vector3(0.95, 0.1, 0.0), PI / 2))
		var m1 := Weapons.move("sword", "slash1")
		var m2 := Weapons.move("greatsword", "heavy")
		_rigs[0].set_pose(m1.body.strike, 60.0, str(m1.get("hand", "")))
		_rigs[1].set_pose(m2.body.windup if m2.body.has("windup") else m2.body.strike, 60.0, str(m2.get("hand", "")))
		_cam = Camera3D.new()
		_game.add_child(_cam)
	if _f > 3:
		for d in _game.get_children():
			if d is TrainingDummy or d is Duelist:
				d.visible = false
		for r in _rigs:
			r.animate(1.0 / 60.0, Vector3.ZERO)
		var a: Arena = _game.arena
		_cam.make_current()
		match _frame_kind:
			"tall":
				_cam.fov = 62
				_cam.global_position = a.place(Vector3(0.5, 0.5, 4.0))
				_cam.look_at(a.place(Vector3(0.0, 2.3, 0.0)))
			"hero":
				_cam.fov = 34
				_cam.global_position = a.place(Vector3(0.2, 0.75, 6.4))
				_cam.look_at(a.place(Vector3(-1.9, 1.6, 0.0)))
			_:
				_cam.fov = 46
				_cam.global_position = a.place(Vector3(0.4, 0.6, 4.8))
				_cam.look_at(a.place(Vector3(-1.3, 1.45, 0.0)))
	if _f == 26:
		var mid := (_rigs[0].global_position + _rigs[1].global_position) * 0.5 + Vector3.UP * 1.5
		Fx.sparks(_game, mid, Vector3.UP, 10)
		Fx.sparks(_game, mid, Vector3.UP, 8, Color(0.7, 0.9, 1.0))
	if _f == 29:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out)
		quit()
	return false
