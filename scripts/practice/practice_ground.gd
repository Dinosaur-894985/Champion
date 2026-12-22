class_name PracticeGround
extends Node3D
## 연습장 전용 맵(협곡 훈련장, PracticeLayout)에 때릴 것들을 놓는다.
##   ① 기술 연습장 : 높은 기둥·지붕·떠 있는 바위 근처에 허수아비와 공중 고리 표적
##   ② 에임 연습장 : 앞의 맵 버튼 A·B·C·D (치면 그 맵에서 45초 표적 맞히기, AimChallenge),
##                    뒤쪽 사격장에 거리·높이가 다른 과녁, 레일 위를 움직이는 과녁, 공중 고리
##   ③ 허수아비     : 허수아비 줄과 '단단한 허수아비'(체력 1000), 피해 측정판(한 방·연속 합계·초당 피해)
##   ④ 대련장       : 마당 안을 이리저리 움직이며 막고 피하는 상대 둘 (버튼으로 반격 켜기)
## 맵 곳곳(성벽 위, 아치 밑 통로, 지붕, 짚라인 길)에도 허수아비와 표적이 흩어져 있다.

signal hit(damage: int)
signal knocked_down
signal map_chosen(map_id: String)

const SPAR_HOME := Vector3(21, 0.1, 21)
const SPAR_RADIUS := 7.0
const COMBO_GAP := 3.0          # 이만큼 안 때리면 연속 합계를 새로 센다

var game: Node3D
var player: Player
var arena: Arena
var spar_attacks := false
var sparrers: Array = []

# 피해 측정
var hits := 0
var downs := 0
var best_hit := 0
var last_hit := 0
var combo_sum := 0
var _combo_start := 0.0
var _last_t := -99.0
var _now := 0.0
var _board: Label3D
var _spar_button: PracticeTarget
var _rng := RandomNumberGenerator.new()


func setup(g: Node3D, p: Player, a: Arena) -> void:
	game = g
	player = p
	arena = a


func _ready() -> void:
	_rng.seed = 77
	_place_dummies()
	_place_targets()
	_place_buttons()
	_place_signs()
	_build_board()
	for i in 2:
		_spawn_sparrer(i)
	_update_board()


# ---------------- 놓기 ----------------

func _dummy(pos: Vector3, face_to := Vector3.ZERO, hp := TrainingDummy.MAX_HP, size := 1.0) -> TrainingDummy:
	var d := TrainingDummy.new()
	d.max_hp = hp
	d.size = size
	d.position = pos
	var look := face_to - pos
	look.y = 0
	if look.length() > 0.1:
		d.rotation.y = atan2(look.x, look.z)
	add_child(d)
	d.hit_taken.connect(_on_damage)
	d.knocked_down.connect(func():
		downs += 1
		knocked_down.emit())
	return d


func _target(kind: String, pos: Vector3, face_y := 0.0, h := 1.5, travel := Vector3.ZERO, period := 4.0, col := Color(0.93, 0.47, 0.22)) -> PracticeTarget:
	var t := PracticeTarget.new()
	t.kind = kind
	t.height = h
	t.travel = travel
	t.period = period
	t.color = col
	t.position = pos
	t.rotation.y = face_y
	add_child(t)
	t.hit_taken.connect(func(dmg: int, _t: PracticeTarget): _on_damage(dmg))
	return t


