class_name UiStyle
extends RefCounted
## 모든 화면이 함께 쓰는 모양 규칙: 글꼴, 색, 버튼·막대·칸 모양, 버튼 움직임.
## HUD 맨 아래 Control 에 make_theme() 를 붙이면 그 밑의 모든 화면(메뉴, 캐릭터 만들기, 설정,
## 튜토리얼 안내판)이 같은 모양이 된다. 버튼은 attach_animations() 가 마우스를 올리면
## 살짝 커지고, 누르면 눌리게 만든다.

## 글꼴 (둘 다 SIL Open Font License, fonts/ 폴더에 사용 허가 글이 있다)
## - Pretendard: 본문·버튼. 굵기를 바꿀 수 있는 글꼴 하나로 여러 굵기를 쓴다
## - Black Han Sans: 제목, 큰 숫자, "승리!" 같은 큰 글자
const _PRETENDARD := preload("res://fonts/PretendardVariable.woff2")
const _DISPLAY := preload("res://fonts/BlackHanSans-Regular.ttf")

## 색 (처음 화면, 경기장과 같은 색)
const NAVY := Color(0.19, 0.23, 0.36)
const NAVY_DEEP := Color(0.06, 0.08, 0.14)
const INK := Color(0.10, 0.12, 0.20)
const CORAL := Color(0.86, 0.38, 0.30)
const GOLD := Color(0.98, 0.78, 0.32)
const TEAL := Color(0.16, 0.62, 0.66)
const SKY := Color(0.55, 0.82, 1.0)
const TEXT := Color(0.97, 0.97, 1.0)
const TEXT_DIM := Color(0.80, 0.84, 0.94, 0.72)
## 체력 색: 나(청록), 상대(산호)
const ME := Color(0.30, 0.86, 0.80)
const FOE := Color(0.96, 0.36, 0.30)
## 먹선 색: 캐릭터·맵 외곽선(outline.gdshader 의 ink)과 같은 짙은 남색 → HUD 테두리도 같은 그림체
const INK_LINE := Color(0.07, 0.08, 0.18)

## 버튼이 기울어진 정도 (오른쪽 위로 비스듬한 판)
const SKEW := 0.16

static var _fonts := {}


## 굵기(100~900)별 본문 글꼴
static func body(weight := 600) -> Font:
	if not _fonts.has(weight):
		var f := FontVariation.new()
		f.base_font = _PRETENDARD
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]


static func display() -> Font:
	return _DISPLAY


