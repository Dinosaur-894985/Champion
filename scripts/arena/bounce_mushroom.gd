class_name BounceMushroom
extends StaticBody3D
## 튀어 오르는 큰 버섯 (ForestMotion 이 만든다). 갓 위에 내려앉거나 올라서면 몸이 위로 높이 튕겨 오른다.
## 바람 발판과 달리 정해진 곳으로 날려 보내지 않고 위로만 띄운다: 떠 있는 동안 방향키로 그네·비석 위·지붕으로 건너간다.
## 갓이 눌렸다 펴지는 모습으로 튕긴 것을 보여 준다. AI 는 길찾기에서 이 자리를 피한다 (Arena._obstacles).

const CAP_R := 1.3
const CAP_TOP := 1.2
const COOLDOWN := 0.35

var height := 6.5             # 갓 위로 튕겨 오르는 높이 (m)
var fighters: Array = []
var _cap: Node3D
var _squash := 0.0
var _last := {}               # 몸 → 마지막으로 튕긴 시각
var _clock := 0.0


func setup(at: Vector3, h: float, M: Dictionary, kit: bool) -> void:
	position = at
	height = h
	collision_layer = 1
	collision_mask = 0
	set_meta("no_climb", true)
	# 대 + 갓 (갓 윗면이 밟는 높이)
	var stem := CollisionShape3D.new()
	var ss := CylinderShape3D.new()
	ss.radius = 0.45
	ss.height = CAP_TOP - 0.3
	stem.shape = ss
	stem.position.y = (CAP_TOP - 0.3) * 0.5
	add_child(stem)
	var cap := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = CAP_R
	cs.height = 0.3
	cap.shape = cs
	cap.position.y = CAP_TOP - 0.15
	add_child(cap)
	_cap = Node3D.new()
	add_child(_cap)
	if kit:
		ForestKit.put(_cap, "mushroom", M, Transform3D.IDENTITY)
	else:
		LowPoly.part(_cap, LowPoly.cyl(0.4, 0.45, CAP_TOP, 10), M.paper, Vector3(0, CAP_TOP * 0.5, 0))
		LowPoly.part(_cap, LowPoly.cyl(0.3, CAP_R, 0.4, 14), M.coral, Vector3(0, CAP_TOP - 0.1, 0))
	LowPoly.merge_static(_cap)


## 갓 위로 튕겨 오르는 속도 (중력 g 에서 height 만큼 오른다)
func bounce_speed(g: float) -> float:
	return sqrt(2.0 * g * height)


func _physics_process(delta: float) -> void:
	_squash = maxf(0.0, _squash - delta * 3.0)
	var k := sin(_squash * PI) * _squash
	_cap.scale = Vector3(1.0 + 0.18 * k, 1.0 - 0.3 * k, 1.0 + 0.18 * k)
	if not is_visible_in_tree():
		return
	_clock += delta
	var now := _clock
	var top := global_position.y + CAP_TOP
	for f in fighters:
		if not is_instance_valid(f):
			continue
		var body := f as CharacterBody3D
		if bool(body.get("dead")):
			continue
		var p := body.global_position
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() > CAP_R + 0.15:
			continue
		var h := p.y - top
		if h < -0.25 or h > 0.45 or body.velocity.y > 1.0:
			continue
		if now - float(_last.get(body.get_instance_id(), -9.0)) < COOLDOWN:
			continue
		_last[body.get_instance_id()] = now
		var g: float = float(body.get("_gravity")) if body.get("_gravity") != null else 20.0
		body.velocity.y = bounce_speed(g)
		var vk = body.get("vkit")
		if vk != null and vk.has_method("reset_fall"):
			vk.reset_fall()
		_squash = 1.0
