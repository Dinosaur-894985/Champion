class_name SpireLayout
extends RefCounted
## 승천의 탑 (배치·테마 "spire"): 하늘을 나는 이무기 보스전 전용 맵. 맵 고르기에는 나오지 않는다.
## 넓게 퍼진 다른 맵과 달리 위로 솟은 맵이다.
## - 가운데 팔각 탑(33m)을 둥근 발코니 세 층(8.5 / 17 / 25.5m)이 감싼다. 1층은 서쪽 반, 2층은 동쪽 반, 3층은 둘레 전체.
## - 탑과 발코니 사이를 끝까지 치솟는 바람 기둥 둘, 층과 층을 잇는 바람 발판, 나선으로 도는 돌판 둘,
##   떠 있는 바위 여섯(아이템 자리), 짚라인 둘. 벽을 못 타는 캐릭터도 꼭대기까지 갈 수 있다.
## - 단계마다 아래에서 폭풍이 차올라 아래층을 삼킨다. 빠지면 바람이 위로 던져 올린다 (SpireMotion).
## 겉모습은 블렌더 조각 (assets/arena/spire_kit.glb, tools/blender/make_imugi.py).

const KIT := "res://assets/arena/spire_kit.glb"
const HALF := 20.0                # 바닥 층(둥근 마당) 반지름
const RINGS := [8.0, 12.0, 16.0, 20.0]
const TIERS := [0.0, 8.5, 17.0, 25.5]
const R_IN := 6.4                # 발코니 안쪽·바깥쪽 반지름
const R_OUT := 11.6
const R_MID := 9.0
const THICK := 0.75
const SPIRE_R := 3.2
const TOP := 33.0
const DRAFT_R := 4.8
const DRAFT_TOP := 28.0
const ISLET_R := 18.6
## 층마다 발코니 조각의 가운데 각도 (한 조각 30도, 0도 = 동쪽 +X, 90도 = 남쪽 +Z)
const SEGS := {
	1: [105, 135, 165, 195, 225, 255],
	2: [-75, -45, -15, 15, 45, 75],
	3: [-60, -30, 0, 30, 60, 120, 150, 180, 210, 240],
}
## 떠 있는 바위: [이름, 층, 각도, 높이]
const ISLETS := [
	["남동쪽 바위", 1, 45, 10.0], ["북동쪽 바위", 1, 315, 10.0],
	["남서쪽 바위", 2, 135, 19.0], ["북서쪽 바위", 2, 225, 19.0],
	["꼭대기 남쪽 바위", 3, 70, 27.5], ["꼭대기 북쪽 바위", 3, 250, 27.5],
]
## 바람 발판: [층, 각도, 반지름, 내려앉는 (각도, 반지름, 높이), 꼭대기 높이]
const PADS := [
	[0, 20, 14.5, [45, ISLET_R, 10.0], 13.5], [0, 340, 14.5, [315, ISLET_R, 10.0], 13.5],
	[0, 160, 14.0, [160, R_MID, 8.5], 12.0], [0, 200, 14.0, [200, R_MID, 8.5], 12.0],
	[1, 110, R_MID, [70, R_MID, 17.0], 20.5], [1, 250, R_MID, [290, R_MID, 17.0], 20.5],
	[3, 56, R_MID, [70, ISLET_R, 27.5], 30.5], [3, 250, R_MID, [250, ISLET_R, 27.5], 30.5],
	[2, 84, R_MID, [120, R_MID, 25.5], 29.0], [2, 276, R_MID, [232, R_MID, 25.5], 29.0],
]
## 숨는 기둥: [층, 각도, 반지름]
const COVERS := [
	[0, 70, 12.5], [0, 110, 12.5], [0, 250, 12.5], [0, 290, 12.5], [0, 0, 11.0], [0, 180, 11.0],
	[1, 135, 9.9], [1, 180, 9.9], [1, 225, 9.9],
	[2, -45, 9.9], [2, 0, 9.9], [2, 45, 9.9],
	[3, 40, 9.9], [3, 140, 9.9], [3, 220, 9.9], [3, -40, 9.9],
]
const ZIPS := [["zip_top_s", 70, 27.5, 135, 19.0], ["zip_top_n", 250, 27.5, 315, 10.0]]

const LAYOUT := {"name": "승천의 탑", "blocks": [], "ramps": [], "lifts": [], "ziplines": [], "jump_links": [], "top_links": [],
	"pads": [], "safe_spots": [Vector3(0, 0.1, 15), Vector3(0, 0.1, -15), Vector3(15, 0.1, 0), Vector3(-15, 0.1, 0)],
	"half": HALF, "rings": RINGS}

