class_name CaptureZone
extends Node3D
## 점령 자리의 모습 (규칙은 Conquest): 바닥의 빛 원과 둘레의 낮은 빛 벽. 부딪치지 않는다.
## 주인이 없으면 상아빛, 우리 땅은 청록, 상대 땅은 붉은색. 차지하는 동안 그 팀 색이 가운데에서 퍼진다.

const SHADER := preload("res://scripts/shaders/capture_zone.gdshader")
const NEUTRAL := Color(1.0, 0.90, 0.66)
const WALL_H := 1.5
const LIFT := 0.07             # 바닥 무늬와 겹쳐 깜빡이지 않게 살짝 띄운다

var rule: Conquest
var _mats: Array[ShaderMaterial] = []
var _tint := NEUTRAL
var _tint2 := NEUTRAL
var _alarm := 0.0
var _flash := 0.0
var _owned := 0.0


func setup(c: Conquest) -> void:
	rule = c
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * c.radius * 2.04
	_add(disc, LIFT, false)
	var ring := CylinderMesh.new()
	ring.top_radius = c.radius * 0.975
	ring.bottom_radius = ring.top_radius
	ring.height = WALL_H
	ring.radial_segments = 48
	ring.rings = 1
	ring.cap_top = false
	ring.cap_bottom = false
	_add(ring, WALL_H * 0.5 + LIFT, true)


func _add(mesh: PrimitiveMesh, y: float, wall: bool) -> void:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("wall", wall)
	m.set_shader_parameter("radius", rule.radius)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_mats.append(m)


func color_of(t: int) -> Color:
	return NEUTRAL if t < 0 else (UiStyle.ME if t == rule.my_team() else UiStyle.FOE)


## 주인이 바뀌었다: 번쩍이고 고리가 퍼진다
func burst() -> void:
	_flash = 1.0
	SkillFx.ring(self, global_position + Vector3.UP * 0.15, color_of(rule.holder), rule.radius * 1.25, 0.6)


func _process(delta: float) -> void:
	var k := clampf(delta * 8.0, 0.0, 1.0)
	_tint = _tint.lerp(color_of(rule.holder), k)
	if rule.cap_team >= 0:
		_tint2 = color_of(rule.cap_team)
	_owned = lerpf(_owned, 1.0 if rule.holder >= 0 else 0.0, k)
	_alarm = lerpf(_alarm, 1.0 if rule.contested() else 0.0, k)
	_flash = maxf(_flash - delta * 1.6, 0.0)
	for m in _mats:
		m.set_shader_parameter("tint", _tint)
		m.set_shader_parameter("tint2", _tint2)
		m.set_shader_parameter("fill", rule.cap)
		m.set_shader_parameter("owned", _owned)
		m.set_shader_parameter("alarm", _alarm)
		m.set_shader_parameter("flash", _flash)
