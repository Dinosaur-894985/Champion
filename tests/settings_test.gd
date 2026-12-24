extends SceneTree
## 설정 점검: 키 바꾸기(맞바꾸기, 못 쓰는 키), 저장 후 다시 읽기, 화질 적용, 설정 화면 열고 키 바꾸기,
## 화면 설정(창 모드·해상도·수직 동기화·최대 FPS), 플레이어 닉네임(규칙·저장·화면에 보이기).
## 실행: godot --headless --fixed-fps 60 -s res://tests/settings_test.gd
## 사진: godot -s res://tests/settings_test.gd -- shots=폴더 (화면이 있는 환경에서)

const GAME := preload("res://scenes/main.tscn")

var _fail := []
var _f := 0
var _game: Node
var _dir := ""
var _backup := ""
var _profile_backup := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	# 내 컴퓨터에서 돌려도 원래 설정이 남도록 잠깐 비켜 둔다
	if FileAccess.file_exists(GameSettings.PATH):
		_backup = FileAccess.get_file_as_string(GameSettings.PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	if FileAccess.file_exists(PlayerProfile.PATH):
		_profile_backup = FileAccess.get_file_as_string(PlayerProfile.PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProfile.PATH))
	_check_keys()
	_check_save()
	_check_display()
	_check_nick()
	Game.next_mode = ""
	_game = GAME.instantiate()
	root.add_child(_game)


