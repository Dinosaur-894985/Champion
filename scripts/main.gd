class_name Game
extends Node3D
## 게임 전체: 하늘과 빛, 경기장(scripts/arena.gd)을 만들고, 모드에 따라
## 연습(허수아비) 또는 대결(AI 결투사)을 시작한다.

const HUD_SCRIPT := preload("res://scripts/hud.gd")

## 다시 불러올 때 시작할 모드. "" 이면 처음 켠 것이라 시작 화면을 보여준다.
static var next_mode := ""
## AI 상대 고르는 방식: "random" 랜덤, "preset" 지정(미리 만든 캐릭터), "mirror" 거울(내 캐릭터와 같음)
static var opponent_mode := "random"
static var opponent_preset := "검객"
## 지금 대결 중인 상대. '다시 대결' 하면 같은 상대가 나온다.
static var current_opponent: CharacterBuild = null
## AI 몇 명과 싸우나: 1 (1대1), 2 (1대2), 3 (1대3). 0 이면 기록 파일에서 읽는다 (처음엔 1대1)
static var squad_size := 0
## 1대2·1대3 에서 더 나오는 상대들 (첫 상대는 current_opponent). '다시 대결'·다음 라운드도 같은 얼굴
static var current_squad: Array = []
const SQUAD_NAMES := {1: "1대1", 2: "1대2", 3: "1대3"}
## AI 난이도 "easy" / "normal" / "hard". 비어 있으면 기록 파일에서 읽는다 (처음엔 보통)
static var difficulty := ""
## 맵: "a" / "b" / "c" / "d" / "random" (Arena.MAPS: 지형+테마 한 벌). 비어 있으면 기록 파일에서 읽는다 (처음엔 A)
static var map_choice := ""
## 판 바꾸기: "on" 라운드마다 기둥·담·바위를 새로 세우고 좌우도 가끔 뒤집는다, "off" 늘 같은 모양.
## 비어 있으면 기록 파일에서 읽는다 (처음엔 켬)
static var mix_choice := ""
## 점검용: 0 이상이면 이 번호로 판을 바꾼다 (0 = 바꾸지 않음). 점검에서 띄운 게임은 정하지 않으면 바꾸지 않는다
static var mix_override := -1
## 이번 경기의 판 바꾸기 씨앗 (새 경기마다 새로, 라운드 번호를 더해 라운드마다 다른 모양)
static var _mix_base := 0
## 에임 연습(mode "aim")을 할 맵. 연습장 앞 버튼으로 고른다
static var aim_map := "a"
## 대결 결과를 전적에 남기나 (점검에서 끌 수 있다)
static var record_results := true
## 다시 불러온 뒤 처음 화면 대신 열 메뉴 (내 캐릭터를 바꿨을 때 보던 화면으로 돌아가려고)
static var reopen_menu := ""
## 점검용: 정해 두면 저장된 캐릭터 대신 이 캐릭터로 시작한다
static var test_player_build: CharacterBuild = null

## 몇 판으로 하나: 이겨야 하는 라운드 수 → 이름
const ROUND_NAMES := {1: "단판", 2: "3판 2선승", 3: "5판 3선승"}
## 점검용: 0 이 아니면 기록 파일 대신 이 수만큼 이기면 끝
static var rounds_override := 0
## 지금 경기: 이긴 라운드 [나, 상대], 몇 번째 라운드, 라운드마다 모은 숫자와 시간
static var match_wins := [0, 0]
static var match_round := 1
static var match_stats := {}
static var match_time := 0.0
## 다음 라운드로 넘어가며 다시 불러오는 중 (경기 점수를 지우지 않는다)
static var _continue_match := false

var mode := "practice"
var arena: Arena
var player: Player
var duelist: Duelist
## 대결 상대 모두 (1대1 이면 duelist 하나). 1대2·1대3 이면 squad 가 협공을 맞춘다
var duelists: Array = []
var squad: SquadDirector
var tutorial: Tutorial
## 연습장 전용 맵에 놓인 허수아비·표적·대련 상대 (mode "practice")
var practice_ground: PracticeGround
## 에임 연습 (mode "aim")
var aim: AimChallenge
## 보스전 (mode "boss")
var boss_fight: BossFight
var hud: CanvasLayer
var hits := 0
var knockdowns := 0
var round_over := false
var fighting := false           # "싸워라!"가 나왔다 (온라인: 숫자 세는 동안엔 못 움직이게)
## 이번 판 기록 (결과 화면에 보여 준다)
var stats := {"dealt": 0, "taken": 0, "hits": 0, "perfect": 0, "dodged": 0, "combo": 0, "specials": 0}
var round_time := 0.0
var _enemy_hp_seen := 0
## 끝내기 연출: 실제 흐른 시간(초)으로 진행한다 (게임 시간은 느려지니까)
var _cine_t := -1.0
var _cine_step := 0
var _cine_won := false
var _cine_cam: Camera3D
var _cine_from := Vector3.ZERO
var _cine_to := Vector3.ZERO


## 빠른 대전 경기인가 (실력 점수가 걸렸다), 상대 점수. 연결이 끊겨도 기억하도록 장면에 따로 둔다
var _trying_paint := false   # 연습장에서 안 열린 칼빛·이펙트 색을 써 보는 중
var _ranked := false
var _their_rating := 0
static var _pending_checked := false


func _ready() -> void:
	PartyRules.begin_round()   # 몸과 경기장을 만들기 전에 (중력, 체력이 여기서 정해진다)
	Net.link().disconnected.connect(_on_net_failed)
	Net.link().team_changed.connect(_on_team_changed)
	Net.link().match_found.connect(_on_match_found)
	Engine.time_scale = 1.0
	_setup_inputs()
	var theme := arena_theme()
	_build_environment(theme)
	arena = Arena.new()
	arena.theme = theme
	arena.layout = arena_layout()
	arena.mix_seed = arena_mix_seed(next_mode, get_tree().current_scene == self)
	add_child(arena)

	var first_launch := next_mode == ""
	mode = "practice" if first_launch else next_mode

	player = Player.new()
	player.build = test_player_build.duplicate_build() if test_player_build else CharacterBuild.load_saved()
	_trying_paint = WeaponMastery.apply_trial(player.build, next_mode)   # 연습장에서 안 열린 색 써 보기
	if mode == "duel" and Net.online:
		var nt := Net.link()
		player.build = PartyRules.arm(player.build, nt.team.my_seat if nt.team else (0 if nt.role == "host" else 1))
	player.arena = arena
	add_child(player)

	hud = HUD_SCRIPT.new()
	add_child(hud)
	hud.menu_choice.connect(_on_menu_choice)
	player.stamina_changed.connect(hud.set_stamina)
	player.hp_changed.connect(hud.set_player_hp)
	player.took_damage.connect(hud.on_player_damaged)
	player.combat_event.connect(hud.show_event)
	player.counter_window.connect(hud.set_counter_window)
	hud.set_player(player)
	hud.set_stamina(player.stamina, player.max_stamina)
	hud.set_player_hp(player.hp, player.max_hp)
	# 앞 장면에서 불러오는 화면을 켜고 왔으면 그대로 켠 채 시작한다 (준비가 끝나면 _reveal 이 걷는다)
	if HUD_SCRIPT.loading_carry:
		var m: Dictionary = Arena.MAPS.get(arena_map(), {}) if mode in ["duel", "aim"] else {}
		hud.show_loading(str(BossBook.of(BossBook.current()).place) if mode == "boss" else str(m.get("name", "")))
	elif first_launch and OS.has_feature("web"):
		# 웹은 처음 켤 때도 그림 재료를 준비하느라 몇 초 멈춘다 → 페이지 쪽 움직이는 줄이 이어지게 불러오는 화면으로 시작
		hud.show_loading("")

	hud.set_party(PartyRules.active)
	if mode == "duel":
		_setup_duel()
	elif mode == "tutorial":
		_setup_tutorial()
	elif mode == "aim":
		_setup_aim()
	elif mode == "boss":
		_setup_boss()
	else:
		_setup_practice()
	_setup_arena_events()

	_warmup()

	# 배경음악: 처음 화면과 연습장은 차분한 곡, 대결은 숫자 세기와 함께 긴박한 곡
	if first_launch or mode in ["practice", "tutorial", "aim"]:
		Audio.music("menu")
	# 경기장 배경 소리 (바람·새·물결). 처음 화면에선 끈다. 협곡 훈련장은 하늘 경기장의 바람 소리
	Audio.ambience("" if first_launch else ("sky" if theme in ["train", "altar", "spire"] else theme))
	if first_launch:
		hud.show_menu("start")
		_settle_rank_pending()
		if Net.link().team and not Net.online:
			# 2대2 대기방에 있는 채로 다시 불러왔다 (캐릭터를 바꿨거나 경기가 끝났다)
			Net.link().team.change_build(player.build)
			reopen_menu = "team_lobby"
		if reopen_menu != "":
			hud.show_menu(reopen_menu)
			reopen_menu = ""
	else:
		hud.hide_menu()
		if mode == "duel" and not Net.online:
			_countdown()   # 온라인은 둘 다 준비되면 NetMatch 가 시작한다
		elif mode == "aim":
			_aim_countdown()
		elif mode == "boss" and not Net.online:
			_boss_intro()


func _setup_practice() -> void:
	player.position = arena.place(Vector3(0, 0.1, 7.5))
	player.rotation.y = arena.yaw(0.0)
	hud.set_mode("practice")
	if _trying_paint:
		player.add_gauge(Weapons.GAUGE_MAX)   # 필살기 색을 바로 볼 수 있게
		hud.show_event("색 써 보기: 필살기 게이지를 채워 뒀어요", Color(1.0, 0.85, 0.5))
	if arena.layout != "p":
		# 처음 켠 화면 뒤에 보이는 경기장 (연습장 전용 맵은 '연습장'을 고르면 불러온다)
		_spawn_dummies()
		hud.set_stats(hits, knockdowns)
		return
	practice_ground = PracticeGround.new()
	practice_ground.name = "PracticeGround"
	practice_ground.setup(self, player, arena)
	add_child(practice_ground)
	practice_ground.hit.connect(func(_d: int):
		hud.set_stats_text(practice_ground.stats_text())
		hud.pulse_crosshair())
	practice_ground.knocked_down.connect(func(): hud.set_stats_text(practice_ground.stats_text()))
	practice_ground.map_chosen.connect(func(m: String):
		aim_map = m
		hud.show_big("에임 연습 · " + Arena.map_name(m), Color(1.0, 0.85, 0.4), 0.8)
		get_tree().create_timer(0.9, false).timeout.connect(func(): restart("aim")))
	hud.set_stats_text(practice_ground.stats_text())


