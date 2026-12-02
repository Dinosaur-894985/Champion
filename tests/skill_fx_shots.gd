extends SceneTree
## 스킬 연출 사진 (눈으로 확인용, 2026-12-02): 되감기(3인칭·1인칭), 질주 모드(3인칭·1인칭), 시간 감속, 표식.
## 예전 코드에서도 돌아가게 새 함수는 has_method 로 확인한다 (전후 비교 사진).
## 실행: xvfb-run godot --fixed-fps 60 --resolution 1280x720 -s res://tests/skill_fx_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_dir)
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.test_player_build.skills = ["rewind", "sprint", "time_slow", "blink", "grapple"]
	Game.current_opponent = CharacterBuild.preset("광전사")
	Game.current_opponent.weapon = "sword"
	Game.current_opponent.skills = ["rewind", "sprint", "time_slow", "mark", "blink"]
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


func _ready_skill(k: SkillKit, who: Node) -> void:
	for s in k._cd:
		k._cd[s] = 0.0
	who.stamina = who.max_stamina


func _process(_d: float) -> bool:
	_frame += 1
	if _game == null:
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	var hud = _game.hud
	var f := _frame
	if f == 3:
		hud.hide_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_game.arena.director.running = false
	if f == 240:
		p.controls_enabled = true
		ai.active = false
		ai.sm.go("idle")
		ai.hp = 100
		ai.max_hp = 100
		p.hp = 100
		p.max_hp = 100
		p.global_position = Vector3(0, 0.1, 6.0)
		p.rotation.y = 0.0
		ai.global_position = Vector3(-3.0, 0.1, -1.0)
		ai.skills.clear_history()
	# ---- 1) 상대가 되감는다 (3인칭) ----
	if f > 240 and f < 400:
		var k := float(f - 240) / 160.0
		ai.global_position = Vector3(-3.0 + 6.0 * k, 0.1, -1.0 - sin(k * PI) * 1.6)
		ai.velocity = Vector3(6.0 / 160.0 * 60.0, 0, 0)
		ai.rotation.y = -PI * 0.5
		if f == 330:
			ai.hp = 45
	if f == 400:
		ai.velocity = Vector3.ZERO
		_ready_skill(ai.skills, ai)
		ai._use_rewind()
		_cam(Vector3(1.8, 2.1, 3.6), Vector3(-0.6, 0.8, -1.8))
	if f == 416:
		_shot("1_rewind_3p")
	# ---- 2) 내가 되감는다 (1인칭) ----
	if f == 450:
		p.camera.current = true
		ai.global_position = Vector3(1.2, 0.1, -3.0)
		ai.rotation.y = PI
		p.skills.clear_history()
	if f > 450 and f < 600:
		p.global_position = Vector3(0, 0.1, 6.0 - float(f - 450) * 0.035)
		if f == 560:
			p.hp = 50
	if f == 600:
		_ready_skill(p.skills, p)
		p.use_skill("rewind")
	if f == 614:
		_shot("2_rewind_1p")
	# ---- 3) 상대 질주 모드 (3인칭) ----
	if f == 660:
		ai.global_position = Vector3(3.0, 0.1, -1.0)
		ai.rotation.y = PI * 0.5
		if ai.skills.has_method("guard_mult"):
			ai._sprint_on_fx()
		ai.skills.sprint_on = true
		_cam(Vector3(2.2, 1.9, 3.2), Vector3(0.2, 1.0, -1.0))
	if f > 660 and f < 690:
		ai.global_position += Vector3(-0.16, 0, 0)
		ai.velocity = Vector3(-9.6, 0, 0)
	if f == 690:
		_shot("3_sprint_3p")
	# ---- 4) 내 질주 모드 (1인칭) ----
	if f == 700:
		ai.skills.sprint_on = false
		ai.global_position = Vector3(0.8, 0.1, -6.0)
		ai.rotation.y = PI
		p.camera.current = true
		p.global_position = Vector3(0, 0.1, 8.0)
		_ready_skill(p.skills, p)
		p.use_skill("sprint")
		Input.action_press("move_forward")
	if f == 740:
		_shot("4_sprint_1p")
		Input.action_release("move_forward")
		p.use_skill("sprint")
		p.skills.slow_t = 0.0
		p.skills.slow_amt = 0.0
	# ---- 5) 상대가 시간 감속을 건다 (3인칭 → 1인칭) ----
	if f == 760:
		p.global_position = Vector3(0, 0.1, 2.2)
		p.rotation.y = 0.0
		ai.global_position = Vector3(0, 0.1, -1.5)
		ai.rotation.y = 0.0
		_cam(Vector3(5.5, 2.2, 1.5), Vector3(0.0, 1.0, 0.3))
	if f == 762:
		_ready_skill(ai.skills, ai)
		ai._use_time_slow()
	if f == 772:
		_shot("5_time_slow_3p")
	if f == 774:
		p.camera.current = true
	if f == 800:
		_shot("6_time_slow_1p")
	# ---- 6) 상대가 표식을 붙인다 ----
	if f == 810:
		p.skills.slow_t = 0.0
		ai.skills.slow_t = 0.0
		p.global_position = Vector3(0, 0.1, 4.0)
		ai.global_position = Vector3(0, 0.1, -3.0)
		_cam(Vector3(5.0, 2.4, 0.5), Vector3(0.0, 1.3, 0.5))
	if f == 812:
		_ready_skill(ai.skills, ai)
		ai._use_mark()
	if f == 816:
		_shot("7_mark_3p")
	# ---- 7) 점멸 (내 화면, 상대) ----
	if f == 830:
		p.camera.current = true
		p.skills.marked_t = 0.0
		p.global_position = Vector3(0, 0.1, 6.0)
		p.rotation.y = 0.0
		p.head.rotation.x = 0.0
		ai.global_position = Vector3(1.5, 0.1, -4.0)
		ai.rotation.y = PI * 0.5
	if f == 840:
		_ready_skill(p.skills, p)
		p.use_skill("blink")
	if f == 842:
		_shot("8_blink_1p")
	if f == 850:
		_cam(Vector3(0.0, 2.0, 5.0), Vector3(-1.0, 1.0, -3.0))
		_ready_skill(ai.skills, ai)
		ai._blink(Vector3(-1, 0, 0), 6.0)
	if f == 852:
		_shot("9_blink_3p")
	# ---- 8) 갈고리 그네 (하늘에 시험 발판과 들보) ----
	if f == 860:
		var fl := CSGBox3D.new()
		fl.size = Vector3(30.0, 1.0, 60.0)
		fl.use_collision = true
		_game.add_child(fl)
		fl.global_position = Vector3(0, 59.5, -10.0)
		var beam := CSGBox3D.new()
		beam.size = Vector3(8.0, 0.6, 2.0)
		beam.use_collision = true
		_game.add_child(beam)
		beam.global_position = Vector3(0, 69.1, 3.0)
		p.camera.current = true
		p.global_position = Vector3(0, 60.1, 10.0)
		p.rotation.y = 0.0
		ai.global_position = Vector3(6, 60.1, -8.0)
	if f == 864:
		p.head.rotation.x = atan2(7.4, 7.0)
	if f == 866:
		_ready_skill(p.skills, p)
		p.use_skill("grapple")
	if f == 876:
		p.head.rotation.x = 0.15
	if f == 890:
		_shot("10_swing_1p")
	if f == 900:
		quit(0)
	return false
