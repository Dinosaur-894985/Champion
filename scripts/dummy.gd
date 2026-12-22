class_name TrainingDummy
extends StaticBody3D
## 연습용 허수아비. 맞으면 흔들리고, 체력이 다 닳으면 쓰러졌다가 다시 일어난다.

signal hit_taken(damage: int)
signal knocked_down

const MAX_HP := 100
const RESPAWN_TIME := 3.0

## 체력 (연습장의 '단단한 허수아비'는 더 많다). add_child 전에 정한다
var max_hp := MAX_HP
var hp := MAX_HP
## 크기 (단단한 허수아비는 크다)
var size := 1.0
var down := false

var _pivot: Node3D
var _body_meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D
var _hp_root: Node3D
var _hp_fill: MeshInstance3D
var _wobble := Vector2.ZERO       # 흔들리는 각도 (x: 앞뒤, y: 좌우)
var _wobble_vel := Vector2.ZERO
var _flash := 0.0
## 표식·시간 감속이 허수아비에게도 걸린다 (2026-12-07). 스킬은 없고 걸린 상태만 담는다.
var skills: SkillKit
var _mark_fx: MeshInstance3D
var _slow_dial: MeshInstance3D
var _was_marked := false
var _slow_ghost := 0.0


func _ready() -> void:
	hp = max_hp
	scale = Vector3.ONE * size
	add_to_group("grabbable")
	collision_layer = 2
	collision_mask = 0
	var b := CharacterBuild.new()
	b.skills = []
	skills = SkillKit.new(self, b)
	_build()
	_mark_fx = SkillFx.make_mark(self, 2.45)
	_slow_dial = SkillFx.make_slow_dial(self, 0.75)


func _build() -> void:
	var wood := LowPoly.mat(Color(0.45, 0.30, 0.18), 0.9)
	var wood_dark := LowPoly.mat(Color(0.32, 0.21, 0.13), 0.9)
	var straw := LowPoly.mat(Color(0.80, 0.66, 0.38), 0.95)
	var burlap := LowPoly.mat(Color(0.66, 0.52, 0.34), 0.95)
	var rope := LowPoly.mat(Color(0.55, 0.42, 0.25), 0.9)
	var paint := LowPoly.mat(Color(0.72, 0.16, 0.12), 0.8)
	_flash_mat = LowPoly.mat(Color(1, 0.95, 0.88, 0.0))
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var s := get_instance_id()

	# 바닥 받침 (움직이지 않음)
	LowPoly.part(self, LowPoly.box(Vector3(1.1, 0.12, 0.18)), wood_dark, Vector3(0, 0.06, 0))
	LowPoly.part(self, LowPoly.box(Vector3(0.18, 0.12, 1.1)), wood_dark, Vector3(0, 0.06, 0))
	LowPoly.part(self, LowPoly.cyl(0.13, 0.16, 0.14, 8), wood_dark, Vector3(0, 0.17, 0))

	# 흔들리는 부분
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, 0.2, 0)
	add_child(_pivot)

	LowPoly.part(_pivot, LowPoly.cyl(0.06, 0.075, 1.9, 7), wood, Vector3(0, 0.95, 0), Vector3.ZERO, 0.006, s)
	_body_meshes.append(LowPoly.part(_pivot, LowPoly.cyl(0.24, 0.30, 0.95, 9, 3), burlap,
			Vector3(0, 1.05, 0), Vector3.ZERO, 0.025, s + 1))
	# 허리, 가슴 밧줄
	for y in [0.72, 1.36]:
		var band := TorusMesh.new()
		band.inner_radius = 0.27 if y < 1.0 else 0.235
		band.outer_radius = band.inner_radius + 0.045
		band.rings = 12
		band.ring_segments = 4
		LowPoly.part(_pivot, band, rope, Vector3(0, y, 0))
	# 가슴의 과녁 표시
	LowPoly.part(_pivot, LowPoly.cyl(0.11, 0.11, 0.02, 10), paint, Vector3(0, 1.15, 0.27), Vector3(90, 0, 0))
	LowPoly.part(_pivot, LowPoly.cyl(0.05, 0.05, 0.03, 8), straw, Vector3(0, 1.15, 0.28), Vector3(90, 0, 0))
	# 팔 (가로 막대 + 짚 뭉치)
	LowPoly.part(_pivot, LowPoly.cyl(0.045, 0.045, 1.25, 6), wood, Vector3(0, 1.42, 0), Vector3(0, 0, 90))
	for side in [-1.0, 1.0]:
		_body_meshes.append(LowPoly.part(_pivot, LowPoly.cyl(0.07, 0.09, 0.3, 7), straw,
				Vector3(side * 0.58, 1.42, 0), Vector3(0, 0, 90), 0.015, s + 2 + int(side)))
	# 머리
	_body_meshes.append(LowPoly.part(_pivot, LowPoly.sphere(0.19, 9, 6), burlap,
			Vector3(0, 1.78, 0), Vector3.ZERO, 0.01, s + 5))
	LowPoly.part(_pivot, LowPoly.cyl(0.03, 0.1, 0.14, 6), straw, Vector3(0, 1.98, 0), Vector3.ZERO, 0.01, s + 6)
	# 따로 움직이지 않는 조각은 재질별로 합친다 (연습장엔 허수아비가 스무 개 넘게 서 있다).
	# 맞으면 하얗게 번쩍이는 몸통·팔·머리(_body_meshes)는 따로 둔다
	LowPoly.merge_children(self, false, [], true)
	var rest := LowPoly.merge_children(_pivot, false, _body_meshes, true)
	# 번쩍이는 몸통 조각들도 함께 번쩍이니 한 덩어리로
	var body := LowPoly.merge_children(_pivot, false, [rest], true)
	if body.mesh.get_surface_count() > 0:
		_body_meshes.clear()
		_body_meshes.append(body)

	# 부딪힘 판정 (몸통 + 머리)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.34
	shape.height = 1.9
	col.shape = shape
	col.position = Vector3(0, 1.15, 0)
	add_child(col)

	# 체력 막대
	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0, 2.45, 0)
	add_child(_hp_root)
	var bg := MeshInstance3D.new()
	bg.mesh = LowPoly.box(Vector3(0.74, 0.08, 0.01))
	var bg_mat := LowPoly.mat(Color(0.08, 0.08, 0.08))
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bg_mat
	_hp_root.add_child(bg)
	_hp_fill = MeshInstance3D.new()
	_hp_fill.mesh = LowPoly.box(Vector3(0.7, 0.05, 0.01))
	var fill_mat := LowPoly.mat(Color(0.85, 0.2, 0.15))
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill.material_override = fill_mat
	_hp_fill.position.z = 0.008
	_hp_root.add_child(_hp_fill)


