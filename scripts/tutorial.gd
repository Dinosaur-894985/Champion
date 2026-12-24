class_name Tutorial
extends Node
## 튜토리얼: 단계마다 짧은 안내를 보여 주고, 직접 해내면 다음 단계로 넘어간다.
## 다섯 장(CHAPTERS): 움직이기 → 공격 → 막기와 반격 → 스킬과 필살기 → 감정 표현. 처음 하는 사람이 5분 안에 끝내는 길이.
## 앞의 두 장은 허수아비, 그 뒤는 천천히 공격하는 연습 상대와 한다.
## Enter: 이 단계 건너뛰기 · Esc: 메뉴(건너뛰기, 그만두기)
##
## 단계 표 STEPS 에 줄을 더하면 새 단계가 생긴다. 해낸 것 세기는 _count_* 함수들.

signal finished

const SAVE_PATH := Progress.PATH
const NEXT_DELAY := 1.1   # 해낸 뒤 다음 단계로 넘어가기까지 (칭찬을 읽을 시간)

const EMOTE_DELAY := 2.4  # 감정 표현 뒤에는 연습 상대가 받아 주는 것까지 보고 끝낸다

## 어디를 보고 써야 하는 스킬 (나머지는 그냥 누르면 된다)
const SKILL_HOW := {
	"grapple": "상대 말고 조금 떨어진 벽이나 기둥을 보고 ",   # 바짝 붙은 상대에게는 줄이 안 걸린다
	"mark": "연습 상대를 보고 ", "swap": "연습 상대를 보고 ", "steal": "연습 상대를 보고 ",
}

const CHAPTERS := {"move": "움직이기", "attack": "공격하기", "guard": "막기와 반격", "power": "스킬과 필살기", "emote": "감정 표현"}

## id, 장, 제목, 안내(키 이름은 {행동} 자리표시), 몇 번 해야 하나, 연습 상대가 나오나
const STEPS := [
	{"id": "move", "ch": "move", "title": "둘러보기와 걷기", "goal": 5,
		"text": "마우스로 둘러보고 {move} 로 걸어 보세요."},
	{"id": "jump", "ch": "move", "title": "점프", "goal": 2, "text": ""},   # 벽타기·이중 점프를 골랐으면 그것도 알려 준다 (_jump_text)
	{"id": "sprint", "ch": "move", "title": "달리기", "goal": 1.5,
		"text": "{move_forward} 를 계속 누르고 있으면 저절로 빨라져 달려요.\n옆이나 뒤로는 걸어요."},
	{"id": "slide", "ch": "move", "title": "슬라이딩", "goal": 1,
		"text": "달리다가 {crouch} 를 누르면 낮게 미끄러져요. {emote} 를 톡 쳐도 돼요.\n미끄러지는 중에 {jump} 로 멀리 뛰거나, {attack} 으로 다리를 걸 수 있어요."},
	{"id": "dodge", "ch": "move", "title": "피하기", "goal": 2,
		"text": "{move_left} / {move_right} / {move_back} 를 빠르게 두 번 누르면 그쪽으로 휙 피해요.\n피하는 순간에는 공격에 맞지 않아요."},
	{"id": "combo", "ch": "attack", "title": "베기와 연속기", "goal": 1,
		"text": "허수아비 앞으로 가서 {attack} 을 리듬 있게 이어 누르세요.\n세 번 이어지면 연속기! 이어 누를 때 마우스를 위/아래로 움직이면 기술이 바뀌어요."},
	{"id": "aim", "ch": "attack", "title": "공격 방향", "goal": 2,
		"text": "마우스를 살짝 위로 올리며 {attack} = 내려베기\n살짝 아래로 내리며 {attack} = 찌르기\n상대는 같은 방향으로 막아야 하니, 방향을 섞으면 잘 안 막혀요."},
	{"id": "heavy", "ch": "attack", "title": "보조 동작", "goal": 1, "text": ""},   # 무기마다 다르다 (_heavy_text)
	{"id": "block", "ch": "guard", "title": "막기", "goal": 1, "partner": true, "attacks": true,
		"text": "이제 연습 상대가 천천히 공격해요.\n상대 칼이 빛나면 {block} 을 꾹 누르세요. 그냥 막기만 해도 피해가 절반이에요."},
	{"id": "perfect", "ch": "guard", "title": "완벽 막기", "goal": 2, "partner": true, "attacks": true,
		"text": "막는 방향까지 맞추면 완벽 막기: 피해 0, 상대는 휘청!\n{block} 을 누른 채 마우스를 공격 쪽(위 / 옆 / 아래)으로 살짝 움직여요."},
	{"id": "riposte", "ch": "guard", "title": "바로 반격", "goal": 1, "partner": true, "attacks": true, "gap": 1.3,
		"text": "완벽 막기 바로 뒤에 {attack} 을 누르면 준비 동작 없이 '바로 반격!'\n막고 → 곧바로 베기."},
	{"id": "evade", "ch": "guard", "title": "공격 피하기", "goal": 1, "partner": true, "attacks": true, "gap": 1.3,
		"text": "막는 대신 피해도 돼요. 칼이 빛나다 휘두르는 순간\n{move_left} 나 {move_right} 를 두 번! 아슬하게 피하면 반격 기회가 생겨요."},
	{"id": "grab", "ch": "guard", "title": "잡아 던지기", "goal": 1, "partner": true,
		"text": "막기만 하는 상대는 바짝 다가가 {grab} 로 잡아 던지세요.\n대신 상대가 공격하는 중이면 잡기가 끊겨요."},
	{"id": "skill", "ch": "power", "title": "특수 스킬", "goal": 1, "partner": true, "text": ""},   # 고른 스킬을 하나씩 (_skill_text). 쓰는 스킬이 없으면 건너뛴다
	{"id": "special", "ch": "power", "title": "필살기", "goal": 1, "partner": true, "text": ""},   # 무기마다 다르다 (_special_text)
	{"id": "emote", "ch": "emote", "title": "감정 표현", "goal": 1, "partner": true,
		"text": "{emote} 를 꾹 누르면 둥근 메뉴가 열려요. 누른 채 마우스로 고르고, 떼면 해요.\n연습 상대에게 인사해 보세요. 온라인에서는 친구 화면에도 보여요."},
]

