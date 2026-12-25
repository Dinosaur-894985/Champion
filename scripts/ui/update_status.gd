extends HBoxContainer
## 처음 화면 왼쪽 아래: 버전 번호 (친구와 같은 버전인지 볼 때) + 지금 상태 + '업데이트 확인' 버튼.
## 버전 번호가 없는 곳(웹, 에디터)에서는 숨는다. 하는 일은 scripts/update/updater.gd.

const C_NAVY := Color(0.19, 0.23, 0.36)

var _up := GameUpdater.node
var _text: Label
var _button: Button


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_text = Label.new()
	_text.add_theme_font_size_override("font_size", 15)
	_text.add_theme_color_override("font_color", C_NAVY)
	_text.add_theme_constant_override("outline_size", 0)
	add_child(_text)
	_button = Button.new()
	_button.custom_minimum_size = Vector2(0, 36)
	_button.add_theme_font_size_override("font_size", 15)
	_button.set_meta("sfx", "ui_click")
	_button.pressed.connect(_up.check_now)
	add_child(_button)
	_up.changed.connect(refresh)
	refresh()


func refresh() -> void:
	visible = _up.version_text() != ""
	var S := GameUpdater.State
	var idle: bool = _up.state == S.IDLE
	_button.visible = idle and _up.supported()
	_button.text = "버전 %d 업데이트" % int(_up.remote.build) if _up.has_newer() else "업데이트 확인"
	_button.theme_type_variation = "PrimaryButton" if _up.has_newer() else ""
	var more := ""
	if _up.state == S.CHECKING:
		more = "새 버전 확인 중"
	elif idle and _up.check_error != "":
		more = "새 버전을 확인하지 못했어요 (%s)" % _up.check_error
	elif idle and not _up.remote.is_empty() and not _up.has_newer():
		more = "최신 버전이에요"
	_text.text = _up.version_text() + ("  ·  " + more if more != "" else "")
