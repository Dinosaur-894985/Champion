class_name BossFight
extends Node
## 보스전 한 판: 등장 → 세 단계 싸움 → 끝. 보스(Boss)와 경기장, 화면(BossBar), 음악을 잇는다.
## 결투와 다른 점: 라운드가 없는 한 판이고, 아이템은 맵의 정해진 자리에 나오며,
## 단계를 넘길 때마다 체력을 조금 돌려받는다. 바닥은 시간이 아니라 단계에 맞춰 무너지거나(거상) 폭풍에 잠긴다(이무기).

signal finished(won: bool)

const HEAL := 0.35               # 단계를 넘기면 돌려받는 체력
const HEAL_SEAL := 0.15          # 봉인을 하나 부수면 (파고든 보람)
const PICKUP_EVERY := 13.0
const INTENSITY := {1: 0.35, 2: 0.7, 3: 1.0}

## 다시 할 때는 등장 장면을 짧게
static var seen_intro := {}     # 보스 이름 -> 봤다

## 난이도마다 가장 빨리 이긴 시간 (초, 없으면 0)
static func best_time(level: String, which := "") -> float:
	return float(Progress.get_value("boss", str(_book(which).best) + level, 0.0))


static func _book(which: String) -> Dictionary:
	return BossBook.of(which if which != "" else BossBook.chosen())


## 이긴 시간을 남긴다. 예전 기록을 깼으면 true
static func save_time(level: String, sec: float, which := "") -> bool:
	var was := best_time(level, which)
	if was > 0.0 and sec >= was:
		return false
	Progress.set_value("boss", str(_book(which).best) + level, snappedf(sec, 0.1))
	return was > 0.0


var kind := "colossus"           # BossBook 의 이름
var book := {}
var game: Game
var arena: Arena
var player: Player
var hud: CanvasLayer
var boss: Boss
var bar: BossBar
var coop := false
var time := 0.0
var running := false
var over := false
var _pick_t := 10.0
var _cam: Camera3D
var _end_t := -1.0
var _won := false
var _step := 0
var _picks := 0


## people: 함께 싸우는 사람 수. 온라인이면 coop (끝나는 때를 BossMatch 가 정한다)
func setup(g: Game, difficulty: String, people := 1, with_friends := false) -> void:
	coop = with_friends
	kind = BossBook.current()
	book = BossBook.of(kind)
	game = g
	arena = g.arena
	player = g.player
	hud = g.hud
	boss = BossBook.make(kind)
	boss.name = "Boss"
	boss.setup(arena, player, difficulty, people)
	boss.position = book.boss_at
	arena.add_child(boss)
	bar = BossBar.new()
	bar.boss = boss
	bar.camera = player.camera
	hud.add_boss_bar(bar)
	boss.announce.connect(func(text: String, color: Color, big: bool):
		if big:
			hud.show_big(text, color, 0.9)
		else:
			bar.say(text, color))
	boss.phase_changed.connect(_on_phase)
	boss.seal_broken.connect(func(_s: BossSeal): _heal(HEAL_SEAL))
	boss.downed.connect(func(_s: float): bar.goal = str(book.down))
	boss.died.connect(_end.bind(true))
	boss.dealt.connect(func(n: int):
		game.stats.dealt += n
		game.stats.hits += 1)
	if not coop:
		player.died.connect(_end.bind(false))
	# 처음 그릴 때 멈칫하지 않게, 불러오는 화면 뒤에서 바닥 표시와 고리를 한 번 그려 둔다
	BossMark.disc(arena, book.start + Vector3(0, 0, -4), 0.5, 0.4)
	BossDebris.wave(arena, boss, book.boss_at, 1.8, 0.5, 0)


## 등장: 묶인 거상을 올려다보다가, 사슬을 끊고 포효하면 내 눈으로 돌아온다
func begin() -> void:
	player.controls_enabled = false
	Audio.music("arena", 0.8)
	Audio.music_intensity(0.1)
	var quick := Net.link().match_no > 1 if coop else seen_intro.has(kind)   # 함께면 모두 같은 길이로
	seen_intro[kind] = true
	if not quick:
		_cam = Camera3D.new()
		_cam.fov = 62.0
		add_child(_cam)
		var at: Vector3 = book.boss_at
		var shot: Array = book.cam
		_cam.global_position = at + shot[0]
		_cam.look_at(at + Vector3(0, shot[2] + 0.4, 0))
		_cam.make_current()
		player.head.visible = false
		hud.cinematic(true)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_cam, "global_position", at + shot[1], 4.0).set_trans(Tween.TRANS_SINE)
		tw.tween_method(func(y: float): _cam.look_at(at + Vector3(0, y, 0)), shot[2], shot[3], 3.0).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(0.7, false).timeout
	boss.awaken()
	await get_tree().create_timer(2.3 if quick else 2.0, false).timeout
	hud.show_big(str(book.title), Color(1.0, 0.78, 0.42), 1.0)
	await get_tree().create_timer(0.7 if quick else 1.3, false).timeout
	if is_instance_valid(_cam):
		_cam.queue_free()
		player.camera.make_current()
		player.head.visible = true
		hud.cinematic(false)
	hud.fight()
	Audio.ui("fight")
	Audio.music_intensity(INTENSITY[1])
	bar.goal = book.goals[1]
	player.controls_enabled = true
	game.fighting = true
	boss.active = true
	if coop:
		arena.director.fighters = [player]   # 아이템은 저마다 자기 화면에서 하나씩 줍는다
	running = true
	arena.director.collapse = false   # 바닥은 시간이 아니라 마지막 단계에 무너진다
	arena.director.running = true


