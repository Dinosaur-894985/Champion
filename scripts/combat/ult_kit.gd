class_name UltKit
extends RefCounted
## 무기별 필살기 (2026-12 개편) 에서 플레이어와 AI 가 같이 쓰는 것.
##   상대 찾기, 때리기(receive_attack / take_hit), 선·띠 판정, 눈에 보이는 효과 노드.
## 효과 모양에만 쓰는 난수는 rng (게임 판단 난수와 섞지 않는다: AI 판단과 점검 결과가 효과 때문에 바뀌지 않게).
##
## 효과 노드 (owner 를 따라다니거나 날아가며 스스로 맞힌다):
##   Crescent  초승달 검기 (한손검: 아무도 안 쳤을 때)
##   Orbit     몸 둘레를 도는 수리검 여섯 장 (수리검)
##   Vortex    머리 위로 크게 도는 사슬 (사슬낫)
##   Javelin   날아가는 창 (창)
##   Laser     조준선 (AI 활 저격 준비)
## live = false 면 보이기만 하고 맞히지 않는다 (온라인 상대 화면의 몸: 맞았는지는 상대 컴퓨터가 정한다).

static var rng := RandomNumberGenerator.new()

const C_VOW := Color(0.75, 0.9, 1.0)
const C_GIANT := Color(1.0, 0.78, 0.35)
const C_SHADOW := Color(0.62, 0.42, 1.0)
const C_SPEAR := Color(1.0, 0.9, 0.55)
const C_STAFF := Color(0.55, 1.0, 0.85)
const C_BLADE := Color(0.7, 0.95, 1.0)
const C_FIST := Color(1.0, 0.5, 0.25)
const C_CHAIN := Color(1.0, 0.62, 0.3)
const C_SNIPE := Color(0.45, 0.6, 1.0)
const C_LEAP := Color(1.0, 0.82, 0.45)
const C_GUN := Color(1.0, 0.85, 0.4)


const C_BOLT := Color(0.72, 0.6, 1.0)
const C_BULWARK := Color(1.0, 0.84, 0.5)
const C_REAP := Color(0.68, 0.32, 1.0)
const C_TEMPEST := Color(0.45, 1.0, 0.82)
const ULT_COLORS := {"vow": C_VOW, "colossus": C_GIANT, "dance": C_SHADOW, "javelin": C_SPEAR, "spinwall": C_STAFF,
		"orbit": C_BLADE, "meteor": C_FIST, "vortex": C_CHAIN, "snipe": C_SNIPE, "leap": C_LEAP, "gundance": C_GUN,
		"bolt": C_BOLT, "bulwark": C_BULWARK, "reap": C_REAP, "tempest": C_TEMPEST}


static func color_of(effect: String) -> Color:
	return ULT_COLORS.get(effect, Color(1.0, 0.85, 0.5))


# ---------------- 2026-12-07 모든 필살기 공통 연출 ----------------

## 발동: 발밑에 무기 색 마법진이 펼쳐지며 돌고, 빛기둥이 솟고, 둘레가 잠깐 밝아진다. rig 가 있으면 몸도 번쩍.
static func cast_fx(owner: Node3D, effect: String, rig: Node3D = null) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	var world := owner.get_parent()
	var c := color_of(effect)
	var p := owner.global_position
	SkillFx.sigil(world, p, c, 2.1, 1.1, 0, owner)
	SkillFx.pillar(world, p, c, 4.5, 0.9, 0.55)
	SkillFx.flash_light(world, p + Vector3.UP * 1.5, c, 3.0, 7.0, 0.4)
	Fx.sparks(world, p + Vector3.UP * 0.2, Vector3.UP, 24, c.lerp(Color.WHITE, 0.3))
	if rig != null:
		SkillFx.body_ghost(world, rig, c, 0.4, 1.3, 1.0, 1.0, 0.3, 0.15)


static var _hit_at := {}

