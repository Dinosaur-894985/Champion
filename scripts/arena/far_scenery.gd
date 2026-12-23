class_name FarScenery
extends RefCounted
## 아주 먼 풍경: 경기장을 빙 두른 띠 몇 겹에 산맥·섬·도시 윤곽을 그린다 (scripts/shaders/far_ridge.gdshader).
## 띠 하나가 한 번 그리기라 가볍고, 가까운 풍경(_build_backdrop) 뒤에서 깊이감을 더한다.
## 멀수록 지평선 색에 더 묻히게 해서 공기 원근을 낸다.

const SHADER := preload("res://scripts/shaders/far_ridge.gdshader")
const BOTTOM := -150.0
const TOP := 330.0

## 맵 테마마다 띠: [반지름(m), 모양, 한 바퀴 반복, 밑 높이(m), 봉우리 높이(m), 색, 안개 정도, (눈 덮임)]
## 모양: 0 산맥, 1 언덕, 2 도시, 3 떠 있는 섬, 4 탁자 바위
const LAYERS := {
	"sky": [[1050.0, 1, 5.0, -10.0, 70.0, Color(0.96, 0.82, 0.76), 0.55],
		[900.0, 3, 5.0, 80.0, 150.0, Color(0.70, 0.62, 0.70), 0.50, 0.8],
		[700.0, 3, 3.0, 50.0, 140.0, Color(0.62, 0.54, 0.58), 0.32, 0.8]],
	"garden": [[1100.0, 0, 4.0, -10.0, 210.0, Color(0.66, 0.50, 0.66), 0.48],
		[760.0, 0, 6.0, -10.0, 130.0, Color(0.46, 0.34, 0.52), 0.28]],
	"snow": [[1100.0, 0, 3.0, -10.0, 270.0, Color(0.58, 0.66, 0.82), 0.42, 0.45],
		[760.0, 0, 5.0, -10.0, 170.0, Color(0.44, 0.50, 0.68), 0.24, 0.5]],
	"city": [[1150.0, 1, 3.0, -10.0, 150.0, Color(0.52, 0.64, 0.78), 0.50],
		[820.0, 2, 1.0, -10.0, 110.0, Color(0.38, 0.48, 0.62), 0.22]],
	"rail": [[1100.0, 0, 4.0, -20.0, 170.0, Color(0.50, 0.64, 0.80), 0.50, 0.35],
		[760.0, 1, 5.0, -20.0, 80.0, Color(0.38, 0.56, 0.44), 0.30]],
	"train": [[1100.0, 1, 4.0, -10.0, 120.0, Color(0.80, 0.56, 0.46), 0.48],
		[740.0, 4, 6.0, -10.0, 110.0, Color(0.70, 0.40, 0.30), 0.28]],
}


static func build(parent: Node3D, theme: String) -> void:
	if not LAYERS.has(theme):
		return
	var e: Dictionary = Arena.ENV.get(theme, Arena.ENV.sky)
	var sr: Vector3 = e.sun_rot
	var sun := Basis.from_euler(Vector3(deg_to_rad(sr.x), deg_to_rad(sr.y), deg_to_rad(sr.z))).z
	var holder := Node3D.new()
	holder.name = "FarScenery"
	parent.add_child(holder)
	var i := 0
	for l in LAYERS[theme]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = l[0]
		mesh.bottom_radius = l[0]
		mesh.height = TOP - BOTTOM
		mesh.radial_segments = 128
		mesh.rings = 1
		mesh.cap_top = false
		mesh.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("noise_tex", RenderStyle.cloud_texture())
		m.set_shader_parameter("style", int(l[1]))
		m.set_shader_parameter("repeat_count", float(l[2]))
		m.set_shader_parameter("base_h", (float(l[3]) - BOTTOM) / (TOP - BOTTOM))
		m.set_shader_parameter("amp", float(l[4]) / (TOP - BOTTOM))
		m.set_shader_parameter("seed", 0.17 * i + 0.05)
		m.set_shader_parameter("color", l[5])
		m.set_shader_parameter("haze", e.horizon)
		m.set_shader_parameter("haze_amt", float(l[6]))
		m.set_shader_parameter("sun_dir", sun)
		m.set_shader_parameter("band_bottom", BOTTOM)
		m.set_shader_parameter("band_top", TOP)
		if l.size() > 7:
			m.set_shader_parameter("cap", float(l[7]))
			# 눈 (산맥) 또는 풀빛 (떠 있는 섬)
			var cap_col := Color(0.62, 0.80, 0.52) if int(l[1]) == 3 else Color(0.95, 0.97, 1.0)
			m.set_shader_parameter("cap_color", cap_col.lerp(e.horizon, float(l[6]) * 0.5))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, (TOP + BOTTOM) * 0.5, 0)
		mi.rotation.y = 0.9 * i
		mi.set_meta("no_merge", true)
		mi.extra_cull_margin = 50.0
		holder.add_child(mi)
		i += 1
