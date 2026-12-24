extends SceneTree
## 감정 표현 3인칭 사진 (눈으로 확인용): 여덟 표현을 한 줄로 세워 앞에서 찍는다. 경기장 없이 몸만이라 빠르다.
## 실행: godot --fixed-fps 60 -s res://tests/emote_shots.gd -- shots=폴더 weapon=무기 [run=1 달리면서] [t=0.75 찍는 때]

var _dir := ""
var _w := "sword"
var _run := false
var _t := 0.75
var _rigs: Array[BodyRig] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("weapon="):
			_w = a.substr(7)
		elif a.begins_with("t="):
			_t = float(a.substr(2))
		elif a == "run=1":
			_run = true
	_go()


func _go() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.55, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.85, 1.0)
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 155, 0)
	world.add_child(sun)
	for i in Emote.ORDER.size():
		var h := Node3D.new()
		h.position = Vector3((i - 3.5) * -1.45, 0, 0)
		h.rotation.y = 0.35
		world.add_child(h)
		var r := BodyRig.new()
		r.build = CharacterBuild.new()
		r.build.weapon = _w
		r.weapon = _w
		h.add_child(r)
		r.set_pose(MoveSet.BODY_POSES.guard, 12.0)
		_rigs.append(r)
	var cam := Camera3D.new()
	cam.fov = 14.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.3, -14.5), Vector3(0, 1.12, 0))
	cam.current = true
	var vel := Vector3(0, 0, -6.0) if _run else Vector3.ZERO
	await _step(1.0, vel)
	for i in _rigs.size():
		_rigs[i].play_emote(Emote.ORDER[i])
		Emote.bubble(_rigs[i], Emote.ORDER[i])
	await _step(_t, vel)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join("%s%s.png" % [_w, "_run" if _run else ""]))
	quit()


func _step(secs: float, vel: Vector3) -> void:
	for i in int(secs * 60.0):
		for r in _rigs:
			r.animate(1.0 / 60.0, vel)
	await process_frame
	await process_frame