var game: Game
var player: Player
var hud: CanvasLayer
var partner: Duelist

var index := -1
var count := 0.0           # 이번 단계에서 해낸 만큼
var step: Dictionary = {}
var goal := 1.0            # 이번 단계에서 해야 하는 만큼
var _wait := -1.0          # 해냈다: 이 시간이 지나면 다음 단계
var _seen := {}            # 이번 단계에서 본 것 (공격 방향 등)
var _note_t := 0.0         # 잠깐 띄운 말이 남은 시간
var _last_pos := Vector3.ZERO
var _was_floor := true

var _panel: PanelContainer
var _step_label: Label
var _title: Label
var _body: Label
var _live: Label
var _bar: ProgressBar


static func is_done() -> bool:
	return bool(Progress.get_value("tutorial", "done", false))


static func mark_done() -> void:
	Progress.set_value("tutorial", "done", true)


func setup(g: Game, p: Duelist) -> void:
	game = g
	player = g.player
	hud = g.hud
	partner = p


func _ready() -> void:
	add_to_group("key_labels")
	_build_panel()
	player.attack_started.connect(_on_attack_started)
	player.attack_received.connect(_on_attack_received)
	player.combat_event.connect(_on_combat_event)
	player.sm.changed.connect(_on_state_changed)
	player.skills.used.connect(_on_skill_used)
	player.emoted.connect(_on_emoted)
	go_to(0)


# ---------------- 단계 ----------------

func go_to(i: int) -> void:
	index = i
	count = 0.0
	_wait = -1.0
	_seen.clear()
	if index >= STEPS.size():
		_finish()
		return
	step = STEPS[index]
	goal = float(step.goal)
	if step.id == "skill" and _active_skills().is_empty():
		go_to(index + 1)   # 키로 쓰는 스킬이 없다
		return
	_last_pos = player.global_position
	_was_floor = player.is_on_floor()
	# 새 단계는 기력을 가득 채우고 시작한다
	player.stamina = player.max_stamina
	player.stamina_changed.emit(player.stamina, player.max_stamina)
	var uses_partner: bool = step.get("partner", false)
	if uses_partner:
		_wake_partner()
	partner.tutor_attacks = step.get("attacks", false)
	partner.tutor_gap = step.get("gap", 1.6)
	partner.tutor_guard = step.id == "grab"
	if step.id == "skill":
		goal = float(_active_skills().size())
		partner.skills.last_used = "haste"   # 스킬 훔치기도 연습할 수 있게
	elif step.id == "special":
		player.add_gauge(Weapons.GAUGE_MAX)
	_show_step()


