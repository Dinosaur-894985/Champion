extends SceneTree
## 연습장 전용 맵 사진: 위에서 본 모습, 시작 자리 눈높이, 구역 넷, 에임 연습(맵 D).
## 실행: godot --resolution 1280x720 -s res://tests/practice_shots.gd -- shots=폴더
const GAME := preload("res://scenes/main.tscn")
## [이름, 카메라 위치, 바라볼 곳]
const SPOTS := [
	["0_warm", Vector3(-6, 72, 86), Vector3(0, 0, 0)],
	["1_over", Vector3(-6, 72, 86), Vector3(0, 0, 0)],
	["2_start", Vector3(0, 1.7, 9.5), Vector3(0, 4.5, -8)],
	["3_dummies", Vector3(-7.5, 2.4, 6.5), Vector3(-12, 1.3, 17)],
	["4_aim", Vector3(9, 2.4, -1.5), Vector3(15, 2.0, -20)],
	["5_skill", Vector3(-5, 4.0, -13), Vector3(-15, 3.0, -27)],
	["6_spar", Vector3(9, 4.5, 9), Vector3(21, 0.8, 21)],
	["7_tower", Vector3(-10, 9.5, -8), Vector3(0, 7.0, 3)],
	["8_village", Vector3(-36, 5.0, -38), Vector3(-50, 3.0, -14)],
	["9_outpost", Vector3(38, 5.0, 2), Vector3(51, 4.0, -18)],
	["10_range", Vector3(15, 2.6, -11), Vector3(18, 2.0, -50)],
	["11_lookout", Vector3(-8, 3.0, -38), Vector3(-22, 4.0, -50)],
	["12_south", Vector3(0, 4.0, 34), Vector3(0, 4.0, 52)],
]
var _game: Game
var _frame := 0
var _dir := "/tmp"
var _i := 0
var _cam: Camera3D
var _phase := 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	Game.test_practice_map = true
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_frame += 1
	if _phase == 1:
		_practice()
	else:
		_aim()
	return false


func _setup_cam() -> void:
	_game.hud.hide_menu()
	_game.hud.visible = false
	_cam = Camera3D.new()
	_cam.fov = 70
	_cam.far = 900
	_game.add_child(_cam)
	_cam.make_current()


func _practice() -> void:
	if _frame == 3:
		_setup_cam()
	if _cam:
		_game.player.visible = false
		_cam.make_current()
	if _frame > 30 and _frame % 20 == 0:
		if _i >= SPOTS.size():
			_next_phase()
			return
		var s: Array = SPOTS[_i]
		_cam.global_position = s[1]
		_cam.look_at(s[2])
	if _frame > 30 and _frame % 20 == 11 and _i < SPOTS.size():
		if SPOTS[_i][0] == "3_dummies":
			# 허수아비를 쳐서 피해 숫자를 띄운다
			var k := 0
			for c in _game.practice_ground.get_children():
				if c is TrainingDummy and (c as Node3D).global_position.z > 12 and (c as Node3D).global_position.z < 21 and (c as Node3D).global_position.x < -6:
					c.take_hit({"damage": [14, 22, 9, 31, 58][k % 5], "react": "stagger" if k == 4 else "normal"}, Vector3(0, 0, 1))
					k += 1
	if _frame > 30 and _frame % 20 == 14 and _i < SPOTS.size():
		if _i > 0:
			_save("practice_%s" % SPOTS[_i][0])
		_i += 1


func _next_phase() -> void:
	_phase = 2
	_frame = 0
	_cam = null
	_game.queue_free()
	Game.next_mode = "aim"
	Game.aim_map = "d"
	_game = GAME.instantiate()
	root.add_child(_game)


func _aim() -> void:
	if _frame == 3:
		_game.hud.hide_menu()
	if _frame == 190:
		# 표적이 생긴 쪽을 본다
		var t: Node3D = _game.aim._alive[0]
		var p := _game.player
		var to := t.global_position - p.global_position
		p.rotation.y = atan2(-to.x, -to.z)
		p.head.rotation.x = clampf(atan2(to.y - 1.5, Vector2(to.x, to.z).length()), -0.6, 0.6)
	if _frame == 215:
		_save("aim_d")
	if _frame == 225:
		quit()


func _save(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(shot_name + ".png"))