func _place_dummies() -> void:
	var hub := Vector3(0, 0, 0)
	# ③ 허수아비 줄 (광장 쪽을 본다) + 단단한 허수아비
	for p in [Vector3(-8, 0.1, 13), Vector3(-11, 0.1, 14.5), Vector3(-14, 0.1, 13), Vector3(-17, 0.1, 14.5)]:
		_dummy(p, Vector3(-11, 0, 6))
	_dummy(Vector3(-11, 0.1, 20), Vector3(-11, 0, 8), 1000, 1.35)
	# 지붕과 꼭대기 (올라가서 치기)
	_dummy(Vector3(-29.5, 3.0, 10.5), hub)          # ③ 오두막 지붕
	_dummy(Vector3(-31, 4.5, 28), hub)              # ③ 기둥 꼭대기
	_dummy(Vector3(-17, 2.0, 31), hub)              # ③ 관람 단상
	_dummy(Vector3(-25.0, 3.5, -10.0), hub)         # ① 오두막 지붕
	_dummy(Vector3(-18.2, 5.0, -27.0), hub)         # ① 높은 기둥
	_dummy(Vector3(-22, 6.0, -21), hub)             # ① 오르는 기둥
	_dummy(Vector3(34, 3.0, 9.5), hub)              # ④ 발코니
	_dummy(Vector3(0.9, 8.0, 0.9), Vector3(0, 0, 9))   # 감시탑 꼭대기
	# 성벽 길 위
	_dummy(Vector3(0, 3.0, -32.5), hub)
	_dummy(Vector3(-32.5, 3.0, 0), hub)
	_dummy(Vector3(0, 3.0, 32.5), hub)
	_dummy(Vector3(32.5, 3.0, 0), hub)
	# 아치 다리 밑 통로 (구역 사이를 지나가다 친다)
	_dummy(Vector3(0, 0.1, -24.5), Vector3(-10, 0, -24.5))
	_dummy(Vector3(-24.5, 0.1, 0), Vector3(-24.5, 0, 10))
	_dummy(Vector3(24.5, 0.1, 0), Vector3(24.5, 0, -10))
	# ① 벽 달리기 벽 사이
	_dummy(Vector3(-10.5, 0.1, -22.5), Vector3(-10.5, 0, -10))
	# 바깥 띠: 마을·기지 지붕, 망루 위와 밑, 바위 다리, 무대
	_dummy(Vector3(-50, 5.5, -20), hub)             # 서쪽 마을 높은 지붕
	_dummy(Vector3(-50, 4.5, 36), hub)              # 서쪽 큰 집
	_dummy(Vector3(-47, 10.0, 24), hub)             # 물탱크 탑 꼭대기
	_dummy(Vector3(51, 7.2, -19), hub)              # 동쪽 2층 집 꼭대기
	_dummy(Vector3(50, 3.5, 24), hub)               # 동쪽 집 지붕
	_dummy(Vector3(-22, 4.0, -50), hub)             # 망루 위
	_dummy(Vector3(-22, 0.1, -50), Vector3(-22, 0, -40))   # 망루 밑 (지나가다 친다)
	_dummy(Vector3(0, 6.0, 50), hub)                # 바위 다리 위
	_dummy(Vector3(31, 1.1, 50), hub)               # 남쪽 무대


