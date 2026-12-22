extends SceneTree
## 갈고리·되감기 사진 (눈으로 확인용, 2026-12-06): 갈고리 쏘는 순간·박힌 뒤(1인칭, 옆에서), 되감기 중 무기(1인칭·3인칭).
## 실행: xvfb-run godot --fixed-fps 60 --resolution 960x540 -s res://tests/grapple_rewind_shots.gd -- shots=폴더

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
	Game.test_player_build.skills = ["rewind", "grapple"]
	Game.current_opponent = CharacterBuild.preset("광전사")
	Game.current_opponent.weapon = "sword"
	Game.current_opponent.skills = ["rewind", "grapple"]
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
	var f := _frame
	if f == 3:
		_game.hud.hide_menu()
		_game.hud.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_game.arena.director.running = false
	if f == 240:
		p.controls_enabled = true
		ai.active = false
		ai.sm.go("idle")
		p.global_position = Vector3(0, 0.1, 6.0)
		p.rotation.y = 0.0
		ai.global_position = Vector3(1.5, 0.1, -3.0)
		ai.rotation.y = PI
		p.skills.clear_history()
	# ---- 1) 내가 되감는다 (1인칭): 무기가 가까이 떠 있다가 끌려온다 ----
	if f > 240 and f < 420:
		p.global_position = Vector3(0, 0.1, 6.0 - float(f - 240) * 0.04)
	if f == 420:
		_ready_skill(p.skills, p)
		p.use_skill("rewind")
	if f == 440:
		_shot("1_rewind_1p_a")
	if f == 480:
		_shot("2_rewind_1p_b")
	# ---- 2) 상대가 되감는다 (3인칭) ----
	if f == 560:
		ai.skills.clear_history()
	if f > 560 and f < 740:
		var k := float(f - 560) / 180.0
		ai.global_position = Vector3(-3.0 + 6.0 * k, 0.1, -1.0)
		ai.velocity = Vector3(2.0, 0, 0)
		ai.rotation.y = -PI * 0.5
	if f == 740:
		ai.velocity = Vector3.ZERO
		_ready_skill(ai.skills, ai)
		ai._use_rewind()
		_cam(Vector3(1.0, 2.0, 4.2), Vector3(0.6, 1.0, -1.0))
	if f == 775:
		_shot("3_rewind_3p")
	# ---- 3) 갈고리 (하늘에 시험 발판과 들보) ----
	if f == 800:
		var fl := CSGBox3D.new()
		fl.size = Vector3(30.0, 1.0, 60.0)
		fl.use_collision = true
		_game.add_child(fl)
		fl.global_position = Vector3(0, 59.5, -10.0)
		var wall := CSGBox3D.new()
		wall.size = Vector3(10.0, 12.0, 1.0)
		wall.use_collision = true
		_game.add_child(wall)
		wall.global_position = Vector3(0, 66.0, -12.0)
		p.camera.current = true
		p.global_position = Vector3(0, 60.1, 8.0)
		p.rotation.y = 0.0
		p.head.rotation.x = 0.12
		ai.global_position = Vector3(8, 60.1, -8.0)
	if f == 806:
		_ready_skill(p.skills, p)
		p.use_skill("grapple")
	if f == 809:
		_shot("4_grapple_fire_1p")
	if f == 822:
		_shot("5_grapple_hooked_1p")
	if f == 823:
		var gp: Vector3 = p._grap_point
		_cam(gp + Vector3(2.2, 0.5, 2.6), gp + Vector3(0, -0.3, 0.8))
	if f == 826:
		_shot("6_grapple_side")
	if f == 880:
		quit(0)
	return false
