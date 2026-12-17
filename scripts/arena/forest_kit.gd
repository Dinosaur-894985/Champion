class_name ForestKit
extends RefCounted
## C 노을 숲의 블렌더 조각 (assets/arena/forest_kit.glb, tools/blender/make_forest.py).
## 바위 상자를 쌓던 구조물을 오래된 숲다운 세밀한 조각으로 바꾼다: 뿌리가 퍼진 고목 밑동(바위 기둥),
## 윗면을 깎은 쓰러진 통나무(다리), 이끼 낀 돌 디딤, 아치가 줄지은 무너진 옛 돌 회랑, 얽힌 뿌리 벽(벽 달리기),
## 육각 구멍 비석(부서지는 기둥), 이끼 바위(낮은 엄폐물).
## 충돌은 예전 상자 그대로라 밟기·벽 타기·판정은 같다. 조각에는 UV 가 없어 고리마다 재질별로 한 덩어리로 합쳐지고,
## 그림자는 가져올 때 만든 간단한 단계(LOD)가 대신 드리운다 (웹 렉 줄이기, RuinKit.lod_shadow).

const PATH := "res://assets/arena/forest_kit.glb"
const LIFT := 0.025

static var _src := {}
static var _made := {}
static var _shadow := {}


## 노을 숲(C 배치 + garden 테마)에서만
static func ok(M: Dictionary) -> bool:
	if str(M.get("deco", "a")) != "c" or str(M.get("theme", "")) != "garden":
		return false
	return not _source().is_empty()


static func _source() -> Dictionary:
	if _src.is_empty() and ResourceLoader.exists(PATH):
		var inst := (load(PATH) as PackedScene).instantiate()
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			_src[str(mi.name)] = (mi as MeshInstance3D).mesh
		inst.free()
	return _src


