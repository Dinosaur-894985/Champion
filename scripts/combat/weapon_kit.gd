class_name WeaponKit
extends RefCounted
## 방패와 한손검 · 대낫 · 쌍부채가 쓰는 고유 동작과 필살기 효과. 플레이어와 AI 가 같이 쓴다.
##   막으며 밀기(bash), 낚아채기(물러나는 상대에게 더 아프다), 돌풍(날아오는 것을 되돌린다), 필살기 셋의 노드.
## 효과 모양에만 쓰는 난수는 UltKit.rng (전역 난수를 쓰면 AI 판단과 점검 결과가 달라진다).

const HOOK_SPEED := 1.4        # 이보다 빠르게 물러나고 있으면 '뒤로 빠지는 상대'


# ---------------- 방패 돌진 ----------------

## 방패 돌진 중 앞에서 온 보통 공격과 날아오는 것을 막나 (막기를 깨는 공격·잡기는 못 막는다).
## to_attacker: 나 → 때린 쪽
static func bash_blocks(data: Dictionary, info: Dictionary, facing: Vector3, to_attacker: Vector3) -> bool:
	if not data.get("bash", false) or str(info.get("guard", "")) != "normal":
		return false
	facing.y = 0
	to_attacker.y = 0
	return facing.normalized().dot(to_attacker.normalized()) > 0.25


# ---------------- 낚아채기 ----------------

## 물러나는 상대를 걸었으면 피해를 키우고 휘청이게 한다. 키웠으면 true
static func hook_bonus(data: Dictionary, body: Node3D, dir: Vector3, info: Dictionary) -> bool:
	if not data.has("hook_away"):
		return false
	var v = body.get("velocity")
	if not v is Vector3 or (v as Vector3).dot(dir) < HOOK_SPEED:
		return false
	info.damage = int(round(float(info.damage) * float(data.hook_away)))
	info.react = "stagger"
	return true


## 빛으로 된 낫날이 앞으로 뻗었다가 끌려 돌아온다
static func hook_fx(world: Node, from: Vector3, dir: Vector3, reach: float, time: float) -> void:
	var n := Node3D.new()
	world.add_child(n)
	n.global_transform = Transform3D(_look(dir), from)
	var m := UltKit.glow_mat(UltKit.C_REAP, 2.6, 0.85)
	var blade := UltKit._mi(UltKit.crescent_mesh(0.95, 130.0, 0.3), m)
	blade.position.z = -0.8
	blade.rotation.y = deg_to_rad(65.0)
	n.add_child(blade)
	var tw := blade.create_tween()
	tw.tween_property(blade, "position:z", -reach + 0.9, time * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(blade, "rotation:y", deg_to_rad(-20.0), time * 0.5)
	tw.tween_property(blade, "position:z", -1.0, time * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, time * 0.8).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


# ---------------- 돌풍 ----------------

## 앞쪽 부채꼴 안에서 날아오는 것을 던진 쪽으로 되돌린다. 되돌린 수를 돌려준다
static func deflect(owner: Node3D, from: Vector3, dir: Vector3, reach: float, min_dot := 0.55) -> int:
	var n := 0
	for p in owner.get_tree().get_nodes_in_group("projectiles"):
		var to: Vector3 = (p as Node3D).global_position - from
		if to.length() > reach or (to.length() > 0.8 and dir.dot(to.normalized()) < min_dot):
			continue
		if (p as Projectile).blow_back(owner):
			n += 1
	return n


## 바람결 초승달 넷이 앞으로 퍼져 나간다
static func gust_fx(world: Node, from: Vector3, dir: Vector3, reach: float, up := false) -> void:
	var n := Node3D.new()
	world.add_child(n)
	n.global_transform = Transform3D(_look(dir), from)
	for i in 4:
		var m := UltKit.glow_mat(UltKit.C_TEMPEST.lerp(Color.WHITE, 0.25 * i), 1.6, 0.55)
		var c := UltKit._mi(UltKit.crescent_mesh(0.7, 120.0, 0.16), m)
		c.rotation.z = deg_to_rad(-60.0 + 45.0 * i)
		c.position.z = -0.4
		n.add_child(c)
		var t := 0.34 + 0.05 * i
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "position", Vector3(0, reach * 0.35 if up else 0.0, -reach * (0.55 if up else 0.9)), t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector3.ONE * (2.4 + 0.3 * i), t).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation:z", c.rotation.z + 1.6, t)
		tw.tween_property(m, "albedo_color:a", 0.0, t).set_ease(Tween.EASE_IN)
	n.get_tree().create_timer(0.6, false).timeout.connect(n.queue_free)


static func _look(dir: Vector3) -> Basis:
	dir = dir.normalized()
	return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD)


# ---------------- 성벽 돌격 (방패와 한손검) ----------------

