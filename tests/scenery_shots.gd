extends SceneTree
## 풍경 사진 (나무·바위·덤불 확인용): 경기장 가장자리에서 바깥 풍경 + 화분 가까이
## 실행: godot --resolution 960x540 -s res://tests/layout_shots.gd -- shots=폴더 map=b [mix=번호] [q=high]
## 사진 이름: map_<맵>_<번호>.png
const GAME := preload("res://scenes/main.tscn")
## [이름, 카메라 위치, 바라볼 곳] (하늘 경기장 기준, 정원은 돌린다)
const SPOTS := {
	"a": [["warm", Vector3(0, 16, 34), Vector3(0, -14, 80)], ["far", Vector3(-14, 7, 10), Vector3(-60, 14, -110)], ["far2", Vector3(6, 6, 0), Vector3(120, 16, 30)], ["close", Vector3(4, 2.2, 13), Vector3(0, 1.2, 0)], ["out", Vector3(0, 16, 34), Vector3(0, -14, 80)], ["out2", Vector3(-34, 14, 4), Vector3(-80, -16, 24)],
		["planter", Vector3(16.8, 2.6, -16.0), Vector3(19.5, 0.9, -19.5)], ["island", Vector3(10, 8, 22), Vector3(32, 2, 40)]],
	"b": [["warm", Vector3(0, 16, 34), Vector3(0, -14, 80)], ["far", Vector3(0, 6, -6), Vector3(0, 16, -120)], ["far2", Vector3(6, 6, 0), Vector3(120, 16, 30)], ["close", Vector3(4, 2.2, 13), Vector3(0, 1.2, 0)], ["out", Vector3(0, 16, 34), Vector3(0, -14, 80)], ["planter", Vector3(16.8, 2.6, -16.0), Vector3(19.5, 0.9, -19.5)]],
	"c": [["warm", Vector3(0, 14, 32), Vector3(0, -8, 80)], ["far", Vector3(0, 6, -6), Vector3(0, 16, -120)], ["far2", Vector3(6, 6, 0), Vector3(120, 16, 30)], ["close", Vector3(4, 2.2, 13), Vector3(0, 1.2, 0)], ["out", Vector3(0, 14, 32), Vector3(0, -8, 80)], ["planter", Vector3(-1.2, 2.3, -3.6), Vector3(-3.5, 0.8, -6.5)], ["up", Vector3(8, 4, 16), Vector3(30, 10, 40)]],
	"p": [["warm", Vector3(0, 14, 30), Vector3(0, 0, 80)], ["far", Vector3(0, 6, -6), Vector3(0, 16, -120)], ["far2", Vector3(6, 6, 0), Vector3(120, 16, 30)], ["out", Vector3(0, 14, 30), Vector3(0, 0, 80)], ["out2", Vector3(-28, 10, 0), Vector3(-80, 4, 10)]],
	"d": [["warm", Vector3(0, 14, 32), Vector3(0, -2, 80)], ["far", Vector3(0, 6, -6), Vector3(0, 16, -120)], ["far2", Vector3(6, 6, 0), Vector3(120, 16, 30)], ["close", Vector3(4, 2.2, 13), Vector3(0, 1.2, 0)], ["out", Vector3(0, 14, 32), Vector3(0, -2, 80)], ["out2", Vector3(-32, 14, 4), Vector3(-80, 0, 24)]],
}
var _game: Node
var _frame := 0
var _dir := "/tmp"
var _i := 0
var _cam: Camera3D
var _tag := ""
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("map="):
			Game.map_choice = a.substr(4)
		elif a.begins_with("mix="):
			Game.mix_override = int(a.substr(4))
		elif a.begins_with("practice=1"):   # 연습장 전용 맵 (협곡 훈련장)
			Game.test_practice_map = true
		elif a.begins_with("q="):   # 화질 (클라우드 CPU 그림은 저절로 '낮음'이 된다)
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
	if Game.map_choice == "":
		Game.map_choice = "a"
	_tag = "scene_%s" % ("p" if Game.test_practice_map else Game.map_choice)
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