func _on_phase(p: int) -> void:
	bar.goal = book.goals[p]
	Audio.music_intensity(INTENSITY[p])
	_heal(HEAL)
	hud.show_big("%d단계" % p, Color(1.0, 0.78, 0.42), 0.9)
	if p == 3 and book.fall_ring:
		_drop_edge()


func _heal(part: float) -> void:
	if player.dead or over:
		return
	var n := roundi(player.max_hp * part)
	player.hp = mini(player.max_hp, player.hp + n)
	player.hp_changed.emit(player.hp, player.max_hp)
	hud.show_event("봉인의 힘이 흘러든다! 체력 +%d" % n, Color(0.55, 1.0, 0.7))


## 마지막 단계: 바깥 바닥이 무너진다 (5초 먼저 알린다)
func _drop_edge() -> void:
	arena.warn_ring(3)
	arena.director._drop_pickups_in(3)
	Audio.play("floor_warn")
	bar.say("바깥 바닥이 무너진다! 가운데로!", Color(1.0, 0.45, 0.3), 3.0)
	await get_tree().create_timer(5.0, false).timeout
	if over:
		return
	arena.collapse_ring(3)
	Audio.play("floor_collapse")


func _physics_process(delta: float) -> void:
	if not running or over:
		return
	time += delta
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = PICKUP_EVERY
		if not coop:
			arena.director._spawn_pickup()
		elif not boss.puppet:
			_choose_pickup()
	arena.director._check_pickups()


## 함께: 방장이 자리와 종류를 정하고 모두의 화면에 같이 나온다. 오래 남은 것은 치운다
func _choose_pickup() -> void:
	var spots := arena.pickup_spots()
	if spots.is_empty():
		return
	var kind: String = ArenaDirector.PICKUP_ORDER[_picks % ArenaDirector.PICKUP_ORDER.size()]
	_picks += 1
	var id := str(spots.pick_random().id)
	boss.tell("pick", [kind, id])
	put_pickup(kind, id)


func put_pickup(kind: String, id: String) -> void:
	var d := arena.director
	var left: Array[ArenaPickup] = []
	for p in d.pickups:
		if is_instance_valid(p) and not p.taken:
			left.append(p)
	d.pickups = left
	for p in left:
		if str(p.spot.id) == id or left.size() >= ArenaDirector.PICKUP_MAX:
			p.taken = true
			p.queue_free()
			left.erase(p)
			break
	for s in arena.pickup_spots():
		if str(s.id) == id:
			d.put_pickup(kind, s)
			return


func _process(delta: float) -> void:
	if running and not over:
		var cam := player.camera
		player.opponent = boss.best_seal(cam.global_position, -cam.global_basis.z)
		if bar.goal == str(book.down) and boss.state != "down":
			bar.goal = book.goals[boss.phase]
	if _end_t >= 0.0:
		_end_t += delta / maxf(Engine.time_scale, 0.01)
		_ending()


func lose() -> void:
	_end(false)


func _end(won: bool) -> void:
	if over:
		return
	over = true
	running = false
	_won = won
	game.round_over = true
	game.round_time = time
	boss.active = false
	arena.director.running = false
	player.controls_enabled = false
	player.opponent = null
	hud.cinematic(true)
	hud.finisher(won)
	Audio.music("", 0.8)
	Audio.ui("ko")
	_end_t = 0.0
	if won:
		# 무너지는 거상을 내 쪽에서 올려다본다
		_cam = Camera3D.new()
		_cam.fov = 60.0
		add_child(_cam)
		var side := player.global_position - boss.global_position
		side.y = 0
		side = side.normalized() if side.length() > 0.5 else boss.global_basis.z
		_cam.global_position = boss.global_position + side.rotated(Vector3.UP, 0.5) * float(book.end_cam[0]) + Vector3.UP * float(book.end_cam[1])
		_cam.look_at(boss.global_position + Vector3.UP * float(book.end_cam[2]))
		_cam.make_current()
		player.head.visible = false


## 끝: 잠깐 느리게 → 큰 글자 → 결과 화면
func _ending() -> void:
	Engine.time_scale = 0.05 if _end_t < 0.12 else (0.35 if _end_t < 1.3 else 1.0)
	if _won and is_instance_valid(_cam):
		_cam.global_position += _cam.global_basis.x * get_process_delta_time() * 0.5
		_cam.look_at(boss.global_position + Vector3.UP * lerpf(book.end_cam[2], book.end_cam[3], clampf(_end_t / 4.0, 0.0, 1.0)))
	if _step == 0 and _end_t > (2.6 if _won else 1.5):
		_step = 1
		hud.calm()
		hud.show_big(str(book.won) if _won else "패배", Color(1.0, 0.85, 0.3) if _won else Color(1.0, 0.35, 0.3), 2.0)
		Audio.stinger("victory" if _won else "defeat", "menu")
	elif _step == 1 and _end_t > (5.4 if _won else 3.4):
		_step = 2
		_end_t = -1.0
		Engine.time_scale = 1.0
		finished.emit(_won)
