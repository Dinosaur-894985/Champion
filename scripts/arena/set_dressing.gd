class_name ArenaDressing
extends RefCounted
## 맵 꾸미기 틀 (모든 맵이 따르는 기준). 대표 맵(A 하늘 유적)을 이 기준으로 꾸몄고, 다른 맵도 같은 규칙에
## 자기 테마 소품(KIT)만 바꿔 끼운다. 그래서 꾸밈 수준은 같고, 맵마다 모양·색은 다르다.
##
## 기준 (오버워치 같은 '사람이 사는 곳' 느낌을 내는 세 가지):
##   1. 발치 소품: 바닥에 선 구조물(집·회랑·기둥)의 벽 아래에 작은 소품 무리(1~3개)를 벽에 붙여 둔다.
##      벽 길이 FOOT_STEP 마다 한 자리, FOOT_RATE 확률. 문·계단·승강기·발판·다른 구조물 근처는 비운다.
##   2. 가장자리 등: 경기장 바깥 테두리를 따라 등 기둥을 세우고, 같은 변의 등 사이에 깃발 줄을 늘인다.
##   3. 빛: 등과 소품 일부는 스스로 빛나는 재질 (빛 번짐이 받아서 따뜻하게 번진다). 진짜 빛은 쓰지 않아 렉이 없다.
## 소품은 충돌이 없고 키 0.9m 이하라 움직임·시야를 막지 않는다. 고리 노드 아래에 붙어 고리와 함께 무너지고,
## 고리마다 한 덩어리로 합쳐져(LowPoly.merge_static) 그리는 횟수가 거의 늘지 않는다.
## 난수는 따로 만든 것만 쓴다 (전역 난수를 쓰면 AI 점검 결과가 바뀐다).

const FOOT_STEP := 3.2          # 벽을 따라 소품 자리 간격 (m)
const FOOT_RATE := 0.62         # 자리마다 소품 무리를 둘 확률
const FOOT_STYLES := ["house", "gallery", "terrace", "pillar", "tower", "plinth"]
const EDGE_INSET := 0.7         # 테두리에서 안쪽으로 (m)
const EDGE_POSTS := [-20.0, -7.0, 7.0, 20.0]   # 한 변의 등 기둥 자리 (경기장 크기 27 기준, 비율로 늘인다)
const BUNTING_H := 2.55         # 깃발 줄 높이
const CLEAR := 1.7              # 계단·승강기·발판 둘레 비우는 거리

## 테마마다 소품 묶음: foot = 발치 소품 종류, post = 등 기둥 모양, flags = 깃발 색 재질 이름
const KIT := {
	"sky": {"foot": ["urn", "lantern", "ruin_wall", "bench", "urn", "crate"], "post": "brazier", "flags": ["paper", "teal"]},
	"train": {"foot": ["crate", "urn", "bench"], "post": "brazier", "flags": ["coral", "gold", "teal"]},
	"city": {"foot": ["cargo", "barrel", "bollard", "cargo", "bollard"], "post": "lightpole", "flags": []},
	"garden": {"foot": ["stone_lantern", "pot", "bamboo", "pot"], "post": "paper_lantern", "flags": ["coral", "paper", "gold"]},
	"rail": {"foot": [], "post": "", "flags": []},    # 열차·시계탑은 자기 조각(RailLayout, ClockLayout)이 직접 꾸민다
	"clock": {"foot": [], "post": "", "flags": []},
	"altar": {"foot": [], "post": "", "flags": []},   # 거상의 제단도 자기 조각(ColossusLayout)이 꾸민다
	"spire": {"foot": [], "post": "", "flags": []},   # 승천의 탑도 자기 조각(SpireLayout)
	"snow": {"foot": ["stone_lantern", "crate", "ice", "pot"], "post": "paper_lantern", "flags": ["coral", "gold", "teal", "paper"]},
}


