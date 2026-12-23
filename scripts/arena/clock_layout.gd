class_name ClockLayout
extends RefCounted
## F 거대 시계탑 (배치 f, 테마 clock): 아주 큰 시계탑 안, 시계판 바닥 위에서 싸운다.
## - 도는 톱니바퀴 계단 넷을 밟고 태엽 탑(5.25m)에 오른다. 톱니는 천천히 돌며 위에 선 사람도 함께 돌린다.
## - 20초마다 종이 울리면 길이 바뀐다: 하늘의 시곗바늘 다리가 90도 돌아 탑끼리 잇다가 시계함끼리 잇고,
##   시계함 앞 종 계단(기둥 넷)은 높낮이 차례를 뒤집는다 (ClockMotion).
## - 톱니 승강기(바구니 넷이 달린 큰 바퀴)는 쉬지 않고 돌며 시계함 옆을 지나고, 바깥 고리엔 큰 추가 오간다.
## 점대칭. 겉모습은 블렌더 조각 (assets/arena/clock_kit.glb, tools/blender/make_clock.py).

const TOP := 5.25
const HAND_TOP := 6.35          # 시곗바늘 다리 윗면 (탑에서 한 번 뛰어오르는 높이, 종 계단 위로 머리가 걸리지 않게)
const HAND_LEN := 24.8
const HAND_W := 2.2
const PISTON_X := [-3.3, -1.1, 1.1, 3.3]
const PISTON_Z := 11.9
const PISTON := Vector2(2.0, 1.6)
const PISTON_H := [1.2, 2.35, 3.5, 4.6]
const WHEEL := Vector3(9.65, 5.35, -14.6)
const WHEEL_R := 4.2
const PEND_Z := 20.5

