class_name TempleKit
extends RefCounted
## D 설산 사원의 블렌더 조각 (assets/arena/temple_kit.glb, tools/blender/make_temple.py).
## 붉은 상자 같던 구조물을 눈 덮인 산사다운 모습으로 바꾼다: 돌 축대 위 옻칠 기둥·창살 벽·기와 처마(고드름)의 본전과 탑,
## 종이 매달린 종루(바깥 모서리 기둥), 큰 석등(부서지는 기둥), 작은 석등(낮은 엄폐물), 팔각 문양 하늘 제단, 눈 담장(벽 달리기).
## 충돌은 예전 상자 그대로라 밟기·벽 타기·판정은 같다 (처마는 윗면 높이에서 바깥으로 내려가 밟는 면을 가리지 않는다).
## 조각에는 UV 가 없어 고리마다 재질별로 한 덩어리로 합쳐지고, 그림자는 간단한 단계(LOD)가 대신 드리운다 (RuinKit.lod_shadow).

const PATH := "res://assets/arena/temple_kit.glb"
const LIFT := 0.02
const POST_GAP := 2.6        # 벽 기둥 사이 (대략)

static var _src := {}
static var _made := {}
static var _shadow := {}


## 설산 사원(D 배치 + snow 테마)에서만
static func ok(M: Dictionary) -> bool:
	if str(M.get("deco", "a")) != "d" or str(M.get("theme", "")) != "snow":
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


## 네 면: [바깥 방향, 면까지 거리, 면 길이]
static func _faces(size: Vector3) -> Array:
	var out := []
	for f in 4:
		var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5)).snapped(Vector3.ONE * 0.001)
		out.append([d, size.x * 0.5 if f % 2 == 0 else size.z * 0.5, size.z if f % 2 == 0 else size.x])
	return out


## 한 변을 따라 1m 조각을 늘어놓는다
static func _row(p: Node3D, name: String, M: Dictionary, b: Basis, at: Vector3, length: float, shadow := false, sy := 1.0) -> void:
	var n := maxi(1, ceili(length - 0.05))
	var w := length / n
	for k in n:
		put(p, name, M, Transform3D(b.scaled_local(Vector3(w, sy, 1)), at + b.x * (-length * 0.5 + (k + 0.5) * w)), shadow)


## 윗단 둘레 처마 (윗면 높이 top). skip: 처마를 두지 않을 면 방향들 (계단이 닿는 면)
static func eaves(p: Node3D, center: Vector3, size: Vector3, top: float, M: Dictionary, skip: Array = []) -> void:
	var c0 := Vector3(center.x, 0, center.z)
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		if skip.any(func(s: Vector3) -> bool: return s.dot(d) > 0.9):
			continue
		_row(p, "eave", M, face_basis(d), c0 + d * float(fc[1]) + Vector3.UP * (top + LIFT), float(fc[2]))
	for corner in 4:
		var sx := 1.0 if corner == 0 or corner == 3 else -1.0
		var sz := 1.0 if corner < 2 else -1.0
		var cb := Basis(Vector3.UP, atan2(sx, sz) - PI * 0.25)
		var dx := Vector3(sx, 0, 0)
		var dz := Vector3(0, 0, sz)
		if skip.any(func(s: Vector3) -> bool: return s.dot(dx) > 0.9 or s.dot(dz) > 0.9):
			continue
		put(p, "eave_corner", M, Transform3D(cb, c0 + Vector3(sx * size.x * 0.5, top + LIFT, sz * size.z * 0.5)), false)


