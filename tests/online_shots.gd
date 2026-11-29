extends SceneTree
## 친구와 대결 화면 사진 (눈으로 확인용): 처음 화면 버튼, 친구와 대결, 방 코드 기다리기.
## 실행: godot -s res://tests/online_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Game
var _f := 0
var _dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	var me := CharacterBuild.preset("검객")
	me.name = "오이지"
	Game.test_player_build = me
	Game.record_results = false
	Game.next_mode = ""
	NetRoom.server_url = "ws://127.0.0.1:1/peerjs"   # 사진만 찍는다: 어디에도 붙지 않게
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	var hud = _game.hud
	match _f:
		40:
			_shot("o1_start")
		45:
			hud.show_menu("online")
		55:
			_shot("o2_online")
		60:
			hud.show_menu("online_wait")
			Net.link().room_code = "K7QXM"
			Net.link().status = "친구를 기다리는 중"
		70:
			_shot("o3_wait")
		75:
			return true
	return false


func _shot(name: String) -> void:
	if _dir == "":
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, name])