const BLOCKS := [
	{"id": "cabinet_n", "c": Vector2(0, -14.6), "s": Vector2(9, 3.6), "base": 0.0, "h": TOP, "style": "cabinet", "pickup": "북쪽 시계함 위"},
	{"id": "cabinet_s", "c": Vector2(0, 14.6), "s": Vector2(9, 3.6), "base": 0.0, "h": TOP, "style": "cabinet", "pickup": "남쪽 시계함 위"},
	{"id": "tower_w", "c": Vector2(-14.4, 0), "s": Vector2(3.2, 3.2), "base": 0.0, "h": TOP, "style": "spring", "pickup": "서쪽 태엽 탑"},
	{"id": "tower_e", "c": Vector2(14.4, 0), "s": Vector2(3.2, 3.2), "base": 0.0, "h": TOP, "style": "spring", "pickup": "동쪽 태엽 탑"},
	# 톱니 계단 (서쪽은 남쪽에서, 동쪽은 북쪽에서 감아 오른다)
	{"id": "gear_w1", "c": Vector2(-8.4, 6.0), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 1.2, "style": "gear", "spin": 0.35, "no_climb": true},
	{"id": "gear_w2", "c": Vector2(-11.3, 6.6), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 2.4, "style": "gear", "spin": -0.35, "no_climb": true},
	{"id": "gear_w3", "c": Vector2(-14.2, 6.4), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 3.6, "style": "gear", "spin": 0.35, "no_climb": true},
	{"id": "gear_w4", "c": Vector2(-14.4, 3.4), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 4.75, "style": "gear", "spin": -0.35, "no_climb": true},
	{"id": "gear_e1", "c": Vector2(8.4, -6.0), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 1.2, "style": "gear", "spin": 0.35, "no_climb": true},
	{"id": "gear_e2", "c": Vector2(11.3, -6.6), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 2.4, "style": "gear", "spin": -0.35, "no_climb": true},
	{"id": "gear_e3", "c": Vector2(14.2, -6.4), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 3.6, "style": "gear", "spin": 0.35, "no_climb": true},
	{"id": "gear_e4", "c": Vector2(14.4, -3.4), "s": Vector2(2.8, 2.8), "base": 0.0, "h": 4.75, "style": "gear", "spin": -0.35, "no_climb": true},
	# 태엽 감는 단
	{"id": "winder_w", "c": Vector2(-14.5, -8.0), "s": Vector2(4, 4), "base": 0.0, "h": 2.4, "style": "winder", "pickup": "서쪽 태엽 단"},
	{"id": "step_w", "c": Vector2(-14.5, -11.2), "s": Vector2(2.4, 2.0), "base": 0.0, "h": 1.2, "style": "step"},
	{"id": "winder_e", "c": Vector2(14.5, 8.0), "s": Vector2(4, 4), "base": 0.0, "h": 2.4, "style": "winder", "pickup": "동쪽 태엽 단"},
	{"id": "step_e", "c": Vector2(14.5, 11.2), "s": Vector2(2.4, 2.0), "base": 0.0, "h": 1.2, "style": "step"},
	# 달리는 벽
	{"id": "runwall_w", "c": Vector2(-20.5, -13.0), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "runwall_e", "c": Vector2(20.5, 13.0), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	# 부서지는 괘종시계
	{"id": "case_sw", "c": Vector2(-19.5, 12.5), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 5.0, "style": "obelisk", "pickup": "남서쪽 괘종시계"},
	{"id": "case_ne", "c": Vector2(19.5, -12.5), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 5.0, "style": "obelisk", "pickup": "북동쪽 괘종시계"},
	{"id": "case_nw", "c": Vector2(-21.0, -21.0), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 4.2, "style": "obelisk"},
	{"id": "case_se", "c": Vector2(21.0, 21.0), "s": Vector2(1.8, 1.8), "base": 0.0, "h": 4.2, "style": "obelisk"},
	{"id": "chest_w", "c": Vector2(-24.6, 8.0), "s": Vector2(1.6, 3), "base": 0.0, "h": 1.1, "style": "chest"},
	{"id": "chest_e", "c": Vector2(24.6, -8.0), "s": Vector2(1.6, 3), "base": 0.0, "h": 1.1, "style": "chest"},
]
const ZIPLINES := [
	{"id": "zip_nw", "a": Vector3(-3.9, TOP + 2.45, -14.6), "b": Vector3(-13.4, 2.4 + 2.3, -8.8), "from": "cabinet_n", "to": "winder_w"},
	{"id": "zip_se", "a": Vector3(3.9, TOP + 2.45, 14.6), "b": Vector3(13.4, 2.4 + 2.3, 8.8), "from": "cabinet_s", "to": "winder_e"},
]
const JUMP_LINKS := [["gear_w1", "gear_w2"], ["gear_w2", "gear_w3"], ["gear_w3", "gear_w4"], ["gear_w4", "tower_w"],
	["gear_e1", "gear_e2"], ["gear_e2", "gear_e3"], ["gear_e3", "gear_e4"], ["gear_e4", "tower_e"],
	["step_w", "winder_w"], ["step_e", "winder_e"]]
const PADS := [
	{"id": "pad_w", "c": Vector2(-9.5, -7.0), "to": Vector3(-14.4, TOP, 0), "apex": 7.8, "area": "tower_w"},
	{"id": "pad_e", "c": Vector2(9.5, 7.0), "to": Vector3(14.4, TOP, 0), "apex": 7.8, "area": "tower_e"},
	{"id": "pad_ow", "c": Vector2(-21.5, -3.0), "to": Vector3(-2.4, 0, -3.0), "apex": 9.6, "area": "ground"},
	{"id": "pad_oe", "c": Vector2(21.5, 3.0), "to": Vector3(2.4, 0, 3.0), "apex": 9.6, "area": "ground"},
]
const SAFE_SPOTS := [Vector3(0, 0.1, 4.5), Vector3(0, 0.1, -4.5), Vector3(-2.2, 0.1, 0), Vector3(2.2, 0.1, 0)]
const MIX := [
	{"style": "chest", "s": Vector2(1.6, 3.0), "h": 1.1, "w": 3.0},
	{"style": "step", "s": Vector2(2.4, 2.4), "h": 1.2, "w": 2.0},
	{"style": "winder", "s": Vector2(3.0, 3.0), "h": 2.4, "w": 1.0, "max": 1},
	{"style": "obelisk", "s": Vector2(1.8, 1.8), "h": 4.4, "w": 1.0, "max": 1},
]
const SAY := {"warn": {1: "톱니와 종 계단이 곧 떨어진다! 시계판 위로!"}}

const LAYOUT := {"name": "F 거대 시계탑", "blocks": BLOCKS, "ramps": [], "lifts": [], "ziplines": ZIPLINES,
	"jump_links": JUMP_LINKS, "top_links": [], "pads": PADS, "safe_spots": SAFE_SPOTS, "mix_kinds": MIX, "say": SAY,
	"clockwork": true}

## 크림색 벽과 호두나무, 따뜻한 놋쇠가 주인공. 청록은 유리와 천에만
const THEME := {"name": "거대 시계탑", "turn": 0,
	"pal": {"floor_a": Color(0.62, 0.44, 0.29), "floor_b": Color(0.55, 0.38, 0.25), "grout": Color(0.34, 0.22, 0.15),
		"teal": Color(0.12, 0.44, 0.46), "coral": Color(0.82, 0.40, 0.24), "navy": Color(0.14, 0.18, 0.30),
		"gold": Color(0.93, 0.71, 0.36), "stone": Color(0.93, 0.87, 0.75), "stone2": Color(0.80, 0.71, 0.57),
		"rock": Color(0.36, 0.25, 0.18), "leaf": Color(0.40, 0.52, 0.30), "sand": Color(0.90, 0.80, 0.62),
		"window": Color(0.10, 0.24, 0.30)}}
const ENV := {"top": Color(0.62, 0.70, 0.82), "horizon": Color(1.0, 0.90, 0.74), "ground_h": Color(0.92, 0.78, 0.58),
	"ground_b": Color(0.52, 0.38, 0.26), "ambient": Color(0.95, 0.87, 0.76), "fog": Color(1.0, 0.90, 0.74),
	"fog_density": 0.0022, "sun_rot": Vector3(-50, 34, 0), "sun": Color(1.0, 0.90, 0.72), "sun_energy": 1.0,
	"saturation": 1.08, "exposure": 0.80, "exposure_web": 0.56, "clouds": 0.2, "fill": Color(0.62, 0.78, 0.95),
	"grade_lo": Color(0.0, 0.0, 0.03), "grade_hi": Color(0.03, 0.015, -0.02)}


static func setup_mats(M: Dictionary) -> void:
	M.floor = RenderStyle.surface((M.vcolor as StandardMaterial3D).duplicate(), "wood", 3.0)
	(M.floor as StandardMaterial3D).roughness = 0.55
	M.brass = LowPoly.mat(Color(0.86, 0.64, 0.31), 0.40, 0.55)
	M.brass2 = LowPoly.mat(Color(0.66, 0.44, 0.24), 0.48, 0.5)   # 구릿빛 (두 번째 톱니)
	M.metal = LowPoly.mat(Color(0.26, 0.28, 0.33), 0.5, 0.4)
	M.stone = LowPoly.mat(Color(0.93, 0.87, 0.75), 0.85)
	M.stone2 = LowPoly.mat(Color(0.82, 0.73, 0.59), 0.85)
	M.wood = LowPoly.mat(Color(0.50, 0.31, 0.19), 0.6)
	M.wood_dark = LowPoly.mat(Color(0.31, 0.19, 0.13), 0.6)
	for k in ["wood", "wood_dark"]:
		RenderStyle.surface(M[k], "wood")
	var dial := StandardMaterial3D.new()   # 뒤에서 빛이 비치는 우윳빛 시계판
	dial.albedo_color = Color(1.0, 0.95, 0.82)
	dial.emission_enabled = true
	dial.emission = Color(1.0, 0.88, 0.64)
	dial.emission_energy_multiplier = 0.75
	M.dial = dial


static func put(p: Node3D, name: String, M: Dictionary, xf := Transform3D.IDENTITY, shadow := true, swap := {}) -> MeshInstance3D:
	return ArenaKit.put(ArenaKit.CLOCK, p, name, M, xf, shadow, swap)


## 움직이는 장치가 차지하는 바닥 (좌우 뒤집기까지 적용). 판 바꾸기 구조물이 여기 서지 않는다
static func keep_clear(a: Arena) -> Array:
	if a.layout != "f":
		return []
	var out := []
	for s in [-1.0, 1.0]:
		out.append(_rect(a, Vector2(0, s * PISTON_Z), Vector2(9.0, PISTON.y + 0.2)))
		out.append(_rect(a, Vector2(-s * WHEEL.x, -s * WHEEL.z), Vector2(WHEEL_R * 2.0 + 2.0, 2.2)))
		out.append(_rect(a, Vector2(0, s * PEND_Z), Vector2(28.0, 3.2)))
	return out


static func _rect(a: Arena, c: Vector2, s: Vector2) -> Rect2:
	return Rect2(a._xf2(c) - s * 0.5, s)


# ---------------- 구조물 겉모습 ----------------

## 도는 톱니 계단: 둥근 기둥 충돌 + 위에 선 몸을 함께 돌리는 속도. 톱니는 ClockMotion 이 돌린다
static func gear_block(a: Arena, center: Vector3, size: Vector3, b: Dictionary) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = size.x * 0.5
	sh.height = size.y
	col.shape = sh
	body.add_child(col)
	body.position = center
	body.set_meta("no_climb", true)
	var spin := float(b.spin) * (-1.0 if a.mirrored else 1.0)
	body.constant_angular_velocity = Vector3(0, spin, 0)
	a._cur.add_child(body)
	a._register_body(body)
	var foot := Vector3(center.x, center.y - size.y * 0.5, center.z)
	put(a._cur, "gear_post", a._mats, ArenaKit.at(foot, Vector3(1, (size.y - 0.35) / 1.0, 1)))
	var top := Node3D.new()
	top.position = foot + Vector3.UP * size.y
	top.set_meta("no_merge", true)
	top.set_meta("spin", spin)
	top.add_to_group("clock_gear")
	a._cur.add_child(top)
	put(top, "gear_step", a._mats, ArenaKit.at(Vector3.ZERO, Vector3(size.x / 2.8, 1, size.z / 2.8)), true, {"brass": "brass2"} if spin < 0.0 else {})
	LowPoly.merge_static(top)


static func block(a: Arena, center: Vector3, size: Vector3, b: Dictionary) -> bool:
	var M: Dictionary = a._mats
	var p: Node3D = a._cur
	var at := Vector3(center.x, center.y - size.y * 0.5, center.z)
	match b.style:
		"cabinet":
			put(p, "cabinet", M, ArenaKit.at(at, Vector3(size.x / 9.0, size.y / 5.25, size.z / 3.6), 180.0 if center.z > 0.0 else 0.0))
		"spring":
			put(p, "spring", M, ArenaKit.at(at, Vector3(size.x / 3.2, size.y / 5.25, size.z / 3.2), 90.0 if center.x < 0.0 else -90.0))
		"winder":
			put(p, "winder", M, ArenaKit.at(at, Vector3(size.x / 4.0, size.y / 2.4, size.z / 4.0)))
		"step":
			put(p, "step", M, ArenaKit.at(at, Vector3(size.x / 2.4, size.y / 1.2, size.z / 2.0)))
		"chest":
			put(p, "chest", M, ArenaKit.at(at, Vector3(size.x / 1.6, size.y / 1.1, size.z / 3.0)))
		"runwall":
			put(p, "pipewall", M, ArenaKit.at(at, Vector3(size.x / 0.6, size.y / 4.0, size.z / 6.0)))
		_:
			return false
	return true


## 부서지는 괘종시계 (BreakablePillar: 밑동이 원점)
static func longcase(v: Node3D, s: Vector3, M: Dictionary) -> void:
	put(v, "longcase", M, ArenaKit.at(Vector3.ZERO, Vector3(s.x / 1.8, s.y / 5.0, s.z / 1.8)))


# ---------------- 바닥 ----------------

## 가운데는 상아빛 시계판(로마 숫자), 바깥은 쪽마루
static func paint_floor(a: Arena, sts: Array) -> void:
	var pal: Dictionary = a._pal
	var tile := 1.8
	var n := int(a.edge_half * 2.0 / tile)
	for ix in n:
		for iz in n:
			var x0 := -a.edge_half + ix * tile
			var z0 := -a.edge_half + iz * tile
			var rects := _split(a, x0, z0, tile)
			var flip := (ix + iz) % 2 == 0
			for rc in rects:
				var st: SurfaceTool = sts[a.ring_at(Vector3(rc.get_center().x, 0, rc.get_center().y))]
				a._quad(st, Vector3(rc.position.x, 0, rc.position.y), Vector3(rc.end.x, 0, rc.end.y), pal.grout)
				# 쪽마루: 한 칸에 널 넷, 칸마다 결을 엇갈린다
				for k in 4:
					var u0 := tile * k / 4.0 + 0.02
					var u1 := tile * (k + 1) / 4.0 - 0.02
					var pr := Rect2(x0 + u0, z0 + 0.02, u1 - u0, tile - 0.04) if flip else Rect2(x0 + 0.02, z0 + u0, tile - 0.04, u1 - u0)
					pr = pr.intersection(rc)
					if pr.size.x < 0.02 or pr.size.y < 0.02:
						continue
					var h := (ix * 31 + iz * 17 + k * 7) % 9
					var col: Color = (pal.floor_a as Color).lerp(pal.floor_b, h / 8.0)
					a._quad(st, Vector3(pr.position.x, 0.008, pr.position.y), Vector3(pr.end.x, 0.008, pr.end.y), col)
	var core: SurfaceTool = sts[0]
	var cream := Color(0.92, 0.87, 0.75)
	var ink := Color(0.16, 0.17, 0.26)
	a._ring_mesh(core, 0.0, 10.6, 0.014, cream, 72)
	a._ring_mesh(core, 10.1, 10.6, 0.022, pal.gold, 72)
	a._ring_mesh(core, 9.75, 9.85, 0.022, ink, 72)
	a._ring_mesh(core, 6.35, 6.45, 0.022, ink, 72)
	a._ring_mesh(core, 3.0, 3.35, 0.022, pal.gold, 48)
	a._ring_mesh(core, 0.0, 3.0, 0.020, pal.teal, 48)
	a._ring_mesh(core, 2.5, 2.62, 0.026, pal.gold, 48)
	# 분 눈금
	for k in 60:
		var big := k % 5 == 0
		_ray(a, core, TAU * k / 60.0, 9.2 if big else 9.45, 9.75, 0.11 if big else 0.04, 0.024, ink)
	# 로마 숫자 (바깥을 위로)
	var numerals := ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
	for k in 12:
		_numeral(a, core, TAU * k / 12.0, 6.95, 8.85, numerals[k], ink)
	# 안쪽 별 무늬: 뾰족한 살 열둘
	for k in 12:
		var an := TAU * k / 12.0
		var d := Vector3(sin(an), 0, -cos(an))
		var sd := Vector3(-d.z, 0, d.x)
		var ln := 5.9 if k % 3 == 0 else 4.7
		var y := Vector3.UP * 0.026
		var wd := 0.42 if k % 3 == 0 else 0.26
		a._tri(core, d * 3.4 - sd * wd + y, d * 3.4 + y, d * ln + y, pal.coral if k % 3 == 0 else pal.gold)
		a._tri(core, d * 3.4 + y, d * 3.4 + sd * wd + y, d * ln + y, (pal.coral if k % 3 == 0 else pal.gold).darkened(0.18))
	# 가운데: 결속 육각 고리
	a._ring_mesh(core, 1.2, 1.6, 0.03, pal.gold, 6)
	a._ring_mesh(core, 0.0, 0.55, 0.03, pal.gold, 6)


## 타일을 고리 경계에서 자른다 (고리가 무너질 때 바닥 무늬도 딱 맞게)
static func _split(a: Arena, x0: float, z0: float, tile: float) -> Array:
	var out := [Rect2(x0, z0, tile, tile)]
	for d in a.rings:
		for s in [-1.0, 1.0]:
			var v: float = d * s
			var next := []
			for r in out:
				if v > r.position.x + 0.01 and v < r.end.x - 0.01:
					next.append(Rect2(r.position.x, r.position.y, v - r.position.x, r.size.y))
					next.append(Rect2(v, r.position.y, r.end.x - v, r.size.y))
				else:
					next.append(r)
			out = next
			next = []
			for r in out:
				if v > r.position.y + 0.01 and v < r.end.y - 0.01:
					next.append(Rect2(r.position.x, r.position.y, r.size.x, v - r.position.y))
					next.append(Rect2(r.position.x, v, r.size.x, r.end.y - v))
				else:
					next.append(r)
			out = next
	return out


static func _ray(a: Arena, st: SurfaceTool, an: float, r0: float, r1: float, hw: float, y: float, col: Color) -> void:
	var d := Vector3(sin(an), 0, -cos(an))
	var s := Vector3(-d.z, 0, d.x) * hw
	var u := Vector3.UP * y
	_strip(a, st, d * r0 - s + u, d * r0 + s + u, d * r1 + s + u, d * r1 - s + u, col)


static func _strip(a: Arena, st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	a._tri(st, p0, p1, p2, col)
	a._tri(st, p0, p2, p3, col)


## 숫자 한 자리: 획(I)·빗금(V, X)을 r0~r1 사이에 그린다
static func _numeral(a: Arena, st: SurfaceTool, an: float, r0: float, r1: float, text: String, col: Color) -> void:
	var w := {"I": 0.36, "V": 0.85, "X": 0.85}
	var total := 0.0
	for ch in text:
		total += float(w[ch])
	var d := Vector3(sin(an), 0, -cos(an))
	var s := Vector3(-d.z, 0, d.x)
	var u := Vector3.UP * 0.024
	var x := -total * 0.5
	for ch in text:
		var cw: float = w[ch]
		var c := x + cw * 0.5
		var h := cw * 0.5 - 0.13
		var strokes := []   # [아래 x, 위 x, 굵기]
		match ch:
			"I":
				strokes = [[c, c, 0.09]]
			"V":
				strokes = [[c, c - h, 0.1], [c, c + h, 0.05]]
			"X":
				strokes = [[c - h, c + h, 0.05], [c + h, c - h, 0.1]]
		for k in strokes:
			var b0: Vector3 = d * r0 + s * k[0] + u
			var b1: Vector3 = d * r1 + s * k[1] + u
			var hw: Vector3 = s * k[2]
			_strip(a, st, b0 - hw, b0 + hw, b1 + hw, b1 - hw, col)
		x += cw
	# 위아래 가는 가로획
	for r in [r0, r1]:
		var m: Vector3 = d * r + u
		var e: Vector3 = s * (total * 0.5 - 0.04)
		_strip(a, st, m - e - d * 0.035, m + e - d * 0.035, m + e + d * 0.035, m - e + d * 0.035, col)


## 바닥 밑 큰 톱니(가장자리 이빨)와 가장자리 등불 기둥
static func floor_tail(a: Arena) -> void:
	var M: Dictionary = a._mats
	var core := LowPoly.part(a._rings[0], LowPoly.cyl(12.0, 5.0, 16.0, 24, 2), M.wood_dark, Vector3(0, -10.5, 0))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 3:
		var y := -4.5 - k * 4.5
		var r := lerpf(12.0, 5.0, (-y - 2.5) / 16.0) + 0.3
		LowPoly.part(a._rings[0], LowPoly.cyl(r, r, 0.6, 32), M.brass, Vector3(0, y, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring: Node3D = a._rings[3]
	for side in 4:
		var yaw := side * 90.0
		var out := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(yaw))
		var along := Vector3(1, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw))
		for k in range(-6, 7):
			put(ring, "edge_tooth", M, ArenaKit.at(out * a.edge_half + along * k * 4.0, Vector3.ONE, yaw), false)
		for k in [-3, -2, -1, 1, 2, 3]:
			put(ring, "edge_lamp", M, ArenaKit.at(out * (a.edge_half - 0.4) + along * k * 7.4, Vector3.ONE, yaw), false)


# ---------------- 시계탑 안쪽 벽 ----------------

const HALL_R := 60.0

## 팔각 큰 방: 네 벽엔 빛나는 큰 시계판, 네 모서리 벽엔 도는 톱니 무리 (톱니는 ClockMotion 이 돌린다)
static func build_backdrop(a: Arena) -> void:
	var M: Dictionary = a._mats
	var hall := Node3D.new()
	hall.name = "Hall"
	a.add_child(hall)
	var st := Node3D.new()
	hall.add_child(st)
	for k in 8:
		var yaw := k * 45.0
		var out := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(yaw))
		put(st, "hall_side", M, ArenaKit.at(out * HALL_R, Vector3.ONE, yaw), false)
		if k % 2 == 0:
			put(st, "hall_dial", M, ArenaKit.at(out * (HALL_R - 1.6) + Vector3.UP * 15.0, Vector3.ONE, yaw), false)
		else:
			put(st, "hall_window", M, ArenaKit.at(out * (HALL_R - 0.6) + Vector3.UP * 24.0, Vector3.ONE, yaw), false)
	put(st, "hall_roof", M, ArenaKit.at(Vector3(0, 50, 0)), false)
	LowPoly.merge_static(st)
	_light_shafts(hall)
	# 빛줄기 속에 떠다니는 먼지
	var dust := CPUParticles3D.new()
	dust.amount = 60
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(24, 9, 24)
	dust.position = Vector3(0, 9, 0)
	dust.gravity = Vector3.ZERO
	dust.direction = Vector3(1, -0.4, 0.3)
	dust.spread = 60.0
	dust.initial_velocity_min = 0.1
	dust.initial_velocity_max = 0.4
	var speck := BoxMesh.new()
	speck.size = Vector3.ONE * 0.035
	dust.mesh = speck
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.93, 0.74, 0.55)
	dust.material_override = dm
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(dust)