static func mesh(name: String, M: Dictionary) -> Mesh:
	var key := "%s|%d" % [name, M.get("stone").get_instance_id()]
	if _made.has(key):
		return _made[key]
	var src: Mesh = _source().get(name)
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
		a[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
		a[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var sm := src.surface_get_material(s)
		var mname := sm.resource_name if sm else "stone"
		out.surface_set_material(s, M.get(mname, M.get("stone")))
	_made[key] = out
	return out


static func shadow_mesh(name: String, M: Dictionary) -> Mesh:
	var key := "%s|%d" % [name, M.get("stone").get_instance_id()]
	if not _shadow.has(key):
		_shadow[key] = RuinKit.lod_shadow(_source().get(name), M.get("stone"), true)
	return _shadow[key]


## 조각 하나 (보이는 건 세밀한 모양, 그림자는 간단한 모양). shadow=false 면 그림자를 아예 안 드리운다
static func put(p: Node3D, name: String, M: Dictionary, xf: Transform3D, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name, M)
	mi.transform = xf
	p.add_child(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not shadow:
		return mi
	var sm := shadow_mesh(name, M)
	if sm:
		var sh := MeshInstance3D.new()
		sh.mesh = sm
		sh.transform = xf
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		p.add_child(sh)
	return mi


static func face_basis(d: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(d), Vector3.UP, d)


## 구조물 자리마다 조금씩 다르게 돌린다 (같은 조각이 똑같이 보이지 않게). 전역 난수는 쓰지 않는다
static func _yaw(c: Vector3) -> float:
	return PI * 0.5 * float(int(absf(c.x * 3.0 + c.z * 7.0)) % 4)


# ---------------- 고목 밑동 (바위 기둥) ----------------

## 발자국 2.4·높이 4.5 조각을 기둥 크기에 맞춘다. 윗면은 잘린 나이테 판 (밟는 높이)
static func pillar(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var b := Basis(Vector3.UP, _yaw(center)) * Basis.from_scale(Vector3(size.x / 2.4, size.y / 4.5, size.z / 2.4))
	put(p, "trunk_pillar", M, Transform3D(b, Vector3(center.x, bottom, center.z)))


# ---------------- 쓰러진 통나무 (다리) ----------------

static func bridge(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var top := center.y + size.y * 0.5
	var lx := size.x >= size.z
	var long_len := size.x if lx else size.z
	var short_len := size.z if lx else size.x
	var b := Basis.IDENTITY if lx else Basis(Vector3.UP, PI * 0.5)
	put(p, "log_bridge", M, Transform3D(b * Basis.from_scale(Vector3(long_len / 10.8, 1.0, short_len / 1.6)), Vector3(center.x, top, center.z)))


# ---------------- 이끼 돌 디딤 ----------------

## 1.1m 마다 돌 한 단을 쌓는다 (단마다 90도씩 돌려 결이 엇갈리게)
static func step(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, idx: int) -> void:
	var bottom := center.y - size.y * 0.5
	var n := maxi(1, roundi(size.y / 1.1))
	var h := size.y / n
	for k in n:
		var b := Basis(Vector3.UP, PI * 0.5 * float(k + idx))
		put(p, "stone_step", M, Transform3D(b * Basis.from_scale(Vector3(size.x, h / 1.1, size.z)), Vector3(center.x, bottom + k * h, center.z)), k == n - 1)


# ---------------- 무너진 옛 돌 회랑 (건물) ----------------

## 돌 몸 + 긴 두 면에 아치 칸(3m) + 윗단 돌 + 모서리 돌기둥. 짧은 면은 계단이 닿으니 아치 없이 둔다
static func building(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	ArenaDeco._box(p, size - Vector3(0.06, 0.0, 0.06), M.stone2, center)
	var long_x := size.x >= size.z
	for f in 4:
		var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5)).snapped(Vector3.ONE * 0.001)
		var half := size.x * 0.5 if f % 2 == 0 else size.z * 0.5
		var length := size.z if f % 2 == 0 else size.x
		var b := face_basis(d)
		var fp := c0 + d * (half - 0.03)
		# 윗단 돌 (1m 조각을 늘어놓는다)
		var n := maxi(1, ceili(length - 0.05))
		var w := length / n
		for k in n:
			var x := -length * 0.5 + (k + 0.5) * w
			put(p, "fr_crest", M, Transform3D(b.scaled_local(Vector3(w, 1, 1)), fp + b.x * x + Vector3.UP * (top + LIFT)), false)
		var is_long := (f % 2 == 1) == long_x
		if not is_long:
			continue
		var bays := maxi(1, int(length / 3.0))
		var bw := length / bays
		for k in bays:
			var x := -length * 0.5 + (k + 0.5) * bw
			put(p, "fr_bay", M, Transform3D(b.scaled_local(Vector3(bw / 3.0, size.y / 3.0, 1)), fp + b.x * x + Vector3.UP * bottom), false)
	# 모서리 돌기둥 (1m 조각을 쌓는다)
	var rows := maxi(1, roundi(size.y - 0.3))
	var rh := (size.y - 0.3) / rows
	for corner in 4:
		var sx := 1.0 if corner == 0 or corner == 3 else -1.0
		var sz := 1.0 if corner < 2 else -1.0
		var cb := Basis(Vector3.UP, atan2(sx, sz) - PI * 0.25)
		for k in rows:
			put(p, "fr_corner", M, Transform3D(cb.scaled_local(Vector3(1, rh, 1)), c0 + Vector3(sx * size.x * 0.5, bottom + k * rh, sz * size.z * 0.5)), false)


# ---------------- 뿌리 벽 (벽 달리기) ----------------

static func runwall(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var thin_x := size.x <= size.z
	var long_len := size.z if thin_x else size.x
	var thick := size.x if thin_x else size.z
	var b := Basis(Vector3.UP, PI * 0.5) if thin_x else Basis.IDENTITY
	put(p, "root_wall", M, Transform3D(b * Basis.from_scale(Vector3(long_len / 6.0, size.y / 4.0, thick / 0.6)), Vector3(center.x, center.y - size.y * 0.5, center.z)))


# ---------------- 육각 비석 (부서지는 기둥, 밑동이 원점) ----------------

## 조각은 1.48 x 1.0 이라 발자국(정사각)에 맞춰 두께를 늘린다
static func rune_stone(v: Node3D, s: Vector3, M: Dictionary) -> void:
	put(v, "rune_stone", M, Transform3D(Basis.from_scale(Vector3(s.x / 1.48, s.y / 4.6, s.z / 1.0)), Vector3.ZERO))


# ---------------- 이끼 바위 (낮은 엄폐물) ----------------

static func moss_rock(p: Node3D, base: Vector3, size: Vector3, top: float, M: Dictionary, seed_v: int) -> void:
	var b := Basis(Vector3.UP, float(seed_v % 6) * 1.05) * Basis.from_scale(Vector3(size.x * 0.56, top / 0.74, size.z * 0.56))
	put(p, "moss_rock", M, Transform3D(b, base))


## 소품 하나 (at = 바닥, d = 앞, 크기 sc)
static func prop(p: Node3D, name: String, at: Vector3, d: Vector3, M: Dictionary, sc := 1.0, shadow := true) -> MeshInstance3D:
	return put(p, name, M, Transform3D(face_basis(d).scaled_local(Vector3.ONE * sc), at), shadow)


# ---------------- 숲 풍경 (경기장 밖, 충돌 없음) ----------------

const GROUND_Y := -9.0

## 경기장(절벽 위 공터)을 둘러싼 오래된 숲: 숲 바닥, 고목 두 겹(가까운 나무 가지에 옥빛 등), 사이사이 단풍나무·덤불.
## 고목·등은 그림자 없이 한 덩어리로 합친다 (재질 수 = 그리기 수). 나무·덤불 모델은 Nature.Batch 로 모아 그린다.
static func backdrop(arena: Node3D, M: Dictionary, flora: Nature.Batch) -> Node3D:
	var root := Node3D.new()
	root.name = "ForestBackdrop"
	arena.add_child(root)
	var ground := LowPoly.mat(Color(0.30, 0.34, 0.20), 0.98)
	var floor_m := LowPoly.part(root, LowPoly.cyl(260, 260, 0.2, 24), ground, Vector3(0, GROUND_Y, 0))
	floor_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var trees := Node3D.new()
	root.add_child(trees)
	# 가까운 고목 (경기장 모서리를 피해 고르게): 가지 끝에 옥빛 등
	# 그네를 매단 큰 가지 나무 자리는 비운다
	var keep_out: Array[Vector3] = []
	for sw in arena.get("_lay").get("swings", []):
		var info: Dictionary = ForestMotion.swing_info(sw)
		keep_out.append(ForestMotion.tree_at(info).origin)
		keep_out.append((ForestMotion.tree_at(info).origin + info.pivot) * 0.5)
	var near := 14
	for i in near:
		var a := TAU * (i + 0.5) / near + rng.randf_range(-0.08, 0.08)
		var r := rng.randf_range(38.0, 46.0)
		var sc := rng.randf_range(0.9, 1.25)
		var yaw := rng.randf() * TAU
		var at := Vector3(cos(a) * r, GROUND_Y, sin(a) * r)
		if keep_out.any(func(q: Vector3) -> bool: return Vector2(q.x - at.x, q.z - at.z).length() < 11.0):
			continue
		var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
		put(trees, "giant_tree", M, Transform3D(b, at), false)
		for tip in [Vector3(5, 23, 1), Vector3(-4.5, 24, -2), Vector3(1, 21, -5)]:
			if rng.randf() < 0.45:
				continue
			var hang: Vector3 = at + b * (tip * 0.82) + Vector3.DOWN * 1.2
			put(trees, "lantern_hang", M, Transform3D(Basis.from_scale(Vector3.ONE * 2.2), hang), false)
	# 먼 고목 (더 크고, 빽빽하게)
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(62.0, 92.0)
		var sc := rng.randf_range(1.3, 1.8)
		put(trees, "giant_tree", M, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(cos(a) * r, GROUND_Y - 2.0, sin(a) * r)), false)
	LowPoly.merge_static(trees)
	# 사이사이 단풍나무·덤불·바위 (숲 바닥)
	var leaf := Color(0.42, 0.56, 0.24)
	var warm := Color(0.86, 0.52, 0.24)
	for i in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(31.0, 58.0)
		var at := Vector3(cos(a) * r, GROUND_Y, sin(a) * r)
		var model: String = ["tree_maple_1", "tree_maple_2", "tree_round_1", "tree_maple_3"][i % 4]
		flora.add_h(model, at, rng.randf() * TAU, rng.randf_range(9.0, 15.0), 1.0, {"leaves": warm if i % 3 == 0 else leaf, "bark": Color(0.36, 0.27, 0.20)})
	for i in 36:
		var a := rng.randf() * TAU
		var r := rng.randf_range(30.0, 44.0)
		var at := Vector3(cos(a) * r, GROUND_Y, sin(a) * r)
		if i % 3 == 0:
			flora.add("rock_%d" % (1 + i % 5), at, rng.randf() * TAU, rng.randf_range(1.5, 3.0), 1.0, {"rock": (M.rock as StandardMaterial3D).albedo_color})
		else:
			flora.add("bush_%d" % (1 + i % 3), at, rng.randf() * TAU, rng.randf_range(2.0, 3.5), 1.0, {"leaves": leaf.darkened(0.15)})
	return root