## 연습장 알림 (대련 상대 반격 켜고 끄기 등)
func practice_note(text: String) -> void:
	hud.show_event(text, Color(0.85, 0.95, 1.0))


## 에임 연습: 고른 맵 한가운데서 45초 동안 표적 맞히기
func _setup_aim() -> void:
	player.position = arena.place(Vector3(0, 0.1, 6.0))
	player.rotation.y = arena.yaw(0.0)
	hud.set_mode("aim")
	aim = AimChallenge.new()
	aim.name = "Aim"
	aim.setup(arena, player, arena_map())
	add_child(aim)
	aim.changed.connect(hud.set_stats_text)
	hud.set_stats_text(aim.status_text())
	aim.finished.connect(func(score: int, best: int, new_best: bool):
		hud.show_big("표적 %d개!" % score, Color(1.0, 0.85, 0.35))
		hud.show_big_sub("새 최고 기록!" if new_best else "최고 기록 %d개" % best, Color(1, 1, 1, 0.9), 1.4)
		Audio.stinger("victory", "menu")
		hud.aim_result = [score, best, new_best]
		get_tree().create_timer(1.8, false).timeout.connect(func(): hud.show_menu("aim_done")))


## 보스전: 전용 맵에서 보스 하나와 싸운다 (scripts/boss, 보스 목록은 BossBook)
func _setup_boss() -> void:
	player.position = arena.place(BossBook.of(BossBook.current()).start)
	player.rotation.y = arena.yaw(0.0)
	hud.set_mode("boss")
	boss_fight = BossFight.new()
	boss_fight.name = "BossFight"
	add_child(boss_fight)
	if Net.online and Net.link().team:
		_setup_boss_friends()
	else:
		boss_fight.setup(self, ai_difficulty())
	boss_fight.finished.connect(_on_boss_end)
	_count_stats()


## 친구와 함께 하는 보스전: 모두 한편이고, 친구 몸은 받은 대로 움직인다 (scripts/net/boss_match.gd)
func _setup_boss_friends() -> void:
	var team := Net.link().team
	var bodies: Array = [null, null, null, null]
	var used_colors := [player.build.color]
	var n := team.humans()
	var k := 0
	for seat in TeamNet.SEATS:
		if not team.human(seat):
			continue
		var spot := arena.place(BossBook.of(BossBook.current()).start + Vector3((k - (n - 1) * 0.5) * 2.6, 0, 0))
		k += 1
		if seat == team.my_seat:
			player.seat = seat
			player.team = 1
			player.position = spot
			bodies[seat] = player
			continue
		var d := NetDuelist.new()
		d.build = Net.build_from_dict(team.seats[seat].build)
		_other_color(d.build, used_colors)
		d.seat = seat
		d.team = 1
		d.set_meta("title", team.title(seat))
		d.position = spot
		d.rotation.y = arena.yaw(0.0)
		d.arena = arena
		add_child(d)
		bodies[seat] = d
		friends.append(d)
	mate = friends[0] if not friends.is_empty() else null
	boss_fight.setup(self, boss_level(), n, true)
	var bm := BossMatch.new()
	team_match = bm
	bm.name = "TeamMatch"
	bm.setup(self, player, bodies)
	bm.setup_fight(boss_fight)
	add_child(bm)
	hud.set_boss_party(friends, bm)


## 보스전 난이도 (함께면 방장이 고른 것)
static func boss_level() -> String:
	return str(Net.link().settings.get("diff", "normal")) if Net.online else ai_difficulty()


## 옷 색이 서로 다르게
func _other_color(b: CharacterBuild, used: Array) -> void:
	var guard := 0
	while used.has(b.color) and guard < CharacterBuild.COLORS.size():
		b.color = (b.color + 3) % CharacterBuild.COLORS.size()
		guard += 1
	used.append(b.color)


func _boss_intro() -> void:
	player.controls_enabled = false
	if _revealing:
		await revealed
	while hud.is_loading() or hud.is_covered():
		await get_tree().process_frame
	boss_fight.begin()


## 보스전이 끝났다: 가장 빠른 기록과 무기 숙련도를 남기고 결과 화면으로
func _on_boss_end(won: bool) -> void:
	hud.result = {"stats": stats.duplicate(), "time": boss_fight.time, "record": {}}
	hud.boss_result = {"kind": boss_fight.kind, "best": BossFight.best_time(ai_difficulty(), boss_fight.kind), "level": boss_level(), "new": false, "phase": boss_fight.boss.phase}
	if record_results:
		var had := WeaponMastery.xp(player.weapon)
		hud.result.mastery = WeaponMastery.add_match(player.weapon, boss_fight.boss.phase, won, had)
		if won and not Net.online:   # 혼자 이긴 시간만 남긴다
			hud.boss_result.new = BossFight.save_time(ai_difficulty(), boss_fight.time, boss_fight.kind)
			hud.boss_result.best = BossFight.best_time(ai_difficulty(), boss_fight.kind)
	hud.show_menu("boss_win" if won else "boss_lose")


func _aim_countdown() -> void:
	if _revealing:
		await revealed
	player.controls_enabled = false
	for t in ["3", "2", "1"]:
		hud.show_big(t, Color(1, 1, 1))
		Audio.ui("countdown")
		await get_tree().create_timer(0.7, false).timeout
	hud.show_big("맞혀라!", Color(1.0, 0.8, 0.35))
	Audio.ui("fight")
	player.controls_enabled = true
	aim.start()


func _spawn_dummies() -> void:
	for i in 3:
		var d := TrainingDummy.new()
		var x := (i - 1) * 3.2
		d.position = arena.place(Vector3(x, 0.1, -1.0 - absf(i - 1) * 1.2))
		d.rotation.y = arena.yaw(-x * 0.12)
		add_child(d)
		d.hit_taken.connect(_on_hit)
		d.knocked_down.connect(_on_knockdown)


## 튜토리얼: 허수아비로 이동·공격을 배우고, 연습 상대(천천히 공격함)로 막기·피하기·필살기를 배운다
func _setup_tutorial() -> void:
	player.position = arena.place(Vector3(0, 0.1, 7.5))
	player.rotation.y = arena.yaw(0.0)
	hud.set_mode("tutorial")
	_spawn_dummies()
	# 연습 상대는 처음엔 옆에서 기다리다가 막기 단계에서 다가온다
	duelist = Duelist.new()
	var b := CharacterBuild.preset("검객")
	b.contrast_with(player.build)
	duelist.build = b
	duelist.tutor = true
	duelist.position = arena.place(Vector3(5.5, 0.1, 2.5))
	var look := player.position - duelist.position
	duelist.rotation.y = atan2(-look.x, -look.z)
	duelist.arena = arena
	add_child(duelist)
	duelist.target = player
	hud.set_opponent(duelist)
	duelist.combat_event.connect(hud.show_event)
	tutorial = Tutorial.new()
	tutorial.setup(self, duelist)
	add_child(tutorial)
	tutorial.finished.connect(func():
		hud.show_big("튜토리얼 완료!", Color(1.0, 0.85, 0.3))
		Audio.stinger("victory", "menu")
		get_tree().create_timer(1.6, false).timeout.connect(func(): hud.show_menu("tutorial_done")))


func _setup_duel() -> void:
	if Net.online:
		if Net.link().team:
			_setup_team()
		else:
			_setup_online()
		return
	player.position = arena.place(Vector3(0, 0.1, 6.0))
	player.rotation.y = arena.yaw(0.0)
	hud.set_mode("duel")
	if current_opponent == null:
		current_opponent = make_opponent(opponent_mode, player.build)
	var n := squad_count()
	if current_squad.size() != n - 1:
		current_squad = []
		# 한 주사위로 이어서 굴린다 (따로 굴리면 같은 순간의 씨앗이라 똑같은 상대가 나온다). 무기는 되도록 서로 다르게
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var taken := [current_opponent.weapon]
		for i in n - 1:
			var b: CharacterBuild = make_opponent("mirror", player.build) if opponent_mode == "mirror" else CharacterBuild.random_build(rng)
			for _try in 6:
				if opponent_mode == "mirror" or not taken.has(b.weapon):
					break
				b = CharacterBuild.random_build(rng)
			taken.append(b.weapon)
			current_squad.append(b)
	var builds: Array = [current_opponent] + current_squad
	# 처음 자리: 혼자면 정면, 여럿이면 정면과 양옆 앞쪽에 벌려 선다
	var spots := [Vector3(0, 0.1, -6.0), Vector3(-5.0, 0.1, -4.5), Vector3(5.0, 0.1, -4.5)]
	var used_colors := [player.build.color]
	for i in n:
		var d := Duelist.new()
		# 같은 색끼리 맞붙으면(거울 모드 등) 상대 옷 색을 바꿔 알아보기 쉽게 한다. 여럿이면 서로도 다른 색
		var ob: CharacterBuild = (builds[i] as CharacterBuild).duplicate_build()
		ob.contrast_with(player.build)
		var guard := 0
		while n > 1 and used_colors.has(ob.color) and guard < CharacterBuild.COLORS.size():
			ob.color = (ob.color + 3) % CharacterBuild.COLORS.size()
			guard += 1
		used_colors.append(ob.color)
		d.build = ob
		d.difficulty = ai_difficulty()
		var spot: Vector3 = spots[i]
		d.position = arena.place(spot)
		var look := Vector3(0, 0, 6.0) - spot
		d.rotation.y = arena.yaw(atan2(-look.x, -look.z))
		d.arena = arena
		add_child(d)
		d.target = player
		if n > 1:
			# 여럿이면 한 명은 조금 약하게 (SquadDirector.HP_SCALE)
			d.max_hp = maxi(1, roundi(d.max_hp * SquadDirector.hp_scale(n)))
			d.hp = d.max_hp
		player.attack_started.connect(d.on_target_attack)
		player.emoted.connect(func(id: String):
			if player.opponent == d:   # 여럿이면 지금 마주 보는 상대만 받아 준다
				d.on_target_emote(id))
		player.charge_started.connect(d.on_target_charge)
		player.feinted.connect(d.on_target_feint)
		player.ult_event.connect(d.on_target_ult_event)
		d.combat_event.connect(hud.show_event)
		# 결과 화면에 쓸 준 피해 (상대마다 따로 센다)
		var hp_seen := [d.hp]
		d.hp_changed.connect(func(v: int, _m: int):
			if v < hp_seen[0]:
				stats.dealt += hp_seen[0] - v
				stats.hits += 1
			hp_seen[0] = v)
		duelists.append(d)
	duelist = duelists[0]
	player.opponent = duelist
	hud.set_opponent(duelist)
	hud.set_enemy(duelist.build)
	hud.set_match(match_wins, wins_needed(), match_round)
	if n == 1:
		duelist.hp_changed.connect(hud.set_enemy_hp)
		duelist.stamina_changed.connect(hud.set_enemy_stamina)
		duelist.died.connect(_on_round_end.bind(true))
	else:
		squad = SquadDirector.new()
		squad.name = "Squad"
		add_child(squad)
		squad.setup(duelists, player, ai_difficulty())
		hud.set_squad(duelists, squad)
		for d in duelists:
			d.hp_changed.connect(func(v: int, m: int):
				if hud.focus == d:
					hud.set_enemy_hp(v, m))
			d.stamina_changed.connect(func(v: float, m: float):
				if hud.focus == d:
					hud.set_enemy_stamina(v, m))
			d.died.connect(_on_squad_down.bind(d))
	player.died.connect(_on_round_end.bind(false))
	_count_stats()