func _place_targets() -> void:
	var teal := Color(0.10, 0.62, 0.58)
	var gold := Color(1.0, 0.74, 0.22)
	# ② 사격장: 단상(z -10.5)에서 북쪽을 보며 쏜다. 과녁은 남쪽(+Z)을 본다
	for p in [Vector3(12, 0.1, -16), Vector3(17, 0.1, -18), Vector3(26, 0.1, -20), Vector3(21, 0.1, -27), Vector3(9, 0.1, -25)]:
		_target("stand", p)
	_target("stand", Vector3(13, 0.1, -21.6), 0.0, 2.1)            # 엄폐 담 너머로 고개를 내민 과녁
	_target("stand", Vector3(23, 0.1, -24.6), 0.0, 2.1)
	_target("slide", Vector3(18, 0.1, -23.5), 0.0, 1.5, Vector3(4, 0, 0), 4.0, teal)
	_target("slide", Vector3(21, 0.1, -33), 0.0, 2.0, Vector3(6, 0, 0), 5.5, teal)
	_target("slide", Vector3(10, 0.1, -30), 0.0, 1.5, Vector3(0, 0, 2.5), 3.2, teal)
	_target("stand", Vector3(29, 6.0, -30))                        # 높은 기둥 위
	_target("stand", Vector3(17, 4.0, -31))
	_target("stand", Vector3(31, 3.0, -15.5), -PI * 0.25)          # 지붕 위
	_target("stand", Vector3(29, 3.0, -16.8), -PI * 0.15)
	for p in [Vector3(24, 5.0, -24), Vector3(12, 4.5, -29), Vector3(33, 7.0, -25), Vector3(15, 7.5, -20)]:
		_target("float", p, 0.0, 1.5, Vector3.ZERO, 4.0, gold)
	# 맵 곳곳의 공중 고리 (짚라인을 타며, 점프하며, 활로 맞힌다)
	for p in [Vector3(-12, 6.0, -25), Vector3(-15, 5.5, -9), Vector3(-6, 7.5, -6), Vector3(8, 7.0, 8), Vector3(-14, 6.0, 7),
			Vector3(17, 6.5, 6), Vector3(-20, 5.0, 24), Vector3(0, 11.8, 0), Vector3(-30, 8.5, -24), Vector3(28, 6.5, 28)]:
		_target("float", p, 0.0, 1.5, Vector3.ZERO, 4.0, gold)
	# 구역 사이 길목의 과녁
	for pr in [[Vector3(-18, 0.1, -6), PI * 0.75], [Vector3(6, 0.1, -18), PI * 0.25], [Vector3(-6, 0.1, 18), -PI * 0.75], [Vector3(18, 0.1, -6), PI * 0.25 + PI * 0.5]]:
		_target("stand", pr[0], pr[1])
	# 원거리 사격장 (단상 z -10.5 에서 30~47m): 멀리 선 과녁 + 옆으로 미끄러지는 과녁 + 사격 망대 위
	for p in [Vector3(9, 0.1, -42), Vector3(19, 0.1, -44), Vector3(30, 0.1, -43), Vector3(14, 0.1, -52), Vector3(28, 0.1, -53),
			Vector3(6, 0.1, -57.5), Vector3(20, 0.1, -58), Vector3(33, 0.1, -58.5)]:
		_target("stand", p, 0.0, 1.8)
	_target("slide", Vector3(20, 0.1, -55.5), 0.0, 1.8, Vector3(8, 0, 0), 6.0, teal)
	_target("stand", Vector3(25, 2.2, -48.5), 0.0, 1.5)             # 상자 더미 위
	_target("stand", Vector3(40, 4.0, -51.5), PI, 1.5)              # 사격 망대 위 (열기구에서 쏜다)
	# 바깥 띠 공중 고리
	for p in [Vector3(-50, 8.0, -13), Vector3(50, 6.5, -25), Vector3(-30, 7.0, -48), Vector3(0, 9.5, 50), Vector3(48, 13.0, 4)]:
		_target("float", p, 0.0, 1.5, Vector3.ZERO, 4.0, gold)
	# ① 떠 있는 바위 길 옆 과녁
	_target("stand", Vector3(-6.5, 0.1, -31), -PI * 0.5)
	_target("slide", Vector3(-28, 0.1, -30), 0.0, 1.5, Vector3(3, 0, 0), 3.5, teal)


## ② 에임 연습장 앞 맵 버튼 + ④ 대련장 반격 버튼
func _place_buttons() -> void:
	var xs := [5.6, 7.0, 8.4, 9.8, 11.2, 12.6]
	for i in Arena.MAP_ORDER.size():
		var m: String = Arena.MAP_ORDER[i]
		var b := PracticeTarget.new()
		b.kind = "button"
		b.id = m
		b.caption = m.to_upper()
		b.color = [Color(0.30, 0.58, 0.92), Color(0.10, 0.62, 0.72), Color(0.95, 0.52, 0.36), Color(0.62, 0.74, 0.92),
				Color(0.34, 0.62, 0.34), Color(0.80, 0.60, 0.30)][i]
		b.position = Vector3(xs[i], 0.1, -6.6)
		add_child(b)
		b.pressed.connect(func(id: String): map_chosen.emit(id))
	_spar_button = PracticeTarget.new()
	_spar_button.kind = "button"
	_spar_button.id = "spar"
	_spar_button.caption = "반격\n끔"
	_spar_button.color = Color(0.40, 0.44, 0.52)
	_spar_button.position = Vector3(10.6, 0.1, 7.6)
	_spar_button.rotation.y = atan2(-10.6, -7.6)
	add_child(_spar_button)
	_spar_button.pressed.connect(func(_id: String): _toggle_spar())


