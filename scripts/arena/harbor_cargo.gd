class_name HarborCargo
extends AnimatableBody3D
## 항구 기중기 팔 끝에 매달린 짐 캡슐 발판 (HarborMotion 이 만든다). 기중기 자리를 축으로 반지름 r 호를 따라
## 좌우로 오간다. 위에 선 몸은 물리 엔진이 발판 속도로 함께 옮긴다 (sync_to_physics). 갈고리는 걸리지 않는다.

var base := Vector3.ZERO
var inward := Vector3.FORWARD
var radius := 19.0
var top := 5.0
var swing := 48.0
var period := 18.0
var phase := 0.0


func setup(hm: HarborMotion, b: Vector3, inw: Vector3, r: float, y: float, sw: float, per: float, ph: float, M: Dictionary, kit: bool) -> void:
	base = b
	inward = inw
	radius = r
	top = y
	swing = sw
	period = per
	phase = ph
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	set_meta("no_climb", true)
	set_meta("no_grapple", true)
	var s := HarborMotion.CARGO
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	col.shape = sh
	col.position.y = -s.y * 0.5
	add_child(col)
	# 캡슐 조각은 x 2.8 x z 4.2 로 그렸다: 호를 따라 길게 (몸의 x) 돌려 놓는다
	var vis := Node3D.new()
	add_child(vis)
	if kit:
		HarborKit.put(vis, "crane_cargo", M, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	else:
		LowPoly.part(vis, LowPoly.box(s), M.white, Vector3(0, -s.y * 0.5, 0))
	# 도르래 고리에서 캡슐 네 귀로 가는 걸이 줄
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var a := Vector3(sx * (s.x * 0.5 - 0.15), 0.06, sz * (s.z * 0.5 - 0.15))
			hm._cable(vis, a, Vector3(0, 2.15, 0), M)
	LowPoly.merge_static(vis)   # 캡슐과 줄을 재질별로 한 덩어리로 (그리는 횟수 줄이기)
	transform = _xf(0.0)


func _xf(t: float) -> Transform3D:
	var c := {"swing": swing, "period": period, "phase": phase}
	var a := atan2(inward.x, inward.z) + HarborMotion.swing_angle(c, t)
	var d := Vector3(sin(a), 0, cos(a))
	return Transform3D(Basis(Vector3.UP, a), base + d * radius + Vector3.UP * top)


func at_time(t: float) -> void:
	transform = _xf(t)