## 결과 화면에 쓸 내 기록 (받은 피해, 완벽 막기, 피하기, 연속 베기)
func _count_stats() -> void:
	var seen := [player.hp]
	player.hp_changed.connect(func(v: int, _m: int):
		if v < seen[0]:
			stats.taken += seen[0] - v   # 넘치는 피해는 세지 않는다
		seen[0] = v)
	player.attack_received.connect(func(r: String):
		if r in ["blocked", "parried"]:
			stats.perfect += 1
		elif r == "dodged":
			stats.dodged += 1)
	player.attack_started.connect(func(kind: String):
		if kind == "special":
			stats.specials += 1
		else:
			stats.combo = maxi(stats.combo, player._combo_step))
	player.controls_enabled = false


## 1대2·1대3: 한 명 쓰러뜨렸다. 모두 쓰러지면 라운드 승리, 아니면 숨을 조금 돌리고 계속
func _on_squad_down(d: Duelist) -> void:
	if round_over:
		return
	var left := squad.alive()
	if left.is_empty():
		duelist = d   # 끝내기 연출은 마지막에 쓰러진 상대를 비춘다
		_on_round_end(true)
		return
	var heal := roundi(player.max_hp * SquadDirector.HEAL_ON_DOWN)
	player.hp = mini(player.max_hp, player.hp + heal)
	player.hp_changed.emit(player.hp, player.max_hp)
	hud.show_big("%d명 남음" % left.size(), Color(1.0, 0.85, 0.4), 0.6)
	hud.show_event("한 명 쓰러뜨렸다! 체력 +%d" % heal, Color(0.55, 1.0, 0.7))
	Audio.ui("fight")
	_update_focus(true)


## 1대2·1대3: 화면 위 큰 체력 막대와 자동 조준이 따라갈 상대 = 조준점 가까이 있는 살아 있는 상대
func _update_focus(force := false) -> void:
	var live := _foes_alive()
	if live.is_empty():
		return
	var cam := _spec_cam if _spec_cam else player.camera
	var fwd := -cam.global_transform.basis.z
	var best: Duelist = null
	var best_s := -INF
	for d in live:
		var to: Vector3 = d.global_position + Vector3.UP * 1.1 - cam.global_position
		var s := fwd.dot(to.normalized()) * 3.0 - to.length() * 0.06
		if d == player.opponent:
			s += 0.25   # 조금 더 나은 정도로는 바꾸지 않는다 (막대가 깜빡이지 않게)
		if s > best_s:
			best_s = s
			best = d
	if best != player.opponent or force or hud.focus != best:
		player.opponent = best
		duelist = best
		hud.set_focus(best)
	# 방향 표시(조준점 둘레)는 지금 공격해 오는 상대의 공격·막기를 보여 준다
	var threat: Duelist = squad.threat if squad else _team_threat(live)
	hud.set_dir_source(threat if threat != null else best)


func _foes_alive() -> Array:
	if squad:
		return squad.alive()
	return duelists.filter(func(d): return is_instance_valid(d) and not d.dead)


## 2대2: 지금 나를 노리고 휘두르려는 상대 (여럿이면 가까운 쪽)
func _team_threat(live: Array) -> Duelist:
	var out: Duelist = null
	for d in live:
		if d.target == player and d.state in ["windup", "strike"] and (out == null
				or d.global_position.distance_to(player.global_position) < out.global_position.distance_to(player.global_position)):
			out = d
	return out


## 온라인 대결: 상대는 AI 대신 상대 컴퓨터가 움직인다 (scripts/net). 방장은 앞쪽, 들어온 쪽은 뒤쪽에서 시작
func _setup_online() -> void:
	var net := Net.link()
	var host := net.role == "host"
	player.position = arena.place(Vector3(0, 0.1, 6.0 if host else -6.0))
	player.rotation.y = arena.yaw(0.0 if host else PI)
	hud.set_mode("duel")
	var puppet := NetDuelist.new()
	duelist = puppet
	var ob := PartyRules.arm(net.remote_build.duplicate_build(), 1 if host else 0)
	ob.contrast_with(player.build)
	puppet.build = ob
	puppet.position = arena.place(Vector3(0, 0.1, -6.0 if host else 6.0))
	puppet.rotation.y = arena.yaw(PI if host else 0.0)
	puppet.arena = arena
	add_child(puppet)
	puppet.target = player
	player.opponent = puppet
	hud.set_opponent(puppet)
	puppet.hp_changed.connect(hud.set_enemy_hp)
	puppet.stamina_changed.connect(hud.set_enemy_stamina)
	hud.set_enemy(puppet.build, net.remote_nick)
	hud.set_match(match_wins, wins_needed(), match_round)
	puppet.combat_event.connect(hud.show_event)
	_enemy_hp_seen = puppet.hp
	puppet.hp_changed.connect(_on_enemy_hp)
	_count_stats()
	_ranked = net.ranked
	_their_rating = net.remote_rating
	if _ranked:
		Rank.set_pending(_their_rating)   # 도중에 게임을 끄면 진 것으로 (Rank 도망 막기)
	# 누가 이겼는지는 방장이 정한다 (NetMatch): 쓰러짐 신호를 여기서 바로 잇지 않는다
	net_match = NetMatch.new()
	net_match.name = "NetMatch"
	net_match.setup(self, player, puppet)
	add_child(net_match)


var net_match: NetMatch


# ---------------- 2대2 (scripts/net/team_match.gd) ----------------

var team_match: TeamMatch
var friends: Array = []          # 함께 하는 보스전의 친구 몸들
var mate: Duelist               # 우리 편 (AI 또는 온라인 친구)
var _spec_cam: Camera3D         # 내가 쓰러진 뒤 우리 편을 따라다니며 보는 카메라
## 처음 자리: 팀마다 나란히 둘 (1팀이 앞쪽, 2팀이 뒤쪽에서 마주 본다)
const TEAM_MODES := {"duel": "쓰러뜨리기", "zone": "점령전", "boss": "거대 보스전"}
const TEAM_SPOTS := [Vector3(-2.0, 0.1, 6.0), Vector3(2.0, 0.1, 6.0), Vector3(2.0, 0.1, -6.0), Vector3(-2.0, 0.1, -6.0)]


## 2대2 온라인: 자리마다 몸을 세운다. 내 자리는 Player, AI 는 방장 컴퓨터에서만 진짜 Duelist, 나머지는 받은 대로 움직이는 몸
func _setup_team() -> void:
	var team := Net.link().team
	hud.set_mode("duel")
	var bodies: Array = [null, null, null, null]
	player.seat = team.my_seat
	player.team = TeamNet.team_of(team.my_seat) + 1
	var used_colors := [player.build.color]
	var foes := []
	for seat in TeamNet.SEATS:
		var spot: Vector3 = arena.place(TEAM_SPOTS[seat])
		if Conquest.on():
			var camp := Conquest.camp(arena, TeamNet.team_of(seat))   # 점령전은 멀리 떨어진 진영에서 시작
			spot = camp[seat % 2 % camp.size()]
		var yaw := atan2(spot.x, spot.z) if Conquest.on() else arena.yaw(0.0 if TeamNet.team_of(seat) == 0 else PI)
		if seat == team.my_seat:
			player.position = spot
			player.rotation.y = yaw
			bodies[seat] = player
			continue
		var d: Duelist
		if team.owns(seat):
			d = Duelist.new()
			var diff := str(Net.link().settings.get("diff", "normal"))
			d.difficulty = diff if Duelist.DIFFICULTY.has(diff) else "normal"
		else:
			d = NetDuelist.new()
		var b := PartyRules.arm(Net.build_from_dict(team.seats[seat].build), seat)
		_other_color(b, used_colors)
		d.build = b
		d.seat = seat
		d.team = TeamNet.team_of(seat) + 1
		d.set_meta("title", team.title(seat))
		if team.seats[seat].ai and PartyRules.on("roulette"):
			d.set_meta("title", "AI " + Weapons.display_name(b.weapon))   # AI 는 든 무기로 부른다
		d.position = spot
		d.rotation.y = yaw
		d.arena = arena
		add_child(d)
		bodies[seat] = d
		if d.team == player.team:
			mate = d
		else:
			foes.append(d)
	# 처음엔 마주 선 상대를 노린다
	for seat in TeamNet.SEATS:
		if bodies[seat] is Duelist:
			bodies[seat].target = bodies[3 - seat]
	foes.reverse()   # 카드 왼쪽·오른쪽이 처음 서 있는 자리와 같게
	duelists = foes
	duelist = bodies[3 - team.my_seat]
	player.opponent = duelist
	hud.set_opponent(duelist)
	hud.set_match(match_wins, wins_needed(), match_round)
	hud.set_team(foes, mate)
	hud.set_focus(duelist)
	for d in foes:
		d.hp_changed.connect(func(v: int, m: int):
			if hud.focus == d:
				hud.set_enemy_hp(v, m))
		d.stamina_changed.connect(func(v: float, m: float):
			if hud.focus == d:
				hud.set_enemy_stamina(v, m))
		# 방장: AI 가 다른 사람과 싸우며 내는 알림("막았다!")은 내 화면에 띄우지 않는다
		d.combat_event.connect(func(text: String, color: Color):
			if d is NetDuelist or d.target == player:
				hud.show_event(text, color))
		d.died.connect(_on_team_foe_down.bind(d))
		if not d is NetDuelist:
			# 내가 방장 컴퓨터의 AI 에게 준 피해 (온라인 상대에게 준 것은 TeamMatch 가 센다)
			var hp_seen := [d.hp]
			d.hp_changed.connect(func(v: int, _m: int):
				if v < hp_seen[0] and d.last_hit_by == player:
					stats.dealt += hp_seen[0] - v
					stats.hits += 1
				hp_seen[0] = v)
	mate.died.connect(func():
		if not round_over and not player.dead and not Conquest.on():
			hud.show_event("%s 쓰러졌어요! 혼자 남았어요" % mate.get_meta("title"), Color(1.0, 0.6, 0.45)))
	_count_stats()
	team_match = TeamMatch.new()
	team_match.name = "TeamMatch"
	team_match.setup(self, player, bodies)
	add_child(team_match)


