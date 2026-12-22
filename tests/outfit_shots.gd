extends SceneTree
## 우리만의 옷(OutfitGear) 전신 사진 → 한 장에 4칸씩.
## 실행: godot --resolution 420x640 -s res://tests/outfit_shots.gd -- out=파일.png [sets=guard,gale,...] [turns=20,200] [weapon=sword] [back=]
## sets 의 각 항목은 한 벌 이름, 또는 torso/arms/legs/feet/back 을 / 로 이은 섞어 입기 (예: guard/gale/mech/pilgrim/scarf)
var f := 0
var i := 0
var cells := []   # [옷, 돌림, 색]
var cur: Node3D
var sheet: Image
var CW := 420
var CH := 640
var weapon := "sword"
var back := ""
var wait := 40
var spin := 0.0   # 도는 빠르기 (도/초) — 천 흔들림 확인
func _initialize():
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1]
	weapon = str(args.get("weapon", "sword"))
	body_kind = int(args.get("body", "0"))
	back = str(args.get("back", ""))
	wait = int(args.get("wait", "40"))
	spin = float(args.get("spin", "0"))
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.66, 0.72, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.77, 0.85); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true; e.glow_hdr_threshold = 1.0
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.shadow_enabled = true; sun.light_energy = 1.1; root.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-20, 200, 0); fill.light_energy = 0.35; fill.light_color = Color(0.7, 0.8, 1.0); root.add_child(fill)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.82, 0.83, 0.86); floor.material_override = fm; root.add_child(floor)
	var sets := str(args.get("sets", "guard,gale,pilgrim,mech")).split(",")
	var turns := str(args.get("turns", "25,205")).split(",")
	var ci := 0
	for t in turns:
		for s in sets:
			cells.append([s, float(t), [0, 1, 2, 4, 6, 3, 5, 7][ci % 8] if not args.has("color") else int(args.color)])
			ci += 1
	if args.has("color"):
		pass
	var cam := Camera3D.new()
	cam.fov = 30
	var cv := str(args.get("cam", "1.08,4.0,0.95")).split(",")   # 높이, 거리, 보는 높이
	cam.position = Vector3(0, float(cv[0]), float(cv[1])); root.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, float(cv[2]), 0))
	var cols := mini(cells.size(), 4)
	sheet = Image.create(CW * cols, CH * int(ceil(cells.size() / float(cols))), false, Image.FORMAT_RGBA8)
	_make()
var body_kind := 0   # body=1: 여자 몸
func _make():
	var c: Array = cells[i]
	var b := CharacterBuild.new()
	b.weapon = weapon
	var spec: String = c[0]
	if spec.contains("/"):
		var ps := spec.split("/")
		b.wear_set(ps[0])
		var keys := ["torso", "arms", "legs", "feet", "back"]
		for k in mini(ps.size(), keys.size()):
			b.parts[keys[k]] = ps[k]
	else:
		b.wear_set(spec)
	if back != "":
		b.parts["back"] = back
	b.color = c[2]
	b.skin = i % 4
	b.body = body_kind
	cur = Node3D.new(); root.add_child(cur)
	cur.rotation.y = PI + c[1] * PI / 180.0
	var r := BodyRig.new(); r.build = b; r.weapon = weapon; cur.add_child(r)
	f = 0
func _process(d):
	f += 1
	if spin != 0.0 and is_instance_valid(cur):
		cur.rotation.y += deg_to_rad(spin) * d
	if f == wait:
		var img := root.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var cols := mini(cells.size(), 4)
		sheet.blit_rect(img, Rect2i(0, 0, CW, CH), Vector2i((i % cols) * CW, (i / cols) * CH))
		cur.free()
		i += 1
		if i >= cells.size():
			var out := "/tmp/out.png"
			for a in OS.get_cmdline_user_args():
				if a.begins_with("out="): out = a.substr(4)
			sheet.save_png(out)
			quit()
		else:
			_make()
	return false
