extends SceneTree
## 연습장 전용 맵(협곡 훈련장)과 에임 연습 점검:
##  1) 연습장: 전용 맵(배치 p, 테마 train, 80m)이 뜨고, 허수아비·표적·맵 버튼·대련 상대가 놓인다.
##     걸어서 바닥 어디든, 벽을 타면 모든 구조물 꼭대기까지 길이 있다.
##     표적·허수아비를 치면 피해 측정(맞힌 수, 최고 한 방, 연속 합계)이 오른다.
##     대련 상대 둘은 마당 밖으로 나가지 않고 이리저리 움직이며, 반격 버튼으로 켜고 끈다. 맞으면 측정에 들어간다.
##     맵 버튼을 치면 그 맵이 에임 연습 맵으로 정해진다.
##     표식·시간 감속이 허수아비와 대련 상대에게도 걸린다 (표식 붙은 허수아비는 1.35배 피해).
##  2) 에임 연습: 고른 맵이 뜨고, 숫자 세기 뒤 표적 셋이 생기고, 맞히면 점수가 오르고 새 표적이 생긴다.
##     시간이 끝나면 최고 기록이 저장되고 결과 메뉴가 뜬다.
## 실행: godot --headless --fixed-fps 60 -s res://tests/practice_test.gd   (shots=폴더 로 사진)

const GAME := preload("res://scenes/main.tscn")

var _back_targets: Array = []      # 돌아오는 방패 점검용 표적 [길옆, 먼 것]
var _back_shield: Projectile
var _back_hit := false
var _back_early := false
var _fail := []
var _game: Game
var _f := 0
var _part := 0
var _dir := ""
var _backup := ""
var _spar_start := {}
var _spar_out := 0
var _spar_moved := {}
var _mark_dummy: TrainingDummy


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	if FileAccess.file_exists(Progress.PATH):
		_backup = FileAccess.get_file_as_string(Progress.PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	seed(20261204)
	Game.test_player_build = CharacterBuild.preset("궁수")
	Game.test_player_build.skills = ["mark", "time_slow"]
	Game.map_choice = "a"
	Game.test_practice_map = true
	_next()


func _check(name: String, ok: bool, info := "") -> void:
	print("PRACTICE %-34s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _shot(n: String) -> void:
	if _dir != "":
		root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))


func _next() -> void:
	_part += 1
	_f = 0
	if _game:
		_game.queue_free()
		_game = null
	if _part > 2:
		_finish()
		return
	Engine.time_scale = 1.0
	paused = false
	Game.reset_match()
	Game.next_mode = "practice" if _part == 1 else "aim"
	if _part == 2:
		Game.aim_map = "b"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	if _part == 1:
		_practice_part()
	elif _part == 2:
		_aim_part()
	return false


func _hit(t: Node, dmg: int) -> void:
	t.take_hit({"damage": dmg, "react": "normal"}, Vector3.FORWARD, _game.player)


