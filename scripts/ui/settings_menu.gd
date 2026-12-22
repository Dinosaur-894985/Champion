extends ColorRect
## 설정 화면: 조작(마우스 감도, 위아래 반전, 시야), 키 바꾸기, 화질, 화면(창 모드·해상도·수직 동기화·최대 FPS),
## 소리, 정보(만든 사람·라이선스).
## 바꾸는 즉시 적용되고 user://settings.cfg 에 저장된다 (scripts/settings/game_settings.gd).
## 시작 화면과 일시정지 메뉴의 '설정' 에서 열린다.

signal closed

const C_ON := Color(1.0, 0.78, 0.35)
const C_DIM := Color(1, 1, 1, 0.65)
const TABS := [["controls", "조작"], ["keys", "키 바꾸기"], ["graphics", "화질"], ["display", "화면"], ["sound", "소리"], ["info", "정보"]]

var tab := "controls"
var _tab_buttons := {}
var _content: VBoxContainer
var _note: Label
var _key_buttons := {}    # 행동 → Button
var _quality_buttons := {}
var _quality_desc: Label
var _mode_buttons := {}
var _mode_desc: Label
var _reset: Button
## 지금 새 키를 기다리는 행동 ("" = 아님)
var _listening := ""


func _ready() -> void:
	color = Color(UiStyle.NAVY_DEEP, 0.95)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(900, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := _label("설정", 48)
	title.add_theme_font_override("font", UiStyle.display())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := _label("바꾸면 바로 적용되고, 다음에 켜도 그대로예요", 17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = C_DIM
	box.add_child(sub)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	for t in TABS:
		var b := _button(t[1], 138, 46, 19)
		b.toggle_mode = true
		b.pressed.connect(show_tab.bind(t[0]))
		tabs.add_child(b)
		_tab_buttons[t[0]] = b
	box.add_child(tabs)

	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.05)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(900, 440)
	box.add_child(frame)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	frame.add_child(_content)

	_note = _label("", 17)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.custom_minimum_size = Vector2(0, 26)
	_note.modulate = Color(0.75, 0.9, 1.0)
	box.add_child(_note)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	_reset = _button("이 칸 기본값으로", 240, 46, 17)
	_reset.pressed.connect(_reset_tab)
	bottom.add_child(_reset)
	var close := _button("닫기", 240, 50, 20)
	close.set_meta("sfx", "ui_back")
	close.theme_type_variation = "PrimaryButton"
	close.pressed.connect(close_menu)
	bottom.add_child(close)
	box.add_child(bottom)

	show_tab(tab)


func show_tab(t: String) -> void:
	_cancel_listen()
	tab = t
	for k in _tab_buttons:
		var b: Button = _tab_buttons[k]
		b.set_pressed_no_signal(k == t)
		b.modulate = C_ON if k == t else Color(1, 1, 1)
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_key_buttons.clear()
	_quality_buttons.clear()
	_mode_buttons.clear()
	_note.text = ""
	_reset.visible = t != "info"
	match t:
		"controls":
			_build_controls()
		"keys":
			_build_keys()
		"graphics":
			_build_graphics()
		"display":
			_build_display()
		"sound":
			_build_sound()
		"info":
			_build_info()


func close_menu() -> void:
	if _listening != "":
		_cancel_listen()
		return
	GameSettings.save()
	Audio.save_settings()
	closed.emit()


# ---------------- 조작 ----------------

func _build_controls() -> void:
	_slider_row("마우스 감도", GameSettings.SENS_MIN, GameSettings.SENS_MAX, 0.05, GameSettings.mouse_sens,
		func(v: float) -> String: return "%.2f배" % v,
		func(v: float): GameSettings.mouse_sens = v)
	_slider_row("시야 넓이", GameSettings.FOV_MIN, GameSettings.FOV_MAX, 1.0, GameSettings.fov,
		func(v: float) -> String: return "%d도" % int(v),
		func(v: float):
			GameSettings.fov = v
			_apply_fov_now())
	_check_row("마우스 위아래 반대로", GameSettings.invert_y, func(on: bool): GameSettings.invert_y = on)
	var tip := _label("감도가 1배면 처음 그대로예요. 화면이 너무 빨리 돌면 낮추고, 느리면 올리세요.\n시야를 넓히면 옆이 더 보이지만 상대가 작아 보여요 (처음 78도).", 16)
	tip.modulate = C_DIM
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(tip)


## 경기 중이면 카메라 시야를 바로 바꿔 본다
func _apply_fov_now() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		cam.fov = GameSettings.fov


# ---------------- 키 바꾸기 ----------------

func _build_keys() -> void:
	var tip := _label("바꿀 행동의 버튼을 누른 뒤, 새 키나 마우스 버튼을 누르세요 (Esc: 취소).\n이미 쓰는 키를 고르면 두 행동의 키를 서로 바꿔요.", 16)
	tip.modulate = C_DIM
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(tip)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	for row in GameSettings.ACTIONS:
		var a: String = row[0]
		var name_label := _label(row[1], 18)
		name_label.custom_minimum_size = Vector2(170, 0)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(name_label)
		var b := _button("", 240, 40, 17)
		b.pressed.connect(_start_listen.bind(a))
		grid.add_child(b)
		_key_buttons[a] = b
	var gc := CenterContainer.new()
	gc.add_child(grid)
	_content.add_child(gc)
	_refresh_keys()


func _refresh_keys() -> void:
	for a in _key_buttons:
		var b: Button = _key_buttons[a]
		if a == _listening:
			b.text = "키를 누르세요…"
			b.modulate = C_ON
		else:
			b.text = GameSettings.key_label(a, true)
			b.modulate = Color(1, 1, 1)


func _start_listen(action: String) -> void:
	_listening = action
	_note.text = "'%s' 에 쓸 키를 누르세요" % GameSettings.action_title(action)
	_refresh_keys()


func _cancel_listen() -> void:
	if _listening == "":
		return
	_listening = ""
	_note.text = ""
	_refresh_keys()


func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventMouseButton:
		pressed = event.pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		_cancel_listen()
		return
	var code := GameSettings.code_from_event(event)
	var why := GameSettings.reject_reason(_listening, code)
	if why != "":
		_note.text = why
		return
	var action := _listening
	_listening = ""
	var swapped := GameSettings.rebind(action, code)
	if swapped != "":
		_note.text = "'%s' 와(과) 키를 맞바꿨어요. '%s' 은(는) 이제 %s" % [
			GameSettings.action_title(swapped), GameSettings.action_title(swapped), GameSettings.key_label(swapped, true)]
	else:
		_note.text = "'%s' → %s" % [GameSettings.action_title(action), GameSettings.code_label(code)]
	Audio.ui("ui_confirm")
	_refresh_keys()


# ---------------- 화질 ----------------

func _build_graphics() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var l := _label("화질", 20)
	l.custom_minimum_size = Vector2(80, 0)
	row.add_child(l)
	for q in GameSettings.QUALITY_ORDER:
		var b := _button(GameSettings.QUALITY[q].name, 150, 48, 19)
		b.toggle_mode = true
		b.pressed.connect(_set_quality.bind(q))
		row.add_child(b)
		_quality_buttons[q] = b
	_content.add_child(row)
	_quality_desc = _label("", 17)
	_quality_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quality_desc.modulate = Color(0.75, 0.9, 1.0)
	_content.add_child(_quality_desc)
	_check_row("휘두를 때 빛 자취 (검기)", GameSettings.trails, func(on: bool): GameSettings.trails = on)
	_check_row("화면 흔들림 (걷기·착지·손 따라오기)", GameSettings.view_motion, func(on: bool): GameSettings.view_motion = on)
	_check_row("얇은 외곽선 (모양이 또렷하게, 화질 '낮음'에선 꺼짐)", GameSettings.outline, func(on: bool):
		GameSettings.outline = on
		GameSettings.apply_graphics())
	var tip := _label("게임이 끊기면 화질을 낮춰 보세요. 창 모드·해상도는 '화면' 칸에 있어요.", 16)
	tip.modulate = C_DIM
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(tip)
	_refresh_quality()


func _set_quality(q: String) -> void:
	GameSettings.quality = q
	GameSettings.apply_graphics()
	GameSettings.save()
	_refresh_quality()


func _refresh_quality() -> void:
	for q in _quality_buttons:
		var b: Button = _quality_buttons[q]
		b.set_pressed_no_signal(q == GameSettings.quality)
		b.modulate = C_ON if q == GameSettings.quality else Color(1, 1, 1)
	_quality_desc.text = GameSettings.QUALITY[GameSettings.quality].desc


# ---------------- 화면 (창 모드 · 해상도 · 수직 동기화 · 최대 FPS) ----------------

func _build_display() -> void:
	if GameSettings.can_change_window():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		var l := _label("창 모드", 20)
		l.custom_minimum_size = Vector2(110, 0)
		row.add_child(l)
		for m in GameSettings.WINDOW_ORDER:
			var name: String = GameSettings.WINDOW_MODES[m].name
			var b := _button(name, 270 if m == "borderless" else 160, 48, 19)
			b.toggle_mode = true
			b.pressed.connect(_set_window_mode.bind(m))
			row.add_child(b)
			_mode_buttons[m] = b
		_content.add_child(row)
		_mode_desc = _label("", 17)
		_mode_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mode_desc.modulate = Color(0.75, 0.9, 1.0)
		_content.add_child(_mode_desc)
		var choices := GameSettings.resolution_choices()
		var labels := choices.map(func(r: Vector2i) -> String: return GameSettings.resolution_label(r))
		_pick_row("해상도", labels, maxi(choices.find(GameSettings.resolution), 0), func(i: int):
			GameSettings.resolution = choices[i]
			GameSettings.apply_window()
			GameSettings.save())
		_refresh_window_mode()
	else:
		var w := _label("웹에서는 창 크기를 브라우저가 정해요. 전체 화면은 F11 로 켜세요.", 17)
		w.modulate = C_DIM
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_content.add_child(w)
	var caps := GameSettings.FPS_CAPS.map(func(c: int) -> String: return "제한 없음" if c == 0 else "%d" % c)
	_pick_row("최대 FPS", caps, maxi(GameSettings.FPS_CAPS.find(GameSettings.max_fps), 0), func(i: int):
		GameSettings.max_fps = GameSettings.FPS_CAPS[i]
		GameSettings.apply_window()
		GameSettings.save())
	if GameSettings.can_change_window():
		_check_row("수직 동기화 (화면 찢어짐 막기)", GameSettings.vsync, func(on: bool):
			GameSettings.vsync = on
			GameSettings.apply_window()
			GameSettings.save())
	_check_row("초당 화면 수(FPS) 보기", GameSettings.show_fps, func(on: bool): GameSettings.show_fps = on)
	var tip := _label("전체 화면에서 해상도를 낮추면 게임을 작게 그려 늘려요 (빨라지고, 글자는 그대로 선명).\n수직 동기화를 켜면 모니터 주사율(보통 60)까지만 그려요. 끄면 더 빠르지만 화면이 찢어져 보일 수 있어요.", 15)
	tip.modulate = C_DIM
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(tip)


func _set_window_mode(m: String) -> void:
	GameSettings.window_mode = m
	GameSettings.apply_window()
	GameSettings.save()
	show_tab("display")   # 해상도 목록 이름이 창/전체 화면에 따라 달라진다


func _refresh_window_mode() -> void:
	for m in _mode_buttons:
		var b: Button = _mode_buttons[m]
		b.set_pressed_no_signal(m == GameSettings.window_mode)
		b.modulate = C_ON if m == GameSettings.window_mode else Color(1, 1, 1)
	_mode_desc.text = GameSettings.WINDOW_MODES[GameSettings.window_mode].desc


# ---------------- 소리 ----------------

func _build_sound() -> void:
	for row in [["전체", "Master"], ["배경음악", "Music"], ["효과음", "SFX"]]:
		var bus: String = row[1]
		_slider_row(row[0], 0.0, 1.0, 0.05, Audio.get_volume(bus),
			func(v: float) -> String: return "%d%%" % roundi(v * 100),
			func(v: float): Audio.set_volume(bus, v))


# ---------------- 정보 (만든 사람 · 라이선스) ----------------

func _build_info() -> void:
	# 글이 길어서 칸 안에서 굴려 보는 글상자. 전체 허가 글은 눌렀을 때만 붙인다 (엔진 부품 글이 길다)
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(856, 330)
	text.scroll_active = true
	text.selection_enabled = true
	text.add_theme_font_size_override("normal_font_size", 16)
	text.bbcode_enabled = true
	text.push_font_size(20)
	text.add_text(Credits.GAME + "\n\n")
	text.pop()
	for e in Credits.ENTRIES:
		text.push_color(C_ON)
		text.add_text(e[0] + "\n")
		text.pop()
		for line in e[1]:
			text.add_text("    %s\n" % line)
		text.add_text("\n")
	_content.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var more := _button("전체 사용 허가 글 보기", 300, 42, 17)
	more.pressed.connect(func():
		more.disabled = true
		text.clear()
		text.add_text(Credits.full_text())
		text.scroll_to_line(0))
	row.add_child(more)
	_content.add_child(row)


# ---------------- 기본값 ----------------

func _reset_tab() -> void:
	match tab:
		"controls":
			GameSettings.mouse_sens = 1.0
			GameSettings.invert_y = false
			GameSettings.fov = GameSettings.FOV_DEFAULT
			_apply_fov_now()
		"keys":
			GameSettings.reset_keys()
		"graphics":
			GameSettings.quality = "high"
			GameSettings.trails = true
			GameSettings.view_motion = true
			GameSettings.outline = true
			GameSettings.apply_graphics()
		"display":
			GameSettings.window_mode = "windowed"
			GameSettings.resolution = Vector2i.ZERO
			GameSettings.vsync = true
			GameSettings.max_fps = 0
			GameSettings.show_fps = false
			GameSettings.apply_window()
		"sound":
			var d: Dictionary = Audio.director().DEFAULT_VOLUMES
			for bus in d:
				Audio.set_volume(bus, d[bus])
			Audio.save_settings()
	GameSettings.save()
	show_tab(tab)
	_note.text = "기본값으로 되돌렸어요"


# ---------------- 만들기 도우미 ----------------

func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _button(text: String, w: int, h: int, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", font_size)
	b.set_meta("sfx", "ui_click")
	return b


## 이름 + 막대 + 값. fmt: 값 → 보일 글자, on_change: 값이 바뀔 때
func _slider_row(text: String, lo: float, hi: float, step: float, value: float, fmt: Callable, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var name_label := _label(text, 19)
	name_label.custom_minimum_size = Vector2(180, 0)
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(420, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var val := _label(fmt.call(value), 18)
	val.custom_minimum_size = Vector2(90, 0)
	row.add_child(val)
	slider.value_changed.connect(func(v: float):
		on_change.call(v)
		val.text = fmt.call(v))
	_content.add_child(row)
	return slider


## 이름 + < 고른 것 > (목록에서 하나 고르기). on_change: 고른 번호
func _pick_row(text: String, labels: Array, index: int, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var name_label := _label(text, 19)
	name_label.custom_minimum_size = Vector2(140, 0)
	row.add_child(name_label)
	var prev := _button("<", 52, 44, 20)
	row.add_child(prev)
	var val := _label("", 19)
	val.custom_minimum_size = Vector2(300, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(val)
	var next := _button(">", 52, 44, 20)
	row.add_child(next)
	var at := [clampi(index, 0, labels.size() - 1)]
	var show := func():
		val.text = labels[at[0]]
		prev.disabled = at[0] <= 0
		next.disabled = at[0] >= labels.size() - 1
	show.call()
	for pair in [[prev, -1], [next, 1]]:
		var step: int = pair[1]
		pair[0].pressed.connect(func():
			var i := clampi(at[0] + step, 0, labels.size() - 1)
			if i == at[0]:
				return
			at[0] = i
			show.call()
			on_change.call(i))
	_content.add_child(row)


func _check_row(text: String, on: bool, on_change: Callable) -> CheckButton:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = on
	c.custom_minimum_size = Vector2(420, 40)
	c.add_theme_font_size_override("font_size", 19)
	c.toggled.connect(func(v: bool): on_change.call(v))
	row.add_child(c)
	_content.add_child(row)
	return c
