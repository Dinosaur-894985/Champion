extends SceneTree
## 2대2 방 점검: 게임 여러 개(방장 하나, 손님 하나~셋)를 같은 컴퓨터에서 띄워 한 방에 모으고 싸워 본다.
## 혼자 돌리지 말고 tools/team_test.sh 로 함께 띄운다.
##
##  1) 대기방: 모두 들어오고, 손님이 팀을 바꾸고, 모두 같은 자리표를 본다. 빈자리는 AI
##  2) 첫 경기(3판 2선승): 사람과 AI 가 서로 때린다. 우리 편은 때려도 안 다친다. 라운드 결과가 모두 같다
##     leave=1 인 손님은 2라운드에 나간다 → 다음 라운드부터 그 자리를 AI 가 잇는다
##     leave=2 는 방장이 아직 1라운드 장면일 때 나간다 → 2라운드부터 AI 가 잇고, 모두가 그 AI 를 살아 있는 것으로 봐야 한다
##  3) 방장이 모두를 대기방으로 데려가고, 두 번째 경기(단판), 이어서 '다시 대결'로 세 번째 경기까지 시작한다
##  4) 방장이 나가면 손님들이 알아챈다
##
## 실행 인자: role=host|guest n=번호 humans=사람 수 via=enet|room leave=1
## 끝에 "TEAM 이름 => OK" 와 라운드 결과 "ROUNDS 이름 ..." 한 줄. 결과가 모두 같은지는 스크립트가 본다.

var _role := "host"
var _n := 0
var _humans := 4
var _via := "enet"
var _port := 24790
var _codefile := "/tmp/champion_team_code.txt"
var _leaver := false
var _leave_early := false       # leave=2: 1라운드가 끝나고 2라운드를 불러오는 참에 나간다
var _between := 0
var _swap_leave := false        # leaves=2: 방장이 2라운드를 늦게 불러온다
var _leaves := false            # 이번 점검에서 누군가 중간에 나간다
var _fail := []
var _frame := 0
var _start_ms := 0
var _joined := false
var _moved := false
var _build: CharacterBuild
var _game: Game
var _phase := 1                 # 몇 번째 경기
var _phase_seen := {}
var _rounds := []               # "경기:라운드:이긴 팀"
var _round_logged := false
var _round_ms := 0
var _wait_ms := 0
var _lost := ""
var _traffic := {}              # 누가 누구를 때렸나 -> 수
var _moved_dist := [0.0, 0.0, 0.0, 0.0]
var _from := [null, null, null, null]
var _spectated := false
var _shots := ""
var _shot_names := {}
var _early := false
var _mode := "duel"             # zone: 점령전 (지킬 시간을 8초로 줄여서)
var _ups := 0                   # 점령전: 다시 나온 몸 수
var _rules := []                # 변칙 규칙 (rules=vampire,fling,...)
var _drained := 0               # 흡혈로 되찾은 체력
var _fall := false              # 첫 라운드에 일찍 쓰러진다 (우리 편 구경 화면을 보려고)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"role": _role = kv[1]
			"n": _n = int(kv[1])
			"humans": _humans = int(kv[1])
			"via": _via = kv[1]
			"port": _port = int(kv[1])
			"signal": NetRoom.server_url = kv[1]
			"codefile": _codefile = kv[1]
			"leave":
				_leaver = true
				_leave_early = kv[1] == "2"
			"leaves":
				_leaves = kv[1] != "0"
				_swap_leave = kv[1] == "2"
			"shots": _shots = kv[1]
			"mode": _mode = kv[1]
			"rules": _rules = Array(kv[1].split(",", false))
			"fall": _fall = kv[1] == "1"
	seed(100 + _n)
	if _mode == "zone":
		Conquest.need = 8.0
	Game.record_results = false
	_build = CharacterBuild.preset(["검객", "탱커", "암살자", "검객"][_n])
	_build.name = _name()
	PlayerProfile.nickname = ["바람검", "달토끼", "초코우유", "번개손"][_n]
	PlayerProfile._loaded = true
	Game.test_player_build = _build
	var net := Net.link()
	net.disconnected.connect(func(r: String): _lost = r)
	net.status_changed.connect(func(t: String): print("TEAM %s status: %s" % [_name(), t]))
	net.team_changed.connect(_on_team)
	net.team_changed.connect(_watch_leave)
	var info := {"map": "b", "wins": 2, "mix": 1, "diff": "easy"}
	if _role == "host":
		if _via == "room":
			net.host_team_room(_build, info)
		elif net.host_team_enet(_build, info, _port) != OK:
			_fail.append("cannot open")
	elif _via == "enet":
		net.join_team_enet(_build, "127.0.0.1", _port)
	_start_ms = Time.get_ticks_msec()


