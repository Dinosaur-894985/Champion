extends ColorRect
## 닉네임 정하기 창. 처음 켰을 때 한 번 뜨고(first = true: 취소 없음), 처음 화면의 닉네임 버튼으로 다시 연다.
## 규칙과 저장은 scripts/player_profile.gd.

signal closed(saved: bool)

## 처음 정하는 중 (취소 버튼 없음, 미리 채운 이름)
var first := false

var _edit: LineEdit
var _note: Label
var _ok: Button


func _ready() -> void:
	color = Color(UiStyle.NAVY_DEEP, 0.9)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.border_color = Color(UiStyle.GOLD, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := _label("닉네임을 정해 주세요" if first else "닉네임 바꾸기", 40)
	title.add_theme_font_override("font", UiStyle.display())
	box.add_child(title)
	var sub := _label("경기 화면과 친구와 대결할 때 상대 화면에 보여요.\n캐릭터 이름과는 따로예요 (캐릭터 이름은 캐릭터마다 정해요).", 17)
	sub.modulate = Color(1, 1, 1, 0.7)
	box.add_child(sub)

	_edit = LineEdit.new()
	_edit.max_length = PlayerProfile.NICK_MAX
	_edit.custom_minimum_size = Vector2(0, 58)
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.add_theme_font_size_override("font_size", 28)
	_edit.add_theme_font_override("font", UiStyle.display())
	_edit.placeholder_text = "%d~%d글자" % [PlayerProfile.NICK_MIN, PlayerProfile.NICK_MAX]
	_edit.text = PlayerProfile.nickname if PlayerProfile.has_nickname() else PlayerProfile.suggest()
	_edit.select_all_on_focus = true
	_edit.text_changed.connect(func(_t): _refresh())
	_edit.text_submitted.connect(func(_t): _submit())
	box.add_child(_edit)

	_note = _label("", 17)
	_note.custom_minimum_size = Vector2(0, 26)
	box.add_child(_note)

	var rule := _label("한글·영어·숫자·빈칸·_ - 만, %d~%d글자. 욕설이나 운영자인 척하는 이름은 쓸 수 없어요." \
			% [PlayerProfile.NICK_MIN, PlayerProfile.NICK_MAX], 15)
	rule.modulate = Color(1, 1, 1, 0.5)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(rule)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	if not first:
		var cancel := _button("취소")
		cancel.set_meta("sfx", "ui_back")
		cancel.pressed.connect(cancel_dialog)
		row.add_child(cancel)
	_ok = _button("이걸로 할게요" if first else "바꾸기")
	_ok.theme_type_variation = "PrimaryButton"
	_ok.pressed.connect(_submit)
	row.add_child(_ok)
	box.add_child(row)

	_refresh()
	_edit.grab_focus.call_deferred()


## Esc / 취소. 처음 정하는 중이면 닫지 않는다
func cancel_dialog() -> void:
	if first:
		return
	closed.emit(false)


func _refresh() -> void:
	var why := PlayerProfile.check(PlayerProfile.clean(_edit.text))
	_ok.disabled = why != ""
	_note.text = why if why != "" else "좋아요!"
	_note.modulate = Color(1.0, 0.55, 0.5) if why != "" else Color(0.6, 1.0, 0.7)


func _submit() -> void:
	var why := PlayerProfile.set_nickname(_edit.text)
	if why != "":
		_note.text = why
		return
	Audio.ui("ui_confirm")
	closed.emit(true)


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(230, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.set_meta("sfx", "ui_click")
	return b