## 필살기가 몸에 맞은 순간: 무기 색 빛 구가 터진다 (센 한 방일수록 크고, 10 넘으면 둘레가 번쩍).
## 여러 번 잘게 때리는 필살기(소용돌이·회전)가 화면을 덮지 않게 한 몸에 7프레임(약 0.12초)에 한 번만.
static func impact_fx(owner: Node3D, body: Node3D, info: Dictionary, effect: String) -> void:
	if body == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	# 벽시계(ms)가 아니라 프레임 수로 센다: 터짐 효과의 불티(CPUParticles)는 전역 난수를 쓰므로,
	# 컴퓨터 빠르기에 따라 효과가 나고 안 나면 AI 판단 난수가 밀려 점검 결과가 달라진다
	var now := Engine.get_physics_frames()
	var id := body.get_instance_id()
	if now - int(_hit_at.get(id, -100000)) < 7:
		return
	_hit_at[id] = now
	if _hit_at.size() > 64:
		_hit_at.clear()
	var dmg := float(info.get("damage", 5))
	var size := clampf(dmg / 18.0, 0.45, 1.7)
	var sc = body.get("size")
	var h := 1.2 * (float(sc) if sc is float else 1.0)
	SkillFx.burst(body.get_parent(), body.global_position + Vector3.UP * h, color_of(effect), size, dmg >= 10.0)


# ---------------- 상대 찾기, 때리기 ----------------

## owner 가 때릴 수 있는 상대들 (가까운 순). AI 는 자기 상대 하나, 플레이어는 둘레의 모든 결투사·허수아비.
## 2대2 에서는 누구든 상대 팀 모두 (같은 편은 빼고).
static func foes(owner: Node3D, max_range := 999.0) -> Array:
	var out := []
	if owner == null or not owner.is_inside_tree():
		return out
	var me := owner as Fighter
	var t = owner.get("target")
	if t is Node3D and (me == null or me.team == 0):
		if is_instance_valid(t) and t.get("dead") != true and (t as Node3D).global_position.distance_to(owner.global_position) <= max_range:
			out.append(t)
		return out
	for n in owner.get_tree().get_nodes_in_group("grabbable"):
		var b := n as Node3D
		if b == null or b == owner or b.get("dead") == true or b.get("down") == true or (me and me.is_ally(b)):
			continue
		if b.global_position.distance_to(owner.global_position) <= max_range:
			out.append(b)
	out.sort_custom(func(a, b): return a.global_position.distance_squared_to(owner.global_position) < b.global_position.distance_squared_to(owner.global_position))
	return out


## 몸에 맞힌다. 결과: "hit", "blocked", "parried", "dodged", "guard_broken", "wrong_guard", "pending"(온라인) ...
static func strike(owner: Node3D, body: Node3D, info: Dictionary, dir := Vector3.ZERO) -> String:
	if body == null or not is_instance_valid(body) or owner == null or not is_instance_valid(owner):
		return "none"
	if dir == Vector3.ZERO:
		dir = body.global_position - owner.global_position
		dir.y = 0
		dir = dir.normalized() if dir.length() > 0.01 else -owner.global_transform.basis.z
	var wall := SkillWall.between(owner, body)
	if wall != null:
		wall.take_hit({"move": "special"}, dir, owner)   # 필살기는 세워 둔 벽을 부수고 지나간다
	var r := "none"
	if body.has_method("receive_attack"):
		r = str(body.receive_attack(info, owner))
	elif body.has_method("take_hit"):
		r = str(body.take_hit(info, dir, owner))
	if owner.has_method("_ult_landed"):
		owner.call("_ult_landed", r, body, info)
	return r


static func landed(r: String) -> bool:
	return r in ["hit", "guard_broken", "wrong_guard"]


## a → b 사이에 벽이 없나 (몸은 무시)
static func clear(owner: Node3D, a: Vector3, b: Vector3) -> bool:
	return wall_hit(owner, a, b).is_empty()