func _check(name: String, ok: bool, info := "") -> void:
	print("SETTING %-34s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _has(action: String, key: Key) -> bool:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	return InputMap.action_has_event(action, ev) or InputMap.event_is_action(ev, action, true)


func _check_keys() -> void:
	GameSettings.reset_keys()
	_check("기본 키 이름", GameSettings.move_label() == "W A S D" and GameSettings.key_label("jump") == "Space"
		and GameSettings.key_label("attack") == "왼쪽 클릭", GameSettings.move_label())
	_check("기본 키가 등록됨", _has("jump", KEY_SPACE) and _has("move_forward", KEY_UP))
	# 점프를 F 로: F 를 쓰던 '잡기' 는 점프가 쓰던 Space 를 받는다
	var swapped := GameSettings.rebind("jump", "key:%d" % KEY_F)
	_check("이미 쓰는 키는 맞바꿈", swapped == "grab" and _has("jump", KEY_F) and not _has("jump", KEY_SPACE)
		and _has("grab", KEY_SPACE) and not _has("grab", KEY_F), "%s jump=%s grab=%s" % [swapped, GameSettings.key_label("jump"), GameSettings.key_label("grab")])
	# 앞으로(W, ↑) 중 ↑ 를 점프로: 앞으로는 W 만 남는다
	GameSettings.rebind("jump", "key:%d" % KEY_UP)
	_check("보조 키만 가져감", _has("move_forward", KEY_W) and not _has("move_forward", KEY_UP) and _has("jump", KEY_UP))
	_check("휠은 누르는 행동에 못 씀", GameSettings.reject_reason("block", "mouse:%d" % MOUSE_BUTTON_WHEEL_UP) != ""
		and GameSettings.reject_reason("skill1", "mouse:%d" % MOUSE_BUTTON_WHEEL_UP) == "")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	_check("Esc 는 못 씀", GameSettings.code_from_event(esc) == "")
	_check("조작법 글에 새 키", GameSettings.fill("{jump} 점프") == "↑ 점프")
	GameSettings.reset_keys()


func _check_save() -> void:
	GameSettings.mouse_sens = 1.7
	GameSettings.invert_y = true
	GameSettings.fov = 90.0
	GameSettings.quality = "low"
	GameSettings.show_fps = true
	GameSettings.rebind("special", "mouse:%d" % MOUSE_BUTTON_XBUTTON1)
	Audio.set_volume("Music", 0.3)
	Audio.save_settings()
	# 다음 실행처럼 처음부터 다시 읽는다
	GameSettings.mouse_sens = 1.0
	GameSettings.invert_y = false
	GameSettings.fov = 78.0
	GameSettings.quality = "high"
	GameSettings.show_fps = false
	GameSettings.bindings = {}
	GameSettings._loaded = false
	GameSettings.ensure_loaded()
	var cfg := ConfigFile.new()
	cfg.load(GameSettings.PATH)
	_check("저장 후 다시 읽기", is_equal_approx(GameSettings.mouse_sens, 1.7) and GameSettings.invert_y
		and is_equal_approx(GameSettings.fov, 90.0) and GameSettings.quality == "low" and GameSettings.show_fps
		and GameSettings.key_label("special") == "마우스 옆 버튼 1",
		"sens=%.2f q=%s special=%s" % [GameSettings.mouse_sens, GameSettings.quality, GameSettings.key_label("special")])
	_check("소리 크기도 함께 남음", is_equal_approx(float(cfg.get_value("volume", "Music", 0)), 0.3))


func _check_display() -> void:
	# 예전 설정 파일 (전체 화면 켜기/끄기만 있던 때) → 테두리 없는 전체 화면으로 옮겨 읽는다
	var old := ConfigFile.new()
	old.load(GameSettings.PATH)
	old.set_value("graphics", "fullscreen", true)
	if old.has_section("display"):
		old.erase_section("display")
	old.save(GameSettings.PATH)
	GameSettings._loaded = false
	GameSettings.ensure_loaded()
	_check("예전 전체 화면 설정 옮김", GameSettings.window_mode == "borderless", GameSettings.window_mode)
	GameSettings.window_mode = "fullscreen"
	GameSettings.resolution = Vector2i(1280, 720)
	GameSettings.vsync = false
	GameSettings.max_fps = 144
	GameSettings.save()
	GameSettings.window_mode = "windowed"
	GameSettings.resolution = Vector2i.ZERO
	GameSettings.vsync = true
	GameSettings.max_fps = 0
	GameSettings._loaded = false
	GameSettings.ensure_loaded()
	var cfg := ConfigFile.new()
	cfg.load(GameSettings.PATH)
	_check("화면 설정 저장 후 다시 읽기", GameSettings.window_mode == "fullscreen" and GameSettings.resolution == Vector2i(1280, 720)
		and not GameSettings.vsync and GameSettings.max_fps == 144 and not cfg.has_section_key("graphics", "fullscreen"),
		"%s %s vsync=%s fps=%d" % [GameSettings.window_mode, GameSettings.resolution, GameSettings.vsync, GameSettings.max_fps])
	GameSettings.apply_window()
	_check("최대 FPS 적용", Engine.max_fps == 144)
	# 이상한 값은 기본으로
	cfg.set_value("display", "window_mode", "zzz")
	cfg.set_value("display", "resolution", Vector2i(123, 45))
	cfg.set_value("display", "max_fps", 77)
	cfg.save(GameSettings.PATH)
	GameSettings._loaded = false
	GameSettings.ensure_loaded()
	_check("이상한 화면 값은 기본으로", GameSettings.window_mode == "windowed" and GameSettings.resolution == Vector2i.ZERO
		and GameSettings.max_fps == 0)
	var choices := GameSettings.resolution_choices()
	_check("해상도 목록 (모니터보다 큰 것 빼기)", choices[0] == Vector2i.ZERO and Vector2i(1280, 720) in choices
		and not Vector2i(3840, 2160) in choices, str(choices))
	GameSettings.window_mode = "windowed"
	GameSettings.resolution = Vector2i.ZERO
	GameSettings.vsync = true
	GameSettings.max_fps = 0
	GameSettings.apply_window()
	GameSettings.save()


func _check_nick() -> void:
	PlayerProfile.nickname = ""
	PlayerProfile._loaded = false
	_check("닉네임 처음엔 없음", not PlayerProfile.has_nickname() and PlayerProfile.display() == PlayerProfile.FALLBACK)
	var good := ["오이지", "Champ_01", "검의 달인", "ab", "가나다라마바사아자차카타"]
	var bad := ["a", "가나다라마바사아자차카타파", "ㅋㅋㅋ", "hi!", "😀왕", "1234", "__--", "시 1 발", "씨발놈", "F.u.c.k",
		"sh1t", "운영자", "GM_오이지", "gm1", "Admin", "섹스왕", "보_지"]
	var wrong := []
	for n in good:
		if PlayerProfile.check(PlayerProfile.clean(n)) != "":
			wrong.append("%s(%s)" % [n, PlayerProfile.check(PlayerProfile.clean(n))])
	for n in bad:
		if PlayerProfile.check(PlayerProfile.clean(n)) == "":
			wrong.append(n)
	_check("닉네임 규칙 (길이·글자·금칙어)", wrong.is_empty(), str(wrong))
	_check("닉네임 다듬기", PlayerProfile.clean("  검의   달인 \n") == "검의 달인")
	_check("규칙 어긴 닉네임은 저장 안 함", PlayerProfile.set_nickname("씨발") != "" and not PlayerProfile.has_nickname())
	_check("닉네임 저장", PlayerProfile.set_nickname("  오이지 ") == "" and PlayerProfile.nickname == "오이지")
	PlayerProfile.nickname = ""
	PlayerProfile._loaded = false
	_check("닉네임 다시 읽기", PlayerProfile.display() == "오이지")
	# 처음 켠 것처럼 비워 둔다 (아래에서 화면으로 정해 본다)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProfile.PATH))
	PlayerProfile.nickname = ""


func _process(_delta: float) -> bool:
	_f += 1
	var hud = _game.hud if _game else null
	match _f:
		5:
			# 저장된 '낮음' 화질이 켤 때 적용됐는지
			var sun := _sun()
			_check("낮음 화질 적용", sun != null and not sun.shadow_enabled and root.msaa_3d == Viewport.MSAA_DISABLED)
			_check("시야 넓이 적용", is_equal_approx(_game.player.camera.fov, 90.0), str(_game.player.camera.fov))
			GameSettings.quality = "ultra"
			GameSettings.apply_graphics()
			_check("최고 화질 적용", sun.shadow_enabled and root.msaa_3d == Viewport.MSAA_4X)
			GameSettings.mouse_sens = 1.0
			GameSettings.invert_y = false
			GameSettings.fov = 78.0
			GameSettings.quality = "high"
			GameSettings.apply_graphics()
			GameSettings.reset_keys()
			hud.show_menu("pause")
			_check("일시정지에 설정 버튼", _menu_has(hud, "settings"))
			hud.show_menu("start")
			_check("시작 화면에 설정 버튼", _menu_has(hud, "settings"))
			hud.open_settings()
		10:
			_shot("s1_controls")
		12:
			hud._settings.show_tab("keys")
			hud._settings._start_listen("special")
		14:
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_G
			ev.pressed = true
			Input.parse_input_event(ev)
		18:
			_check("화면에서 키 바꾸기", GameSettings.key_label("special") == "G" and _has("special", KEY_G)
				and hud._settings._key_buttons["special"].text == "G", GameSettings.key_label("special"))
			_shot("s2_keys")
		20:
			hud._settings.show_tab("graphics")
		22:
			_shot("s3_graphics")
			hud._settings.show_tab("display")
		23:
			# headless 에선 창이 없어 창 모드·해상도 대신 안내 글, 최대 FPS 는 고를 수 있다
			var labels: Array = hud._settings._content.find_children("*", "Label", true, false).map(func(l): return l.text)
			_check("화면 칸 (최대 FPS)", "최대 FPS" in labels and "제한 없음" in labels, str(labels.slice(0, 4)))
			# '최대 FPS' 줄의 > 버튼 (창이 있으면 위에 해상도 줄도 있다)
			for l in hud._settings._content.find_children("*", "Label", true, false):
				if l.text == "최대 FPS":
					var nexts: Array = l.get_parent().get_children().filter(func(b): return b is Button and b.text == ">")
					nexts[0].pressed.emit()
			_check("화면 칸에서 최대 FPS 바꾸기", GameSettings.max_fps == 60 and Engine.max_fps == 60, str(GameSettings.max_fps))
		24:
			_shot("s3b_display")
			hud._settings._reset_tab()
			_check("화면 칸 기본값", GameSettings.max_fps == 0 and GameSettings.window_mode == "windowed")
			hud._settings.show_tab("info")
		26:
			# 정보 칸: 만든 사람·라이선스 (스팀 출시 때 필요한 사용 허가 글)
			var rt: RichTextLabel = hud._settings._content.find_children("*", "RichTextLabel", true, false)[0]
			_check("정보 칸에 출처", "Quaternius" in rt.get_parsed_text() and "Godot" in rt.get_parsed_text())
			_check("정보 칸에선 기본값 버튼 숨김", not hud._settings._reset.visible)
			var full := Credits.full_text()
			_check("전체 허가 글 (글꼴 OFL, Godot MIT)", "SIL OPEN FONT LICENSE" in full and "Permission is hereby granted" in full)
			_shot("s4_info")
		27:
			hud._settings.show_tab("controls")
		28:
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_ESCAPE
			ev.pressed = true
			Input.parse_input_event(ev)
		32:
			_check("Esc 로 닫고 메뉴로", hud._settings == null and hud._menu_kind == "start")
			_check("조작법에 바뀐 키", "G  무기 필살기" in hud._help.text)
			_check("설정 파일에 저장", ConfigFile.new().load(GameSettings.PATH) == OK)
			# 닉네임: 처음 화면 오른쪽 위 버튼 → 창 → 금칙어는 막고 → 정하면 화면 곳곳에
			_check("처음 화면에 닉네임 버튼", hud._start.nick_button.text == PlayerProfile.FALLBACK, hud._start.nick_button.text)
			hud._start.nick_button.pressed.emit()
		34:
			var dlg = hud._nick_dialog
			_check("닉네임 창 열림", dlg != null)
			dlg._edit.text = "시1발"
			dlg._refresh()
			_check("닉네임 창: 금칙어면 확인 못 누름", dlg._ok.disabled)
			dlg._edit.text = "오이지"
			dlg._refresh()
		36:
			_shot("s5_nickname")
			hud._nick_dialog._submit()
		38:
			_check("닉네임 정하면 곳곳에 보임", hud._nick_dialog == null and PlayerProfile.nickname == "오이지"
				and hud._start.nick_button.text == "오이지" and hud._my_name.text == "오이지" and hud._board.me == "오이지")
			# 친구와 대결: 상대 닉네임이 점수판·결과에, 캐릭터 이름은 아래 줄에
			var b := CharacterBuild.preset("탱커")
			hud.set_enemy(b, "친구닉")
			_check("상대 닉네임 보임", hud._board.foe == "친구닉" and hud._enemy_title == "친구닉" and hud._enemy_name.text.begins_with("탱커"))
			hud.set_enemy(b)
			_check("AI 는 캐릭터 이름", hud._board.foe == "탱커")
			# 처음 화면에서 알트탭: 메뉴가 바뀌지 않는다
			_alt_tab(true)
			_check("처음 화면에서 알트탭해도 그대로", hud._menu_kind == "start" and not hud._overlay.visible and paused)
			_alt_tab(false)
			_check_home_groups(hud)
			_check_map_backdrop(hud)
			hud.open_build_editor(_game.player.build)
		44:
			_check_editor_size(hud)
			_alt_tab(true)
			_alt_tab(false)
			_check("캐릭터 만들기에서 알트탭해도 그대로", hud._menu_kind == "build" and not hud._overlay.visible and paused)
			hud._editor.finished.emit(false)
		46:
			# 경기 중 알트탭: 일시정지 메뉴 없이 멈췄다가 돌아오면 바로 이어진다
			hud.hide_menu()
			_alt_tab(true)
			_check("경기 중 알트탭: 메뉴 없이 멈춤", hud._menu_kind == "" and not hud._overlay.visible and paused)
			_alt_tab(false)
			_check("돌아오면 바로 이어짐", hud._menu_kind == "" and not paused and not hud._away)
			# Esc 로 연 일시정지는 알트탭으로 풀리지 않는다
			hud.show_menu("pause")
			_alt_tab(true)
			_alt_tab(false)
			_check("일시정지 메뉴는 그대로", hud._menu_kind == "pause" and hud._overlay.visible and paused)
			_finish()
	return false


## 처음 화면 묶음: 예전에 있던 메뉴가 모두 어느 묶음 안에 있고, '뒤로'와 Esc 로 드나들 수 있는지
func _check_home_groups(hud) -> void:
	var got := []
	var cb := func(c: String): got.append(c)
	hud.menu_choice.disconnect(_game._on_menu_choice)
	hud.menu_choice.connect(cb)
	for g in hud.HOME_GROUPS:
		hud.show_menu("start")
		_press_home(hud, hud.HOME_GROUPS[g].title)
		_check("묶음 열림: " + g, hud.home_group == g and hud._start.group_title.visible)
		for it in hud.HOME_GROUPS[g].items:
			_press_home(hud, it[0])
		_press_home(hud, "뒤로")
		_check("묶음에서 뒤로: " + g, hud.home_group == "" and not hud._start.group_title.visible)
	hud.menu_choice.disconnect(cb)
	hud.menu_choice.connect(_game._on_menu_choice)
	_check("처음 화면 메뉴가 모두 묶음 안에", got == ["opponent", "boss_menu", "online", "practice", "tutorial", "build", "records"], str(got))
	# 상대 고르기 → 뒤로: 보던 묶음으로, Esc: 맨 위로 (설정이 열리지 않는다)
	hud.open_home_group("play")
	hud.show_menu("opponent")
	hud.go_back()
	_check("뒤로 오면 보던 묶음", hud._menu_kind == "start" and hud.home_group == "play")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	hud._unhandled_input(ev)
	_check("묶음에서 Esc 는 맨 위로", hud._menu_kind == "start" and hud.home_group == "" and hud._settings == null)
	hud.open_home_group("me")
	_game._on_menu_choice("home")
	_check("'처음 화면으로'는 맨 위", hud.home_group == "")


## 상대 고르기: 맵을 고를 때마다 뒤 배경이 그 맵으로, 맵과 상관없는 메뉴에서는 꺼진다
func _check_map_backdrop(hud) -> void:
	var before := Game.get_map_choice()
	var bg: MapBackdrop = hud._map_backdrop
	hud.show_menu("opponent")
	for m in Arena.MAP_ORDER:
		_check("맵 배경 사진 있음: " + m, ResourceLoader.exists(MapBackdrop.path(m)))
		_game._on_menu_choice("map_" + m)
		_check("맵을 고르면 배경도: " + m, bg.visible and bg.shown == m and bg._tex != null)
	hud.show_menu("presets")
	_check("정해진 상대 목록에서도 그대로", bg.visible and bg.shown == Arena.MAP_ORDER[-1])
	hud.show_menu("opponent")
	_game._on_menu_choice("map_random")
	var first := bg.shown
	bg._t = MapBackdrop.RANDOM_STAY
	bg._process(0.01)
	_check("랜덤은 맵을 돌아가며", bg.visible and first in Arena.MAP_ORDER and bg.shown in Arena.MAP_ORDER and bg.shown != first)
	_game._on_menu_choice("map_" + before)
	hud.show_menu("start")
	_check("다른 메뉴에서는 배경 꺼짐", not bg.visible)


func _press_home(hud, text: String) -> void:
	for m in hud._menu_buttons.get_children():
		if not m.is_queued_for_deletion() and m.get_child(0).text == text:
			m.get_child(0).pressed.emit()
			return


func _alt_tab(out: bool) -> void:
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT if out else Node.NOTIFICATION_APPLICATION_FOCUS_IN)