## 맑은 새벽 하늘빛 위의 상아색 탑. 옥빛 테와 붉은 옻칠이 층을 알려 주고, 짙은 남색 이무기가 또렷하게 보인다
const THEME := {"name": "승천의 탑", "turn": 0,
	"pal": {"floor_a": Color(0.88, 0.84, 0.80), "floor_b": Color(0.82, 0.78, 0.77), "grout": Color(0.58, 0.55, 0.62),
		"teal": Color(0.10, 0.50, 0.46), "coral": Color(0.86, 0.34, 0.28), "navy": Color(0.20, 0.20, 0.42),
		"gold": Color(0.94, 0.74, 0.38), "stone": Color(0.93, 0.89, 0.84), "stone2": Color(0.81, 0.77, 0.77),
		"rock": Color(0.50, 0.46, 0.56), "leaf": Color(0.44, 0.62, 0.44), "sand": Color(0.90, 0.85, 0.78),
		"window": Color(0.16, 0.20, 0.36)}}
const ENV := {"top": Color(0.26, 0.42, 0.84), "horizon": Color(1.0, 0.86, 0.84), "ground_h": Color(0.86, 0.80, 0.92),
	"ground_b": Color(0.30, 0.34, 0.58), "ambient": Color(0.84, 0.84, 0.96), "fog": Color(0.95, 0.86, 0.91),
	"fog_density": 0.0022, "sun_rot": Vector3(-42, -52, 0), "sun": Color(1.0, 0.92, 0.80), "sun_energy": 1.15,
	"saturation": 1.1, "exposure": 0.80, "exposure_web": 0.6, "clouds": 0.55, "fill": Color(0.66, 0.74, 1.0),
	"grade_lo": Color(-0.01, 0.0, 0.05), "grade_hi": Color(0.03, 0.012, 0.0)}


static func at(deg: float, r: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a) * r, y, sin(a) * r)


## 가운데에서 본 각도 (0~360)
static func deg_of(p: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(p.z, p.x)), 360.0)


## 층 t 의 각도 deg 자리에 발코니가 있나 (바닥 층은 늘 있다)
static func has_deck(t: int, deg: float) -> bool:
	if t == 0:
		return true
	for s in SEGS[t]:
		if absf(wrapf(deg - float(s), -180.0, 180.0)) <= 15.01:
			return true
	return false


## 층 t 에서 deg 에 가장 가까운, 발코니가 있는 각도 (끝에서 margin 도 안쪽)
static func near_deck(t: int, deg: float, margin := 5.0) -> float:
	if t == 0:
		return deg
	var best := deg
	var best_d := INF
	for s in SEGS[t]:
		var off := wrapf(deg - float(s), -180.0, 180.0)
		var lo := -15.0 if has_deck(t, float(s) - 20.0) else -15.0 + margin
		var hi := 15.0 if has_deck(t, float(s) + 20.0) else 15.0 - margin
		var k := clampf(off, lo, hi)
		if absf(off - k) < best_d:
			best_d = absf(off - k)
			best = float(s) + k
	return best


static func setup_mats(M: Dictionary) -> void:
	M.slate = LowPoly.mat(Color(0.34, 0.36, 0.52), 0.85)
	RenderStyle.surface(M.slate, "stone")
	M.brass = LowPoly.mat(Color(0.82, 0.62, 0.32), 0.5, 0.45)
	var g := StandardMaterial3D.new()     # 탑에 흐르는 결속 결 (옥빛)
	g.albedo_color = Color(0.45, 0.96, 0.84)
	g.emission_enabled = true
	g.emission = Color(0.24, 0.90, 0.74)
	g.emission_energy_multiplier = 1.4
	M.tech_glow = g


static func put(p: Node3D, name: String, M: Dictionary, xf := Transform3D.IDENTITY, shadow := true) -> MeshInstance3D:
	return ArenaKit.put(KIT, p, name, M, xf, shadow)


static func turned(deg: float, pos := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(deg)), pos)


