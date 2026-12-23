class_name RailLayout
extends RefCounted
## E 달리는 열차 (배치 e, 테마 rail): 푸른 초원의 높은 다리 위를 달리는 거대 특급 열차의 지붕.
## 다른 맵과 달리 바닥이 한 장이 아니다: 지붕 다섯 칸이 z 를 따라 늘어서 있고, 칸 사이는 가운데 이음 통로(너비 4.4m)만
## 이어진다. 통로 양옆은 뚫려 있어 밀리면 떨어진다. 열차는 북쪽(-z)으로 달린다.
## - 바닥 붕괴 대신 칸이 떨어져 나간다: 30초 맨 앞뒤 칸, 60초 옆 선로 화물차, 90초 가운데 옆 칸. 마지막엔 가운데 칸만 남는다.
## - 가운데 길(|x| < 2.75)에는 낮은 것만 둔다: 낮은 신호판이 지나가는 길이다 (RailMotion).
## - 높은 곳은 두 층: 2.5m(컨테이너·객실 지붕)와 4.9m(물탱크·쌓은 컨테이너). 터널 천장이 6.4m 라 4.9m 위에서는 숙여야 한다.
## 점대칭. 움직이는 것은 RailMotion, 겉모습은 블렌더 조각(assets/arena/rail_kit.glb, tools/blender/make_rail.py).

const HALF := 40.0
const RINGS := [10.0, 26.4, 27.0, 38.8]
const W := 7.0            # 지붕 반 너비
const LOW := 2.5
const TALL := 4.9
const DECK_Y := -6.4      # 선로 다리 윗면

## 칸(car)·이음 통로(gang)·옆 선로(lane, 움직이는 화물차 자리라 바닥은 없다)
const FLOORS := [
	{"c": Vector2(0, 0), "s": Vector2(14, 20), "ring": 0, "kind": "car"},
	{"c": Vector2(0, -11.2), "s": Vector2(4.4, 2.4), "ring": 1, "kind": "gang"},
	{"c": Vector2(0, 11.2), "s": Vector2(4.4, 2.4), "ring": 1, "kind": "gang"},
	{"c": Vector2(0, -19.4), "s": Vector2(14, 14), "ring": 1, "kind": "car"},
	{"c": Vector2(0, 19.4), "s": Vector2(14, 14), "ring": 1, "kind": "car"},
	{"c": Vector2(0, -27.6), "s": Vector2(4.4, 2.4), "ring": 3, "kind": "gang"},
	{"c": Vector2(0, 27.6), "s": Vector2(4.4, 2.4), "ring": 3, "kind": "gang"},
	{"c": Vector2(0, -33.8), "s": Vector2(14, 10), "ring": 3, "kind": "car"},
	{"c": Vector2(0, 33.8), "s": Vector2(14, 10), "ring": 3, "kind": "car"},
	{"c": Vector2(-12.3, 0), "s": Vector2(5.4, 40), "ring": 2, "kind": "lane"},
	{"c": Vector2(12.3, 0), "s": Vector2(5.4, 40), "ring": 2, "kind": "lane"},
]

