class_name Updraft
extends Node3D
## 바람 기둥: 들어서면 몸이 두둥실 떠올라 top 높이 근처에서 맴돈다. 바람 발판(LaunchPad)과 달리
## 정해진 곳으로 날려 보내지 않고, 떠 있는 동안 방향키로 마음대로 건너간다 (지붕, 떠다니는 돌판, 하늘 고리, 내려찍기).
## AI 는 길찾기에서 이 자리를 피한다 (Arena._obstacles).

const RADIUS := 1.6
const RISE := 7.0            # 오르는 빠르기 (m/s)
const LIFT := 16.0           # 중력을 이기고 더하는 힘 (m/s²)

var top := 10.0
var fighters: Array = []
var skip: Array = []         # 지금은 띄우지 않을 몸 (이무기 등에 탄 사람)
var _rings: Array[MeshInstance3D] = []
var _streaks: Node3D
var _t := 0.0


func setup(center: Vector3, top_y: float, mats: Dictionary) -> void:
	position = center
	top = top_y
	var vent := MeshInstance3D.new()
	vent.mesh = RuinKit.mesh("wind_vent", mats)
	add_child(vent)
	var col := ArenaDeco.gust_color(mats)
	# 솟구치는 바람 고리 (위로 올라가며 사라짐)
	for k in 4:
		var g := MeshInstance3D.new()
		var m := TorusMesh.new()
		m.inner_radius = RADIUS * 0.82
		m.outer_radius = RADIUS * 0.9
		m.rings = 16
		m.ring_segments = 4
		g.mesh = m
		g.material_override = _wind_mat(col)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		_rings.append(g)
	# 감아 오르는 바람 줄기 셋 (천천히 돈다)
	_streaks = Node3D.new()
	add_child(_streaks)
	var st := ImmediateMesh.new()   # 줄기 셋을 한 번에 그린다
	st.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 3:
		var n := 40
		var prev: Array = []
		for i in n + 1:
			var t := float(i) / n
			var a := TAU * (s / 3.0) + t * TAU * 1.6
			var r := RADIUS * (0.55 + 0.25 * t)
			var y := 0.3 + t * (top - 0.6)
			var w := 0.08 + 0.1 * sin(t * PI)
			var c := Vector3(cos(a) * r, y, sin(a) * r)
			var cur := [c + Vector3.UP * w, c - Vector3.UP * w, Color(1, 1, 1, sin(t * PI) * 0.5)]
			if not prev.is_empty():
				for v in [[prev[0], prev[2]], [prev[1], prev[2]], [cur[0], cur[2]], [prev[1], prev[2]], [cur[1], cur[2]], [cur[0], cur[2]]]:
					st.surface_set_color(v[1])
					st.surface_add_vertex(v[0])
			prev = cur
	st.surface_end()
	var smi := MeshInstance3D.new()
	smi.mesh = st
	var sm := _wind_mat(col)
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(col.r, col.g, col.b, 1.0)
	smi.material_override = sm
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.add_child(smi)


func _wind_mat(col: Color) -> StandardMaterial3D:
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.albedo_color = col
	return gm


func _process(delta: float) -> void:
	_t += delta
	for k in _rings.size():
		var g := _rings[k]
		var f := fmod(_t * 0.45 + k / float(_rings.size()), 1.0)
		g.position.y = 0.2 + f * (top - 0.5)
		var s := 1.0 - f * 0.2
		g.scale = Vector3(s, 1, s)
		(g.material_override as StandardMaterial3D).albedo_color.a = 0.4 * sin(f * PI)
	_streaks.rotation.y = _t * 1.3


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var base := global_position.y
	for f in fighters:
		if not is_instance_valid(f) or skip.has(f):
			continue
		var body := f as CharacterBody3D
		if bool(body.get("dead")):
			continue
		var p := body.global_position
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() > RADIUS:
			continue
		var h := p.y - base
		if h < -0.5 or h > top + 1.5:
			continue
		# 위로 갈수록 바람이 약해져 top 근처에서 맴돈다
		var want := RISE * clampf((top - h) / 2.5, -0.4, 1.0)
		var g: float = float(body.get("_gravity")) if body.get("_gravity") != null else 20.0
		if body.velocity.y < want:
			body.velocity.y = minf(body.velocity.y + (g + LIFT) * delta, want)
		var vk = body.get("vkit")
		if vk != null and vk.has_method("reset_fall"):
			vk.reset_fall()