func _place_signs() -> void:
	_sign(Vector3(-6.5, 0, -6.5), "① 기술 연습장", "벽 타기 · 벽 달리기 · 떠 있는 바위\n짚라인 · 바람 발판 · 높은 곳 허수아비", Color(0.10, 0.56, 0.52))
	_sign(Vector3(9.2, 0, -8.0), "② 에임 연습장", "버튼 A~F 를 치면 그 맵에서 45초 표적 맞히기\n뒤쪽 사격장은 지금 바로 연습", Color(0.95, 0.70, 0.20), 0.0)
	_sign(Vector3(-6.5, 0, 6.5), "③ 허수아비 마당", "피해 숫자 · 초당 피해 측정\n큰 허수아비는 체력 1000", Color(0.93, 0.47, 0.22))
	_sign(Vector3(9.5, 0, -38.5), "⑤ 원거리 사격장", "20 · 30 · 40m 표지판 너머 멀리 선 과녁\n열기구를 타고 움직이며 쏘기", Color(0.10, 0.56, 0.52), 0.0)
	_sign(Vector3(6.5, 0, 6.5), "④ 대련장", "이리저리 움직이며 막고 피하는 상대 둘\n옆 버튼으로 반격 켜고 끄기", Color(0.30, 0.32, 0.52))


## 나무 기둥 두 개에 걸린 안내판. face_y 가 없으면 광장 가운데를 본다
func _sign(pos: Vector3, title: String, body: String, col: Color, face_y := INF) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = face_y if face_y != INF else atan2(-pos.x, -pos.z)
	add_child(root)
	var wood := LowPoly.mat(Color(0.46, 0.31, 0.20), 0.9)
	var board := LowPoly.mat(Color(0.97, 0.93, 0.85), 0.85)
	var band := LowPoly.mat(col, 0.7)
	for s in [-1.0, 1.0]:
		LowPoly.part(root, LowPoly.box(Vector3(0.14, 3.4, 0.14)), wood, Vector3(s * 1.9, 1.7, -0.05))
	LowPoly.part(root, LowPoly.box(Vector3(4.2, 1.5, 0.1)), board, Vector3(0, 2.55, 0))
	LowPoly.part(root, LowPoly.box(Vector3(4.3, 0.36, 0.14)), band, Vector3(0, 3.42, 0))
	var t := Label3D.new()
	t.text = title
	t.font_size = 64
	t.outline_size = 10
	t.pixel_size = 0.0045
	t.modulate = col.darkened(0.25)
	t.outline_modulate = Color(1, 1, 1, 0.9)
	t.position = Vector3(0, 2.95, 0.07)
	root.add_child(t)
	var b := Label3D.new()
	b.text = body
	b.font_size = 40
	b.outline_size = 0
	b.pixel_size = 0.0045
	b.modulate = Color(0.18, 0.16, 0.22)
	b.position = Vector3(0, 2.3, 0.07)
	root.add_child(b)


