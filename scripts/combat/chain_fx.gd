class_name ChainFx
extends MultiMeshInstance3D
## 사슬낫의 사슬: 손에서 쇠뭉치가 날아가 닿았다가 다시 감겨 돌아온다. 보이기만 한다 (판정은 동작 표대로).
## 사슬 고리 수백 개를 MultiMesh 하나로 그린다 (웹 버전의 물체 수 제한 때문에).
##   ChainFx.shoot(world, 손 노드, 끝 (Vector3 또는 Node3D), 나가는 시간, 머무는 시간, 돌아오는 시간)

const LINK := 0.03            # 고리 하나의 길이 (m)
const MAX_LINKS := 420
const SAG := 0.06             # 날아가는 동안 살짝 처지는 정도 (거리 배율)

var from_node: Node3D
var end_point := Vector3.ZERO
var end_node: Node3D           # 상대에게 감기면 상대를 따라간다
var t_out := 0.12
var t_hold := 0.05
var t_back := 0.2

var _t := 0.0
var _weight: Node3D


static func shoot(world: Node, from: Node3D, to: Variant, out_time: float, hold_time: float, back_time: float) -> ChainFx:
	var c := ChainFx.new()
	c.from_node = from
	if to is Node3D:
		c.end_node = to
	else:
		c.end_point = to
	c.t_out = maxf(out_time, 0.03)
	c.t_hold = maxf(hold_time, 0.0)
	c.t_back = maxf(back_time, 0.05)
	world.add_child(c)
	return c


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Weapons.chain_link_mesh()
	mm.instance_count = MAX_LINKS
	mm.visible_instance_count = 0
	multimesh = mm
	material_override = LowPoly.mat(Color(0.7, 0.72, 0.77), 0.3, 0.85)
	_weight = Weapons.build_weight(self, Color(0.85, 0.3, 0.2))
	_weight.top_level = true
	global_transform = Transform3D.IDENTITY
	_draw()


## 지금부터 감아 들인다 (머무는 시간을 끝낸다)
func release() -> void:
	if _t < t_out + t_hold:
		t_hold = maxf(_t - t_out, 0.0)


## 끝을 상대 몸에 붙인다 (맞았을 때)
func latch(n: Node3D) -> void:
	end_node = n


func _end() -> Vector3:
	if is_instance_valid(end_node):
		return end_node.global_position + Vector3.UP * 1.15
	return end_point


func _process(delta: float) -> void:
	_t += delta
	if _t >= t_out + t_hold + t_back or not is_instance_valid(from_node):
		queue_free()
		return
	_draw()


func _draw() -> void:
	if not is_instance_valid(from_node):
		return
	var a := from_node.global_position
	var full := _end()
	var k := 1.0
	if _t < t_out:
		k = ease(_t / t_out, 0.6)
	elif _t > t_out + t_hold:
		k = 1.0 - ease((_t - t_out - t_hold) / t_back, 1.8)
	var b := a.lerp(full, k)
	var d := b - a
	var l := d.length()
	if l < 0.02:
		multimesh.visible_instance_count = 0
		_weight.visible = false
		return
	_weight.visible = true
	var n := clampi(int(l / LINK), 1, MAX_LINKS)
	var dir := d / maxf(l, 0.001)
	var up := Vector3.UP if absf(dir.y) < 0.97 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up) * Basis.from_euler(Vector3(PI * 0.5, 0, 0))   # 고리 긴 쪽(Y)을 사슬 방향으로
	var twist := Basis(dir, PI * 0.5)
	var sag := l * SAG * (1.0 if _t < t_out else 0.4)
	for i in n:
		var f := (float(i) + 0.5) / float(n)
		var p := a + d * f + Vector3.DOWN * sag * 4.0 * f * (1.0 - f)
		multimesh.set_instance_transform(i, Transform3D(twist * basis if i % 2 == 1 else basis, p))
	multimesh.visible_instance_count = n
	_weight.global_transform = Transform3D(basis, b)
