class_name ColossusLayout
extends RefCounted
## 거상의 제단 (배치 "boss", 테마 altar): 보스전 전용 맵. 맵 고르기에는 나오지 않는다.
## - 다른 맵(54m)보다 넓은 72m. 가운데는 거상이 돌아다니게 비웠다.
## - 봉인 탑·둥근 기둥·담·수정·돌손(PROPS)은 거상의 공격에 부서져 무너지고, 조각이 날아온다 (AltarProp).
##   단계가 바뀌면 땅에서 다시 솟는다.
## - 안 부서지는 것: 네 방향 사슬 탑(9m)과 탑끼리 잇는 하늘 사슬(짚라인), 층층 단, 바람 발판, 바람 기둥.
## 겉모습은 블렌더 조각 (assets/arena/altar_kit.glb, tools/blender/make_colossus.py).

const KIT := "res://assets/arena/altar_kit.glb"
const HALF := 36.0
const RINGS := [12.0, 20.0, 28.0, 36.0]
const PYLON := 9.0
const LINE := PYLON + 2.45

const BLOCKS := [
	{"id": "pylon_n", "c": Vector2(0, -25.6), "s": Vector2(2.8, 2.8), "base": 0.0, "h": PYLON, "style": "pylon", "pickup": "북쪽 사슬 탑"},
	{"id": "pylon_s", "c": Vector2(0, 25.6), "s": Vector2(2.8, 2.8), "base": 0.0, "h": PYLON, "style": "pylon", "pickup": "남쪽 사슬 탑"},
	{"id": "pylon_w", "c": Vector2(-25.6, 0), "s": Vector2(2.8, 2.8), "base": 0.0, "h": PYLON, "style": "pylon", "pickup": "서쪽 사슬 탑"},
	{"id": "pylon_e", "c": Vector2(25.6, 0), "s": Vector2(2.8, 2.8), "base": 0.0, "h": PYLON, "style": "pylon", "pickup": "동쪽 사슬 탑"},
	{"id": "dais_nw", "c": Vector2(-25.4, -15.6), "s": Vector2(3.6, 3.6), "base": 0.0, "h": 2.6, "style": "dais_high", "pickup": "북서쪽 단"},
	{"id": "dais_ne", "c": Vector2(15.6, -25.4), "s": Vector2(3.6, 3.6), "base": 0.0, "h": 2.6, "style": "dais_high", "pickup": "북동쪽 단"},
	{"id": "dais_se", "c": Vector2(25.4, 15.6), "s": Vector2(3.6, 3.6), "base": 0.0, "h": 2.6, "style": "dais_high", "pickup": "남동쪽 단"},
	{"id": "dais_sw", "c": Vector2(-15.6, 25.4), "s": Vector2(3.6, 3.6), "base": 0.0, "h": 2.6, "style": "dais_high", "pickup": "남서쪽 단"},
	{"id": "low_nw", "c": Vector2(-25.4, -11.2), "s": Vector2(5, 5), "base": 0.0, "h": 1.2, "style": "dais_low"},
	{"id": "low_ne", "c": Vector2(11.2, -25.4), "s": Vector2(5, 5), "base": 0.0, "h": 1.2, "style": "dais_low"},
	{"id": "low_se", "c": Vector2(25.4, 11.2), "s": Vector2(5, 5), "base": 0.0, "h": 1.2, "style": "dais_low"},
	{"id": "low_sw", "c": Vector2(-11.2, 25.4), "s": Vector2(5, 5), "base": 0.0, "h": 1.2, "style": "dais_low"},
]