func _name() -> String:
	return "방장" if _role == "host" else "손님%d" % _n


func _team() -> TeamNet:
	return Net.link().team


func _on_team() -> void:
	var t := _team()
	if t == null:
		return
	var s := []
	for i in 4:
		s.append(t.title(i) if not t.seats[i].is_empty() else "-")
	print("TEAM %s seats %s (me %d)" % [_name(), s, t.my_seat])


## 누가 나간 소식을 어느 장면에서 받았는지 남긴다 (라운드가 바뀌는 참이면 컴퓨터마다 다르다)
func _watch_leave() -> void:
	var t := _team()
	if t != null and not t.seat_left.is_connected(_on_left):
		t.seat_left.connect(_on_left)


func _on_left(seat: int) -> void:
	var tm: TeamMatch = _game.team_match if is_instance_valid(_game) else null
	print("TEAM %s saw seat %d leave: round %d, started=%s, old scene=%s" % [_name(), seat, Game.match_round,
			tm != null and tm.started, is_instance_valid(_game) and _game.round_over])


## 1라운드가 끝나고 2라운드 장면을 불러오기 직전
func _between_rounds() -> bool:
	return is_instance_valid(_game) and current_scene == _game and _game.round_over and Game.match_round == 2 and _phase == 1


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 2 and current_scene == null:
		change_scene_to_file("res://scenes/main.tscn")
	if _swap_leave and _role == "host":
		# 라운드가 바뀌는 동안만 방장을 느리게: 나간 소식을 방장은 앞 라운드에서, 손님은 새 라운드에서 받는다
		Engine.max_fps = 1 if _between_rounds() else 0
	elif _leave_early and _between_rounds():
		Engine.max_fps = 3   # 둘 다 1라운드를 끝낸 뒤에 나가게 조금 기다린다
		_between += 1
	var now := Time.get_ticks_msec()
	if now - _start_ms > 230000:
		_dump(now)
		_fail.append("timeout (phase %d, round %d, menu %s)" % [_phase, Game.match_round, _game.hud.menu_kind() if is_instance_valid(_game) else "-"])
		return _finish()
	if _via == "room":
		_room_code(now)
	if _lost != "":
		if _role == "host" or _phase < 3:
			_fail.append("lost: " + _lost)
		return _finish()
	var g = current_scene
	if not g is Game:
		return false
	if g != _game:
		_game = g
		_round_logged = false
		_round_ms = 0
		_from = [null, null, null, null]
	if _team() == null:
		return false
	if not Net.online:
		return _lobby(now)
	if _game.team_match == null:
		return false
	return _match(now)


## 시간이 다 됐을 때 멈춘 까닭을 알 수 있게: 라운드가 얼마나 됐고 몸 넷이 어디서 무엇을 하나
func _dump(now: int) -> void:
	if not is_instance_valid(_game) or _game.team_match == null:
		return
	print("TEAM %s stuck: round %.0fs started=%s fighting=%s over=%s" % [_name(), (now - _round_ms) / 1000.0, _game.team_match.started, _game.fighting, _game.round_over])
	for b in _game.team_match.bodies:
		if is_instance_valid(b):
			print("TEAM   seat %d %s hp=%d dead=%s state=%s at %s" % [b.seat, b.weapon, b.hp, b.dead, b.sm.state, b.global_position.snappedf(0.1)])


## 방장은 방이 열리면 코드를 파일에 적고, 손님은 그 파일을 기다렸다가 코드로 들어간다
func _room_code(now: int) -> void:
	var net := Net.link()
	if _role == "host":
		if not _joined and net.room and net.room._opened:
			_joined = true
			FileAccess.open(_codefile, FileAccess.WRITE).store_string(net.room_code)
	elif not _joined and FileAccess.file_exists(_codefile) and now - _start_ms > 1000 * _n:
		_joined = true
		net.join_room(_build, FileAccess.get_file_as_string(_codefile).strip_edges())


