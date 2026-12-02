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
var color := Color(0.55, 0.8, 1.0)

var _t := 0.0
var _done := false
var _ring: MeshInstance3D
var _fill: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D


## 낙뢰 하나를 건다. spot: 처음 고리 자리 (발밑 높이)
static func bolt(world: Node, by: Node3D, spot: Vector3, aim_at: Node3D, hit_info: Dictionary,
		wait := 0.7, r := 2.0, follow := 0.35, c := Color(0.55, 0.8, 1.0)) -> MagicFx:
	var m := MagicFx.new()
	m.caster = by
	m.target = aim_at
	m.info = hit_info.duplicate()
	m.delay = wait
	m.radius = r
	m.track = follow
	m.color = c
	world.add_child(m)
	m.global_position = spot
	return m


func _ready() -> void:
	_ring_mat = _glow_mat(color, 2.2)
	_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = radius - 0.07
	tor.outer_radius = radius
	tor.rings = 40
	tor.ring_segments = 4
	_ring.mesh = tor
	_ring.material_override = _ring_mat
	_ring.position.y = 0.06
	_ring.scale = Vector3(1, 0.3, 1)
	add_child(_ring)
	_fill_mat = _glow_mat(color, 0.8)
	_fill_mat.albedo_color.a = 0.28
	_fill = MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = radius
	disk.bottom_radius = radius
	disk.height = 0.01
	disk.radial_segments = 32
	_fill.mesh = disk
	_fill.material_override = _fill_mat
	_fill.position.y = 0.05
	_fill.scale = Vector3(0.05, 1, 0.05)
	add_child(_fill)
	Audio.play("bolt_warn", self)


static func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, 0.9)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	# 처음 잠깐은 상대 발밑을 따라간다
	if _t < track and is_instance_valid(target) and not bool(target.get("dead")):
		var want := target.global_position
		global_position = global_position.lerp(Vector3(want.x, global_position.y, want.z), clampf(delta * 12.0, 0.0, 1.0))
		if absf(want.y - global_position.y) < 3.0 and (target as Node).call("is_on_floor"):
			global_position.y = want.y
	var k := clampf(_t / delay, 0.0, 1.0)
	_fill.scale = Vector3(k, 1, k)
	# 다 되어 갈수록 빠르게 깜빡인다
	_ring_mat.emission_energy_multiplier = 1.6 + 1.4 * absf(sin(_t * lerpf(8.0, 30.0, k)))
	rotation.y += delta * 2.0
	if _t >= delay:
		_strike()


func _strike() -> void:
	_done = true
	_ring.visible = false
	_fill.visible = false
	Audio.play("bolt_strike", self)
	# 번개 기둥: 하늘에서 내리꽂는 밝은 기둥이 잠깐 남는다
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.42
	cm.height = 24.0
	cm.radial_segments = 10
	col.mesh = cm
	col.material_override = _glow_mat(color.lightened(0.5), 6.0)
	col.position.y = 12.0
	add_child(col)
	var core := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.06
	cc.bottom_radius = 0.14
	cc.height = 24.0
	core.mesh = cc
	core.material_override = _glow_mat(Color(1, 1, 1), 9.0)
	core.position.y = 12.0
	add_child(core)
	var light := OmniLight3D.new()
	light.light_color = color.lightened(0.3)
	light.light_energy = 6.0
	light.omni_range = 9.0
	light.position.y = 1.5
	add_child(light)
	for i in 10:
		var a := TAU * float(i) / 10.0
		Fx.sparks(get_parent(), global_position + Vector3(cos(a), 0.15, sin(a)) * radius * 0.6,
				Vector3(cos(a), 0.9, sin(a)), 6, color.lightened(0.4))
	_hit_bodies()
	var tw := create_tween()
	tw.tween_property(col, "scale", Vector3(0.1, 1, 0.1), 0.28).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(core, "scale", Vector3(0.1, 1, 0.1), 0.28).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_callback(queue_free)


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
			Fx.impact(get_parent(), (body as Node3D).global_position + Vector3(0, 1.2, 0), Vector3.UP, Color(0.75, 0.1, 0.08), 16)
			Fx.hitstop(get_parent(), 0.09)
		if is_instance_valid(caster) and caster.has_method("on_bolt_result"):
			caster.on_bolt_result(result)