static func wall_hit(owner: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	if owner == null or not owner.is_inside_tree():
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var ex: Array[RID] = []
	if owner is CollisionObject3D:
		ex.append((owner as CollisionObject3D).get_rid())
	var space := owner.get_world_3d().direct_space_state
	# 사람 몸(플레이어는 1번 층에도 있다)은 벽이 아니다: 걸리면 빼고 다시 본다
	for i in 4:
		q.exclude = ex
		var r := space.intersect_ray(q)
		if r.is_empty() or not (r.collider is Node and (r.collider as Node).is_in_group("grabbable")):
			return r
		ex.append((r.collider as CollisionObject3D).get_rid())
	return {}


## 점 p 에서 선분 a-b 까지 거리
static func seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## 몸(서 있는 기둥 모양, 발에서 머리까지)과 선분 a-b 의 가장 가까운 거리
static func body_line_dist(body: Node3D, a: Vector3, b: Vector3) -> float:
	var best := 99.0
	for h: float in [0.4, 0.9, 1.4, 1.8]:
		best = minf(best, seg_dist(body.global_position + Vector3.UP * h, a, b))
	return best


## 앞쪽 띠(길이 length, 반폭 half_w) 안에 든 상대들
static func in_band(owner: Node3D, origin: Vector3, fwd: Vector3, length: float, half_w: float, max_dy := 2.2) -> Array:
	var out := []
	fwd.y = 0
	fwd = fwd.normalized()
	for b in foes(owner, length + 3.0):
		var to: Vector3 = (b as Node3D).global_position - origin
		if absf(to.y) > max_dy:
			continue
		to.y = 0
		var along := to.dot(fwd)
		var side := (to - fwd * along).length()
		if along > -0.6 and along < length and side < half_w + 0.35:
			out.append(b)
	return out


## 둘레 radius 안 (min_dot: 앞쪽 몇 도까지, -1 = 사방)
static func in_radius(owner: Node3D, center: Vector3, radius: float, fwd := Vector3.ZERO, min_dot := -1.0, max_dy := 2.0, ground_only := false) -> Array:
	var out := []
	for b in foes(owner, radius + 3.0):
		var to: Vector3 = (b as Node3D).global_position - center
		if absf(to.y) > max_dy:
			continue
		if ground_only and b.has_method("is_on_floor") and not b.is_on_floor():
			continue
		to.y = 0
		if to.length() > radius:
			continue
		if min_dot > -1.0 and fwd != Vector3.ZERO and to.length() > 0.4 and fwd.dot(to.normalized()) < min_dot:
			continue
		out.append(b)
	return out


## 상대 둘레 radius 거리, 각도 ang 쯤에 벽 없는 자리 (쌍단검 연무, 한손검 반격)
static func spot_around(owner: Node3D, t: Node3D, ang: float, radius := 1.35) -> Vector3:
	var base := t.global_position
	for k: float in [0.0, 0.9, -0.9, 1.8, -1.8, PI]:
		var d := Vector3(sin(ang + k), 0, cos(ang + k))
		if clear(owner, base + Vector3.UP, base + Vector3.UP + d * (radius + 0.3)):
			return base + d * radius + Vector3.UP * 0.05
	return base + Vector3(sin(ang), 0, cos(ang)) * 0.8 + Vector3.UP * 0.05


## 바라보는 쪽(y 회전)
static func yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


# ---------------- 재질과 모양 ----------------

static func glow_mat(c: Color, energy := 2.5, alpha := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m


static func _mi(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 초승달 모양 띠 (XZ 평면, 앞 = -Z). 가운데가 두껍고 양끝이 가늘다.
static func crescent_mesh(radius := 1.3, arc_deg := 150.0, thick := 0.34) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	for i in n + 1:
		var k := float(i) / float(n)
		var a := deg_to_rad(lerpf(-arc_deg * 0.5, arc_deg * 0.5, k))
		var w := thick * sin(k * PI)
		var dir := Vector3(sin(a), 0, -cos(a))
		var p_out := dir * radius
		var p_in := dir * (radius - w) + Vector3(0, 0, w * 0.6)
		if i > 0:
			for v in [prev_in, prev_out, p_out, prev_in, p_out, p_in]:
				st.add_vertex(v)
		prev_in = p_in
		prev_out = p_out
	return st.commit()


## 십자 모양 수리검 날 (두 날을 엇갈려 네 갈래 별)
static func star_mesh(size := 0.36) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := TAU * float(i) / 4.0
		var tip := Vector3(cos(a), 0, sin(a)) * size
		var l := Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * size * 0.28
		var r := Vector3(cos(a - 0.5), 0, sin(a - 0.5)) * size * 0.28
		for v in [Vector3(0, 0.02, 0), l, tip, Vector3(0, 0.02, 0), tip, r, Vector3(0, -0.02, 0), tip, l, Vector3(0, -0.02, 0), r, tip]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## 빛나는 큰 칼날 (대검 '거인의 칼'): 아래가 자루 쪽, +Y 로 뻗는다. 길이는 scale.y 로.
static func make_giant_blade(parent: Node3D, color := C_GIANT) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.16
	var verts := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w * 0.8, 0.85, 0), Vector3(-w * 0.8, 0.85, 0), Vector3(0, 1.0, 0)]
	for tri in [[0, 1, 2], [0, 2, 3], [3, 2, 4]]:
		for i in tri:
			st.add_vertex(verts[i])
	var mi := _mi(st.commit(), glow_mat(color, 3.0, 0.55))
	var core := _mi(st.commit(), glow_mat(Color(1, 1, 0.92), 5.0, 0.85))
	core.scale = Vector3(0.35, 0.97, 1)
	mi.add_child(core)
	parent.add_child(mi)
	mi.scale = Vector3(1, 0.01, 1)
	return mi


## 바닥을 길게 가른 자국: 앞쪽 length 만큼 빛 띠가 펼쳐졌다가 사라진다
static func ground_slash(world: Node, from: Vector3, fwd: Vector3, length: float, width: float, color: Color, life := 0.5) -> void:
	if world == null:
		return
	fwd.y = 0
	fwd = fwd.normalized()
	var bx := BoxMesh.new()
	bx.size = Vector3(width, 0.04, 1.0)
	var m := glow_mat(color, 3.5, 0.75)
	var mi := _mi(bx, m)
	world.add_child(mi)
	mi.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), from + fwd * length * 0.5 + Vector3.UP * 0.06)
	mi.scale = Vector3(1, 1, 0.05)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1, 1, length), 0.09).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "position", from + fwd * length * 0.5 + Vector3.UP * 0.06, 0.0)
	tw.tween_property(mi, "scale", Vector3(0.15, 1, length), life).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, life)
	tw.tween_callback(mi.queue_free)
	# 서 있는 빛 막 (칼이 지나간 면)
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 2.6)
	var m2 := glow_mat(color.lightened(0.3), 2.5, 0.45)
	var wall := _mi(qm, m2)
	world.add_child(wall)
	wall.global_transform = Transform3D(Basis.looking_at(fwd.cross(Vector3.UP), Vector3.UP), from + fwd * length * 0.5 + Vector3.UP * 1.3)
	wall.scale = Vector3(length, 1, 1)
	var tw2 := wall.create_tween()
	tw2.tween_property(wall, "scale", Vector3(length, 0.05, 1), life * 0.8).set_ease(Tween.EASE_IN)
	tw2.parallel().tween_property(m2, "albedo_color:a", 0.0, life * 0.8)
	tw2.tween_callback(wall.queue_free)
	SkillFx.flash_light(world, from + fwd * length * 0.4 + Vector3.UP * 1.2, color, 3.5, length * 0.8, 0.35)
	SkillFx.burst(world, from + fwd * 0.4 + Vector3.UP * 0.6, color, 1.1, false)
	var steps := int(clampf(length / 1.4, 2, 9))
	for i in steps:
		var p := from + fwd * (length * (float(i) + 0.5) / float(steps)) + Vector3.UP * 0.1
		Fx.sparks(world, p, Vector3.UP + fwd * 0.3, 5, color)


