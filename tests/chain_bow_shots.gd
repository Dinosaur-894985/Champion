extends SceneTree
## 사슬낫·활 사진 (눈으로 확인용): 3인칭 몸, 1인칭 서 있기, 활 시위 당기기 / 사슬 던지기, 필살기.
## 실행: godot --fixed-fps 60 -s res://tests/chain_bow_shots.gd -- shots=폴더 [only=bow|kusarigama]

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _dir := ""
var _i := -1
var _list: Array = ["kusarigama", "bow"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_list = [a.substr(5)]
	_next()


func _next() -> void:
	_i += 1
	_frame = 0
	if _game:
		_game.queue_free()
	if _i >= _list.size():
		quit(0)
		return
	var w: String = _list[_i]
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = w
	Game.current_opponent = CharacterBuild.preset("사슬꾼" if w == "kusarigama" else "궁수")
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(_dir.path_join("%s_%s.png" % [_list[_i], n]))


func _process(_d: float) -> bool:
	_frame += 1
	if _game == null or not is_instance_valid(_game):
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	var w: String = _list[_i]
	match _frame:
		3:
			_game.hud.hide_menu()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_game.arena.director.running = false
		40:
			p.controls_enabled = true
			ai.active = false
			ai.sm.go("idle")
			ai.hp = 10000
			ai.max_hp = 10000
			p.global_position = Vector3(0, 0.1, 3.0)
			p.rotation.y = 0.0
			p.head.rotation.x = deg_to_rad(-3)
			ai.global_position = Vector3(0.4, 0.1, -3.0)
			ai.rotation.y = PI - 0.6
			ai.rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
			p.gauge = Weapons.GAUGE_MAX
			p.gauge_changed.emit(p.gauge, Weapons.GAUGE_MAX)
		44:
			var cam := Camera3D.new()
			cam.name = "SideCam"
			_game.add_child(cam)
			cam.global_position = ai.global_position + Vector3(1.9, 1.1, 1.2)
			cam.look_at(ai.global_position + Vector3(0, 1.0, 0))
			cam.current = true
		58:
			_shot("0_body")
		59:
			# AI 가 공격 준비 (활: 시위 당김, 사슬낫: 사슬 던지기 준비)
			ai._dist = 6.0
			ai._attack = "charge" if w == "bow" else "heavy"
			ai.sm.go("windup")
		100:
			_shot("0b_body_attack")
		104:
			ai.sm.go("idle")
			_game.get_node("SideCam").queue_free()
			p.camera.current = true
		115:
			_shot("1_rest")
		117:
			if w == "bow":
				Input.action_press("attack")
				p.attack_pressed("", 0.0)
			else:
				p._request_attack("heavy")
		137:
			if w == "kusarigama":
				_shot("2_chain")
		225:
			if w == "bow":
				_shot("2_draw")
				Input.action_release("attack")
				p.attack_released()
		230:
			if w == "bow":
				_shot("3_arrow")
		260:
			p.try_special()
		_:
			pass
	if _frame > 260 and p.sm.state == "special" and p._sp_phase == "active":
		_game.set_meta("act", int(_game.get_meta("act", 0)) + 1)
		if int(_game.get_meta("act")) == (12 if w == "bow" else 5):
			_shot("4_special")
	if _frame == 360:
		_next()
	return false
