extends SceneTree
## AI 여럿과 싸우기 (1대2 · 1대3) 점검:
##  1) 준비: 상대가 사람 수만큼 나오고, 서로 떨어져 서고, 한 명 체력이 줄어 있고, 화면에 카드가 생긴다
##  2) 싸움(협공): 자동 조종으로 싸우는 동안 모두가 공격하고, 공격 동작이 서로 겹치고(함께 덤빔),
##     옆뒤로 둘러싸고, 그래도 칼이 닿는 순간은 엇갈리고, AI 끼리 겹쳐 서지 않는다.
##  3) 마무리: 한 명 쓰러뜨리면 "N명 남음" + 내 체력 회복, 모두 쓰러뜨리면 라운드 승리 → 결과 화면, 전적(1대3) 저장
##  4) 1대1 은 예전 그대로 (협공 없음)
## 실행: godot --headless --fixed-fps 60 -s res://tests/squad_test.gd   (-- n=2 로 1대2, shots=폴더 로 사진)
## 난이도 재기: -- fight=1 n=1|2|3 secs=150 seed=N diff=... (싸움만 하고 결과 한 줄. 여러 판을 돌려 이긴 수를 본다)

const FIGHTS := 3   # 한 판은 13~40초라 함께 공격한 비율이 1~35% 로 흔들린다: 세 판을 합쳐서 본다

const GAME := preload("res://scenes/main.tscn")

var _fail := []
var _game: Game
var _fights := 0             # 끝난 싸움 수
var _f := 0
var _part := 0
var _n := 3
var _dir := ""
var _backup := ""
var _max_attackers := 0
var _multi_frames := 0
var _overlap_frames := 0
var _fight_frames := 0
var _group_frames := 0       # 둘 이상 살아 있던 프레임
var _around := 0
var _around_samples := 0
var _starts := {}            # AI -> 휘두르기 시작한 횟수
var _was := {}
var _last_strike := [null, -99]
var _strikes := 0
var _clash := 0              # 서로 다른 AI 의 칼이 거의 같은 순간에 나온 횟수
var _fight_only := false     # fight=1
var _foe: Duelist
var _hp_before := 0
var _max_s := 75
var _t0 := -1
var _react := 12   # react=프레임 (0 = 바로 봄)
var _seen := []
var _rec_before: Array = [0, 0]
var _seed := 20261204


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("secs="):
			_max_s = int(a.substr(5))
		elif a.begins_with("diff="):
			Game.difficulty = a.substr(5)
		elif a.begins_with("seed="):
			_seed = int(a.substr(5))
		elif a.begins_with("map="):
			Game.map_choice = a.substr(4)   # 맵 a/b/c/d
		elif a.begins_with("react="):
			_react = int(a.substr(6))
		elif a.begins_with("n="):
			_n = clampi(int(a.substr(2)), 1, 3)
		elif a == "fight=1":
			_fight_only = true
	if FileAccess.file_exists(Progress.PATH):
		_backup = FileAccess.get_file_as_string(Progress.PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	seed(_seed)
	Game.test_player_build = CharacterBuild.preset("검객")
	if Game.difficulty == "":
		Game.difficulty = "normal"
	Game.opponent_mode = "random"
	if Game.map_choice == "":
		Game.map_choice = "a"
	Game.mix_override = 0
	Game.rounds_override = 1
	_next()


func _check(name: String, ok: bool, info := "") -> void:
	print("SQUAD %-34s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _shot(n: String) -> void:
	if _dir != "":
		root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))


func _next() -> void:
	_part += 1
	_f = 0
	_t0 = -1
	if _game:
		_game.queue_free()
		_game = null
	if _part > (1 if _fight_only else 3):
		_finish()
		return
	Engine.time_scale = 1.0
	paused = false
	Game.reset_match()
	Game.current_opponent = null
	Game.current_squad = []
	Game.squad_size = 1 if _part == 3 else _n
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	match _part:
		1:
			_fight_part()
		2:
			_finish_part()
		3:
			_solo_part()
	return false


func _live() -> Array:
	return _game.squad.alive() if _game.squad else [_game.duelist].filter(func(d): return not d.dead)