## 판 모양 하나 (모서리, 테두리, 그림자)
static func panel_box(bg: Color, border := Color(0, 0, 0, 0), border_w := 0, radius := 6, margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	return sb


## 비스듬한 버튼 판. accent: 왼쪽 굵은 띠 색
static func button_box(bg: Color, accent: Color, accent_w := 4, skew := SKEW) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.skew = Vector2(skew, 0)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.border_color = accent
	sb.border_width_left = accent_w
	sb.border_width_bottom = 1 if accent_w > 0 else 0
	# 셀 그림체: 흐린 그림자 대신 먹색 판이 오른쪽 아래로 또렷하게 한 겹
	sb.shadow_color = Color(INK_LINE, 0.6)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(3, 4)
	sb.anti_aliasing = true
	return sb


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body(600)
	t.default_font_size = 16

	# 글자: 밝은 경기장 위에서도 읽히게 얇은 그림자 테두리
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0.02, 0.03, 0.08, 0.8))
	t.set_constant("outline_size", "Label", 4)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))

	# 버튼: 남색 판 + 청록 띠 → 올리면 밝아지고 금색 띠 → 고른 것(눌린 칸)은 산호색
	t.set_font("font", "Button", body(750))
	t.set_stylebox("normal", "Button", button_box(Color(NAVY, 0.92), Color(TEAL, 0.9)))
	t.set_stylebox("hover", "Button", button_box(NAVY.lightened(0.16), GOLD, 6))
	t.set_stylebox("pressed", "Button", button_box(CORAL.darkened(0.08), GOLD, 6))
	t.set_stylebox("hover_pressed", "Button", button_box(CORAL.lightened(0.06), GOLD, 6))
	t.set_stylebox("disabled", "Button", button_box(Color(INK, 0.6), Color(1, 1, 1, 0.12), 2))
	var focus := button_box(Color(0, 0, 0, 0), GOLD, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.shadow_size = 0
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.35))
	t.set_constant("outline_size", "Button", 2)

	# 중요한 버튼 ("계속하기", "다시 대결"): 산호색 판 + 금색 띠
	t.add_type("PrimaryButton")
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", button_box(CORAL, GOLD, 6))
	t.set_stylebox("hover", "PrimaryButton", button_box(CORAL.lightened(0.14), Color(1, 0.9, 0.6), 8))
	t.set_stylebox("pressed", "PrimaryButton", button_box(CORAL.darkened(0.18), GOLD, 6))
	t.set_stylebox("hover_pressed", "PrimaryButton", button_box(CORAL.darkened(0.1), GOLD, 6))

	# 막대 (설정의 감도 등은 HSlider, 전적 막대는 ProgressBar)
	t.set_stylebox("background", "ProgressBar", panel_box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 0, 3, 0))
	t.set_stylebox("fill", "ProgressBar", panel_box(GOLD, Color(0, 0, 0, 0), 0, 3, 0))
	var slider := panel_box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 0, 3, 0)
	slider.content_margin_top = 3
	slider.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider)
	var area := panel_box(TEAL, Color(0, 0, 0, 0), 0, 3, 0)
	area.content_margin_top = 3
	area.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	t.set_icon("grabber", "HSlider", _knob(GOLD, 9))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color(1, 0.92, 0.7), 10))

	# 글자 넣는 칸 (캐릭터 이름)
	t.set_stylebox("normal", "LineEdit", panel_box(Color(INK, 0.9), Color(1, 1, 1, 0.18), 1, 4, 8))
	t.set_stylebox("focus", "LineEdit", panel_box(Color(0, 0, 0, 0), GOLD, 2, 4, 8))
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("selection_color", "LineEdit", Color(TEAL, 0.5))

	# 판, 말풍선, 펼치는 목록
	t.set_stylebox("panel", "PanelContainer", panel_box(Color(NAVY_DEEP, 0.72), Color(1, 1, 1, 0.08), 1, 8, 16))
	t.set_stylebox("panel", "Panel", panel_box(Color(NAVY_DEEP, 0.72), Color(1, 1, 1, 0.08), 1, 8, 0))
	t.set_stylebox("panel", "TooltipPanel", panel_box(Color(NAVY_DEEP, 0.95), Color(GOLD, 0.6), 1, 4, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "PopupMenu", panel_box(Color(NAVY_DEEP, 0.97), Color(1, 1, 1, 0.12), 1, 6, 6))
	t.set_stylebox("hover", "PopupMenu", panel_box(Color(TEAL, 0.5), Color(0, 0, 0, 0), 0, 3, 4))
	t.set_font("font", "PopupMenu", body(650))

	# 스크롤 막대
	var grab := panel_box(Color(1, 1, 1, 0.25), Color(0, 0, 0, 0), 0, 4, 4)
	var grab_hi := panel_box(Color(GOLD, 0.8), Color(0, 0, 0, 0), 0, 4, 4)
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, panel_box(Color(1, 1, 1, 0.05), Color(0, 0, 0, 0), 0, 4, 4))
		t.set_stylebox("grabber", sb, grab)
		t.set_stylebox("grabber_highlight", sb, grab_hi)
		t.set_stylebox("grabber_pressed", sb, grab_hi)
	return t


## 슬라이더 손잡이: 금색 마름모
static func _knob(c: Color, r: int) -> ImageTexture:
	var s := r * 2 + 2
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var mid := s / 2.0
	for y in s:
		for x in s:
			var d := absf(x + 0.5 - mid) + absf(y + 0.5 - mid)
			var a := clampf(r - d + 0.5, 0.0, 1.0)
			var col := c if d < r - 2.0 else c.darkened(0.35)
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)


# ---------------- 버튼 움직임 ----------------

## 장면에 버튼이 생길 때마다 움직임을 붙인다 (한 번만 부르면 됨)
static func attach_animations(tree: SceneTree) -> void:
	if tree.has_meta("ui_anim"):
		return
	tree.set_meta("ui_anim", true)
	tree.node_added.connect(_on_node_added)


