class_name GameSettings
extends RefCounted
## 게임 설정: 마우스 감도, 조작키, 화질. user://settings.cfg 에 저장되어 다음에 켜도 그대로다.
## (소리 크기도 같은 파일의 "volume" 칸에 scripts/audio/audio_director.gd 가 저장한다.)
## 장면을 다시 불러와도(다시 대결) 값이 남도록 전부 static 이다.
##
## - 조작키: ACTIONS 의 각 행동에 키/마우스 버튼을 하나 이상 묶는다. 한 키는 한 행동에만.
## - 화질: QUALITY 표 ("low"/"medium"/"high"). main.gd 가 하늘과 해를 만들 때 register_world 로 알려 준다.

const PATH := "user://settings.cfg"
## 기본 키 배치 판 번호 (바뀌면 예전 저장 키 중 겹치는 것을 새 기본으로 돌린다)
const KEYS_VERSION := 3

## 바꿀 수 있는 행동: [이름, 화면에 보일 이름, 기본 키들]
## 기본 키는 "key:키번호" 또는 "mouse:버튼번호".
const ACTIONS := [
	["move_forward", "앞으로", ["key:%d" % KEY_W, "key:%d" % KEY_UP]],
	["move_back", "뒤로", ["key:%d" % KEY_S, "key:%d" % KEY_DOWN]],
	["move_left", "왼쪽", ["key:%d" % KEY_A, "key:%d" % KEY_LEFT]],
	["move_right", "오른쪽", ["key:%d" % KEY_D, "key:%d" % KEY_RIGHT]],
	["jump", "점프", ["key:%d" % KEY_SPACE]],
	["crouch", "앉기 / 슬라이딩", ["key:%d" % KEY_CTRL, "key:%d" % KEY_V]],
	["emote", "감정 표현 (꾹) / 슬라이딩 (톡)", ["key:%d" % KEY_C]],
	["attack", "공격", ["mouse:%d" % MOUSE_BUTTON_LEFT]],
	["block", "막기", ["mouse:%d" % MOUSE_BUTTON_RIGHT]],
	["heavy_attack", "보조 동작 (내려찍기·던지기·사슬·빠른 한 발)", ["key:%d" % KEY_Q]],
	["grab", "잡기", ["key:%d" % KEY_F]],
	["skill1", "스킬 1", ["key:%d" % KEY_SHIFT]],
	["skill2", "스킬 2", ["key:%d" % KEY_E]],
	["special", "무기 필살기", ["key:%d" % KEY_R]],
]
## 누르고 있어야 하는 행동은 마우스 휠에 묶을 수 없다 (휠은 '딸깍' 한 번뿐이라)
const HELD := ["move_forward", "move_back", "move_left", "move_right", "crouch", "emote", "attack", "block"]

## 화질 단계. shadow: 해 그림자 (0 = 끔), soft: 그림자 테두리 부드럽게(0~5),
## msaa: 물체 테두리 계단 줄이기, scale: 3D 화면 해상도 (낮으면 빠름. 웹은 항상 1)
const QUALITY := {
	"low": {"name": "낮음", "desc": "그림자·빛 번짐·표면 무늬·외곽선을 끄고 화면을 조금 거칠게 그려요. 느린 컴퓨터용",
		"shadow": 0, "soft": 0, "ssao": false, "glow": false, "msaa": Viewport.MSAA_DISABLED, "scale": 0.75},
	"medium": {"name": "보통", "desc": "그림자는 조금 거칠게, 구석 그늘은 꺼요",
		"shadow": 2048, "soft": 1, "ssao": false, "glow": true, "msaa": Viewport.MSAA_2X, "scale": 1.0, "smaa": true},
	"high": {"name": "높음", "desc": "부드러운 그림자, 구석 그늘, 빛 번짐 모두 켜요 (기본)",
		"shadow": 4096, "soft": 3, "ssao": true, "glow": true, "msaa": Viewport.MSAA_2X, "scale": 1.0, "smaa": true},
	"ultra": {"name": "최고", "desc": "테두리 계단을 더 매끄럽게, 그림자도 가장 곱고, 벽에 반사된 빛까지 그려요. 좋은 그래픽 카드용",
		"shadow": 4096, "soft": 4, "ssao": true, "glow": true, "msaa": Viewport.MSAA_4X, "scale": 1.0, "ssil": true, "smaa": true},
}
const QUALITY_ORDER := ["low", "medium", "high", "ultra"]

