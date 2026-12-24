class_name Vfx
extends RefCounted
## 고퀄리티 이펙트의 재료 (2026-12). 필살기·스킬 이펙트는 여기 재료를 엮어 만든다 (예: GiantFx).
##
##   Sprites  연기·불꽃·불티·불기둥·먼지 고리를 그리기 한 번으로 (그림: assets/fx/fx_atlas.png)
##   Rocks    튀어 오르는 돌조각을 그리기 한 번으로
##   shock    공기가 일그러지는 고리 (앱의 '보통' 화질부터)
##   ground   앞쪽 바닥 높이 재기 (계단·비탈을 따라 금이 가게)
##
## 렉 걱정: 조각들의 움직임은 셰이더가 계산해서 CPU 는 한 화면에 숫자 하나(age)만 넘긴다.
## 난수: rng 만 쓴다 (CPUParticles 와 달리 게임 판단에 쓰는 전역 난수를 건드리지 않는다).

const ATLAS := preload("res://assets/fx/fx_atlas.png")
const SPRITE_SHADER := preload("res://scripts/shaders/fx_sprites.gdshader")
const ROCK_SHADER := preload("res://scripts/shaders/fx_rocks.gdshader")
const SHOCK_SHADER := preload("res://scripts/shaders/fx_shock.gdshader")

# 그림 칸 (tools/make_fx_atlas.py 의 TILES 와 같은 순서)
const T_SMOKE := [0, 1, 2]
const T_SMOKE_RING := 3
const T_FIRE := [4, 5]
const T_BURST := [6, 7]
const T_DIRT := [8, 9]
const T_STAR := 10
const T_STAR_X := 11
const T_STREAK := 12
const T_DOT := 13
const T_BOLT := 14
const T_JET := 15

# 조각 종류 (fx_sprites.gdshader 와 같은 번호)
const GLOW := 0
const SMOKE := 1
const FIRE := 2
const JET := 3
const FLAT := 4

static var rng := RandomNumberGenerator.new()


## 조각 수 배수. 웹은 낮은 화질이 아니어도 가볍게
static func density() -> float:
	var d: float = {"low": 0.45, "medium": 0.75}.get(GameSettings.quality, 1.0)
	return minf(d, 0.55) if GameSettings.is_compat() else d


static func count(n: int) -> int:
	return maxi(1, int(round(n * density())))


static func rand(a: float, b: float) -> float:
	return rng.randf_range(a, b)


static func pick(tiles: Array) -> int:
	return tiles[rng.randi_range(0, tiles.size() - 1)]


