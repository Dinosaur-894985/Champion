extends SceneTree
## 변칙 규칙 점검 (scripts/net/party_rules.gd): 고르기·뽑기 규칙과, 혼자 방장 + AI 셋의 방에서 규칙마다 실제로 바뀌는 것.
## 실행: godot --headless --fixed-fps 60 -s res://tests/party_test.gd [-- port=N]. 끝에 "PARTY => OK"

var _fail := []
var _port := 24870


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("port="):
			_port = int(a.substr(5))
	Game.record_results = false
	_run.call_deferred()


func _check(what: String, ok: bool, info = "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, info])
	if not ok:
		_fail.append(what)


func _picking() -> void:
	var kept := PartyRules.chosen()
	PartyRules.clear()
	_check("처음엔 없음", PartyRules.chosen().is_empty() and PartyRules.names([]) == "")
	PartyRules.toggle("moon")
	PartyRules.toggle("vampire")
	_check("여러 개 켜기", PartyRules.chosen() == ["moon", "vampire"])
	PartyRules.toggle("onehit")
	_check("부딪히는 것은 꺼진다", PartyRules.chosen() == ["moon", "onehit"], PartyRules.chosen())
	PartyRules.toggle("surprise")
	_check("깜짝 규칙은 혼자", PartyRules.chosen() == ["surprise"])
	PartyRules.toggle("ult")
	_check("다른 것을 켜면 깜짝 규칙은 꺼진다", PartyRules.chosen() == ["ult"])
	PartyRules.clear()
	for r in kept:
		PartyRules.toggle(r)
	_check("이상한 값은 버린다", PartyRules.clean(["moon", "moon", 3, "hack", null]) == ["moon"] and PartyRules.clean("moon").is_empty())
	var bad := 0
	for s in 300:
		var before := []
		for n in range(1, 6):
			var got := PartyRules.surprise(s, n)
			if got.size() != 2 or got[0] == got[1] or PartyRules.clean(got) != got or got != PartyRules.surprise(s, n):
				bad += 1
			if n <= 3:
				for r in got:
					if r in before:
						bad += 1
				before += got
	_check("깜짝 규칙: 늘 두 개, 세 라운드 안에 되풀이 없음", bad == 0, bad)
	bad = 0
	for s in 300:
		for n in range(1, 6):
			var arms := {}
			for seat in 4:
				arms[PartyRules.weapon_for(seat, s, n)] = true
			if arms.size() != 4 or PartyRules.weapon_for(0, s, n) == PartyRules.weapon_for(0, s, n + 1):
				bad += 1
	_check("무기 뽑기: 넷이 서로 다르고 다음 라운드엔 바뀐다", bad == 0, bad)


func _scene(old = null) -> Game:
	while current_scene == old or not current_scene is Game or not (current_scene as Game).is_node_ready():
		await process_frame
	return current_scene


## 이 규칙들로 방을 열어 경기를 시작한 장면
func _start(rules: Array) -> Game:
	var g: Game = current_scene
	var net := Net.link()
	if net.team and net.team.in_match:
		while not g.fighting:
			await process_frame   # 숫자 세는 도중에 장면을 치우지 않는다
		net.team.to_lobby()
		g = await _scene(g)
	# AI 캐릭터를 정해 둔다: 무작위로 뽑으면 시작하자마자 표식 같은 스킬을 써서 피해 숫자가 달라질 때가 있다
	for seat in 4:
		if net.team.seats[seat].is_empty():
			var b := CharacterBuild.preset("검객")
			b.skills = []
			net.team.seats[seat] = TeamNet._entry(TeamNet.HOST, "", Net.build_to_dict(b), true)
	net.team.start_match({"map": "b", "wins": 2, "mix": 0, "diff": "easy", "mode": "duel", "rules": rules, "rseed": 5})
	g = await _scene(g)
	while not g.fighting:
		await process_frame
	for b in g.team_match.bodies:
		if b is Duelist:
			b.active = false
			b._back_to_neutral()
			b._iframes = 0.0
	for i in 40:
		await physics_frame
	return g


func _jump(p: Player) -> float:
	var y0 := p.global_position.y
	var top := y0
	p.velocity.y = Player.JUMP_VELOCITY
	for i in 200:
		await physics_frame
		top = maxf(top, p.global_position.y)
	return top - y0


const HIT := {"move": "slash1", "damage": 30, "react": "flinch", "guard": "unblockable", "dir": "side"}


func _run() -> void:
	print("고르기와 뽑기")
	_picking()
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.test_player_build.skills = ["blink"]
	change_scene_to_file("res://scenes/main.tscn")
	var g := await _scene()
	_check("방 열기", Net.link().host_team_enet(g.player.build, {}, _port) == OK)

	print("규칙 없음")
	g = await _start([])
	var p := g.player
	var base := {"hp": p.max_hp, "jump": await _jump(p), "speed": p.skills.speed_mult()}
	p.gauge = 0.0
	p.add_gauge(10.0)
	p.hp = 50
	var foe: Duelist = g.duelists[0]
	foe.take_hit(HIT, Vector3.FORWARD, p)
	_check("보통 규칙 그대로", PartyRules.active.is_empty() and p.gauge >= 10.0 and p.gauge < 11.0 and p.hp == 50 and p.weapon == "sword", [p.gauge, p.hp])

	print("달나라 + 필살기 두 배 + 스킬 난사 + 지치지 않기 + 빨리 감기")
	g = await _start(["moon", "ult", "skills", "tireless", "speed"])
	p = g.player
	var high := await _jump(p)
	_check("점프가 두 배쯤 높다", high > base.jump * 1.8, "%.2f → %.2f" % [base.jump, high])
	p.gauge = 0.0
	p.add_gauge(10.0)
	_check("게이지 두 배", p.gauge >= 20.0 and p.gauge < 22.0, p.gauge)
	var st := p.stamina
	p.spend_stamina(30.0)
	_check("기력 그대로", p.stamina == st)
	_check("쿨타임 3분의 1", p.skills.use("blink") and p.skills.cooldown_left("blink") < 2.2 and p.skills.cooldown_ratio("blink") <= 1.0, p.skills.cooldown_left("blink"))
	_check("빠르다", p.skills.speed_mult() > base.speed * 1.25 and p.skills.attack_mult() < 0.8)
	_check("AI 도 같은 규칙", (g.duelists[0] as Duelist)._gravity < 5.0 and g.duelists[0].skills.speed_mult() > 1.25)

	print("흡혈 + 날려 버리기")
	g = await _start(["vampire", "fling"])
	p = g.player
	foe = g.duelists[0]
	p.hp = 50
	foe.take_hit(HIT, Vector3.FORWARD, p)
	_check("때린 만큼 되찾는다", p.hp == 62, p.hp)
	foe.hp = 40
	var from := p.global_position
	p.receive_attack(HIT, foe)
	_check("AI 도 되찾는다", p.hp == 32 and foe.hp == 52, [p.hp, foe.hp])
	var far := 0.0
	for i in 90:
		await physics_frame
		far = maxf(far, p.global_position.distance_to(from))
	_check("멀리 날아간다", far > 2.5, "%.1fm" % far)
	g.mate.hp = 50
	g.mate.take_hit(HIT, Vector3.FORWARD, p)
	_check("우리 편은 그대로", g.mate.hp == 50)

	print("한 방 승부 + 무기 뽑기")
	g = await _start(["onehit", "roulette"])
	p = g.player
	var arms := g.team_match.bodies.map(func(b): return b.weapon)
	_check("무기 넷이 다르다", arms.all(func(w): return arms.count(w) == 1), arms)
	_check("모두 체력 1", g.team_match.bodies.all(func(b): return b.max_hp == 1 and b.hp == 1))
	_check("저장된 캐릭터 무기는 그대로", Game.test_player_build.weapon == "sword")
	for d in g.duelists:
		d.take_hit(HIT, Vector3.FORWARD, p)
	_check("한 대에 쓰러지고 라운드가 끝난다", g.round_over and Game.match_wins == [1, 0], Game.match_wins)
	g = await _scene(g)
	var next := (g.team_match.bodies as Array).map(func(b): return b.weapon)
	_check("다음 라운드엔 다른 무기", Game.match_round == 2 and next.all(func(w): return not (w in arms)), next)

	print("깜짝 규칙, 방 밖")
	g = await _start(["surprise"])
	_check("두 개가 켜졌다", PartyRules.active.size() == 2 and not PartyRules.on("surprise"), PartyRules.active)
	Net.link().close()
	g.restart("")
	g = await _scene(g)
	_check("방을 나가면 꺼진다", PartyRules.active.is_empty() and g.player.max_hp == base.hp)
	print("PARTY => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail if not _fail.is_empty() else ""])
	quit(0 if _fail.is_empty() else 1)