## 칼에 맞았을 때 불린다. dir 은 맞은 방향 (공격자 → 허수아비).
func take_hit(info: Dictionary, dir: Vector3, _attacker: Node3D = null) -> String:
	if down:
		return "none"
	var damage: int = info.damage
	if skills.is_marked():
		# 표식: 이번 한 방이 세지고 표식이 터진다 (결투사와 같은 배율)
		damage = int(round(float(damage) * skills.consume_mark()))
		SkillFx.burst(get_parent(), global_position + Vector3.UP * 1.3 * size, SkillFx.C_MARK, 1.2)
		Audio.play("mark_burst", global_position + Vector3.UP * 1.2)
	var heavy: bool = info.react == "stagger"
	hp = max(hp - damage, 0)
	var local_dir := global_transform.basis.inverse() * dir
	var push := (0.9 if heavy else 0.5)
	_wobble_vel += Vector2(local_dir.z, -local_dir.x) * push * 9.0
	_flash = 1.0
	Audio.play("dummy_hit", global_position + Vector3.UP * 1.2, 2.0 if heavy else 0.0, 0.85 if heavy else 1.0)
	DamageNumber.spawn(self, global_position + Vector3.UP * 2.0 * size, damage, heavy)
	hit_taken.emit(damage)
	Fx.impact(get_parent(), global_position + Vector3(0, 1.2, 0) - dir * 0.3, -dir + Vector3.UP * 0.5,
			Color(0.85, 0.72, 0.42), 20 if heavy else 12)
	if hp <= 0:
		_fall(local_dir)
	return "hit"


## 잡혔을 때: 허수아비는 던져지지 않고 크게 흔들린다
func take_grab(info: Dictionary, attacker: Node3D) -> String:
	var dir := global_position - attacker.global_position
	dir.y = 0
	take_hit({"damage": info.damage, "react": "stagger"}, dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD)
	return "thrown"


## 자리 바꾸기: 허수아비도 옮겨졌다가, 조금 뒤 제자리로 돌아간다
var _home := Vector3.INF
var _home_t := 0.0