static func _on_node_added(n: Node) -> void:
	var b := n as BaseButton
	if b == null or b.has_meta("no_anim"):
		return
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	b.mouse_entered.connect(func(): _bounce(b, 1.045, 0.12))
	b.mouse_exited.connect(func(): _bounce(b, 1.0, 0.16))
	b.button_down.connect(func(): _bounce(b, 0.96, 0.06))
	b.button_up.connect(func(): _bounce(b, 1.045 if b.is_hovered() else 1.0, 0.14))


static func _bounce(b: BaseButton, s: float, t: float) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	b.pivot_offset = b.size / 2.0
	var old: Tween = b.get_meta("ui_tween") if b.has_meta("ui_tween") else null   # 기본값 null 은 없을 때 오류를 낸다
	if old and old.is_valid():
		old.kill()
	var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # 일시정지 메뉴에서도 움직인다
	tw.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))
	tw.tween_property(b, "scale", Vector2(s, s), t)
	b.set_meta("ui_tween", tw)


# ---------------- 아이콘 ----------------

## 선으로 그린 작은 아이콘 (집, 톱니, 되돌리기 등). 크기에 맞춰 그린다.
class Icon extends Control:
	var kind := "home"
	var color := Color.WHITE

	func _init(k := "home", c := Color.WHITE, s := 22.0) -> void:
		kind = k
		color = c
		custom_minimum_size = Vector2(s, s)
		size = Vector2(s, s)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) / 2.0
		var w := maxf(2.0, s * 0.11)
		match kind:
			"home":
				var roof := PackedVector2Array([o + Vector2(0.08, 0.50) * s, o + Vector2(0.5, 0.12) * s, o + Vector2(0.92, 0.50) * s])
				draw_polyline(roof, color, w, true)
				var body := PackedVector2Array([o + Vector2(0.22, 0.42) * s, o + Vector2(0.22, 0.88) * s,
						o + Vector2(0.78, 0.88) * s, o + Vector2(0.78, 0.42) * s])
				draw_polyline(body, color, w, true)
				draw_rect(Rect2(o + Vector2(0.42, 0.60) * s, Vector2(0.16, 0.28) * s), color)
			"gear":
				var c := o + Vector2(s, s) / 2.0
				var pts := PackedVector2Array()
				for i in 32:
					var a := TAU * i / 32.0
					pts.append(c + Vector2(cos(a), sin(a)) * s * (0.48 if (i % 4) < 2 else 0.36))
				draw_colored_polygon(pts, color)
				draw_circle(c, s * 0.16, NAVY_DEEP)
			"retry":
				var c := o + Vector2(s, s) / 2.0
				draw_arc(c, s * 0.34, -PI * 0.15, PI * 1.55, 20, color, w, true)
				var tip := c + Vector2(cos(-PI * 0.15), sin(-PI * 0.15)) * s * 0.34
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.16, -0.12) * s, tip + Vector2(0.14, -0.14) * s,
						tip + Vector2(0.06, 0.16) * s]), color)
			"play":
				draw_colored_polygon(PackedVector2Array([o + Vector2(0.25, 0.15) * s, o + Vector2(0.85, 0.5) * s,
						o + Vector2(0.25, 0.85) * s]), color)
			"sword":
				draw_line(o + Vector2(0.2, 0.8) * s, o + Vector2(0.85, 0.15) * s, color, w * 1.2, true)
				draw_line(o + Vector2(0.12, 0.6) * s, o + Vector2(0.4, 0.88) * s, color, w, true)
			"back":
				draw_polyline(PackedVector2Array([o + Vector2(0.6, 0.18) * s, o + Vector2(0.28, 0.5) * s,
						o + Vector2(0.6, 0.82) * s]), color, w * 1.2, true)


## 아이콘이 붙은 버튼 (글자 왼쪽에 아이콘)
static func icon_button(text: String, icon: String, width := 0, height := 44) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.add_theme_constant_override("h_separation", 10)
	var ic := Icon.new(icon, TEXT, 20.0)
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)   # 글자를 아이콘만큼 오른쪽으로 밀기
	img.fill(Color(0, 0, 0, 0))
	var pad := ImageTexture.create_from_image(img)
	pad.set_size_override(Vector2i(20, 20))
	b.icon = pad
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(ic)
	# 왼쪽 가운데에 붙인다 (판 안쪽 여백만큼 들여서)
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.offset_left = 24
	ic.offset_right = 44
	ic.offset_top = -11
	ic.offset_bottom = 9
	return b
