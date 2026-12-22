class_name HarborKit
extends RefCounted
## B 미래 항구의 블렌더 조각 (assets/arena/harbor_kit.glb, tools/blender/make_harbor.py).
## 하얀 판 상자를 쌓던 구조물을 항구다운 세밀한 조각으로 바꾼다: 짐 캡슐을 엇갈려 쌓은 탑, 부두 사무소
## (처마 띠·둥근 모서리·창·미닫이 문), 짐 썰매 단상, 주황 짐 상자 디딤, 유리 벽, 작은 등대(부서지는 기둥), 육각 화분.
## 충돌은 예전 상자 그대로라 밟기·벽 타기·판정은 같다. 조각에는 UV 가 없어 고리마다 재질별로 한 덩어리로 합쳐지고,
## 그림자는 가져올 때 만든 간단한 단계(LOD)가 대신 드리운다 (웹 렉 줄이기, RuinKit.lod_shadow).

const PATH := "res://assets/arena/harbor_kit.glb"
const W := 2.4            # 탑 조각 발자국 기준
const LIFT := 0.025
const CORNICE_H := 0.6
const BASE_H := 0.5

static var _src := {}
static var _made := {}
static var _shadow := {}


## 미래 항구(B 배치 + city 테마)에서만
static func ok(M: Dictionary) -> bool:
	if str(M.get("deco", "a")) != "b" or str(M.get("theme", "")) != "city":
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
	var key := "%s|%d" % [name, M.get("white").get_instance_id()]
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
		var mname := sm.resource_name if sm else "white"
		out.surface_set_material(s, M.get(mname, M.get("white")))
	_made[key] = out
	return out


static func shadow_mesh(name: String, M: Dictionary) -> Mesh:
	var key := "%s|%d" % [name, M.get("white").get_instance_id()]
	if not _shadow.has(key):
		_shadow[key] = RuinKit.lod_shadow(_source().get(name), M.get("white"), true)
	return _shadow[key]


## 조각 하나 (보이는 건 세밀한 모양, 그림자는 간단한 모양). shadow=false 면 그림자를 아예 안 드리운다
static func put(p: Node3D, name: String, M: Dictionary, xf: Transform3D, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name, M)
	mi.transform = xf
	p.add_child(mi)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
	var sm := shadow_mesh(name, M)
	if sm:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := MeshInstance3D.new()
		sh.mesh = sm
		sh.transform = xf
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		p.add_child(sh)
	return mi


static func face_basis(d: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(d), Vector3.UP, d)


# ---------------- 짐 캡슐 탑 ----------------

## 받침 위에 캡슐(약 2m)을 90도씩 엇갈려 쌓고, 꼭대기에 착지판
static func pillar(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> bool:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var body := size.y - BASE_H - 0.3
	if body < 1.2:
		return false
	var c0 := Vector3(center.x, 0, center.z)
	var sc := Vector3(size.x / W, 1.0, size.z / W)
	put(p, "pod_base", M, Transform3D(Basis.from_scale(sc), c0 + Vector3.UP * bottom))
	var n := maxi(1, roundi(body / 2.0))
	var h := body / n
	for k in n:
		var b := Basis(Vector3.UP, PI * 0.5 * float((k + int(absf(center.x + center.z))) % 2))
		put(p, "pod", M, Transform3D(b * Basis.from_scale(Vector3(sc.z if k % 2 else sc.x, h / 2.0, sc.x if k % 2 else sc.z)), c0 + Vector3.UP * (bottom + BASE_H - 0.02 + k * h)))
	put(p, "pod_cap", M, Transform3D(Basis.from_scale(sc), c0 + Vector3.UP * (top + LIFT)))
	return true


# ---------------- 부두 사무소 ----------------

## 둥근 하얀 몸 + 처마 띠 + 아래 굽 + 둥근 모서리 + 창 띠 (네 면) + 가운데를 보는 면에 미닫이 문
static func building(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, face: Vector3, face_half: float) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	ArenaDeco._soft(p, size - Vector3(0.04, 0.0, 0.04), 0.18, M.white, center)
	for f in 4:
		var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5)).snapped(Vector3.ONE * 0.001)
		var half := size.x * 0.5 if f % 2 == 0 else size.z * 0.5
		var length := size.z if f % 2 == 0 else size.x
		var b := face_basis(d)
		var fp := c0 + d * half
		_edge(p, "hb_cornice", M, b, fp + Vector3.UP * (top + LIFT), length + 0.1)
		if bottom < 0.05:
			_edge(p, "hb_base", M, b, fp + Vector3.UP * bottom, length + 0.04)
		# 창: 처마 밑에 한 줄 (문 자리는 비운다)
		var wy := maxf(bottom + 0.75, top - CORNICE_H - 1.15)
		if top - CORNICE_H - wy < 1.0:
			continue
		var n := maxi(1, int(length / 2.4))
		var is_face := d.dot(face) > 0.9
		for k in n:
			var x := (k + 0.5 - n * 0.5) * length / n
			if is_face and absf(x) < 1.3 and size.y >= 2.6:
				continue
			put(p, "hb_window", M, Transform3D(b.scaled_local(Vector3(minf(1.0, (length / n - 0.5) / 2.0), 1, 1)), fp + b.x * x + Vector3.UP * wy), false)
	# 둥근 모서리 기둥 (굽 위 ~ 처마 밑)
	var y0 := bottom + (BASE_H - 0.02 if bottom < 0.05 else 0.0)
	var y1 := top - CORNICE_H + 0.02
	for corner in 4:
		var sx := 1.0 if corner == 0 or corner == 3 else -1.0
		var sz := 1.0 if corner < 2 else -1.0
		var cb := Basis(Vector3.UP, atan2(sx, sz) - PI * 0.25)
		put(p, "hb_corner", M, Transform3D(cb.scaled_local(Vector3(1, y1 - y0, 1)), c0 + Vector3(sx * size.x * 0.5, y0, sz * size.z * 0.5)))
	# 미닫이 문 (가운데를 보는 면)
	if size.y >= 2.6:
		put(p, "hb_door", M, Transform3D(face_basis(face), c0 + face * (face_half + 0.01) + Vector3.UP * bottom), false)