func skip() -> void:
	if index < STEPS.size():
		go_to(index + 1)


func _progress(amount: float, tick := true) -> void:
	if _wait >= 0.0 or step.is_empty():
		return
	count = minf(count + amount, goal)
	_bar.value = count / goal
	if count >= goal:
		_wait = EMOTE_DELAY if step.id == "emote" else NEXT_DELAY
		_title.text = "좋아요!"
		_live.visible = false
		_title.modulate = Color(0.55, 1.0, 0.6)
		Audio.ui("ui_confirm")
	elif tick:
		Audio.ui("ui_tick")


func _finish() -> void:
	mark_done()
	partner.tutor_attacks = false
	partner.tutor_guard = false
	_panel.visible = false
	finished.emit()


func _physics_process(delta: float) -> void:
	if step.is_empty() or index >= STEPS.size():
		return
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			go_to(index + 1)
		return
	# 튜토리얼에선 쓰러지지 않는다: 체력이 줄면 다시 채운다
	if player.hp < player.max_hp * 0.5:
		player.hp = player.max_hp
		player.hp_changed.emit(player.hp, player.max_hp)
	if partner.hp < partner.max_hp * 0.5:
		partner.hp = partner.max_hp
		partner.hp_changed.emit(partner.hp, partner.max_hp)
	if step.id == "skill":
		player.stamina = player.max_stamina   # 스킬을 이어서 써 볼 수 있게
	var pos := player.global_position
	match step.id:
		"move":
			var d := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
			if player.is_on_floor() and d < 1.0:
				_progress(d, false)   # 걸은 거리(m)
		"jump":
			var floor_now := player.is_on_floor()
			if _was_floor and not floor_now and player.velocity.y > 2.0:
				_progress(1.0)
			_was_floor = floor_now
		"sprint":
			var spd := Vector2(player.velocity.x, player.velocity.z).length()
			if player._sprinting and spd > Player.WALK_SPEED + 0.3:
				_progress(delta, false)   # 달린 시간(초)
	_last_pos = pos
	# 파란 한 줄: 방금 일에 대한 말(잠깐) → 아니면 지금 도움말
	_note_t -= delta
	if _note_t <= 0.0:
		var hint := ""
		if step.get("partner", false):
			hint = _partner_hint()
		elif step.id in ["combo", "aim", "heavy", "dodge"] and player.stamina < 20.0:
			hint = "기력(노란 막대)이 바닥! 잠깐 쉬면 다시 차요"
		_live.text = hint
		_live.visible = hint != ""


## 연습 상대가 무엇을 하려는지 알려 준다 (방향 맞추기 연습용)
func _partner_hint() -> String:
	match step.id:
		"special", "skill":
			return ""
		"grab":
			return "더 바짝 다가가세요" if player.global_position.distance_to(partner.global_position) > 2.4 else "지금 잡으세요!"
		"emote":
			return "마우스를 고르고 싶은 쪽으로 움직인 다음 키를 떼세요" if player.emotes.open else ""
	var d := partner.attack_dir()
	if d == "":
		return "상대를 바라보고 기다리세요"
	if step.id in ["block", "evade"]:
		return "칼이 빛난다 — 지금!"
	match d:
		AttackDir.HIGH:
			return "위에서 내려벤다 — 막으며 마우스를 위로 살짝"
		AttackDir.MID:
			return "찌른다 — 막으며 마우스를 아래로 살짝"
	return "옆에서 벤다 — 막으며 마우스를 옆으로 살짝"


## 방금 한 일에 대한 말을 잠깐 띄운다
func _note(text: String) -> void:
	_live.text = text
	_live.visible = true
	_note_t = 1.6


func _on_attack_started(kind: String) -> void:
	if step.is_empty():
		return
	match step.id:
		"combo":
			if player._combo_step >= 3:
				_progress(1.0)
		"aim":
			if Weapons.fixed_combo(player.weapon):
				# 망치: 방향 대신 정해진 순서. 세 번째 내려찍기를 세어 준다
				if kind != "special" and player._mv(kind).get("slam", false):
					_note("내려찍기!")
					_progress(1.0)
				return
			var d: String = player._mv(kind).get("dir", "") if kind != "special" else ""
			if d in [AttackDir.HIGH, AttackDir.MID] and not _seen.has(d):
				_seen[d] = true
				_note("내려베기 했어요" if d == AttackDir.HIGH else "찌르기 했어요")
				_progress(1.0)
		"heavy":
			if kind == "heavy":
				_progress(1.0)


