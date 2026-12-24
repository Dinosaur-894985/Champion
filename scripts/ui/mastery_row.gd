class_name MasteryRow
extends HBoxContainer
## 캐릭터 만들기 화면의 숙련도 한 줄: [숙련도 3 막대] 칼빛 ■■■■■■  이펙트 ■■■■■■
## 첫 칸은 무기 기본 색. 아직 안 열린 색은 어둡게, 열리는 레벨 숫자를 적어 둔다. 규칙은 WeaponMastery.
## 안 열린 색도 누를 수 있다: 고르는 게 아니라 미리 보기만 한다 (화면이 가른다).

signal picked(kind: String, id: String)

const SWATCH := Vector2(30, 28)

var _buttons := {"trail": {}, "fx": {}}   # 종류 → {색: Button}
var _box: Control


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 5)


func _ready() -> void:
	for kind in WeaponMastery.KINDS:
		var l := Label.new()
		l.text = "   " + WeaponMastery.KIND_NAMES[kind]
		l.add_theme_font_size_override("font_size", 17)
		add_child(l)
		for id in [""] + WeaponMastery.ORDER:
			var b := Button.new()
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = SWATCH
			b.add_theme_font_size_override("font_size", 14)
			b.pressed.connect(func(): picked.emit(kind, id))
			add_child(b)
			_buttons[kind][id] = b


## tried: 미리 보는 중인 안 열린 색 {종류: 색}. 금색 테두리로 표시한다
func show_weapon(weapon: String, paint: Dictionary, tried := {}) -> void:
	if _box:
		_box.queue_free()
		remove_child(_box)
	var points := WeaponMastery.xp(weapon)
	var lv := WeaponMastery.level_of(points)
	_box = level_box(weapon, points)
	add_child(_box)
	move_child(_box, 0)
	for kind in _buttons:
		for id in _buttons[kind]:
			var b: Button = _buttons[kind][id]
			var need := int(WeaponMastery.UNLOCKS[kind].get(id, 1))
			var open := lv >= need
			b.set_pressed_no_signal(paint[kind] == id)
			b.text = "" if open else str(need)
			b.tooltip_text = ("기본 색" if id == "" else str(WeaponMastery.COLORS[id].name)) + ("" if open else " (숙련도 %d에 열려요. 누르면 미리 보기)" % need)
			_paint_button(b, color_for(weapon, kind, id), id == "aurora", not open, tried.get(kind, "") == id and not open)


## 그 무기에 이 색을 골랐을 때 보이는 대표 색
static func color_for(weapon: String, kind: String, id: String) -> Color:
	if kind == "trail":
		return SwingTrail.look(weapon, id).tail
	if id == "":
		return UltFx.STYLE[str(Weapons.get_weapon(weapon).special.effect)].c
	return WeaponMastery.COLORS[id].c


static func _paint_button(b: Button, c: Color, two_tone: bool, locked := false, trying := false) -> void:
	if locked and not trying:
		c = c.lerp(UiStyle.NAVY_DEEP, 0.6)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c.lightened(0.15) if st == "hover" else c
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(0)
		if two_tone:
			# 오로라: 아래쪽에 두 번째 색 띠
			sb.border_width_bottom = 9
			sb.border_color = (WeaponMastery.COLORS.aurora.tail as Color).lerp(UiStyle.NAVY_DEEP, 0.6 if locked and not trying else 0.0)
		if st in ["pressed", "hover_pressed"]:
			sb.set_border_width_all(3)
			sb.border_color = Color.WHITE
		if trying:
			sb.set_border_width_all(3)
			sb.border_color = UiStyle.GOLD
		b.add_theme_stylebox_override(st, sb)


## "숙련도 3" + 막대 + "120 / 400". 결과 화면에서도 쓴다 (named = 무기 이름도)
static func level_box(weapon: String, points: int, named := false) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lv := WeaponMastery.level_of(points)
	var l := Label.new()
	l.text = ("%s 숙련도 %d" % [Weapons.display_name(weapon), lv]) if named else "숙련도 %d" % lv
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", UiStyle.GOLD)
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = WeaponMastery.ratio(points)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(120, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.GOLD
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	var n := Label.new()
	n.text = "최고" if lv >= WeaponMastery.LEVELS.size() else "%d / %d" % [points - WeaponMastery.LEVELS[lv - 1], WeaponMastery.LEVELS[lv] - WeaponMastery.LEVELS[lv - 1]]
	n.add_theme_font_size_override("font_size", 14)
	n.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	row.add_child(n)
	return row