## 나무 벽 몸: 돌 축대(foot_h) 위로 옻칠 기둥(모서리 + POST_GAP 마다), 처마 밑 들보, 기둥 사이 창살 판 (face 면에는 문)
static func timber(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, foot_h: float, face := Vector3.ZERO, door := false) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	ArenaDeco._box(p, size - Vector3(0.08, 0.0, 0.08), M.paper, center)
	var y0 := bottom + foot_h
	var y1 := top - 0.36
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		var half: float = fc[1]
		var length: float = fc[2]
		var b := face_basis(d)
		var fp := c0 + d * half
		if foot_h > 0.05:
			_row(p, "stone_foot", M, b, fp + Vector3.UP * bottom, length, false, foot_h / 1.06)
		_row(p, "lac_beam", M, b, fp + Vector3.UP * (y1 - 0.12), length)
		# 기둥 사이 칸 (모서리 기둥은 아래에서 따로)
		var n := maxi(1, roundi(length / POST_GAP))
		var w := length / n
		var is_face := door and d.dot(face) > 0.9
		for k in n:
			var x := -length * 0.5 + (k + 0.5) * w
			if k > 0:
				put(p, "lac_post", M, Transform3D(b.scaled_local(Vector3(1, y1 - y0, 1)), fp + b.x * (x - w * 0.5) + Vector3.UP * y0), false)
			if is_face and k == n / 2 and y1 - bottom > 2.3:
				put(p, "lattice_door", M, Transform3D(b, fp + b.x * x + Vector3.UP * bottom), false)
				continue
			var ph := minf(1.2, y1 - y0 - 0.5)
			if ph > 0.5:
				put(p, "lattice", M, Transform3D(b.scaled_local(Vector3(w - 0.6, ph, 1)), fp + b.x * x + Vector3.UP * (y1 - 0.3 - ph)), false)
	for corner in 4:
		var sx := 1.0 if corner == 0 or corner == 3 else -1.0
		var sz := 1.0 if corner < 2 else -1.0
		put(p, "lac_post", M, Transform3D(Basis.from_scale(Vector3(1, y1 - y0 + 0.1, 1)), c0 + Vector3(sx * (size.x * 0.5 - 0.1), y0, sz * (size.z * 0.5 - 0.1))))


## 본전: 돌 축대 1m + 나무 벽 + 문(가운데를 보는 면) + 처마 (계단이 닿는 면은 처마 없이)
static func hall(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, face: Vector3, skip: Array) -> void:
	timber(p, center, size, M, 1.0, face, true)
	eaves(p, center, size, center.y + size.y * 0.5, M, skip)


## 탑 (본전 위): 나무 벽 + 가운데 높이에 처마 한 단 더 + 윗단 처마
static func pagoda(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	timber(p, center, size, M, 0.0)
	var bottom := center.y - size.y * 0.5
	eaves(p, center, size, bottom + size.y * 0.45, M)
	eaves(p, center, size, center.y + size.y * 0.5, M)


## 종루 (바깥 모서리 높은 기둥): 돌 축대 1.6m + 나무 벽 + 중간 처마 + 윗단 처마 + 처마 밑 네 면에 종
static func bell_tower(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	timber(p, center, size, M, 1.6)
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	eaves(p, center, size, bottom + 3.2, M)
	eaves(p, center, size, top, M)
	var c0 := Vector3(center.x, 0, center.z)
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		put(p, "bell", M, Transform3D(Basis.IDENTITY, c0 + d * (float(fc[1]) + 0.55) + Vector3.UP * (top - 0.45)), false)
		put(p, "bell", M, Transform3D(Basis.from_scale(Vector3.ONE * 0.8), c0 + d * (float(fc[1]) + 0.5) + Vector3.UP * (bottom + 3.2 - 0.4)), false)


## 큰 석등 (BreakablePillar 안: 밑동이 원점)
static func stone_lantern(v: Node3D, s: Vector3, M: Dictionary) -> void:
	put(v, "stone_lantern", M, Transform3D(Basis.from_scale(Vector3(s.x / 1.6, s.y / 4.6, s.z / 1.6)), Vector3.ZERO))


## 작은 석등 (낮은 엄폐물)
static func lantern_small(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	put(p, "lantern_small", M, Transform3D(Basis.from_scale(Vector3(size.x / 1.4, size.y / 1.1, size.z / 1.4)), Vector3(center.x, center.y - size.y * 0.5, center.z)))


## 하늘 제단 돌판 (윗면이 밟는 높이)
static func altar(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var lx := size.x >= size.z
	var b := Basis.IDENTITY if lx else Basis(Vector3.UP, PI * 0.5)
	var long_len := size.x if lx else size.z
	var short_len := size.z if lx else size.x
	put(p, "altar_slab", M, Transform3D(b * Basis.from_scale(Vector3(long_len / 6.0, 1.0, short_len / 3.0)), Vector3(center.x, center.y + size.y * 0.5, center.z)))


## 눈 담장 (벽 달리기 벽)
static func snow_wall(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var thin_x := size.x <= size.z
	var long_len := size.z if thin_x else size.x
	var thick := size.x if thin_x else size.z
	var b := Basis(Vector3.UP, PI * 0.5) if thin_x else Basis.IDENTITY
	put(p, "snow_wall", M, Transform3D(b * Basis.from_scale(Vector3(long_len / 6.0, size.y / 4.0, thick / 0.6)), Vector3(center.x, center.y - size.y * 0.5, center.z)))
