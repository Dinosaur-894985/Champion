class_name RuinKit
extends RefCounted
## A 하늘 유적의 블렌더 건축 조각 (assets/arena/sky_ruins.glb, tools/blender/make_ruins.py).
## 상자를 쌓던 기둥·건물 장식을 세밀한 조각(곡선 받침, 실제로 판 세로 홈, 소용돌이, 처마 이빨 장식,
## 엇갈린 귀돌, 아치 창·문)으로 바꾼다. 충돌은 예전 상자 그대로라 밟기·벽 타기·판정은 같다.
## 조각에는 무늬 좌표(UV)가 없어 고리마다 재질별로 한 덩어리로 합쳐진다 (LowPoly.merge_static).

const PATH := "res://assets/arena/sky_ruins.glb"
const W := 2.4            # 기둥 조각의 발자국 기준
const BASE_H := 0.76      # 주춧돌 높이
const CAP_H := 1.1        # 기둥머리 높이 (윗면 = 기둥 꼭대기)
const LIFT := 0.025       # 밟는 면을 살짝 올림 (Arena.LIFT_TOP 과 같음)
const CORNICE_H := 0.6    # 처마 돌림띠가 덮는 높이
const BASE_MOLD_H := 0.5
const DOOR_OFF := 0.0     # 문 자리 (경기장 가운데를 보는 면의 가운데)

static var _src := {}     # 조각 이름 -> 원본 메시
static var _made := {}    # [이름, 재질들] -> 경기장 재질을 입힌 메시
static var _shadow := {}  # [이름, 재질] -> 그림자 전용 간단한 메시 (없으면 null)
## 그림자 전용 모양은 세밀한 조각의 삼각형을 이만큼(이상)만 남긴 단계를 쓴다 (가져올 때 만든 LOD)
const SHADOW_KEEP := 0.2


## 이 경기장 재질로 쓸 수 있나 (A 하늘의 흰 돌 모양에만)
static func ok(M: Dictionary) -> bool:
	if str(M.get("deco", "a")) != "a" or str(M.get("theme", "sky")) in ["garden", "snow"]:
		return false
	return not _source().is_empty()


static func _source() -> Dictionary:
	if _src.is_empty() and ResourceLoader.exists(PATH):
		var inst := (load(PATH) as PackedScene).instantiate()
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			_src[str(mi.name)] = (mi as MeshInstance3D).mesh
		inst.free()
	return _src