## 바닥 층: 탑을 둘러싼 둥근 마당 (반지름 20). 돌을 부챗살로 깔고, 이무기 비늘 띠가 탑을 감아 돈다
static func build_floor(a: Arena) -> void:
	var pal: Dictionary = a._pal
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	a._ring_mesh(st, 0.0, HALF, 0.0, pal.grout, 72)
	var bands := [2.4, 4.4, 6.3, 6.9, 9.0, 11.2, 13.4, 15.2, 16.0, 18.0, 19.3]
	for b in bands.size() - 1:
		var r0: float = bands[b] + 0.03
		var r1: float = bands[b + 1] - 0.03
		if r1 - r0 < 0.9:
			a._ring_mesh(st, r0, r1, 0.01, pal.teal, 72)
			a._ring_mesh(st, r0 - 0.02, r0 + 0.1, 0.02, pal.gold, 72)
			continue
		var n := int(TAU * (r0 + r1) * 0.5 / 2.3)
		var gap := 0.03 / r0
		for k in n:
			var a0 := TAU * (k + (b % 2) * 0.5) / n + gap
			var a1 := TAU * (k + 1 + (b % 2) * 0.5) / n - gap
			var am := (a0 + a1) * 0.5
			var c: Color = (pal.floor_a as Color).lerp(pal.floor_b, ((k * 7 + b * 5 + k * b) % 6) / 5.0)
			var y := Vector3.UP * 0.008
			var i0 := Vector3(cos(a0), 0, sin(a0))
			var i1 := Vector3(cos(am), 0, sin(am))
			var i2 := Vector3(cos(a1), 0, sin(a1))
			for q in [[i0, i1], [i1, i2]]:
				a._tri(st, q[0] * r0 + y, q[0] * r1 + y, q[1] * r1 + y, c)
				a._tri(st, q[0] * r0 + y, q[1] * r1 + y, q[1] * r0 + y, c)
	a._ring_mesh(st, 19.3, HALF - 0.05, 0.012, pal.teal, 72)
	a._ring_mesh(st, 19.2, 19.32, 0.02, pal.gold, 72)
	var up := Vector3.UP * 0.024
	for k in 54:
		var deg := k * 10.0
		var r := 7.8 + k * 0.125
		var w := 0.95 - 0.5 * absf(k / 53.0 - 0.35)
		var c := at(deg, r)
		var fwd := at(deg + 90.0, 1.0)
		var out := at(deg, 1.0)
		var col: Color = pal.teal if k % 2 == 0 else (pal.navy as Color).lerp(pal.teal, 0.4)
		a._tri(st, c - out * w + up, c + fwd * 1.05 + up, c + out * w + up, col)
		a._tri(st, c - out * w + up, c + out * w + up, c - fwd * 0.35 + up, pal.gold)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = a._mats.floor
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a._rings[0].add_child(mi)
	var pts := PackedVector3Array()
	for k in 32:
		var p := at(k * 11.25, HALF)
		pts.append(p)
		pts.append(p + Vector3.DOWN)
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	a._rings[0].add_child(body)
	a._ring_bodies[0].append(body)
	for l in [[HALF, HALF - 0.1, 0.9, -0.46, a._mats.slate], [HALF + 0.12, HALF + 0.12, 0.16, -0.95, a._mats.brass]]:
		var rim := LowPoly.part(a._rings[0], LowPoly.cyl(l[0], l[1], l[2], 48), l[4], Vector3(0, l[3], 0))
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesa := LowPoly.part(a._rings[0], LowPoly.cyl(19.4, 11.0, 40.0, 13, 5), a._mats.rock2, Vector3(0, -21.0, 0), Vector3.ZERO, 0.9, 5)
	mesa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 16:
		put(a._rings[0], "lamp", a._mats, ArenaKit.at(at(k * 22.5 + 11.25, HALF - 0.4)), false)


## 풍경: 폭풍 구름을 뚫고 솟은 뾰족 봉우리들과, 부러진 채 떠 있는 다른 탑들
static func build_backdrop(a: Arena) -> void:
	var root := Node3D.new()
	root.name = "Peaks"
	a.add_child(root)
	var rock := LowPoly.mat(Color(0.52, 0.47, 0.62), 0.95)
	var rock2 := LowPoly.mat(Color(0.42, 0.39, 0.56), 0.95)
	RenderStyle.surface(rock, "rock", 9.0)
	RenderStyle.surface(rock2, "rock", 9.0)
	var grass := LowPoly.mat(Color(0.50, 0.66, 0.50), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 17:
		var an := TAU * i / 17.0 + rng.randf_range(-0.12, 0.12)
		var d := rng.randf_range(92.0, 170.0)
		var h := rng.randf_range(56.0, 104.0)
		var w := rng.randf_range(8.0, 16.0)
		var p := Vector3(cos(an) * d, -26.0 + h * 0.5, sin(an) * d)
		LowPoly.part(root, LowPoly.cyl(w * 0.45, w, h, 8, 5), rock if i % 2 else rock2, p, Vector3(rng.randf_range(-4, 4), i * 37, rng.randf_range(-4, 4)), 1.8, i + 21)
		LowPoly.part(root, LowPoly.cyl(w * 0.2, w * 0.5, 3.4, 8), grass, p + Vector3.UP * (h * 0.5 + 0.9), Vector3(0, i * 37, 0), 0.7, i + 90)
	for i in 5:
		var an := TAU * i / 5.0 + 0.35
		var d := 62.0 + 13.0 * (i % 3)
		var isl := Node3D.new()
		isl.position = Vector3(cos(an) * d, 6.0 + i * 8.0, sin(an) * d)
		isl.rotation = Vector3(deg_to_rad([6, -5, 8, -7, 4][i]), i * 1.3, deg_to_rad([-8, 6, 5, 9, -6][i]))
		root.add_child(isl)
		put(isl, "islet", a._mats, ArenaKit.at(Vector3.ZERO, Vector3.ONE * 3.4), false)
		put(isl, "spire_a" if i % 2 else "spire_b", a._mats, ArenaKit.at(Vector3.ZERO), false)
		put(isl, "spire_b", a._mats, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 5.4, 0)), false)
		if i % 2 == 0:
			for s in 4:
				put(isl, "deck_seg", a._mats, turned(s * 30.0 + i * 40.0, Vector3(0, 6.0, 0)), false)
	for m in root.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	LowPoly.merge_static(root)
