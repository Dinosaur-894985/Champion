class_name CanyonKit
extends RefCounted
## 협곡 훈련장의 블렌더 조각 (assets/arena/canyon_kit.glb, tools/blender/make_canyon.py).
## 넓어진 바깥 마을·보급 기지·원거리 사격장의 겉모습: 흙벽 집(둥근 흙 테·통나무 서까래 끝·나무 창과 문·천막 차양),
## 나무 상자 더미, 물탱크 탑(널빤지 몸 + 사다리), 망루(네모 기둥 + 널판 바닥), 밧줄 다리, 바위, 옥빛 깃발, 거리 표지판.
## 충돌은 배치 표의 상자 그대로라 밟기·벽 타기·판정이 같다. 조각에는 UV 가 없어 고리마다 재질별로 한 덩어리로 합쳐지고,
## 그림자는 간단한 단계(LOD)가 대신 드리운다 (RuinKit.lod_shadow). 작은 소품은 그림자를 끈다.

const PATH := "res://assets/arena/canyon_kit.glb"
const FLOOR_H := 3.2         # 흙벽 집 한 층 높이 (창 줄)

static var _src := {}
static var _made := {}
static var _shadow := {}


## 협곡 훈련장(train 테마)에서만
static func ok(M: Dictionary) -> bool:
	if str(M.get("theme", "")) != "train":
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
static func put(p: Node3D, name: String, M: Dictionary, xf: Transform3D, shadow := false) -> MeshInstance3D:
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


static func _row(p: Node3D, name: String, M: Dictionary, b: Basis, at: Vector3, length: float, sy := 1.0) -> void:
	var n := maxi(1, ceili(length - 0.05))
	var w := length / n
	for k in n:
		put(p, name, M, Transform3D(b.scaled_local(Vector3(w, sy, 1)), at + b.x * (-length * 0.5 + (k + 0.5) * w)))


static func _skip(skip: Array, d: Vector3) -> bool:
	return skip.any(func(s: Vector3) -> bool: return s.dot(d) > 0.9)


# ---------------- 흙벽 집 ----------------

## 흙벽 집: 흙 몸 + 돌 밑단 + 지붕 둘레 흙 테 + 통나무 서까래 끝 + 층마다 창 + face 면 문과 천막 차양.
## skip: 계단이 닿는 면 (문·차양을 두지 않는다). 그림자는 몸 상자가 드리운다
static func adobe(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, face: Vector3, skip: Array = [], seed_v := 0) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	var body := LowPoly.part(p, LowPoly.box(size - Vector3(0.04, 0.0, 0.04)), M.stone, center)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if bottom < 0.5:
		ArenaDeco._box(p, Vector3(size.x + 0.16, 0.45, size.z + 0.16), M.stone2, Vector3(center.x, bottom + 0.22, center.z))
	var floors := maxi(1, int((size.y + 0.4) / FLOOR_H))
	var door_face := face if not _skip(skip, face) else Vector3.ZERO
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		var half: float = fc[1]
		var length: float = fc[2]
		var b := face_basis(d)
		var fp := c0 + d * half
		_row(p, "plaster_band", M, b, fp + Vector3.UP * top, length)
		# 서까래 끝: 긴 두 면에만, 1.1m 마다
		if length >= 5.0 and absf(d.x) < 0.5:
			var nv := maxi(2, int(length / 1.1))
			for k in nv:
				var x := -length * 0.5 + (k + 0.5) * length / nv
				put(p, "viga", M, Transform3D(b, fp + b.x * x + Vector3.UP * (top - 0.62)))
		# 창: 층마다, 3m 마다 (문 자리는 비운다)
		var nw := maxi(1, int((length - 0.6) / 3.0))
		for fl in floors:
			var wy := bottom + 1.0 + fl * FLOOR_H
			if wy + 1.1 > top - 0.5:
				continue
			for k in nw:
				var x := -length * 0.5 + (k + 0.5) * length / nw
				if fl == 0 and d == door_face and absf(x) < 1.4:
					continue
				if (k + fl + seed_v) % 3 == 2 and nw > 1:
					continue   # 군데군데 빈 벽 (똑같이 늘어서지 않게)
				put(p, "window_adobe", M, Transform3D(b, fp + b.x * x + Vector3.UP * wy + d * 0.01))
	if door_face != Vector3.ZERO and bottom < 0.5:
		var b2 := face_basis(door_face)
		var half2: float = size.x * 0.5 if absf(door_face.x) > 0.5 else size.z * 0.5
		var dp := c0 + door_face * (half2 + 0.01) + Vector3.UP * bottom
		put(p, "door_adobe", M, Transform3D(b2, dp))
		awning(p, M, b2, dp + Vector3.UP * 2.75, 3.0, 2.75)


## 천막 차양 (벽에 붙은 윗변 가운데 at, 너비 w). 앞 끝을 받치는 나무 기둥 둘 (땅까지 h_ground)
static func awning(p: Node3D, M: Dictionary, b: Basis, at: Vector3, w: float, h_ground: float) -> void:
	var n := maxi(1, roundi(w))
	var sw := w / n
	for k in n:
		put(p, "awning", M, Transform3D(b.scaled_local(Vector3(sw, 1, 1)), at + b.x * (-w * 0.5 + (k + 0.5) * sw)))
	var ph := h_ground - 0.6
	if ph > 0.4:
		for s in [-1.0, 1.0]:
			put(p, "pole", M, Transform3D(b.scaled_local(Vector3(1, ph, 1)), at + b.x * (s * (w * 0.5 - 0.1)) + b.z * 1.55 - Vector3.UP * (h_ground)))


# ---------------- 나무 ----------------

