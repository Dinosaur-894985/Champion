extends SceneTree
## 스킬·필살기 연출 강화(2026-12-07) 사진: 시간 감속 구역, 철벽, 표식, 표식 폭발, 분신, 필살기 발동·맞음,
## 허수아비에 걸린 표식·감속, 1인칭 철벽·시간 감속.
## 실행: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##        godot --fixed-fps 60 --resolution 1600x900 -s res://tests/skill_polish_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _dir := "user://skill_polish"
var _cam: Camera3D
var _ult_start := -1
var _dummy: TrainingDummy


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_dir)
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = "sword"
	Game.test_player_build.skills = ["mark", "time_slow"]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = "hammer"
	Game.current_opponent.skills = ["time_slow", "decoy"]
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("SHOT ", n)


func _side(gap := 8.0) -> void:
	var mid := Vector3(0, 1.0, -2.0)
	_cam.global_position = mid + Vector3(gap * 0.55, 1.6, gap * 0.3)
	_cam.look_at(mid, Vector3.UP)
	_cam.make_current()


func _process(_delta: float) -> bool:
	if _game == null:
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if not p.controls_enabled and _f == 0:
		return false
	_f += 1
	match _f:
		1:
			_game.arena.director.running = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_game.hud.visible = false
			for d in [p, ai]:
				d.hp = 100000
				d.max_hp = 100000
			p.controls_enabled = false
		30:
			p.global_position = Vector3(0, 0.1, 4.0)
			p.rotation.y = 0.0
			ai.global_position = Vector3(0, 0.1, -4.0)
			ai.rotation.y = 0.0
			ai.velocity = Vector3.ZERO
			ai.active = false
			ai.sm.go("idle")
			_cam = Camera3D.new()
			_cam.fov = 55.0
			_game.add_child(_cam)
			p.head.visible = false
			_side()
		40:
			ai._use_time_slow()
		58:
			_shot("1_time_field")
		230:
			ai.sm.go("iron")
		238:
			_shot("2_iron")
		300:
			p.controls_enabled = true
			p.use_skill("mark")
			p.controls_enabled = false
		322:
			_shot("3_mark")
		340:
			ai._mark_burst()
		344:
			_shot("4_mark_burst")
		400:
			ai.global_position = Vector3(0, 0.1, -4.0)
			ai.skills._cd["decoy"] = 0.0
			ai.stamina = 100.0
			ai._use_decoy()
		410:
			_shot("5_decoy")
		500:
			ai.skills.cloak_t = 0.0
			ai.global_position = Vector3(0, 0.1, -4.5)
			ai.rotation.y = 0.0
			ai.active = true
			ai.gauge = Weapons.GAUGE_MAX
			ai._dist = 8.5
			ai._dir = Vector3(0, 0, 1)
			ai.sm.go("idle")
			ai._start_attack("special")
		509:
			_shot("6_ult_cast")
		620:
			ai.active = false
			ai.sm.go("idle")
			_dummy = TrainingDummy.new()
			_game.add_child(_dummy)
			_dummy.global_position = Vector3(2.5, 0.0, 0.0)
			_dummy.skills.set_mark(7.0)
			_dummy.skills.apply_slow(0.42, 3.0, "time")
			ai.global_position = Vector3(-1.5, 0.1, -3.0)
			ai.skills.set_mark(7.0)
			ai.skills.apply_slow(0.42, 3.0, "time")
		650:
			_shot("8_dummy_marked_slowed")
		700:
			p.head.visible = true
			p.camera.make_current()
			p.global_position = Vector3(0, 0.1, 3.0)
			p.rotation.y = 0.0
			p.controls_enabled = true
			p.sm.go("iron")
		708:
			_shot("9_iron_1p")
		800:
			p.skills._cd["time_slow"] = 0.0
			p.stamina = 100.0
			p.use_skill("time_slow")
		816:
			_shot("10_time_field_1p")
		830:
			quit(0)
	if _f > 500 and _f < 620 and _ult_start < 0 and ai.state == "strike":
		_ult_start = _f
	if _ult_start > 0 and _f == _ult_start + 26:
		_shot("7_ult_hit")
	return false