func _on_team_foe_down(d: Duelist) -> void:
	if round_over:
		return
	if _foes_alive().is_empty():
		duelist = d   # 끝내기 연출은 마지막에 쓰러진 상대를 비춘다
		return
	if not Conquest.on():
		hud.show_big("한 명 남음", Color(1.0, 0.85, 0.4), 0.6)
		Audio.ui("fight")
	_update_focus(true)


## 내가 쓰러졌다 (우리 편이 아직 싸우면 라운드는 이어진다): 우리 편을 따라다니며 본다
func on_team_down() -> void:
	player.controls_enabled = false
	player.collision_layer = 0
	var zone := Conquest.on() or boss_fight != null   # 쓰러져도 다시 일어난다
	if mate.dead and not zone:
		return
	hud.show_big("쓰러졌어요", Color(1.0, 0.5, 0.4), 0.8)
	if not zone:
		hud.show_big_sub("%s 아직 싸우고 있어요" % mate.get_meta("title"), Color(1, 1, 1, 0.95), 1.4)
	await get_tree().create_timer(1.3, false).timeout
	if round_over or not Net.online or not is_instance_valid(mate) or not player.dead:
		return
	_hide_first_person()
	_spec_cam = Camera3D.new()
	_spec_cam.fov = player.camera.fov
	add_child(_spec_cam)
	_spec_cam.global_transform = player.camera.global_transform
	_spec_cam.current = true
	hud.set_spectating("%s 보는 중" % mate.get_meta("title") + ("  ·  친구가 곁에 서 있으면 일어나요" if boss_fight else "" if zone else "  ·  우리 편이 이기면 라운드 승리"))


## 점령전: 내가 다시 나왔다. 구경 카메라를 거두고 1인칭으로
func on_team_up() -> void:
	if _spec_cam:
		_spec_cam.queue_free()
		_spec_cam = null
		hud.end_spectating()
		player.camera.visible = true
	player.camera.current = true
	_update_focus(true)


## 고른 2대2 모드 (방장)
static func team_mode() -> String:
	var m := str(Progress.get_value("team", "mode", "duel"))
	return m if TEAM_MODES.has(m) else "duel"


## 우리 편 뒤 위쪽에서, 우리 편이 노리는 상대 쪽을 본다
func _spectate_update(delta: float) -> void:
	if not is_instance_valid(mate):
		return
	var head := mate.global_position + Vector3.UP * 1.7
	var fwd := -mate.global_transform.basis.z
	if mate.dead and Conquest.on():
		# 둘 다 쓰러져 있다: 자리를 비스듬히 내려다본다
		head = Vector3.UP * 1.5
		fwd = -_spec_cam.global_position
	elif mate.target and is_instance_valid(mate.target) and not mate.target.dead:
		fwd = mate.target.global_position - mate.global_position
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.3 else -_spec_cam.global_transform.basis.z
	var want := head - fwd * 3.6 + Vector3.UP * 1.0
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, want, 1))
	if not hit.is_empty():
		want = head.lerp(hit.position, 0.85)
	var k := 1.0 - exp(-delta * 5.0)
	_spec_cam.global_position = _spec_cam.global_position.lerp(want, k)
	var look := head + fwd * 2.0 - Vector3.UP * 0.4
	if _spec_cam.global_position.distance_to(look) > 0.2:
		var to := _spec_cam.global_transform.looking_at(look).basis.get_rotation_quaternion()
		_spec_cam.global_basis = Basis(_spec_cam.global_basis.get_rotation_quaternion().slerp(to, k))


## 1인칭 무기·팔·손은 눈앞에만 붙어 있는 것이라 다른 카메라에 비치지 않게 숨긴다.
## 조각을 하나씩 끄면 필살기가 끝나며 무기를 다시 켜서 팔·무기가 두 벌로 보이므로, 부모인 카메라째 숨긴다
func _hide_first_person() -> void:
	player.camera.visible = false


## 온라인: 둘 다 준비되면 NetMatch 가 부른다
func start_online_round() -> void:
	hud.hide_menu()
	if mode == "boss":
		_boss_intro()
		return
	_countdown()


## 온라인: 연결이 끊겼다 → 알리고 처음 화면으로
func on_online_lost(reason: String) -> void:
	if _restarting or not is_inside_tree():
		# 마침 다음 장면을 불러오는 중이었다: AI 대결로 이어지지 않게 온라인 화면으로 (까닭은 거기에 나온다)
		next_mode = ""
		reopen_menu = "online"
		return
	hud.show_big("연결 끊김", Color(1.0, 0.5, 0.4), 1.2)
	var sub := reason
	if _ranked and not (round_over and _match_over):
		if reason == "상대가 나갔어요":
			var r := Rank.record(true, _their_rating)   # 상대가 스스로 나갔다: 내가 이긴 것
			sub += "  ·  이긴 것으로 쳐요 (점수 %+d)" % r.delta
		else:
			Rank.clear_pending()   # 인터넷이 끊겼다: 누구 탓인지 모르니 점수는 그대로
			sub += "  ·  점수는 그대로예요"
		_ranked = false
	hud.show_big_sub(sub, Color(1, 1, 1, 0.95), 1.6)
	if player:
		player.controls_enabled = false
	for d in duelists + [duelist, mate]:
		if is_instance_valid(d):
			d.active = false
	arena.director.running = false
	await get_tree().create_timer(2.5, true, false, true).timeout
	if is_inside_tree():
		restart("")


## 효과(불꽃, 파편, 피해 숫자, 번쩍임)를 시작 전에 한 번씩 몰래 그려 둔다.
## 처음 그릴 때 그래픽 준비(셰이더 컴파일)로 화면이 멈칫하는데, 특히 웹에서 심하다.
## 그래서 싸우는 도중이 아니라 시작 화면이 가려진 동안 미리 해 둔다.
## 고른 맵 ("random" 포함). 예전 기록(경기장 + 배치를 따로 고르던 때)은 가장 가까운 맵으로 옮긴다
static func get_map_choice() -> String:
	if map_choice == "":
		var c := str(Progress.get_value("arena", "map", ""))
		if c == "":
			c = old_choice_to_map(str(Progress.get_value("arena", "choice", "sky")), str(Progress.get_value("arena", "layout", "a")))
			Progress.set_value("arena", "map", c)
		map_choice = c if (Arena.MAPS.has(c) or c == "random") else "a"
	return map_choice


## 예전 저장값 → 맵. 설산 사원은 D, 노을 정원은 C(같은 테마), 하늘 경기장은 고르던 배치(A/B/C) 그대로
static func old_choice_to_map(theme: String, layout: String) -> String:
	match theme:
		"snow": return "d"
		"garden": return "c"
		"random": return "random"
	return layout if (Arena.MAPS.has(layout) or layout == "random") else "a"


static func set_map_choice(c: String) -> void:
	if Arena.MAPS.has(c) or c == "random":
		map_choice = c
		Progress.set_value("arena", "map", c)


## 이번 판 맵 (랜덤이면 하나를 고른다. 같은 판을 '다시 대결'하면 같은 곳. 온라인은 방장이 정한 것, 튜토리얼은 늘 A)
static var _random_pick := ""
static func arena_map() -> String:
	if next_mode == "tutorial":
		return "a"
	if next_mode == "aim":
		return aim_map if Arena.MAPS.has(aim_map) else "a"
	if Net.online:
		var m := str(Net.link().settings.get("map", "a"))
		return m if Arena.MAPS.has(m) else "a"
	var c := get_map_choice()
	if c != "random":
		return c
	if _random_pick == "":
		_random_pick = Arena.MAP_ORDER.pick_random()
	return _random_pick


## 이번 판 테마와 배치 (맵에서 정해진다)
## 연습장을 전용 맵(협곡 훈련장)에서 하나. 점검 스크립트로 띄운 게임은 예전처럼 고른 맵의 연습장
## (허수아비 셋)이고, test_practice_map 을 켜면 전용 맵
static var test_practice_map := false
static func practice_map_on() -> bool:
	if next_mode != "practice":
		return false
	var tree := Engine.get_main_loop() as SceneTree
	return test_practice_map or (tree != null and tree.get_script() == null)


static func arena_theme() -> String:
	if practice_map_on():
		return "train"   # 연습장 전용 맵 (협곡 훈련장)
	if next_mode == "boss":
		return str(BossBook.of(BossBook.current()).theme)   # 보스마다 전용 맵
	return str(Arena.MAPS[arena_map()].theme)


static func arena_layout() -> String:
	if practice_map_on():
		return "p"
	if next_mode == "boss":
		return str(BossBook.of(BossBook.current()).layout)
	return str(Arena.MAPS[arena_map()].layout)


## 판 바꾸기 켜고 끄기 ("on" / "off")
static func get_mix_choice() -> String:
	if mix_choice == "":
		mix_choice = str(Progress.get_value("arena", "mix", "on"))
		if not mix_choice in ["on", "off"]:
			mix_choice = "on"
	return mix_choice


static func set_mix_choice(c: String) -> void:
	if c in ["on", "off"]:
		mix_choice = c
		Progress.set_value("arena", "mix", c)


