extends SceneTree
## 무기별 필살기 사진: AI 가 필살기를 쓰는 순간을 옆에서 찍는다 (한 무기에 한 장).
## 실행: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##        godot --fixed-fps 60 --resolution 1600x900 -s res://tests/ult_fx_shots.gd -- shots=폴더 [only=sword,bow]

const GAME := preload("res://scenes/main.tscn")
# 무기, 거리, 찍는 때(휘두르기 시작 뒤 초. 음수 = 준비 중 끝나기 전)
const PLAN := [
	["sword", 7.0, 0.82], ["greatsword", 5.0, 0.06], ["daggers", 4.0, 0.3], ["spear", 11.0, 0.12],
	["staff", 3.0, 0.5], ["shuriken", 2.5, 0.9], ["fists", 3.0, 0.45], ["kusarigama", 4.5, 1.3],
	["bow", 12.0, -0.1], ["hammer", 9.0, 0.32], ["pistol", 7.0, 0.5],
	["shield", 6.0, 0.45], ["scythe", 6.0, 0.12], ["fan", 6.0, 0.9],
]

var _game: Node
var _i := -1
var _f := 0
var _dir := "user://ult_shots"
var _only := []
var _cam: Camera3D
var _done := false
var _start := -1


func _initialize() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(_dir)
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
		_game = null
	_i += 1
	while _i < PLAN.size() and not _only.is_empty() and not (PLAN[_i][0] in _only):
		_i += 1
	_f = 0
	_done = false
	_start = -1
	if _i >= PLAN.size():
		quit(0)
		return
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = "sword"
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = PLAN[_i][0]
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _game == null or _i >= PLAN.size():
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if not p.controls_enabled and _f == 0:
		return false
	_f += 1
	var gap: float = PLAN[_i][1]
	if _f == 1:
		_game.arena.director.running = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_game.hud.visible = false
		for d in [p, ai]:
			d.hp = 100000
			d.max_hp = 100000
		p.controls_enabled = false
	if _f == 30:
		p.global_position = Vector3(0, 0.1, gap * 0.5)
		p.rotation.y = 0.0
		ai.global_position = Vector3(0, 0.1, -gap * 0.5)
		ai.rotation.y = PI
		ai.velocity = Vector3.ZERO
		_cam = Camera3D.new()
		_cam.fov = 55.0
		_game.add_child(_cam)
		p.head.visible = false   # 1인칭 무기는 옆 사진에서 떠 보인다
		var mid := Vector3(0, 1.0, -gap * 0.15)
		var dist := clampf(gap * 0.55 + 3.2, 4.5, 9.0)
		_cam.global_position = mid + Vector3(dist, 1.6, dist * 0.35)
		_cam.look_at(mid, Vector3.UP)
		_cam.make_current()
		ai.active = true
		ai.gauge = Weapons.GAUGE_MAX
		ai._dist = gap
		ai._dir = Vector3(0, 0, 1)
		ai.sm.go("idle")
		ai._start_attack("special")
	if _f > 30 and not _done:
		var t: float = PLAN[_i][2]
		if ai.state == "strike" and _start < 0:
			_start = _f
		var ready := (t >= 0.0 and _start >= 0 and _f >= _start + int(t * 60.0)) \
				or (t < 0.0 and ai.state == "windup" and ai._state_t >= ai._windup_len + t)
		if ready:
			_done = true
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/%02d_%s.png" % [_dir, _i + 1, PLAN[_i][0]])
			print("SHOT ", PLAN[_i][0])
			_f = 10000
	if _f > 30 and _f < 10000 and _f > 400:
		print("NO SHOT ", PLAN[_i][0], " state=", ai.state)
		_next()
		return false
	if _f == 10003:
		_next()
	return false