const BLOCKS := [
	# ---- 가운데 칸 ----
	{"id": "cargo_w", "c": Vector2(-5.0, -3.4), "s": Vector2(3, 6), "base": 0.0, "h": LOW, "style": "container", "paint": "coral", "pickup": "서쪽 컨테이너"},
	{"id": "cargo_w2", "c": Vector2(-5.0, -4.9), "s": Vector2(3, 3), "base": LOW, "h": TALL - LOW, "style": "container", "paint": "teal", "on": "cargo_w", "pickup": "높은 컨테이너"},
	{"id": "crate_w", "c": Vector2(-5.0, 0.8), "s": Vector2(2, 2), "base": 0.0, "h": 1.25, "style": "crate"},
	{"id": "cargo_e", "c": Vector2(5.0, 3.4), "s": Vector2(3, 6), "base": 0.0, "h": LOW, "style": "container", "paint": "coral", "pickup": "동쪽 컨테이너"},
	{"id": "cargo_e2", "c": Vector2(5.0, 4.9), "s": Vector2(3, 3), "base": LOW, "h": TALL - LOW, "style": "container", "paint": "teal", "on": "cargo_e", "pickup": "높은 컨테이너"},
	{"id": "crate_e", "c": Vector2(5.0, -0.8), "s": Vector2(2, 2), "base": 0.0, "h": 1.25, "style": "crate"},
	# ---- 가운데 옆 칸 (객실과 물탱크) ----
	{"id": "cabin_n", "c": Vector2(4.6, -22.0), "s": Vector2(4, 7.2), "base": 0.0, "h": LOW, "style": "cabin", "pickup": "북쪽 전망 객실"},
	{"id": "tank_n", "c": Vector2(-5.0, -24.0), "s": Vector2(2.6, 2.6), "base": 0.0, "h": TALL, "style": "tank", "pickup": "북쪽 물탱크"},
	{"id": "hatch_n", "c": Vector2(0, -20.0), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "hatch"},
	{"id": "runwall_n", "c": Vector2(-6.6, -17.4), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "cabin_s", "c": Vector2(-4.6, 22.0), "s": Vector2(4, 7.2), "base": 0.0, "h": LOW, "style": "cabin", "pickup": "남쪽 전망 객실"},
	{"id": "tank_s", "c": Vector2(5.0, 24.0), "s": Vector2(2.6, 2.6), "base": 0.0, "h": TALL, "style": "tank", "pickup": "남쪽 물탱크"},
	{"id": "hatch_s", "c": Vector2(0, 20.0), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "hatch"},
	{"id": "runwall_s", "c": Vector2(6.6, 17.4), "s": Vector2(0.6, 6), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	# ---- 맨 앞뒤 칸 ----
	{"id": "mast_n", "c": Vector2(-4.6, -31.4), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "신호 기둥 위"},
	{"id": "cargo_n", "c": Vector2(4.8, -35.4), "s": Vector2(3, 5), "base": 0.0, "h": LOW, "style": "container", "paint": "teal", "pickup": "맨 앞 컨테이너"},
	{"id": "crate_n", "c": Vector2(4.8, -31.7), "s": Vector2(2, 2), "base": 0.0, "h": 1.25, "style": "crate"},
	{"id": "crate_n2", "c": Vector2(-4.8, -36.6), "s": Vector2(2, 2), "base": 0.0, "h": 1.25, "style": "crate"},
	{"id": "mast_s", "c": Vector2(4.6, 31.4), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 4.6, "style": "obelisk", "pickup": "신호 기둥 위"},
	{"id": "cargo_s", "c": Vector2(-4.8, 35.4), "s": Vector2(3, 5), "base": 0.0, "h": LOW, "style": "container", "paint": "teal", "pickup": "맨 뒤 컨테이너"},
	{"id": "crate_s", "c": Vector2(-4.8, 31.7), "s": Vector2(2, 2), "base": 0.0, "h": 1.25, "style": "crate"},
	{"id": "crate_s2", "c": Vector2(4.8, 36.6), "s": Vector2(2, 2), "base": 0.0, "h": 1.25, "style": "crate"},
]
const RAMPS := [
	{"from": Vector3(4.6, 0, -13.6), "to": Vector3(4.6, LOW, -18.4), "w": 2.6, "top": "cabin_n", "stairs": true},
	{"from": Vector3(-4.6, 0, 13.6), "to": Vector3(-4.6, LOW, 18.4), "w": 2.6, "top": "cabin_s", "stairs": true},
]
## 짚라인은 낮은 층끼리 잇는다 (줄 높이 4.95m: 터널 안에서도 탈 수 있다). 칸 사이 틈 위를 건넌다
const ZIPLINES := [
	{"id": "zip_n", "a": Vector3(4.8, LOW + 2.45, -19.6), "b": Vector3(5.0, LOW + 2.3, 1.7), "from": "cabin_n", "to": "cargo_e"},
	{"id": "zip_s", "a": Vector3(-4.8, LOW + 2.45, 19.6), "b": Vector3(-5.0, LOW + 2.3, -1.7), "from": "cabin_s", "to": "cargo_w"},
]
const JUMP_LINKS := [["crate_w", "cargo_w"], ["crate_e", "cargo_e"], ["crate_n", "cargo_n"], ["crate_s", "cargo_s"]]
const PADS := [
	{"id": "pad_n", "c": Vector2(-4.6, -13.8), "to": Vector3(-5.0, TALL, -4.9), "apex": 7.4, "area": "cargo_w2"},
	{"id": "pad_s", "c": Vector2(4.6, 13.8), "to": Vector3(5.0, TALL, 4.9), "apex": 7.4, "area": "cargo_e2"},
]
const SAFE_SPOTS := [Vector3(0, 0.1, 4.5), Vector3(0, 0.1, -4.5), Vector3(-1.6, 0.1, 0), Vector3(1.6, 0.1, 0)]
## 판 바꾸기: 가운데 길 옆 빈자리에 새로 세우는 짐 (짚라인 밑이라 낮은 것만)
const MIX := [
	{"style": "crate", "s": Vector2(1.6, 1.6), "h": 1.25, "w": 3.0},
	{"style": "crate", "s": Vector2(1.4, 2.4), "h": 1.1, "w": 2.0},
	{"style": "hatch", "s": Vector2(1.6, 1.6), "h": 1.1, "w": 1.5, "max": 1},
]
## 옆 선로 화물차: 가운데 x, 오가는 폭(m), 한 번 오가는 시간, 처음 위상
const SIDE_TRAINS := [
	{"x": -12.3, "travel": 7.0, "period": 40.0, "phase": 0.0},
	{"x": 12.3, "travel": 7.0, "period": 40.0, "phase": 0.5},
]
const SAY := {
	"warn": {3: "맨 앞뒤 칸이 곧 떨어져 나간다! 가운데로!", 2: "옆 선로 화물차가 곧 멀어진다! 뛰어 돌아와!", 1: "마지막 연결이 풀린다! 가운데 칸으로!"},
	"gone": {3: "앞뒤 칸 분리!", 2: "화물차가 멀어진다!", 1: "가운데 칸만 남았다!"},
}

const LAYOUT := {"name": "E 달리는 열차", "blocks": BLOCKS, "ramps": RAMPS, "lifts": [], "ziplines": ZIPLINES,
	"jump_links": JUMP_LINKS, "top_links": [], "pads": PADS, "safe_spots": SAFE_SPOTS, "half": HALF, "rings": RINGS,
	"floors": FLOORS, "side_trains": SIDE_TRAINS, "mix_kinds": MIX, "mix_gap": 1.6, "mix_min": 1, "say": SAY}

## 짙은 남색 차체 + 크림색 지붕 + 놋쇠 띠, 주황은 위험 표시와 짐에만
const THEME := {"name": "달리는 열차", "turn": 0,
	"pal": {"floor_a": Color(0.80, 0.79, 0.74), "floor_b": Color(0.75, 0.75, 0.71), "grout": Color(0.40, 0.44, 0.50),
		"teal": Color(0.16, 0.46, 0.50), "coral": Color(0.90, 0.46, 0.20), "navy": Color(0.13, 0.20, 0.36),
		"gold": Color(0.93, 0.72, 0.34), "stone": Color(0.90, 0.86, 0.76), "stone2": Color(0.60, 0.63, 0.66),
		"rock": Color(0.50, 0.48, 0.44), "leaf": Color(0.36, 0.58, 0.26), "sand": Color(0.90, 0.82, 0.62),
		"window": Color(0.12, 0.20, 0.30)}}
const ENV := {"top": Color(0.18, 0.46, 0.88), "horizon": Color(0.86, 0.94, 0.98), "ground_h": Color(0.72, 0.86, 0.76),
	"ground_b": Color(0.30, 0.46, 0.26), "ambient": Color(0.84, 0.90, 0.92), "fog": Color(0.84, 0.93, 0.97),
	"fog_density": 0.0015, "sun_rot": Vector3(-42, 58, 0), "sun": Color(1.0, 0.94, 0.82), "sun_energy": 1.08,
	"saturation": 1.1, "exposure": 0.78, "exposure_web": 0.54, "clouds": 0.5, "fill": Color(0.58, 0.78, 1.0),
	"grade_lo": Color(-0.02, 0.01, 0.05), "grade_hi": Color(0.03, 0.02, -0.01)}


static func put(p: Node3D, name: String, M: Dictionary, xf := Transform3D.IDENTITY, shadow := true, swap := {}) -> MeshInstance3D:
	return ArenaKit.put(ArenaKit.RAIL, p, name, M, xf, shadow, swap)


# ---------------- 구조물 겉모습 ----------------

static func block(a: Arena, center: Vector3, size: Vector3, b: Dictionary) -> bool:
	var M: Dictionary = a._mats
	var p: Node3D = a._cur
	var at := Vector3(center.x, center.y - size.y * 0.5, center.z)
	match b.style:
		"container":
			var short: bool = size.z < 4.0
			put(p, "container_s" if short else "container", M, ArenaKit.at(at, Vector3(size.x / 3.0, size.y / 2.5, size.z / (3.0 if short else 6.0))),
					true, {"paint": b.get("paint", "coral")})
		"crate":
			var n := maxi(1, roundi(size.y / 1.25))
			for k in n:
				put(p, "crate", M, ArenaKit.at(at + Vector3.UP * (k * size.y / n), Vector3(size.x, size.y / n, size.z), 0.0))
		"cabin":
			put(p, "cabin", M, ArenaKit.at(at, Vector3(size.x / 4.0, size.y / 2.5, size.z / 7.2), 0.0 if center.x > 0.0 else 180.0))
		"tank":
			put(p, "tank", M, ArenaKit.at(at, Vector3(size.x / 2.6, size.y / 4.9, size.z / 2.6), 0.0 if center.x < 0.0 else 180.0))
		"hatch":
			put(p, "hatch", M, ArenaKit.at(at, Vector3(size.x / 1.6, size.y / 1.1, size.z / 1.6)))
		"runwall":
			put(p, "billboard", M, ArenaKit.at(at, Vector3(size.x / 0.6, size.y / 4.0, size.z / 6.0), 0.0 if center.x < 0.0 else 180.0))
		_:
			return false
	return true


## 부서지는 신호 기둥 (BreakablePillar: 밑동이 원점)
static func mast(v: Node3D, s: Vector3, M: Dictionary) -> void:
	put(v, "mast", M, ArenaKit.at(Vector3.ZERO, Vector3(s.x / 1.6, s.y / 4.6, s.z / 1.6)))


# ---------------- 지붕(바닥)과 차체 ----------------

static func build_floor(a: Arena) -> void:
	var M: Dictionary = a._mats
	var sts := {}          # 붙일 노드 -> SurfaceTool
	var warns := {}        # 고리 -> SurfaceTool
	for fl in a._lay.floors:
		if fl.kind == "lane":
			continue
		var c: Vector2 = fl.c
		var s: Vector2 = fl.s
		var r: int = fl.ring
		var node: Node3D = a.ring_node(r, c.y)
		if not sts.has(node):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_normal(Vector3.UP)
			sts[node] = st
		var body := a._static_box_in(node, Vector3(c.x, -0.5, c.y), Vector3(s.x, 1.0, s.y))
		body.set_meta("no_climb", true)
		a._ring_bodies[r].append(body)
		if fl.kind == "car":
			_paint_car(a, sts[node], c, s, r)
			_car_body(node, c, s, M)
		else:
			_paint_gang(a, sts[node], c, s)
			put(node, "gangway", M, ArenaKit.at(Vector3(c.x, 0, c.y), Vector3(s.x / 4.4, 1, s.y / 2.4)))
		if r > 0:
			if not warns.has(r):
				var w := SurfaceTool.new()
				w.begin(Mesh.PRIMITIVE_TRIANGLES)
				w.set_normal(Vector3.UP)
				warns[r] = w
			a._quad(warns[r], Vector3(c.x - s.x * 0.5, 0.05, c.y - s.y * 0.5), Vector3(c.x + s.x * 0.5, 0.05, c.y + s.y * 0.5), Color.WHITE)
	for node in sts:
		var mi := MeshInstance3D.new()
		mi.mesh = (sts[node] as SurfaceTool).commit()
		mi.material_override = M.floor
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(node as Node3D).add_child(mi)
	for r in warns:
		var wm := MeshInstance3D.new()
		wm.mesh = (warns[r] as SurfaceTool).commit()
		wm.material_override = (M.warn as Material).duplicate()
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wm.visible = false
		a._rings[r].add_child(wm)
		a._ring_warn[r] = wm
	# 기관차 머리(맨 앞)와 전망 꼬리(맨 뒤): 올라서는 곳은 아니다
	put(a.ring_node(3, -1.0), "loco_nose", M, ArenaKit.at(Vector3(0, 0, -38.8)))
	put(a.ring_node(3, 1.0), "tail", M, ArenaKit.at(Vector3(0, 0, 38.8)))


## 지붕 판: 양옆은 크림색 강판, 가운데 길은 짙은 미끄럼 막이 판 + 주황 테 (낮은 신호판이 지나가는 길 표시)
static func _paint_car(a: Arena, st: SurfaceTool, c: Vector2, s: Vector2, r: int) -> void:
	var pal: Dictionary = a._pal
	var x0 := c.x - s.x * 0.5
	var z0 := c.y - s.y * 0.5
	var x1 := c.x + s.x * 0.5
	var z1 := c.y + s.y * 0.5
	var g := 0.04
	var lane := RailMotion.LANE_HALF
	var dark := Color(0.36, 0.40, 0.47)
	a._quad(st, Vector3(x0, 0, z0), Vector3(x1, 0, z1), pal.grout)
	# 옆 강판 (한 쪽에 두 줄)
	var nz := maxi(1, roundi(s.y / 2.0))
	for iz in nz:
		var za := z0 + s.y * iz / nz
		var zb := z0 + s.y * (iz + 1) / nz
		for side in [-1.0, 1.0]:
			for k in 2:
				var xa := lane + 0.2 + (W - 0.35 - lane - 0.2) * k / 2.0
				var xb := lane + 0.2 + (W - 0.35 - lane - 0.2) * (k + 1) / 2.0
				var col: Color = pal.floor_a if (iz + k) % 2 == 0 else pal.floor_b
				col = col.darkened(((iz * 7 + k * 5) % 4) * 0.012 + r * 0.01)
				a._quad(st, Vector3(minf(side * xa, side * xb) + g, 0.012, za + g), Vector3(maxf(side * xa, side * xb) - g, 0.012, zb - g), col)
		# 가운데 길: 짙은 판 + 가로 미끄럼 막이 줄
		a._quad(st, Vector3(-lane + g, 0.012, za + g), Vector3(lane - g, 0.012, zb - g), dark if iz % 2 == 0 else dark.lightened(0.05))
		for q in 4:
			var zz := za + (zb - za) * (q + 0.5) / 4.0
			a._quad(st, Vector3(-lane + 0.35, 0.02, zz - 0.05), Vector3(lane - 0.35, 0.02, zz + 0.05), dark.lightened(0.16))
	for side in [-1.0, 1.0]:
		# 가운데 길 가장자리 주황 줄, 지붕 가장자리 놋쇠 띠
		a._quad(st, Vector3(minf(side * lane, side * (lane + 0.2)), 0.024, z0 + 0.3), Vector3(maxf(side * lane, side * (lane + 0.2)), 0.024, z1 - 0.3), pal.coral)
		a._quad(st, Vector3(minf(side * (W - 0.3), side * W), 0.016, z0), Vector3(maxf(side * (W - 0.3), side * W), 0.016, z1), pal.gold)
	# 칸 끝: 노랑·남색 빗금 (낭떠러지 표시)
	for e in [z0, z1 - 0.5]:
		for side in [-1.0, 1.0]:
			for k in 9:
				var xa := 2.3 + k * 0.5
				a._quad(st, Vector3(minf(side * xa, side * (xa + 0.5)), 0.02, e), Vector3(maxf(side * xa, side * (xa + 0.5)), 0.02, e + 0.5), pal.gold if k % 2 == 0 else pal.navy)
	if r == 0:
		_paint_core(a, st)


## 가운데 칸 결투 문양: 네모난 특급 열차 문장 (놋쇠 육각 결속 고리 + 양쪽 날개 화살)
static func _paint_core(a: Arena, st: SurfaceTool) -> void:
	var pal: Dictionary = a._pal
	a._ring_mesh(st, 0.0, 2.45, 0.028, pal.navy, 6)
	a._ring_mesh(st, 2.2, 2.35, 0.034, pal.gold, 6)
	a._ring_mesh(st, 1.0, 1.35, 0.034, pal.stone, 6)
	a._ring_mesh(st, 0.0, 0.5, 0.034, pal.coral, 6)
	for s in [-1.0, 1.0]:
		for k in 3:
			var z: float = s * (3.2 + k * 0.7)
			var y := 0.03
			a._tri(st, Vector3(-1.3, y, z), Vector3(0, y, z + s * 0.8), Vector3(0, y, z + s * 0.35), pal.gold)
			a._tri(st, Vector3(1.3, y, z), Vector3(0, y, z + s * 0.35), Vector3(0, y, z + s * 0.8), pal.gold)


static func _paint_gang(a: Arena, st: SurfaceTool, c: Vector2, s: Vector2) -> void:
	var dark := Color(0.30, 0.33, 0.40)
	a._quad(st, Vector3(c.x - s.x * 0.5, 0.0, c.y - s.y * 0.5), Vector3(c.x + s.x * 0.5, 0.0, c.y + s.y * 0.5), dark)
	for k in 6:
		var z := c.y - s.y * 0.5 + (k + 0.5) * s.y / 6.0
		a._quad(st, Vector3(c.x - s.x * 0.5 + 0.25, 0.012, z - 0.09), Vector3(c.x + s.x * 0.5 - 0.25, 0.012, z + 0.09), dark.lightened(0.2))


## 차체: 옆벽 2m 조각(창문·놋쇠 띠), 끝벽, 바퀴 수레
static func _car_body(node: Node3D, c: Vector2, s: Vector2, M: Dictionary) -> void:
	var core := LowPoly.part(node, LowPoly.box(Vector3(s.x - 0.3, 4.4, s.y - 0.3)), M.navy, Vector3(c.x, -2.42, c.y))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var n := roundi(s.y / 2.0)
	for k in n:
		var z := c.y - s.y * 0.5 + (k + 0.5) * s.y / n
		for side in [-1.0, 1.0]:
			put(node, "hull_side", M, ArenaKit.at(Vector3(c.x + side * s.x * 0.5, 0, z), Vector3(1, 1, s.y / n / 2.0), 0.0 if side > 0.0 else 180.0), false)
	for side in [-1.0, 1.0]:
		put(node, "hull_end", M, ArenaKit.at(Vector3(c.x, 0, c.y + side * s.y * 0.5), Vector3.ONE, 0.0 if side > 0.0 else 180.0), false)
		put(node, "bogie", M, ArenaKit.at(Vector3(c.x, DECK_Y, c.y + side * (s.y * 0.5 - 2.6))), false)
