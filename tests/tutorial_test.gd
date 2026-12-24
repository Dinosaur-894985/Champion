extends SceneTree
## 튜토리얼 점검: 점검 봇이 16단계를 차례로 직접 해내서 끝까지 가는지 본다.
## (걷기, 점프, 달리기, 슬라이딩, 두 번 눌러 피하기, 연속기, 공격 방향, 보조 동작,
##  막기, 완벽 막기, 바로 반격, 공격 피하기, 잡기, 특수 스킬, 필살기, 감정 표현) + 메뉴 버튼.
## 실행: godot --headless --fixed-fps 60 -s res://tests/tutorial_test.gd
## 무기·스킬 바꾸기: -- weapon=shuriken skills=steal,swap

const GAME := preload("res://scenes/main.tscn")
const STEP_LIMIT := 60.0 * 25   # 한 단계에 25초 넘게 걸리면 실패

var _fail := []
var _game: Game
var _tut: Tutorial
var _f := 0
var _step_f := 0
var _last_index := -1
var _hold := 0
var _done := false
var _end_f := -1
var _weapon := "sword"
var _skills := ["wall", "haste"]
var _backup := ""
var _guarded := false
var _replied := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("weapon="):
			_weapon = a.substr(7)
		elif a.begins_with("skills="):
			_skills = Array(a.substr(7).split(","))
	# 내 컴퓨터에서 돌려도 원래 기록이 남도록 잠깐 비켜 둔다
	if FileAccess.file_exists(Tutorial.SAVE_PATH):
		_backup = FileAccess.get_file_as_string(Tutorial.SAVE_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.SAVE_PATH))
	var b := CharacterBuild.preset("검객")
	b.weapon = _weapon
	b.skills.assign(_skills)
	Game.test_player_build = b
	Game.map_choice = "d"   # 다른 맵을 골라 둬도 튜토리얼은 늘 A 맵
	Game.next_mode = "tutorial"
	_game = GAME.instantiate()
	root.add_child(_game)