## 재질 이름대로 경기장 재질을 입힌 메시 (band: 건물마다 다른 띠 색)
static func mesh(name: String, M: Dictionary, band: Material = null) -> Mesh:
	var key := "%s|%d|%d" % [name, M.get("stone").get_instance_id(), band.get_instance_id() if band else 0]
	if _made.has(key):
		return _made[key]
	var src: Mesh = _source().get(name)
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		# 합치기(merge_static)는 꼭짓점·법선·순서만 쓴다: 나머지(접선 등)는 뺀다
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
		a[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
		a[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var sm := src.surface_get_material(s)
		var mname := sm.resource_name if sm else "stone"
		if mname == "brass_plain" and not M.has(mname):
			mname = "brass"
		var m: Material = band if (mname == "band" and band) else M.get(mname, M.get("stone2") if mname == "slate" else M.get("stone"))
		out.surface_set_material(s, m)
	_made[key] = out
	return out


## 그림자 전용 간단한 모양 (렉 줄이기, 2026-12-16).
## 해 그림자는 화면 한 장에 경기장을 여러 번(그림자 단계마다) 다시 그리는데, 세밀한 조각을 그대로 쓰면
## 웹(크롬)에서 그리는 삼각형이 두 배가 넘었다. 그림자 모양은 멀리서 보는 실루엣이라
## 가져올 때 미리 만든 간단한 단계(LOD)로 그려도 겉모습은 같다. 간단한 단계가 없는 작은 조각은 null.
static func shadow_mesh(name: String, M: Dictionary) -> Mesh:
	var key := "%s|%d" % [name, M.get("stone").get_instance_id()]
	if not _shadow.has(key):
		_shadow[key] = lod_shadow(_source().get(name), M.get("stone"))
	return _shadow[key]


## 가져올 때 만든 간단한 단계(LOD)로 그림자 전용 메시를 만든다 (다른 조각 묶음도 쓴다: HarborKit 등).
## 간단한 단계가 없으면 null (whole=true 면 그대로의 모양을 한 덩어리·한 재질로 돌려준다:
## 재질마다 따로 그림자를 그리지 않고, 고리마다 그림자 덩어리 하나에 합쳐진다)
static func lod_shadow(src: Mesh, mat: Material, whole := false) -> Mesh:
	var vs := PackedVector3Array()
	var idx := PackedInt32Array()
	var full := 0
	for s in src.get_surface_count():
		var d: Dictionary = RenderingServer.mesh_get_surface(src.get_rid(), s)
		var n0: int = d.get("index_count", 0)
		full += n0
		var pick := PackedInt32Array()
		var lods: Array = d.get("lods", [])
		var arr := src.surface_get_arrays(s)
		var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ib: PackedByteArray = d.get("index_data", PackedByteArray())
		var wide: bool = n0 > 0 and ib.size() / n0 == 4   # 꼭짓점이 많으면 번호가 4바이트
		for lod in lods:
			var bytes: PackedByteArray = lod.get("index_data", PackedByteArray())
			var cnt := bytes.size() / (4 if wide else 2)
			if cnt < n0 and cnt >= int(n0 * SHADOW_KEEP):
				pick = bytes.to_int32_array() if wide else _u16(bytes)
		if pick.is_empty():
			pick = arr[Mesh.ARRAY_INDEX]
		var base := vs.size()
		vs.append_array(sv)
		for i in pick:
			idx.append(base + i)
	if idx.size() >= full and not whole:
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	# 법선은 그림자 그리기에 안 쓰지만 합치기(merge_static)가 꼭짓점마다 하나씩 원한다
	var nn := PackedVector3Array()
	nn.resize(vs.size())
	nn.fill(Vector3.UP)
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.surface_set_material(0, mat)
	return out


static func _u16(b: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(b.size() / 2)
	for i in out.size():
		out[i] = b.decode_u16(i * 2)
	return out


static func _put(p: Node3D, name: String, M: Dictionary, xf: Transform3D, band: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name, M, band)
	mi.transform = xf
	p.add_child(mi)
	# 그림자는 간단한 모양이 대신 드리운다 (보이는 건 세밀한 조각 그대로)
	var sm := shadow_mesh(name, M)
	if sm:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh := MeshInstance3D.new()
		sh.mesh = sm
		sh.transform = xf
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		p.add_child(sh)
		mi.set_meta("shadow_proxy", sh)
	return mi


## 이 조각은 그림자를 아예 드리우지 않게 (그림자 전용 모양도 지운다)
static func no_shadow(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mi.has_meta("shadow_proxy"):
		var sh: Node = mi.get_meta("shadow_proxy")
		mi.remove_meta("shadow_proxy")
		if is_instance_valid(sh):
			sh.get_parent().remove_child(sh)
			sh.free()


## 바깥 방향 d 를 보는 면에 놓는 틀 (조각의 +Z 가 d, +X 가 면을 따라)
static func face_basis(d: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(d), Vector3.UP, d)


# ---------------- 기둥 ----------------

## 흰 돌 기둥: 주춧돌, 1m 기둥몸 조각을 쌓고, 놋쇠 띠, 기둥머리. 높이가 너무 낮으면 false (예전 모양으로)
static func pillar(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> bool:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var shaft := size.y - BASE_H - CAP_H + 0.04
	if shaft < 0.6:
		return false
	var c0 := Vector3(center.x, 0, center.z)
	var sc := Vector3(size.x / W, 1.0, size.z / W)
	_put(p, "col_base", M, Transform3D(Basis.from_scale(sc), c0 + Vector3.UP * bottom))
	var n := maxi(1, roundi(shaft))
	var th := shaft / n
	for k in n:
		# 아래 두 조각은 청회색 돌 (짙은 밑동 + 밝은 몸통: 멀리서도 기둥 모양이 또렷하다)
		var piece := "col_shaft_dark" if k < 2 and n >= 4 else "col_shaft"
		# 세월에 깨진 조각을 섞는다 (모서리·이음매가 떨어져 나가고 금이 감; 자리마다 고정)
		var wv := (absi(int(center.x * 7.0 + center.z * 13.0)) + k * 5) % 4
		if wv > 0:
			piece += "_w%d" % (wv - 1)
		_put(p, piece, M, Transform3D(Basis.from_scale(Vector3(sc.x, th, sc.z)), c0 + Vector3.UP * (bottom + BASE_H - 0.02 + k * th)))
	# 경기장 가운데를 보는 면에 문장판 (기둥 2/3 높이)
	if n >= 4:
		var fd := Vector3(-signf(center.x), 0, 0) if absf(center.x) >= absf(center.z) else Vector3(0, 0, -signf(center.z))
		if fd == Vector3.ZERO:
			fd = Vector3(0, 0, 1)   # 한가운데 기둥 (훈련장): 보는 쪽이 없으면 남쪽 면에 (방향이 0 이면 문장판 크기가 0 이 되어 오류)
		var half := (size.x if fd.x != 0.0 else size.z) * 0.5 - 0.04 * (sc.x if fd.x != 0.0 else sc.z)
		# 방패 문장판: 용이 감은 모서리 반대쪽으로 조금 비켜서 (용 발이 가리지 않게)
		var dgc := Vector3(-1.0 if center.x >= 0.0 else 1.0, 0, -1.0 if center.z >= 0.0 else 1.0)
		var away := -(dgc - fd * dgc.dot(fd)).normalized() if n >= 3 else Vector3.ZERO
		_put(p, "plaque", M, Transform3D(face_basis(fd).scaled_local(Vector3.ONE * clampf(sc.x, 0.9, 1.3)), c0 + fd * (half + 0.01) + away * 0.42 * sc.x + Vector3.UP * (bottom + BASE_H + shaft * 0.6)))
	# 청동 용: 꼬리는 주춧돌 위, 몸은 경기장 가운데를 보는 모서리를 물결치며 감고 올라 기둥머리 밑에서 고개를 내민다
	if n >= 3:
		var lv := clampi(n, 3, 10)
		var dg := Vector3(-1.0 if center.x >= 0.0 else 1.0, 0, -1.0 if center.z >= 0.0 else 1.0)
		var rot := Basis(Vector3.UP, atan2(dg.x, dg.z) - atan2(1.0, 1.0))
		var ys := shaft / lv
		_put(p, "dragon_%d" % lv, M, Transform3D(rot * Basis.from_scale(Vector3(sc.x, ys, sc.z)), c0 + Vector3.UP * (bottom + BASE_H - 0.02)))
	var band_y := bottom + size.y * 0.4
	if band_y > bottom + BASE_H + 0.2 and band_y < top - CAP_H - 0.3:
		_put(p, "col_band", M, Transform3D(Basis.from_scale(sc), c0 + Vector3.UP * band_y))
	_put(p, "col_cap", M, Transform3D(Basis.from_scale(sc), c0 + Vector3.UP * (top - CAP_H + LIFT)))
	return true


# ---------------- 건물 ----------------

## 건물 둘레 장식: 위 처마 돌림띠(band 색), 아래 굽 돌림띠, 네 모서리 엇갈린 귀돌.
##   base_on: 아래 굽을 둘지 (위에 얹힌 탑은 지붕 위라 굽이 필요 없다)
static func trim(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, band: Material, base_on := true) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	for f in 4:
		var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5)).snapped(Vector3.ONE * 0.001)
		var half := size.x * 0.5 if f % 2 == 0 else size.z * 0.5
		var length := size.z if f % 2 == 0 else size.x
		var b := face_basis(d)
		_edge(p, "cornice", M, b, c0 + d * half + Vector3.UP * (top + LIFT), length + 0.4, band)
		if base_on:
			_edge(p, "base_mold", M, b, c0 + d * half + Vector3.UP * bottom, length + 0.2)
	# 귀돌: 굽 위에서 처마 밑까지
	var y0 := bottom + (BASE_MOLD_H - 0.05 if base_on else 0.0)
	var y1 := top - CORNICE_H + 0.05
	var rows := maxi(1, roundi(y1 - y0))
	var rh := (y1 - y0) / rows
	for corner in 4:
		var th := corner * PI * 0.5
		var cb := Basis(Vector3.UP, th)
		var o := cb * Vector3(size.x * 0.5, 0, size.z * 0.5) if corner % 2 == 0 else cb * Vector3(size.z * 0.5, 0, size.x * 0.5)
		for k in rows:
			var qv := (corner * 3 + k + absi(int(center.x + center.z))) % 4
			_put(p, "quoin" if qv >= 2 else "quoin_w%d" % qv, M, Transform3D(cb.scaled_local(Vector3(1, rh, 1)), c0 + o + Vector3.UP * (y0 + k * rh)))


## 소품 하나 (at = 바닥, d = 앞, 크기 sc)
static func prop(p: Node3D, name: String, at: Vector3, d: Vector3, M: Dictionary, sc := 1.0) -> MeshInstance3D:
	return _put(p, name, M, Transform3D(face_basis(d).scaled_local(Vector3.ONE * sc), at))


## 위 모서리 넷에 용머리 낙수받이 (처마 밑)
static func gargoyles(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var y := center.y + size.y * 0.5 - CORNICE_H - 0.12
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var dg := Vector3(sx, 0, sz).normalized()
			var at := Vector3(center.x + sx * size.x * 0.5, y, center.z + sz * size.z * 0.5)
			_put(p, "gargoyle", M, Transform3D(face_basis(dg), at + dg * 0.03))


## 1m 조각을 한 변을 따라 늘어놓는다 (끝이 남지 않게 조금씩 늘림). b: 면 틀, at: 변 가운데
static func _edge(p: Node3D, name: String, M: Dictionary, b: Basis, at: Vector3, length: float, band: Material = null) -> void:
	var n := maxi(1, ceili(length - 0.05))
	var w := length / n
	for k in n:
		var x := -length * 0.5 + (k + 0.5) * w
		_put(p, name, M, Transform3D(b.scaled_local(Vector3(w, 1, 1)), at + b.x * x), band)


## 아치 창 (구멍 아래 y = 바닥 높이). at: 벽면 위 점
static func window(p: Node3D, at: Vector3, d: Vector3, M: Dictionary) -> void:
	_put(p, "window", M, Transform3D(face_basis(d), at))


static func door(p: Node3D, at: Vector3, d: Vector3, M: Dictionary) -> void:
	_put(p, "door", M, Transform3D(face_basis(d), at))


# ---------------- 깃발 ----------------

## 문장 깃발: 막대 가운데가 at, 천은 아래로, 앞면이 d
static func banner(p: Node3D, at: Vector3, d: Vector3, M: Dictionary) -> MeshInstance3D:
	return _put(p, "banner", M, Transform3D(face_basis(d), at))


## 가장자리 깃대 (p 의 원점이 바닥)
static func standard(p: Node3D, M: Dictionary) -> MeshInstance3D:
	return _put(p, "standard", M, Transform3D.IDENTITY)


## 둥근 문장판 (벽면 at, 바깥 d, 크기 sc: 1 = 지름 0.72m)
static func medallion(p: Node3D, at: Vector3, d: Vector3, M: Dictionary, sc := 1.0) -> MeshInstance3D:
	return _put(p, "medallion", M, Transform3D(face_basis(d).scaled_local(Vector3.ONE * sc), at))


## 벽 기둥: 굽 위(at = 벽면 위 아래쪽 점)에서 height 만큼 1m 조각을 쌓고 머리를 얹는다
static func pilaster(p: Node3D, at: Vector3, d: Vector3, height: float, M: Dictionary) -> void:
	var b := face_basis(d)
	var cap_h := 0.26
	var shaft := height - cap_h
	var n := maxi(1, roundi(shaft))
	var th := shaft / n
	for k in n:
		_put(p, "pilaster", M, Transform3D(b.scaled_local(Vector3(1, th, 1)), at + Vector3.UP * (k * th)))
	_put(p, "pilaster_cap", M, Transform3D(b, at + Vector3.UP * shaft))


## 맹세 비석 (부서지는 돌기둥 모양): v 의 원점이 밑동, s 크기에 맞춰 늘린다
static func stele(v: Node3D, s: Vector3, M: Dictionary) -> void:
	_put(v, "stele", M, Transform3D(Basis.from_scale(Vector3(s.x / 1.6, s.y / 4.6, s.z / 1.6)), Vector3.ZERO))


## 떠 있는 다리 밑 아치: at = 다리 밑면 가운데, long_ax = 다리 방향
static func bridge_arch(p: Node3D, at: Vector3, long_ax: Vector3, long_len: float, short_len: float, M: Dictionary) -> void:
	var b := Basis(long_ax, Vector3.UP, long_ax.cross(Vector3.UP)).orthonormalized()
	_put(p, "bridge_arch", M, Transform3D(b.scaled_local(Vector3(long_len / 11.6, 1.0, short_len / 1.8)), at))


## 짚라인 기둥 (at = 기둥 아래, 높이 h)
static func zip_post(p: Node3D, at: Vector3, h: float, M: Dictionary) -> MeshInstance3D:
	return _put(p, "zip_post", M, Transform3D(Basis.from_scale(Vector3(1, h, 1)), at))