## 거상이 부수는 것: [종류, x, z, 방향(도)]
const PROPS := [
	["tower", 13.8, 12.4, 0], ["tower", -13.8, 12.4, 0], ["tower", 13.8, -12.4, 0], ["tower", -13.8, -12.4, 0],
	["pillar", 8.4, 18.0, 0], ["pillar", -8.4, 18.0, 0], ["pillar", 8.4, -18.0, 0], ["pillar", -8.4, -18.0, 0],
	["pillar", 19.0, 5.6, 0], ["pillar", 19.0, -5.6, 0], ["pillar", -19.0, 5.6, 0], ["pillar", -19.0, -5.6, 0],
	["wall", 0.0, 13.6, 0], ["wall", 0.0, -14.0, 0], ["wall", 12.6, 0.0, 90], ["wall", -12.6, 0.0, 90],
	["crystal", 6.0, 9.0, 20], ["crystal", -6.0, 9.0, 80], ["crystal", 6.5, -9.0, 50], ["crystal", -6.5, -9.0, 10],
	["hand", 21.5, 21.5, 225], ["hand", -21.5, 21.5, 135], ["hand", 21.5, -21.5, 315], ["hand", -21.5, -21.5, 45],
	["wall", 32.0, 9.0, 90], ["wall", -32.0, -9.0, 90], ["wall", 9.0, -32.0, 0], ["wall", -9.0, 32.0, 0],
	["pillar", 31.5, 24.0, 0], ["pillar", -31.5, -24.0, 0], ["pillar", 24.0, -31.5, 0], ["pillar", -24.0, 31.5, 0],
]

const ZIPLINES := [
	{"id": "zip_ne", "a": Vector3(1.2, LINE, -24.6), "b": Vector3(24.6, LINE - 0.6, -1.2), "from": "pylon_n", "to": "pylon_e"},
	{"id": "zip_se", "a": Vector3(24.6, LINE, 1.2), "b": Vector3(1.2, LINE - 0.6, 24.6), "from": "pylon_e", "to": "pylon_s"},
	{"id": "zip_sw", "a": Vector3(-1.2, LINE, 24.6), "b": Vector3(-24.6, LINE - 0.6, 1.2), "from": "pylon_s", "to": "pylon_w"},
	{"id": "zip_nw", "a": Vector3(-24.6, LINE, -1.2), "b": Vector3(-1.2, LINE - 0.6, -24.6), "from": "pylon_w", "to": "pylon_n"},
]
## 앞의 넷은 사슬 탑 꼭대기로, 뒤의 넷은 경기장 한가운데(거상의 머리 위)로 높이
const PADS := [
	{"id": "pad_s", "c": Vector2(5.0, 22.6), "to": Vector3(0, PYLON, 25.6), "apex": 12.0, "area": "pylon_s"},
	{"id": "pad_n", "c": Vector2(-5.0, -22.6), "to": Vector3(0, PYLON, -25.6), "apex": 12.0, "area": "pylon_n"},
	{"id": "pad_e", "c": Vector2(22.6, -5.0), "to": Vector3(25.6, PYLON, 0), "apex": 12.0, "area": "pylon_e"},
	{"id": "pad_w", "c": Vector2(-22.6, 5.0), "to": Vector3(-25.6, PYLON, 0), "apex": 12.0, "area": "pylon_w"},
	{"id": "leap_se", "c": Vector2(17.0, 17.4), "to": Vector3(0, 0, 0), "apex": 13.0, "area": "ground"},
	{"id": "leap_nw", "c": Vector2(-17.0, -17.4), "to": Vector3(0, 0, 0), "apex": 13.0, "area": "ground"},
	{"id": "leap_sw", "c": Vector2(-17.0, 17.4), "to": Vector3(0, 0, 0), "apex": 13.0, "area": "ground"},
	{"id": "leap_ne", "c": Vector2(17.0, -17.4), "to": Vector3(0, 0, 0), "apex": 13.0, "area": "ground"},
]
const UPDRAFTS := [{"c": Vector2(15.5, 22.5), "top": 9.5}, {"c": Vector2(-15.5, -22.5), "top": 9.5}]
const SAFE_SPOTS := [Vector3(0, 0.1, 20.5), Vector3(0, 0.1, -20.5), Vector3(20.5, 0.1, 0), Vector3(-20.5, 0.1, 0)]
const SAY := {"warn": {3: "바깥 바닥이 곧 무너진다! 안쪽으로!"}}

