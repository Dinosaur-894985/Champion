class_name ArenaKit
extends RefCounted
## 블렌더 조각 묶음(glb)을 불러 놓는 공통 도우미 (E 달리는 열차, F 거대 시계탑).
## 조각의 재질 이름을 경기장 재질(_mats)로 바꿔 칠하고, 그림자는 간단한 모양이 대신 드리운다 (RuinKit.lod_shadow).
## 조각에는 UV 가 없어 LowPoly.merge_static 이 고리마다 재질별로 한 덩어리로 합친다.

const RAIL := "res://assets/arena/rail_kit.glb"
const CLOCK := "res://assets/arena/clock_kit.glb"

static var _src := {}      # 묶음 경로 -> {조각 이름: Mesh}
static var _made := {}
static var _shadow := {}


static func source(path: String) -> Dictionary:
	if not _src.has(path):
		var out := {}
		if ResourceLoader.exists(path):
			var inst := (load(path) as PackedScene).instantiate()
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				out[str(mi.name)] = (mi as MeshInstance3D).mesh
			inst.free()
		_src[path] = out
	return _src[path]


## swap: 재질 이름을 다른 경기장 재질로 (예: {"paint": "coral"} 이면 paint 를 주황으로)
static func mesh(path: String, name: String, M: Dictionary, swap := {}) -> Mesh:
	var key := "%s|%s|%s|%d" % [path, name, swap, M.stone.get_instance_id()]
	if _made.has(key):
		return _made[key]
	var src: Mesh = source(path).get(name)
	if src == null:
		push_error("조각 없음: %s" % name)
		return ArrayMesh.new()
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
		var mname: String = sm.resource_name if sm else "stone"
		mname = str(swap.get(mname, mname))
		out.surface_set_material(s, M.get(mname, M.stone))
	_made[key] = out
	return out


static func shadow_mesh(path: String, name: String, M: Dictionary) -> Mesh:
	var key := "%s|%s|%d" % [path, name, M.stone.get_instance_id()]
	if not _shadow.has(key):
		var src: Mesh = source(path).get(name)
		_shadow[key] = RuinKit.lod_shadow(src, M.stone, true) if src else null
	return _shadow[key]


## 조각 하나. shadow=false 면 그림자를 드리우지 않는다
static func put(path: String, p: Node3D, name: String, M: Dictionary, xf := Transform3D.IDENTITY, shadow := true, swap := {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(path, name, M, swap)
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	if shadow:
		var sm := shadow_mesh(path, name, M)
		if sm:
			var sh := MeshInstance3D.new()
			sh.mesh = sm
			sh.transform = xf
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			p.add_child(sh)
	return mi


## 바닥 자리 at 에, 늘림 sc, 방향 yaw(도) 로 놓는 자리
static func at(pos: Vector3, sc := Vector3.ONE, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(sc), pos)
