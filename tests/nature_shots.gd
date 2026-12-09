extends SceneTree
## 나무·바위·덤불 모델 한 줄 사진 (눈으로 확인용)
## 실행: godot --resolution 960x540 -s res://tests/nature_shots.gd -- shots=폴더 [map=a] [q=high]
const GAME := preload("res://scenes/main.tscn")
const MODELS := ["tree_round_1", "tree_round_2", "tree_maple_1", "tree_maple_2", "tree_maple_3", "pine_1_snow", "pine_2",
		"bush_1", "bush_2", "bush_flowers_1", "bush_flowers_2", "rock_1", "rock_3", "rock_5", "grass_1", "flowers_1"]
var _game: Node
var _frame := 0
var _dir := "/tmp"
var _cam: Camera3D

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("map="):
			Game.map_choice = a.substr(4)
		elif a.begins_with("q="):
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
	if Game.map_choice == "":
		Game.map_choice = "a"
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)

func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 3:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_cam = Camera3D.new()
		_cam.fov = 60
		_game.add_child(_cam)
		var row := Node3D.new()
		_game.add_child(row)
		row.position = Vector3(0, 30, 0)   # 경기장 위 빈 하늘에 한 줄로
		var floor_m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 16)
		floor_m.mesh = pm
		floor_m.material_override = LowPoly.mat(Color(0.8, 0.78, 0.72))
		row.add_child(floor_m)
		var b := Nature.Batch.new(row, {}, true)
		var x := -24.0
		for m in MODELS:
			var h := Nature.height(m)
			var sc := 1.0 if h < 3.0 else 4.0 / h
			b.add(m, Vector3(x, 0, 0), 0.4, sc)
			x += 3.2
		b.done()
		_cam.position = row.position + Vector3(0, 6.0, 24)
		_cam.look_at(row.position + Vector3(0, 1.0, 0))
	if _cam:
		_cam.make_current()
		_game.player.visible = false
	if _frame == 40:
		_shot("nature_row")
	if _frame == 45:
		_cam.position = Vector3(-14, 33.0, 5)
		_cam.look_at(Vector3(-17, 31.2, 0))
	if _frame == 60:
		_shot("nature_close")
	if _frame == 65:
		_cam.position = Vector3(-7.0, 32.2, 6.5)
		_cam.look_at(Vector3(-7.5, 32.0, 0))
	if _frame == 80:
		_shot("nature_pine")
	if _frame == 85:
		quit()
	return false

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))
