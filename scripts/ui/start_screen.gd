extends Control
## 처음 화면: 왼쪽에 버튼 줄(살짝 어긋나게), 오른쪽에 내 캐릭터가 크게, 오른쪽 위에 설정 버튼.
## 뒤 배경은 따로 만든 작은 3D 세상(하늘, 떠 있는 섬, 구름, 캐릭터가 선 단상)이다.
## 버튼 자체는 HUD 가 만들어 button_holder 안에 넣는다 (다른 메뉴와 같은 _add_button 을 쓴다).

signal choice(c: String)

## 경기장과 같은 색 (scripts/arena.gd)
const C_NAVY := Color(0.19, 0.23, 0.36)
const C_CORAL := Color(0.86, 0.38, 0.30)
const C_GOLD := Color(0.95, 0.74, 0.30)
const C_TEAL := Color(0.08, 0.42, 0.46)
const C_STONE := Color(0.88, 0.85, 0.79)
const C_STONE2 := Color(0.74, 0.69, 0.62)
const C_ROCK := Color(0.52, 0.46, 0.42)
const C_LEAF := Color(0.36, 0.60, 0.38)

const UPDATE_CARD := preload("res://scripts/ui/update_card.gd")
const LOGO := "res://assets/ui/logo.png"

## 캐릭터가 서는 자리 (화면 오른쪽에 오도록 카메라를 왼쪽으로 비켜 둔다)
const CAM_POS := Vector3(-1.05, 1.25, 4.7)
const CAM_LOOK := Vector3(-1.05, 0.98, 0.0)
## 캐릭터가 보는 쪽: 얼굴은 카메라로, 몸은 살짝 왼쪽(버튼 쪽)으로
const FACE := PI - 0.45

var button_holder: VBoxContainer
var settings_button: Button
var nick_button: Button
var slot_row: HBoxContainer
var group_title: Label      # 열린 묶음 이름 (맨 위에서는 숨김)
var _esc: Label

var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _turn: Node3D
var _rig: BodyRig
var _ring_mat: StandardMaterial3D
var _name: Label
var _summary: Label
var _clouds: Array[Node3D] = []
var _isles: Array = []      # [노드, 처음 높이, 위상]
var _t := 0.0
var _rise := 0.0           # 처음 화면이 막 열렸을 때 1 → 0 (단상이 아래에서 떠오름)
var _logo: Control
var _motes: Control