func _practice_part() -> void:
	var g := _game
	var pg := g.practice_ground
	if _f == 5:
		var ar := g.arena
		_check("전용 맵", ar.layout == "p" and ar.theme == "train" and ar.edge_half == 60.0, "%s/%s %.0fm" % [ar.layout, ar.theme, ar.edge_half * 2])
		_check("연습장 놓임", pg != null)
		if pg == null:
			_next()
			return
		var dummies := 0
		var targets := 0
		var buttons := 0
		for c in pg.get_children():
			if c is TrainingDummy:
				dummies += 1
			elif c is PracticeTarget:
				if (c as PracticeTarget).kind == "button":
					buttons += 1
				else:
					targets += 1
		_check("허수아비", dummies >= 15, str(dummies))
		_check("표적", targets >= 30, str(targets))
		_check("버튼 (맵 6 + 반격 1)", buttons == 7, str(buttons))
		_check("대련 상대 둘", pg.sparrers.size() == 2)
		# 길찾기: 벽 타기로 모든 구조물 꼭대기, 걷기로 바닥 어디든
		var start := Vector3(0, 0.1, 7.5)
		var miss := []
		for b in ar._lay.blocks:
			if b.style == "runwall":
				continue
			var top := Vector3(b.c.x, b.base + b.h, b.c.y)
			if ar.find_path(start, top, true).is_empty():
				miss.append(b.id)
		_check("모든 꼭대기에 길", miss.is_empty(), str(miss))
		var ground_miss := 0
		var ground_n := 0
		for i in ar._node_pos.size():
			if ar._node_area[i] != "ground" or i % 3 != 0:
				continue
			ground_n += 1
			if ar.find_path(start, ar._node_pos[i], false).is_empty():
				ground_miss += 1
		_check("바닥 어디든 걸어서", ground_miss == 0, "%d/%d" % [ground_n - ground_miss, ground_n])
		for d in pg.sparrers:
			_spar_start[d] = (d as Node3D).global_position
	if _f == 20 and pg:
		# 표적 · 허수아비 · 단단한 허수아비 치기
		var t: PracticeTarget = null
		var tough: TrainingDummy = null
		for c in pg.get_children():
			if c is PracticeTarget and (c as PracticeTarget).kind == "stand" and t == null:
				t = c
			if c is TrainingDummy and (c as TrainingDummy).max_hp == 1000:
				tough = c
		_hit(t, 12)
		_check("표적 맞으면 쓰러짐", t.down)
		_hit(tough, 30)
		_hit(tough, 45)
		_check("단단한 허수아비 체력 1000", tough != null and tough.hp == 925, str(tough.hp if tough else -1))
		_check("피해 측정", pg.hits == 3 and pg.best_hit == 45 and pg.combo_sum == 87, "hits=%d best=%d sum=%d" % [pg.hits, pg.best_hit, pg.combo_sum])
		_check("오른쪽 위 기록", g.hud._stats.text.contains("87"), g.hud._stats.text.replace("\n", " / "))
	if _f == 25 and pg:
		# 던진 방패가 돌아오는 길: 갈 때 비껴간 표적을 스치면 맞고, 멀리 있는 표적은 안 맞는다
		var me: Player = g.player
		var fwd := -me.global_transform.basis.z
		var side := me.global_transform.basis.x
		for off in [0.8, -2.5]:
			var pt := PracticeTarget.new()
			g.add_child(pt)
			pt.global_position = me.global_position + fwd * 5.0 + side * off
			pt.rotation.y = me.rotation.y
			_back_targets.append(pt)
		_back_shield = Projectile.launch(g, me.global_position + Vector3.UP * 1.5 + fwd * 0.5, fwd, 25.0,
				{"move": "charge", "damage": 20, "react": "flinch", "guard": "normal", "dir": "mid", "shot": "shield"}, me)
	if _f > 25 and is_instance_valid(_back_shield) and _back_shield._returning and _back_targets[0].down and not _back_hit:
		_back_hit = true
	if _f > 25 and is_instance_valid(_back_shield) and not _back_shield._returning and _back_targets[0].down:
		_back_early = true
	if _f == 140 and pg:
		_check("돌아오는 방패가 표적에 맞음", _back_hit and not _back_early and not _back_targets[1].down,
				"hit=%s early=%s far=%s" % [_back_hit, _back_early, _back_targets[1].down])
		for pt in _back_targets:
			pt.queue_free()
	if _f > 20 and _f < 620 and pg:
		for d in pg.sparrers:
			if not is_instance_valid(d):
				continue
			var off: Vector3 = (d as Node3D).global_position - PracticeGround.SPAR_HOME
			off.y = 0
			if off.length() > PracticeGround.SPAR_RADIUS + 1.5:
				_spar_out += 1
			if _spar_start.has(d):
				_spar_moved[d] = maxf(_spar_moved.get(d, 0.0), (d as Node3D).global_position.distance_to(_spar_start[d]))
	if _f == 300:
		# 플레이어를 대련장 가까이 데려가 본다 (빙빙 돌며 막기)
		g.player.global_position = PracticeGround.SPAR_HOME + Vector3(-5, 0, -5)
		_shot("p2_spar")
	if _f == 400 and pg:
		# 표식: 바라본 허수아비에 붙고, 다음 한 방이 세진다
		var dm: TrainingDummy = null
		for c in pg.get_children():
			if c is TrainingDummy and (c as TrainingDummy).max_hp == TrainingDummy.MAX_HP and not (c as TrainingDummy).down:
				dm = c
				break
		var p := g.player
		var fwd := Vector3(0, 0, -1)
		p.global_position = dm.global_position - fwd * 4.0 + Vector3.UP * 0.1
		p.rotation.y = 0.0
		p.velocity = Vector3.ZERO
		p.camera.rotation.x = -0.05
		_mark_dummy = dm
	if _f == 404 and _mark_dummy:
		var p := g.player
		var used := p.use_skill("mark")
		_check("표식 → 허수아비", used and _mark_dummy.skills.is_marked(), "used=%s" % used)
		var hp0 := _mark_dummy.hp
		_hit(_mark_dummy, 20)
		_check("표식 허수아비 1.35배", hp0 - _mark_dummy.hp == 27 and not _mark_dummy.skills.is_marked(), "%d" % (hp0 - _mark_dummy.hp))
	if _f == 420 and pg:
		# 시간 감속: 대련 상대 곁에서 쓰면 대련 상대(둘 다 16m 안)와 둘레 허수아비가 느려진다
		var p := g.player
		var d0: Duelist = pg.sparrers[0]
		p.global_position = d0.global_position + Vector3(3, 0.1, 0)
		p.velocity = Vector3.ZERO
	if _f == 424 and pg:
		var p := g.player
		var used := p.use_skill("time_slow")
		var slowed := 0
		for d in pg.sparrers:
			if (d as Duelist).skills.slowed() and (d as Duelist).skills.slow_kind == "time":
				slowed += 1
		var field := false
		for c in g.get_children():
			if c is TimeField:
				field = true
		_check("시간 감속 → 대련 상대 둘", used and slowed == pg.sparrers.size(), "used=%s slowed=%d" % [used, slowed])
		_check("시간 감속 구역", field)
	if _f == 620 and pg:
		_check("대련 상대 마당 안", _spar_out == 0, "밖으로 나간 프레임 %d" % _spar_out)
		var moved := true
		for d in _spar_moved:
			moved = moved and float(_spar_moved[d]) > 1.5
		_check("대련 상대 움직임", moved and _spar_moved.size() == 2, str(_spar_moved.values()))
		var d0: Duelist = pg.sparrers[0]
		var before := pg.hits
		d0.take_hit({"damage": 9, "react": "normal", "dir": "side"}, Vector3.FORWARD, g.player)
		_check("대련 상대 맞으면 측정", pg.hits >= before, "%d → %d" % [before, pg.hits])
		var sb: PracticeTarget = null
		var mb: PracticeTarget = null
		for c in pg.get_children():
			if c is PracticeTarget and (c as PracticeTarget).kind == "button":
				if (c as PracticeTarget).id == "spar":
					sb = c
				elif (c as PracticeTarget).id == "c":
					mb = c
		_hit(sb, 5)
		_check("반격 켜기", pg.spar_attacks and d0.spar_attacks)
		_hit(mb, 5)
		_check("맵 버튼 → 에임 맵", Game.aim_map == "c", Game.aim_map)
	if _f == 640:
		g.player.global_position = Vector3(0, 0.1, 7.5)
		_shot("p1_practice")
		_next()


