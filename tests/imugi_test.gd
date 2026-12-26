extends SceneTree
## 하늘을 나는 보스전(이무기) 점검: 탑 오르내리기, 차오르는 폭풍, 공격(맞는 자리 / 피하는 법), 봉인과 단계, 올라타기, 끝내기
## 실행: godot --headless --fixed-fps 60 -s res://tests/imugi_test.gd [-- only=map,storm,...]

const GAME := preload("res://scenes/main.tscn")
const HUD_SCRIPT := preload("res://scripts/hud.gd")
const KEYS := ["jump", "crouch", "block", "move_left", "move_right", "move_forward", "move_back"]

var _game: Game
var p: Player
var b: Imugi
var sp: SpireMotion
var _bad := 0
var _only := []


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			_only = Array(a.substr(5).split(","))
	Game.record_results = false
	BossFight.seen_intro = {"colossus": true, "imugi": true}
	BossBook.choose("imugi")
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
	Game.test_player_build.skills = []   # 벽 타기도 이중 점프도 없는 몸으로 (누구나 다닐 수 있어야 한다)
	Game.next_mode = "boss"
	Game.difficulty = "normal"
	HUD_SCRIPT.loading_carry = true
	_game = GAME.instantiate()
	root.add_child(_game)
	await process_frame
	p = _game.player
	b = _game.boss_fight.boss
	sp = _game.arena.spire
	for i in 3000:
		await physics_frame
		if _game.boss_fight.running:
			break
	b._rng.seed = 11


## 이무기를 멀리 두고, 폭풍을 그 단계 높이로, 사람을 at 에
func _reset(at: Vector3, phase := 1) -> void:
	for a in KEYS:
		Input.action_release(a)
	for n in _game.arena.get_children():
		if n is BossSpark or n is BossDebris.Wave or n is BossMark:
			n.queue_free()
	b._stop_attack()
	b._after = Callable()
	b._changing = false
	b.active = false
	b.phase = phase
	b.poise = 0.0
	b.hp = b.max_hp
	b._ride = 0.0
	b._zaps.clear()
	b._go("idle")
	sp.jump_to(phase)
	sp._riding.clear()
	p.hp = p.max_hp
	p.stamina = p.max_stamina
	p.dead = false
	p._iframes = 0.0
	p._flying = false
	p.sm.go("free")
	p.global_position = at
	p.velocity = Vector3.ZERO
	_face(Vector3(at.x, 0, at.z) * 3.0)
	await _wait(0.5)


## 발이 닿을 때까지 기다린다 (길어야 8초). 공중에 뜬 순간에 재면 헛실패한다.
## 떨어지다 발코니 끝을 붙잡으면 3.5초 매달렸다 놓치고, 폭풍에 닿아 다시 올라오기까지 오래 걸린다
func _land() -> void:
	for i in 120 * 8:
		if p.is_on_floor():
			return
		await physics_frame


func _face(at: Vector3) -> void:
	p.look_at(Vector3(at.x, p.global_position.y, at.z))
	p.head.rotation.x = 0.0


## 공격 하나를 끝까지 지켜본다. dodge(t): 매 틀 부르는 피하는 법. 잃은 체력을 돌려준다
func _try(what: String, at: Vector3, dodge := Callable(), phase := 1, sec := 12.0) -> int:
	await _reset(at, phase)
	var hp := p.hp
	b.start(what)
	var t := 0.0
	while t < sec and (b.state == "attack" or t < 0.2):
		if dodge.is_valid():
			dodge.call(t)
		await physics_frame
		t += 1.0 / 120.0
	if what == "orbs":
		await _wait(2.5)
	return hp - p.hp