## 어떤 스킬에 마우스를 올리든, 어떤 무기를 고르든 캐릭터 만들기 화면의 크기가 그대로인지
func _check_editor_size(hud) -> void:
	var ed = hud._editor
	ed._fit()
	var base: Vector2 = ed._split.get_combined_minimum_size()
	var moved := []
	for s in CharacterBuild.SKILL_ORDER:
		ed._skill_buttons[s].mouse_entered.emit()
		if s == "grapple":
			_shot("s6_editor_grapple")
		if ed._split.get_combined_minimum_size() != base:
			moved.append(s)
	for w in Weapons.ORDER:
		ed._on_weapon(w)
		if ed._split.get_combined_minimum_size() != base:
			moved.append(w)
	_check("설명이 바뀌어도 화면 크기 그대로", moved.is_empty(), "%s %s" % [base, moved])


## 메뉴에 이 선택을 보내는 버튼이 있는지 (누르면 menu_choice 로 choice 가 나오는지 확인)
func _menu_has(hud, choice: String) -> bool:
	var got := []
	var cb := func(c: String): got.append(c)
	hud.menu_choice.disconnect(_game._on_menu_choice)   # 진짜로 열리지는 않게
	hud.menu_choice.connect(cb)
	var buttons: Array = hud._menu_buttons.find_children("*", "Button", true, false)
	if hud._menu_kind == "start":
		buttons.append(hud._start.settings_button)   # 처음 화면은 오른쪽 위
	for b in buttons:
		if b is Button and not b.is_queued_for_deletion() and b.text.begins_with("설정"):
			b.pressed.emit()
	hud.menu_choice.disconnect(cb)
	hud.menu_choice.connect(_game._on_menu_choice)
	return choice in got


func _sun() -> DirectionalLight3D:
	for c in _game.get_children():
		if c is DirectionalLight3D:
			return c
	return null


func _shot(name: String) -> void:
	if _dir == "":
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, name])


func _finish() -> void:
	GameSettings.reset_keys()
	if _backup != "":
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_string(_backup)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	if _profile_backup != "":
		var f := FileAccess.open(PlayerProfile.PATH, FileAccess.WRITE)
		f.store_string(_profile_backup)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProfile.PATH))
	print("SETTINGS => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
