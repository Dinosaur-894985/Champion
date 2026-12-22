extends SceneTree
## 온라인에서 자리 바꾸기·벽 세우기·스킬 훔치기 점검 (tools/net_skill_test.sh 로 함께 띄운다).
##  1) 방장이 자리를 바꾼다 → 두 화면 모두에서 두 사람이 맞바뀐다
##  2) 손님이 벽을 세운다 → 방장 화면에도 선다. 방장이 치면 손님 쪽 내구도가 닳고, 부수면 두 화면에서 사라진다
##  3) 손님이 훔친다 → 방장이 쓴 자리 바꾸기가 나가고 다시 맞바뀐다
##  4) 방장이 피하는 중이면 안 바뀐다
##  5) (2대2) 방장 컴퓨터의 AI 가 손님과 자리를 바꾼다. 셋째 사람은 지켜보기만 한다
## 실행 인자: mode=duel|team n=0(방장)|1|2 port=번호 clock=파일

var _mode := "duel"
var _n := 0
var _port := 24890
var _fail := []
var _t := -1.0
var _zero := 0.0
var _clock := "/tmp/champion_net_skill_clock.txt"
var _did := {}
var _v := {}
var _start_ms := 0
var _sent := false
var _ready_ms := 0
var _lost := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		match kv[0]:
			"mode": _mode = kv[1]
			"n": _n = int(kv[1])
			"port": _port = int(kv[1])
			"clock": _clock = kv[1]
	seed(40 + _n)
	Game.record_results = false
	var b := CharacterBuild.preset("검객")
	b.name = ["방장", "손님", "구경"][_n]
	b.skills = [["swap"], ["barricade", "steal"], ["wall"]][_n]
	Game.test_player_build = b
	var net := Net.link()
	net.disconnected.connect(func(r: String):
		_lost = true
		print("NETSKILL %d lost %s" % [_n, r]))
	var info := {"map": "a", "wins": 2, "mix": 0, "diff": "easy"}
	if _mode == "team":
		if _n == 0:
			net.host_team_enet(b, info, _port)
		else:
			net.join_team_enet(b, "127.0.0.1", _port)
	else:
		net.connected.connect(func(): net.begin_match())
		if _n == 0:
			net.host_enet(b, info, _port)
		else:
			net.join_enet(b, "127.0.0.1", _port)
	_start_ms = Time.get_ticks_msec()


func _process(_delta: float) -> bool:
	if Engine.get_process_frames() == 2 and current_scene == null:
		change_scene_to_file("res://scenes/main.tscn")
	var now := Time.get_ticks_msec()
	if now - _start_ms > 80000:
		_fail.append("timeout t=%.1f" % _t)
		return _finish()
	if _lost and _t > 10.4:
		return _finish()   # 다 보고 나서 방장이 먼저 나갔다
	var g := current_scene as Game
	if g == null:
		return false
	if _mode == "team" and not Net.online:
		_lobby(now)
		return false
	var link: Object = g.team_match if _mode == "team" else g.net_match
	if link == null or not link.started or not g.player.controls_enabled:
		return false
	g.arena.director.running = false
	# 모두 같은 시계로 움직인다: 방장이 시작 시각을 파일에 적는다 (컴퓨터가 바쁘면 저마다 다르게 늦어지므로)
	if _zero == 0.0:
		if _n == 0:
			_zero = Time.get_unix_time_from_system() + 2.0
			FileAccess.open(_clock, FileAccess.WRITE).store_string(str(_zero))
		elif FileAccess.file_exists(_clock):
			_zero = float(FileAccess.get_file_as_string(_clock))
		return false
	_t = Time.get_unix_time_from_system() - _zero
	return _play(g)


## 방장과 손님이 다른 편이 되게 하고 방장이 시작한다
func _lobby(now: int) -> void:
	var t := Net.link().team
	if t == null or t.humans() < 3:
		return
	if _ready_ms == 0:
		_ready_ms = now
	# 손님과 구경은 같은 편으로 (그래야 방장 편에 AI 가 온다)
	if _n > 0 and not _sent and now - _ready_ms > 300 + 700 * (_n - 1):
		_sent = true
		if TeamNet.team_of(t.my_seat) == TeamNet.team_of(0):
			t.change_team(t.my_seat)
	if _n == 0 and not _sent and now - _ready_ms > 2500:
		_sent = true
		t.start_match({"map": "a", "wins": 2, "mix": 0, "diff": "easy"})


func _foe(g: Game) -> NetDuelist:
	if _mode != "team":
		return g.duelist as NetDuelist
	for b in g.team_match.bodies:
		if b is NetDuelist and b.build.name == ("손님" if _n == 0 else "방장"):
			return b
	return null


func _once(k: String, at: float) -> bool:
	if _t < at or _did.has(k):
		return false
	_did[k] = true
	return true