## 그리기 한 번으로 그리는 조각 묶음. add 로 담고 play 로 시작한다. 다 끝나면 스스로 사라진다.
class Batch extends MultiMeshInstance3D:
	var _buf := PackedFloat32Array()
	var _n := 0
	var _end := 0.0
	var _age := 0.0
	var _mat: ShaderMaterial
	var _box := AABB()
	var looping := false
	var fade_out := -1.0   # 0 이상이면 이 시간 동안 옅어지며 끝난다
	var _fade_t := 0.0

	func _push(pos: Vector3, vel: Vector3, a: Vector3, b: Vector3, color: Color, custom: Color, reach: float) -> void:
		_buf.append_array([vel.x, a.x, b.x, pos.x, vel.y, a.y, b.y, pos.y, vel.z, a.z, b.z, pos.z,
				color.r, color.g, color.b, color.a, custom.r, custom.g, custom.b, custom.a])
		var r := AABB(pos - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
		_box = r if _n == 0 else _box.merge(r)
		_n += 1
		_end = maxf(_end, b.x + b.y)

	func _start(world: Node, mesh: Mesh, shader: Shader) -> void:
		if world == null or _n == 0:
			queue_free()
			return
		_mat = ShaderMaterial.new()
		_mat.shader = shader
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = _n
		mm.buffer = _buf
		_buf = PackedFloat32Array()
		multimesh = mm
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = _box
		top_level = true
		world.add_child(self)
		global_transform = Transform3D.IDENTITY

	func _process(delta: float) -> void:
		_age += delta
		_mat.set_shader_parameter("age", _age)
		if fade_out >= 0.0:
			_fade_t += delta
			_mat.set_shader_parameter("amount", clampf(1.0 - _fade_t / maxf(fade_out, 0.01), 0.0, 1.0))
			if _fade_t >= fade_out:
				queue_free()
		if not looping and _age > _end:
			queue_free()


class Sprites extends Batch:
	static var _quad: QuadMesh

	## o: size(처음), size2(끝), life, delay, rot, spin, stretch(날아가는 쪽 늘어남 / JET 는 높이 배수), grav, drag, bright
	func add(tile: int, kind: int, pos: Vector3, vel: Vector3, color: Color, o: Dictionary) -> void:
		var life := float(o.get("life", 0.5))
		var s1 := float(o.get("size", 0.5))
		var s2 := float(o.get("size2", s1))
		var st := float(o.get("stretch", 0.0))
		var reach := maxf(s1, s2) * (maxf(st * 2.0, 1.0) if kind == JET else 1.0) + vel.length() * life * 0.7 + 0.5
		_push(pos, vel, Vector3(s1, s2, float(o.get("rot", Vfx.rand(0.0, TAU)))),
				Vector3(life, float(o.get("delay", 0.0)), float(o.get("spin", 0.0))),
				Color(color.r, color.g, color.b, float(o.get("bright", 1.0))),
				Color(tile + kind * 16, st, float(o.get("grav", 0.0)), float(o.get("drag", 0.0))), reach)

	func play(world: Node, ground := -1000.0, loops := false, order := 0) -> Sprites:
		if _quad == null:
			_quad = QuadMesh.new()
			_quad.size = Vector2(2, 2)
		looping = loops
		_start(world, _quad, SPRITE_SHADER)
		if _mat:
			_mat.render_priority = order
			_mat.set_shader_parameter("atlas", ATLAS)
			_mat.set_shader_parameter("ground", ground)
			_mat.set_shader_parameter("loop", 1.0 if loops else 0.0)
		return self

	## 따라다니는 자리 (모으는 동안 몸·칼을 따라간다)
	func follow(p: Vector3) -> void:
		if _mat:
			_mat.set_shader_parameter("shift", p)
			custom_aabb = AABB(_box.position + p, _box.size)

	## 날아가던 것이 막혔다: 아직 안 나온 조각은 나오지 않는다 (나온 조각은 마저 사라진다)
	func stop() -> void:
		if _mat:
			_mat.set_shader_parameter("cutoff", _age)

	func strength(v: float) -> void:
		if _mat and fade_out < 0.0:
			_mat.set_shader_parameter("amount", v)


class Rocks extends Batch:
	static var _mesh: ArrayMesh

	func add(pos: Vector3, vel: Vector3, size: float, color: Color, life := 2.0, delay := 0.0, hot := 1.0) -> void:
		vel.y = maxf(vel.y, 0.5)
		_push(pos, vel, Vector3(size, Vfx.rand(0.0, TAU), Vfx.rand(-14.0, 14.0)), Vector3(life, delay, 0),
				Color(color.r, color.g, color.b, hot), Color(0, 0, 0, 0), size + vel.length() * 0.9)

	## hot = 막 튀어 오른 돌에 남은 열기의 색
	func play(world: Node, hot := Color(1.0, 0.45, 0.1)) -> Rocks:
		if _mesh == null:
			_mesh = _make_rock()
		_start(world, _mesh, ROCK_SHADER)
		if _mat:
			_mat.set_shader_parameter("hot", hot)
		return self

	## 모난 돌 하나 (면 16개쯤)
	static func _make_rock() -> ArrayMesh:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 1.7
		sm.radial_segments = 6
		sm.rings = 2
		var arr := sm.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var p := v[i]
			# 같은 자리의 점은 같은 만큼 찌그러뜨려야 틈이 안 생긴다
			var h := sin(roundf(p.x * 50.0) * 1.7 + roundf(p.y * 50.0) * 2.9 + roundf(p.z * 50.0) * 0.8)
			v[i] = p * Vector3(1.0, 0.8, 0.75) * (1.0 + 0.28 * h)
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		return m


## 셰이더 하나로 그리는 판을 만들어 붙인다 (그림자 없음)
static func plane(world: Node, mesh: Mesh, shader: Shader, color: Color, order := 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = order
	m.set_shader_parameter("tint", color)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	return mi


## 공기가 일그러지는 고리. 화면을 한 번 더 읽어서 낮은 화질과 웹에서는 그리지 않는다
static func shock(world: Node, pos: Vector3, radius := 3.0, life := 0.4, strength := 0.035) -> void:
	if world == null or GameSettings.quality == "low" or GameSettings.is_compat():
		return
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var mi := plane(world, q, SHOCK_SHADER, Color.WHITE, -5)
	mi.global_position = pos
	mi.scale = Vector3.ONE * radius
	mi.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("k", 0.05)
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/k", 1.0, life).from(0.05).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(mi.queue_free)


## p 아래 바닥 높이 (p 는 발 높이쯤). 바닥이 없으면(낭떠러지) INF. 사람 몸은 바닥으로 치지 않는다
static func ground(space: PhysicsDirectSpaceState3D, p: Vector3, up := 1.1, down := 1.6) -> float:
	if space == null:
		return p.y
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * down, 1)
	var ex: Array[RID] = []
	for i in 4:
		q.exclude = ex
		var r := space.intersect_ray(q)
		if r.is_empty():
			return INF
		if not (r.collider is Node and (r.collider as Node).is_in_group("grabbable")):
			return (r.position as Vector3).y
		ex.append((r.collider as CollisionObject3D).get_rid())
	return INF