## X 자 베기 자국 (한손검 반격)
static func cross_slash(world: Node, at: Vector3, face: Vector3, color := C_VOW) -> void:
	if world == null:
		return
	face.y = 0
	face = face.normalized() if face.length() > 0.01 else Vector3.FORWARD
	var side := face.cross(Vector3.UP).normalized()
	for s: float in [-1.0, 1.0]:
		var a := at + side * 1.0 * s + Vector3.UP * 0.9
		var b := at - side * 1.0 * s - Vector3.UP * 0.9
		SkillFx.beam(world, a, b, color, 0.12, 0.35)
		SkillFx.beam(world, a, b, Color.WHITE, 0.05, 0.25)
	SkillFx.ring(world, at, color, 1.6, 0.3, face)
	SkillFx.burst(world, at, color, 1.2)


## 빙빙 도는 빛 원판 (봉 '회전 방벽'). 앞 = -Z 를 보는 원판
static func make_disc(parent: Node3D, radius := 1.0, color := C_STAFF) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.02
	cm.radial_segments = 28
	cm.rings = 1
	var m := ShaderMaterial.new()
	m.shader = SkillFx.GHOST_SHADER
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("fade", 1.0)
	m.set_shader_parameter("lines", 0.8)
	m.set_shader_parameter("flow", 2.0)
	var mi := _mi(cm, m)
	parent.add_child(mi)
	mi.rotation_degrees = Vector3(90, 0, 0)
	var ring := TorusMesh.new()
	ring.inner_radius = radius * 0.93
	ring.outer_radius = radius
	ring.rings = 28
	ring.ring_segments = 4
	var r := _mi(ring, glow_mat(color, 2.5, 0.8))
	mi.add_child(r)
	return mi


# ---------------- 효과 노드 ----------------

