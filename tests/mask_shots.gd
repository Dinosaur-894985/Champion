extends SceneTree
## 가면(FaceGear) 얼굴 가까이 찍기 → 한 장에 3칸씩 (줄 = A/B/C 갈래).
## 실행: godot --resolution 480x480 -s res://tests/mask_shots.gd -- out=파일.png [turn=25] [masks=helm,iron,...]
var f := 0
var i := 0
var masks: Array = []
var turn := 25.0
var cur: Node3D
var sheet: Image
const CELL := 480
func _initialize():
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1]
	turn = float(args.get("turn", "25"))
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.68, 0.76)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.77, 0.85); e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 25, 0); sun.shadow_enabled = true; root.add_child(sun)
	masks = str(args.get("masks", ",".join(FaceGear.ORDER))).split(",")
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.72, 1.35); root.add_child(cam)
	cam.look_at(Vector3(0, 1.72, 0))
	sheet = Image.create(CELL * 3, CELL * int(ceil(masks.size() / 3.0)), false, Image.FORMAT_RGBA8)
	_make()
func _make():
	var sets := ["knight", "heavy", "rogue", "lancer", "monk", "shadow", "brawler"]
	var b := CharacterBuild.new()
	b.weapon = "fists"
	b.wear_set(sets[i % sets.size()])
	b.parts["head"] = masks[i]
	b.color = [0, 1, 2, 4, 6, 3, 5, 7, 0][i % 9]
	b.hair = i % 4
	b.skin = i % 4
	cur = Node3D.new(); root.add_child(cur)
	cur.rotation.y = PI + turn * PI / 180.0
	var r := BodyRig.new(); r.build = b; r.weapon = "fists"; cur.add_child(r)
	f = 0
func _process(_d):
	f += 1
	if f == 6:
		var img := root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(0, 0, CELL, CELL), Vector2i((i % 3) * CELL, (i / 3) * CELL))
		cur.free()
		i += 1
		if i >= masks.size():
			var out := "/tmp/out.png"
			for a in OS.get_cmdline_user_args():
				if a.begins_with("out="): out = a.substr(4)
			sheet.save_png(out)
			quit()
		else:
			_make()
	return false