## 이번 라운드 판 바꾸기 번호 (0 = 바꾸지 않음). 온라인은 방장이 정한 씨앗에 라운드 번호를 더해
## 두 화면이 똑같은 모양이 된다. 튜토리얼은 늘 그대로.
static func arena_mix_seed(for_mode: String, real_game := true) -> int:
	if mix_override >= 0:
		return mix_override
	if for_mode in ["tutorial", "practice", "aim", "boss"] or not real_game:
		return 0
	var base := 0
	if Net.online:
		base = int(Net.link().settings.get("mix", 0))
	elif get_mix_choice() == "on":
		if _mix_base == 0:
			_mix_base = randi_range(1, 999999)
		base = _mix_base
	if base == 0:
		return 0
	return base * 97 + match_round


## 이겨야 하는 라운드 수 (처음엔 3판 2선승)
static func wins_needed() -> int:
	if rounds_override > 0:
		return rounds_override
	if Net.online:
		var w := int(Net.link().settings.get("wins", 2))
		return w if ROUND_NAMES.has(w) else 2
	var n := int(Progress.get_value("match", "wins", 2))
	return n if ROUND_NAMES.has(n) else 2


static func set_wins_needed(n: int) -> void:
	if ROUND_NAMES.has(n):
		Progress.set_value("match", "wins", n)


static func reset_match() -> void:
	_mix_base = 0   # 새 경기는 새 모양
	match_wins = [0, 0]
	match_round = 1
	match_stats = {}
	match_time = 0.0


## 지금 고른 AI 난이도
static func ai_difficulty() -> String:
	if difficulty == "":
		difficulty = str(Progress.get_value("ai", "difficulty", "normal"))
		if not Duelist.DIFFICULTY.has(difficulty):
			difficulty = "normal"
	return difficulty


static func set_ai_difficulty(d: String) -> void:
	if Duelist.DIFFICULTY.has(d):
		difficulty = d
		Progress.set_value("ai", "difficulty", d)


## AI 몇 명과 싸우나 (1~3). 온라인은 늘 1대1
static func squad_count() -> int:
	if Net.online:
		return 1
	if squad_size <= 0:
		squad_size = int(Progress.get_value("ai", "squad", 1))
	squad_size = clampi(squad_size, 1, 3)
	return squad_size


static func set_squad_count(n: int) -> void:
	if SQUAD_NAMES.has(n):
		squad_size = n
		current_squad = []
		Progress.set_value("ai", "squad", n)


## 모드에 맞는 AI 상대 캐릭터를 만든다
static func make_opponent(how: String, mine: CharacterBuild) -> CharacterBuild:
	match how:
		"mirror":
			var b := mine.duplicate_build()
			b.name = "거울"
			b.paint = WeaponMastery.clean({})   # 숙련도 색은 나만: 누구 이펙트인지 헷갈리지 않게
			return b
		"preset":
			return CharacterBuild.preset(opponent_preset)
	return CharacterBuild.random_build()


## 불러오는 화면이 떠 있는 동안 (또는 짧은 가림막 뒤에서) 처음 그릴 때 멈칫하는 것들을 미리 그린다
signal revealed
var _revealing := false


func _warmup() -> void:
	if hud.is_loading():
		_reveal()
	else:
		hud.cover(0.5)
		HUD_SCRIPT._web_loading(false)   # 웹 페이지의 처음 켜는 화면이 남아 있으면 걷는다
	var cam := player.camera
	var p := cam.global_position - cam.global_transform.basis.z * 2.5
	Fx.sparks(self, p, Vector3.UP, 4)
	Fx.sparks(self, p, Vector3.UP, 4, Color(0.7, 0.9, 1.0))
	Fx.impact(self, p, Vector3.UP, Color(0.75, 0.1, 0.08), 4)
	HitFx.warmup(self, p)
	player.warmup()
	if duelist:
		duelist.warmup(p)
	for d in get_children():
		if d is TrainingDummy:
			d.warmup(p)
	DamageNumber.warmup(self, p)
	UltFx.use(null)
	GiantFx.warmup(player, p)
	UltFx.warmup(player, p)


func _countdown() -> void:
	player.controls_enabled = false
	if _revealing:
		await revealed
	while hud.is_loading() or hud.is_covered():
		await get_tree().process_frame   # 불러오는 화면·가림막이 다 걷힌 뒤에 "나 VS 상대"
	Audio.music("arena", 0.6)
	var need := wins_needed()
	# 라운드 소개: "나 VS 상대" 판이 양쪽에서 부딪히고, 밑에 "2 라운드  1 : 0" (둘 다 한 번만 더 이기면 "결승 라운드")
	var sub := ""
	if need > 1:
		var final: bool = match_wins[0] == need - 1 and match_wins[1] == need - 1
		sub = ("결승 라운드" if final else "%d 라운드" % match_round) + "   %d : %d" % [match_wins[0], match_wins[1]]
	if Conquest.on():
		sub += ("   ·   " if sub != "" else "") + "가운데 자리를 %d초 지키면 승리" % Conquest.need
	hud.versus(sub)
	Audio.ui("versus")
	# 배경음악: 라운드는 조용한 층으로 시작한다. 결승 라운드는 처음부터 조금 깔고 시작
	_music_t = 0.0
	_music_base = 0.35 if need > 1 and match_wins[0] == need - 1 and match_wins[1] == need - 1 else 0.0
	Audio.music_intensity(_music_base)
	await get_tree().create_timer(1.35, false).timeout
	for t in ["3", "2", "1"]:
		hud.count(t)
		Audio.ui("count_" + t)
		await get_tree().create_timer(0.7, false).timeout
	hud.fight()
	Audio.ui("fight")
	fighting = true
	hud.fold_party()
	player.controls_enabled = true
	for d in (duelists if not duelists.is_empty() else [duelist]):
		d.active = true
	if mate:
		mate.active = true
	if squad:
		squad.running = true
	arena.director.running = true


func _on_enemy_hp(v: int, _m: int) -> void:
	if v < _enemy_hp_seen:
		stats.dealt += _enemy_hp_seen - v
		stats.hits += 1
	_enemy_hp_seen = v


## 경기 음악이 조용하다가 웅장해지는 때 (싸운 초). 누가 위급해지면 바로 끝까지 올린다
const EPIC_START := 15.0
const EPIC_RAMP := 15.0
var _music_t := 0.0
var _music_base := 0.0


func _process(delta: float) -> void:
	if mode == "duel" and not round_over and duelist and duelist.active:
		round_time += delta
	if mode == "duel" and not round_over and player and player.controls_enabled:
		_music_t += delta
		Audio.music_intensity(_music_target())
	if (squad or team_match) and not round_over:
		_update_focus()
	if _spec_cam and _cine_cam == null:
		_spectate_update(delta / maxf(Engine.time_scale, 0.01))
	if _cine_t >= 0.0:
		_cine_t += delta / maxf(Engine.time_scale, 0.01)   # 실제 흐른 시간
		_cine_update()


func _music_target() -> float:
	var v := maxf(_music_base, clampf((_music_t - EPIC_START) / EPIC_RAMP, 0.0, 1.0))
	var danger: bool = player.hp <= player.max_hp * 0.35
	for d in (duelists if not duelists.is_empty() else [duelist]):
		if is_instance_valid(d) and not d.dead and d.hp <= d.max_hp * 0.35:
			danger = true
	return 1.0 if danger else v


## 라운드가 끝났다: 점수를 올리고, 경기가 끝났으면 전적을 남긴다.
## 끝내기 연출(느린 화면) 뒤 경기가 끝났으면 결과 화면, 아니면 다음 라운드
var _match_over := true


func _on_round_end(player_won: bool) -> void:
	if round_over:
		return
	round_over = true
	arena.director.running = false
	duelist.active = false
	for d in duelists + [mate]:
		if is_instance_valid(d):
			d.active = false
	if squad:
		squad.running = false
	player.controls_enabled = false
	match_wins[0 if player_won else 1] += 1
	match_time += round_time
	for k in stats:
		if k == "combo":
			match_stats[k] = maxi(int(match_stats.get(k, 0)), int(stats[k]))
		else:
			match_stats[k] = int(match_stats.get(k, 0)) + int(stats[k])
	var need := wins_needed()
	_match_over = match_wins[0] >= need or match_wins[1] >= need
	hud.set_match(match_wins, need, match_round)
	if _match_over:
		var rec := {}
		var had := WeaponMastery.xp(player.weapon)   # 전적을 더하기 전에 재 둔다
		if record_results and not Net.online:
			rec = Records.add_result(player.weapon, ai_difficulty(), player_won, match_time,
					-1 if test_player_build else CharacterBuild.active_slot(), player.build.skills, duelists.size())
		hud.result = {"stats": match_stats.duplicate(), "time": match_time, "record": rec}
		if record_results:
			hud.result.mastery = WeaponMastery.add_match(player.weapon, match_wins[0] + match_wins[1], player_won, had)
		if _ranked and Net.online:
			hud.result.rank = Rank.record(player_won, _their_rating)   # 빠른 대전 점수
			_ranked = false
		Audio.music("", 0.8)
	Audio.ui("ko")
	_cine_won = player_won
	Engine.time_scale = 0.22 if player_won else 0.3
	hud.cinematic(true)
	hud.flash(Color(1, 1, 1, 0.5) if player_won else Color(0.55, 0.0, 0.0, 0.45), 0.25)
	hud.finisher(player_won)   # 번쩍 + 충격 고리 + 속도선 (scripts/ui/match_fx.gd)
	if player_won:
		_start_kill_cam()
	else:
		for d in (duelists if not duelists.is_empty() else [duelist]):
			if is_instance_valid(d) and not d.dead:
				d.rig.celebrate()   # 상대가 이기면 승리 동작 (세 가지 중 하나). 여럿이면 다 같이
	_cine_t = 0.0
	_cine_step = 0


## 경기가 끝났을 때 승리 포즈를 보여 주는 시간 (실제 초, 느린 화면 뒤)
const POSE_TIME := 3.0
var _pose_rig: BodyRig          # 내가 이겼을 때: 내 캐릭터 몸을 잠깐 세운다 (1인칭이라 평소엔 몸이 없음)
var _pose_target: Node3D        # 승리 포즈를 하는 쪽 (내 몸 또는 이긴 상대)
var _pose_holder: Node3D
var _pose_cam_t := 0.0


