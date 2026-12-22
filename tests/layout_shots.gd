extends SceneTree
## 배치(A/B/C) 사진: 높은 곳에서 내려다본 모습 + 결투하는 눈높이 + 가까이.
## 실행: godot --resolution 960x540 -s res://tests/layout_shots.gd -- shots=폴더 map=b [mix=번호] [q=high] [at=초]
## 사진 이름: map_<맵>_<번호>.png
const GAME := preload("res://scenes/main.tscn")
## [이름, 카메라 위치, 바라볼 곳] (하늘 경기장 기준, 정원은 돌린다)
const SPOTS := {
	"a": [["0_warm", Vector3(0, 21, 27), Vector3(0, 0, -2)], ["2_eye", Vector3(0, 1.7, 9), Vector3(0, 3.0, -6)],
		["3_close", Vector3(-3, 2.2, 3), Vector3(-7, 3.5, 7)], ["4_side", Vector3(10, 2.0, 12), Vector3(-6, 2.0, -12)], ["1_over", Vector3(0, 21, 27), Vector3(0, 0, -2)],
		["5_house", Vector3(-6.5, 2.2, -3.5), Vector3(-12, 2.0, 0)], ["6_gallery", Vector3(3, 2.0, -7.5), Vector3(-1, 1.6, -13)],
		["7_shrine", Vector3(4.5, 2.2, 19.5), Vector3(0, 1.4, 26)], ["8_plaque", Vector3(-2.0, 3.2, 8.5), Vector3(-7, 4.2, 7)],
		["9_motion", Vector3(9, 9.5, 17), Vector3(-6, 8.0, -3)], ["10_draft", Vector3(-10, 4.5, 16), Vector3(-20, 6.5, 6)]],
	"b": [["0_warm", Vector3(0, 21, 27), Vector3(0, 0, -2)], ["2_eye", Vector3(0, 1.7, 5), Vector3(0, 4.0, -10)],
		["3_close", Vector3(5, 2.2, 3), Vector3(0, 4.0, 10)], ["4_side", Vector3(6, 2.0, -4), Vector3(13.5, 2.0, -13.5)], ["1_over", Vector3(0, 21, 27), Vector3(0, 0, -2)],
		["5_crane", Vector3(7, 9.0, 2), Vector3(-2, 7.0, -18)], ["6_belt", Vector3(-20.5, 2.4, -17.5), Vector3(-24.5, 0.6, -5)], ["6b_belt", Vector3(-24.5, 8, -9.7), Vector3(-24.5, 0, -9.6)], ["6c_belt", Vector3(24.5, 8, 9.7), Vector3(24.5, 0, 9.6)],
		["7_office", Vector3(-6.5, 2.0, 7.5), Vector3(-13.5, 2.0, 13.5)]],
	"c": [["0_warm", Vector3(0, 21, 27), Vector3(0, 0, -2)], ["2_eye", Vector3(0, 1.7, 7), Vector3(0, 3.0, -6)],
		["3_close", Vector3(-3, 2.0, 5), Vector3(-7.5, 2.5, 0)], ["4_side", Vector3(4, 2.0, -4), Vector3(-12.5, 2.5, -12.5)], ["1_over", Vector3(0, 21, 27), Vector3(0, 0, -2)],
		["5_swing", Vector3(6, 5.0, -11), Vector3(0, 5.5, -24)], ["6_tree", Vector3(0, 7.0, 4), Vector3(0, 9.0, -30)],
		["7_mushroom", Vector3(-11, 3.0, -21), Vector3(-16, 1.2, -16.5)], ["8_ruin", Vector3(3, 2.0, -7.5), Vector3(-1, 1.6, -13)]],
	"d": [["0_warm", Vector3(0, 21, 27), Vector3(0, 0, -2)], ["2_steps", Vector3(-5, 2.2, -6), Vector3(-6.5, 3.0, -14)],
		["3_altar", Vector3(6, 7.5, -7), Vector3(-1, 4.5, -14)], ["4_ice", Vector3(1, 2.0, 1), Vector3(6.5, 0, 7.5)], ["1_over", Vector3(0, 21, 27), Vector3(0, 0, -2)],
		["5_hall", Vector3(-6, 3.0, 9), Vector3(-15, 3.5, 3)], ["6_lantern", Vector3(1, 7.0, -1), Vector3(9.5, 2.0, -9.5)],
		["7_bell", Vector3(-12, 2.5, -12), Vector3(-19, 4.0, -19)], ["8_lamp", Vector3(-13, 5.0, -6), Vector3(-20, 2.5, 2)]],
	"e": [["0_warm", Vector3(16, 15, 30), Vector3(0, 0, -6)], ["1_over", Vector3(16, 15, 30), Vector3(0, 0, -6)],
		["2_eye", Vector3(0, 1.7, 8), Vector3(0, 2.0, -20)], ["3_close", Vector3(1.5, 2.0, 2), Vector3(-5, 2.4, -3.4)],
		["4_cabin", Vector3(-1.5, 2.0, -12.5), Vector3(4.6, 2.0, -22)], ["5_tank", Vector3(1, 2.2, -18), Vector3(-5, 3, -24)],
		["6_side", Vector3(-6, 2.0, 6), Vector3(-13, 0, -8)], ["7_front", Vector3(-24, 6, -58), Vector3(0, -1, -34)],
		["7b_mouth", Vector3(-3, 6.5, 24), Vector3(0, 2, -60)], ["8_far", Vector3(-46, 10, 26), Vector3(0, -4, -6)], ["9_gap", Vector3(-3, 3.0, -8.5), Vector3(3, -2, -13)]],
	"f": [["0_warm", Vector3(0, 21, 27), Vector3(0, 0, -2)], ["1_over", Vector3(0, 21, 27), Vector3(0, 0, -2)],
		["2_eye", Vector3(0, 1.7, 9), Vector3(0, 5.0, -10)], ["3_gears", Vector3(-4, 2.4, 10), Vector3(-13, 3.0, 4)],
		["4_wheel", Vector3(3, 3.2, -4), Vector3(9.6, 5.0, -14.6)], ["5_hand", Vector3(-3, 8.2, 11), Vector3(3, 6.0, -4)],
		["6_edge", Vector3(22, 5, 25), Vector3(-6, 6, -10)], ["7_case", Vector3(-13, 2.2, 16), Vector3(-20, 3, 11)],
		["8_up", Vector3(7, 1.7, 7), Vector3(-4, 14, -12)], ["9_out", Vector3(34, 14, 40), Vector3(0, 0, 0)]],
}
var _game: Node
var _frame := 0
var _dir := "/tmp"
var _i := 0
var _cam: Camera3D
var _tag := ""
var _at := -1.0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("map="):
			Game.map_choice = a.substr(4)
		elif a.begins_with("at="):
			_at = float(a.substr(3))
		elif a.begins_with("mix="):
			Game.mix_override = int(a.substr(4))
		elif a.begins_with("q="):   # 화질 (클라우드 CPU 그림은 저절로 '낮음'이 된다)
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
	if Game.map_choice == "":
		Game.map_choice = "a"
	_tag = "map_%s" % Game.map_choice
	if Game.mix_override > 0:
		_tag += "_mix%d" % Game.mix_override
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)
func _process(_delta: float) -> bool:
	_frame += 1
	var spots: Array = SPOTS[_game.arena.layout]
	if _frame == 3:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_cam = Camera3D.new()
		_cam.fov = 70
		_game.add_child(_cam)
		_cam.make_current()
		for d in _game.get_children():
			if d is TrainingDummy: d.visible = false
	if _cam:
		_game.player.visible = false
		_cam.make_current()
		if _at >= 0.0:   # 움직이는 장치를 정한 때로 맞춘다 (E 맵 신호판·터널, F 맵 종)
			if _game.arena.rail:
				_game.arena.rail.force = true
				_game.arena.rail._t = _at
			if _game.arena.clock:
				_game.arena.clock._t = _at
	if _frame > 20 and _frame % 15 == 0:
		if _i >= spots.size():
			quit()
			return false
		var s: Array = spots[_i]
		_cam.global_position = _game.arena.place(s[1])
		_cam.look_at(_game.arena.place(s[2]))
	if _frame > 20 and _frame % 15 == 12 and _i < spots.size():
		_save("%s_%s" % [_tag, spots[_i][0]])
		_i += 1
	return false
func _save(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(shot_name + ".png"))
