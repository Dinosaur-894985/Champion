extends SceneTree
## 보스전 점검: 맵 기물, 거상의 공격(맞는 자리 / 피하는 법), 봉인과 단계, 탑에 깔리기, 바위 되돌리기, 올라타기, 끝내기
## 실행: godot --headless --fixed-fps 60 -s res://tests/boss_test.gd [-- only=map,attacks,...]

const GAME := preload("res://scenes/main.tscn")
const HUD_SCRIPT := preload("res://scripts/hud.gd")
const PARTS := ["intro", "map", "attacks", "props", "ride", "phases", "weapons", "shots", "end"]

var _game: Game
var p: Player
var b: Colossus
var _bad := 0
var _only := []


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			_only = Array(a.substr(5).split(","))
	Game.record_results = false
	BossFight.seen_intro = {"colossus": true, "imugi": true}
	_run()


func _check(what: String, ok: bool, more := "") -> void:
	print(("  ok   " if ok else "  FAIL ") + what + ("  (" + more + ")" if more != "" else ""))
	if not ok:
		_bad += 1


func _want(part: String) -> bool:
	return _only.is_empty() or _only.has(part)


func _wait(sec: float) -> void:
	for i in int(ceilf(sec * 120.0)):
		await physics_frame


func _open(weapon := "sword") -> void:
	if _game:
		_game.queue_free()
		await process_frame
		await process_frame
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = weapon
	Game.test_player_build.skills = ["wall", "double_jump"]
	BossBook.choose("colossus")
	Game.next_mode = "boss"
	Game.difficulty = "normal"
	HUD_SCRIPT.loading_carry = true   # 진짜로 할 때처럼 불러오는 화면을 켠 채 시작한다
	_game = GAME.instantiate()
	root.add_child(_game)
	await process_frame
	p = _game.player
	b = _game.boss_fight.boss
	for i in 3000:
		await physics_frame
		if _game.boss_fight.running:
			break
	b._rng.seed = 11