const LAYOUT := {"name": "거상의 제단", "blocks": BLOCKS, "ramps": [], "lifts": [], "ziplines": ZIPLINES,
	"jump_links": [["low_nw", "dais_nw"], ["low_ne", "dais_ne"], ["low_se", "dais_se"], ["low_sw", "dais_sw"]],
	"top_links": [], "pads": PADS, "safe_spots": SAFE_SPOTS, "updrafts": UPDRAFTS, "say": SAY,
	"half": HALF, "rings": RINGS, "props": PROPS}

## 분화구 호수 위의 밝은 옥빛 제단. 밝은 바닥 위에서 짙은 거상과 주황 봉인이 또렷하게 보인다
const THEME := {"name": "거상의 제단", "turn": 0,
	"pal": {"floor_a": Color(0.77, 0.79, 0.74), "floor_b": Color(0.71, 0.74, 0.71), "grout": Color(0.50, 0.56, 0.55),
		"teal": Color(0.12, 0.47, 0.50), "coral": Color(0.88, 0.45, 0.28), "navy": Color(0.17, 0.24, 0.40),
		"gold": Color(0.90, 0.71, 0.36), "stone": Color(0.91, 0.90, 0.84), "stone2": Color(0.78, 0.78, 0.73),
		"rock": Color(0.40, 0.42, 0.45), "leaf": Color(0.44, 0.62, 0.40), "sand": Color(0.88, 0.85, 0.74),
		"window": Color(0.12, 0.28, 0.34)}}
const ENV := {"top": Color(0.16, 0.46, 0.82), "horizon": Color(0.86, 0.94, 0.95), "ground_h": Color(0.62, 0.82, 0.82),
	"ground_b": Color(0.18, 0.46, 0.50), "ambient": Color(0.80, 0.90, 0.95), "fog": Color(0.80, 0.91, 0.94),
	"fog_density": 0.0022, "sun_rot": Vector3(-48, -38, 0), "sun": Color(1.0, 0.95, 0.84), "sun_energy": 1.15,
	"saturation": 1.1, "exposure": 0.80, "exposure_web": 0.6, "clouds": 0.4, "fill": Color(0.62, 0.84, 0.95),
	"grade_lo": Color(0.0, 0.01, 0.03), "grade_hi": Color(0.02, 0.012, -0.01)}
const LAKE_Y := -24.0


static func setup_mats(M: Dictionary) -> void:
	M.slate = LowPoly.mat(Color(0.36, 0.42, 0.47), 0.9)
	RenderStyle.surface(M.slate, "stone")
	M.brass = LowPoly.mat(Color(0.80, 0.60, 0.30), 0.5, 0.45)
	var g := StandardMaterial3D.new()     # 잠잠한 봉인 결 (옥빛). 거상의 주황과 헷갈리지 않게
	g.albedo_color = Color(0.35, 0.92, 0.86)
	g.emission_enabled = true
	g.emission = Color(0.20, 0.85, 0.80)
	g.emission_energy_multiplier = 1.3
	M.tech_glow = g
	var c := LowPoly.mat(Color(0.42, 0.86, 0.88), 0.12, 0.1)
	c.emission_enabled = true
	c.emission = Color(0.16, 0.62, 0.68)
	c.emission_energy_multiplier = 0.8
	M.crystal = c
	RenderStyle.surface(M.floor, "marble", 4.0)


static func put(p: Node3D, name: String, M: Dictionary, xf := Transform3D.IDENTITY, shadow := true) -> MeshInstance3D:
	return ArenaKit.put(KIT, p, name, M, xf, shadow)


## 구조물 겉모습 (충돌은 Arena 가 이미 만들었다)
static func block(a: Arena, center: Vector3, size: Vector3, b: Dictionary) -> bool:
	if not b.style in ["pylon", "dais_high", "dais_low"]:
		return false
	put(a._cur, b.style, a._mats, ArenaKit.at(center - Vector3.UP * size.y * 0.5))
	return true


static func build_props(a: Arena) -> void:
	for p in a._lay.get("props", []):
		var at := Vector3(p[1], 0, p[2])
		var pr := AltarProp.new()
		var ring := a.ring_at(at)
		a._rings[ring].add_child(pr)
		pr.setup(a, str(p[0]), at, float(p[3]), ring)
		a._ring_bodies[ring].append(pr)
		a.props.append(pr)
		a._obstacles.append(Rect2(Vector2(at.x, at.z) - Vector2.ONE * 1.6, Vector2.ONE * 3.2))