func _fight_part() -> void:
	var g := _game
	var p: Player = g.player
	if _f == 1 and _dir != "":
		g.hud.show_menu("opponent")
	if _f == 60:
		_shot("s0_menu")
	if _f == (61 if _dir != "" else 4):
		g.hud.hide_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _fight_only:
			return
		var ds: Array = g.duelists
		var min_gap := 99.0
		for i in ds.size():
			for j in range(i + 1, ds.size()):
				min_gap = minf(min_gap, (ds[i] as Node3D).global_position.distance_to((ds[j] as Node3D).global_position))
		_check("상대 수", ds.size() == _n and g.squad != null, "%d명" % ds.size())
		_check("처음 자리 서로 떨어짐", min_gap > 3.0, "%.1fm" % min_gap)
		var d0: Duelist = ds[0]
		_check("한 명 체력 줄임", d0.max_hp == roundi(d0.build.max_hp() * SquadDirector.hp_scale(_n)), "%d / %d" % [d0.max_hp, d0.build.max_hp()])
		var colors := {}
		for d in ds:
			colors[d.build.color] = true
		_check("옷 색 서로 다름", colors.size() == _n and not colors.has(p.build.color))
		var weapons := {}
		for d in ds:
			weapons[d.weapon] = true
		_check("무기 서로 다름 (랜덤)", weapons.size() == _n, str(weapons.keys()))
		_check("화면 카드", g.hud._squad_strip != null and g.hud._squad_strip.members.size() == _n)
		_check("점수판 이름", g.hud._enemy_title == "AI %d명" % _n, g.hud._enemy_title)
	if _f == 10:
		Engine.time_scale = 1.0   # 앞 싸움이 끝날 때 걸린 슬로모션이 새 장면까지 남지 않게
	if _f == 200:
		_shot("s1_start")
	if g.round_over:
		_report_fight()
		return
	if not (g.squad.running if g.squad else g.duelist.active):
		return
	# 자동 조종: 지금 공격해 오는 AI 를 보고, 휘두르기 직전에 막고, 빈틈에 벤다
	var live := _live()
	var foe := _pick_foe(live, p)
	if foe == null or p.dead or _f > 60 * _max_s:
		_report_fight()
		return
	_fight_frames += 1
	var to := foe.global_position - p.global_position
	to.y = 0
	var dist := to.length()
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = deg_to_rad(-6)
	# 사람처럼 늦게 본다 (react 프레임 전 모습으로 판단)
	_seen.append([foe, foe.state, foe._windup_len - foe._state_t, foe.attack_dir()])
	var look: Array = _seen.pop_front() if _seen.size() > _react else [null, "", 9.0, ""]
	var late_left := float(look[2]) - _react / 60.0
	if look[0] == foe and look[1] == "windup" and late_left < 0.14 and dist < 3.2:
		p.set_guard(str(look[3]) if randf() > 0.2 else AttackDir.SIDE)
		Input.action_press("block")
	elif foe.state != "strike":
		Input.action_release("block")
	if dist > 2.3 and foe.state != "windup":
		Input.action_press("move_forward")
	else:
		Input.action_release("move_forward")
	if dist < 2.6 and foe.state in ["recover", "stagger", "circle", "idle", "approach"] and p.sm.state == "free" and _f % 14 == 0:
		p._request_attack("light")
	if p.special_ready() and dist < 3.0 and p.sm.state == "free" and foe.state in ["stagger", "recover", "circle", "approach"]:
		Input.action_release("block")
		p.try_special()
	# 협공: 가까이서 함께 공격하는 AI 수, 칼이 나온 순간의 간격, 둘러싼 각도
	var attackers := 0
	for d in live:
		if d.state in ["windup", "strike"] and (d as Node3D).global_position.distance_to(p.global_position) < 4.5:
			attackers += 1
		if d.state == "windup" and _was.get(d) != "windup":
			var i := g.duelists.find(d)
			_starts[i] = _starts.get(i, 0) + 1
		if d.state == "strike" and _was.get(d) != "strike":
			_strikes += 1
			if _last_strike[0] != d and _f - int(_last_strike[1]) < 6:
				_clash += 1
			_last_strike = [d, _f]
		_was[d] = d.state
	if live.size() > 1:
		_group_frames += 1
	if live.size() > 1 and _f % 10 == 0:
		_around_samples += 1
		if _spread(live, p) > 70.0:
			_around += 1
	_max_attackers = maxi(_max_attackers, attackers)
	if attackers >= 2:
		_multi_frames += 1
	for i in live.size():
		for j in range(i + 1, live.size()):
			if (live[i] as Node3D).global_position.distance_to((live[j] as Node3D).global_position) < 0.8:
				_overlap_frames += 1
	if _f == 900:
		_shot("s2_fight")
	if g.squad and g.squad.threat and _f > 300:
		if attackers >= 2:
			_shot_once("s3_together")
		if p.camera.is_position_behind(g.squad.threat.global_position):
			_shot_once("s3_arrow_behind")


## 누구를 상대할까 (사람 흉내): 곧 칼이 닿을 AI 가 가까이 있으면 그쪽, 아니면 보던 상대를 계속, 없으면 가까운 상대
func _pick_foe(live: Array, p: Player) -> Duelist:
	var best: Duelist = null
	var best_s := INF
	for d in live:
		var s: float = (d as Node3D).global_position.distance_to(p.global_position)
		if d.state == "windup" and s < 3.6:
			s = -5.0 + d._windup_len - d._state_t
		if d == _foe:
			s -= 0.8
		if s < best_s:
			best_s = s
			best = d
	_foe = best
	return best


## 나를 가운데 두고 AI 들이 벌어진 각도 (가장 크게 벌어진 둘 사이, 도)
func _spread(live: Array, p: Player) -> float:
	var most := 0.0
	for a in live:
		for b in live:
			var va: Vector3 = a.global_position - p.global_position
			var vb: Vector3 = b.global_position - p.global_position
			most = maxf(most, rad_to_deg(Vector2(va.x, va.z).angle_to(Vector2(vb.x, vb.z))))
	return most