static func dress(arena: Arena) -> void:
	var kit: Dictionary = KIT.get(arena.theme, KIT.sky)
	if (kit.foot as Array).is_empty():
		return
	var M: Dictionary = arena._mats
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(arena.theme + "/" + arena.layout)
	var avoid := _avoid_points(arena)
	# 1. 발치 소품
	for b in arena._lay.blocks:
		if float(b.base) > 0.05 or not (b.style in FOOT_STYLES):
			continue
		var c := Vector3(float(b.c.x), 0, float(b.c.y))
		var size := Vector3(float(b.s.x), float(b.h), float(b.s.y))
		var door := _door_point(arena, b, size)
		for f in 4:
			var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5)).snapped(Vector3.ONE * 0.001)
			var along := Vector3(-d.z, 0, d.x)
			var half: float = size.x * 0.5 if f % 2 == 0 else size.z * 0.5
			var span: float = size.z * 0.5 if f % 2 == 0 else size.x * 0.5
			var n := maxi(1, int(span * 2.0 / FOOT_STEP))
			for i in n:
				var t := (i + 0.5) / n * 2.0 - 1.0
				var roll := rng.randf()
				var at := c + d * (half + 0.42) + along * (t * (span - 0.6))
				if roll > FOOT_RATE or not _free(arena, at, avoid) or (door != Vector3.INF and at.distance_to(door) < 1.8):
					continue
				_cluster(arena, M, kit, rng, at, d, along)
				if arena.theme == "sky":
					_moss(arena, M, rng, at - d * 0.3, along)
	# 2. 가장자리 등과 깃발 줄
	var e: float = arena.edge_half - EDGE_INSET
	var k: float = arena.edge_half / Arena.HALF
	for side in 4:
		var d := Vector3(cos(side * PI * 0.5), 0, sin(side * PI * 0.5)).snapped(Vector3.ONE * 0.001)
		var along := Vector3(-d.z, 0, d.x)
		var prev := Vector3.INF
		# 하늘 신전: 두 변 가운데에 종 사당 (그 사이 깃발 줄은 건너뜀)
		var shrine := false
		if arena.theme == "sky" and side % 2 == 1 and RuinKit.ok(M):
			var sp: Vector3 = d * (e - 0.3)
			if _free(arena, sp, avoid, 1.4):
				RuinKit.prop(_parent_at(arena, sp), "bell_shrine", sp, -d, M)
				shrine = true
		# 미래 항구: 네 변 가운데에 육각 표지판 (우리 문장) + 계류 말뚝 둘
		if HarborKit.ok(M):
			var sp: Vector3 = d * (e - 0.1)
			if _free(arena, sp, avoid, 1.0):
				var pp := _parent_at(arena, sp)
				HarborKit.prop(pp, "sign_hex", sp, -d, M)
				for s2 in [-1.0, 1.0]:
					var bp: Vector3 = sp + along * s2 * 1.4 - d * 0.1
					if _free(arena, bp, avoid, 0.4):
						HarborKit.prop(pp, "bollard", bp, -d, M, 1.0, false)
		for tp in EDGE_POSTS:
			var at: Vector3 = d * e + along * (float(tp) * k)
			if not _free(arena, at, avoid, 0.6):
				prev = Vector3.INF
				continue
			var top := _post(arena, M, kit, at, -d)
			if shrine and absf(float(tp) - float(EDGE_POSTS[2])) < 0.01:
				prev = top
				continue
			if prev != Vector3.INF and not (kit.flags as Array).is_empty() and prev.distance_to(top) < 15.0:
				_bunting(arena, M, kit, prev, top)
			prev = top


# ---------------- 자리 고르기 ----------------

## 비워 둘 곳: 계단 양 끝, 승강기, 발판, 짚라인 기둥, 다시 설 자리
static func _avoid_points(arena: Arena) -> Array:
	var out := []
	for r in arena._lay.ramps:
		out.append([Vector3(r.from.x, 0, r.from.z), Vector3(r.to.x, 0, r.to.z)])
	for l in arena._lay.lifts:
		out.append([Vector3(l.c.x, 0, l.c.y)])
	for p in arena._lay.pads:
		out.append([Vector3(p.c.x, 0, p.c.y)])
	for u in arena._lay.get("updrafts", []):
		out.append([Vector3(u.c.x, 0, u.c.y)])
		out.append([Vector3(u.c.x + 1.2, 0, u.c.y)])
		out.append([Vector3(u.c.x - 1.2, 0, u.c.y)])
	for bt in arena._lay.get("belts", []):
		out.append([Vector3(bt.a.x, 0, bt.a.y), Vector3(bt.b.x, 0, bt.b.y)])
	for mu in arena._lay.get("mushrooms", []):
		for o in [Vector2.ZERO, Vector2(1.3, 0), Vector2(-1.3, 0), Vector2(0, 1.3), Vector2(0, -1.3)]:
			out.append([Vector3(mu.c.x + o.x, 0, mu.c.y + o.y)])
	for ln in arena._lay.get("lanterns", []):
		for st in ln.stops:
			out.append([Vector3(st.at.x, 0, st.at.z)])
	for z in arena._lay.ziplines:
		out.append([Vector3(z.a.x, 0, z.a.z)])
		out.append([Vector3(z.b.x, 0, z.b.z)])
	for s in arena._lay.safe_spots:
		out.append([Vector3(s.x, 0, s.z)])
	return out


