class_name BossSpark
extends Node3D
## 이무기가 뱉는 번개 구슬: 느리게 따라오다가 가까워지면 곧게 날아간다. 기둥 뒤에 숨으면 기둥이 막아 준다.
## 막기 직전에 튕겨내거나 반사 방벽으로 받으면 이무기에게 되돌아가 크게 휘청이게 한다.

const SPEED := 10.5
const TURN := 1.5                # 따라오는 정도 (라디안/초)
const HIT_R := 0.95
const COLOR := Color(0.45, 0.80, 1.0)

var arena: Arena
var boss: Boss
var foe: Node3D
var _vel := Vector3.ZERO
var _back := false
var _life := 5.5
var _t := 0.0
var _core: MeshInstance3D
var _ring: MeshInstance3D


static func launch(a: Arena, by: Boss, from: Vector3, dir: Vector3) -> BossSpark:
	by.tell("spark", [from, dir])
	var s := BossSpark.new()
	s.arena = a
	s.boss = by
	s.foe = by.target
	s._vel = dir.normalized() * SPEED
	a.add_child(s)
	s.global_position = from
	return s


func _ready() -> void:
	_core = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.34
	m.height = 0.68
	m.radial_segments = 14
	m.rings = 8
	_core.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.90, 0.98, 1.0)
	mat.emission_enabled = true
	mat.emission = COLOR
	mat.emission_energy_multiplier = 2.0
	_core.material_override = mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_ring = MeshInstance3D.new()
	_ring.mesh = m
	_ring.scale = Vector3.ONE * 1.9
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.albedo_color = Color(COLOR, 0.32)
	_ring.material_override = halo
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _physics_process(delta: float) -> void:
	_t += delta
	_life -= delta
	_ring.scale = Vector3.ONE * (1.9 + 0.35 * sin(_t * 22.0))
	if _life <= 0.0 or not is_instance_valid(boss) or boss.dead:
		_burst()
		return
	var was := global_position
	if _back:
		var aim := boss.rig.at("head", Vector3(0, 0.9, 0.7))
		global_position = global_position.move_toward(aim, 30.0 * delta)
		if global_position.distance_to(aim) < 1.0:
			boss.rock_back("번개를")
			_burst()
		return
	if is_instance_valid(foe) and not foe.dead:
		var to: Vector3 = foe.global_position + Vector3.UP * 1.0 - was
		if to.length() > 3.0:   # 코앞에서는 더 꺾지 않는다: 마지막에 비키면 지나간다
			_vel = _vel.normalized().slerp(to.normalized(), clampf(TURN * delta / maxf(_vel.normalized().angle_to(to.normalized()), 0.01), 0.0, 1.0)) * SPEED
	global_position += _vel * delta
	for f in BossDebris.targets(arena):
		var c: Vector3 = f.global_position + Vector3.UP * 0.95
		if Geometry3D.get_closest_point_to_segment(c, was, global_position).distance_to(c) < HIT_R:
			var r := BossDebris.hurt(f, boss, 15, was, {"react": "flinch", "guard": "normal", "projectile": true, "push": 4.0, "lift": 2.0})
			if r in ["parried", "reflected"]:
				_back = true
				_life = 3.0
				Audio.play("parry", global_position, 2.0, 0.9)
				return
			if r != "dodged":
				_burst()
				return
	var q := PhysicsRayQueryParameters3D.create(was, global_position + _vel.normalized() * 0.3, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty() and not (h.collider is BossRig.Part or h.collider is CharacterBody3D):
		_burst()


func _burst() -> void:
	set_physics_process(false)
	Fx.sparks(arena, global_position, -_vel.normalized(), 18, COLOR)
	SkillFx.flash_light(arena, global_position, COLOR, 2.5, 5.0, 0.25)
	Audio.play("orb_hit", global_position, 0.0, 0.9)
	queue_free()