## 화면 방식: 창 / 테두리 없는 전체 화면(다른 창으로 바로 넘어가기 좋음) / 전체 화면(가장 빠름)
const WINDOW_MODES := {
	"windowed": {"name": "창", "desc": "창 크기를 아래 해상도로 정해요"},
	"borderless": {"name": "테두리 없는 전체 화면", "desc": "화면을 꽉 채우고, Alt+Tab 으로 다른 창에 바로 넘어가요"},
	"fullscreen": {"name": "전체 화면", "desc": "화면을 꽉 채우고 게임만 그려요. 가장 빠를 수 있어요"},
}
const WINDOW_ORDER := ["windowed", "borderless", "fullscreen"]
## 고를 수 있는 해상도 (모니터보다 큰 것은 목록에서 뺀다). Vector2i.ZERO = 기본
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160)]
## 창 모드에서 해상도를 '모니터 크기' 로 두었을 때 쓸 창 크기
const DEFAULT_WINDOW := Vector2i(1600, 900)
## 최대 초당 화면 수 (0 = 제한 없음)
const FPS_CAPS := [0, 60, 120, 144, 165, 240]

const SENS_MIN := 0.2
const SENS_MAX := 3.0
const FOV_MIN := 65.0
const FOV_MAX := 100.0
const FOV_DEFAULT := 78.0

## 마우스 감도 배율 (1 = 기본)
static var mouse_sens := 1.0
static var invert_y := false
## 시야 넓이 (도). 달리기 등에서 넓어지는 효과는 이 값 위에 더해진다.
static var fov := FOV_DEFAULT
static var quality := "high"
## "windowed" / "borderless" / "fullscreen" (WINDOW_MODES)
static var window_mode := "windowed"
## 해상도. ZERO = 기본 (창: 1600×900, 전체 화면: 모니터 크기). 창 모드: 창 크기, 전체 화면: 3D 를 이 크기로 그려 늘린다 (낮으면 빠름)
static var resolution := Vector2i.ZERO
## 수직 동기화: 화면 찢어짐을 막는다 (켜면 모니터 주사율까지만 그린다)
static var vsync := true
## 최대 초당 화면 수 (0 = 제한 없음)
static var max_fps := 0
static var show_fps := false
## 휘두를 때 남는 빛 자취(검기). 끄면 자취 없이 칼만 보인다 (맞는 순간 멈춤은 그대로)
static var trails := true
## 화면 흔들림: 걸을 때 흔들림, 착지 눌림, 옆걸음 기울기, 손이 늦게 따라오기. 멀미가 나면 끈다
static var view_motion := true
## 얇은 외곽선 (화질 '보통' 이상, 웹 제외)
static var outline := true
## 행동 이름 -> ["key:87", "mouse:1", ...]. 비어 있으면 기본 키.
static var bindings := {}

static var _loaded := false
static var _env: Environment
static var _sun: DirectionalLight3D
static var _fill: DirectionalLight3D
static var _outline: Node3D


