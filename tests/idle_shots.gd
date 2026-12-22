extends SceneTree
## 서 있기·전투 대기 동작 확인 사진 (눈으로 확인용): 무기마다 결투사를 한 줄로 세우고,
## 차분한 서 있기(1초)와 가만히 있은 뒤 보여 주는 동작 몇 장면을 찍는다 → 폴더에 idle_장면.png
## 실행: xvfb-run godot --fixed-fps 60 --resolution 1600x700 -s res://tests/idle_shots.gd -- shots=폴더 [only=sword,fists]

const GAME := preload("res://scenes/main.tscn")
const DT := 1.0 / 60.0
const GAP := 1.6
var _game: Node
var _dir := ""
var _only := "sword,greatsword,daggers,spear,staff,fists,kusarigama,bow"
var _rigs: Array[BodyRig] = []
var _frame := 0
var _t := 0
var _shots := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5)
	var s0 := int(BodyRig.SHOW_AFTER * 60.0)
	_shots = {60: "1_stand", s0 + 30: "2_show_a", s0 + 50: "3_show_b", s0 + 75: "4_show_c"}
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
		_game.arena.visible = false
		var floor := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(80, 80)
		floor.mesh = pm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.86, 0.83, 0.78)
		floor.material_override = fm
		_game.add_child(floor)
		floor.position.y = 0.1
		var ws := Array(_only.split(","))
		for i in ws.size():
			var b := CharacterBuild.preset("검객")
			b.weapon = ws[i]
			var h := Node3D.new()
			_game.add_child(h)
			h.position = Vector3((i - (ws.size() - 1) * 0.5) * GAP, 0.1, 0.0)
			h.rotation.y = PI - 0.5
			var r := BodyRig.new()
			r.build = b
			r.weapon = ws[i]
			h.add_child(r)
			r.set_pose(MoveSet.BODY_POSES.guard, 12.0)
			_rigs.append(r)
		var cam := Camera3D.new()
		cam.fov = 40
		_game.add_child(cam)
		cam.current = true
		cam.global_position = Vector3(0, 1.4, 4.0 + ws.size() * 1.1)
		cam.look_at(Vector3(0, 0.95, 0))
	if _frame <= 4:
		return false
	for r in _rigs:
		r.animate(DT, Vector3.ZERO)
	_t += 1
	if _shots.has(_t - 2):
		root.get_texture().get_image().save_png(_dir.path_join("idle_%s.png" % _shots[_t - 2]))
	if _t > int(BodyRig.SHOW_AFTER * 60.0) + 100:
		quit(0)
	return false