## 초승달 검기: 앞으로 날아가며 닿는 상대를 한 번씩 벤다. 벽에 닿으면 부서진다.
class Crescent extends Node3D:
	var owner_body: Node3D
	var info := {}
	var dir := Vector3.FORWARD
	var speed := 22.0
	var life := 0.7
	var live := true
	var color := C_VOW
	var _t := 0.0
	var _hit := {}
	var _mat: StandardMaterial3D

	func _ready() -> void:
		top_level = true
		_mat = UltKit.glow_mat(color, 3.5, 0.85)
		var mi := UltKit._mi(UltKit.crescent_mesh(1.75, 150.0, 0.5), _mat)
		add_child(mi)
		var core := UltKit._mi(UltKit.crescent_mesh(1.7, 120.0, 0.16), UltKit.glow_mat(Color.WHITE, 5.0, 0.95))
		add_child(core)
		rotation.z = deg_to_rad(UltKit.rng.randf_range(-12.0, 12.0))

	func _physics_process(delta: float) -> void:
		_t += delta
		var from := global_position
		var to := from + dir * speed * delta
		if is_instance_valid(owner_body) and not UltKit.clear(owner_body, from, to):
			Fx.sparks(get_parent(), from, -dir, 16, color)
			queue_free()
			return
		global_position = to
		_mat.albedo_color.a = 0.85 * clampf((life - _t) / 0.2, 0.0, 1.0)
		if live and is_instance_valid(owner_body):
			for b in UltKit.foes(owner_body, 40.0):
				if _hit.has(b.get_instance_id()):
					continue
				var p: Vector3 = (b as Node3D).global_position
				var d := Vector2(p.x - to.x, p.z - to.z).length()
				if d < 1.6 and to.y - p.y > -0.6 and to.y - p.y < 2.4:
					_hit[b.get_instance_id()] = true
					UltKit.strike(owner_body, b, info, dir)
		if _t >= life:
			queue_free()


static func crescent(world: Node, by: Node3D, from: Vector3, dir: Vector3, hit_info: Dictionary, live := true, spd := 22.0, life := 0.7) -> Node3D:
	var c := Crescent.new()
	c.owner_body = by
	c.info = hit_info.duplicate()
	c.dir = dir.normalized()
	c.speed = spd
	c.life = life
	c.live = live
	world.add_child(c)
	c.global_transform = Transform3D(Basis.looking_at(c.dir, Vector3.UP), from)
	return c


## 수리검 여섯 장이 몸 둘레를 돈다. 닿는 상대를 벤다. fire() 로 한꺼번에 날린다 (life 가 다 되면 저절로).
class Orbit extends Node3D:
	var owner_body: Node3D
	var tick_info := {}
	var shot_info := {}
	var live := true
	var life := 4.0
	var radius := 1.7
	var count := 6
	var fired := false
	var age := 0.0
	var _blades: Array = []
	var _fly: Array = []      # 날아가는 날: [노드, 속도, 남은 시간, 맞힘]
	var _cool := {}
	var _spin := 0.0

	func _ready() -> void:
		top_level = true
		var mesh := UltKit.star_mesh(0.4)
		for i in count:
			var mi := UltKit._mi(mesh, UltKit.glow_mat(C_BLADE, 3.5, 1.0))
			add_child(mi)
			_blades.append(mi)

	func alive() -> bool:
		return not fired

	func _physics_process(delta: float) -> void:
		age += delta
		if not fired:
			if not is_instance_valid(owner_body) or bool(owner_body.get("dead")):
				queue_free()
				return
			global_position = owner_body.global_position + Vector3.UP * 1.15
			_spin += delta * TAU * 1.6
			for i in _blades.size():
				var a := _spin + TAU * float(i) / float(count)
				var b: MeshInstance3D = _blades[i]
				b.position = Vector3(cos(a), sin(a * 2.0 + float(i)) * 0.15, sin(a)) * radius
				b.rotation.y += delta * 30.0
			if live:
				for k in _cool.keys():
					_cool[k] = float(_cool[k]) - delta
				for f in UltKit.foes(owner_body, radius + 1.5):
					var to: Vector3 = (f as Node3D).global_position - owner_body.global_position
					if absf(to.y) > 1.8:
						continue
					to.y = 0
					if to.length() < radius + 0.75 and float(_cool.get(f.get_instance_id(), 0.0)) <= 0.0:
						_cool[f.get_instance_id()] = 0.5
						UltKit.strike(owner_body, f, tick_info, to.normalized() if to.length() > 0.01 else Vector3.FORWARD)
						Audio.play("bullet_hit", f, -6.0, 1.4)
			if age >= life:
				var t: Array = UltKit.foes(owner_body, 22.0) if is_instance_valid(owner_body) else []
				if t.is_empty():
					queue_free()
					return
				fire((t[0] as Node3D).global_position + Vector3.UP * 1.1)
			return
		# 날아가는 날
		var any := false
		for f in _fly:
			var n: Node3D = f[0]
			if not is_instance_valid(n) or float(f[2]) <= 0.0:
				continue
			any = true
			f[2] = float(f[2]) - delta
			var v: Vector3 = f[1]
			var from := n.global_position
			var to := from + v * delta
			n.rotation.y += delta * 40.0
			if is_instance_valid(owner_body) and not UltKit.clear(owner_body, from, to):
				Fx.sparks(get_parent(), from, -v.normalized(), 6, C_BLADE)
				f[2] = 0.0
				n.visible = false
				continue
			n.global_position = to
			if live and is_instance_valid(owner_body):
				for b in UltKit.foes(owner_body, 40.0):
					var p: Vector3 = (b as Node3D).global_position
					if UltKit.seg_dist(p + Vector3.UP * 1.1, from, to) < 0.75:
						UltKit.strike(owner_body, b, shot_info, v.normalized())
						f[2] = 0.0
						n.visible = false
						break
		if not any:
			queue_free()

	## 날을 aim 쪽으로 한꺼번에 날린다
	func fire(aim: Vector3) -> void:
		if fired:
			return
		fired = true
		Audio.play("sp_storm", self)
		for i in _blades.size():
			var b: MeshInstance3D = _blades[i]
			var p := b.global_position
			b.top_level = true
			b.global_position = p
			# 날마다 제자리에서 조준점으로 → 조준점에서 모여 꽂힌다
			var dir := (aim - p).normalized()
			_fly.append([b, dir * 34.0, 0.9, false])