func _lobby(now: int) -> bool:
	var t := _team()
	if _phase == 1 and _role == "guest" and _n == 1 and not _moved and t.humans() == _humans:
		_moved = true
		t.change_team(t.my_seat)
	if _role != "host" or t.humans() < _humans - (1 if _leaves and _phase > 1 else 0):
		return false
	if _wait_ms == 0:
		_wait_ms = now
	if now - _wait_ms < 2500:
		return false
	_shot("lobby")
	_wait_ms = 0
	if _phase == 1:
		t.message.connect(_count_traffic)
		# rseed 106: 깜짝 규칙이 흡혈+난사 → 무기 뽑기+필살기 → 빨리 감기+날리기 순으로 나온다.
		# 한 방 승부·달나라가 일찍 나오는 씨앗이면 서로 때릴 틈이 적다 (둘은 party_test 가 본다)
		t.start_match({"map": "b", "wins": 2, "mix": 7, "diff": "easy", "mode": _mode, "rules": _rules, "rseed": 106})
	else:
		if _game.hud.menu_kind() != "team_lobby":
			_fail.append("menu after match is %s" % _game.hud.menu_kind())
		t.start_match({"map": "c", "wins": 1, "mix": 0, "diff": "easy", "mode": _mode})
	return false


## 방장이 받은 결과를 센다 (손님이 방장 쪽 공격을 맞거나 막았다)
func _count_traffic(m: Dictionary) -> void:
	if str(m.t) == "res" and str(m.get("r", "none")) != "none":
		_add("host>guest" if _team().human(int(m.to)) else "ai>guest")


func _add(k: String) -> void:
	_traffic[k] = _traffic.get(k, 0) + 1


func _match(now: int) -> bool:
	var tm := _game.team_match
	if tm.started and _round_ms == 0:
		_round_ms = now
		if not _rules.is_empty() and _phase == 1:
			_check_rules(tm)
		if _swap_leave and Game.match_round == 2 and _phase == 1:
			# 나간 자리는 벌써 AI 다. 한 화면에서만 쓰러져 있으면 서로 때릴 수 없어 라운드가 끝나지 않는다
			for b in tm.bodies:
				if b.dead:
					_fail.append("seat %d is dead at the start of round 2" % b.seat)
		if Game.match_round == 1 and not _game.round_over:
			_check_bodies(tm)
		if _mode == "zone":
			_watch_zone(tm)
		for b in tm.bodies:
			if _role == "host" and b is Duelist and not (b is NetDuelist):
				b.hp_changed.connect(func(_v, _m):
					if b.last_hit_by is NetDuelist:
						_add("guest>ai"))
		if _role == "guest":
			_game.player.attack_received.connect(func(r: String): _add("got_" + r))
	if tm.started:
		for i in 4:
			var b: Fighter = tm.bodies[i]
			if _from[i] == null:
				_from[i] = b.global_position
			_moved_dist[i] = maxf(_moved_dist[i], b.global_position.distance_to(_from[i]))
	if tm.started and not _game.fighting and _game.player.controls_enabled and not _early:
		_early = true
		_fail.append("controls on during the countdown")
	if _game._spec_cam:
		_spectated = true
		_shot("spectate", 2.0)
	if _leaver and _phase == 1 and Game.match_round == 2 \
			and (_between >= 2 or (not _game.round_over and _round_ms > 0 and now - _round_ms > 6000)):
		Net.link().close()
		return _finish(true)
	if _phase == 3 and _round_ms > 0 and now - _round_ms > 5000:
		return _finish() if _role == "host" else false   # 방장이 나간다
	if _game.round_over:
		_after_round(now)
	else:
		_bot(now)
	return false


func _after_round(now: int) -> void:
	_release()
	if not _round_logged:
		_round_logged = true
		var won := TeamNet.team_of(_team().my_seat)
		if not _game._cine_won:
			won = 1 - won
		if _mode == "zone" and _game.team_match.conquest.score[won] < Conquest.need - 1.0:
			_fail.append("score %s but team %d won" % [_game.team_match.conquest.score, won])
		_rounds.append("%d:%d:%d" % [_phase, Game.match_round, won])
	if not (_game.hud.menu_kind() in ["win", "lose"]) or not _game._match_over:
		return
	_shot("result")
	if _role == "guest":
		if not _phase_seen.has(_phase):
			_phase_seen[_phase] = true
			_next_phase.call_deferred()
		return
	if _wait_ms == 0:
		_wait_ms = now
	if now - _wait_ms > 2500:
		_wait_ms = 0
		_round_ms = 0
		_phase += 1
		_game._on_menu_choice("team_lobby" if _phase == 2 else "team_again")


