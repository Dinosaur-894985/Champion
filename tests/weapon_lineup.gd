extends SceneTree
## 무기 모델 한 줄 사진 (눈으로 확인용). 맵 빛·하늘 앞에 무기를 나란히 세운다.
## 실행: godot --resolution 1280x720 -s res://tests/weapon_lineup.gd -- shots=폴더 [q=high] [close=1]
## close=1 이면 무기마다 가까이 한 장씩 더 찍는다 (weapon_<이름>.png)
const GAME := preload("res://scenes/main.tscn")
const LIST := ["sword", "greatsword", "daggers", "spear", "staff", "hammer", "kusarigama", "bow", "pistol", "magic", "shuriken", "shield", "scythe", "fan"]
var _game: Node
var _frame := 0
var _dir := "/tmp"
var _cam: Camera3D
var _close := false
var _stand: Node3D
var _i := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("q="):
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
		elif a == "close=1":
			_close = true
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
		_cam.fov = 40
		_game.add_child(_cam)
		_stand = Node3D.new()
		_stand.position = Vector3(0, 30, 0)   # 하늘 높이 (맵 구조물에 가리지 않게)
		_game.add_child(_stand)
		for i in LIST.size():
			var holder := Node3D.new()
			holder.position = Vector3((i - (LIST.size() - 1) * 0.5) * 0.36, 0, 0)
			_stand.add_child(holder)
			var w: String = LIST[i]
			var m := Weapons.build_model(holder, w, false, {"accent": Color(0.08, 0.55, 0.56)})
			var r: Node3D = m.root
			# 길이에 맞춰 위아래 가운데로
			var top := float(m.len) + 0.2
			r.position.y = -top * 0.5 + (0.6 if w in ["staff"] else 0.0)
			if w in ["pistol"]:
				r.rotation_degrees = Vector3(0, 90, 0)
				r.scale = Vector3.ONE * 1.6
			elif w in ["shuriken", "daggers", "kusarigama"]:
				r.scale = Vector3.ONE * 1.4
			elif w in ["bow"]:
				r.rotation_degrees = Vector3(0, 90, 0)
	if _cam:
		_game.player.visible = false
		_cam.make_current()
	if _frame == 4:
		_cam.global_position = _stand.global_position + Vector3(0, 0.1, 4.6)
		_cam.look_at(_stand.global_position + Vector3(0, 0.1, 0))
	if _frame == 30:
		_save("lineup")
		if not _close:
			quit()
	if _close and _frame > 30 and _frame % 6 == 0:
		_i += 1
		if _i >= LIST.size():
			quit()
			return false
		var h: Node3D = _stand.get_child(_i)
		for k in _stand.get_child_count():
			(_stand.get_child(k) as Node3D).visible = k == _i
		var big: bool = LIST[_i] in ["spear", "staff", "greatsword", "hammer", "magic", "bow", "scythe"]
		var aim := h.global_position + Vector3(0, 0.05, 0)
		_cam.global_position = aim + Vector3(0.35, 0.25, 2.9 if big else 1.3)
		_cam.look_at(aim)
	if _close and _frame > 30 and _frame % 6 == 4 and _i >= 0 and _i < LIST.size():
		_save("weapon_" + LIST[_i])
	return false


func _save(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))