## 처음 부를 때 저장된 설정을 읽는다
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		quality = auto_quality()
		return
	mouse_sens = clampf(float(cfg.get_value("controls", "mouse_sens", 1.0)), SENS_MIN, SENS_MAX)
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	fov = clampf(float(cfg.get_value("controls", "fov", FOV_DEFAULT)), FOV_MIN, FOV_MAX)
	# 화질을 한 번도 안 골랐으면 이 컴퓨터에 맞춰 고른다
	var q := str(cfg.get_value("graphics", "quality", ""))
	quality = q if QUALITY.has(q) else auto_quality()
	var wm := str(cfg.get_value("display", "window_mode", ""))
	if wm == "":
		# 예전 설정 파일: 전체 화면 켜기/끄기 하나뿐이었다
		wm = "borderless" if bool(cfg.get_value("graphics", "fullscreen", false)) else "windowed"
	window_mode = wm if WINDOW_MODES.has(wm) else "windowed"
	var res = cfg.get_value("display", "resolution", Vector2i.ZERO)
	resolution = res if res is Vector2i and (res == Vector2i.ZERO or RESOLUTIONS.has(res)) else Vector2i.ZERO
	vsync = bool(cfg.get_value("display", "vsync", true))
	var cap := int(cfg.get_value("display", "max_fps", 0))
	max_fps = cap if cap in FPS_CAPS else 0
	show_fps = bool(cfg.get_value("graphics", "show_fps", false))
	trails = bool(cfg.get_value("graphics", "trails", true))
	view_motion = bool(cfg.get_value("graphics", "view_motion", true))
	outline = bool(cfg.get_value("graphics", "outline", true))
	bindings = {}
	# 키 배치 2판 (2026-11-30): 달리기 키 없음(앞으로 가면 저절로 달림), 스킬 Shift/E, 필살기 R, 보조 동작 Q. 예전에 저장된 이 네 행동의 키는 새 기본으로 돌린다
	var version := int(cfg.get_value("controls", "keys_version", 1))
	if cfg.has_section("keys"):
		for a in cfg.get_section_keys("keys"):
			var list = cfg.get_value("keys", a, [])
			if version < 2 and a in ["heavy_attack", "skill1", "skill2", "special"]:
				continue
			if _action_index(a) >= 0 and list is Array and not list.is_empty():
				var good := []
				for code in list:
					if _make_event(str(code)) != null:
						good.append(str(code))
				if not good.is_empty():
					bindings[a] = good
	if version < 3:
		_make_room_for_emote()


## 키 배치 3판 (2026-12-23): C 를 꾹 누르면 감정 표현, 앉기는 왼쪽 Ctrl (웹은 V). 예전에 저장된 키와 겹치지 않게 자리를 만든다
static func _make_room_for_emote() -> void:
	var c := "key:%d" % KEY_C
	if bindings.has("crouch"):
		var list: Array = bindings.crouch
		list.erase(c)   # 앉기만 쓰던 C 는 감정 표현에 넘긴다 (톡 치면 여전히 슬라이딩)
		if list.is_empty():
			bindings.erase("crouch")
	for a in ["crouch", "emote"]:
		if bindings.has(a):
			continue
		# 내가 다른 행동에 묶어 둔 키는 건드리지 않고, 남는 키를 쓴다
		var used := []
		for other in bindings:
			used.append_array(bindings[other])
		var mine: Array = codes_for(a).filter(func(k): return not k in used)
		if mine.size() == codes_for(a).size():
			continue
		if mine.is_empty():
			for k in [KEY_X, KEY_Z, KEY_T, KEY_G, KEY_B, KEY_H]:
				if not ("key:%d" % k) in used:
					mine = ["key:%d" % k]
					break
		bindings[a] = mine


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)   # 소리 크기 등 다른 칸은 그대로 둔다
	cfg.set_value("controls", "mouse_sens", mouse_sens)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "fov", fov)
	cfg.set_value("controls", "keys_version", KEYS_VERSION)
	cfg.set_value("graphics", "quality", quality)
	if cfg.has_section_key("graphics", "fullscreen"):
		cfg.erase_section_key("graphics", "fullscreen")   # 예전 칸 (이제 display 칸의 window_mode)
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "max_fps", max_fps)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.set_value("graphics", "trails", trails)
	cfg.set_value("graphics", "view_motion", view_motion)
	cfg.set_value("graphics", "outline", outline)
	if cfg.has_section("keys"):
		cfg.erase_section("keys")
	for a in bindings:
		cfg.set_value("keys", a, bindings[a])
	cfg.save(PATH)


# ---------------- 조작키 ----------------

## 모든 행동을 InputMap 에 (다시) 등록한다
static func apply_inputs() -> void:
	ensure_loaded()
	for row in ACTIONS:
		var a: String = row[0]
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		InputMap.action_erase_events(a)
		for code in codes_for(a):
			var ev := _make_event(code)
			if ev:
				InputMap.action_add_event(a, ev)