func _ready() -> void:
	add_to_group("start_screen")   # 업데이트는 처음 화면에서만 게임을 다시 켠다 (GameUpdater)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	_build_world()

	# 왼쪽을 살짝 하얗게 덮어 버튼 글자가 잘 읽히게
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.32, 0.55])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 4
	var shade := TextureRect.new()
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	# 햇빛에 반짝이며 천천히 떠오르는 빛 알갱이 (배경과 버튼 사이)
	_motes = Motes.new()
	_motes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_motes)

	# 왼쪽: 제목 + 버튼 줄
	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 72
	left.offset_right = 600
	left.offset_top = 0
	left.offset_bottom = 0
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	_logo = _make_logo()
	left.add_child(_logo)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 22)
	left.add_child(gap)
	# 버튼 수가 달라도 로고가 오르내리지 않게 버튼 자리 높이는 늘 같게 (처음 하는 사람의 다섯 줄만큼)
	var menu := VBoxContainer.new()
	menu.custom_minimum_size = Vector2(0, 414)
	menu.add_theme_constant_override("separation", 8)
	left.add_child(menu)
	group_title = _label("", 30, Color.WHITE)
	group_title.add_theme_font_override("font", UiStyle.display())
	group_title.add_theme_color_override("font_outline_color", UiStyle.INK_LINE)
	group_title.add_theme_constant_override("outline_size", 9)
	group_title.visible = false
	var indent := StyleBoxEmpty.new()
	indent.content_margin_left = 46
	group_title.add_theme_stylebox_override("normal", indent)
	menu.add_child(group_title)
	button_holder = VBoxContainer.new()
	button_holder.add_theme_constant_override("separation", 12)
	menu.add_child(button_holder)

	# 오른쪽 위: 설정 (Esc 로도 열린다)
	settings_button = Button.new()
	settings_button.text = "설정"
	settings_button.tooltip_text = "감도 · 키 · 화질 · 소리  (Esc)"
	settings_button.custom_minimum_size = Vector2(150, 56)
	settings_button.add_theme_font_size_override("font_size", 20)
	settings_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	style_button(settings_button, "plain", 0.0)
	settings_button.add_theme_constant_override("outline_size", 0)
	settings_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	settings_button.offset_left = -190
	settings_button.offset_right = -40
	settings_button.offset_top = 32
	settings_button.offset_bottom = 88
	settings_button.pressed.connect(func(): choice.emit("settings"))
	settings_button.set_meta("sfx", "ui_click")
	add_child(settings_button)
	# 설정 왼쪽: 내 닉네임 (누르면 바꾸기)
	nick_button = Button.new()
	nick_button.tooltip_text = "닉네임 바꾸기"
	nick_button.custom_minimum_size = Vector2(260, 56)
	nick_button.add_theme_font_size_override("font_size", 20)
	nick_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	style_button(nick_button, "plain", 0.0)
	nick_button.add_theme_constant_override("outline_size", 0)
	nick_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nick_button.offset_left = -470
	nick_button.offset_right = -206
	nick_button.offset_top = 32
	nick_button.offset_bottom = 88
	nick_button.pressed.connect(func(): choice.emit("nickname"))
	nick_button.set_meta("sfx", "ui_click")
	add_child(nick_button)
	var nick_tag := _label("닉네임 · 눌러서 바꾸기", 14, C_NAVY)
	nick_tag.add_theme_constant_override("outline_size", 0)
	nick_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nick_tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nick_tag.offset_left = -470
	nick_tag.offset_right = -206
	nick_tag.offset_top = 92
	nick_tag.offset_bottom = 112
	nick_tag.modulate.a = 0.7
	add_child(nick_tag)
	var gear := Gear.new()
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.position = Vector2(14, 12)
	gear.size = Vector2(32, 32)
	settings_button.add_child(gear)
	var esc := _label("Esc", 14, C_NAVY)
	esc.add_theme_constant_override("outline_size", 0)
	esc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	esc.offset_left = -190
	esc.offset_right = -40
	esc.offset_top = 92
	esc.offset_bottom = 112
	esc.modulate.a = 0.7
	add_child(esc)
	_esc = esc

	# 오른쪽 아래: 내 캐릭터 이름, 요약, 저장 칸 3개
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right.offset_left = -720
	right.offset_right = -40
	right.offset_top = -150
	right.offset_bottom = -30
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 6)
	add_child(right)
	_name = _label("", 38, Color.WHITE)
	_name.add_theme_color_override("font_outline_color", C_NAVY)
	_name.add_theme_constant_override("outline_size", 10)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_name)
	_summary = _label("", 15, C_NAVY)
	_summary.add_theme_constant_override("outline_size", 0)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_summary)
	slot_row = HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 10)
	right.add_child(slot_row)

	# 왼쪽 아래: 버전 번호 (친구와 같은 버전인지 볼 때), 위쪽 가운데: 새 버전 알림 (Windows 앱만)
	var ver := _label(GameUpdater.node.version_text(), 14, C_NAVY)
	ver.add_theme_constant_override("outline_size", 0)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 24
	ver.offset_top = -36
	ver.offset_bottom = -14
	ver.modulate.a = 0.7
	add_child(ver)
	var card := UPDATE_CARD.new()
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.offset_left = 620
	card.offset_right = 1100
	card.offset_top = 32
	add_child(card)


## 열린 묶음 이름 ("" = 맨 위). 묶음 안에서 Esc 는 '뒤로'라서 설정 아래 Esc 표시는 숨긴다
func set_group(title: String) -> void:
	group_title.text = title
	group_title.visible = title != ""
	_esc.visible = title == ""


## 오른쪽 위 닉네임 버튼 글자
func set_nick(n: String) -> void:
	nick_button.text = n