func _on_attack_received(result: String) -> void:
	if step.is_empty():
		return
	match step.id:
		"block":
			if result in ["wrong_guard", "blocked", "parried"]:
				_progress(1.0)
		"perfect":
			if result in ["blocked", "parried"]:
				_progress(1.0)
			elif result == "wrong_guard":
				_note("방향이 달라서 반만 막혔어요. 공격 쪽으로 마우스를!")
		"evade":
			if result == "dodged":
				_progress(1.0)


func _on_combat_event(text: String, _color: Color) -> void:
	if step.is_empty():
		return
	if step.id == "riposte" and text == "바로 반격!" or step.id == "grab" and text == "잡아 던지기!":
		_progress(1.0)


func _on_state_changed(_from: String, to: String) -> void:
	if step.is_empty():
		return
	if step.id == "dodge" and to == "dash":
		_progress(1.0)
	elif step.id == "slide" and to == "slide":
		_progress(1.0)
	elif step.id == "special" and to == "special":
		_progress(1.0)


func _on_skill_used(id: String) -> void:
	# 훔친 스킬은 'steal' 과 그 스킬, 두 번 알려 온다: 내가 고른 스킬만, 하나에 한 번씩 센다
	if step.get("id", "") != "skill" or _wait >= 0.0 or _seen.has(id):
		return
	if not _active_skills().any(func(a): return a[1] == id):
		return
	_seen[id] = true
	_progress(1.0)
	if _wait < 0.0:
		_body.text = GameSettings.fill(_step_text())   # 다음 스킬 안내로


func _on_emoted(id: String) -> void:
	if step.get("id", "") != "emote" or _wait >= 0.0:
		return
	_progress(1.0)
	await get_tree().create_timer(0.7, false).timeout
	if is_instance_valid(partner):
		partner.show_emote(Emote.REPLY[id])


## 연습 상대를 깨운다: 허수아비를 치우고, 상대가 다가온다
func _wake_partner() -> void:
	if partner.active:
		return
	for c in game.get_children():
		if c is TrainingDummy:
			var tw := c.create_tween()
			tw.tween_property(c, "scale", Vector3(0.01, 0.01, 0.01), 0.25)
			tw.tween_callback(c.queue_free)
	partner.active = true
	player.opponent = partner   # 막는 동안 상대 쪽으로 저절로 돌아본다
	hud.show_event("연습 상대 등장!", Color(1.0, 0.85, 0.45))


func _jump_text() -> String:
	var t := "{jump} 로 점프해요."
	if player.build.has("double_jump"):
		t += " 공중에서 {jump} 를 한 번 더 누르면 이중 점프!"
	if player.build.has("wall"):
		t += "\n벽을 보고 {move_forward} + {jump} 를 누르면 벽을 타고 올라요."
	return t


func _special_text() -> String:
	var sp: Dictionary = Weapons.get_weapon(player.weapon).special
	return "싸우는 동안 아래 필살기 게이지가 차요. 지금은 가득 채워 드렸어요. 상대를 보고 {special} !\n%s: %s" % [sp.name, sp.desc]


func _heavy_text() -> String:
	if player.weapon == "bow":
		return "{heavy_attack} 로 화살을 빠르게 한 발 쏴요. 왼클릭을 길게 누르면 시위를 당겨요.\n오래 당길수록 세고 빨라요. 허수아비를 맞혀 보세요."
	if player.weapon == "pistol":
		return "{heavy_attack} 로 권총을 빠르게 한 발 쏴요. 왼클릭을 길게 누르면 조준해서 센 한 발!\n여섯 발을 다 쓰면 잠깐 장전해요. 허수아비를 맞혀 보세요."
	if player.weapon == "magic":
		return "{heavy_attack} 로 마력 구슬을 쏴요. 느리지만 상대를 따라가요.\n왼클릭을 길게 누르면 큰 구슬을 모아요. 마력은 저절로 다시 차요."
	if player.weapon == "kusarigama":
		return "{heavy_attack} 로 사슬을 던져 멀리 있는 상대를 끌어와요.\n공중에서(또는 위를 보고) {heavy_attack} 를 누르면 높은 곳에 사슬을 걸고 날아가요."
	if player.weapon == "shield":
		return "{heavy_attack} 로 방패를 앞세워 밀고 들어가요. 돌진하는 동안 앞에서 오는 보통 공격은 막아 줘요.\n왼클릭을 길게 누르면 방패를 던져요. 돌아오는 길에 있는 상대도 맞아요. 허수아비에게 써 보세요."
	if player.weapon == "scythe":
		return "{heavy_attack} 로 멀리 있는 상대를 낫날에 걸어 끌어와요.\n뒤로 빠지는 상대를 걸면 더 아파요. 허수아비에게 써 보세요."
	if player.weapon == "fan":
		return "{heavy_attack} 로 돌풍을 일으켜 상대를 밀치고, 날아오는 것을 되돌려 보내요.\n공중에서 쓰면 한 번 솟구치고, 점프를 누르고 있으면 천천히 내려와요."
	if Weapons.move(player.weapon, "heavy").has("projectile"):
		return "{heavy_attack} 로 수리검을 던져요 (빛나는 떨어진 것에 다가가면 끌려와요).\n점프해서 공중에서도 던질 수 있어요."
	return "{heavy_attack} 는 느리지만 묵직한 내려찍기예요.\n막고 있는 상대의 막기를 깨뜨려요. 허수아비에게 써 보세요."