static func _free(arena: Arena, at: Vector3, avoid: Array, margin := 0.35) -> bool:
	var p2 := Vector2(at.x, at.z)
	if maxf(absf(at.x), absf(at.z)) > arena.edge_half - 0.3:
		return false
	for r in arena._obstacles:
		if (r as Rect2).grow(margin).has_point(p2):
			return false
	for a in avoid:
		var d: float
		if a.size() == 2:
			d = _seg_dist(at, a[0], a[1])
		else:
			d = at.distance_to(a[0])
		if d < CLEAR:
			return false
	return true


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## 집(A 배치)의 문 자리: 가운데를 보는 벽, 옆으로 1.3m (Arena._style_house 와 같은 자리)
static func _door_point(arena: Arena, b: Dictionary, size: Vector3) -> Vector3:
	if b.style != "house" or not (arena.layout in ["a", "d", "p"]):
		return Vector3.INF
	var f := Arena._face_in(b.c, size)
	var face: Vector3 = f.dir
	var along := Vector3.BACK if face.x != 0.0 else Vector3.RIGHT
	var off := -RuinKit.DOOR_OFF if RuinKit.ok(arena._mats) else 1.3   # 블렌더 조각 집은 문이 가운데
	return Vector3(b.c.x, 0, b.c.y) + face * float(f.half) - along * off


# ---------------- 소품 ----------------

static func _parent_at(arena: Arena, at: Vector3) -> Node3D:
	return arena._rings[arena.ring_at(at)]