## 내 캐릭터를 세운다 (처음 화면을 열 때마다)
func show_build(b: CharacterBuild, slots: Array, active: int) -> void:
	_name.text = b.name if b else ""
	_summary.text = b.summary() if b else ""
	for c in slot_row.get_children():
		c.queue_free()
	for i in slots.size():
		var s: CharacterBuild = slots[i]
		var btn := Button.new()
		# 처음 켠 사람: 지금 칸이 비어 있어도 기본 캐릭터로 싸우므로 그 이름을 보여 준다 (위 이름과 맞게)
		btn.text = s.name if s else (b.name if i == active and b else "+ 새로 만들기")
		btn.custom_minimum_size = Vector2(150, 42)
		btn.add_theme_font_size_override("font_size", 16)
		style_button(btn, "primary" if i == active else ("ghost" if s == null else "plain"), 0.18)
		btn.tooltip_text = "이 캐릭터로 바꾸기" if s else "이 칸에 새 캐릭터 만들기"
		var c := "slot_%d" % i
		btn.pressed.connect(func(): choice.emit(c))
		btn.set_meta("sfx", "ui_click")
		slot_row.add_child(btn)
	if b == null:
		return
	if _rig:
		_rig.queue_free()
	_rig = BodyRig.new()
	_rig.build = b.duplicate_build()
	_rig.weapon = b.weapon
	_turn.add_child(_rig)
	_rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
	if _ring_mat:
		var col: Color = CharacterBuild.COLORS[clampi(b.color, 0, CharacterBuild.COLORS.size() - 1)][1]
		_ring_mat.albedo_color = col
		_ring_mat.emission = col
	queue_redraw()


## 버튼 줄을 활 모양으로 살짝 어긋나게 (가운데 버튼이 가장 오른쪽으로)
func stagger(box: Node) -> void:
	var rows := box.get_children().filter(func(n): return not n.is_queued_for_deletion())
	var n := rows.size()
	for i in n:
		var m := rows[i] as MarginContainer
		if m:
			m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			m.add_theme_constant_override("margin_left", int(round(46.0 * sin(PI * (i + 0.5) / n))))


## 처음 화면 큰 버튼: 이름 아래에 작은 설명 한 줄 (설명이 없으면 낮은 버튼)
static func make_button(text: String, desc: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(400, 54 if desc == "" else 78)
	b.add_theme_font_size_override("font_size", 21 if desc == "" else 25)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	style_button(b, "primary" if primary else "plain")
	if desc == "":
		return b
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.get_theme_stylebox(s).content_margin_bottom = 30   # 이름을 위로 올려 설명 자리를 비운다
	var l := Label.new()
	l.text = desc
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 16)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_left = 28
	l.offset_top = -34
	l.offset_bottom = -10
	b.add_child(l)
	var paint := func(hovered: bool):   # 금색으로 밝아질 땐 글자도 남색으로
		l.add_theme_color_override("font_color", C_NAVY if hovered and not primary else Color(1, 1, 1, 0.85))
	paint.call(false)
	b.mouse_entered.connect(paint.bind(true))
	b.mouse_exited.connect(paint.bind(false))
	return b