func _step_text() -> String:
	if step.id == "heavy":
		return _heavy_text()
	if Weapons.fixed_combo(player.weapon):
		if step.id == "combo":
			return "허수아비 앞으로 가서 {attack} 을 리듬 있게 세 번!\n왼쪽→오른쪽, 오른쪽→왼쪽, 그리고 내려찍기. 앞 두 번을 맞힐수록 내려찍기가 세져요."
		if step.id == "aim":
			return "망치는 방향 대신 순서가 정해져 있어요. 연속이 끊기면 첫 타부터 다시!\n세 번 이어 쳐서 내려찍기를 두 번 해 보세요."
	match step.id:
		"jump":
			return _jump_text()
		"skill":
			return _skill_text()
		"special":
			return _special_text()
	return step.text


## 키로 쓰는 내 스킬 [[칸 번호, 스킬], ...]
func _active_skills() -> Array:
	var out := []
	var act := player.build.active_skills()
	for i in act.size():
		out.append([i, act[i]])
	return out


## 아직 안 써 본 스킬 하나를 알려 준다
func _skill_text() -> String:
	for a in _active_skills():
		if not _seen.has(a[1]):
			var d: Dictionary = CharacterBuild.SKILLS[a[1]]
			var how: String = SKILL_HOW.get(a[1], "")
			return "내가 고른 특수 스킬이에요. %s{skill%d} !\n%s: %s" % [how, int(a[0]) + 1, d.name, d.desc]
	return ""


# ---------------- 화면 ----------------

func _show_step() -> void:
	_step_label.text = "튜토리얼  %d / %d   ·   %d장 %s" % [index + 1, STEPS.size(),
			CHAPTERS.keys().find(step.ch) + 1, CHAPTERS[step.ch]]
	_title.text = step.title
	_title.modulate = Color(1, 1, 1)
	var text: String = _step_text()
	_body.text = GameSettings.fill(text)
	_live.text = ""
	_live.visible = false
	_note_t = 0.0
	_bar.value = 0.0
	_panel.modulate.a = 0.0
	var tw := _panel.create_tween()
	tw.tween_property(_panel, "modulate:a", 1.0, 0.25)


## 키를 바꾸면 안내 글의 키 이름도 새로 쓴다
func refresh_keys() -> void:
	if not step.is_empty():
		var text: String = _step_text()
		_body.text = GameSettings.fill(text)


func _build_panel() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_panel(root)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.09, 0.78)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(16)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.border_color = Color(1.0, 0.8, 0.4, 0.55)
	style.border_width_left = 4
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(640, 0)
	# 화면 위 가운데
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -320
	_panel.offset_right = 320
	_panel.offset_top = 16
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_step_label = _label(14, Color(1.0, 0.8, 0.4))
	box.add_child(_step_label)
	_title = _label(28, Color(1, 1, 1))
	box.add_child(_title)
	_body = _label(18, Color(1, 1, 1, 0.92))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(596, 0)
	box.add_child(_body)
	_live = _label(18, Color(0.55, 0.9, 1.0))
	box.add_child(_live)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.8, 0.4)
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	var foot := _label(13, Color(1, 1, 1, 0.55))
	foot.text = "Enter  이 단계 건너뛰기   ·   Esc  메뉴 (튜토리얼 그만두기)"
	box.add_child(foot)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 4)
	return l


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] and _wait < 0.0:
		skip()
		get_viewport().set_input_as_handled()
