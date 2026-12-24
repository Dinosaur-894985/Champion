class_name MagicFx
extends Node3D
## 마법 지팡이 필살기 '낙뢰': 상대가 선 자리에 빛의 고리를 그리고, 잠시 뒤 번개가 내리꽂힌다.
## 플레이어와 AI 가 같이 쓴다. 고리는 처음 track 초 동안 상대를 따라가다가 멈춘다 → 그때 고리 밖으로 빠져나가면 피한다.
## 맞은 판정은 근접 공격과 같다 (receive_attack / take_hit). 막을 수 없게 하려면 info.guard = "unblockable".

var caster: Node3D
var target: Node3D
var info := {}
var delay := 0.7
var radius := 2.0
var track := 0.35

var _t := 0.0
var _done := false
var _mark: ShaderMaterial   # 떨어질 자리의 도는 고리

## 낙뢰 하나를 건다. spot: 처음 고리 자리 (발밑 높이)
static func bolt(world: Node, by: Node3D, spot: Vector3, aim_at: Node3D, hit_info: Dictionary,
		wait := 0.7, r := 2.0, follow := 0.35) -> MagicFx:
	var m := MagicFx.new()
	m.caster = by
	m.target = aim_at
	m.info = hit_info.duplicate()
	m.delay = wait
	m.radius = r
	m.track = follow
	world.add_child(m)
	m.global_position = spot
	return m


func _ready() -> void:
	UltFx.use(caster)
	_mark = UltFx.thunder_mark(self, radius)
	Audio.play("bolt_warn", self)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	# 처음 잠깐은 상대 발밑을 따라간다
	if _t < track and is_instance_valid(target) and target.get("dead") != true:
		var want := target.global_position
		global_position = global_position.lerp(Vector3(want.x, global_position.y, want.z), clampf(delta * 12.0, 0.0, 1.0))
		if absf(want.y - global_position.y) < 3.0 and (target as Node).call("is_on_floor"):
			global_position.y = want.y
	var k := clampf(_t / delay, 0.0, 1.0)
	# 다 되어 갈수록 빨리 돌고 안쪽이 차오르며 깜빡인다
	_mark.set_shader_parameter("phase", _t * lerpf(2.0, 9.0, k))
	_mark.set_shader_parameter("band_w", lerpf(0.05, 0.12, k))
	_mark.set_shader_parameter("flash", k * (0.35 + 0.65 * absf(sin(_t * lerpf(8.0, 30.0, k)))))
	if _t >= delay:
		_strike()


func _strike() -> void:
	_done = true
	Audio.play("bolt_strike", get_parent())
	UltFx.use(caster)
	UltFx.thunder(get_parent(), global_position, radius)
	_hit_bodies()
	queue_free()


func _hit_bodies() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = 8.0
	q.shape = sh
	q.collision_mask = 2
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 3.0)
	if caster is CollisionObject3D:
		q.exclude = [(caster as CollisionObject3D).get_rid()]
	var bodies := []
	for r in get_world_3d().direct_space_state.intersect_shape(q, 8):
		if r.collider != null and not bodies.has(r.collider):
			bodies.append(r.collider)
	# 노린 상대는 충돌 층과 상관없이 늘 따져 본다 (고리 안에 있으면 맞는다)
	if is_instance_valid(target) and not bodies.has(target):
		var d := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z)
		if d.length() <= radius + 0.3 and absf(target.global_position.y - global_position.y) < 5.0:
			bodies.append(target)
	for body in bodies:
		if body == null or body == caster:
			continue
		var flat: Vector3 = (body as Node3D).global_position - global_position
		flat.y = 0
		flat = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
		var result := ""
		if body.has_method("receive_attack") and is_instance_valid(caster):
			result = str(body.receive_attack(info, caster))
		elif body.has_method("take_hit"):
			result = str(body.take_hit(info, flat, caster if is_instance_valid(caster) else self))
		if result in ["hit", "guard_broken", "wrong_guard"]:
			UltFx.use(caster)
			UltFx.hit(get_parent(), "bolt", (body as Node3D).global_position + Vector3(0, 1.2, 0), flat, 1.4)
			Fx.hitstop(get_parent(), 0.09)
		if is_instance_valid(caster) and caster.has_method("on_bolt_result"):
			caster.on_bolt_result(result)
