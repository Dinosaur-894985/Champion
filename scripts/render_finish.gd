class_name RenderFinish
extends RefCounted
## 화면 마감 (Godot 4.7): 맵별 색보정과 얇은 외곽선.
## - 색보정: 그늘과 밝은 곳에 맵마다 다른 빛깔을 아주 조금 입힌다 (영화 색보정처럼).
##   작은 3D 색표(17×17×17) 한 장을 화면 끝에서 한 번 읽기만 해서 거의 공짜다.
## - 외곽선: 화면 전체를 한 번 훑어 가장자리를 그 색의 진한 색으로 칠한다 (scripts/shaders/outline.gdshader).
##   화질 '보통' 이상 + 설정에서 켰을 때만. 웹(호환 렌더러)은 깊이·면 방향 그림을 못 읽어서 안 쓴다.

const OUTLINE_SHADER := preload("res://scripts/shaders/outline.gdshader")
const LUT_SIZE := 17
## 모든 맵 공통 색감 (그림체 통일): 중간색 진하게, 그늘 바닥 살짝 들기
const STYLE_MID_SAT := 0.12
const STYLE_LIFT := 0.025


## 색보정 표. lo: 그늘에 더할 빛깔, hi: 밝은 곳에 더할 빛깔 (각 성분 -0.1~0.1 정도)
static func grade_lut(lo: Color, hi: Color) -> ImageTexture3D:
	var images: Array[Image] = []
	var n := LUT_SIZE
	for b in n:
		var img := Image.create(n, n, false, Image.FORMAT_RGB8)
		for g in n:
			for r in n:
				var c := Vector3(r, g, b) / float(n - 1)
				var lum := c.dot(Vector3(0.2126, 0.7152, 0.0722))
				var w_lo := pow(1.0 - lum, 2.0)
				var w_hi := pow(lum, 2.0)
				var o := c + Vector3(lo.r, lo.g, lo.b) * w_lo + Vector3(hi.r, hi.g, hi.b) * w_hi
				# 우리 그림체 (모든 맵 공통): 중간 밝기 색을 조금 더 진하게 → 물감으로 칠한 듯 맑은 색
				var sat := 1.0 + STYLE_MID_SAT * 4.0 * lum * (1.0 - lum)
				o = Vector3.ONE * lum + (o - Vector3.ONE * lum) * sat
				# 밝기는 그대로 두고 빛깔만 바꾼다
				o += Vector3.ONE * (lum - o.dot(Vector3(0.2126, 0.7152, 0.0722)))
				# 아주 어두운 그늘을 살짝 들어 올린다 (새까맣게 뭉개지지 않고 그늘 속 모양이 보이게)
				o = Vector3.ONE * STYLE_LIFT + o * (1.0 - STYLE_LIFT)
				img.set_pixel(r, g, Color(clampf(o.x, 0.0, 1.0), clampf(o.y, 0.0, 1.0), clampf(o.z, 0.0, 1.0)))
		images.append(img)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, n, n, n, false, images)
	return tex


## 외곽선을 그리는 판 (화면 전체를 덮는다, 카메라가 어디 있든)
static func make_outline() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = OUTLINE_SHADER
	m.render_priority = -100   # 반투명한 것 중 가장 먼저: 빛 자취·불꽃은 선 위에 그려진다
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Outline"
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)   # 화면 밖이라고 빼먹지 않게
	mi.set_meta("no_merge", true)
	return mi