## 내 캐릭터 몸을 내 자리에 세운다. 카메라가 내 눈에서 빠져나온 동안에만 쓴다
func _stand_my_body() -> void:
	# 몸은 자기 위치를 매 화면 스스로 움직이므로(흔들림·발 디딤) 자리 잡는 받침 노드 밑에 둔다
	_pose_holder = Node3D.new()
	add_child(_pose_holder)
	_pose_holder.global_transform = Transform3D(Basis(Vector3.UP, player.rotation.y), player.global_position)
	_pose_rig = BodyRig.new()
	_pose_rig.build = player.build.duplicate_build()
	_pose_rig.weapon = player.weapon
	_pose_holder.add_child(_pose_rig)
	_pose_rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)


## 승리 포즈를 설 자리: 뛰어오른 채 이겼으면 발밑 바닥 (바닥이 없으면 그 자리)
func _pose_spot() -> Vector3:
	var at := player.global_position
	if player.is_on_floor():
		return at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 30.0, 1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return at if hit.is_empty() else hit.position


## 포즈하는 쪽을 앞에서 비출 방향. 벽에 막히면 카메라가 몸에 파묻히거나 몸이 가려 안 보이므로 트인 쪽으로 돌린다
func _pose_facing(chest: Vector3, fwd: Vector3) -> Vector3:
	const FULL := 3.4
	var best := fwd
	var best_len := -1.0
	for deg in [0.0, 40.0, -40.0, 80.0, -80.0, 125.0, -125.0, 180.0]:
		var f := fwd.rotated(Vector3.UP, deg_to_rad(deg))
		# 카메라가 처음 서는 곳과 천천히 돌아간 뒤의 곳 모두 몸이 보여야 한다
		var len := minf(_pose_open(chest, _pose_cam_spot(chest, f)),
				_pose_open(chest, _pose_cam_spot(chest, f.rotated(Vector3.UP, -0.35))))
		if len > best_len + 0.05:
			best_len = len
			best = f
		if len >= FULL:
			break
	return best


## 가슴에서 카메라 자리까지 트인 거리 (몸이 벽 조각 안에 걸쳐 있으면 0 에 가깝게)
func _pose_open(chest: Vector3, cam: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var out := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, cam, 1, [player.get_rid()]))
	if not out.is_empty():
		return chest.distance_to(out.position)
	var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam, chest, 1, [player.get_rid()]))
	return chest.distance_to(cam) if back.is_empty() else 0.0


func _pose_cam_spot(chest: Vector3, fwd: Vector3) -> Vector3:
	return chest + fwd * 3.3 + Vector3(-fwd.z, 0.0, fwd.x) * 0.9 + Vector3.UP * 0.1


## 이긴 쪽 앞으로 카메라를 옮기고 승리 동작(세 가지 중 하나)을 시킨다
func _start_pose() -> void:
	var at := player.global_position
	var face_from := player.camera.global_position
	if _cine_won:
		at = _pose_spot()
		if _pose_rig == null:
			_stand_my_body()
		_pose_holder.global_position = at
		_pose_holder.visible = true
		_pose_target = _pose_rig
		if is_instance_valid(duelist):
			face_from = duelist.global_position
	else:
		var winner: Duelist = duelist
		for d in (duelists if not duelists.is_empty() else [duelist]):
			if is_instance_valid(d) and not d.dead:
				winner = d
				break
		if not is_instance_valid(winner):
			return
		_pose_target = winner.rig
		at = winner.global_position
	# 카메라는 포즈하는 쪽 앞 비스듬히 (벽에 막히면 막힌 곳 조금 앞)
	var fwd := face_from - at
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var chest := at + Vector3.UP * 1.1
	fwd = _pose_facing(chest, fwd)
	if _pose_rig:
		_pose_holder.look_at(at + fwd, Vector3.UP)   # 몸 앞(-Z)이 카메라 쪽을 보게
		_pose_rig.celebrate()
	if _cine_cam == null:
		_cine_cam = Camera3D.new()
		_cine_cam.fov = player.camera.fov
		add_child(_cine_cam)
	_cine_cam.current = true
	_hide_first_person()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var space := get_world_3d().direct_space_state
	var want := _pose_cam_spot(chest, fwd)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, want, 1))
	_cine_from = want if hit.is_empty() else chest.lerp(hit.position, 0.85)
	# 몸 조금 위·옆을 보아 몸이 화면 오른쪽 아래에 서고, 가운데 위 글자("승리!")와 안 겹치게
	_cine_to = chest + Vector3.UP * 0.3 + side * 0.75
	_pose_cam_t = 0.0
	_cine_cam.global_position = _cine_from
	_cine_cam.look_at(chest)


## 승리 포즈 중: 내 몸을 움직이고, 카메라는 아주 천천히 다가가며 돈다
func _pose_update() -> void:
	var dt := get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	_pose_cam_t += dt
	if _pose_rig and is_instance_valid(_pose_rig):
		_pose_rig.animate(get_process_delta_time(), Vector3.ZERO)
	if _cine_cam == null or not is_instance_valid(_pose_target):
		return
	var k := 1.0 - pow(1.0 - clampf(_pose_cam_t / POSE_TIME, 0.0, 1.0), 2.0)
	var pivot := _cine_to
	var off := _cine_from - pivot
	off = off.rotated(Vector3.UP, -0.35 * k) * lerpf(1.0, 0.82, k)
	_cine_cam.global_position = pivot + off
	_cine_cam.look_at(pivot + Vector3.UP * 0.05)


## 이겼을 때: 1인칭 눈에서 빠져나와, 쓰러지는 상대를 옆에서 느리게 비춘다
func _start_kill_cam() -> void:
	var cam := _spec_cam if _spec_cam else player.camera
	_cine_cam = Camera3D.new()
	_cine_cam.fov = cam.fov
	add_child(_cine_cam)
	_cine_cam.global_transform = cam.global_transform
	_cine_cam.current = true
	_hide_first_person()   # 1인칭 무기·방패·팔은 내 눈 앞에만 그려 두는 것이라 숨긴다
	if not player.dead:
		_stand_my_body()
		_pose_holder.visible = false   # 카메라가 아직 내 머리 안이다 (_kill_cam_body 가 켠다)
	_cine_from = cam.global_position
	var target := _cine_spot() + Vector3.UP
	var dir := target - _cine_from
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var side := Vector3(-dir.z, 0.0, dir.x)
	# 상대 옆쪽 비스듬한 자리 (벽에 막히면 막힌 곳 조금 앞)
	var space := get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var best_len := -1.0
	for s in [1.0, -1.0]:
		var want: Vector3 = target - dir * 2.4 + side * s * 1.9 + Vector3.UP * 0.45
		if Conquest.on():
			want = target - dir * 6.5 + side * s * 4.0 + Vector3.UP * 2.2   # 자리가 다 보이게
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(target, want, 1))
		var pos: Vector3 = want if hit.is_empty() else target.lerp(hit.position, 0.8)
		var len := pos.distance_to(target)
		if len > best_len:
			best_len = len
			best = pos
	_cine_to = best


## 끝내기 연출 중 내 몸: 나를 따라 움직이고, 카메라가 머리 밖으로 나오면 보인다
func _kill_cam_body() -> void:
	if _pose_rig == null:
		return
	_pose_holder.global_position = player.global_position
	_pose_rig.animate(get_process_delta_time(), Vector3.ZERO)
	var head := player.global_position + Vector3.UP * 1.6
	_pose_holder.visible = _cine_cam.global_position.distance_to(head) > 1.2


## 끝내기 연출이 비추는 곳: 마지막에 쓰러진 상대, 점령전이면 지켜 낸 자리
func _cine_spot() -> Vector3:
	return Vector3.ZERO if Conquest.on() else duelist.rig.global_position


func _cine_update() -> void:
	const SLOW := 1.7    # 이만큼 (실제 초) 느린 화면
	const BACK := 0.45   # 그 뒤 이만큼 동안 제 빠르기로 돌아온다
	const HIT := 0.14    # 맨 처음 이만큼은 거의 멈춤 (마지막 한 방이 '탁' 박히는 느낌)
	var slow := 0.22 if _cine_won else 0.3
	if _cine_t < HIT:
		Engine.time_scale = 0.03
	elif _cine_t < SLOW:
		Engine.time_scale = slow
	else:
		Engine.time_scale = lerpf(slow, 1.0, clampf((_cine_t - SLOW) / BACK, 0.0, 1.0))
	if _cine_t >= SLOW:
		hud.calm()
	if _pose_target != null:
		_pose_update()
	elif _cine_cam and is_instance_valid(duelist):
		var k := clampf(_cine_t / (SLOW + BACK), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)   # 처음엔 빠르게, 끝엔 천천히 멈춘다
		var look := _cine_spot() + Vector3.UP * lerpf(1.1, 0.6, k)
		_cine_cam.global_position = _cine_from.lerp(_cine_to, k)
		if _cine_cam.global_position.distance_to(look) > 0.2:
			_cine_cam.look_at(look)
		_kill_cam_body()
	if _cine_step == 0 and _cine_t >= SLOW + 0.15:
		_cine_step = 1
		var col := Color(1.0, 0.85, 0.3) if _cine_won else Color(1.0, 0.35, 0.3)
		if _match_over or _cine_won:
			_start_pose()   # 이긴 쪽을 앞에서 비추며 승리 포즈 (라운드만 이겨도 내 모습이 나온다)
			Audio.play("pose")
		if _match_over:
			hud.show_big("승리!" if _cine_won else "패배", col, 2.2)
			Audio.stinger("victory" if _cine_won else "defeat", "menu")
		else:
			hud.show_big("라운드 승리" if _cine_won else "라운드 패배", col, 1.0)
			Audio.ui("round_win" if _cine_won else "round_lose")
		if wins_needed() > 1:
			hud.show_big_sub("%d : %d" % [match_wins[0], match_wins[1]], Color(1, 1, 1, 0.95), 1.2)
	if _cine_step == 1 and not _match_over and _cine_t >= SLOW + 1.7:
		# 다음 라운드: 같은 상대, 같은 경기장에서 다시
		_cine_step = 2
		_cine_t = -1.0
		Engine.time_scale = 1.0
		match_round += 1
		_continue_match = true
		restart("duel")
		return
	if _cine_step == 1 and _cine_t >= SLOW + (POSE_TIME if _match_over else 1.9):
		_cine_step = 2
		_cine_t = -1.0
		Engine.time_scale = 1.0
		hud.show_menu("win" if _cine_won else "lose")