static func orbit(by: Node3D, tick: Dictionary, shot: Dictionary, live := true, life := 4.0) -> Orbit:
	var o := Orbit.new()
	o.owner_body = by
	o.tick_info = tick.duplicate()
	o.shot_info = shot.duplicate()
	o.live = live
	o.life = life
	by.get_parent().add_child(o)
	o.global_position = by.global_position + Vector3.UP * 1.15
	return o


## 사슬 소용돌이: 머리 위로 사슬이 크게 돈다. tick 마다 둘레 상대를 끌어당기고, 끝에 낫으로 벤다.
class Vortex extends Node3D:
	var owner_body: Node3D
	var tick_info := {}
	var final_info := {}
	var live := true
	var life := 3.0
	var pull_radius := 6.5
	var tick_gap := 0.5
	var age := 0.0
	var _links: MultiMeshInstance3D   # 사슬 고리 16개를 한 번에 그린다 (그리는 횟수 절약)
	var _weight: MeshInstance3D
	var _swirl: MeshInstance3D
	var _swirl_mat: ShaderMaterial
	var _next := 0.25
	var _done := false

	func _ready() -> void:
		top_level = true
		var link := BoxMesh.new()
		link.size = Vector3(0.09, 0.06, 0.2)
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color(0.55, 0.55, 0.6)
		metal.metallic = 0.8
		metal.roughness = 0.35
		metal.emission_enabled = true
		metal.emission = C_CHAIN
		metal.emission_energy_multiplier = 0.6
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = link
		mm.instance_count = 16
		_links = MultiMeshInstance3D.new()
		_links.multimesh = mm
		_links.material_override = metal
		_links.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_links)
		var sp := SphereMesh.new()
		sp.radius = 0.16
		sp.height = 0.32
		_weight = UltKit._mi(sp, metal)
		add_child(_weight)
		var disk := CylinderMesh.new()
		disk.top_radius = pull_radius
		disk.bottom_radius = pull_radius
		disk.height = 0.02
		disk.radial_segments = 40
		disk.rings = 1
		_swirl_mat = ShaderMaterial.new()
		_swirl_mat.shader = SkillFx.GHOST_SHADER
		_swirl_mat.set_shader_parameter("tint", C_CHAIN)
		_swirl_mat.set_shader_parameter("fade", 0.55)
		_swirl_mat.set_shader_parameter("lines", 1.0)
		_swirl_mat.set_shader_parameter("flow", -3.0)
		_swirl = UltKit._mi(disk, _swirl_mat)
		add_child(_swirl)

	func _physics_process(delta: float) -> void:
		if _done:
			return
		if not is_instance_valid(owner_body) or bool(owner_body.get("dead")):
			queue_free()
			return
		age += delta
		global_position = owner_body.global_position
		# 사슬 고리: 손(가운데 위)에서 쇠뭉치까지 이어진 줄이 빙빙
		var spin := age * TAU * 1.7
		var r := minf(2.4, 0.6 + age * 6.0)
		var tip := Vector3(cos(spin) * r, 2.0, sin(spin) * r)
		var hand := Vector3(0, 1.75, 0)
		var n := _links.multimesh.instance_count
		var face := Basis.looking_at((tip - hand).normalized(), Vector3.UP)
		for i in n:
			var k := float(i + 1) / float(n + 1)
			var p := hand.lerp(tip, k) + Vector3(0, sin(k * PI) * 0.15, 0)
			_links.multimesh.set_instance_transform(i, Transform3D(face * Basis(Vector3.FORWARD, float(i) * 1.57), p))
		_weight.position = tip
		_swirl.position.y = 0.05
		_swirl.rotation.y = -spin * 0.5
		_swirl_mat.set_shader_parameter("fade", 0.55 * clampf(age * 3.0, 0.0, 1.0) * clampf((life - age) * 3.0, 0.0, 1.0))
		if age >= _next and age < life - 0.1:
			_next += tick_gap
			Audio.play(Audio.weapon_sound("swing", "kusarigama"), self, -4.0, 0.8)
			if live:
				for f in UltKit.in_radius(owner_body, owner_body.global_position, pull_radius, Vector3.ZERO, -1.0, 2.6):
					var to: Vector3 = (f as Node3D).global_position - owner_body.global_position
					to.y = 0
					var info := tick_info
					if to.length() < 1.6:
						info = tick_info.duplicate()
						info.push = 0.0   # 이미 코앞: 더 끌지 않고 베기만
					UltKit.strike(owner_body, f, info, to.normalized() if to.length() > 0.01 else Vector3.FORWARD)
					SkillFx.beam(get_parent(), global_position + tip, (f as Node3D).global_position + Vector3.UP * 1.1, C_CHAIN, 0.04, 0.2)
		if age >= life:
			_done = true
			_finish()

	func _finish() -> void:
		Audio.play("sp_yank", self)
		SkillFx.ring(get_parent(), global_position + Vector3.UP * 1.0, C_CHAIN, 3.4, 0.35)
		for i in 10:
			var a := TAU * float(i) / 10.0
			Fx.sparks(get_parent(), global_position + Vector3(cos(a) * 2.2, 1.0, sin(a) * 2.2), Vector3(cos(a), 0.3, sin(a)), 4, C_CHAIN)
		if live and is_instance_valid(owner_body):
			for f in UltKit.in_radius(owner_body, owner_body.global_position, 3.3, Vector3.ZERO, -1.0, 2.2):
				UltKit.strike(owner_body, f, final_info)
		if is_instance_valid(owner_body) and owner_body.has_method("_ult_vortex_done"):
			owner_body.call("_ult_vortex_done")
		queue_free()


