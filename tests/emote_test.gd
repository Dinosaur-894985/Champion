extends SceneTree
## 감정 표현 점검 (C 꾹 = 원형 메뉴, 톡 = 슬라이딩).
##  1) 짧게 톡: 메뉴 없이 슬라이딩 (달리는 중), 키를 떼었어도 끝까지 미끄러진다. 공중에서 톡 → 착지하며 슬라이딩
##  2) 꾹 누르면 메뉴가 열리고, 마우스는 시점 대신 칸을 고르고, 달리기는 멈추지 않는다. 떼면 그 표현을 한다
##  3) 여덟 칸이 모두 제 방향에서 골라지고, 가운데에서 떼면 아무것도 안 한다
##  4) 달리며 인사해도 빠르기가 그대로. 공격하면 바로 멈추고 공격이 나간다. 맞아도 멈춘다
##  5) 승리 포즈는 움직이면서는 안 되고, 서서 하면 내 몸을 비추다가 움직이면 1인칭으로 돌아온다
##  6) 모든 무기로 여덟 표현을 해도 끝나면 1인칭 손과 무기가 제자리로 돌아온다
##  7) 상대 AI 가 받아 준다 (떨어져 있을 때). 3인칭 몸도 끝나면 평소 자세로
##  8) 예전에 저장된 키 배치: 앉기 C 만 감정 표현으로 옮기고, 내가 바꿔 둔 다른 키는 그대로
## 실행: godot --headless --fixed-fps 60 -s res://tests/emote_test.gd   (1인칭 사진: -- shots=폴더 [weapon=무기] [emotes=cheer,bow], 3인칭은 emote_shots.gd)

const GAME := preload("res://scenes/main.tscn")

var _g: Game
var _fail := []
var _shots := ""
var _only := ""
var _emotes: Array = []


func _initialize() -> void:
	seed(3)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_shots = a.substr(6)
		elif a.begins_with("weapon="):
			_only = a.substr(7)
		elif a.begins_with("emotes="):
			_emotes = Array(a.substr(7).split(","))
	_run()


func _check(label: String, ok: bool, note := "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", label, note])
	if not ok:
		_fail.append(label)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _secs(t: float) -> void:
	await _frames(int(t * Engine.physics_ticks_per_second))


func _start(weapon: String) -> Player:
	if _g:
		_g.queue_free()
		await _frames(3)
	var b := CharacterBuild.new()
	b.weapon = weapon
	Game.test_player_build = b
	Game.record_results = false
	Game.opponent_mode = "preset"
	Game.opponent_preset = "검객"
	Game.current_opponent = null
	Game.next_mode = "duel"
	_g = GAME.instantiate()
	root.add_child(_g)
	await _frames(20)
	_g.hud.hide_menu()
	_g.fighting = true
	var p := _g.player
	p.controls_enabled = true
	_g.duelist.active = false
	_g.duelist.set_physics_process(false)
	await _frames(30)
	return p


func _aim_at(k: EmoteKit, id: String) -> void:
	var i := Emote.ORDER.find(id)
	k.aim = Vector2.ZERO
	k.motion(Vector2.from_angle(-PI / 2.0 + TAU * i / Emote.ORDER.size()) * 80.0)


func _hold_and_pick(k: EmoteKit, id: String) -> void:
	k.press()
	await _secs(0.25)
	_aim_at(k, id)
	k.release()