func _expect(name: String, ok: bool, detail := "") -> void:
	print("NETSKILL %s n=%d %s %s => %s" % [_mode, _n, name, detail, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


## z 쪽 자리에 서서 가운데를 본다
func _stand(p: Player, z: float) -> void:
	p.global_position = Vector3(0, 0.1, z)
	p.rotation.y = 0.0 if z > 0.0 else PI
	p.head.rotation.x = 0.0
	p.velocity = Vector3.ZERO


func _side(b: Node3D, z: float) -> bool:
	return absf(b.global_position.z - z) < 0.8 and absf(b.global_position.x) < 0.8


func _play(g: Game) -> bool:
	var p := g.player
	if _mode == "team":
		for b in g.team_match.bodies:
			if b is Duelist and not b is NetDuelist and not (b.build.skills == ["swap"]):
				b.active = false
				b.global_position = Vector3(9.0 + b.seat, 0.1, 12)
	if _n == 2:
		if _once("away", 0.1):
			p.global_position = Vector3(9, 0.1, 9)
		return _finish() if _t > (10.6 if _n == 0 else 11.5) else false
	var foe := _foe(g)
	var host := _n == 0
	if foe == null:
		_fail.append("no foe")
		return _finish()
	if _once("place", 0.1):
		_stand(p, 3.0 if host else -3.0)
	if host and _once("swap", 1.5):
		_v.used = p.use_skill("swap")
	if _once("swap_check", 2.6):
		_expect("swap", _side(p, -3.0 if host else 3.0) and _side(foe, 3.0 if host else -3.0), "me=%.1f foe=%.1f" % [p.global_position.z, foe.global_position.z])
	# 벽: 손님(z=3)이 방장 쪽으로 세운다
	if not host and _once("wall", 3.0):
		_v.used = p.use_skill("barricade")
	if _once("wall_check", 3.8):
		var w: SkillWall = foe.skill_wall if host else p.skill_wall
		_expect("wall", is_instance_valid(w) and w.live != host and absf(w.global_position.z - 0.7) < 0.4, "at %s" % (w.global_position if is_instance_valid(w) else "-"))
		if host and is_instance_valid(w):
			w.take_hit({"move": "slash1", "damage": 10}, Vector3.BACK, p)
	if not host and _once("wall_hurt", 4.5):
		_expect("wall_hurt", is_instance_valid(p.skill_wall) and p.skill_wall.hp == 40, "hp=%d" % (p.skill_wall.hp if is_instance_valid(p.skill_wall) else -1))
	if host and _once("wall_break", 4.9) and is_instance_valid(foe.skill_wall):
		foe.skill_wall.take_hit({"move": "special", "damage": 10}, Vector3.BACK, p)
	if _once("wall_gone", 6.0):
		var w = foe.skill_wall if host else p.skill_wall
		_expect("wall_gone", not is_instance_valid(w) or w.broken)
	# 훔치기: 방장이 쓴 자리 바꾸기를 손님이 쓴다
	if not host and _once("steal", 6.3):
		p.stamina = p.max_stamina
		_v.preview = p.steal_preview()
		_v.used = p.use_skill("steal")
	if _once("steal_check", 7.3):
		_expect("steal", _side(p, 3.0 if host else -3.0) and _side(foe, -3.0 if host else 3.0), "me=%.1f foe=%.1f %s" % [p.global_position.z, foe.global_position.z, _v.get("preview", "")])
	# 피하는 중이면 안 바뀐다
	if host and _t > 7.4 and _t < 8.8:
		p._iframes = 0.2
	if not host and _once("steal2", 7.9):
		p.skills._cd["steal"] = 0.0
		p.stamina = p.max_stamina
		p.use_skill("steal")
	if _once("dodge_check", 8.7):
		_expect("dodge", _side(p, 3.0 if host else -3.0), "me=%.1f" % p.global_position.z)
	if _mode != "team":
		return _finish() if _t > 9.5 else false
	# 방장 컴퓨터의 AI 가 손님과 바꾼다
	if host and _once("ai_swap", 9.0):
		for b in g.team_match.bodies:
			if b is Duelist and not b is NetDuelist and not b.is_ally(foe):
				p.global_position = Vector3(6, 0.1, 6)
				b.build.skills = ["swap"]
				b.active = false
				b.sm.go("idle")
				b.skills._cd["swap"] = 0.0
				b.stamina = b.max_stamina
				b.global_position = Vector3(0, 0.1, 3)
				_v.ai = b
				break
	if host and _v.has("ai") and _once("ai_swap2", 9.5):
		var a: Duelist = _v.ai
		a.global_position = Vector3(0, 0.1, 3)
		a.target = foe
		_v.used = a._use_swap()
	if _once("ai_check", 10.4):
		if host:
			_expect("ai_swap", _v.has("ai") and _v.used and _side(_v.ai, -3.0) and _side(foe, 3.0), "used=%s ai=%.1f foe=%.1f" % [_v.used, _v.ai.global_position.z, foe.global_position.z] if _v.has("ai") else "no ai")
		else:
			_expect("ai_swap", _side(p, 3.0), "me=%.1f" % p.global_position.z)
	return _finish() if _t > (10.6 if _n == 0 else 11.5) else false


func _finish() -> bool:
	print("NETSKILL %s n=%d => %s %s" % [_mode, _n, "OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)
	return true