static func _p(p: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	if not (mesh is PrimitiveMesh):   # rounded_box 처럼 이미 다듬은 메시는 그대로
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = pos
		mi.rotation_degrees = rot
		p.add_child(mi)
		return mi
	return LowPoly.part(p, mesh, m, pos, rot)


## 하늘 신전: 벽 밑 그늘에 낀 이끼 몇 덩이 (오래된 곳이라는 표시)
static func _moss(arena: Arena, M: Dictionary, rng: RandomNumberGenerator, at: Vector3, along: Vector3) -> void:
	var p := _parent_at(arena, at)
	for k in 3:
		var q := at + along * rng.randf_range(-0.9, 0.9)
		var r := rng.randf_range(0.14, 0.26)
		var m := _p(p, LowPoly.sphere(r, 7, 4), M.moss, q + Vector3.UP * 0.02)
		m.scale = Vector3(1.4, 0.32, 1.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 벽에 붙인 소품 무리 (1~3개). d: 벽 바깥 방향, along: 벽을 따라
static func _cluster(arena: Arena, M: Dictionary, kit: Dictionary, rng: RandomNumberGenerator, at: Vector3, d: Vector3, along: Vector3) -> void:
	var p := _parent_at(arena, at)
	var foot: Array = kit.foot
	var count := 1 + int(rng.randf() * 2.6)
	var main: String = foot[int(rng.randf() * foot.size()) % foot.size()]
	for i in count:
		var kind: String = main if i == 0 else foot[int(rng.randf() * foot.size()) % foot.size()]
		var off := along * ((i - (count - 1) * 0.5) * 0.75 + rng.randf_range(-0.12, 0.12)) + d * rng.randf_range(-0.12, 0.12)
		var yaw := rad_to_deg(atan2(d.x, d.z)) + rng.randf_range(-25.0, 25.0)
		var sc := 1.0 if i == 0 else rng.randf_range(0.72, 0.9)   # 무리의 첫째가 가장 크다
		if kind in ["bench", "ruin_wall"] and i > 0:
			kind = "urn"
		if main == "ruin_wall" and i > 0:
			break
		_prop(p, M, kind, at + off, yaw, sc, d)


static func _prop(p: Node3D, M: Dictionary, kind: String, at: Vector3, yaw: float, sc: float, d: Vector3) -> void:
	var r := Vector3(0, yaw, 0)
	if kind in ["cargo", "bollard"] and HarborKit.ok(M):
		# 블렌더 조각 (작은 짐 캡슐, 계류 말뚝)
		var fd := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
		# 작은 소품은 그림자를 끈다 (그림자 단계마다 다시 그려져 삼각형이 몇 배로 는다: 웹 렉)
		HarborKit.prop(p, "cargo_small" if kind == "cargo" else "bollard", at, fd, M, sc * (1.0 if kind == "cargo" else 0.85), false)
		return
	if kind in ["lantern", "ruin_wall"]:
		if RuinKit.ok(M):
			# 블렌더 조각 (돌등: 옥빛 창, 무너진 낮은 담: 벽을 따라)
			RuinKit.prop(p, kind, at, d, M, sc if kind == "lantern" else 1.0)
			return
		kind = "stone_lantern" if kind == "lantern" else "bench"
	match kind:
		"urn":
			# 돌 항아리: 불룩한 몸, 좁은 목, 금 테
			_p(p, LowPoly.cyl(0.2 * sc, 0.16 * sc, 0.12 * sc, 12), M.stone2, at + Vector3.UP * 0.06 * sc)
			_p(p, LowPoly.sphere(0.27 * sc, 12, 8), M.stone, at + Vector3.UP * 0.36 * sc)
			_p(p, LowPoly.cyl(0.15 * sc, 0.19 * sc, 0.16 * sc, 12), M.stone, at + Vector3.UP * 0.64 * sc)
			_p(p, LowPoly.cyl(0.2 * sc, 0.2 * sc, 0.05 * sc, 12), M.gold, at + Vector3.UP * 0.72 * sc)
		"amphora":
			# 청록 유약 단지 + 손잡이 둘
			_p(p, LowPoly.sphere(0.22 * sc, 12, 8), M.teal, at + Vector3.UP * 0.3 * sc)
			_p(p, LowPoly.cyl(0.08 * sc, 0.13 * sc, 0.26 * sc, 10), M.teal, at + Vector3.UP * 0.6 * sc)
			_p(p, LowPoly.cyl(0.11 * sc, 0.11 * sc, 0.04 * sc, 10), M.gold, at + Vector3.UP * 0.74 * sc)
			_p(p, LowPoly.cyl(0.12 * sc, 0.08 * sc, 0.1 * sc, 10), M.navy, at + Vector3.UP * 0.05 * sc)
		"crate":
			# 나무 상자: 판자 몸 + 놋쇠 모서리 띠 (가끔 위에 작은 상자)
			var s := 0.62 * sc
			_p(p, LowPoly.rounded_box(Vector3(s, s, s), 0.04, 1), M.wood, at + Vector3.UP * s * 0.5, r)
			for y in [0.08, 0.92]:
				_p(p, LowPoly.box(Vector3(s + 0.02, 0.05, s + 0.02)), M.brass, at + Vector3.UP * s * y, r)
			_p(p, LowPoly.box(Vector3(s + 0.01, s * 0.7, 0.05)), M.wood_dark, at + Vector3.UP * s * 0.5, r + Vector3(0, 0, 45))
		"bench":
			# 돌 의자: 두 받침 위 긴 판 (벽을 따라 놓는다)
			var w := Vector3(-d.z, 0, d.x)
			for s in [-0.55, 0.55]:
				_p(p, LowPoly.rounded_box(Vector3(0.3, 0.38, 0.4), 0.05, 1), M.stone2, at + w * s + Vector3.UP * 0.19, r)
			_p(p, LowPoly.rounded_box(Vector3(1.5, 0.12, 0.5), 0.05, 2), M.stone, at + Vector3.UP * 0.44, r)
			_p(p, LowPoly.box(Vector3(1.52, 0.03, 0.52)), M.gold, at + Vector3.UP * 0.385, r)
		"cargo":
			# 미래 짐 상자: 하얀 판 + 어두운 테 + 빛 줄
			var s := 0.7 * sc
			_p(p, LowPoly.rounded_box(Vector3(s * 1.3, s * 0.8, s), 0.05, 1), M.white, at + Vector3.UP * s * 0.4, r)
			_p(p, LowPoly.box(Vector3(s * 1.32, 0.06, s * 1.02)), M.metal, at + Vector3.UP * s * 0.78, r)
			_p(p, LowPoly.box(Vector3(s * 1.31, 0.03, s * 1.01)), M.tech_glow, at + Vector3.UP * s * 0.3, r)
		"barrel":
			_p(p, LowPoly.cyl(0.26 * sc, 0.26 * sc, 0.8 * sc, 14), M.metal, at + Vector3.UP * 0.4 * sc)
			for y in [0.15, 0.65]:
				_p(p, LowPoly.cyl(0.27 * sc, 0.27 * sc, 0.04, 14), M.white2, at + Vector3.UP * y * sc)
			_p(p, LowPoly.cyl(0.18 * sc, 0.18 * sc, 0.02, 14), M.tech_glow, at + Vector3.UP * 0.81 * sc)
		"bollard":
			_p(p, LowPoly.cyl(0.1, 0.13, 0.75, 12), M.white, at + Vector3.UP * 0.375)
			_p(p, LowPoly.cyl(0.11, 0.11, 0.1, 12), M.tech_glow, at + Vector3.UP * 0.62)
		"stone_lantern":
			# 석등: 받침, 기둥, 불집(빛), 지붕
			_p(p, LowPoly.cyl(0.2, 0.24, 0.12, 6), M.stone2, at + Vector3.UP * 0.06)
			_p(p, LowPoly.cyl(0.07, 0.08, 0.4, 6), M.stone, at + Vector3.UP * 0.32)
			_p(p, LowPoly.box(Vector3(0.24, 0.2, 0.24)), M.glow, at + Vector3.UP * 0.62, r)
			_p(p, LowPoly.cyl(0.04, 0.26, 0.14, 6), M.stone, at + Vector3.UP * 0.79)
		"pot":
			_p(p, LowPoly.cyl(0.24 * sc, 0.17 * sc, 0.4 * sc, 12), M.coral, at + Vector3.UP * 0.2 * sc)
			_p(p, LowPoly.cyl(0.26 * sc, 0.26 * sc, 0.05 * sc, 12), M.navy, at + Vector3.UP * 0.41 * sc)
			_p(p, LowPoly.sphere(0.22 * sc, 8, 6), M.leaf, at + Vector3.UP * 0.5 * sc)
		"bamboo":
			for k in 5:
				var a := k * 1.3
				var h := (0.7 + 0.08 * k) * sc
				_p(p, LowPoly.cyl(0.035, 0.04, h, 6), M.bamboo, at + Vector3(cos(a) * 0.09, h * 0.5, sin(a) * 0.09))
			_p(p, LowPoly.cyl(0.14, 0.14, 0.06, 8), M.rope, at + Vector3.UP * 0.3 * sc)
		"ice":
			for k in 3:
				var a := k * 2.1 + yaw
				var h := (0.45 + 0.15 * k) * sc
				_p(p, LowPoly.cyl(0.0, 0.1, h, 5), M.crystal, at + Vector3(cos(a) * 0.12, h * 0.5, sin(a) * 0.12), Vector3(cos(a) * 12, 0, sin(a) * 12))


## 가장자리 등 기둥. 깃발 줄을 맬 꼭대기 자리를 돌려준다. inward: 경기장 가운데 쪽
static func _post(arena: Arena, M: Dictionary, kit: Dictionary, at: Vector3, inward: Vector3) -> Vector3:
	var p := _parent_at(arena, at)
	match str(kit.post):
		"lightpole":
			if HarborKit.ok(M):
				HarborKit.prop(p, "light_post", at, inward, M, 1.0, false)
				return at + Vector3.UP * 2.9
			_p(p, LowPoly.cyl(0.12, 0.16, 0.3, 12), M.metal, at + Vector3.UP * 0.15)
			_p(p, LowPoly.cyl(0.05, 0.06, 2.8, 10), M.white, at + Vector3.UP * 1.6)
			_p(p, LowPoly.rounded_box(Vector3(0.18, 0.5, 0.18), 0.05, 1), M.white, at + Vector3.UP * 3.05)
			_p(p, LowPoly.box(Vector3(0.2, 0.36, 0.2)), M.tech_glow, at + Vector3.UP * 3.05)
			return at + Vector3.UP * 2.9
		"paper_lantern":
			# 나무 기둥 + 가로대에 매단 종이 등
			_p(p, LowPoly.cyl(0.18, 0.22, 0.24, 8), M.stone2, at + Vector3.UP * 0.12)
			_p(p, LowPoly.cyl(0.06, 0.07, 2.7, 8), M.wood_dark, at + Vector3.UP * 1.45)
			_p(p, LowPoly.box(Vector3(0.08, 0.08, 0.7)), M.wood_dark, at + Vector3.UP * 2.7 + inward * 0.25, Vector3(0, rad_to_deg(atan2(inward.x, inward.z)), 0))
			_p(p, LowPoly.cyl(0.17, 0.17, 0.42, 10), M.glow, at + Vector3.UP * 2.35 + inward * 0.5)
			_p(p, LowPoly.cyl(0.1, 0.18, 0.06, 10), M.navy, at + Vector3.UP * 2.6 + inward * 0.5)
			_p(p, LowPoly.cyl(0.18, 0.1, 0.06, 10), M.navy, at + Vector3.UP * 2.11 + inward * 0.5)
			return at + Vector3.UP * 2.7
		_:
			# 화로 기둥: 둥근 돌 받침, 가는 기둥, 놋쇠 화로, 빛나는 불
			_p(p, LowPoly.rounded_box(Vector3(0.5, 0.3, 0.5), 0.12, 2), M.stone2, at + Vector3.UP * 0.15)
			_p(p, LowPoly.cyl(0.09, 0.12, 2.1, 12), M.stone, at + Vector3.UP * 1.35)
			_p(p, LowPoly.cyl(0.13, 0.13, 0.08, 12), M.brass, at + Vector3.UP * 0.5)
			_p(p, LowPoly.cyl(0.3, 0.12, 0.26, 14), M.brass, at + Vector3.UP * 2.5)
			_p(p, LowPoly.cyl(0.32, 0.32, 0.04, 14), M.gold, at + Vector3.UP * 2.63)
			var fire := _p(p, LowPoly.cyl(0.0, 0.22, 0.36, 8), M.glow, at + Vector3.UP * 2.8)
			fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return at + Vector3.UP * BUNTING_H


## 두 등 사이 깃발 줄: 늘어진 줄 + 삼각 깃발
static func _bunting(arena: Arena, M: Dictionary, kit: Dictionary, a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var p := _parent_at(arena, mid)
	var sag := 0.45
	var seg := 8
	var pts := []
	for i in seg + 1:
		var t := float(i) / seg
		pts.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	for i in seg:
		var s: Vector3 = pts[i]
		var e: Vector3 = pts[i + 1]
		var rope := MeshInstance3D.new()
		rope.mesh = LowPoly.flat(LowPoly.cyl(0.012, 0.012, s.distance_to(e), 4))
		rope.material_override = M.rope
		p.add_child(rope)
		rope.look_at_from_position((s + e) * 0.5, e, Vector3.UP if absf((e - s).normalized().y) < 0.99 else Vector3.RIGHT)
		rope.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flags: Array = kit.flags
	var n := int(a.distance_to(b) / 0.55)
	var dir := (b - a).normalized()
	var yaw := rad_to_deg(atan2(dir.x, dir.z)) + 90.0
	for i in range(1, n):
		var t := float(i) / n
		var at: Vector3 = a.lerp(b, t) + Vector3.DOWN * (sag * 4.0 * t * (1.0 - t) + 0.16)
		var m: Material = M[flags[i % flags.size()]]
		var f := _p(p, LowPoly.prism(Vector3(0.3, 0.3, 0.02)), m, at, Vector3(0, yaw, 180))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
