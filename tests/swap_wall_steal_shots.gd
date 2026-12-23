extends SceneTree
## 자리 바꾸기·벽 세우기·스킬 훔치기 사진.
## 실행: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##        godot --fixed-fps 60 --resolution 1600x900 -s res://tests/swap_wall_steal_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _dir := "user://swap_wall_steal"
var _cam: Camera3D


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_dir)
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = "sword"
	Game.test_player_build.skills = ["swap", "barricade", "steal"]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = "bow"
	Game.current_opponent.skills = ["swap", "barricade"]
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("SHOT ", n)


func _look(from: Vector3, at: Vector3) -> void:
	_cam.global_position = from
	_cam.look_at(at, Vector3.UP)
	_cam.make_current()


func _process(_delta: float) -> bool:
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if not p.controls_enabled and _f == 0:
		return false
	_f += 1
	match _f:
		1:
			_game.arena.director.running = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			for d in [p, ai]:
				d.hp = 100000
				d.max_hp = 100000
			_cam = Camera3D.new()
			_cam.fov = 55.0
			_game.add_child(_cam)
			ai.active = false
			ai.sm.go("idle")
		120:
			p.global_position = Vector3(0, 0.1, 3.5)
			p.rotation.y = 0.0
			p.head.rotation.x = 0.0
			ai.global_position = Vector3(0, 0.1, -3.5)
			ai.rotation.y = PI
		130:
			p.use_skill("swap")
		134:
			_shot("1_swap_me")
		160:
			for s in p.skills._cd:
				p.skills._cd[s] = 0.0
			p.stamina = p.max_stamina
			_game.hud.visible = false
			p.head.visible = false
			_look(Vector3(6.5, 2.6, 5.5), Vector3(0, 0.9, 1.0))
			p.use_skill("swap")
		166:
			_shot("2_swap_side")
		230:
			p.camera.make_current()
			p.head.visible = true
			_game.hud.visible = true
			p.global_position = Vector3(0, 0.1, 4.5)
			p.rotation.y = 0.0
			ai.global_position = Vector3(0, 0.1, -3.5)
			ai.rotation.y = PI
			p.use_skill("barricade")
		250:
			_shot("3_wall_me")
			_game.hud.visible = false
			p.head.visible = false
			p.global_position = Vector3(0, 0.1, 9)
			SkillWall.raise(ai, SkillWall.spot(ai, -ai.global_basis.z, 0.0))
			_look(Vector3(4.6, 1.9, 1.6), Vector3(0, 1.0, -2.0))
		270:
			_shot("4_wall_side")
			ai.skill_wall.hurt(40, Vector3.FORWARD)
		276:
			_shot("5_wall_cracked")
			ai.skill_wall.hurt(40, Vector3.FORWARD)
		286:
			_shot("6_wall_break")
		340:
			ai.global_position = Vector3(0, 0.1, 0)
			ai.rotation.y = PI
			SkillWall.raise(ai, SkillWall.spot(ai, -ai.global_basis.z, -1.3))
			_look(Vector3(4.6, 1.8, 3.8), Vector3(0, 1.8, 0))
		400:
			_shot("7_pillar")
			p.head.visible = true
			p.camera.make_current()
			_game.hud.visible = true
			ai.skills.last_used = "decoy"
			p.build.skills = ["steal", "swap"]
			p.global_position = Vector3(0, 0.1, 6)
			p.rotation.y = 0.0
		410:
			for s in p.skills._cd:
				p.skills._cd[s] = 0.0
			p.stamina = p.max_stamina
		414:
			_shot("8_steal_slot")
			p.use_skill("steal")
		422:
			_shot("9_steal")
			quit()
	return false
