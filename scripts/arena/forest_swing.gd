class_name ForestSwing
extends AnimatableBody3D
## 큰 가지 나무에 매달린 그네 통나무 발판 (ForestMotion 이 만든다). 네 줄이 평행사변형으로 매달려 발판은 늘 수평을
## 유지한 채 좌우로 크게 흔들린다. 위에 선 몸은 물리 엔진이 발판 속도로 함께 옮기고, 뛰어내리면 그 속도를 받아
## 멀리 날아간다 (sync_to_physics). 갈고리는 걸리지 않는다.

const SIZE := Vector3(3.2, 0.5, 2.4)   # 발판 (x 가 흔들리는 방향)
const HANG := 1.2                       # 매다는 자리 간격의 반 (흔들리는 방향으로)

var pivot := Vector3.ZERO      # 줄 위 끝 가운데 (가지 끝 들보)
var dir := Vector3.RIGHT       # 흔들리는 방향 (수평)
var rope := 9.0
var swing := 40.0              # 도
var period := 7.0
var phase := 0.0
var _ropes: Array[Node3D] = []


func setup(fm: Node3D, pv: Vector3, d: Vector3, length: float, sw: float, per: float, ph: float, M: Dictionary, kit: bool) -> void:
	pivot = pv
	dir = d
	rope = length
	swing = sw
	period = per
	phase = ph
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	set_meta("no_climb", true)
	set_meta("no_grapple", true)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = SIZE
	col.shape = sh
	col.position.y = -SIZE.y * 0.5
	add_child(col)
	var vis := Node3D.new()
	add_child(vis)
	if kit:
		ForestKit.put(vis, "swing_log", M, Transform3D.IDENTITY)
	else:
		LowPoly.part(vis, LowPoly.box(SIZE), M.wood, Vector3(0, -SIZE.y * 0.5, 0))
	LowPoly.merge_static(vis)
	# 줄: 매다는 자리 둘에서 발판 네 귀로 (V 모양 둘). 자리마다 한 덩어리로 돌린다
	var cross := Vector3.UP.cross(d)
	for s in [-1.0, 1.0]:
		var r := Node3D.new()
		r.position = pivot + dir * s * HANG
		fm.add_child(r)
		for z in [-1.0, 1.0]:
			_line(r, Vector3.ZERO, Vector3.DOWN * rope + cross * z * (SIZE.z * 0.5 - 0.2), M.rope)
		LowPoly.merge_static(r)
		_ropes.append(r)
	at_time(0.0)


static func _line(parent: Node3D, a: Vector3, b: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.07, 1.0)
	mi.mesh = LowPoly.flat(bm)   # 합칠 수 있게 (PrimitiveMesh 는 merge_static 이 못 다룬다)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var d := b - a
	var up := Vector3.FORWARD if absf(d.normalized().y) > 0.9 else Vector3.UP
	mi.transform = Transform3D(Basis.looking_at(d, up).scaled_local(Vector3(1, 1, d.length())), (a + b) * 0.5)


## 지금 흔들린 각도 (라디안)
func angle(t: float) -> float:
	return deg_to_rad(swing) * sin(TAU * (t / period + phase))


## 발판 윗면 가운데 자리
func spot(t: float) -> Vector3:
	var rot := Basis(Vector3.UP.cross(dir).normalized(), -angle(t))
	return pivot + rot * (Vector3.DOWN * rope)


func at_time(t: float) -> void:
	var rot := Basis(Vector3.UP.cross(dir).normalized(), -angle(t))   # 발판 x 를 흔들리는 방향에 맞춘다
	transform = Transform3D(Basis(Vector3.UP, -atan2(dir.z, dir.x)), pivot + rot * (Vector3.DOWN * rope))
	for r in _ropes:
		r.basis = rot