## ③ 피해 측정판: 허수아비 줄 뒤에 서서 광장 쪽을 본다
func _build_board() -> void:
	var root := Node3D.new()
	root.position = Vector3(-11, 0, 24.5)
	root.rotation.y = PI
	add_child(root)
	var navy := LowPoly.mat(Color(0.18, 0.18, 0.28), 0.6)
	var gold := LowPoly.mat(Color(1.0, 0.80, 0.30), 0.5, 0.3)
	for s in [-1.0, 1.0]:
		LowPoly.part(root, LowPoly.box(Vector3(0.22, 4.2, 0.22)), navy, Vector3(s * 2.5, 2.1, -0.1))
	LowPoly.part(root, LowPoly.box(Vector3(5.4, 2.6, 0.14)), navy, Vector3(0, 3.0, 0))
	LowPoly.part(root, LowPoly.box(Vector3(5.5, 0.12, 0.2)), gold, Vector3(0, 4.35, 0))
	LowPoly.part(root, LowPoly.box(Vector3(5.5, 0.12, 0.2)), gold, Vector3(0, 1.65, 0))
	_board = Label3D.new()
	_board.font_size = 56
	_board.outline_size = 0
	_board.pixel_size = 0.0068
	_board.modulate = Color(1, 0.95, 0.85)
	_board.position = Vector3(0, 3.0, 0.09)
	root.add_child(_board)


# ---------------- ④ 대련장 ----------------

func _spawn_sparrer(i: int) -> void:
	var d := Duelist.new()
	var b := CharacterBuild.preset(["검객", "봉술가", "암살자", "광전사"][(i + _rng.randi_range(0, 1) * 2) % 4])
	b.contrast_with(player.build)
	if i == 1:
		b.color = (b.color + 4) % CharacterBuild.COLORS.size()
	d.build = b
	d.spar = true
	d.spar_home = SPAR_HOME
	d.spar_radius = SPAR_RADIUS
	d.spar_attacks = spar_attacks
	d.difficulty = "easy"
	d.position = SPAR_HOME + Vector3(-2.5 if i == 0 else 2.5, 0, 0)
	d.arena = arena
	add_child(d)
	d.target = player
	d.active = true
	player.attack_started.connect(d.on_target_attack)
	player.charge_started.connect(d.on_target_charge)
	player.feinted.connect(d.on_target_feint)
	var seen := [d.hp]
	d.hp_changed.connect(func(v: int, _m: int):
		if v < seen[0]:
			_on_damage(seen[0] - v)
		seen[0] = v)
	d.died.connect(func(): _on_sparrer_down(d, i))
	sparrers.append(d)


func _on_sparrer_down(d: Duelist, i: int) -> void:
	downs += 1
	knocked_down.emit()
	await get_tree().create_timer(3.0, false).timeout
	sparrers.erase(d)
	for sig in [player.attack_started, player.charge_started, player.feinted]:
		for c in (sig as Signal).get_connections():
			if c.callable.get_object() == d:
				(sig as Signal).disconnect(c.callable)
	if is_instance_valid(d):
		d.queue_free()
	_spawn_sparrer(i)


func _toggle_spar() -> void:
	spar_attacks = not spar_attacks
	for d in sparrers:
		if is_instance_valid(d):
			(d as Duelist).spar_attacks = spar_attacks
	_spar_button.set_caption("반격\n켬" if spar_attacks else "반격\n끔")
	if game.has_method("practice_note"):
		game.practice_note("대련 상대 반격 " + ("켬: 마당 안에 들어가면 덤벼요" if spar_attacks else "끔: 막고 피하기만 해요"))


# ---------------- 피해 측정 ----------------

func _on_damage(dmg: int) -> void:
	if dmg <= 0:
		return
	hits += 1
	last_hit = dmg
	best_hit = maxi(best_hit, dmg)
	if _now - _last_t > COMBO_GAP:
		combo_sum = 0
		_combo_start = _now
	combo_sum += dmg
	_last_t = _now
	_update_board()
	hit.emit(dmg)


func dps() -> float:
	return combo_sum / maxf(_last_t - _combo_start, 1.0)


func _process(delta: float) -> void:
	_now += delta


func stats_text() -> String:
	return "맞힌 횟수  %d\n쓰러뜨림  %d\n최고 한 방  %d\n연속 합계  %d  (초당 %.0f)" % [hits, downs, best_hit, combo_sum, dps()]


func _update_board() -> void:
	if _board:
		_board.text = "피해 측정\n방금 한 방   %d\n최고 한 방   %d\n연속 합계   %d\n초당 피해   %.0f" % [last_hit, best_hit, combo_sum, dps()]