## 천창에서 비스듬히 내려오는 빛줄기 (얇은 빛 띠 몇 장을 한 덩어리로, 그림자 없음)
static func _light_shafts(hall: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sun := Basis.from_euler(Vector3(deg_to_rad(ENV.sun_rot.x), deg_to_rad(ENV.sun_rot.y), 0)).z   # 빛이 오는 쪽
	for s in [[Vector3(-13, 0, -6), 3.2, 0.10], [Vector3(-4, 0, -19), 2.2, 0.08], [Vector3(9, 0, 3), 4.0, 0.10], [Vector3(17, 0, -14), 2.6, 0.08], [Vector3(-18, 0, 15), 3.0, 0.08], [Vector3(4, 0, 18), 2.0, 0.07]]:
		var foot: Vector3 = s[0]
		var top := foot + sun * 60.0
		for turn in 3:   # 어느 쪽에서 보아도 두께가 있게 세 장을 겹친다
			var side := (sun.cross(Vector3.UP).normalized()).rotated(sun, PI * turn / 3.0) * float(s[1])
			for half in [-1.0, 1.0]:
				for v in [[foot, 0.0], [top, float(s[2])], [top + side * half, 0.0], [foot, 0.0], [top + side * half, 0.0], [foot + side * half, 0.0]]:
					st.set_color(Color(1.0, 0.90, 0.66, v[1]))
					st.add_vertex(v[0])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hall.add_child(mi)
