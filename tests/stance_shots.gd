extends SceneTree
## 무기별 자세 사진 (눈으로 확인용): 무기 9가지를 따로 세워 비스듬히 앞에서 한 장씩 찍는다.
##   서 있기(stance) / 걷기(walk) / 달리기(run) → 폴더에 pose_장면_무기.png
## 실행: xvfb-run godot --fixed-fps 60 --resolution 1600x900 -s res://tests/stance_shots.gd -- shots=폴더 [only=staff] [angle=35]

const GAME := preload("res://scenes/main.tscn")
const DT := 1.0 / 60.0
const GAP := 4.0

var _game: Node
var _dir := ""
var _only := ""
var _angle := 35.0
var _cam: Camera3D
var _frame := 0
var _rigs: Array[BodyRig] = []
var _vel := Vector3.ZERO
# [장면, 속도, 시작 프레임]
const SCENES := [["stance", 0.0, 40], ["walk", 3.0, 110], ["run", 7.2, 180]]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5)
		elif a.begins_with("angle="):
			_angle = float(a.substr(6))
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.new()
	Game.current_opponent = CharacterBuild.preset("검객")
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 4:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_game.duelist.visible = false
		_game.duelist.active = false
		_game.arena.director.running = false
		_game.player.visible = false
		_game.arena.visible = false   # 경기장 기둥·의자가 가리지 않게 바닥만 깐다
		var floor := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 60)
		floor.mesh = pm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.86, 0.83, 0.78)
		floor.material_override = fm
		_game.add_child(floor)
		floor.position.y = 0.1
		var ws: Array = Weapons.ORDER if _only == "" else _only.split(",")
		for i in ws.size():
			var b := CharacterBuild.preset("검객")
			b.weapon = ws[i]
			var h := Node3D.new()
			_game.add_child(h)
			h.position = Vector3((i - (ws.size() - 1) * 0.5) * GAP, 0.1, 1.0)
			h.rotation.y = PI - deg_to_rad(_angle)
			var r := BodyRig.new()
			r.build = b
			r.weapon = ws[i]
			h.add_child(r)
			r.set_pose(MoveSet.BODY_POSES.guard, 30.0)
			_rigs.append(r)
		_cam = Camera3D.new()
		_cam.fov = 38
		_game.add_child(_cam)
		_cam.current = true
	if _frame <= 4:
		return false
	for r in _rigs:
		r.animate(DT, _vel)
	for s in SCENES:
		var f0: int = s[2]
		if _frame == f0 - 30:
			_vel = Vector3(0, 0, -float(s[1]))
		var i := _frame - f0
		if i >= 0 and i < _rigs.size() * 5 and i % 5 == 0:
			var p := (_rigs[i / 5].get_parent() as Node3D).global_position
			_cam.global_position = p + Vector3(0, 1.0, 3.9).rotated(Vector3.UP, deg_to_rad(0))
			_cam.look_at(p + Vector3(0, 0.9, 0))
		elif i >= 0 and i < _rigs.size() * 5 and i % 5 == 4:
			root.get_texture().get_image().save_png(_dir.path_join("pose_%s_%s.png" % [s[0], _rigs[i / 5].weapon]))
	if _frame > 180 + _rigs.size() * 5 + 2:
		quit(0)
	return false