func can_be_swapped() -> bool:
	return not down


func swap_to(pos: Vector3, _other: Node3D) -> void:
	if _home == Vector3.INF:
		_home = global_position
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 30.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	global_position = pos if hit.is_empty() else hit.position
	_home_t = 4.0


func _go_home(delta: float) -> void:
	_home_t -= delta
	if _home_t <= 0.0:
		Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 16, SkillSwap.COLOR)
		global_position = _home
		Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 16, SkillSwap.COLOR2)
		_home = Vector3.INF


func _fall(local_dir: Vector3) -> void:
	down = true
	knocked_down.emit()
	Audio.play("dummy_fall", global_position + Vector3.UP * 0.5)
	var dir2 := Vector2(local_dir.z, -local_dir.x)
	if dir2.length() < 0.1:
		dir2 = Vector2(1, 0)
	dir2 = dir2.normalized()
	_wobble_vel = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "_wobble", dir2 * deg_to_rad(82.0), 0.55) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(RESPAWN_TIME)
	tw.tween_property(self, "_wobble", Vector2.ZERO, 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		hp = max_hp
		down = false)


func _process(delta: float) -> void:
	skills.tick(delta)
	_skill_visuals(delta)
	if _home != Vector3.INF:
		_go_home(delta)
	# 시간 감속에 걸리면 흔들림도 느려진다
	delta *= skills.time_mult()
	# 스프링처럼 흔들리다가 제자리로 돌아온다.
	if not down:
		var k := 60.0
		var damping := 5.5
		_wobble_vel += (-_wobble * k - _wobble_vel * damping) * delta
		_wobble += _wobble_vel * delta
		_wobble = _wobble.clamp(Vector2(-0.6, -0.6), Vector2(0.6, 0.6))
	_pivot.rotation = Vector3(_wobble.x, 0, _wobble.y)

	# 맞았을 때 하얗게 번쩍
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 7.0, 0.0)
		_flash_mat.albedo_color.a = _flash * 0.85
		for m in _body_meshes:
			m.material_overlay = _flash_mat if _flash > 0.0 else null

	# 체력 막대는 항상 카메라를 바라본다
	var hp_ratio := float(hp) / max_hp
	_hp_fill.scale.x = maxf(hp_ratio, 0.001)
	_hp_fill.position.x = -0.35 * (1.0 - hp_ratio)
	_hp_root.visible = not down and hp < max_hp
	var cam := get_viewport().get_camera_3d()
	if cam and _hp_root.visible:
		var target := cam.global_position
		target.y = _hp_root.global_position.y
		if target.distance_to(_hp_root.global_position) > 0.01:
			_hp_root.look_at(target, Vector3.UP, true)


## 표식(머리 위 붉은 조준 문양)과 시간 감속(발밑 시계, 푸른 빛, 느린 메아리)
func _skill_visuals(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var marked := skills.is_marked() and not down
	SkillFx.animate_mark(_mark_fx, marked, t, 2.45)
	if marked and not _was_marked:
		_mark_fx.scale = Vector3.ONE * 2.2
		_mark_fx.create_tween().tween_property(_mark_fx, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		SkillFx.ring(get_parent(), global_position + Vector3.UP * 2.45 * size, SkillFx.C_MARK, 0.9, 0.4)
	_was_marked = marked
	var slow := skills.slowed() and skills.slow_kind == "time"
	SkillFx.set_slow_dial(_slow_dial, slow, t)
	if slow:
		_slow_ghost -= delta
		if _slow_ghost <= 0.0:
			_slow_ghost = 0.16
			SkillFx.body_ghost(get_parent(), _pivot, SkillFx.C_SLOW, 0.55, 0.5, 1.0, -1.0)
	if not (_flash > 0.0):
		var tint := slow
		for m in _body_meshes:
			m.material_overlay = _slow_mat() if tint else null


var _slow_overlay: StandardMaterial3D

func _slow_mat() -> StandardMaterial3D:
	if _slow_overlay == null:
		_slow_overlay = StandardMaterial3D.new()
		_slow_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_slow_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_slow_overlay.albedo_color = Color(SkillFx.C_SLOW, 0.35)
	return _slow_overlay


## 시작 전에 맞았을 때 효과(번쩍임, 피해 숫자)를 한 번 그려 둔다.
func warmup(pos: Vector3) -> void:
	_flash = 0.05
	DamageNumber.warmup(get_parent(), pos)