## 손님: 결과 화면을 본 뒤 다음 장면이 오면 다음 단계
func _next_phase() -> void:
	var g := _game
	while is_instance_valid(g) and current_scene == g:
		await process_frame
	_phase += 1


## 변칙 규칙: 모두 같은 규칙과 같은 무기를 쓰나 (결과 줄에 적어 스크립트가 견준다)
func _check_rules(tm: TeamMatch) -> void:
	var arms := []
	for b in tm.bodies:
		arms.append(b.weapon)
	_rounds.append("[%s|%s]" % [",".join(PackedStringArray(PartyRules.active)), ",".join(PackedStringArray(arms))])
	var me := _game.player
	var seen := [me.hp]
	me.hp_changed.connect(func(v: int, _m: int):
		if v > seen[0]:
			_drained += v - seen[0]
		seen[0] = v)


## 점령전: 자리 규칙이 켜졌고, 쓰러진 몸은 체력이 찬 채 자기 진영에서 다시 나온다
func _watch_zone(tm: TeamMatch) -> void:
	if tm.conquest == null:
		_fail.append("no conquest")
		return
	for b in tm.bodies:
		var f := b as Fighter
		var was := [false]
		f.died.connect(func(): was[0] = true)
		f.hp_changed.connect(func(v: int, m: int):
			if was[0] and v == m and not f.dead:
				was[0] = false
				if tm._decided:
					return   # 라운드가 끝나 승리 동작을 하려고 그 자리에서 일어난 것 (TeamMatch): 다시 나오기가 아니다
				_ups += 1
				var home := Conquest.camp(_game.arena, TeamNet.team_of(f.seat))
				if home.all(func(p): return f.global_position.distance_to(p) > 1.0):
					_fail.append("seat %d came back at %s" % [f.seat, f.global_position]))


func _check_bodies(tm: TeamMatch) -> void:
	var me := _game.player
	var mate := _game.mate
	var n := {1: 0, 2: 0}
	for b in tm.bodies:
		n[b.team] += 1
	if n != {1: 2, 2: 2} or mate.team != me.team or _game.duelists.size() != 2:
		_fail.append("teams wrong %s" % [n])
	# 우리 편끼리는 다치지 않는다
	var hp := [me.hp, mate.hp]
	var info := {"move": "slash1", "damage": 30, "react": "flinch", "guard": "break", "dir": "side"}
	if me.receive_attack(info, mate) != "none" or mate.take_hit(info, Vector3.FORWARD, me) != "none" \
			or mate.take_grab(info, me) != "none" or [me.hp, mate.hp] != hp:
		_fail.append("friendly fire")
	if UltKit.foes(me).size() != 2:
		_fail.append("foes() = %d" % UltKit.foes(me).size())


func _release() -> void:
	for a in ["move_forward", "block", "jump"]:
		Input.action_release(a)


## 자동 조종: 가까운 상대에게 걸어가 벤다. 라운드가 20초(점령전 8초)를 넘으면 한쪽이 약해져 끝이 난다
var _emote_sent := false
var _emote_seen := false        # 다른 사람의 인사가 내 화면에도 보였다


