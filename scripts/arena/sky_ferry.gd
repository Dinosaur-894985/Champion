class_name SkyFerry
extends AnimatableBody3D
## 떠다니는 돌판: 경기장 가운데를 축으로 반지름 r, 높이 y 에서 천천히 돈다 (period 초에 한 바퀴).
## 위에 선 몸은 물리 엔진이 발판 속도로 함께 옮긴다 (sync_to_physics). 갈고리는 걸리지 않는다 (움직이는 곳에 줄이 남으니).
## 시간은 경기 시작부터 잰다: 두 사람이 같은 때 시작하면 온라인에서도 같은 자리에 있다.

const SIZE := 2.6

var radius := 13.0
var height := 7.5
var period := 44.0
var phase := 0.0
var fighters: Array = []
var _t := 0.0


func setup(r: float, y: float, per: float, ph: float, mats: Dictionary) -> void:
	radius = r
	height = y
	period = per
	phase = ph
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	set_meta("no_climb", true)
	set_meta("no_grapple", true)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(SIZE, 0.5, SIZE)
	col.shape = sh
	col.position.y = -0.25
	add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = RuinKit.mesh("ferry", mats)
	add_child(mi)
	transform = _xf(0.0)


func _xf(t: float) -> Transform3D:
	var a := TAU * (t / period + phase)
	var bob := sin(a * 3.0) * 0.25
	return Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * radius, height + bob, sin(a) * radius))


func _physics_process(delta: float) -> void:
	_t += delta
	transform = _xf(_t)