## 나무 상자 더미: 발자국을 1m 가량 상자로 나누고 높이 1.1 마다 한 층 (윗면 = 상자 윗면). 층마다 돌려 놓는다
static func crates(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var nx := maxi(1, roundi(size.x / 1.1))
	var nz := maxi(1, roundi(size.z / 1.1))
	var ny := maxi(1, roundi(size.y / 1.1))
	var sx := size.x / nx
	var sz := size.z / nz
	var sy := size.y / ny
	for iy in ny:
		for ix in nx:
			for iz in nz:
				var k := ix * 7 + iz * 13 + iy * 5 + int(absf(center.x * 3.0 + center.z))
				var yaw := PI * 0.5 * (k % 4) if absf(sx - sz) < 0.05 else PI * (k % 2)
				var at := Vector3(center.x - size.x * 0.5 + (ix + 0.5) * sx, bottom + iy * sy, center.z - size.z * 0.5 + (iz + 0.5) * sz)
				put(p, "crate", M, Transform3D(Basis.from_scale(Vector3(sx, sy, sz)) * Basis(Vector3.UP, yaw), at))
	var sh := LowPoly.part(p, LowPoly.box(size * 0.98), M.wood, center)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## 물탱크 탑: 네 모서리 기둥 + 널빤지 벽 + 한쪽 면 사다리, 꼭대기 2.6m 는 물탱크 (윗면 = 탱크 지붕)
static func tank_tower(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, ladder_dir := Vector3(0, 0, 1)) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var body_h := size.y - 2.6
	var c0 := Vector3(center.x, 0, center.z)
	var inner := LowPoly.part(p, LowPoly.box(Vector3(size.x - 0.3, body_h, size.z - 0.3)), M.wood_dark, Vector3(center.x, bottom + body_h * 0.5, center.z))
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		var b := face_basis(d)
		var fp := c0 + d * (float(fc[1]) - 0.15)
		var length: float = float(fc[2]) - 0.5
		var rows := maxi(1, roundi(body_h / 1.0))
		for r in rows:
			_row(p, "plank_wall", M, b, fp + Vector3.UP * (bottom + r * body_h / rows), length, body_h / rows)
		if d.dot(ladder_dir) > 0.9:
			var nl := int(size.y)
			for k in nl:
				put(p, "ladder", M, Transform3D(b.scaled_local(Vector3(1, size.y / nl, 1)), c0 + d * float(fc[1]) + Vector3.UP * (bottom + k * size.y / nl)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			put(p, "post", M, Transform3D(Basis.from_scale(Vector3(1, body_h + 0.2, 1)), Vector3(center.x + sx * (size.x * 0.5 - 0.2), bottom, center.z + sz * (size.z * 0.5 - 0.2))))
	var tk := put(p, "tank", M, Transform3D(Basis.from_scale(Vector3(size.x / 3.0, 1, size.z / 3.0)), Vector3(center.x, top - 2.6, center.z)))
	tk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## 네모 나무 기둥 (망루 다리)
static func post(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var mi := put(p, "post", M, Transform3D(Basis.from_scale(Vector3(size.x / 0.4, size.y, size.z / 0.4)), Vector3(center.x, bottom, center.z)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## 널판 바닥 (망루 바닥·밧줄 다리). rails: 긴 두 변에 밧줄 난간 (다리일 때)
static func deck(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, rails := false) -> void:
	var top := center.y + size.y * 0.5
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var width := size.z if along_x else size.x
	var b: Basis = Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
	var n := maxi(1, ceili(length - 0.05))
	var w := length / n
	for k in n:
		var at: Vector3 = Vector3(center.x, top, center.z) + b.x * (-length * 0.5 + (k + 0.5) * w)
		put(p, "plank_deck", M, Transform3D(b.scaled_local(Vector3(w, 1, width)), at))
	var under := LowPoly.part(p, LowPoly.box(Vector3(size.x - 0.1, maxf(0.05, size.y - 0.18), size.z - 0.1)), M.wood_dark, center - Vector3.UP * 0.09)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if rails:
		for s in [-1.0, 1.0]:
			for k in n:
				var at: Vector3 = Vector3(center.x, top, center.z) + b.x * (-length * 0.5 + (k + 0.5) * w) + b.z * (s * (width * 0.5 - 0.06))
				put(p, "rope_rail", M, Transform3D(b.scaled_local(Vector3(w, 1, 1)), at))


## 바위 덩어리: 층마다 들고 난 붉은 사암 줄무늬 + 윗면 사암판 (블렌더 rock_block 을 발자국·높이에 맞춰 늘린다)
static func rock(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var seed_v := int(absf(center.x * 11.0 + center.z * 5.0))
	var yaw := PI * (seed_v % 2)
	var mi := put(p, "rock_block", M, Transform3D(Basis.from_scale(size) * Basis(Vector3.UP, yaw), Vector3(center.x, bottom, center.z)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# ---------------- 깃발·표지판 ----------------

static func banner(p: Node3D, M: Dictionary, pos: Vector3, yaw: float) -> void:
	put(p, "banner", M, Transform3D(Basis(Vector3.UP, yaw), pos))


static func dist_sign(p: Node3D, M: Dictionary, pos: Vector3, yaw: float, text: String) -> void:
	put(p, "dist_sign", M, Transform3D(Basis(Vector3.UP, yaw), pos))
	var t := Label3D.new()
	t.text = text
	t.font_size = 96
	t.outline_size = 0
	t.pixel_size = 0.006
	t.modulate = Color(0.22, 0.13, 0.08)
	t.position = pos + Basis(Vector3.UP, yaw) * Vector3(0, 1.68, 0.12)
	t.rotation.y = yaw
	p.add_child(t)