var _taken := {}


func _shot_once(n: String) -> void:
	if not _taken.has(n):
		_taken[n] = true
		_shot(n)


func _report_fight() -> void:
	for a in ["block", "move_forward"]:
		Input.action_release(a)
	var g := _game
	var who := _starts.size()
	var multi_pct := 100.0 * _multi_frames / maxf(_group_frames, 1.0)
	var out := "졌음" if g.player.dead else ("이김" if g.round_over else "시간 끝")
	print("SQUAD 싸움 결과: %s, 남은 상대 %d명, 내 체력 %d, %.0f초, 함께 공격 %.0f%%, 도와주기 %d번" % [out, _live().size(), g.player.hp,
			_fight_frames / 60.0, multi_pct, g.duelists.reduce(func(n, d): return n + int(d.stats.get("cover", 0)), 0)])
	if _fight_only:
		_next()
		return
	_fights += 1
	if _fights < FIGHTS:
		_seen.clear()
		_was.clear()
		_last_strike = [null, -99]
		_foe = null
		_part -= 1
		_next()
		return
	_check("모두 공격에 나섬", who == _n, "%d명 %s" % [who, str(_starts.values())])
	_check("함께 덤빔 (공격이 겹친 시간)", multi_pct >= 2.0 and _max_attackers >= 2, "최대 %d명, %.1f%%" % [_max_attackers, multi_pct])
	# (판마다 50~95% 로 흔들린다. 둘러싸기가 아예 멈춘 것만 잡도록 넉넉하게)
	_check("옆뒤로 둘러쌈", _around >= _around_samples * (0.25 if _n > 2 else 0.1), "%d / %d" % [_around, _around_samples])
	_check("칼이 닿는 순간은 엇갈림", _clash <= maxi(2, _strikes / 8), "겹침 %d / 공격 %d번" % [_clash, _strikes])
	_check("AI 끼리 겹쳐 서지 않음", _overlap_frames < _fight_frames * 0.03, "%d / %d 프레임" % [_overlap_frames, _fight_frames])
	_next()


## 한 명씩 쓰러뜨려 본다 (싸움 결과와 상관없이 승리 흐름을 점검)
func _finish_part() -> void:
	var g := _game
	var p: Player = g.player
	if _f == 3:
		g.hud.hide_menu()
	if _t0 < 0:
		if not g.squad.running:
			return
		_t0 = _f
		_rec_before = Records.load_all().squads.get(str(_n), [0, 0])
	var t := _f - _t0
	if t == 20:
		p.hp = maxi(p.max_hp / 2, 1)
		p.hp_changed.emit(p.hp, p.max_hp)
		_hp_before = p.hp
		var d: Duelist = g.duelists[0]
		d._apply_damage(9999, Vector3.FORWARD, true)
	if t == 30:
		_check("한 명 쓰러짐 → 남은 수", _live().size() == _n - 1 and not g.round_over, "%d명 남음" % _live().size())
		_check("쓰러뜨리면 체력 회복", p.hp == mini(p.max_hp, _hp_before + roundi(p.max_hp * SquadDirector.HEAL_ON_DOWN)), "%d → %d" % [_hp_before, p.hp])
		_check("쓰러진 상대에서 조준 옮김", p.opponent != g.duelists[0] and not (p.opponent as Duelist).dead)
		_check("위협 표시는 살아 있는 상대만", g.squad.threat == null or not g.squad.threat.dead)
	if t == 50:
		for d in _live():
			d._apply_damage(9999, Vector3.FORWARD, true)
	if t == 55:
		_check("모두 쓰러뜨리면 라운드 승리", g.round_over and Game.match_wins == [1, 0], str(Game.match_wins))
	if t == 400:   # 느린 화면 + 승리 포즈 (약 4.8초) 뒤
		_check("결과 화면", g.hud.menu_kind() == "win", g.hud.menu_kind())
		_shot("s4_result")
		var r := Records.load_all()
		_check("전적: %s" % Game.SQUAD_NAMES[_n], r.squads.get(str(_n), []) == [int(_rec_before[0]) + 1, int(_rec_before[1])], str(r.squads))
		_check("1대%d 은 최단 기록 안 잼" % _n, (r.fastest as Dictionary).is_empty(), str(r.fastest))
		_next()


func _solo_part() -> void:
	var g := _game
	if _f == 5:
		_check("1대1 은 그대로", g.duelists.size() == 1 and g.squad == null and g.duelist.squad == null
				and g.duelist.max_hp == g.duelist.build.max_hp())
		_next()


func _finish() -> void:
	Game.test_player_build = null
	Game.squad_size = 0
	if _backup != "":
		var f := FileAccess.open(Progress.PATH, FileAccess.WRITE)
		f.store_string(_backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.PATH))
	print("SQUAD => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
