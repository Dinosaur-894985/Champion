extends SceneTree
## 점령전 점검 (scripts/net/conquest.gd): 규칙 계산, 맵마다 자리와 진영, 혼자 방장 + AI 셋의 진짜 경기.
## 실행: godot --headless --fixed-fps 60 -s res://tests/conquest_test.gd [-- map=a..f secs=60 seed=N diff=... port=N]
## 내 캐릭터는 제자리에 두고 AI 셋이 자리를 다투는 것을 맵마다 한 줄(RESULT)로 찍는다. 끝에 "CONQUEST => OK"

var _fail := []
var _map := ""
var _secs := 60.0
var _diff := "normal"
var _seed := 3
var _port := 24850


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		match kv[0]:
			"map": _map = kv[1]
			"secs": _secs = float(kv[1])
			"seed": _seed = int(kv[1])
			"diff": _diff = kv[1]
			"port": _port = int(kv[1])
	Game.record_results = false
	_run.call_deferred()


func _check(what: String, ok: bool, info := "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, info])
	if not ok:
		_fail.append(what)


## 규칙만: 몸 없이 자리에 선 사람 수를 정해 주고 센다
func _rules() -> void:
	var c := Conquest.new()
	var go := func(a: int, b: int, secs: float):
		c.inside = [a, b]
		for i in int(secs * 20.0):
			c.time += 0.05
			c.step(0.05)
	go.call(1, 0, 2.0)
	_check("아직 차지 전", c.holder == -1 and c.cap > 0.7)
	go.call(1, 0, 0.7)
	_check("혼자 2.5초에 차지", c.holder == 0)
	go.call(0, 0, 5.0)
	_check("비워도 쌓인다", absf(c.score[0] - 5.0) < 0.4, str(c.score))
	var held: float = c.score[0]
	go.call(1, 1, 3.0)
	_check("다투면 멈춘다", c.holder == 0 and is_equal_approx(c.score[0], held))
	go.call(0, 1, 1.0)
	_check("상대가 들어오면 멈춘다", is_equal_approx(c.score[0], held) and c.cap_team == 1)
	go.call(0, 0, 4.0)
	_check("나가면 풀린다", c.cap == 0.0 and c.holder == 0)
	go.call(0, 2, 1.8)
	_check("둘이면 더 빨리 빼앗는다", c.holder == 1)
	go.call(0, 0, Conquest.need + 0.2)
	_check("먼저 다 지키면 승리", c.winner() == 1)
	c.score = [12.0, 9.0]
	c.time = Conquest.LIMIT - 1.0
	_check("시간 안에는 계속", c.winner() == -1)
	c.time = Conquest.LIMIT
	_check("시간이 다 되면 더 오래 지킨 팀", c.winner() == 0)
	c.free()


func _scene() -> Game:
	while not current_scene is Game or not (current_scene as Game).is_node_ready():
		await process_frame
	return current_scene


func _run() -> void:
	print("규칙")
	_rules()
	seed(_seed)
	Game.test_player_build = CharacterBuild.preset("검객")
	change_scene_to_file("res://scenes/main.tscn")
	var g: Game = await _scene()
	var net := Net.link()
	_check("방 열기", net.host_team_enet(g.player.build, {}, _port) == OK)
	var maps: Array = Arena.MAP_ORDER if _map == "" else [_map]
	for m in maps if net.team else []:
		await _play(m)
	print("CONQUEST => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	net.close()
	quit(0 if _fail.is_empty() else 1)


func _play(m: String) -> void:
	var t := Net.link().team
	var old := current_scene
	t.start_match({"map": m, "wins": 1, "mix": 7, "diff": _diff, "mode": "zone"})
	while current_scene == old or current_scene == null:
		await process_frame
	var g: Game = await _scene()
	print("맵 ", m)
	var c := g.team_match.conquest
	_check("규칙이 켜졌다", c != null)
	var camps := [Conquest.camp(g.arena, 0), Conquest.camp(g.arena, 1)]
	var ok := true
	var space := g.get_world_3d().direct_space_state
	await physics_frame
	for t_i in 2:
		ok = ok and camps[t_i].size() >= 3
		for p in camps[t_i]:
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p - Vector3.UP * 1.0, 1)
			var up := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.UP * 2.2, 1)
			ok = ok and not space.intersect_ray(q).is_empty() and space.intersect_ray(up).is_empty()
	var d0: float = camps[0][0].length()
	var d1: float = camps[1][0].length()
	_check("두 진영", ok and absf(d0 - d1) < 2.6, "%d·%d곳, 가운데에서 %.1f / %.1fm" % [camps[0].size(), camps[1].size(), d0, d1])
	while not g.fighting:
		await process_frame
	# AI 셋이 자리를 두고 싸운다. 나는 가만히 서 있는다
	var got := {"up": 0, "changes": 0, "in": 0.0, "contest": 0.0, "stuck": 0}
	c.owner_changed.connect(func(_h): got.changes += 1)
	for b in g.team_match.bodies:
		var was := [false]
		b.died.connect(func(): was[0] = true)
		b.hp_changed.connect(func(v: int, mx: int):
			if was[0] and v == mx:
				was[0] = false
				got.up += 1)
	var first := -1.0
	var reach := [-1.0, -1.0, -1.0, -1.0]
	while c.time < _secs and not g.round_over:
		await physics_frame
		for b in g.team_match.bodies:
			if reach[b.seat] < 0.0 and c.contains(b.global_position):
				reach[b.seat] = c.time
		if first < 0.0 and c.holder >= 0:
			first = c.time
		if c.contested():
			got.contest += 1.0 / Engine.physics_ticks_per_second
		if c.time > 12.0 and not got.has("killed"):
			# 다시 나오기: 나와 상대 하나를 쓰러뜨린다
			got.killed = c.time
			var blow := {"move": "charge", "damage": 999, "react": "stagger", "guard": "unblockable", "dir": "side"}
			g.player.receive_attack(blow, g.duelists[0])
			g.duelists[0].skills.reset_toggles()
			g.duelists[0]._iframes = 0.0
			g.duelists[0].take_hit(blow, Vector3.FORWARD, g.player)
			_check("쓰러졌다", g.player.dead)
	_check("AI 가 자리에 들어간다", reach.filter(func(v): return v >= 0.0).size() >= 3, "닿은 때 %s" % [reach.map(func(v): return snappedf(v, 0.1))])
	_check("자리 주인이 생긴다", first > 0.0, "%.1f초" % first)
	_check("다시 나온다", got.up >= 1 and not (g.player.dead and c.down_left(g.player.seat) < 0.0), str(got.up))
	if not g.player.dead:
		g.player.safe_t = 1.0
		_check("갓 나온 몸은 때릴 수도, 자리를 바꿀 수도 없다", not g.player.can_be_swapped()
				and g.player.receive_attack({"move": "slash1", "damage": 10, "react": "flinch", "guard": "normal", "dir": "side"}, g.duelists[0]) == "none")
	print("  RESULT map=%s time=%.0f score=%s owner_changes=%d ups=%d contest=%.0fs over=%s" % [m, c.time, c.score.map(func(v): return roundi(v)), got.changes, got.up, got.contest, g.round_over])
	Engine.time_scale = 1.0
	t.in_match = false
