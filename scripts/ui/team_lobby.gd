class_name TeamLobby
extends HBoxContainer
## 2대2 대기방의 자리표: 왼쪽 "우리 팀", 오른쪽 "상대 팀" (보는 사람 기준). 빈자리는 AI 가 채운다.
## 내 자리에는 '팀 바꾸기', 방장에게는 다른 사람 자리에 '옮기기' 단추가 있다. 누르면 choice("team_move:자리").

signal choice(c: String)

const CARD := Vector2(420, 66)


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 28)


func setup(team: TeamNet) -> void:
	if team.coop():
		_setup_boss(team)
		return
	var mine := TeamNet.team_of(team.my_seat)
	for side in [mine, 1 - mine]:
		var us: bool = side == mine
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		add_child(col)
		var head := Label.new()
		head.text = "우리 팀" if us else "상대 팀"
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_override("font", UiStyle.display())
		head.add_theme_font_size_override("font_size", 26)
		head.add_theme_color_override("font_color", TeamStrip.ALLY if us else UiStyle.FOE.lightened(0.15))
		col.add_child(head)
		for seat in [side * 2, side * 2 + 1]:
			col.add_child(_card(team, seat, TeamStrip.ALLY if us else UiStyle.FOE))


## 보스전: 넷이 모두 한편. 빈자리는 비운 채 싸우고, 보스의 체력이 사람 수에 맞춰진다
func _setup_boss(team: TeamNet) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	col.add_child(_line("함께 싸울 사람  %d명" % team.humans(), 24, TeamStrip.ALLY))
	(col.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	for seat in TeamNet.SEATS:
		grid.add_child(_card(team, seat, TeamStrip.ALLY))


func _card(team: TeamNet, seat: int, color: Color) -> Control:
	var person := team.human(seat)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = CARD
	var box := UiStyle.panel_box(Color(UiStyle.NAVY_DEEP, 0.86 if person else 0.45), Color(0, 0, 0, 0), 0, 4, 10)
	box.border_color = Color(color, 1.0 if person else 0.35)
	box.border_width_left = 5
	box.content_margin_left = 18
	panel.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	if not person:
		texts.add_child(_line("빈자리", 18, UiStyle.TEXT_DIM))
		texts.add_child(_line("코드로 친구를 초대하세요" if team.coop() else "시작하면 AI가 들어와요", 14, UiStyle.TEXT_DIM))
		return panel
	var e: Dictionary = team.seats[seat]
	var tags := []
	if seat == team.my_seat:
		tags.append("나")
	if int(e.peer) == TeamNet.HOST:
		tags.append("방장")
	var title := team.title(seat) + ("  (%s)" % " · ".join(tags) if not tags.is_empty() else "")
	texts.add_child(_line(title, 20, UiStyle.GOLD if seat == team.my_seat else UiStyle.TEXT))
	var b := Net.build_from_dict(e.build)
	texts.add_child(_line("%s  ·  %s" % [b.name, Weapons.display_name(b.weapon)] if b else "", 14, UiStyle.TEXT_DIM))
	if not team.coop() and (seat == team.my_seat or team.is_host()):
		var move := Button.new()
		move.text = "팀 바꾸기" if seat == team.my_seat else "옮기기"
		move.custom_minimum_size = Vector2(118, 40)
		move.add_theme_font_size_override("font_size", 16)
		move.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		move.set_meta("sfx", "ui_click")
		move.pressed.connect(func(): choice.emit("team_move:%d" % seat))
		row.add_child(move)
	return panel


func _line(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## 손님에게 보여 줄 경기 설정 한 줄 (방장이 고른다)
static func rules_text(s: Dictionary) -> String:
	if str(s.get("mode", "")) == "boss":
		return "거대 보스전   ·   %s   ·   난이도  " % BossBook.of(str(s.get("boss", ""))).title + str(Duelist.DIFFICULTY_NAMES.get(str(s.get("diff", "normal")), "보통"))
	var m := str(s.get("map", "a"))
	return "%s   ·   맵  %s   ·   %s   ·   AI  %s" % [Game.TEAM_MODES.get(str(s.get("mode", "duel")), ""), "랜덤" if m == "random" else Arena.map_name(m),
			Game.ROUND_NAMES.get(int(s.get("wins", 2)), ""), Duelist.DIFFICULTY_NAMES.get(str(s.get("diff", "normal")), "보통")]