## 이 행동에 지금 묶인 키들
static func codes_for(action: String) -> Array:
	ensure_loaded()
	if bindings.has(action):
		return bindings[action]
	var i := _action_index(action)
	if i < 0:
		return []
	var list: Array = ACTIONS[i][2].duplicate()
	# 웹에서는 Ctrl+W 가 탭을 닫아 버리므로 Ctrl 은 쓰지 않는다 (앉기는 V 만 남는다)
	if OS.has_feature("web"):
		list.erase("key:%d" % KEY_CTRL)
	return list


## 키/버튼 입력을 저장용 글자로. 묶을 수 없는 입력이면 "".
static func code_from_event(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		if k == KEY_NONE or k == KEY_ESCAPE:
			return ""
		return "key:%d" % k
	if ev is InputEventMouseButton:
		return "mouse:%d" % ev.button_index
	return ""


## 묶을 수 없는 이유 (괜찮으면 "")
static func reject_reason(action: String, code: String) -> String:
	if code == "":
		return "그 키는 쓸 수 없어요"
	if code.begins_with("mouse:"):
		var b := int(code.substr(6))
		if b in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] \
				and action in HELD:
			return "누르고 있어야 하는 행동은 마우스 휠에 둘 수 없어요"
	if OS.has_feature("web") and code in ["key:%d" % KEY_CTRL, "key:%d" % KEY_META]:
		return "웹에서는 Ctrl 을 쓰면 브라우저 탭이 닫힐 수 있어요"
	return ""


## action 을 code 하나로 바꾼다. 다른 행동이 이 키를 쓰고 있었으면 그 행동은
## 이 행동이 쓰던 키를 넘겨받는다 (서로 맞바꿈). 바뀐 다른 행동 이름을 돌려준다 ("" = 없음).
static func rebind(action: String, code: String) -> String:
	ensure_loaded()
	var old: Array = codes_for(action)
	var swapped := ""
	for row in ACTIONS:
		var other: String = row[0]
		if other == action:
			continue
		var list: Array = codes_for(other).duplicate()
		if not code in list:
			continue
		list.erase(code)
		if list.is_empty():
			# 그 행동에 다른 키가 없으면 내 예전 키를 준다
			for c in old:
				if c != code and reject_reason(other, c) == "":
					list.append(c)
					break
		bindings[other] = list
		swapped = other
	bindings[action] = [code]
	apply_inputs()
	save()
	return swapped


static func reset_keys() -> void:
	bindings = {}
	apply_inputs()
	save()


static func action_title(action: String) -> String:
	var i := _action_index(action)
	return ACTIONS[i][1] if i >= 0 else action


## 화면에 보일 키 이름. 예) "Q", "왼쪽 클릭", "Q / E"
static func key_label(action: String, all := false) -> String:
	var list := codes_for(action)
	if list.is_empty():
		return "(없음)"
	if not all:
		return code_label(list[0])
	var names := []
	for c in list:
		names.append(code_label(c))
	return " / ".join(names)


## 이동 네 방향을 한 번에. 기본이면 "W A S D"
static func move_label() -> String:
	return "%s %s %s %s" % [key_label("move_forward"), key_label("move_left"), key_label("move_back"), key_label("move_right")]


static func code_label(code: String) -> String:
	if code.begins_with("mouse:"):
		match int(code.substr(6)):
			MOUSE_BUTTON_LEFT: return "왼쪽 클릭"
			MOUSE_BUTTON_RIGHT: return "오른쪽 클릭"
			MOUSE_BUTTON_MIDDLE: return "휠 클릭"
			MOUSE_BUTTON_WHEEL_UP: return "휠 위로"
			MOUSE_BUTTON_WHEEL_DOWN: return "휠 아래로"
			MOUSE_BUTTON_WHEEL_LEFT: return "휠 왼쪽"
			MOUSE_BUTTON_WHEEL_RIGHT: return "휠 오른쪽"
			MOUSE_BUTTON_XBUTTON1: return "마우스 옆 버튼 1"
			MOUSE_BUTTON_XBUTTON2: return "마우스 옆 버튼 2"
		return "마우스 버튼 %s" % code.substr(6)
	var k := int(code.substr(4))
	match k:
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_CTRL: return "Ctrl"
		KEY_SHIFT: return "Shift"
		KEY_ALT: return "Alt"
	var s := OS.get_keycode_string(k)
	return s if s != "" else "키 %d" % k