static func vortex(by: Node3D, tick: Dictionary, final: Dictionary, live := true, life := 3.0) -> Vortex:
	var v := Vortex.new()
	v.owner_body = by
	v.tick_info = tick.duplicate()
	v.final_info = final.duplicate()
	v.live = live
	v.life = life
	by.get_parent().add_child(v)
	v.global_position = by.global_position
	return v


## 던진 창: 날아가다 상대나 벽에 꽂힌다. 다 날면 by._ult_javelin_landed(자리, 맞힌 상대) 를 부른다.
class Javelin extends Node3D:
	var owner_body: Node3D
	var info := {}
	var dir := Vector3.FORWARD
	var speed := 46.0
	var max_dist := 22.0
	var live := true
	var _gone := 0.0
	var _done := false

	func _ready() -> void:
		top_level = true
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.035
		shaft.bottom_radius = 0.035
		shaft.height = 2.0
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.45, 0.3, 0.18)
		var s := UltKit._mi(shaft, wood)
		s.rotation_degrees.x = 90
		add_child(s)
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = 0.08
		tip.height = 0.4
		var t := UltKit._mi(tip, UltKit.glow_mat(C_SPEAR, 3.0, 1.0))
		t.rotation_degrees.x = -90
		t.position.z = -1.15
		add_child(t)
		var tail := UltKit._mi(shaft, UltKit.glow_mat(C_SPEAR, 2.0, 0.35))
		tail.rotation_degrees.x = 90
		tail.scale = Vector3(3.0, 1.6, 3.0)
		tail.position.z = 1.4
		add_child(tail)

	func _physics_process(delta: float) -> void:
		if _done:
			return
		var from := global_position
		var step := speed * delta
		var to := from + dir * step
		_gone += step
		var wall := UltKit.wall_hit(owner_body, from, to) if is_instance_valid(owner_body) else {}
		if not wall.is_empty():
			to = wall.position - dir * 0.3
		var hit_body: Node3D = null
		if is_instance_valid(owner_body):
			for b in UltKit.foes(owner_body, 60.0):
				if UltKit.body_line_dist(b, from, to) < 0.7:
					hit_body = b
					break
		global_position = to
		if hit_body != null or not wall.is_empty() or _gone >= max_dist or not is_instance_valid(owner_body):
			_done = true
			if hit_body != null:
				if live:
					UltKit.strike(owner_body, hit_body, info, dir)
				Fx.sparks(get_parent(), to, -dir, 18, C_SPEAR)
			elif not wall.is_empty():
				Fx.sparks(get_parent(), to, wall.normal, 14, C_SPEAR)
				Audio.play("bullet_ricochet", self, -2.0, 0.7)
			if is_instance_valid(owner_body) and owner_body.has_method("_ult_javelin_landed"):
				owner_body.call("_ult_javelin_landed", to, hit_body)
			var tw := create_tween()
			tw.tween_interval(0.35)
			tw.tween_callback(queue_free)


