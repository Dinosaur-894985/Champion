extends SceneTree
## 결투사 몸(고품질 모델) 가까이 찍기 (눈으로 확인용, 배경 없이).
## 실행: godot -s res://tests/skin_shots.gd -- out=파일.png styles=knight,monk/brawler/monk/knight/brawler [weapon=sword] [skins=1] [y=1.2 dist=4.5 fov=40 x=0 turn=0]
## styles 한 칸 = 한 벌 이름, 또는 모자/몸통/팔/다리/신발 을 / 로 나눠서
var f := 0
var rigs: Array[BodyRig] = []
func _initialize():
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1]
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55,0.6,0.68)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7,0.72,0.8); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 25, 0); sun.shadow_enabled = true; root.add_child(sun)
	var styles: Array = str(args.get("styles", "rogue,shadow,heavy,brawler")).split(",")
	var weapon := str(args.get("weapon", "sword"))
	for i in styles.size():
		var b := CharacterBuild.new()
		b.weapon = weapon
		var sp: PackedStringArray = str(styles[i]).split("/")
		b.wear_set(sp[0])
		for pi in sp.size():
			b.parts[CharacterBuild.PART_ORDER[pi]] = sp[pi]
		b.skin = int(args.get("skin", "1")) if not args.has("skins") else i % 4
		b.hair = i % 4
		b.color = i
		var h := Node3D.new(); root.add_child(h)
		h.position = Vector3((i - (styles.size() - 1) * 0.5) * 1.1, 0, 0)
		h.rotation.y = PI + float(args.get("turn", "0")) * PI / 180.0
		var r := BodyRig.new(); r.build = b; r.weapon = weapon; h.add_child(r)
		rigs.append(r)
	var cam := Camera3D.new()
	var cy := float(args.get("y", "1.2")); var d := float(args.get("dist", "4.5"))
	cam.position = Vector3(float(args.get("x", "0")), cy, d); cam.fov = float(args.get("fov", "40")); root.add_child(cam)
	cam.look_at(Vector3(float(args.get("x", "0")), cy - 0.05, 0))
func _process(_d):
	f += 1
	for r in rigs:
		r.animate(1.0 / 60.0, Vector3.ZERO)
	if f == 30:
		var out := "/tmp/out.png"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
		root.get_viewport().get_texture().get_image().save_png(out)
		quit()
	return false
