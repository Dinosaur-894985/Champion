extends SceneTree
## 상대 고르기 화면 뒤에 까는 맵 사진(assets/ui/maps/<맵>.webp)을 새로 찍는다. 맵 모습이 크게 바뀌면 다시 찍을 것.
## 실행: godot --resolution 2560x1440 -s res://tests/map_bg_shots.gd -- map=a [shots=폴더]
const GAME := preload("res://scenes/main.tscn")
## 맵 → [카메라 위치, 바라볼 곳]. 맵마다 한눈에 알아볼 수 있는 것이 보이는 자리
const SPOTS := {
	"a": [Vector3(1.5, 2.0, 3.5), Vector3(-0.5, 4.4, -7)],
	"b": [Vector3(7, 9.0, 2), Vector3(-2, 7.0, -18)],
	"c": [Vector3(0, 1.7, 7), Vector3(0, 3.0, -6)],
	"d": [Vector3(-6, 3.0, 9), Vector3(-15, 3.5, 3)],
	"e": [Vector3(-24, 6, -58), Vector3(0, -1, -34)],
	"f": [Vector3(-4, 2.4, 10), Vector3(-13, 3.0, 4)],
}
var _game: Game
var _cam: Camera3D
var _frame := 0
var _dir := "res://assets/ui/maps"


func _initialize() -> void:
	Game.map_choice = "a"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("map="):
			Game.map_choice = a.substr(4)
	GameSettings.ensure_loaded()
	GameSettings.quality = "high"
	Game.mix_override = 0
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)
	root.disable_3d = true   # 준비되는 동안은 그리지 않는다 (클라우드 CPU 그림은 큰 화면이 아주 느리다)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_cam = Camera3D.new()
		_cam.fov = 70
		_game.add_child(_cam)
		_cam.global_position = _game.arena.place(SPOTS[Game.map_choice][0])
		_cam.look_at(_game.arena.place(SPOTS[Game.map_choice][1]))
		for d in _game.get_children():
			if d is TrainingDummy:
				d.visible = false
	if _cam:   # 게임이 내 시점으로 되돌리지 못하게 매번
		_game.player.visible = false
		_cam.make_current()
	if _frame == 20:
		root.disable_3d = false
	if _frame == 24:
		_save()
	return false


func _save() -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	root.get_texture().get_image().save_webp(_dir.path_join(Game.map_choice + ".webp"), true, 0.92)
	quit()