func _shot(n: String) -> void:
	if _shots == "":
		return
	RenderingServer.render_loop_enabled = true   # 찍을 때만 그린다 (빠르게)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	await process_frame
	_keys()
	if _shots != "":
		RenderingServer.render_loop_enabled = false
		await _photos()
		quit()
		return
	var p := await _start("sword")
	var k := p.emotes
	var home := p.global_position
	# 1) 톡 = 슬라이딩
	Input.action_press("move_forward")
	await _secs(1.0)
	k.press()
	await _secs(0.08)
	k.release()
	_check("tap_slides", p.sm.state == "slide" and not k.open and k.now == "", p.sm.state)
	await _secs(0.4)
	_check("tap_slide_keeps_going", p.sm.state == "slide", p.sm.state)
	await _secs(1.2)
	p.global_position = home   # 벽에 닿지 않게 처음 자리에서 다시 달린다
	p.velocity = Vector3.ZERO
	await _secs(0.6)
	p.velocity.y = 3.0
	await _secs(0.3)
	k.press()
	await _secs(0.05)
	k.release()
	var slid := false
	for i in 60:
		await physics_frame
		slid = slid or p.sm.state == "slide"
	_check("air_tap_slides_on_landing", slid)
	await _secs(1.0)
	# 2) 꾹 = 메뉴, 달리기는 그대로
	Input.action_release("move_forward")
	await _secs(0.6)
	p.global_position = home
	p.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	await _secs(0.7)
	var yaw := p.rotation.y
	k.press()
	await _secs(0.25)
	_check("hold_opens", k.open and p.sm.state == "free", p.sm.state)
	_check("mouse_goes_to_wheel", k.motion(Vector2(60, 0)) and is_equal_approx(p.rotation.y, yaw) and k.picked() == "point", k.picked())
	_aim_at(k, "wave")
	var v0 := Vector2(p.velocity.x, p.velocity.z).length()
	k.release()
	await _secs(0.4)
	var v1 := Vector2(p.velocity.x, p.velocity.z).length()
	_check("wave_while_running", k.now == "wave" and k._w > 0.9 and v1 > 3.0 and v1 >= v0 - 1.0, "%.1f -> %.1f" % [v0, v1])
	# 4) 공격하면 멈춘다
	p.attack_pressed()
	p.attack_released()
	await _frames(3)
	_check("attack_cancels", k.now == "" and p.sm.state == "attack", p.sm.state)
	Input.action_release("move_forward")
	await _secs(1.5)
	k.play("laugh")
	await _secs(0.3)
	p._take_damage(1, Vector3.FORWARD)
	_check("hit_cancels", k.now == "")
	await _secs(0.8)
	# 3) 여덟 칸
	var right := true
	for id in Emote.ORDER:
		_aim_at_open(k, id)
		right = right and k.picked() == id
	k.cancel_wheel()
	_check("eight_directions", right)
	k.press()
	await _secs(0.25)
	k.release()
	_check("center_does_nothing", k.now == "")
	# 5) 승리 포즈
	Input.action_press("move_forward")
	await _secs(0.5)
	_check("full_not_while_moving", not k.play("victory"))
	Input.action_release("move_forward")
	await _secs(0.8)
	var t0 := Time.get_ticks_usec()
	var did := k.play("victory")
	print("  victory start %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	_check("full_when_still", did and k.stage != null and not p.camera.current and not p._weapon_root.is_visible_in_tree())
	await _secs(1.0)
	Input.action_press("move_forward")
	await _frames(4)
	_check("moving_ends_full", k.stage == null and p.camera.current and p._weapon_root.is_visible_in_tree())
	Input.action_release("move_forward")
	await _secs(0.5)
	k.play("victory")
	await _secs(Emote.length("victory") + 0.2)
	_check("full_ends_itself", k.now == "" and p.camera.current)
	k.play("victory")
	await _secs(0.3)
	p._take_damage(9999, Vector3.FORWARD)
	_check("dying_in_full", k.now == "" and k.stage == null)
	await _ai_part()
	await _weapons_part()
	print("EMOTE => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)


func _aim_at_open(k: EmoteKit, id: String) -> void:
	k.held = true
	k.open = true
	_aim_at(k, id)


# 7) AI 가 받아 준다
func _ai_part() -> void:
	var p := await _start("sword")
	var d := _g.duelist
	d.sm.go("circle")
	var got := []
	d.emoted.connect(func(id: String): got.append(id))
	await _secs(0.3)
	var far := p.global_position.distance_to(d.global_position)
	p.emotes.play("wave")
	await _secs(1.4)
	_check("ai_replies", got == ["wave"], "%s dist=%.1f" % [got, far])
	_check("ai_body_waves", d.rig._emo == "wave" and d.rig.get_node_or_null("EmoteBubble") != null)
	await _secs(2.2)
	_check("ai_body_done", d.rig._emo == "" and d.rig._emo_w == 0.0 and d.rig.get_node_or_null("EmoteBubble") == null)
	d.rig.play_emote("victory")
	await _secs(0.5)
	var full: bool = d.rig._mo != null and d.rig._mo.full_active()
	d.rig.set_pose(Weapons.body_pose(d.weapon, "block"), 20.0)
	await _frames(4)
	_check("block_ends_full_body", full and not d.rig._mo.full_active())


# 6) 무기마다 손이 제자리로
func _weapons_part() -> void:
	for w in Weapons.ORDER:
		var p := await _start(w)
		var k := p.emotes
		var fa := p._fp_arms
		if fa == null:
			continue
		var before := [fa._targets.duplicate(), fa._kinds.duplicate(), fa._straight.duplicate(), fa.model.hand_shape.duplicate()]
		var played := true
		for id in Emote.ORDER:
			if not Emote.is_full(id):
				played = k.play(id) and played
				await _secs(0.4)
		await _secs(2.6)
		var after := [fa._targets, fa._kinds, fa._straight, fa.model.hand_shape]
		_check("hands_back_" + w, played and str(before) == str(after) and k._view_id == "", "" if str(before) == str(after) else "%s / %s" % [before, after])


# 8) 예전 키 배치
func _keys() -> void:
	var c := "key:%d" % KEY_C
	var v := "key:%d" % KEY_V
	var save_b := GameSettings.bindings.duplicate(true)
	GameSettings.ensure_loaded()
	GameSettings.bindings = {}
	GameSettings._make_room_for_emote()
	_check("keys_default", GameSettings.codes_for("emote") == [c] and v in GameSettings.codes_for("crouch") and not c in GameSettings.codes_for("crouch"))
	_check("crouch_is_ctrl", GameSettings.codes_for("crouch")[0] == "key:%d" % KEY_CTRL and GameSettings.key_label("crouch") == "Ctrl")
	GameSettings.bindings = {"crouch": [c]}
	GameSettings._make_room_for_emote()
	_check("keys_old_crouch", GameSettings.codes_for("emote") == [c] and v in GameSettings.codes_for("crouch"))
	GameSettings.bindings = {"skill1": [c], "skill2": [v], "crouch": ["key:%d" % KEY_X]}
	GameSettings._make_room_for_emote()
	var all := []
	for a in ["emote", "crouch", "skill1", "skill2"]:
		all.append_array(GameSettings.codes_for(a))
	var uniq := {}
	for x in all:
		uniq[x] = true
	_check("keys_custom_kept", GameSettings.codes_for("skill1") == [c] and uniq.size() == all.size(), str(GameSettings.bindings))
	GameSettings.bindings = save_b
	GameSettings.apply_inputs()


# ---------------- 사진 ----------------

func _photos() -> void:
	var w := _only if _only != "" else "sword"
	var p := await _start(w)
	var k := p.emotes
	k.press()
	await _secs(0.3)
	_aim_at(k, "wave")
	await _secs(0.3)
	await _shot("%s_wheel" % w)
	k.cancel_wheel()
	await _secs(0.3)
	for id in (Emote.ORDER if _emotes.is_empty() else _emotes):
		k.play(id)
		await _secs(0.75)
		await _shot("%s_fp_%s" % [w, id])
		k.stop()
		await _secs(0.4)