## 글 속의 {행동이름} 을 지금 키 이름으로 바꾼다. {move} 는 이동 네 방향.
static func fill(text: String) -> String:
	var out := text.replace("{move}", move_label())
	for row in ACTIONS:
		out = out.replace("{%s}" % row[0], key_label(row[0]))
	return out


static func _action_index(action: String) -> int:
	for i in ACTIONS.size():
		if ACTIONS[i][0] == action:
			return i
	return -1


static func _make_event(code: String) -> InputEvent:
	if code.begins_with("key:"):
		var k := int(code.substr(4))
		if k <= 0:
			return null
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		return ev
	if code.begins_with("mouse:"):
		var b := int(code.substr(6))
		if b <= 0:
			return null
		var ev := InputEventMouseButton.new()
		ev.button_index = b
		return ev
	return null


# ---------------- 화질 ----------------

## main.gd 가 하늘(Environment)과 해를 만든 뒤 알려 준다
static func register_world(env: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D = null, outline_node: Node3D = null) -> void:
	_env = env
	_sun = sun
	_fill = fill
	_outline = outline_node
	apply_graphics()


## 처음 켤 때 고를 화질 (설정에서 언제든 바꿀 수 있다). 기본은 '높음' (2026-12-05 사용자: 퀄리티 우선).
## 그래픽 카드 없이 CPU 로 그리는 컴퓨터만 '낮음'으로 시작한다 (높음은 거의 멈춘 듯 느리다)
static func auto_quality() -> String:
	if DisplayServer.get_name() != "headless" and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU:
		return "low"
	return "high"


## 외곽선을 그리나 (설정에서 켰고, 화질 '낮음'이 아니고, 웹이 아닐 때)
static func outline_on() -> bool:
	return outline and quality != "low" and not is_compat()


static func is_compat() -> bool:
	return RenderingServer.get_rendering_device() == null


static func apply_graphics() -> void:
	ensure_loaded()
	var q: Dictionary = QUALITY[quality]
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var vp := tree.root
	# 외곽선은 깊이·면 방향 그림을 읽어야 하는데, MSAA 를 켜면 못 읽는다 → 외곽선을 쓰면 MSAA 대신 SMAA 로만 매끄럽게
	vp.msaa_3d = Viewport.MSAA_DISABLED if outline_on() else q.msaa
	# SMAA: 칼날·난간 같은 가는 선과 반짝이는 면의 계단을 한 번 더 매끄럽게 (가볍다, Godot 4.5+)
	# (웹 호환 렌더러는 SMAA 를 못 써서 켜면 경고만 남는다)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q.get("smaa", false) and not is_compat() else Viewport.SCREEN_SPACE_AA_DISABLED
	if not is_compat():
		# 웹(호환 렌더러)은 해상도 낮추기를 지원하지 않는다.
		# 전체 화면에서 해상도를 모니터보다 낮게 골랐으면 3D 를 그만큼 작게 그려 늘린다 (글자·메뉴는 그대로 선명)
		var scale: float = q.scale * render_scale()
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = scale
	if q.shadow > 0:
		RenderingServer.directional_shadow_atlas_set_size(q.shadow, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(q.soft)
	if is_instance_valid(_sun):
		_sun.shadow_enabled = q.shadow > 0
	if _env:
		_env.ssao_enabled = q.ssao
		_env.glow_enabled = q.glow
		# 간접광(벽에 반사된 빛이 옆을 물들임): 좋은 그래픽 카드용 '최고'에서만, 웹은 지원 안 함
		_env.ssil_enabled = q.get("ssil", false) and not is_compat()
		_env.ssil_radius = 4.0
		_env.ssil_intensity = 0.8
	if is_instance_valid(_fill):
		_fill.visible = quality != "low"
	if is_instance_valid(_outline):
		_outline.visible = outline_on()
	if is_instance_valid(_sun):
		# 그림자 단계 수: 가까운 곳을 더 곱게 (보통 이하는 두 단계로 가볍게)
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality in ["high", "ultra"] and not is_compat() \
				else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		# 웹(호환 렌더러)은 그림자 단계마다 경기장 전체를 한 번 더 그려서, 네 단계면 그리는 횟수·삼각형이 거의 세 배가 된다
		# (2026-12-18 잰 값: A 맵 1대1 그리는 횟수 737 → 549, 삼각형 118만 → 82만).
		# 그래서 웹은 두 단계로 그리되, 가까운 단계를 싸우는 거리(약 15m)까지 넓혀 캐릭터·기둥 그림자는 그대로 또렷하게 둔다.
		_sun.directional_shadow_split_1 = 0.22 if is_compat() else 0.1


# ---------------- 화면 (창 모드 · 해상도 · 수직 동기화 · 최대 FPS) ----------------

## 창 모드·해상도를 바꿀 수 있나 (웹은 브라우저가 정한다, 점검용 headless 는 창이 없다)
static func can_change_window() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() != "headless"


## 게임 창이 있는 모니터 크기
static func screen_size() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1920, 1080)
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