static func javelin(by: Node3D, from: Vector3, dir: Vector3, hit_info: Dictionary, live := true, dist := 22.0) -> Javelin:
	var j := Javelin.new()
	j.owner_body = by
	j.info = hit_info.duplicate()
	j.dir = dir.normalized()
	j.live = live
	j.max_dist = dist
	by.get_parent().add_child(j)
	var up := Vector3.UP if absf(j.dir.y) < 0.98 else Vector3.RIGHT
	j.global_transform = Transform3D(Basis.looking_at(j.dir, up), from)
	return j


## 조준선: a 에서 b 로 가는 가는 빛줄 (계속 남아 있다. set_line 으로 옮긴다)
class Laser extends MeshInstance3D:
	var _mat: StandardMaterial3D

	func _init() -> void:
		var bx := BoxMesh.new()
		bx.size = Vector3(1, 1, 1)
		mesh = bx
		_mat = UltKit.glow_mat(Color(1.0, 0.3, 0.25), 3.0, 0.6)   # 붉은 조준선: 밝은 경기장에서도 잘 보이게
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top_level = true

	func set_line(a: Vector3, b: Vector3, width: float, alpha: float) -> void:
		var len := a.distance_to(b)
		if len < 0.05:
			visible = false
			return
		visible = true
		var up := Vector3.UP if absf((b - a).normalized().y) < 0.98 else Vector3.RIGHT
		global_transform = Transform3D(Basis.looking_at(b - a, up).scaled(Vector3(width, width, len)), (a + b) * 0.5)
		_mat.albedo_color.a = alpha


static func laser(parent: Node) -> Laser:
	var l := Laser.new()
	parent.add_child(l)
	return l


## 저격 빛줄기: 굵은 빛 + 하얀 심 + 끝에 고리
static func snipe_beam(world: Node, a: Vector3, b: Vector3, power: float) -> void:
	SkillFx.beam(world, a, b, C_SNIPE, 0.16 + 0.14 * power, 0.45)
	SkillFx.beam(world, a, b, Color.WHITE, 0.05 + 0.04 * power, 0.3)
	SkillFx.ring(world, a, C_SNIPE, 0.9 + power, 0.3, (b - a).normalized())
	SkillFx.flash_light(world, a, C_SNIPE, 3.0 + power * 2.0, 6.0, 0.3)
	SkillFx.burst(world, b, C_SNIPE, 0.6 + power * 0.6, false)


## 총알 자국 (권총 '총잡이의 춤')
static func tracer(world: Node, a: Vector3, b: Vector3) -> void:
	SkillFx.beam(world, a, b, C_GUN, 0.06, 0.16)
	SkillFx.beam(world, a, b, Color.WHITE, 0.025, 0.1)
	SkillFx.ring(world, a, C_GUN, 0.5, 0.12, (b - a).normalized())
	Fx.sparks(world, a, (b - a).normalized(), 5, C_GUN)