func _check(name: String, ok: bool, info := "") -> void:
	print("TUTORIAL %-30s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "block", "crouch"]:
		Input.action_release(a)


func _process(_delta: float) -> bool:
	_f += 1
	if _f == 2:
		_tut = _game.tutorial
		_check("튜토리얼 시작", _tut != null and _tut.index == 0 and _game.duelist.tutor and not _game.duelist.active)
		_check("허수아비 3개", _dummies() == 3)
		_check("조작법 글 숨김", not _game.hud._help.visible)
		_check("튜토리얼은 늘 A 맵", _game.arena.layout == "a" and _game.arena.theme == "sky")
		# 예전 저장값(경기장 + 배치)을 맵으로 옮기기
		_check("예전 저장값 → 맵", Game.old_choice_to_map("snow", "b") == "d" and Game.old_choice_to_map("garden", "a") == "c"
				and Game.old_choice_to_map("sky", "b") == "b" and Game.old_choice_to_map("sky", "random") == "random"
				and Game.old_choice_to_map("random", "a") == "random" and Game.old_choice_to_map("sky", "x") == "a")
	if _tut == null or _f < 40:
		return false
	if _game.duelist.rig.get_node_or_null("EmoteBubble") != null:
		_replied = true
	if _done:
		if _f - _end_f == 150:
			_check("끝나면 메뉴", _game.hud._menu_kind == "tutorial_done" and get_root().get_tree().paused)
			_check("연습 상대가 인사를 받아 줌", _replied)
			_check("완료 저장", Tutorial.is_done())
			_check("처음 화면에 '다시 하기' 버튼", _menu_has("tutorial"))
			_finish()
			return true
		return false
	if _tut.index != _last_index:
		if _last_index >= 0:
			_check("%d. %s" % [_last_index + 1, Tutorial.STEPS[_last_index].title], true, "%.1f초" % (_step_f / 60.0))
		_release_all()
		_last_index = _tut.index
		if _tut.index < Tutorial.STEPS.size():
			_check_text()
		_step_f = 0
		_hold = 0
		if _tut.index >= Tutorial.STEPS.size():
			_done = true
			_end_f = _f
			return false
	_step_f += 1
	if _step_f > STEP_LIMIT:
		_check("%d. %s" % [_tut.index + 1, _tut.step.title], false, "시간 초과 %.1f/%d" % [_tut.count, _tut.step.goal])
		_finish()
		return true
	_bot(_tut.step.id)
	return false


## 안내 글에 채워지지 않은 자리표시나 빈 글이 없고, 고른 스킬만 말하나
func _check_text() -> void:
	var t: String = _tut._body.text
	if t == "" or "{" in t:
		_check("안내 글: " + _tut.step.title, false, t)
	if _tut.step.id == "jump":
		_check("점프 안내가 고른 스킬과 맞음", ("벽을 타고" in t) == _skills.has("wall")
				and ("이중 점프" in t) == _skills.has("double_jump"), t.replace("\n", " "))
	elif _tut.step.id == "skill":
		_check("쓰는 스킬 수만큼 연습", _tut.goal == float(_game.player.build.active_skills().size()))


func _dummies() -> int:
	var n := 0
	for c in _game.get_children():
		if c is TrainingDummy:
			n += 1
	return n


func _menu_has(choice: String) -> bool:
	# 처음 화면의 연습하기 묶음을 열어 보고 버튼이 있는지 본다
	_game.hud.open_home_group("train")
	for b in _game.hud._menu_buttons.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and not b.get_parent().is_queued_for_deletion() and b.text.begins_with("튜토리얼"):
			return true
	return false


func _face(target: Vector3) -> void:
	var p := _game.player
	var to := target - p.global_position
	p.rotation.y = atan2(-to.x, -to.z)


## 단계마다 사람처럼 해 본다
func _bot(id: String) -> void:
	var p := _game.player
	var d: Duelist = _game.duelist
	match id:
		"move":
			Input.action_press("move_forward")
		"jump":
			if _step_f % 50 == 1:
				Input.action_press("jump")
			elif _step_f % 50 == 6:
				Input.action_release("jump")
		"sprint":
			if _step_f == 1:
				p.global_position = Vector3(0, 0.1, 7.5)
				p.rotation.y = PI * 0.5
			p.rotation.y += 0.025   # 빙글빙글 원을 그리며 달린다 (벽, 허수아비에 막히지 않게)
			Input.action_press("move_forward")
		"slide":
			if _step_f == 1:
				p.global_position = Vector3(0, 0.1, 7.5)
				p.rotation.y = PI * 0.5
			p.rotation.y += 0.025
			Input.action_press("move_forward")
			if p._sprinting and _step_f % 30 == 0:
				p.crouch_pressed()
		"dodge":
			if _step_f % 40 == 1:
				p.try_dash(Vector2(-1 if (_step_f / 40) % 2 == 0 else 1, 0))
		"combo", "aim", "heavy":
			if id == "combo" and _step_f == 1:
				p.global_position = Vector3(0, 0.1, 2.0)   # 달리기/피하기로 멀리 갔으면 허수아비 앞으로
			var dummy := _nearest_dummy()
			if dummy == null:
				return
			_face(dummy.global_position)
			if p.global_position.distance_to(dummy.global_position) > 2.0:
				Input.action_press("move_forward")
				return
			Input.action_release("move_forward")
			if (id == "combo" or (id == "aim" and Weapons.fixed_combo(p.weapon))) and _step_f % 14 == 0:
				# 망치는 방향 대신 세 번 이어 쳐서 내려찍기
				p.attack_pressed("", 0.0)
				p.attack_released()
			elif id == "aim" and _step_f % 60 == 0:
				p.attack_pressed(AttackDir.HIGH if (_step_f / 60) % 2 == 0 else AttackDir.MID, 0.0)
				p.attack_released()
			elif id == "heavy" and _step_f % 70 == 0:
				p._request_attack("heavy")
		"block", "perfect", "riposte":
			_face(d.global_position)
			var ad := d.attack_dir()
			if ad != "" and ad != "grab":
				if id != "block":
					p.set_guard(ad)
				Input.action_press("block")
				if not p.blocking:
					p.block_pressed()
			elif p.blocking and _hold <= 0:
				Input.action_release("block")
			if id == "riposte" and p._riposte_t > 0.0:
				Input.action_release("block")
				p.attack_pressed("", 0.0)
				p.attack_released()
		"evade":
			_face(d.global_position)
			if d.state == "windup" and d.windup_progress() > 0.93:
				p.try_dash(Vector2(1, 0))
		"grab":
			_face(d.global_position)
			if d.state == "block":
				_guarded = true
			if p.global_position.distance_to(d.global_position) > 1.8:
				Input.action_press("move_forward")
				return
			Input.action_release("move_forward")
			if _step_f % 40 == 0:
				p.try_grab()
		"skill":
			_face(d.global_position)
			# 안내에 나온 스킬을 하나씩 쓴다 (안 되면 조금 뒤 다시)
			if _step_f % 60 == 10:
				var act := p.build.active_skills()
				for i in act.size():
					if not _tut._seen.has(act[i]):
						_check("지금 할 스킬을 안내", str(CharacterBuild.SKILLS[act[i]].name) in _tut._body.text, act[i])
						if act[i] == "barricade":
							p.head.rotation.x = -0.25
						elif act[i] == "grapple":
							# 안내대로 상대 말고 떨어진 벽을 찾아 본다
							for k in 24:
								p.rotation.y += TAU / 24.0
								p.camera.force_update_transform()
								if not p._grapple_aim().is_empty() and p._grapple_aim().body == null:
									break
						p.use_skill_slot(i)
						break
		"special":
			_face(d.global_position)
			if _step_f == 30:
				_check("필살기 게이지 가득", p.special_ready())
				p.try_special()
		"emote":
			if _step_f == 1:
				_check("잡기 연습 상대가 막고 있었음", _guarded)
				_check("잡기 뒤엔 막기를 풂", not d.tutor_guard)
			# 사람처럼: C 를 꾹 눌러 메뉴를 열고, 위(인사)로 움직이고, 뗀다
			if _step_f % 90 == 20:
				p.emotes.press()
			elif _step_f % 90 == 50:
				_check("감정 표현 메뉴가 열림", p.emotes.open)
				p.emotes.motion(Vector2(0, -80))
			elif _step_f % 90 == 55:
				p.emotes.release()


func _nearest_dummy() -> Node3D:
	var best: Node3D = null
	for c in _game.get_children():
		if c is TrainingDummy and not c.is_queued_for_deletion():
			if best == null or c.global_position.distance_to(_game.player.global_position) < best.global_position.distance_to(_game.player.global_position):
				best = c
	return best


func _finish() -> void:
	_release_all()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.SAVE_PATH))
	if _backup != "":
		var f := FileAccess.open(Tutorial.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_backup)
	print("TUTORIAL => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