## 거상을 가운데 세우고, 사람을 at 에 놓고, 쉬게 한다
func _reset(at: Vector3, phase := 1) -> void:
	for a in ["jump", "crouch", "block", "move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
	for n in _game.arena.get_children():
		if n is BossDebris or n is BossBoulder or n is BossDebris.Wave:
			n.queue_free()
	b._stop_attack()
	b._after = Callable()
	b._changing = false
	b.active = false
	b.phase = phase
	b.poise = 0.0
	b.hp = b.max_hp
	b._go("idle")
	b.global_position = Vector3.ZERO
	b.rotation.y = 0.0
	b._plant_feet()
	p.hp = p.max_hp
	p.stamina = p.max_stamina
	p.dead = false
	p._iframes = 0.0
	p.sm.go("free")
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0 if at.z > 0 else PI
	await _wait(0.5)


## 공격 하나를 끝까지 지켜본다. dodge(t): 매 틀 부르는 피하는 법. 잃은 체력을 돌려준다
func _try(kind: String, at: Vector3, dodge := Callable(), phase := 1, sec := 5.0) -> int:
	await _reset(at, phase)
	var hp := p.hp
	b.start(kind)
	var t := 0.0
	while t < sec and (b.state == "attack" or t < 0.2):
		if dodge.is_valid():
			dodge.call(t)
		await physics_frame
		t += 1.0 / 120.0
	if kind == "throw":
		await _wait(1.6)
	return hp - p.hp


func _run() -> void:
	if _want("intro"):
		await _intro()
	await _open()
	_check("보스전이 열린다", _game.mode == "boss" and _game.arena.layout == "boss" and b.active)
	if _want("map"):
		await _map()
	if _want("attacks"):
		await _attacks()
	if _want("props"):
		await _props()
	if _want("ride"):
		await _ride()
	if _want("phases"):
		await _phases()
	if _want("weapons"):
		await _weapons()
	if _want("shots"):
		await _shots()
	if _want("end"):
		await _end()
	print("BOSS => OK" if _bad == 0 else "BOSS => FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)


## 등장 장면이 끝나면 숨어 있던 처음 화면·불러오는 화면이 다시 켜지지 않고, Esc 메뉴 버튼이 마우스로 눌린다
func _intro() -> void:
	print("[등장]")
	BossFight.seen_intro = {}
	await _open()
	var hud = _game.hud
	_check("숨은 화면이 켜지지 않는다", not hud._start.visible and not hud.is_loading() and not hud._away_hint.visible)
	_check("경기 화면은 돌아온다", hud._fight.visible and hud._crosshair.visible)
	hud.show_menu("pause")
	for i in 60:
		await process_frame
	var button: Button = hud._menu_buttons.get_child(0)
	var got := [""]
	hud.menu_choice.connect(func(c: String): got[0] = c)
	var at: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame
	_check("Esc 메뉴 버튼이 눌린다", got[0] != "", "%s -> %s" % [button.text, got[0]])
	paused = false


func _map() -> void:
	print("[맵]")
	var a := _game.arena
	var spots := {}
	for pr in a.props:
		spots[Vector2(snappedf(pr.global_position.x, 0.1), snappedf(pr.global_position.z, 0.1))] = true
	_check("기물 32개가 제자리에", a.props.size() == 32 and spots.size() == 32, "%d / %d" % [a.props.size(), spots.size()])
	_check("지금 맵보다 크다", a.edge_half > 30.0, "%.0f m" % (a.edge_half * 2.0))
	_check("거상 키가 7~9m", b.rig.at("head", Vector3(0, 1.4, 0)).y > 7.0 and b.rig.at("head", Vector3(0, 1.4, 0)).y < 9.0, "%.1f" % b.rig.at("head", Vector3(0, 1.4, 0)).y)


func _attacks() -> void:
	print("[공격]")
	# 가만히 있으면 맞는다
	var stand := {"slam": Vector3(0, 0.1, 5), "stomp": Vector3(1, 0.1, 6), "sweep_low": Vector3(0, 0.1, 4.6), "sweep_high": Vector3(0, 0.1, 4.6),
			"throw": Vector3(0, 0.1, 10), "beam": Vector3(0, 0.1, 9), "charge": Vector3(0, 0.1, 8), "quake": Vector3(0, 0.1, 6)}
	for k in stand:
		var lost: int = await _try(k, stand[k], Callable(), 2 if k in ["beam", "quake"] else 1)
		_check("가만히 있으면 맞는다: " + k, lost > 0, "-%d" % lost)
	# 알맞게 움직이면 피한다
	var jump_at := func(when: float): return func(t: float):
		if t >= when and t < when + 0.05:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
	var duck := func(_t: float): Input.action_press("crouch")
	var strafe := func(t: float):
		if t > 0.7:
			Input.action_press("move_right")
	var best := 999
	for w in [0.95, 1.05, 1.15, 1.25]:
		best = mini(best, await _try("sweep_low", Vector3(0, 0.1, 4.6), jump_at.call(w)))
	_check("낮게 쓸기는 뛰면 피한다", best == 0, "-%d" % best)
	var lost: int = await _try("sweep_high", Vector3(0, 0.1, 4.6), duck)
	_check("높게 휘두르기는 숙이면 피한다", lost == 0, "-%d" % lost)
	best = 999
	for w in [1.2, 1.35, 1.5]:
		best = mini(best, await _try("stomp", Vector3(1, 0.1, 7), jump_at.call(w)))
	_check("발 구르기 고리는 뛰면 넘는다", best == 0, "-%d" % best)
	lost = await _try("charge", Vector3(0, 0.1, 9), strafe)
	_check("돌진은 옆으로 비키면 피한다", lost == 0, "-%d" % lost)
	best = 999
	for w in [1.35, 1.5, 1.65]:
		best = mini(best, await _try("slam", Vector3(0, 0.1, 5), func(t: float):
			if t > 0.62:
				Input.action_press("move_right")
			if t > w and t < w + 0.05:
				Input.action_press("jump")
			else:
				Input.action_release("jump")))
	_check("내리치기는 비키고 고리를 넘으면 피한다", best == 0, "-%d" % best)
	await _reset(Vector3(0, 0.1, 10))


func _props() -> void:
	print("[기물]")
	# 돌진을 탑으로 끌어들이면 탑이 무너지고 거상이 기절한다
	await _reset(Vector3(-13.8, 0.1, 15.6))
	b.global_position = Vector3(-13.8, 0, 2.0)
	b._plant_feet()
	b.start("charge")
	for i in 600:
		await physics_frame
		if b.state == "down":
			break
	var tower: AltarProp = _game.arena.props.filter(func(x): return x.kind == "tower" and x.broken).front() if _game.arena.props.any(func(x): return x.kind == "tower" and x.broken) else null
	_check("돌진이 탑에 부딪히면 무릎 꿇는다", b.state == "down" and tower != null, b.state)
	await _wait(1.4)
	_check("심장이 드러난다", b.seals.heart.open and b.seals.heart.center().y < 3.0, "%.1f m" % b.seals.heart.center().y)
	_check("깔린 자리에 돌무더기", tower != null and tower.has_rubble())
	if tower:
		tower.regrow()
		await _wait(2.0)
		_check("탑이 다시 솟는다", not tower.broken and absf(tower.position.y) < 0.05, "%.2f" % tower.position.y)
	# 무너지는 기둥에 깔리면 다친다, 조각도 떨어진다
	var pil: AltarProp = _game.arena.props.filter(func(x): return x.kind == "pillar" and not x.broken).front()
	await _reset(pil.global_position + Vector3(0, 0.1, 3.0))
	var hp := p.hp
	pil.smash(Vector3(0, 0, 1), b)
	await _wait(1.6)
	_check("무너지는 기둥에 깔리면 다친다", p.hp < hp, "-%d" % (hp - p.hp))
	# 바위: 기물 뒤에 숨으면 기물이 대신 맞는다
	var wall: AltarProp = _game.arena.props.filter(func(x): return x.kind == "wall" and not x.broken and x.ring < 3).front()
	await _reset(wall.global_position + wall.global_position.normalized() * 2.0 + Vector3.UP * 0.1)
	b.global_position = wall.global_position * -0.3
	hp = p.hp
	BossBoulder.hurl(_game.arena, b, wall.global_position * 0.3 + Vector3.UP * 3.0, p)
	await _wait(0.8)
	_check("담이 바위를 대신 맞는다", wall.broken)
	# 바위를 튕겨내면 되돌아간다
	await _reset(Vector3(4, 0.1, 10))
	p.look_at(Vector3(0, p.global_position.y, 0))
	var poise := b.poise
	var rock := BossBoulder.hurl(_game.arena, b, Vector3(0, 6, 1), p)
	for i in 200:
		await physics_frame
		if is_instance_valid(rock) and rock.global_position.distance_to(p.global_position + Vector3.UP) < 3.2:
			Input.action_press("block")
	_check("바위를 튕겨내면 거상이 맞는다", b.poise > poise or b.state == "down", "%.0f %s" % [b.poise, b.state])
	Input.action_release("block")


func _ride() -> void:
	print("[올라타기]")
	# 박힌 팔을 딛고 선다
	await _reset(Vector3(0, 0.1, 6), 2)
	b.start("slam")
	for i in 500:
		await physics_frame
		if b._step == 2:
			p.global_position = Vector3(0, 0.1, 16)   # 맞지 않게 빼 둔다
		if b._step == 3:
			break
	await _wait(0.2)
	var s := b._side
	p.global_position = b.rig.part_xf("fore_" + s).origin + Vector3.UP * 1.6
	p.velocity = Vector3.ZERO
	await _wait(0.5)
	_check("박힌 팔 위에 설 수 있다", p.is_on_floor() and p.global_position.y > 1.0, "y %.1f %s 기울기 %.0f도" % [p.global_position.y, p.sm.state, rad_to_deg(b.rig.part_xf("fore_" + s).basis.y.angle_to(Vector3.UP)) - 90.0])
	# 어깨 위: 걷는 거상을 타고 간다
	await _reset(Vector3(0, 0.1, 14))
	p.global_position = b.rig.at("torso", Vector3(0.9, 2.9, 0.0)) + Vector3.UP * 0.3
	await _wait(0.6)
	var on: Array = b.riders()
	_check("어깨에 올라탄 것을 안다", on.has(p), "y %.1f" % p.global_position.y)
	b.start("shake")
	await _wait(2.6)
	_check("몸을 흔들면 떨어진다", p.global_position.y < 3.0 or not b.riders().has(p), "y %.1f" % p.global_position.y)
	# 갈고리가 몸에 걸린다: 단단한 조각이 1번 층에 있다
	_check("몸통은 갈고리가 걸린다", (b.rig.parts.torso as CollisionObject3D).collision_layer & 1 == 1 and not (b.rig.parts.torso as Node).has_meta("no_grapple"))


func _hit_seal(id: String, n: int) -> void:
	for i in n:
		b.seals[id].take_hit({"damage": 40, "react": "flinch", "guard": "normal"}, Vector3.FORWARD, p)
		await physics_frame
		await physics_frame


func _phases() -> void:
	print("[단계]")
	await _open()
	await _reset(Vector3(0, 0.1, 9))
	var hp0 := b.hp
	b.part_hit(b.rig.parts.shin_l, {"damage": 40, "projectile": true}, Vector3.FORWARD, p)
	var armor := hp0 - b.hp
	await physics_frame
	await physics_frame
	hp0 = b.hp
	b.seals.ankle_l.take_hit({"damage": 40}, Vector3.FORWARD, p)
	_check("봉인이 갑옷보다 훨씬 아프다", hp0 - b.hp >= armor * 4 and armor > 0, "%d / %d" % [hp0 - b.hp, armor])
	_check("손목은 아직 닫혀 있다", not b.seals.wrist_l.open and not b.seals.heart.open)
	p.hp = 40
	await _hit_seal("ankle_l", 12)
	_check("발목 봉인 하나가 부서진다", b.seals.ankle_l.broken and b.phase == 1)
	await _wait(1.6)
	await _hit_seal("ankle_r", 12)
	_check("둘 다 부수면 무릎 꿇는다", b.state == "down")
	var gone: AltarProp = _game.arena.props[0]
	gone.smash(Vector3.RIGHT, b)
	await _wait(14.0)
	_check("2단계", b.phase == 2 and b.seals.wrist_l.open and b.seals.nape.open, "%d %s" % [b.phase, b.state])
	_check("단계가 바뀌면 체력을 돌려받고 기물이 솟는다", p.hp > 40 and not gone.broken, "%d" % p.hp)
	await _hit_seal("wrist_l", 12)
	await _wait(1.6)
	await _hit_seal("wrist_r", 12)
	await _wait(14.0)
	_check("3단계: 심장이 드러나 있다", b.phase == 3 and b.seals.heart.open, "%d %s" % [b.phase, b.state])
	await _wait(3.0)
	_check("바깥 바닥이 무너진다", _game.arena.alive_ring == 2)
	b.active = true


## 무기마다 필살기를 봉인에 써 본다: 오류 없이 다치는지
func _weapons() -> void:
	print("[무기]")
	for w in Weapons.ORDER:
		await _open(w)
		await _reset(Vector3(0.9, 0.1, 3.4))
		p.look_at(Vector3(b.seals.ankle_l.center().x, p.global_position.y, b.seals.ankle_l.center().z))
		p.controls_enabled = true
		var hp := b.hp
		for i in 4:
			b.active = false
			p.attack_pressed()
			await _wait(0.12)
			p.attack_released()
			await _wait(0.7)
		var basic := hp - b.hp
		hp = b.hp
		p.gauge = Weapons.GAUGE_MAX
		Input.action_press("special")
		p.try_special()
		await _wait(1.0)
		Input.action_release("special")
		await _wait(3.0)
		_check(w, basic > 0 and hp - b.hp > 0, "기본 %d, 필살기 %d" % [basic, hp - b.hp])


## 멀리서 쏘기: 화면 가운데에 둔 봉인에 맞는다
func _shots() -> void:
	print("[쏘기]")
	for w in ["bow", "pistol", "magic", "shuriken"]:
		await _open(w)
		await _reset(Vector3(2.0, 0.1, 11.0))
		var hp := b.hp
		for i in 4:
			var c: Vector3 = b.seals.ankle_l.center()
			p.look_at(Vector3(c.x, p.global_position.y, c.z))
			p.head.rotation.x = atan2(c.y - p.camera.global_position.y, 11.0)
			p._request_attack("heavy")
			await _wait(1.0)
		_check(w + " 로 멀리서 봉인 맞히기", hp - b.hp >= 15, "-%d" % (hp - b.hp))


func _end() -> void:
	print("[끝]")
	await _open()
	await _reset(Vector3(0, 0.1, 9), 3)
	b.active = true
	b._open_right_seals()
	b.hp = 5
	b.seals.heart.set_open(true)
	b.seals.heart.take_hit({"damage": 40}, Vector3.FORWARD, p)
	_check("쓰러진다", b.dead and _game.round_over)
	for i in 1800:
		await process_frame
		if _game.hud.menu_kind() == "boss_win":
			break
	_check("승리 화면", _game.hud.menu_kind() == "boss_win")
	paused = false
	await _open()
	p.hp = 1
	BossDebris.hurt(p, b, 30, Vector3.ZERO)
	for i in 1800:
		await process_frame
		if _game.hud.menu_kind() == "boss_lose":
			break
	_check("패배 화면", p.dead and _game.hud.menu_kind() == "boss_lose")
	paused = false
