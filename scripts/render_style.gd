class_name RenderStyle
extends RefCounted
## 게임 전체의 '그림 느낌': 재질 마무리, 하늘, 빛.
## - 재질: 테두리 빛(뒤에서 오는 빛이 몸 가장자리를 밝힘)과, 거친 면에 아주 옅은 얼룩 무늬
##   (평평한 색 판이 플라스틱처럼 보이지 않게). 화질 '낮음'에선 무늬를 뺀다.
## - 하늘: 위아래 색 띠 + 해와 그 둘레 빛 + 구름 (구름은 미리 만든 무늬 한 장을 읽기만 해서 가볍다)
## - 빛: 해(그림자) + 반대편에서 오는 약한 푸른 빛(그늘 쪽 윤곽을 살린다)

const SKY_SHADER := preload("res://scripts/shaders/sky.gdshader")

static var _detail: Texture2D
static var _clouds: Texture2D


## LowPoly.mat 이 만든 재질에 마무리를 더한다
static func finish(m: StandardMaterial3D) -> StandardMaterial3D:
	m.rim_enabled = true
	m.rim = 0.28 if m.metallic < 0.5 else 0.12
	m.rim_tint = 0.6
	if m.roughness >= 0.7 and m.metallic < 0.3 and _detail_on():
		m.detail_enabled = true
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		m.detail_albedo = detail_texture()
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 2.0
		m.uv1_scale = Vector3(0.18, 0.18, 0.18)
	return m


## 표면 무늬 (돌 블록, 바위 결, 대리석, 나무 판, 금속 판). 그림은 tools/make_surfaces.py 가 만든 오리지널.
## 흑백 얼룩을 색에 곱하고 법선 그림으로 홈·결이 빛에 보이게 한다. 무늬 좌표 없이 세 방향에서 비춰 입힌다
## (triplanar: 합친 조각에도 그대로 쓰인다). tile: 무늬 한 장이 덮는 길이(m). 화질 '낮음'에선 안 씀.
const SURFACE_TILE := {"stone": 2.4, "rock": 4.0, "marble": 4.0, "wood": 2.2, "metal": 3.0, "bronze": 1.8}
const SURFACE_BUMP := {"stone": 0.9, "rock": 1.0, "marble": 0.5, "wood": 0.6, "metal": 0.7, "bronze": 0.6}
static var _surf := {}
static func surface(m: StandardMaterial3D, kind: String, tile := 0.0) -> StandardMaterial3D:
	if not _detail_on() or not SURFACE_TILE.has(kind):
		return m
	if not _surf.has(kind):
		_surf[kind] = [load("res://assets/surfaces/%s_a.png" % kind), load("res://assets/surfaces/%s_n.png" % kind)]
	var t: Array = _surf[kind]
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = t[0]
	m.normal_enabled = true
	m.normal_texture = t[1]
	m.normal_scale = SURFACE_BUMP[kind]
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	var s := 1.0 / (tile if tile > 0.0 else float(SURFACE_TILE[kind]))
	m.uv1_scale = Vector3(s, s, s)
	return m


static func _detail_on() -> bool:
	GameSettings.ensure_loaded()
	return GameSettings.quality != "low"


## 옅은 얼룩: 0.91~1.0 사이 회색 (곱하면 아주 조금 어두운 곳이 생긴다)
static func detail_texture() -> Texture2D:
	if _detail == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.02
		n.fractal_octaves = 3
		n.seed = 7
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.91, 0.91, 0.91))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		var t := NoiseTexture2D.new()
		t.width = 128
		t.height = 128
		t.seamless = true
		t.noise = n
		t.color_ramp = ramp
		t.generate_mipmaps = true
		_detail = t
	return _detail


static func cloud_texture() -> Texture2D:
	if _clouds == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.012
		n.fractal_octaves = 5
		n.fractal_gain = 0.5
		n.seed = 11
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.noise = n
		t.generate_mipmaps = true
		_clouds = t
	return _clouds


## 하늘 재질. e: Arena.ENV 한 칸 (top, horizon, ground_h, ground_b) + 구름 양
static func make_sky(e: Dictionary, cloud_cover := 0.45) -> Sky:
	var m := ShaderMaterial.new()
	m.shader = SKY_SHADER
	m.set_shader_parameter("top_color", e.top)
	m.set_shader_parameter("horizon_color", e.horizon)
	m.set_shader_parameter("ground_horizon", e.ground_h)
	m.set_shader_parameter("ground_color", e.ground_b)
	m.set_shader_parameter("cloud_tex", cloud_texture())
	m.set_shader_parameter("cloud_cover", cloud_cover)
	m.set_shader_parameter("cloud_color", e.get("cloud", Color(1.0, 0.99, 0.97)))
	m.set_shader_parameter("cloud_shade", e.get("cloud_shade", Color(0.78, 0.82, 0.92)))
	var sky := Sky.new()
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128   # 주변 빛 계산용은 작게 (어차피 흐릿하게 쓴다)
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	return sky


## 그늘 쪽 윤곽을 살리는 반대편 빛 (그림자 없음, 하늘에는 안 그려짐)
static func make_fill(sun_rot: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, sun_rot.y + 180.0, 0.0)
	fill.light_color = color
	fill.light_energy = energy
	fill.light_specular = 0.25
	fill.shadow_enabled = false
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	return fill


## 맵별 색보정 표 (Arena.ENV 의 grade_lo/grade_hi, 없으면 기본: 그늘 살짝 푸르게, 밝은 곳 살짝 따뜻하게)
static var _grades := {}
static func grade(theme: String, e: Dictionary) -> Texture3D:
	if not _grades.has(theme):
		_grades[theme] = RenderFinish.grade_lut(e.get("grade_lo", Color(-0.02, 0.0, 0.04)), e.get("grade_hi", Color(0.03, 0.015, -0.02)))
	return _grades[theme]