## 옅은 석판 위에 큰 봉인 원: 둘레마다 고리와 살, 한가운데 육각 결속 문장
static func paint_floor(a: Arena, sts: Array) -> void:
	var pal: Dictionary = a._pal
	var tile := 2.0
	var n := int(a.edge_half * 2.0 / tile)
	for ix in n:
		for iz in n:
			var x0 := -a.edge_half + ix * tile
			var z0 := -a.edge_half + iz * tile
			var c := Vector3(x0 + tile * 0.5, 0, z0 + tile * 0.5)
			var st: SurfaceTool = sts[a.ring_at(c)]
			var h := (ix * 7 + iz * 13 + ix * iz) % 6
			var col: Color = (pal.floor_a as Color).lerp(pal.floor_b, h / 5.0)
			var g := 0.035
			a._quad(st, Vector3(x0, 0, z0), Vector3(x0 + tile, 0, z0 + tile), pal.grout)
			a._quad(st, Vector3(x0 + g, 0.008, z0 + g), Vector3(x0 + tile - g, 0.008, z0 + tile - g), col)
	var core: SurfaceTool = sts[0]
	var deep: Color = (pal.teal as Color)
	var pale := Color(0.86, 0.87, 0.81)
	a._ring_mesh(core, 0.0, 11.6, 0.014, pale, 72)
	a._ring_mesh(core, 10.9, 11.6, 0.020, deep, 72)
	a._ring_mesh(core, 10.5, 10.62, 0.020, pal.gold, 72)
	a._ring_mesh(core, 6.6, 6.95, 0.020, deep, 72)
	a._ring_mesh(core, 6.25, 6.35, 0.020, pal.gold, 72)
	for k in 6:
		var an := TAU * k / 6.0
		var d := Vector3(cos(an), 0, sin(an))
		var s := Vector3(-d.z, 0, d.x)
		var y := Vector3.UP * 0.026
		# 고리를 잇는 사슬 마디 셋
		for j in 3:
			var c0 := d * (7.6 + j * 1.05)
			a._tri(core, c0 - s * 0.32 + y, c0 + d * 0.48 + y, c0 + s * 0.32 + y, deep)
			a._tri(core, c0 - s * 0.32 + y, c0 + s * 0.32 + y, c0 - d * 0.48 + y, deep)
		a._tri(core, d * 5.9 + y, d * 2.6 + s * 0.8 + y, d * 2.6 - s * 0.8 + y, pal.gold if k % 2 == 0 else deep)
	a._ring_mesh(core, 1.7, 2.3, 0.030, pal.gold, 6)
	a._ring_mesh(core, 0.0, 1.1, 0.030, deep, 6)
	# 바깥 두 고리: 경계 띠 앞 얇은 봉인 선
	for r in [1, 2]:
		var st2: SurfaceTool = sts[r]
		a._ring_mesh(st2, a.rings[r] - 1.9, a.rings[r] - 1.6, 0.018, deep, 96)
		a._ring_mesh(st2, a.rings[r] - 1.35, a.rings[r] - 1.25, 0.018, pal.gold, 96)


## 가장자리: 옥빛 등을 얹은 돌 말뚝
static func floor_tail(a: Arena) -> void:
	var mesa := LowPoly.part(a._rings[0], LowPoly.cyl(16.0, 24.0, 26.0, 11, 3), a._mats.rock2, Vector3(0, -15.4, 0), Vector3.ZERO, 0.9, 5)
	mesa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in 4:
		for k in range(-4, 5):
			var along := k * 8.0
			var sg := -1.0 if side % 2 == 0 else 1.0
			var p := Vector3(along, 0, sg * (a.edge_half - 0.5)) if side < 2 else Vector3(sg * (a.edge_half - 0.5), 0, along)
			put(a._rings[3], "edge_post", a._mats, ArenaKit.at(p), false)


