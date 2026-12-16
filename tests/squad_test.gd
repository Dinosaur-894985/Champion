extends SceneTree
## AI 여럿과 싸우기 (1대2 · 1대3) 점검:
##  1) 준비: 상대가 사람 수만큼 나오고, 서로 떨어져 서고, 한 명 체력이 줄어 있고, 화면에 카드가 생긴다
##  2) 싸움: 자동 조종으로 싸우는 동안 '공격 차례'가 번갈아 넘어가고, 두 명 이상이 한꺼번에 휘두르지 않고,
##     AI 끼리 겹쳐 서지 않는다. 기다리는 AI 는 떨어져 서 있다.
##  3) 마무리: 한 명 쓰러뜨리면 "N명 남음" + 내 체력 회복, 모두 쓰러뜨리면 라운드 승리 → 결과 화면, 전적(1대3) 저장
##  4) 1대1 은 예전 그대로 (차례 나누기 없음)
## 실행: godot --headless --fixed-fps 60 -s res://tests/squad_test.gd   (-- n=2 로 1대2, shots=폴더 로 사진)

const GAME := preload("res://scenes/main.tscn")

var _fail := []
var _game: Game
var _f := 0
var _part := 0
var _n := 3
var _dir := ""
var _backup := ""
var _max_attackers := 0
var _multi_frames := 0
var _overlap_frames := 0
var _fight_frames := 0
var _wait_far := 0
var _wait_samples := 0
var _holders := {}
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
			_n = clampi(int(a.substr(2)), 2, 3)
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
	if _part > 3:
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
	return _game.squad.alive() if _game.squad else []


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
	if _f == 200:
		_shot("s1_start")
	if g.round_over:
		_report_fight()
		return
	if not g.squad.running:
		return
	# 자동 조종: 지금 공격해 오는 AI 를 보고, 휘두르기 직전에 막고, 빈틈에 벤다
	var live := _live()
	var foe: Duelist = g.squad.holder if g.squad.holder else (live[0] if not live.is_empty() else null)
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
	# 공정함: 가까이서 동시에 휘두르는 AI 수, AI 끼리 겹침, 기다리는 AI 의 거리
	var attackers := 0
	for d in live:
		if d.state in ["windup", "strike"] and (d as Node3D).global_position.distance_to(p.global_position) < 4.5:
			attackers += 1
		if g.squad.holder:
			_holders[d.get_instance_id()] = _holders.get(d.get_instance_id(), 0) + (1 if d == g.squad.holder else 0)
		# 방금 차례를 마치고 물러나는 중인 AI 는 아직 '기다리는' 게 아니다
		var leaving: bool = d == g.squad._last and g.squad._rest_t > 0.0
		if d != g.squad.holder and g.squad.holder != null and not leaving and _f % 10 == 0:
			_wait_samples += 1
			if (d as Node3D).global_position.distance_to(p.global_position) > 2.5:   # 칼이 닿지 않는 거리
				_wait_far += 1
	_max_attackers = maxi(_max_attackers, attackers)
	if attackers >= 2:
		_multi_frames += 1
	for i in live.size():
		for j in range(i + 1, live.size()):
			if (live[i] as Node3D).global_position.distance_to((live[j] as Node3D).global_position) < 0.8:
				_overlap_frames += 1
	if _f == 900:
		_shot("s2_fight")
	if g.squad.holder and _f > 900:
		var cam := p.camera
		if cam.is_position_behind(g.squad.holder.global_position):
			_shot_once("s3_arrow_behind")


var _taken := {}


func _shot_once(n: String) -> void:
	if not _taken.has(n):
		_taken[n] = true
		_shot(n)


func _report_fight() -> void:
	for a in ["block", "move_forward"]:
		Input.action_release(a)
	var g := _game
	var who := 0
	for k in _holders:
		if int(_holders[k]) > 30:
			who += 1
	var multi_pct := 100.0 * _multi_frames / maxf(_fight_frames, 1.0)
	_check("차례가 번갈아 넘어감", (g.squad.swaps >= 3 and who >= 2) or _fight_frames < 60 * 20, "넘김 %d번, 차례 가진 AI %d명" % [g.squad.swaps, who])
	_check("한꺼번에 휘두르지 않음", multi_pct < 2.0, "최대 %d명, 겹친 시간 %.1f%%" % [_max_attackers, multi_pct])
	_check("AI 끼리 겹쳐 서지 않음", _overlap_frames < _fight_frames * 0.03, "%d / %d 프레임" % [_overlap_frames, _fight_frames])
	_check("기다리는 AI 는 떨어져 있음", _wait_samples > 0 and _wait_far >= _wait_samples * 0.8, "%d / %d" % [_wait_far, _wait_samples])
	print("SQUAD 싸움 결과: %s" % ("졌음" if g.player.dead else ("이김" if g.round_over else "시간 끝")) + ", 남은 상대 %d명, 내 체력 %d, %.0f초" % [_live().size(), g.player.hp, _fight_frames / 60.0])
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
		_check("차례는 살아 있는 상대만", g.squad.holder == null or not g.squad.holder.dead)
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
