extends SceneTree
## 손·무기 맞물림 확인 사진 (눈으로 확인용): 무기마다 윗몸을 가까이서 세 방향(앞·옆·뒤옆)으로 찍는다.
##   장면: stance(서 있기) / run(달리기) / 공격 자세 몇 개 → 폴더에 grip_장면_무기_방향.png
##   hands=1 이면 두 손을 아주 가까이서 (손가락 쥐는 모양 확인): grip_장면_무기_hr/hl.png
## 실행: xvfb-run godot --fixed-fps 60 --resolution 900x900 -s res://tests/grip_shots.gd -- shots=폴더 [only=spear,magic] [scenes=stance,run,windup,slash,block,cleave,sweep,overhead]

const GAME := preload("res://scenes/main.tscn")
const DT := 1.0 / 60.0
const GAP := 4.0
var VIEWS := {"front": 0.0, "side": 90.0, "back": 150.0}

var _game: Node
var _dir := ""
var _only := ""
var _scenes: Array = ["stance", "run", "windup", "slash", "block"]
var _cam: Camera3D
var _frame := 0
var _rigs: Array[BodyRig] = []
var _scene_i := 0
var _t := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_only = a.substr(5)
		elif a == "hands=1":
			VIEWS = {"hr": 0.0, "hl": 0.0, "hr2": 1.0, "hl2": 1.0}
		elif a.begins_with("scenes="):
			_scenes = Array(a.substr(7).split(","))
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.new()
	Game.current_opponent = CharacterBuild.preset("검객")
	_game = GAME.instantiate()
	root.add_child(_game)


func _pose_for(scene: String, w: String) -> Array:
	match scene:
		"slash":
			return Weapons.move(w, "slash1").body.strike
		"slash2w":
			return Weapons.move(w, "slash2").body.windup
		"windup":
			return Weapons.move(w, "slash1").body.windup
		"thrust":
			return Weapons.move(w, "thrust").body.strike if Weapons.move(w, "thrust").has("body") else MoveSet.BODY_POSES.guard
		"block":
			return Weapons.body_pose(w, "block")
		"cleave", "sweep", "overhead", "heavy", "charge":
			return Weapons.move(w, scene).body.strike
	return MoveSet.BODY_POSES.guard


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
		var ws: Array = Weapons.ORDER if _only == "" else Array(_only.split(","))
		for i in ws.size():
			var b := CharacterBuild.preset("검객")
			b.weapon = ws[i]
			var h := Node3D.new()
			_game.add_child(h)
			h.position = Vector3((i - (ws.size() - 1) * 0.5) * GAP, 0.1, 1.0)
			h.rotation.y = PI
			var r := BodyRig.new()
			r.build = b
			r.weapon = ws[i]
			h.add_child(r)
			_rigs.append(r)
		_cam = Camera3D.new()
		_cam.fov = 34
		_game.add_child(_cam)
		_cam.current = true
		_start_scene()
	if _frame <= 4:
		return false
	var scene: String = _scenes[_scene_i]
	var vel := Vector3(0, 0, -7.2) if scene == "run" else Vector3.ZERO
	for r in _rigs:
		r.animate(DT, vel)
	_t += 1
	var n := _rigs.size() * VIEWS.size()
	var i := _t - 50
	if i >= 0 and i < n * 3:
		var k := i / 3
		var r := _rigs[k / VIEWS.size()]
		var view: String = VIEWS.keys()[k % VIEWS.size()]
		if i % 3 == 0:
			var p := (r.get_parent() as Node3D).global_position
			if view.begins_with("h"):
				_hand_cam(r, view)
				return false
			# 몸 앞(-Z 가 몸 앞이고 몸이 PI 돌아 있으니 세계 +Z 쪽이 앞)
			_cam.global_position = p + Vector3(0, 1.35, 2.7).rotated(Vector3.UP, deg_to_rad(VIEWS[view]))
			_cam.look_at(p + Vector3(0, 1.15, 0))
		elif i % 3 == 2:
			root.get_texture().get_image().save_png(_dir.path_join("grip_%s_%s_%s.png" % [scene, r.weapon, view]))
	elif i >= n * 3:
		_scene_i += 1
		if _scene_i >= _scenes.size():
			quit(0)
			return false
		_start_scene()
	return false


func _start_scene() -> void:
	_t = 0
	var scene: String = _scenes[_scene_i]
	for r in _rigs:
		r.set_pose(_pose_for(scene, r.weapon), 12.0 if scene.begins_with("windup") or scene.ends_with("w") else 30.0)   # 준비 자세는 게임처럼 천천히


## 손 가까이: 손뼈 자리를 몸 앞 비스듬히 / 손등 바깥쪽에서 본다
func _hand_cam(r: BodyRig, view: String) -> void:
	var sk: Skeleton3D = r._skin.skeleton
	var hb := sk.find_bone("hand_r" if view.begins_with("hr") else "hand_l")
	var mb := sk.find_bone("middle_01_r" if view.begins_with("hr") else "middle_01_l")
	var hp := sk.global_transform * sk.get_bone_global_pose(hb).origin
	var mp := sk.global_transform * sk.get_bone_global_pose(mb).origin
	var c := hp.lerp(mp, 0.6)
	var body := (r.get_parent() as Node3D).global_position
	var out := Vector3(c.x - body.x, 0, c.z - body.z).normalized()
	var off := (Vector3(0, 0.12, 0) + Vector3(0, 0, 1) * 0.38) if not view.ends_with("2") else (out * 0.28 + Vector3(0, 0.02, 0.3))
	_cam.global_position = c + off
	_cam.look_at(c)
