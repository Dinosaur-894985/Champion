class_name BossMark
extends MeshInstance3D
## 바닥 위험 표시: 거상의 공격, 무너지는 기둥, 날아오는 조각이 떨어질 자리. 안쪽이 다 차면 맞는다.

const SHADER := preload("res://scripts/shaders/boss_mark.gdshader")
const DANGER := Color(1.0, 0.27, 0.08)
const DEBRIS := Color(1.0, 0.62, 0.10)

static var _quad: ArrayMesh
var _m: ShaderMaterial


static func _mesh() -> ArrayMesh:
	if _quad == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v[0] * 0.5 + 0.5, v[1] * 0.5 + 0.5))
			st.add_vertex(Vector3(v[0], 0, v[1]))
		_quad = st.commit()
	return _quad


static func _make(world: Node, at: Vector3, yaw: float, sz: Vector2, time: float, color: Color, vals: Dictionary) -> BossMark:
	var b := BossMark.new()
	b.mesh = _mesh()
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b._m = ShaderMaterial.new()
	b._m.shader = SHADER
	b._m.render_priority = -2
	b._m.set_shader_parameter("tint", color)
	b._m.set_shader_parameter("size", sz)
	for k in vals:
		b._m.set_shader_parameter(k, vals[k])
	b._m.set_shader_parameter("fill", 0.0)
	b._m.set_shader_parameter("amount", 1.0)
	b.material_override = b._m
	world.add_child(b)
	b.global_position = Vector3(at.x, at.y + 0.07, at.z)
	b.rotation.y = yaw
	b.scale = Vector3(sz.x, 1, sz.y)
	var tw := b.create_tween()
	tw.tween_property(b._m, "shader_parameter/fill", 1.0, maxf(time, 0.05)).from(0.0)
	tw.tween_property(b._m, "shader_parameter/amount", 0.0, 0.18).from(1.0)
	tw.tween_callback(b.queue_free)
	return b


static func disc(world: Node, at: Vector3, r: float, time: float, color := DANGER, inner := 0.0) -> BossMark:
	return _make(world, at, 0.0, Vector2(r, r), time, color, {"shape": 0, "inner": inner})


## 부채꼴: yaw 쪽(+Z 기준)으로 반각 half (라디안)
static func sector(world: Node, at: Vector3, yaw: float, r: float, half: float, time: float, color := DANGER, inner := 0.0) -> BossMark:
	return _make(world, at, yaw, Vector2(r, r), time, color, {"shape": 1, "half_angle": half, "inner": inner})


## 띠: at 에서 yaw 쪽으로 length, 너비 width
static func line(world: Node, at: Vector3, yaw: float, length: float, width: float, time: float, color := DANGER) -> BossMark:
	var c := at + Vector3(sin(yaw), 0, cos(yaw)) * length * 0.5
	return _make(world, c, yaw, Vector2(width * 0.5, length * 0.5), time, color, {"shape": 2})


## 공격이 끊겼다: 바로 사라진다
func cancel() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