## 처음 화면 버튼 모양: 비스듬한 판. kind: primary(산호색) / plain(남색) / ghost(빈 칸)
static func style_button(b: Button, kind: String, skew := 0.22) -> void:
	var base: Color = {"primary": C_CORAL, "plain": Color(C_NAVY, 0.9), "ghost": Color(1, 1, 1, 0.35)}[kind]
	var hover: Color = C_GOLD if kind != "primary" else C_CORAL.lightened(0.15)
	var text: Color = C_NAVY if kind == "ghost" else Color.WHITE
	for s in [["normal", base], ["hover", hover], ["pressed", base.darkened(0.2)], ["focus", Color(0, 0, 0, 0)],
			["hover_pressed", hover.darkened(0.1)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = s[1]
		sb.skew = Vector2(skew, 0)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 28
		sb.content_margin_right = 22
		if s[0] == "focus":
			sb.draw_center = false
			sb.border_color = C_GOLD
			sb.set_border_width_all(3)
		elif kind != "ghost":
			sb.border_color = C_GOLD if kind == "primary" else C_TEAL.lightened(0.2)
			sb.border_width_left = 6
			sb.shadow_color = Color(UiStyle.INK_LINE, 0.55)
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(4, 5)
		b.add_theme_stylebox_override(s[0], sb)
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", C_NAVY if kind != "primary" else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", text)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _rig and is_instance_valid(_rig):
		_rig.animate(delta, Vector3.ZERO)
	# 캐릭터는 버튼 쪽을 보며 천천히 몸을 틀고, 카메라는 아주 조금 떠다닌다
	_turn.rotation.y = FACE + sin(_t * 0.5) * 0.22
	_rise = maxf(_rise - delta * 2.4, 0.0)
	var r := _rise * _rise * (3.0 - 2.0 * _rise)
	_cam.position = CAM_POS + Vector3(sin(_t * 0.23) * 0.12, sin(_t * 0.31) * 0.05 + r * 0.9, r * 1.2)
	_cam.look_at(CAM_LOOK)
	for c in _clouds:
		c.position.x += delta * float(c.get_meta("speed"))
		if c.position.x > 40.0:
			c.position.x = -40.0
	for it in _isles:
		(it[0] as Node3D).position.y = it[1] + sin(_t * 0.6 + it[2]) * 0.18


# ---------------- 배경 3D ----------------

func _build_world() -> void:
	# 경기장 A(하늘 유적)와 같은 하늘·색 처리 (scripts/main.gd 의 경기장 환경을 줄인 것)
	var e: Dictionary = Arena.ENV.sky
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = RenderStyle.make_sky(e, float(e.get("clouds", 0.45)))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = e.ambient
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(e.get("exposure", 0.84))
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = e.fog
	env.fog_density = 0.004
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = e.saturation
	env.adjustment_contrast = float(e.get("contrast", 1.06))
	env.adjustment_color_correction = RenderStyle.grade("sky", e)
	var compat: bool = RenderingServer.get_rendering_device() == null
	if not compat:
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = float(e.get("exposure", 0.84)) * 1.45
		env.tonemap_agx_white = 12.0
		env.tonemap_agx_contrast = 1.45
		env.adjustment_saturation = float(e.saturation) * 1.3
	else:
		env.tonemap_exposure = float(e.get("exposure_web", 0.6))
		env.ambient_light_energy = 0.4
		env.glow_intensity = 0.35
		env.adjustment_saturation = float(e.saturation) * 1.08
		env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = e.sun
	sun.light_energy = (0.85 if compat else 1.45) * float(e.sun_energy)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 14.0
	_world.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 160, 0)
	rim.light_color = Color(0.70, 0.85, 1.0)
	rim.light_energy = 0.5
	_world.add_child(rim)

	_cam = Camera3D.new()
	_cam.fov = 40
	_cam.position = CAM_POS
	_world.add_child(_cam)
	_cam.look_at(CAM_LOOK)

	# 캐릭터가 서는 떠 있는 단상: 돌판 + 내 색 고리 + 풀 섬 + 아래 바위
	var stage := Node3D.new()
	_world.add_child(stage)
	LowPoly.part(stage, LowPoly.cyl(1.25, 1.32, 0.22, 24), RenderStyle.surface(LowPoly.mat(C_STONE), "marble"), Vector3(0, -0.11, 0))
	_ring_mat = LowPoly.mat(C_CORAL, 0.6)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = C_CORAL
	_ring_mat.emission_energy_multiplier = 0.35
	LowPoly.part(stage, LowPoly.cyl(1.36, 1.36, 0.06, 24), _ring_mat, Vector3(0, -0.2, 0))
	LowPoly.part(stage, LowPoly.cyl(1.9, 2.0, 0.3, 9), LowPoly.mat(C_LEAF), Vector3(0, -0.38, 0), Vector3.ZERO, 0.05, 3)
	LowPoly.part(stage, LowPoly.cyl(1.95, 0.35, 2.4, 9, 3), _rock_mat(), Vector3(0, -1.73, 0), Vector3.ZERO, 0.18, 7)
	_tree(stage, Vector3(1.25, -0.23, -0.9), 0.85)
	# 단상 둘레 바위·덤불·꽃 (경기장과 같은 진짜 모델)
	var rocks := [["rock_2", Vector3(-1.55, -0.24, 0.3), 0.32], ["rock_4", Vector3(1.55, -0.24, 0.5), 0.26], ["rock_1", Vector3(-0.9, -0.24, -1.4), 0.4]]
	for r in rocks:
		Nature.place(stage, r[0], {"rock": C_STONE2}, r[1], r[1].x, Nature.scale_to(r[0], r[2]))
	Nature.place(stage, "bush_flowers_1", {"leaves": C_LEAF}, Vector3(-1.45, -0.24, -0.7), 0.6, Nature.scale_to("bush_flowers_1", 0.45))
	Nature.place(stage, "bush_2", {"leaves": C_LEAF.darkened(0.05)}, Vector3(1.7, -0.24, -0.3), 1.9, Nature.scale_to("bush_2", 0.4))
	_turn = Node3D.new()
	_turn.rotation.y = FACE
	_world.add_child(_turn)

	# 멀리 떠 있는 섬들 (경기장 쪽 하늘 풍경과 같은 색)
	var isles := [
		[Vector3(-7.5, 1.4, -9.0), 1.6], [Vector3(-3.5, 3.2, -16.0), 2.2], [Vector3(5.5, 2.6, -12.0), 1.8],
		[Vector3(11.0, 0.4, -20.0), 2.8], [Vector3(-14.0, -0.6, -22.0), 3.0], [Vector3(2.0, -2.6, -8.0), 1.0],
	]
	for i in isles.size():
		var n := Node3D.new()
		n.position = isles[i][0]
		_world.add_child(n)
		var r: float = isles[i][1]
		LowPoly.part(n, LowPoly.cyl(r, r * 1.05, r * 0.25, 8), LowPoly.mat(C_LEAF), Vector3.ZERO, Vector3.ZERO, 0.05 * r, i)
		LowPoly.part(n, LowPoly.cyl(r * 1.02, r * 0.2, r * 1.6, 8, 3), _rock_mat(), Vector3(0, -r * 0.92, 0),
				Vector3.ZERO, 0.15 * r, 20 + i)
		if i % 2 == 0:
			_tree(n, Vector3(r * 0.3, r * 0.12, -r * 0.2), r * 0.7)
		if i == 1 or i == 3:
			# 경기장처럼 흰 돌기둥 한두 개
			LowPoly.part(n, LowPoly.cyl(0.22 * r, 0.26 * r, 1.4 * r, 16), RenderStyle.surface(LowPoly.mat(C_STONE), "marble"),
					Vector3(-r * 0.4, r * 0.82, r * 0.1))
			LowPoly.part(n, LowPoly.box(Vector3(0.7 * r, 0.12 * r, 0.7 * r)), LowPoly.mat(C_TEAL),
					Vector3(-r * 0.4, r * 1.56, r * 0.1))
		_isles.append([n, n.position.y, i * 1.3])

	# 아주 먼 풍경 띠 (경기장 A 하늘 유적과 같은 떠 있는 섬·언덕 윤곽)
	FarScenery.build(_world, "sky")

	# 구름: 납작한 공 몇 개를 뭉친 것이 천천히 흘러간다
	var cloud_mat := LowPoly.mat(Color(1, 1, 1), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 8:
		var c := Node3D.new()
		c.position = Vector3(rng.randf_range(-36, 36), rng.randf_range(4, 10), rng.randf_range(-34, -14))
		c.set_meta("speed", rng.randf_range(0.25, 0.6))
		_world.add_child(c)
		for k in 4:
			var s := rng.randf_range(1.0, 2.0)
			var puff := LowPoly.part(c, LowPoly.sphere(s, 7, 4), cloud_mat,
					Vector3(k * 1.5 - 2.2, rng.randf_range(-0.2, 0.3), rng.randf_range(-0.6, 0.6)), Vector3.ZERO, 0.1, i * 10 + k)
			puff.scale = Vector3(1.4, 0.6, 1.0)
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.append(c)


## 나무 한 그루 (경기장과 같은 둥근 나무 모델, 맵 색으로 칠함)
func _tree(parent: Node3D, pos: Vector3, s: float) -> void:
	var model := "tree_round_1" if int(absf(pos.x * 10.0)) % 2 == 0 else "tree_round_2"
	Nature.place(parent, model, {"leaves": C_LEAF.lightened(0.05), "bark": Color(0.45, 0.33, 0.24)}, pos, pos.x * 1.7,
			Nature.scale_to(model, 1.7 * s))


var _rock_m: StandardMaterial3D


## 섬 아래 바위: 바위 무늬(assets/surfaces)를 입힌 한 가지 재질
func _rock_mat() -> StandardMaterial3D:
	if _rock_m == null:
		_rock_m = RenderStyle.surface(LowPoly.mat(C_ROCK), "rock")
	return _rock_m


## 게임 이름 로고: 이름이 Bound Duelist 면 스팀 그림과 같은 로고 그림 + 한국어 이름,
## 아니면 큰 글자. 둘 다 먹선 테두리로 캐릭터 그림체와 맞춘다.
func _make_logo() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var game_name := str(ProjectSettings.get_setting("application/config/name", ""))
	if game_name == "Bound Duelist" and ResourceLoader.exists(LOGO):
		var img := TextureRect.new()
		img.texture = load(LOGO)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(480, 133)
		img.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(img)
		var ko := _label("바운드 듀얼리스트", 26, Color.WHITE)
		ko.add_theme_font_override("font", UiStyle.display())
		ko.add_theme_color_override("font_outline_color", UiStyle.INK_LINE)
		ko.add_theme_constant_override("outline_size", 9)
		ko.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ko.custom_minimum_size = Vector2(480, 0)
		ko.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(ko)
	else:
		var title := _label("챔피언", 96, Color.WHITE)
		title.add_theme_font_override("font", UiStyle.display())
		title.add_theme_color_override("font_outline_color", UiStyle.INK_LINE)
		title.add_theme_constant_override("outline_size", 16)
		# 셀 명암처럼 오른쪽 아래로 짙은 그림자 한 겹
		title.add_theme_color_override("font_shadow_color", Color(UiStyle.GOLD, 0.95))
		title.add_theme_constant_override("shadow_offset_x", 5)
		title.add_theme_constant_override("shadow_offset_y", 6)
		title.add_theme_constant_override("shadow_outline_size", 16)
		box.add_child(title)
	return box


## 처음 화면이 열릴 때: 로고가 '퐁', 캐릭터 단상이 아래에서 떠오름
func intro() -> void:
	MenuMotion.pop_in(self, _logo, 1.18)
	_rise = 1.0


func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l


## 설정 버튼의 톱니바퀴 그림
class Gear extends Control:
	func _draw() -> void:
		var c := size / 2.0
		var pts := PackedVector2Array()
		var teeth := 8
		for i in teeth * 4:
			var a := TAU * float(i) / float(teeth * 4)
			var r := 15.0 if (i % 4) < 2 else 11.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color.WHITE)
		draw_circle(c, 5.0, Color(0.19, 0.23, 0.36))


## 떠오르는 빛 알갱이: 정해진 번호로 자리를 정해(난수 안 씀) 매 화면 조금씩 올라간다
class Motes extends Control:
	const N := 26

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		for i in N:
			var sd := float(i) * 0.6180339
			var speed := 0.035 + fposmod(sd * 3.1, 1.0) * 0.05
			var ph := fposmod(t * speed + sd, 1.0)
			var x := fposmod(sd * 7.3, 1.0) * size.x + sin(t * 0.7 + i) * 18.0
			var y := (1.08 - ph * 1.16) * size.y
			var r := 1.6 + fposmod(sd * 5.7, 1.0) * 3.2
			var a := sin(ph * PI) * (0.35 + 0.35 * fposmod(sd * 2.3, 1.0))
			var c := Color(1.0, 0.93, 0.72, a) if i % 3 else Color(0.75, 0.95, 1.0, a)
			draw_circle(Vector2(x, y), r * 2.4, Color(c, a * 0.18))
			draw_circle(Vector2(x, y), r, c)