func _on_menu_choice(choice: String) -> void:
	if choice.begins_with("team_"):
		_team_choice(choice)
		return
	if Net.online and not (choice in ["retry", "home", "resume", "settings", "back", "quit"]):
		Net.link().close()   # 온라인 대결 말고 다른 것을 골랐다: 연결을 끊고 혼자 하기로
	if choice.begins_with("map_"):
		set_map_choice(choice.substr(4))
		_show_setup_menu()
		return
	if choice.begins_with("mix_"):
		set_mix_choice(choice.substr(4))
		_show_setup_menu()
		return
	if choice.begins_with("wins_"):
		# 경기 길이 바꾸기 (상대 고르기 화면, 친구와 대결 화면)
		set_wins_needed(int(choice.substr(5)))
		_show_setup_menu()
		return
	if choice.begins_with("rule"):
		# 변칙 규칙 고르기 화면
		match choice:
			"rules_open":
				hud.open_rules()
			"rules_done":
				hud.show_menu(hud.rules_from)
			"rules_clear":
				PartyRules.clear()
				_show_setup_menu()
			_:
				PartyRules.toggle(choice.substr(5))
				_show_setup_menu()
		return
	if choice.begins_with("online"):
		_online_choice(choice)
		return
	if choice.begins_with("squad_"):
		# 인원 바꾸기 (상대 고르기 화면): 1대1 / 1대2 / 1대3
		set_squad_count(int(choice.substr(6)))
		hud.show_menu("opponent")
		return
	if choice.begins_with("boss_kind:"):
		BossBook.choose(choice.substr(10))
		_show_setup_menu()
		return
	if choice.begins_with("diff_"):
		# 난이도 바꾸기 (상대 고르기 화면): 저장하고 화면을 새로 그린다
		set_ai_difficulty(choice.substr(5))
		_show_setup_menu()
		return
	if choice.begins_with("slot_"):
		# 내 캐릭터 고르기 (처음 화면, 상대 고르기 화면): 저장된 칸이면 그 캐릭터로 바꾸고,
		# 빈 칸이면 그 칸에 새 캐릭터를 만든다
		var slot := int(choice.substr(5))
		if CharacterBuild.load_slot(slot) == null:
			hud.open_build_editor(player.build, slot)
			return
		if slot == CharacterBuild.active_slot() and test_player_build == null:
			return
		CharacterBuild.set_active_slot(slot)
		test_player_build = null
		if opponent_mode == "mirror":
			current_opponent = null
		reopen_menu = "" if hud.menu_kind() == "start" else hud.menu_kind()
		restart("")
		return
	if choice.begins_with("vs_"):
		# 상대 고르기: vs_random, vs_mirror, vs_preset:이름
		if choice.begins_with("vs_preset:"):
			opponent_mode = "preset"
			opponent_preset = choice.substr(10)
		else:
			opponent_mode = choice.substr(3)
		current_opponent = null
		current_squad = []
		_random_pick = ""   # 새 상대: 랜덤 맵도 새로 고른다
		restart("duel")
		return
	match choice:
		"opponent":
			hud.show_menu("opponent")
		"boss_menu":
			hud.show_menu("boss")
		"presets":
			hud.show_menu("presets")
		"settings":
			hud.open_settings()
		"nickname":
			hud.open_nickname()
		"records":
			hud.show_menu("records")
		"back":
			if Net.link().in_room():
				Net.link().close()   # 방을 만들거나 찾던 중이면 그만둔다
			hud.go_back()
		"build":
			hud.open_build_editor(player.build)
		"build_saved":
			# 캐릭터를 바꿨다: 새 캐릭터로 다시 불러온다.
			# 처음 화면(상대 고르기 포함)에서 열었으면 그 화면으로, 싸우던 중이면 그 모드를 다시 시작
			test_player_build = null
			if opponent_mode == "mirror":
				current_opponent = null
			if next_mode == "":
				reopen_menu = "" if hud.editor_from == "start" else hud.editor_from
				restart("")
			else:
				restart(mode)
		"build_try":
			# 안 열린 칼빛·이펙트 색을 연습장에서 써 본다 (WeaponMastery.trial)
			test_player_build = null
			if opponent_mode == "mirror":
				current_opponent = null
			restart("practice")
		"build_cancel":
			hud.show_menu(hud.editor_from)
		"resume":
			hud.hide_menu()
		"tut_skip":
			hud.hide_menu()
			if tutorial:
				tutorial.skip()
		"home":
			hud.home_group = ""
			if Net.online and _ranked and not (round_over and _match_over):
				Rank.record(false, _their_rating)   # 빠른 대전 도중에 스스로 나갔다: 진 것
				_ranked = false
			elif not Net.online and Net.link().in_quick():
				# AI와 연습하며 상대를 찾던 중: 찾기는 그대로 두고 찾는 화면으로
				reopen_menu = "online_search"
				restart("")
				return
			if Net.online or Net.link().in_room() or Net.link().team:
				Net.link().close()   # 온라인 대결을 그만두고 나간다
				restart("")
				return
			if next_mode == "" and not round_over:
				hud.show_menu("start")   # 아직 아무것도 시작 안 했다: 다시 불러올 것 없이 처음 화면
			else:
				restart("")
		"practice", "duel", "tutorial", "boss":
			# 연습장은 전용 맵이라 처음 화면(고른 맵이 뒤에 보인다)에서 고르면 새로 불러온다
			if choice == mode and next_mode == "" and not round_over and not choice in ["practice", "boss"]:
				# 처음 켠 화면에서 지금 모드를 고른 경우: 그대로 시작
				next_mode = mode
				hud.hide_menu()
				if mode == "duel":
					_countdown()
			else:
				restart(choice)
		"retry":
			if Net.online:
				# 온라인: 둘 다 "다시 대결"을 누르면 새 경기 (Net.request_rematch)
				if round_over:
					Net.link().request_rematch()
					if Net.link().waiting_rematch():
						hud.show_event("상대가 다시 대결을 누르길 기다리는 중", Color(0.8, 0.9, 1.0))
				return
			restart(mode)
		"quit":
			get_tree().quit()


## 맵·판 수·난이도를 바꾼 뒤: 고르던 화면을 새로 그린다. 2대2 대기방이면 친구들 화면에도 알린다
func _show_setup_menu() -> void:
	var kind: String = hud.menu_kind()
	if kind == "team_lobby":
		Net.link().team.set_info(_team_info())
		return
	if kind == "rules":
		if Net.link().team:
			Net.link().team.set_info(_team_info())   # 대기방 친구들 화면에도 바로 보인다
		hud.show_menu("rules")
		return
	hud.show_menu(kind if kind in ["online", "boss"] else "opponent")


func _team_info() -> Dictionary:
	return {"mode": team_mode(), "boss": BossBook.chosen(), "map": get_map_choice(), "wins": wins_needed(), "mix": 1 if get_mix_choice() == "on" else 0, "diff": ai_difficulty(), "rules": [] if team_mode() == "boss" else PartyRules.chosen()}


## 2대2 대기방과 결과 화면의 버튼들
func _team_choice(choice: String) -> void:
	var net := Net.link()
	if choice == "team_open_boss":
		Progress.set_value("team", "mode", "boss")
		choice = "team_open"
	elif choice == "team_open" and team_mode() == "boss":
		Progress.set_value("team", "mode", "duel")
	if choice == "team_open":
		if not NetRoom.supported():
			hud.show_event("이 버전에는 온라인 연결 부품이 없어요", Color(1.0, 0.75, 0.45))
			return
		net.host_team_room(player.build, _team_info())
		hud.show_menu("team_lobby")
		return
	if net.team == null:
		return
	if choice.begins_with("team_move:"):
		net.team.change_team(int(choice.substr(10)))
		return
	if choice.begins_with("team_mode:"):
		Progress.set_value("team", "mode", choice.substr(10))
		_show_setup_menu()
		return
	match choice:
		"team_start":
			# 맵 '랜덤'은 여기서 하나로 정해 모두 같은 곳에서 싸운다
			var info := _team_info()
			if info.map == "random":
				info.map = Arena.MAP_ORDER.pick_random()
			info.mix = randi_range(1, 999999) if info.mix != 0 else 0
			if info.mode != "boss":
				info.merge(PartyRules.for_match(), true)
			net.team.start_match(info)
		"team_again":
			net.team.again(randi_range(1, 999999))
		"team_lobby":
			net.team.to_lobby()
		"team_leave":
			net.close()
			hud.show_menu("online")


## 2대2 대기방: 사람이 들어오거나 자리·설정이 바뀌었다. 코드로 막 들어온 참이면 대기방을 연다
func _on_team_changed() -> void:
	if hud == null or not is_inside_tree() or Net.online or Net.link().team == null:
		return
	if hud.menu_kind() in ["online", "online_wait", "team_lobby"]:
		hud.show_menu("team_lobby")


## 친구와 대결 화면의 버튼들
func _online_choice(choice: String) -> void:
	var net := Net.link()
	if choice == "online":
		NetRoom.wake(self)   # 전용 소개 서버가 자고 있으면 미리 깨워 둔다
		hud.show_menu("online")
	elif choice == "online_host":
		# 맵 '랜덤'은 여기서 하나로 정해 둘이 같은 곳에서 싸운다
		var map_pick := get_map_choice()
		if map_pick == "random":
			map_pick = Arena.MAP_ORDER.pick_random()
		var mix := randi_range(1, 999999) if get_mix_choice() == "on" else 0
		var info := {"map": map_pick, "wins": wins_needed(), "mix": mix}
		info.merge(PartyRules.for_match())
		net.host_room(player.build, info)
		hud.show_menu("online_wait")
	elif choice.begins_with("online_join:"):
		var code := NetRoom.clean_code(choice.substr(12))
		if code.length() != NetRoom.CODE_LEN:
			hud.show_event("방 코드 %d자리를 넣어 주세요" % NetRoom.CODE_LEN, Color(1.0, 0.75, 0.45))
			return
		net.join_room(player.build, code)
	elif choice == "online_quick":
		# 빠른 대전: 경기장은 랜덤, 3판 2선승, 라운드마다 구조물이 바뀐다 (누가 방장이 되든 같은 규칙)
		if not NetRoom.supported():
			hud.show_event("이 버전에는 온라인 연결 부품이 없어요", Color(1.0, 0.75, 0.45))
			return
		var quick_settings := {"map": Arena.MAP_ORDER.pick_random(), "wins": QUICK_WINS, "mix": randi_range(1, 999999)}
		net.quick_match(player.build, quick_settings, Rank.rating())
		hud.show_menu("online_search")
	elif choice == "online_practice":
		# 기다리는 동안 AI와 연습: 찾기는 계속한다. 찾으면 Net 이 경기로 데려간다
		current_opponent = null
		current_squad = []
		restart("duel")
	elif choice == "online_cancel":
		net.close()
		hud.show_menu("online")