## 몸 앞에 뜨는 커다란 육각 빛 방패 (앞 = -Z)
static func make_bulwark(parent: Node3D, size := 1.25, fade := 1.0) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	for k: float in [1.0, 0.55]:
		var cm := CylinderMesh.new()
		cm.top_radius = size * k
		cm.bottom_radius = size * k
		cm.height = 0.02
		cm.radial_segments = 6
		cm.rings = 1
		var m := ShaderMaterial.new()
		m.shader = SkillFx.GHOST_SHADER
		m.set_shader_parameter("tint", UltKit.C_BULWARK)
		m.set_shader_parameter("fade", 0.75 * fade)
		m.set_shader_parameter("lines", 0.4)
		m.set_shader_parameter("flow", 1.2)
		var plate := UltKit._mi(cm, m)
		plate.rotation_degrees = Vector3(90, 0, 0)
		plate.position.z = -0.04 if k < 1.0 else 0.0
		n.add_child(plate)
		var tm := TorusMesh.new()
		tm.inner_radius = size * k * 0.94
		tm.outer_radius = size * k
		tm.rings = 6
		tm.ring_segments = 4
		plate.add_child(UltKit._mi(tm, UltKit.glow_mat(UltKit.C_BULWARK, 2.4, 0.9 * fade)))
	n.scale = Vector3.ONE * 0.2
	n.create_tween().tween_property(n, "scale", Vector3(1.0, 1.15, 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return n


static func bulwark_end_fx(world: Node, at: Vector3, fwd: Vector3, wall: bool) -> void:
	SkillFx.ring(world, at + Vector3.UP * 1.1, UltKit.C_BULWARK, 3.4 if wall else 2.4, 0.4, fwd)
	SkillFx.wave(world, at, UltKit.C_BULWARK, 4.5 if wall else 3.2, 0.4)
	Fx.sparks(world, at + Vector3.UP * 1.1, fwd, 30 if wall else 16, UltKit.C_BULWARK)


# ---------------- 영혼 수확 (대낫) ----------------

## 앞쪽을 휩쓰는 아주 큰 빛의 낫 (발목~허리 높이)
static func reap_fx(world: Node, at: Vector3, fwd: Vector3, radius: float) -> void:
	for i in 3:
		var pivot := Node3D.new()
		world.add_child(pivot)
		pivot.global_transform = Transform3D(_look(fwd), at + Vector3.UP * (0.45 + 0.35 * i))
		var m := UltKit.glow_mat(UltKit.C_REAP if i != 1 else Color(0.95, 0.88, 1.0), 2.8, 0.85)
		var c := UltKit._mi(UltKit.crescent_mesh(radius * (1.0 - 0.12 * i), 75.0, radius * (0.16 - 0.03 * i)), m)
		pivot.add_child(c)
		pivot.rotate_object_local(Vector3.UP, deg_to_rad(75.0))
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation:y", pivot.rotation.y - deg_to_rad(150.0), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.03 * i)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.18)
		tw.tween_callback(pivot.queue_free)


## 거두어 베기: 세로로 떨어지는 초승달과 솟는 빛
static func reap_cut_fx(world: Node, at: Vector3, fwd: Vector3) -> void:
	UltKit.cross_slash(world, at + Vector3.UP * 1.1, fwd, UltKit.C_REAP)
	SkillFx.pillar(world, at, UltKit.C_REAP, 5.0, 1.1, 0.5)
	SkillFx.ring(world, at + Vector3.UP * 0.1, UltKit.C_REAP, 3.4, 0.4)


## 체력이 많이 깎인 상대일수록 세다
static func reap_damage(data: Dictionary, body: Node3D) -> float:
	var h = body.get("hp")
	var mx = body.get("max_hp")
	var lost := 0.0
	if h != null and mx != null and float(mx) > 0.0:
		lost = clampf(1.0 - float(h) / float(mx), 0.0, 1.0)
	return lerpf(float(data.damage), float(data.damage_max), lost)


# ---------------- 폭풍의 눈 (쌍부채) ----------------

## 앞으로 나아가는 회오리. 닿은 상대를 띄우며 쓸고 가고, 날아오는 것을 되돌리고, 끝에 터진다.
class Tempest extends Node3D:
	const TURN := 0.9              # 상대 쪽으로 트는 빠르기 (초당 라디안)
	var owner_body: Node3D
	var tick_info := {}
	var final_info := {}
	var dir := Vector3.FORWARD
	var speed := 7.0
	var life := 2.4
	var radius := 2.3
	var tick_gap := 0.4
	var live := true
	var age := 0.0
	var _holding := false          # 상대를 품고 있으면 느려진다 (스쳐 지나가지 않고 휘감게)
	var _next := 0.05
	var _done := false
	var _funnel: MeshInstance3D
	var _mat: ShaderMaterial
	var _bands: Array[MeshInstance3D] = []

	func _ready() -> void:
		top_level = true
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius * 0.28
		cm.height = 4.2
		cm.radial_segments = 28
		cm.rings = 4
		cm.cap_top = false
		cm.cap_bottom = false
		_mat = ShaderMaterial.new()
		_mat.shader = SkillFx.GHOST_SHADER
		_mat.set_shader_parameter("tint", UltKit.C_TEMPEST)
		_mat.set_shader_parameter("fade", 0.5)
		_mat.set_shader_parameter("lines", 0.7)
		_mat.set_shader_parameter("flow", 4.0)
		_funnel = UltKit._mi(cm, _mat)
		_funnel.position.y = 2.1
		add_child(_funnel)
		for i in 7:
			var k := float(i) / 6.0
			var b := UltKit._mi(UltKit.crescent_mesh(lerpf(0.7, radius * 1.02, k), 200.0, lerpf(0.12, 0.34, k)),
					UltKit.glow_mat(UltKit.C_TEMPEST.lerp(Color.WHITE, 0.6 if i % 2 == 0 else 0.1), 1.8, 0.75))
			b.position.y = 0.25 + k * 3.8
			b.rotation = Vector3(deg_to_rad(8.0 * (1.0 if i % 2 == 0 else -1.0)), float(i) * 2.1, 0)
			add_child(b)
			_bands.append(b)

	func _physics_process(delta: float) -> void:
		if _done:
			return
		if not is_instance_valid(owner_body):
			queue_free()
			return
		age += delta
		var grow := clampf(age * 5.0, 0.2, 1.0)
		scale = Vector3.ONE * grow
		for i in _bands.size():
			_bands[i].rotate_y(delta * (15.0 - float(i)))
		_mat.set_shader_parameter("fade", 0.5 * clampf(age * 4.0, 0.0, 1.0))
		_steer(delta)
		_holding = false
		for f in UltKit.foes(owner_body, 60.0):
			_holding = _holding or _inside(f, radius * 0.8)
		var pace := speed * (0.4 if _holding else 1.0)
		var ahead := global_position + Vector3.UP * 1.0
		if not UltKit.wall_hit(owner_body, ahead, ahead + dir * (pace * delta + 0.5)).is_empty():
			life = minf(life, age)   # 벽에 닿으면 그 자리에서 터진다
		else:
			global_position += dir * pace * delta
			_hug_ground(delta)
		if live:
			for p in get_tree().get_nodes_in_group("projectiles"):
				var d: Vector3 = (p as Node3D).global_position - global_position
				if Vector2(d.x, d.z).length() < radius and d.y > -0.5 and d.y < 4.5:
					(p as Projectile).blow_back(owner_body)
		if age >= _next and age < life - 0.1:
			_next += tick_gap
			if live:
				for f in UltKit.foes(owner_body, 60.0):
					if _inside(f, radius):
						UltKit.strike(owner_body, f, tick_info)
		if age >= life:
			_done = true
			_burst()

	func _inside(f: Node3D, r: float) -> bool:
		var d := f.global_position - global_position
		return Vector2(d.x, d.z).length() < r and d.y > -1.6 and d.y < 3.8

	func _steer(delta: float) -> void:
		var list := UltKit.foes(owner_body, 60.0)
		if list.is_empty():
			return
		var to: Vector3 = (list[0] as Node3D).global_position - global_position
		to.y = 0
		if to.length() < 0.6 or dir.dot(to.normalized()) < 0.2:
			return   # 이미 지나쳤으면 돌아서지 않는다 (옆으로 크게 피할 수 있게)
		dir = dir.rotated(Vector3.UP, clampf(dir.signed_angle_to(to.normalized(), Vector3.UP), -TURN * delta, TURN * delta))

	func _hug_ground(delta: float) -> void:
		var a := global_position + Vector3.UP * 1.2
		var hit := UltKit.wall_hit(owner_body, a, a + Vector3.DOWN * 7.0)
		if not hit.is_empty():
			global_position.y = move_toward(global_position.y, hit.position.y, 9.0 * delta)

	func _burst() -> void:
		var at := global_position
		SkillFx.burst(get_parent(), at + Vector3.UP * 1.3, UltKit.C_TEMPEST, 1.8)
		SkillFx.wave(get_parent(), at, UltKit.C_TEMPEST, radius * 2.0, 0.45)
		WeaponKit.gust_fx(get_parent(), at + Vector3.UP * 0.4, Vector3.UP, 4.0)
		Audio.play("sp_whirl", at, 0.0, 1.15)
		if live:
			for f in UltKit.foes(owner_body, 60.0):
				if _inside(f, radius * 1.25):
					UltKit.strike(owner_body, f, final_info)
		queue_free()


static func tempest(by: Node3D, dir: Vector3, tick: Dictionary, final: Dictionary, data: Dictionary, live := true) -> Tempest:
	var t := Tempest.new()
	t.owner_body = by
	dir.y = 0
	t.dir = dir.normalized()
	t.tick_info = tick.duplicate()
	t.final_info = final.duplicate()
	t.speed = float(data.speed)
	t.life = float(data.life)
	t.radius = float(data.radius)
	t.tick_gap = float(data.tick)
	t.live = live
	by.get_parent().add_child(t)
	t.global_position = by.global_position + t.dir * 1.6
	return t