## 이 모니터에서 고를 수 있는 해상도 (맨 앞은 ZERO = 모니터 크기 그대로)
static func resolution_choices() -> Array:
	var scr := screen_size()
	var out: Array = [Vector2i.ZERO]
	for r in RESOLUTIONS:
		if r.x <= scr.x and r.y <= scr.y and r != scr:
			out.append(r)
	return out


static func resolution_label(r: Vector2i) -> String:
	if r == Vector2i.ZERO:
		if window_mode == "windowed":
			return "기본 (%d × %d)" % [DEFAULT_WINDOW.x, DEFAULT_WINDOW.y]
		var scr := screen_size()
		return "모니터 크기 (%d × %d)" % [scr.x, scr.y]
	return "%d × %d" % [r.x, r.y]


## 전체 화면에서 3D 를 그릴 크기 비율 (창 모드는 창 크기 자체가 해상도라 1)
static func render_scale() -> float:
	if window_mode == "windowed" or resolution == Vector2i.ZERO or not can_change_window():
		return 1.0
	var scr := screen_size()
	return clampf(float(resolution.y) / maxf(scr.y, 1.0), 0.33, 1.0)


## 창 모드 · 해상도 · 수직 동기화 · 최대 FPS 를 적용한다.
## 웹에서는 전체 화면을 버튼을 누른 순간에만 브라우저가 허락해서, 창은 건드리지 않는다 (F11).
static func apply_window() -> void:
	ensure_loaded()
	Engine.max_fps = max_fps
	if not can_change_window():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var want: DisplayServer.WindowMode = {
		"windowed": DisplayServer.WINDOW_MODE_WINDOWED,
		"borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,   # Godot 4 의 '전체 화면' = 테두리 없는 창
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
	}[window_mode]
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
		# 창 모드를 바꾼 직후 창이 뒤로 밀려 입력을 못 받는 일이 없게 앞으로 가져온다
		DisplayServer.window_move_to_foreground()
	if want == DisplayServer.WINDOW_MODE_WINDOWED:
		var size := resolution if resolution != Vector2i.ZERO else DEFAULT_WINDOW
		# 작업 표시줄 등을 뺀 크기를 넘지 않게 (창 테두리가 화면 밖으로 나가지 않게)
		var screen := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen)
		if usable.size.x <= 0:
			usable = Rect2i(DisplayServer.screen_get_position(screen), screen_size())
		size = Vector2i(mini(size.x, usable.size.x), mini(size.y, usable.size.y))
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(usable.position + (usable.size - size) / 2)
	apply_graphics()


## 게임을 켤 때 한 번 (main.gd)
static func apply_startup() -> void:
	apply_inputs()
	apply_window()