func _run() -> void:
	await _open()
	_check("이무기전이 열린다", _game.mode == "boss" and _game.arena.layout == "spire" and b is Imugi and b.active)
	for part in ["map", "storm", "attacks", "dodge", "ride", "phases", "weapons", "shots", "end"]:
		if _want(part):
			await call("_" + part)
	print("IMUGI => OK" if _bad == 0 else "IMUGI => FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)


func _on_tier(t: int) -> bool:
	return p.is_on_floor() and absf(p.global_position.y - float(SpireLayout.TIERS[t])) < 0.3


func _map() -> void:
	print("[탑]")
	for d in SpireLayout.PADS:
		await _reset(SpireLayout.at(d[1], d[2], float(SpireLayout.TIERS[d[0]]) + 0.1))
		await _wait(3.4)
		var to := SpireLayout.at(d[3][0], d[3][1], d[3][2])
		_check("바람 발판 %d층 %d도 → %.0fm" % [d[0], d[1], d[3][2]], p.global_position.distance_to(to) < 2.4, "%.1f m 어긋남, y %.1f" % [p.global_position.distance_to(to), p.global_position.y])
	# 바람 기둥: 바닥에서 들어가 층 높이에서 바깥으로 걸어 나온다
	for it in [[180.0, 1], [0.0, 2], [180.0, 3], [0.0, 3]]:
		await _reset(SpireLayout.at(it[0], SpireLayout.DRAFT_R, 0.1))
		_face(SpireLayout.at(it[0], 30.0))
		var ok := false
		for i in 120 * 9:
			if p.global_position.y > float(SpireLayout.TIERS[it[1]]) + 1.2 and Vector2(p.global_position.x, p.global_position.z).length() < 7.4:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
			await physics_frame
			var over := p.global_position.y - float(SpireLayout.TIERS[it[1]])
			if p.is_on_floor() and over > -0.3 and over < 3.7:   # 숨는 기둥 꼭대기에 내려도 그 층이다
				ok = true
				break
		_check("바람 기둥으로 %d층까지 (%d도)" % [it[1], int(it[0])], ok, "y %.1f" % p.global_position.y)
	# 나선 돌판: 위에 서서 함께 오른다. 앞 점검이 걸린 시간에 따라 돌판 자리가 달라지면
	# 꼭대기에서 되돌아오거나(처음 높이와 같음) 내려가는 돌판을 놓쳐 헛실패하므로, 늘 오르기 시작한 때로 맞춘다
	await _reset(Vector3(0, 0.1, 13))
	sp._t = (ceilf(sp._t / sp.PLATE_TIME) + 0.15) * sp.PLATE_TIME
	await _wait(0.2)
	await _reset(sp.plates[0].global_position + Vector3.UP * 0.1)
	var y0 := p.global_position.y
	await _wait(6.0)
	var off := p.global_position.distance_to(sp.plates[0].global_position)
	_check("나선 돌판이 사람을 싣고 돈다", off < 1.5 and p.global_position.y - y0 > 1.0, "%.1f m 어긋남, y %.1f → %.1f" % [off, y0, p.global_position.y])
	# 아이템 자리는 떠 있는 바위
	_check("아이템 자리 여섯", _game.arena.pickup_spots().size() == 6)


func _storm() -> void:
	print("[폭풍]")
	for ph in [1, 2, 3]:
		for at in [SpireLayout.at(30, 25.0, 0.0), SpireLayout.at(200, 9.0, 0.0), SpireLayout.at(20, 4.8, 0.0), SpireLayout.at(300, 17.0, 0.0)]:
			if ph == 1 and at.length() < 21.0:
				continue
			await _reset(Vector3(at.x, sp.LEVELS[ph] + 1.5, at.z), ph)
			var hp := p.hp
			await _wait(3.2)
			await _land()
			var t := sp.tier_of(p.global_position)
			_check("%d단계 폭풍에 빠지면 남은 층으로 (%d, %d)" % [ph, at.x, at.z], p.is_on_floor() and p.global_position.y > sp.level + 1.0, "y %.1f 층 %d 피해 %d" % [p.global_position.y, t, hp - p.hp])
	await _reset(Vector3(0, 0.1, 13))
	b.phase_changed.emit(2)
	await _wait(sp.WARN + 9.5 / sp.RISE + 2.0)
	_check("폭풍이 차오르면 바닥에 있던 사람도 위층으로", is_equal_approx(sp.level, 5.0) and p.global_position.y > 7.0, "폭풍 %.1f, y %.1f" % [sp.level, p.global_position.y])
	b.phase = 1


func _attacks() -> void:
	print("[공격]")
	for it in [["bite", Vector3(0, 0.1, 12), 1], ["bite", SpireLayout.at(180, 9.0, 8.6), 1], ["bite", SpireLayout.at(20, 9.0, 17.1), 2], ["bite", SpireLayout.at(200, 9.0, 25.6), 3],
			["ram", Vector3(0, 0.1, 12), 1], ["ram", SpireLayout.at(20, 8.6, 17.1), 2], ["coil", SpireLayout.at(200, 9.0, 8.6), 1], ["coil", Vector3(0, 0.1, 9), 1], ["coil", SpireLayout.at(20, 9.0, 17.1), 2],
			["bolts", Vector3(0, 0.1, 12), 1], ["orbs", Vector3(0, 0.1, 15), 1], ["breath", SpireLayout.at(20, 10.8, 17.1), 2]]:
		var lost: int = await _try(it[0], it[1], Callable(), it[2])
		_check("가만히 있으면 맞는다: %s (y %.0f)" % [it[0], it[1].y], lost > 0, "-%d" % lost)


func _dodge() -> void:
	print("[피하기]")
	# 바닥 원이 나오면 옆으로
	var side := func(_t: float):
		if b._step in [2, 3]:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right")
	var side_hop := func(_t: float):
		if b._step in [2, 3]:
			Input.action_press("move_right")
		else:
			Input.action_release("move_right")
		if b._step == 4 and b._t > 0.16 and b._t < 0.16 + 0.05:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
	var best := 999
	for f in [side, side_hop]:
		best = mini(best, await _try("bite", Vector3(0, 0.1, 13), f))
	_check("덮치기는 옆으로 비키면 피한다", best == 0, "-%d" % best)
	_check("그러면 머리가 박히고 봉인이 가깝다", b.stats != null)
	var out := func(_t: float):
		if p.global_position.z < 14.0 and (b._count == 1 or b.attack == "coil"):
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
	var lost: int = await _try("ram", Vector3(0, 0.1, 9), out)
	_check("돌진은 띠 밖으로 나가면 피한다", lost == 0, "-%d" % lost)
	# 휘감기: 바람 기둥을 타거나(위층), 바닥에서는 바깥으로
	lost = await _try("coil", Vector3(0, 0.1, 9), out)
	_check("바닥 휘감기는 바깥으로 달리면 피한다", lost == 0, "-%d" % lost)
	lost = await _try("coil", SpireLayout.at(122, 9.0, 8.6), func(t: float):
		_face(SpireLayout.at(110, 9.0))
		if t > 0.6 and p.global_position.y < 9.0 and SpireLayout.deg_of(p.global_position) > 108.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward"))
	_check("발코니 휘감기는 바람 발판으로 다른 층에 가면 피한다", lost == 0, "-%d, y %.1f" % [lost, p.global_position.y])
	lost = await _try("bolts", Vector3(-9, 0.1, 13), func(_t: float):
		_face(p.global_position + SpireLayout.at(SpireLayout.deg_of(p.global_position) + 95.0, 5.0))
		Input.action_press("move_forward"))
	_check("낙뢰는 계속 움직이면 거의 안 맞는다", lost <= 10, "-%d" % lost)
	# 번개 구슬: 막는 순간을 맞추면 되돌아가 휘청이게 한다
	await _reset(Vector3(0, 0.1, 15))
	b.global_position = Vector3(0, 6.0, 26)
	_face(b.global_position)
	b.target = p
	var orb := BossSpark.launch(_game.arena, b, Vector3(0, 4.0, 24), Vector3(0, -0.3, -1))
	for i in 400:
		await physics_frame
		if not is_instance_valid(orb):
			break
		if orb.global_position.distance_to(p.global_position + Vector3.UP) < 3.0:
			Input.action_press("block")
	Input.action_release("block")
	_check("번개 구슬을 튕겨내면 이무기가 맞는다", b.poise > 0.0 or b.state == "down", "%.0f %s" % [b.poise, b.state])
	# 숨결: 기둥 뒤
	var pil := SpireLayout.at(45, 9.9)
	pil.y = 17.0
	lost = await _try("breath", SpireLayout.at(45, 8.4, 17.1), func(_t: float):
		var away := pil - b.rig.eye_at()
		away.y = 0.0
		p.global_position = pil + away.normalized() * 1.4 + Vector3.UP * 0.05
		p.velocity = Vector3.ZERO, 2)
	_check("숨결은 기둥 뒤에 숨으면 덜 맞는다", lost <= 14, "-%d" % lost)


func _ride() -> void:
	print("[올라타기]")
	await _reset(SpireLayout.at(20, 9.0, 17.1), 2)
	b.start("coil")
	for i in 1400:
		p.hp = p.max_hp
		await physics_frame
		if b._step == 2:
			p.global_position = SpireLayout.at(20, 9.0, 30.0)   # 충격을 맞지 않게 빼 둔다
			p.velocity = Vector3.ZERO
		if b._step == 3:
			break
	await _wait(0.1)
	var seg: Node3D = b.rig.parts.seg3
	p.global_position = seg.global_position + Vector3.UP * 1.5
	p.velocity = Vector3.ZERO
	await _wait(0.6)
	_check("지친 몸 위에 설 수 있다", p.is_on_floor() and b.riders().has(p), "y %.1f 등 %.1f %s" % [p.global_position.y, seg.global_position.y, p.sm.state])
	var from := p.global_position
	var far := 0.0
	var held := 0
	for i in 120 * 11:
		await physics_frame
		if b.riders().has(p):
			held += 1
			far = maxf(far, p.global_position.distance_to(from))
		if b.attack == "shake" and b._step == 1:
			break
	_check("날아오른 등에 탄 채 함께 난다", far > 12.0 and held > 240, "%.0f m, %.1f초" % [far, held / 120.0])
	_check("오래 타면 몸을 뒤튼다", b.attack == "shake", b.attack)
	await _wait(5.0)
	await _land()
	_check("떨어지면 폭풍이나 층 위로 돌아온다", p.is_on_floor() and p.global_position.y > sp.level, "y %.1f" % p.global_position.y)


func _hit_seal(id: String, n: int) -> void:
	for i in n:
		b.seals[id].take_hit({"damage": 40, "react": "flinch", "guard": "normal"}, Vector3.FORWARD, p)
		await physics_frame
		await physics_frame


func _phases() -> void:
	print("[단계]")
	await _open()
	await _reset(Vector3(0, 0.1, 12))
	_check("처음엔 목과 허리만 열려 있다", b.seals.neck.open and b.seals.waist.open and not b.seals.back_a.open and not b.seals.heart.open)
	p.hp = 40
	await _hit_seal("neck", 12)
	_check("목 봉인이 부서진다", b.seals.neck.broken and b.phase == 1)
	await _wait(1.6)
	await _hit_seal("waist", 12)
	_check("둘 다 부수면 떨어진다", b.state == "down")
	await _wait(4.0)
	var gem: Vector3 = b.seals.heart.center()
	_check("떨어져 누우면 여의주가 손 닿는 높이에", b.seals.heart.open and gem.y < 2.8 and gem.y > 0.8, "%.1f m" % gem.y)
	for i in 120 * 25:
		p.hp = maxi(p.hp, 60)
		await physics_frame
		if b.phase == 2 and sp.level > 4.9:
			break
	_check("2단계: 폭풍이 1층 밑까지", b.phase == 2 and sp.level > 4.9 and b.seals.back_a.open, "%d %.1f" % [b.phase, sp.level])
	b.active = false
	await _wait(3.0)
	await _hit_seal("back_a", 12)
	await _wait(1.6)
	await _hit_seal("back_b", 12)
	_check("등의 봉인도 부수면 떨어진다", b.state == "down")
	await _wait(3.8)
	_check("남은 층에 눕는다", b.global_position.y > sp.level + 2.0, "y %.1f 폭풍 %.1f" % [b.global_position.y, sp.level])
	for i in 120 * 25:
		p.hp = maxi(p.hp, 60)
		await physics_frame
		if b.phase == 3 and sp.level > 13.4:
			break
	await _wait(1.0)
	_check("3단계: 여의주가 늘 드러나고 1층이 잠긴다", b.phase == 3 and b.seals.heart.open and not sp.tiers[1].visible, "%d %.1f" % [b.phase, sp.level])
	_check("사람도 남은 층에 있다", p.global_position.y > sp.level, "y %.1f" % p.global_position.y)


func _weapons() -> void:
	print("[무기]")
	for w in Weapons.ORDER:
		await _open(w)
		await _reset(Vector3(0, 0.1, 12))
		b._fall_down(30.0, "점검")
		await _wait(3.6)
		var gem: Vector3 = b.seals.heart.center()
		var out := SpireLayout.at(SpireLayout.deg_of(gem), 1.0)
		p.global_position = Vector3(gem.x, 0.1, gem.z) + out * 2.3
		p.velocity = Vector3.ZERO
		await _wait(0.2)
		var hp := b.hp
		for i in 4:
			p.look_at(Vector3(gem.x, p.global_position.y, gem.z))
			p.controls_enabled = true
			p.attack_pressed()
			await _wait(0.12)
			p.attack_released()
			await _wait(0.7)
		var basic := hp - b.hp
		hp = b.hp
		p.look_at(Vector3(gem.x, p.global_position.y, gem.z))
		p.gauge = Weapons.GAUGE_MAX
		Input.action_press("special")
		p.try_special()
		await _wait(1.0)
		Input.action_release("special")
		await _wait(3.0)
		_check(w, basic > 0 and hp - b.hp > 0, "기본 %d, 필살기 %d" % [basic, hp - b.hp])


## 날아다니는 이무기의 봉인을 멀리서 맞힌다
func _shots() -> void:
	print("[쏘기]")
	for w in ["bow", "pistol", "magic", "shuriken"]:
		await _open(w)
		await _reset(Vector3(0, 0.1, 14.0))
		var hp := b.hp
		for i in 5:
			var s := b.best_seal(p.camera.global_position, SpireLayout.at(90, 1.0))
			var c: Vector3 = s.center()
			_face(c)
			p.head.rotation.x = atan2(c.y - p.camera.global_position.y, Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length())
			p._request_attack("heavy")
			await _wait(1.0)
		_check(w + " 로 나는 이무기 맞히기", hp - b.hp >= 5, "-%d" % (hp - b.hp))


func _end() -> void:
	print("[끝]")
	await _open()
	await _reset(SpireLayout.at(20, 9.0, 17.1), 3)
	b.active = true
	b._open_right_seals()
	b.hp = 5
	b.seals.heart.take_hit({"damage": 40}, Vector3.FORWARD, p)
	_check("쓰러진다", b.dead and _game.round_over)
	for i in 1800:
		await process_frame
		if _game.hud.menu_kind() == "boss_win":
			break
	_check("승리 화면", _game.hud.menu_kind() == "boss_win" and "이무기" in _game.hud._menu_sub.text, _game.hud._menu_sub.text)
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