## 풍경: 옥빛 분화구 호수, 둘러싼 절벽과 폭포, 물에 반쯤 잠겨 잠든 산만 한 거상들
static func build_backdrop(a: Arena) -> void:
	var root := Node3D.new()
	root.name = "Crater"
	a.add_child(root)
	var water := LowPoly.mat(Color(0.16, 0.58, 0.62), 0.12, 0.1)
	var shallow := LowPoly.mat(Color(0.36, 0.76, 0.74), 0.2)
	var cliff := LowPoly.mat(Color(0.48, 0.50, 0.53), 0.95)
	var cliff2 := LowPoly.mat(Color(0.39, 0.42, 0.47), 0.95)
	RenderStyle.surface(cliff, "rock", 9.0)
	RenderStyle.surface(cliff2, "rock", 9.0)
	var grass := LowPoly.mat(Color(0.46, 0.66, 0.40), 0.95)
	var fall := StandardMaterial3D.new()
	fall.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fall.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fall.albedo_color = Color(0.94, 1.0, 1.0, 0.72)
	LowPoly.part(root, LowPoly.cyl(230, 230, 0.4, 48), water, Vector3(0, LAKE_Y, 0))
	LowPoly.part(root, LowPoly.cyl(44, 46, 0.3, 24), shallow, Vector3(0, LAKE_Y + 0.25, 0), Vector3.ZERO, 0.0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n := 22
	for i in n:
		var an := TAU * i / n + rng.randf_range(-0.05, 0.05)
		var d := rng.randf_range(150.0, 172.0)
		var h := rng.randf_range(44.0, 78.0)
		var w := rng.randf_range(24.0, 31.0)
		var p := Vector3(cos(an) * d, LAKE_Y + h * 0.5 - 2.0, sin(an) * d)
		LowPoly.part(root, LowPoly.cyl(w * 0.82, w, h, 9, 4), cliff if i % 2 else cliff2, p, Vector3(0, i * 31, 0), 2.0, i + 11)
		LowPoly.part(root, LowPoly.cyl(w * 0.72, w * 0.86, 3.0, 9), grass, p + Vector3.UP * (h * 0.5 + 0.8), Vector3(0, i * 31, 0), 1.0, i + 60)
		if i % 5 == 1:
			var inward := -Vector3(cos(an), 0, sin(an))
			var wf := LowPoly.part(root, LowPoly.box(Vector3(rng.randf_range(4.0, 7.0), h - 3.0, 0.6)), fall, p + inward * (w * 0.98), Vector3(0, rad_to_deg(atan2(inward.x, inward.z)), 0))
			wf.rotation.x = 0.03
	for m in root.get_children():
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 잠든 거상들: 보스와 같은 조각을 크게, 풍경 돌 색으로 (호수에 가슴까지 잠겨 제단을 바라본다)
	var M := {"stone": cliff, "c_stone": cliff, "c_stone2": LowPoly.mat(Color(0.60, 0.63, 0.64), 0.95), "c_dark": cliff2, "c_bronze": cliff2, "c_cloth": grass, "c_glow": cliff2}
	for i in 4:
		var an := TAU * i / 4.0 + 0.72
		var holder := Node3D.new()
		var d := 96.0 + 10.0 * (i % 2)
		holder.position = Vector3(cos(an) * d, LAKE_Y - 8.0 - 5.0 * (i % 2), sin(an) * d)
		holder.rotation = Vector3(deg_to_rad(10.0 + i * 3), atan2(-cos(an), -sin(an)) + (0.25 if i % 2 else -0.2), deg_to_rad([5, -9, 3, 8][i]))
		holder.scale = Vector3.ONE * (9.5 + i % 2 * 2.0)
		root.add_child(holder)
		for part in [["torso", Transform3D.IDENTITY], ["head", Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 2.75, 0.05))],
				["pauldron", Transform3D(Basis(), ColossusRig.SHOULDER)], ["pauldron", Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), ColossusRig.SHOULDER * Vector3(-1, 1, 1))]]:
			ArenaKit.put(ColossusRig.KIT, holder, part[0], M, part[1], false)
	LowPoly.merge_static(root)