## 1m 조각을 한 변을 따라 늘어놓는다
static func _edge(p: Node3D, name: String, M: Dictionary, b: Basis, at: Vector3, length: float) -> void:
	var n := maxi(1, ceili(length - 0.05))
	var w := length / n
	for k in n:
		var x := -length * 0.5 + (k + 0.5) * w
		put(p, name, M, Transform3D(b.scaled_local(Vector3(w, 1, 1)), at + b.x * x))


# ---------------- 낮은 단상·상자·벽·등대·화분 ----------------

## 짐 썰매 (3 x 6 단상만, 다른 크기는 false)
static func plinth(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> bool:
	var long_z := size.z >= size.x
	var w := size.x if long_z else size.z
	var l := size.z if long_z else size.x
	if absf(w - 3.0) > 0.6 or absf(l - 6.0) > 1.2:
		return false
	var b := Basis.IDENTITY if long_z else Basis(Vector3.UP, PI * 0.5)
	put(p, "sled_3x6", M, Transform3D(b * Basis.from_scale(Vector3(w / 3.0, size.y / 1.2, l / 6.0)), Vector3(center.x, center.y - size.y * 0.5, center.z)))
	return true


## 주황 짐 상자를 쌓은 디딤 (1.1m 마다 한 상자, 위로 갈수록 조금 작게)
static func step(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, idx: int) -> void:
	var bottom := center.y - size.y * 0.5
	var n := maxi(1, roundi(size.y / 1.1))
	var h := size.y / n
	for k in n:
		var shrink := 0.0 if k == n - 1 else 0.0
		var b := Basis(Vector3.UP, PI * 0.5 * float((k + idx) % 2))
		var sx := size.x - shrink
		var sz := size.z - shrink
		if k % 2 == 1:
			var t := sx
			sx = sz
			sz = t
		put(p, "crate", M, Transform3D(b * Basis.from_scale(Vector3(sx, h, sz)), Vector3(center.x, bottom + k * h, center.z)))


## 벽 달리기 유리벽: 1.5m 판을 늘어놓고 끝 기둥
static func runwall(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var thin_x := size.x <= size.z
	var l_ax := Vector3.BACK if thin_x else Vector3.RIGHT
	var long_len := size.z if thin_x else size.x
	var thick := size.x if thin_x else size.z
	var b := Basis(l_ax, Vector3.UP, l_ax.cross(Vector3.UP))
	var bottom := center.y - size.y * 0.5
	var n := maxi(1, roundi(long_len / 1.5))
	var w := long_len / n
	var c0 := Vector3(center.x, bottom, center.z)
	for k in n:
		var x := -long_len * 0.5 + (k + 0.5) * w
		put(p, "glass_panel", M, Transform3D(b.scaled_local(Vector3(w / 1.5, size.y / 4.0, thick / 0.6)), c0 + l_ax * x))
	put(p, "glass_post", M, Transform3D(b.scaled_local(Vector3(1, size.y / 4.0, thick / 0.6)), c0 + l_ax * (long_len * 0.5)))


## 작은 등대 (BreakablePillar 안: 밑동이 원점)
static func beacon(v: Node3D, s: Vector3, M: Dictionary) -> void:
	put(v, "beacon", M, Transform3D(Basis.from_scale(Vector3(s.x / 1.6, s.y / 4.6, s.z / 1.6)), Vector3.ZERO))


## 육각 화분 (덤불은 ArenaDeco 가 얹는다)
static func planter(p: Node3D, base: Vector3, size: Vector3, pot_h: float, M: Dictionary) -> void:
	put(p, "hex_planter", M, Transform3D(Basis.from_scale(Vector3(size.x / 1.96, pot_h / 0.7, size.z / 1.96)), base))


## 소품 하나 (at = 바닥, d = 앞, 크기 sc)
static func prop(p: Node3D, name: String, at: Vector3, d: Vector3, M: Dictionary, sc := 1.0, shadow := true) -> MeshInstance3D:
	return put(p, name, M, Transform3D(face_basis(d).scaled_local(Vector3.ONE * sc), at), shadow)