func _bot(now: int) -> void:
	var p := _game.player
	if _game.fighting and now - _round_ms > (8000 if _mode == "zone" else 20000) and _frame % 30 == 0:
		# 1·3라운드는 1팀, 2라운드는 2팀이 이기는 쪽으로 (방장은 AI 도, 자기가 쓰러진 뒤에도)
		var weak := 0 if Game.match_round == 2 else 1
		for b in _game.team_match.bodies:
			if _game.team_match.acts(b) and not b.dead and TeamNet.team_of(b.seat) == weak:
				b.hp = 1
	if not p.controls_enabled or p.dead:
		_release()
		return
	if not _emote_sent and Game.match_round == 1:
		_emote_sent = p.emotes.play("wave")
	for b in _game.team_match.bodies:
		if b is NetDuelist and is_instance_valid(b) and (b as NetDuelist).rig._emo_id == "wave":
			_emote_seen = true
	var foe: Fighter = null
	for d in _game.duelists:
		if is_instance_valid(d) and not d.dead and (foe == null
				or d.global_position.distance_to(p.global_position) < foe.global_position.distance_to(p.global_position)):
			foe = d
	if _role == "guest" and _mode == "duel" and now - _round_ms < 15000:
		# 손님은 먼저 AI 를 노린다: 가까운 쪽만 쫓으면 사람끼리만 싸우다 끝나 '손님이 AI 를 때렸나'를 못 볼 때가 있다
		for d in _game.duelists:
			if is_instance_valid(d) and not d.dead and not _team().human(d.seat):
				foe = d
	if foe == null:
		return
	if _fall and Game.match_round == 1 and now - _round_ms > 12000:
		p.hp = 1
	var goal := foe.global_position
	if _mode == "zone" and now - _round_ms > 8000 and TeamNet.team_of(p.seat) != (0 if Game.match_round == 2 else 1) \
			and goal.distance_to(p.global_position) > 3.0:
		goal = Vector3.ZERO   # 이길 팀은 자리로 가서 지킨다 (서로 쫓기만 하면 아무도 못 차지한다)
	var to := goal - p.global_position
	to.y = 0
	var dist := to.length()
	var face := to
	var blocked := not UltKit.clear(p, p.global_position + Vector3.UP, goal + Vector3.UP)
	if blocked or (_mode == "zone" and dist > 4.0):
		# 사이에 구조물이 있다: 곧장 걷지 않고 길을 따라간다 (안 그러면 둘이 마주 보고 벽만 민다)
		var path := _game.arena.find_path(p.global_position, goal, false)
		if path.size() > 2:
			face = path[1].pos - p.global_position
		elif blocked:
			face = to.rotated(Vector3.UP, 1.2 if now / 3000 % 2 == 0 else -1.2)
	if dist > 0.1:
		p.rotation.y = atan2(-face.x, -face.z)
	if dist < 5.0:
		_shot("fight%d" % Game.match_round)
	Input.action_press("move_forward") if dist > 2.0 or blocked else Input.action_release("move_forward")
	# 1.2m 상자는 길이 위로 나 있다: 걷기만 하면 상자 앞에 서 있게 된다
	Input.action_press("jump") if blocked and _frame % 40 < 20 else Input.action_release("jump")
	if foe.global_position.distance_to(p.global_position) < 2.6 and p.sm.state == "free" and _frame % 20 == 0:
		p.attack_pressed(["side", "high", "mid"][randi() % 3])
		p.attack_released()


## shots=폴더: 이 쪽 화면을 몇 장 찍는다 (그림이 그려지는 실행에서만)
func _shot(shot_name: String, delay := 0.0) -> void:
	if _shots == "" or _shot_names.has(shot_name):
		return
	_shot_names[shot_name] = true
	if delay > 0.0:
		await create_timer(delay).timeout
	DirAccess.make_dir_recursive_absolute(_shots)
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("%s/%s_%s.png" % [_shots, _role + str(_n), shot_name])


func _finish(left := false) -> bool:
	_release()
	if not left:
		if _phase < 3:
			_fail.append("stopped at phase %d" % _phase)
		for i in 4:
			if _moved_dist[i] < 2.0:
				_fail.append("seat %d did not move (%.1f)" % [i, _moved_dist[i]])
		if not _emote_seen:
			_fail.append("no emote from the others (sent=%s)" % _emote_sent)
		if _mode == "zone" and _ups == 0:
			_fail.append("nobody came back")
		if _role == "guest" and _lost == "":
			_fail.append("host leaving not noticed")
		if _role == "host" and _mode == "duel" and _humans < 4 and int(_traffic.get("guest>ai", 0)) < 1:
			_fail.append("guest never hit an AI")
	print("TEAM %s traffic %s spectated=%s ups=%d lost='%s'" % [_name(), _traffic, _spectated, _ups, _lost])
	print("ROUNDS %s%s %s" % [_role + str(_n), "(left)" if left else "", " ".join(_rounds)])
	print("TEAM %s => %s %s" % [_role + str(_n), "OK" if _fail.is_empty() else "FAIL", _fail])
	Net.link().close()
	quit(0 if _fail.is_empty() else 1)
	return true