## 빠른 대전은 늘 3판 2선승
const QUICK_WINS := 2


## 빠른 대전 상대를 찾았다: AI와 연습 중이었으면 멈추고 알린다 (잠시 뒤 Net 이 경기를 시작한다)
func _on_match_found() -> void:
	if not is_inside_tree() or hud == null:
		return
	if player:
		player.controls_enabled = false
	if duelist:
		duelist.active = false
	for d in duelists:
		if is_instance_valid(d):
			d.active = false
	hud.hide_menu()
	hud.show_big("상대를 찾았어요!", UiStyle.GOLD, 1.4)
	var net := Net.link()
	var who := net.remote_nick if net.remote_nick != "" else (net.remote_build.name if net.remote_build else "상대")
	hud.show_big_sub("%s  ·  %s %d점" % [who, Rank.band_name(net.remote_rating), net.remote_rating], Color(1, 1, 1, 0.95), 1.4)
	Audio.ui("ui_confirm")


## 지난번 빠른 대전 도중에 게임이 꺼졌으면 진 것으로 넣고 알린다 (켤 때 한 번)
func _settle_rank_pending() -> void:
	if _pending_checked:
		return
	_pending_checked = true
	var r := Rank.settle_pending()
	if not r.is_empty():
		hud.show_event("지난 빠른 대전을 끝까지 하지 않아 진 것으로 쳤어요 (점수 %+d)" % r.delta, Color(1.0, 0.75, 0.45))


## 방을 만들거나 찾다가 실패했다 (기다리는 화면이면 친구와 대결 화면으로 돌아가 까닭을 보여 준다)
func _on_net_failed(_reason: String) -> void:
	if hud and hud.menu_kind() in ["online_wait", "online_search", "team_lobby"]:
		hud.show_menu("online")


func _exit_tree() -> void:
	var net := Net.link()
	if net.disconnected.is_connected(_on_net_failed):
		net.disconnected.disconnect(_on_net_failed)
	if net.team_changed.is_connected(_on_team_changed):
		net.team_changed.disconnect(_on_team_changed)


var _restarting := false


func restart(new_mode: String) -> void:
	next_mode = new_mode
	if not _continue_match:
		reset_match()   # 다음 라운드가 아니면 새 경기
	_continue_match = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	if get_tree().current_scene == self:
		if _restarting:
			return
		_restarting = true
		# 누르자마자 불러오는 화면을 먼저 그린 뒤에 무거운 일을 한다 (멈춘 화면이 뚝뚝 끊겨 보이지 않게)
		hud.show_loading()
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().reload_current_scene()
	else:
		print("Game.restart(%s): 점검에서 직접 띄운 게임이라 다시 불러오지 않음" % new_mode)


## 경기장 소식(바닥 붕괴, 아이템)을 화면에 띄운다
func _setup_arena_events() -> void:
	if not friends.is_empty():
		arena.set_fighters([player] + friends)
	elif duelists.size() > 1:
		arena.set_fighters([player] + duelists + ([mate] if mate else []))
	else:
		arena.set_fighters([player, duelist] if duelist else [player])
	if Net.online:
		arena.director.items = false   # 온라인: 아이템은 아직 두 화면을 맞추지 않아 끈다
	arena.director.announce.connect(func(text: String, color: Color, big: bool):
		if big:
			hud.show_big(text, color)
		else:
			hud.show_event(text, color))
	arena.director.status.connect(hud.set_arena_status)
	hud.add_vertical_help()


func _on_hit(_damage: int) -> void:
	hits += 1
	hud.set_stats(hits, knockdowns)
	hud.pulse_crosshair()


func _on_knockdown() -> void:
	knockdowns += 1
	hud.set_stats(hits, knockdowns)


# ---------------- 조작키 ----------------

## 조작키는 설정(scripts/settings/game_settings.gd)에서 등록한다. 키 바꾸기도 거기서.
func _setup_inputs() -> void:
	GameSettings.apply_startup()


# ---------------- 하늘과 빛 ----------------

## AgX 는 ACES 보다 조금 어둡고 물빠져 보여서 맞춘다
const AGX_EXPOSURE := 1.45
const AGX_SATURATION := 1.3


func _build_environment(theme: String) -> void:
	var e: Dictionary = Arena.ENV.get(theme, Arena.ENV.sky)
	var compat: bool = RenderingServer.get_rendering_device() == null   # 웹, 또는 그래픽 카드가 오래돼 호환 모드로 켜진 경우

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = RenderStyle.make_sky(e, float(e.get("clouds", 0.45)))
	# 주변광: 하늘색을 조금 섞은 푸른 빛 → 그늘이 회색이 아니라 시원한 푸른색이 된다
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = e.ambient
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# 밝은 곳이 하얗게 날아가지 않고 색이 진하게 남는 영화식 색 처리
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(e.get("exposure", 0.84))
	env.tonemap_white = 6.0
	# 구석 그늘: 물체가 맞닿은 곳을 어둡게 (화질 '높음' 이상)
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	# 빛 번짐: 아주 밝은 곳(해, 불꽃, 빛나는 칼)만 번지게
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for i in 7:
		env.set_glow_level(i, 1.0 if i in [1, 2, 3, 4] else 0.0)
	# 먼 곳은 하늘색 안개에 옅게 묻힌다 (깊이감). 해 쪽 안개는 햇빛 색으로
	env.fog_enabled = true
	env.fog_light_color = e.fog
	env.fog_density = float(e.fog_density) * 0.8
	env.fog_aerial_perspective = 0.55
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = e.saturation
	env.adjustment_contrast = float(e.get("contrast", 1.06))
	# 맵마다 그늘·밝은 곳 빛깔 (색보정)
	env.adjustment_color_correction = RenderStyle.grade(theme, e)
	if not compat:
		# AgX: 아주 밝은 곳도 하얗게 날아가지 않고 색이 자연스럽게 남는다 (Godot 4.4+)
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = float(e.get("exposure", 0.84)) * AGX_EXPOSURE
		env.tonemap_agx_white = 12.0
		env.tonemap_agx_contrast = 1.45
		env.adjustment_saturation = float(e.saturation) * AGX_SATURATION

	# 웹(호환 렌더러)은 같은 설정이 더 밝고 물빠져 보여서 따로 맞춘다
	if compat:
		env.tonemap_exposure = float(e.get("exposure_web", 0.6))
		env.ambient_light_energy = 0.4
		env.glow_intensity = 0.35
		env.adjustment_saturation = float(e.saturation) * 1.08
		env.adjustment_contrast = 1.1

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = e.sun_rot
	sun.light_color = e.sun
	sun.light_energy = (0.85 if compat else 1.45) * float(e.sun_energy)
	sun.light_angular_distance = 0.6     # 그림자 끝이 거리에 따라 살짝 부드러워진다
	sun.shadow_enabled = true
	sun.shadow_blur = 1.0
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	# 반대편 약한 푸른 빛: 그늘 쪽 몸과 벽의 윤곽을 살린다
	var fill := RenderStyle.make_fill(e.sun_rot, e.get("fill", Color(0.62, 0.74, 1.0)), 0.25 if compat else 0.28)
	add_child(fill)
	# 얇은 외곽선 (화질 설정에서 켜고 끈다). 웹(호환 렌더러)은 그 셰이더를 못 써서 만들지 않는다
	var outline: MeshInstance3D = null
	if not compat:
		outline = RenderFinish.make_outline()
		add_child(outline)
	# 화질 설정(그림자, 구석 그늘, 빛 번짐, 테두리 매끄럽게, 외곽선)을 적용한다
	GameSettings.register_world(env, sun, fill, outline)


## 화면이 안정될 때까지 불러오는 화면 뒤에서 기다린다.
## 처음 몇 화면은 그림 재료(셰이더)를 만드느라 길게 멈춘다. 그동안 카메라를 한 바퀴 돌려 뒤쪽 경기장도 한 번 그리고,
## 휘두르기 빛 자취 재질과 큰 글자도 미리 그린다. 연달아 6화면이 빠르면(또는 2.5초가 지나면) 부드럽게 걷는다.
func _reveal() -> void:
	_revealing = true
	hud.begin_warm_texts()
	var cam := player.camera
	var sweep := Camera3D.new()
	sweep.fov = cam.fov
	add_child(sweep)
	sweep.global_transform = cam.global_transform
	sweep.current = true
	var quads := _warm_material_quads(sweep)
	var t0 := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var calm := 0
	var best := INF
	var f := 0
	while true:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		f += 1
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		if f <= 4:
			sweep.rotate_y(PI * 0.5)   # 네 방향을 한 번씩
			continue
		if f == 5:
			for q in quads:
				q.queue_free()
			sweep.queue_free()
			cam.current = true
		# 느린 컴퓨터는 평소 화면도 40ms 를 넘으니, 지금까지 가장 빠른 화면의 1.5배 안이면 '평소'로 본다
		best = minf(best, ms)
		calm = calm + 1 if ms < maxf(40.0, best * 1.5) else 0
		var waited := Time.get_ticks_msec() - t0
		if (calm >= 6 and waited > 400) or waited > 2500:
			break
	hud.hide_loading()
	_revealing = false
	revealed.emit()


## 카메라 앞 작은 판에 아직 화면에 없는 재질(빛 자취)을 붙여 한 번 그리게 한다
func _warm_material_quads(cam: Camera3D) -> Array:
	var mats := {}
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SwingTrail and (n as GeometryInstance3D).material_override:
			mats[(n as GeometryInstance3D).material_override] = true
		stack.append_array(n.get_children())
	var out := []
	var i := 0
	for m in mats:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.05, 0.05)
		q.mesh = qm
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(q)
		q.position = Vector3(-0.2 + 0.06 * (i % 8), -0.1, -1.0)
		out.append(q)
		i += 1
	return out
