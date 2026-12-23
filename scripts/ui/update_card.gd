extends PanelContainer
## 처음 화면 위쪽 가운데의 업데이트 알림. 새 버전이 있을 때만 보인다. 하는 일은 scripts/update/updater.gd.

var _up := GameUpdater.node
var _title: Label
var _note: Label
var _bar: ProgressBar
var _row: HBoxContainer
var _go: Button
var _page: Button
var _later: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.92), Color(UiStyle.GOLD, 0.9), 2, 8, 18))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title = _label(22, UiStyle.GOLD)
	box.add_child(_title)
	_note = _label(15, UiStyle.TEXT)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.custom_minimum_size = Vector2(0, 22)
	box.add_child(_bar)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 10)
	box.add_child(_row)
	_later = _button("나중에", _up.dismiss)
	_page = _button("직접 받기", func(): OS.shell_open(GameUpdater.RELEASE_PAGE))
	_go = _button("지금 업데이트", _up.start)
	_go.theme_type_variation = "PrimaryButton"
	_up.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var s: int = _up.state
	var S := GameUpdater.State
	visible = s not in [S.IDLE, S.CHECKING]
	_row.visible = s in [S.AVAILABLE, S.FAILED, S.DONE]
	_bar.visible = s == S.DOWNLOADING
	_page.visible = s == S.FAILED
	_go.visible = s != S.DONE
	_go.text = "다시 하기" if s == S.FAILED else "지금 업데이트"
	_later.text = "확인" if s == S.DONE else "나중에"
	match s:
		S.AVAILABLE:
			_title.text = "새 버전이 나왔어요!  (버전 %d)" % int(_up.remote.build)
			var notes := str(_up.remote.get("notes", ""))
			_note.text = (notes + "\n" if notes != "" else "") + "%dMB 를 받고 게임이 저절로 다시 켜져요" % _mb(_up.remote.size)
		S.DOWNLOADING:
			_title.text = "새 버전을 받는 중"
		S.UNPACKING:
			_title.text = "압축을 푸는 중"
			_note.text = "곧 게임이 꺼졌다가 새 버전으로 다시 켜져요"
		S.RESTARTING:
			_title.text = "새 버전으로 바꾸는 중"
			_note.text = "잠시 뒤 게임이 저절로 다시 켜져요"
		S.FAILED:
			_title.text = "업데이트하지 못했어요"
			_note.text = _up.error
		S.DONE:
			_title.text = "업데이트했어요!"
			_note.text = "지금 %s 이에요. 받은 파일은 알아서 지웠어요" % _up.version_text()


func _process(_delta: float) -> void:
	if _up.state == GameUpdater.State.DOWNLOADING:
		_bar.value = _up.progress()
		var total := _mb(_up.remote.size)
		_note.text = "%d / %dMB" % [roundi(_up.progress() * total), total]


func _mb(bytes: Variant) -> int:
	return maxi(ceili(float(bytes) / 1048576.0), 1)


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 42)
	b.add_theme_font_size_override("font_size", 17)
	b.set_meta("sfx", "ui_click")
	b.pressed.connect(action)
	_row.add_child(b)
	return b