func _aim_part() -> void:
	var g := _game
	var aim := g.aim
	if _f == 5:
		_check("에임 맵", g.arena.layout == "b" and aim != null, g.arena.layout)
	if _f == 200 and aim:
		_check("숫자 세기 뒤 시작", aim.running and aim._alive.size() == AimChallenge.ALIVE, "running=%s alive=%d" % [aim.running, aim._alive.size()])
		var far := true
		for t in aim._alive:
			var d := Vector2((t as Node3D).global_position.x - g.player.global_position.x, (t as Node3D).global_position.z - g.player.global_position.z).length()
			far = far and d >= AimChallenge.NEAR - 0.1
		_check("표적은 떨어진 곳에", far)
		_hit(aim._alive[0], 10)
		_check("맞히면 점수 + 새 표적", aim.score == 1 and aim._alive.size() == AimChallenge.ALIVE, "score=%d alive=%d" % [aim.score, aim._alive.size()])
		_shot("a1_aim")
		aim.time_left = 0.05
	if _f == 330 and aim:
		_check("끝나면 기록 저장", AimChallenge.best_score("b") == 1 and not aim.running)
		_check("결과 메뉴", g.hud.menu_kind() == "aim_done", g.hud.menu_kind())
		_shot("a2_done")
		_next()


func _finish() -> void:
	if _backup != "":
		var f := FileAccess.open(Progress.PATH, FileAccess.WRITE)
		f.store_string(_backup)
	elif FileAccess.file_exists(Progress.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	print("PRACTICE => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
