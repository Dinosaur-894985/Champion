class_name SkillFx
extends RefCounted
## 새 특수 스킬(분신, 시간 감속, 반사 방벽, 되감기, 표식, 질주 모드)의 눈에 보이는 효과.
## 플레이어와 AI 가 같이 쓴다. 수치는 CharacterBuild.SKILLS, 지속 상태는 SkillKit.

const BARRIER_SHADER := preload("res://scripts/shaders/barrier.gdshader")
const C_SLOW := Color(0.45, 0.7, 1.0)
const C_MARK := Color(1.0, 0.3, 0.25)
const C_SPRINT := Color(1.0, 0.72, 0.25)
const C_REWIND := Color(0.65, 0.55, 1.0)
const C_DECOY := Color(0.75, 0.9, 1.0)


## 반사 방벽: 둥근 육각 무늬 막. parent 앞쪽에 붙인다. 보이고 숨기는 것은 부르는 쪽이.
static func make_barrier(parent: Node3D, local_pos: Vector3, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 1.15)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = BARRIER_SHADER
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = local_pos
	mi.visible = false
	parent.add_child(mi)
	return mi


## 방벽 밝기 (t: 남은 비율, flash: 막는 순간 번쩍)
static func set_barrier(mi: MeshInstance3D, on: bool, left_ratio: float, flash: float) -> void:
	if mi == null:
		return
	mi.visible = on
	if not on:
		return
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("strength", clampf(0.55 + left_ratio * 0.6, 0.0, 1.2))
	m.set_shader_parameter("flash", flash)


## 표식: 머리 위에서 도는 붉은 마름모. 벽에 가려도 보인다.
static func make_mark(parent: Node3D, height: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.42
	sm.radial_segments = 4
	sm.rings = 2
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = C_MARK
	m.no_depth_test = true
	m.render_priority = 11
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, height, 0)
	mi.visible = false
	parent.add_child(mi)
	return mi


static func animate_mark(mi: MeshInstance3D, on: bool, t: float, height: float) -> void:
	if mi == null:
		return
	mi.visible = on
	if on:
		mi.rotation.y = t * 3.0
		mi.position.y = height + sin(t * 4.0) * 0.06


## 되감기: 지나온 길에 희미한 잔상이 남았다가 사라진다
static func rewind_trail(world: Node, path: Array, color := C_REWIND) -> void:
	if world == null or path.size() < 2:
		return
	var n := mini(path.size(), 7)
	for i in n:
		var p: Vector3 = path[int(float(i) / float(n - 1) * float(path.size() - 1))] if n > 1 else path[0]
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.32
		cap.height = 1.75
		cap.radial_segments = 10
		cap.rings = 3
		mi.mesh = cap
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var a := 0.12 + 0.28 * float(i) / float(maxi(n - 1, 1))
		m.albedo_color = Color(color, a)
		m.disable_fog = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)
		mi.global_position = p + Vector3.UP * 0.9
		var tw := mi.create_tween()
		tw.tween_interval(0.05 * float(n - i))
		tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
		tw.tween_callback(mi.queue_free)
	Fx.sparks(world, (path[0] as Vector3) + Vector3.UP, Vector3.UP, 26, color)


## 질주 모드: 몸 뒤로 남는 금빛 자취 (머리 높이와 허리 높이 사이 띠). 상대가 보고 읽을 수 있게.
## 돌려주는 자취의 emitting 을 켜고 끈다.
static func attach_sprint_trail(body: Node3D) -> SwingTrail:
	var a := Node3D.new()
	a.position = Vector3(0, 1.55, 0.12)
	body.add_child(a)
	var b := Node3D.new()
	b.position = Vector3(0, 0.75, 0.12)
	body.add_child(b)
	var t := SwingTrail.attach(null, body, a, b, "sprint")
	t.force = true
	return t
