extends SceneTree
## 활 시위 당기는 3인칭 몸 자세 사진 (눈으로 확인용, 2026-12-06): 옆·뒤·앞에서, 당기는 중과 끝까지 당긴 때.
## 실행: xvfb-run godot --fixed-fps 60 --resolution 600x600 -s res://tests/bow_body_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _dir := ""
var _cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_dir)
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = "bow"
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(_dir.path_join("%s.png" % n))


func _view(ai: Duelist, off: Vector3) -> void:
	var b := ai.global_basis
	_cam.global_position = ai.global_position + b * off
	_cam.look_at(ai.global_position + Vector3(0, 1.15, 0))


func _process(_d: float) -> bool:
	_frame += 1
	if _game == null:
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if _frame > 60 and _frame < 117:
		# 쉬고 있는 AI 는 준비 동작을 돌리지 않으니 시위 당기기를 직접 넣는다 (Duelist._windup_update 와 같게)
		var k := clampf(float(_frame - 60) / 40.0, 0.0, 1.0)
		ai.rig.bow_draw = k
		Weapons.set_bow_draw(ai.rig.bow_model, k)
	match _frame:
		3:
			_game.hud.hide_menu()
			_game.hud.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_game.arena.director.running = false
		40:
			ai.active = false
			ai.sm.go("idle")
			p.global_position = Vector3(0, 0.1, 8.0)
			ai.global_position = Vector3(0, 0.1, -3.0)
			ai.rotation.y = 0.0
			ai.rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
			_cam = Camera3D.new()
			_game.add_child(_cam)
			_cam.current = true
			_view(ai, Vector3(2.6, 1.3, 0.0))
		60:
			_shot("0_stand_side")
		75:
			_shot("1_drawing_side")
		110:
			_shot("2_full_side")

		111:
			_view(ai, Vector3(0.9, 1.4, 2.6))
		113:
			_shot("3_full_back")
		114:
			_view(ai, Vector3(-1.2, 1.3, -2.4))
		116:
			_shot("4_full_front")
		118:
			quit(0)
	return false
