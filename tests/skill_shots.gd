extends SceneTree
## 새 특수 스킬 사진 (눈으로 확인용): 캐릭터 만들기 스킬 칸, 질주 모드+표식+방벽(상대), 분신, 시간 감속, 되감기.
## 실행: godot --fixed-fps 60 -s res://tests/skill_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.preset("암살자")
	Game.test_player_build.skills = ["time_slow", "rewind"]
	Game.current_opponent = CharacterBuild.preset("광전사")
	Game.current_opponent.skills = ["sprint", "decoy"]
	Game.current_opponent.weapon = "sword"
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(_dir.path_join("%s.png" % n))


func _cam(at: Vector3, look: Vector3) -> void:
	var cam := _game.get_node_or_null("ShotCam") as Camera3D
	if cam == null:
		cam = Camera3D.new()
		cam.name = "ShotCam"
		_game.add_child(cam)
	cam.global_position = at
	cam.look_at(look)
	cam.current = true


func _process(_d: float) -> bool:
	_frame += 1
	if _game == null:
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	var hud = _game.hud
	match _frame:
		3:
			hud.hide_menu()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_game.arena.director.running = false
		240:
			p.controls_enabled = true
			ai.active = false
			ai.sm.go("idle")
			ai.hp = 10000
			ai.max_hp = 10000
			p.global_position = Vector3(0, 0.1, 3.0)
			p.rotation.y = 0.0
			p.head.rotation.x = deg_to_rad(-3)
			ai.global_position = Vector3(0.6, 0.1, -2.5)
			ai.rotation.y = PI - 0.5
			ai.rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
		241:
			ai.skills.cloak_t = 0.0
			if is_instance_valid(ai.decoy):
				ai.decoy._vanish(false)
			ai.skills.slow_t = 0.0
			p.skills.slow_t = 0.0
			p.skills.marked_t = 0.0
		242:
			# 상대: 질주 모드 + 반사 방벽 + 내가 붙인 표식, 상대가 옆으로 달린다
			ai.skills.sprint_on = true
			ai.skills.barrier_t = 30.0
			ai.skills.set_mark(30.0)
		243, 244, 245, 246, 247, 248, 249, 250, 251, 252, 253, 254, 255, 256, 257, 258, 259, 260, 261, 262:
			ai.global_position += Vector3(-0.12, 0, 0.02)
			ai.velocity = Vector3(-7, 0, 1)
		264:
			_shot("2_foe_sprint_mark_barrier")
		266:
			# 3인칭으로 같은 것
			_cam(ai.global_position + Vector3(2.6, 1.6, 2.4), ai.global_position + Vector3(0, 1.0, 0))
		270:
			_shot("3_foe_side")
		272:
			ai.skills.sprint_on = false
			ai.skills.barrier_t = 0.0
			ai.skills.marked_t = 0.0
			ai.global_position = Vector3(0.6, 0.1, -2.5)
			# 상대가 분신을 남기고 투명해진다
			ai.skills._cd["decoy"] = 0.0
			ai.stamina = ai.max_stamina
			ai._use_decoy()
			ai.skills.cloak_t = 30.0
			ai.sm.go("idle")
			ai.global_position = Vector3(3.0, 0.1, -1.5)
			ai.decoy.life = 30.0
			p.camera.current = true
		280:
			_shot("4_foe_decoy")
		282:
			ai.skills.cloak_t = 0.0
			ai.decoy._vanish(false)
			ai.global_position = Vector3(0.4, 0.1, -2.2)
			p.skills._cd["time_slow"] = 0.0
			p.use_skill("time_slow")
			ai.skills.slow_t = 30.0
		296:
			_shot("5_time_slow")
			print("status: ", hud._haste_label.text.replace("\n", " / "), " vignette=", hud._skill_vignette.modulate)
		298:
			# 되감기 잔상 (지나온 길)
			var path := []
			for i in 10:
				path.append(Vector3(-2.5 + i * 0.5, 0.1, 1.5 - i * 0.15))
			SkillVfx.rewind_end(_game, path[0])
			_cam(Vector3(0, 2.2, 6.5), Vector3(0, 1.0, 0.5))
		304:
			_shot("6_rewind")
			# 벽 뒤에 숨은 표식 붙은 상대
			ai.skills.slow_t = 0.0
			ai.skills.set_mark(30.0)
			p.camera.current = true
			# 사이에 벽을 하나 세운다 (사진용)
			var wall := CSGBox3D.new()
			wall.size = Vector3(3.2, 3.0, 0.4)
			wall.use_collision = true
			wall.collision_layer = 1
			_game.add_child(wall)
			wall.global_position = Vector3(0, 1.5, 0)
			p.global_position = Vector3(0.6, 0.1, 5.0)
			ai.global_position = Vector3(-0.3, 0.1, -3.0)
			var to := ai.global_position - p.global_position
			p.rotation.y = atan2(-to.x, -to.z)
			p.head.rotation.x = 0.0
		345:
			_shot("7_mark_wall")
		350:
			hud.open_build_editor(p.build)
		360:
			hud._editor._desc.text = "질주 모드: " + CharacterBuild.SKILLS.sprint.desc
		364:
			_shot("1_editor")
		370:
			quit(0)
	return false
