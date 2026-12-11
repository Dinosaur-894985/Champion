class_name PracticeLayout
## 연습장 전용 맵 '협곡 훈련장' (배치 p, 테마 train). 대결 맵보다 넓다 (가로세로 80m).
##
## 가운데 광장의 높은 감시탑(오르내리는 발판)에서 짚라인 네 줄이 네 구역 지붕으로 뻗는다.
## 십자 모양 돌담(위를 걸을 수 있는 성벽 길)이 네 구역을 나누고, 담 사이 통로 위에는 아치 다리가 걸려 있다.
##   북서 ① 기술 연습장 : 디딤돌 → 떠 있는 바위 → 높은 기둥, 벽 달리기 벽 두 장, 바람 발판, 짚라인
##   북동 ② 에임 연습장 : 사격 단상, 낮은 엄폐 담, 높이가 다른 기둥과 지붕 (표적은 PracticeGround 가 놓는다)
##   남서 ③ 허수아비     : 허수아비 마당, 오두막 지붕, 관람 단상
##   남동 ④ 대련장       : 낮은 담으로 둘러싼 둥근 마당 (움직이는 상대 둘), 엄폐 바위, 발코니
## 표의 모양은 Arena.BLOCKS 와 같다 (Arena 가 모양·충돌·AI 길찾기를 함께 만든다).

const HALF := 40.0
const RINGS := [14.0, 24.0, 32.0, 40.0]
const TOWER := 8.0             # 가운데 감시탑 윗면
const WALL := 3.0              # 성벽 길 높이

const BLOCKS := [
	# ---- 가운데 광장 ----
	{"id": "tower_c", "c": Vector2(0, 0), "s": Vector2(4, 4), "base": 0.0, "h": TOWER, "style": "tower"},
	# ---- 십자 성벽 (안쪽 담 · 통로 위 아치 다리 · 바깥 담) ----
	{"id": "wall_n1", "c": Vector2(0, -19), "s": Vector2(3, 6), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "gate_n", "c": Vector2(0, -24.5), "s": Vector2(3, 5), "base": WALL - 0.5, "h": 0.5, "style": "bridge", "float": true},
	{"id": "wall_n2", "c": Vector2(0, -31), "s": Vector2(3, 8), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "wall_s1", "c": Vector2(0, 19), "s": Vector2(3, 6), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "gate_s", "c": Vector2(0, 24.5), "s": Vector2(3, 5), "base": WALL - 0.5, "h": 0.5, "style": "bridge", "float": true},
	{"id": "wall_s2", "c": Vector2(0, 31), "s": Vector2(3, 8), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "wall_w1", "c": Vector2(-19, 0), "s": Vector2(6, 3), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "gate_w", "c": Vector2(-24.5, 0), "s": Vector2(5, 3), "base": WALL - 0.5, "h": 0.5, "style": "bridge", "float": true},
	{"id": "wall_w2", "c": Vector2(-31, 0), "s": Vector2(8, 3), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "wall_e1", "c": Vector2(19, 0), "s": Vector2(6, 3), "base": 0.0, "h": WALL, "style": "gallery"},
	{"id": "gate_e", "c": Vector2(24.5, 0), "s": Vector2(5, 3), "base": WALL - 0.5, "h": 0.5, "style": "bridge", "float": true},
	{"id": "wall_e2", "c": Vector2(31, 0), "s": Vector2(8, 3), "base": 0.0, "h": WALL, "style": "gallery"},
	# ---- ① 기술 연습장 (북서) ----
	{"id": "sk_hall", "c": Vector2(-27, -12), "s": Vector2(6, 7), "base": 0.0, "h": 3.5, "style": "house"},
	{"id": "sk_top", "c": Vector2(-28, -13), "s": Vector2(3, 3), "base": 3.5, "h": 3.5, "style": "tower", "on": "sk_hall"},
	{"id": "sk_s1", "c": Vector2(-9, -29), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 1.1, "style": "step"},
	{"id": "sk_s2", "c": Vector2(-11.5, -30.5), "s": Vector2(2.2, 2.2), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "sk_f1", "c": Vector2(-14.2, -31.0), "s": Vector2(1.8, 1.8), "base": 2.75, "h": 0.5, "style": "float_step", "float": true},
	{"id": "sk_f2", "c": Vector2(-16.6, -29.8), "s": Vector2(1.8, 1.8), "base": 3.6, "h": 0.5, "style": "float_step", "float": true},
	{"id": "sk_spire", "c": Vector2(-18.2, -27.0), "s": Vector2(2.4, 2.4), "base": 0.0, "h": 5.0, "style": "pillar"},
	{"id": "sk_rw1", "c": Vector2(-8, -19), "s": Vector2(0.6, 7), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "sk_rw2", "c": Vector2(-13, -17), "s": Vector2(0.6, 7), "base": 0.0, "h": 4.0, "style": "runwall", "no_climb": true},
	{"id": "sk_climb", "c": Vector2(-22, -21), "s": Vector2(2, 2), "base": 0.0, "h": 6.0, "style": "pillar"},
	# ---- ② 에임 연습장 (북동) ----
	{"id": "aim_deck", "c": Vector2(15, -10.5), "s": Vector2(10, 3), "base": 0.0, "h": 1.1, "style": "terrace"},
	{"id": "aim_cover1", "c": Vector2(13, -20), "s": Vector2(3, 1), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "aim_cover2", "c": Vector2(23, -23), "s": Vector2(3, 1), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "aim_p1", "c": Vector2(29, -30), "s": Vector2(2.4, 2.4), "base": 0.0, "h": 6.0, "style": "pillar"},
	{"id": "aim_p2", "c": Vector2(17, -31), "s": Vector2(2, 2), "base": 0.0, "h": 4.0, "style": "pillar"},
	{"id": "aim_house", "c": Vector2(30, -14), "s": Vector2(5, 7), "base": 0.0, "h": 3.0, "style": "house"},
	# ---- ③ 허수아비 마당 (남서) ----
	{"id": "dm_hall", "c": Vector2(-28, 12), "s": Vector2(7, 6), "base": 0.0, "h": 3.0, "style": "house"},
	{"id": "dm_p", "c": Vector2(-31, 28), "s": Vector2(2.4, 2.4), "base": 0.0, "h": 4.5, "style": "pillar"},
	{"id": "dm_stand", "c": Vector2(-17, 31), "s": Vector2(8, 3), "base": 0.0, "h": 2.0, "style": "terrace"},
	{"id": "dm_pl1", "c": Vector2(-7, 25), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 1.1, "style": "planter"},
	{"id": "dm_pl2", "c": Vector2(-22, 21), "s": Vector2(2, 2), "base": 0.0, "h": 1.1, "style": "planter"},
	# ---- ④ 대련장 (남동) : 낮은 담으로 둘러싼 마당, 네 모서리가 드나드는 길 ----
	{"id": "sp_wn", "c": Vector2(21, 11), "s": Vector2(8, 1), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "sp_ws", "c": Vector2(21, 31), "s": Vector2(8, 1), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "sp_ww", "c": Vector2(11, 21), "s": Vector2(1, 8), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "sp_we", "c": Vector2(31, 21), "s": Vector2(1, 8), "base": 0.0, "h": 1.1, "style": "plinth"},
	{"id": "sp_c1", "c": Vector2(17.5, 24.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "sp_c2", "c": Vector2(24.5, 17.5), "s": Vector2(1.6, 1.6), "base": 0.0, "h": 2.2, "style": "step"},
	{"id": "sp_bal", "c": Vector2(34, 11), "s": Vector2(4, 6), "base": 0.0, "h": 3.0, "style": "terrace"},
]

const RAMPS := [
	# 광장에서 십자 성벽 위로
	{"from": Vector3(0, 0, -10.5), "to": Vector3(0, WALL, -16), "w": 2.6, "top": "wall_n1", "stairs": true},
	{"from": Vector3(0, 0, 10.5), "to": Vector3(0, WALL, 16), "w": 2.6, "top": "wall_s1", "stairs": true},
	{"from": Vector3(-10.5, 0, 0), "to": Vector3(-16, WALL, 0), "w": 2.6, "top": "wall_w1", "stairs": true},
	{"from": Vector3(10.5, 0, 0), "to": Vector3(16, WALL, 0), "w": 2.6, "top": "wall_e1", "stairs": true},
	# 구역 지붕으로
	{"from": Vector3(-25.5, 0, -3.0), "to": Vector3(-25.5, 3.5, -8.5), "w": 2.6, "top": "sk_hall", "stairs": true},
	{"from": Vector3(30, 0, -5.0), "to": Vector3(30, 3.0, -10.5), "w": 2.6, "top": "aim_house", "stairs": true},
	{"from": Vector3(-28, 0, 20.5), "to": Vector3(-28, 3.0, 15), "w": 2.6, "top": "dm_hall", "stairs": true},
	{"from": Vector3(-8, 0, 31), "to": Vector3(-13, 2.0, 31), "w": 2.4, "top": "dm_stand", "stairs": false},
	{"from": Vector3(34, 0, 19.5), "to": Vector3(34, 3.0, 14), "w": 2.6, "top": "sp_bal", "stairs": true},
]

const LIFTS := [
	{"c": Vector2(-3.55, 0), "top": TOWER, "reach": "tower_c", "start": "bottom"},
]

## 감시탑에서 네 구역 지붕으로, 기술 연습장 기둥에서 오두막 지붕으로
const ZIPLINES := [
	{"id": "zip_nw", "a": Vector3(-1.3, TOWER + 2.45, -1.3), "b": Vector3(-25.0, 3.5 + 2.3, -10.0), "from": "tower_c", "to": "sk_hall"},
	{"id": "zip_ne", "a": Vector3(1.3, TOWER + 2.45, -1.3), "b": Vector3(29.5, 3.0 + 2.3, -12.0), "from": "tower_c", "to": "aim_house"},
	{"id": "zip_sw", "a": Vector3(-1.3, TOWER + 2.45, 1.3), "b": Vector3(-26.5, 3.0 + 2.3, 11.5), "from": "tower_c", "to": "dm_hall"},
	{"id": "zip_se", "a": Vector3(1.3, TOWER + 2.45, 1.3), "b": Vector3(34.0, 3.0 + 2.3, 10.0), "from": "tower_c", "to": "sp_bal"},
	{"id": "zip_sk", "a": Vector3(-18.6, 5.0 + 2.45, -26.4), "b": Vector3(-25.2, 3.5 + 2.3, -15.0), "from": "sk_spire", "to": "sk_hall"},
]

const JUMP_LINKS := [["sk_s1", "sk_s2"], ["sk_s2", "sk_f1"], ["sk_f1", "sk_f2"], ["sk_f2", "sk_spire"]]
const TOP_LINKS := [["wall_n1", "gate_n"], ["gate_n", "wall_n2"], ["wall_s1", "gate_s"], ["gate_s", "wall_s2"],
	["wall_w1", "gate_w"], ["gate_w", "wall_w2"], ["wall_e1", "gate_e"], ["gate_e", "wall_e2"]]

const PADS := [
	{"id": "pad_sk", "c": Vector2(-34, -25), "to": Vector3(-28, 3.5 + 3.5, -13), "apex": 10.0, "area": "sk_top"},
	{"id": "pad_aim", "c": Vector2(35, -35), "to": Vector3(29, 6.0, -30), "apex": 9.0, "area": "aim_p1"},
]

const SAFE_SPOTS := [Vector3(0, 0.1, 7), Vector3(6, 0.1, 6), Vector3(-6, 0.1, 6), Vector3(0, 0.1, -7)]

## Arena.LAYOUTS 에 넣는 한 벌
const LAYOUT := {"name": "P 협곡 훈련장", "blocks": BLOCKS, "ramps": RAMPS, "lifts": LIFTS, "ziplines": ZIPLINES,
	"jump_links": JUMP_LINKS, "top_links": TOP_LINKS, "pads": PADS, "safe_spots": SAFE_SPOTS,
	"half": HALF, "rings": RINGS}


# ---------------- 풍경: 붉은 사암 협곡 ----------------
## 경기장은 협곡 한가운데 솟은 붉은 바위 탁자(메사) 꼭대기에 있다. 아래로는 모래빛 골짜기와 굽이도는 강,
## 둘레에는 층층 줄무늬가 진 메사와 바위 아치, 바위 기둥. 하늘에는 매가 맴돌고 연이 바람에 떠 있다.
const CANYON_Y := -40.0


static func build_backdrop(a: Arena) -> void:
	var sand := LowPoly.mat(Color(0.90, 0.72, 0.52), 0.95)
	var red := LowPoly.mat(Color(0.74, 0.38, 0.26), 0.95)
	var red2 := LowPoly.mat(Color(0.62, 0.30, 0.22), 0.95)
	RenderStyle.surface(red, "rock", 9.0)
	RenderStyle.surface(red2, "rock", 9.0)
	var cream := LowPoly.mat(Color(0.95, 0.84, 0.68), 0.95)
	var sage := LowPoly.mat(Color(0.52, 0.60, 0.36), 0.95)
	var water := LowPoly.mat(Color(0.30, 0.62, 0.66), 0.15, 0.1)
	var root := Node3D.new()
	root.name = "Canyon"
	a.add_child(root)
	# 골짜기 바닥과 강
	var ground := LowPoly.part(root, LowPoly.box(Vector3(420, 1, 420)), sand, Vector3(0, CANYON_Y - 0.5, 0))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 7:
		var z := -150.0 + k * 50.0
		var x := sin(k * 0.9) * 22.0 + 70.0
		var seg := LowPoly.part(root, LowPoly.box(Vector3(14, 0.1, 54)), water, Vector3(x, CANYON_Y + 0.05, z), Vector3(0, sin(k * 0.9 + 0.5) * 22.0, 0))
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 우리 메사: 경기장 밑을 받치는 붉은 바위 (줄무늬 층)
	var top_r := HALF * 1.05
	for k in 4:
		var y0 := -2.4 - k * 9.5
		var r0 := top_r - k * 2.2
		var m: Material = red if k % 2 == 0 else cream
		var layer := LowPoly.part(root, LowPoly.cyl(r0, r0 - 2.0, 9.5, 10, 2), m, Vector3(0, y0 - 4.75, 0), Vector3(0, k * 9, 0), 0.9, 70 + k)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 둘레의 다른 메사 (층층 줄무늬)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 11:
		var ang := TAU * i / 11.0 + rng.randf_range(-0.15, 0.15)
		var dist := rng.randf_range(95.0, 150.0)
		var base := Vector3(cos(ang) * dist, CANYON_Y, sin(ang) * dist)
		var w := rng.randf_range(10.0, 22.0)
		var h := rng.randf_range(30.0, 58.0)
		var layers := 3 + i % 3
		for k in layers:
			var lh := h / layers
			var r := w - k * w * 0.08
			var m2: Material = [red, cream, red2][(k + i) % 3]
			var piece := LowPoly.part(root, LowPoly.cyl(r * 0.94, r, lh, 8, 1), m2, base + Vector3(0, lh * (k + 0.5), 0), Vector3(0, i * 23 + k * 7, 0), 1.2, i * 10 + k)
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap := LowPoly.part(root, LowPoly.cyl(w * 0.72, w * 0.76, 1.0, 8), sage, base + Vector3(0, h + 0.4, 0), Vector3.ZERO, 0.5, i + 200)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 바위 아치 두 개와 가느다란 바위 기둥들
	for s in [-1.0, 1.0]:
		var c := Vector3(s * 78.0, CANYON_Y, s * -64.0)
		var yaw := 40.0 if s > 0 else -25.0
		var arch := Node3D.new()
		arch.position = c
		arch.rotation_degrees.y = yaw
		root.add_child(arch)
		for side in [-1.0, 1.0]:
			LowPoly.part(arch, LowPoly.cyl(4.0, 5.5, 46.0, 7, 3), red, Vector3(side * 13.0, 23.0, 0), Vector3.ZERO, 0.8, int(side * 5 + s * 3))
		LowPoly.part(arch, LowPoly.box(Vector3(34.0, 6.0, 8.0)), red2, Vector3(0, 47.0, 0), Vector3(0, 0, 0), 0.9, int(s * 11))
		LowPoly.part(arch, LowPoly.box(Vector3(30.0, 1.4, 7.0)), cream, Vector3(0, 50.6, 0), Vector3.ZERO, 0.4, int(s * 13))
		_no_shadow(arch)
	for i in 9:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(58.0, 88.0)
		var h := rng.randf_range(26.0, 44.0)
		var p := Vector3(cos(ang) * dist, CANYON_Y + h * 0.5, sin(ang) * dist)
		var sp := LowPoly.part(root, LowPoly.cyl(rng.randf_range(1.6, 2.6), rng.randf_range(3.0, 4.5), h, 6, 3), red if i % 2 == 0 else red2, p, Vector3.ZERO, 0.6, i + 300)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 골짜기 바닥의 덤불·바위·마른 나무 (Nature 모델, 한 번에 그린다)
	var flora := Nature.Batch.new(root, {"leaves": (sage as StandardMaterial3D).albedo_color, "rock": (red2 as StandardMaterial3D).albedo_color.lightened(0.1)})
	for i in 72:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(50.0, 170.0)
		var p := Vector3(cos(ang) * dist, CANYON_Y, sin(ang) * dist)
		if i % 4 == 3:
			flora.add(Arena.ROCKS[i % Arena.ROCKS.size()], p, rng.randf() * TAU, rng.randf_range(3.5, 7.0))
		else:
			flora.add(Arena.BUSHES[i % 3], p, rng.randf() * TAU, rng.randf_range(3.0, 5.5), rng.randf_range(0.9, 1.05))
	flora.done()
	LowPoly.merge_static(root)


## 하늘: 협곡 위를 천천히 맴도는 매와, 훈련장 깃발 색의 큰 연 (충돌 없음)
static func build_sky_life(a: Arena) -> void:
	var M: Dictionary = a._mats
	var brown := LowPoly.mat(Color(0.36, 0.26, 0.20), 0.9)
	var cream := LowPoly.mat(Color(0.95, 0.90, 0.80), 0.9)
	for i in 4:
		var orbit := Node3D.new()
		orbit.rotation.y = i * 1.7
		orbit.position.y = 22.0 + i * 6.0
		a.add_child(orbit)
		var bird := Node3D.new()
		bird.position = Vector3(48.0 + i * 9.0, 0, 0)
		orbit.add_child(bird)
		LowPoly.part(bird, LowPoly.box(Vector3(0.5, 0.35, 1.4)), brown, Vector3.ZERO)
		for s in [-1.0, 1.0]:
			LowPoly.part(bird, LowPoly.prism(Vector3(2.4, 0.08, 1.0)), brown, Vector3(s * 1.3, 0.05, 0.1), Vector3(0, 0, s * 8.0))
		LowPoly.part(bird, LowPoly.prism(Vector3(0.7, 0.06, 0.6)), cream, Vector3(0, 0.02, 0.85))
		var dir := 1.0 if i % 2 == 0 else -1.0
		var period := 40.0 + i * 9.0
		var spin := a.create_tween().set_loops()
		spin.tween_property(orbit, "rotation:y", orbit.rotation.y + TAU * dir, period)
		spin.tween_callback(func(): orbit.rotation.y -= TAU * dir)
		bird.rotation_degrees = Vector3(0, 0 if dir > 0 else 180, -14.0 * dir)
	# 연: 바깥 깃대 너머 하늘에 떠서 흔들린다 (줄은 경기장 밖 아래로)
	var cols: Array = [M.coral, M.teal, M.gold]
	for i in 3:
		var kite := Node3D.new()
		var ang := TAU * i / 3.0 + 0.6
		kite.position = Vector3(cos(ang) * 58.0, 26.0 + i * 4.0, sin(ang) * 58.0)
		kite.rotation.y = -ang + PI * 0.5
		a.add_child(kite)
		LowPoly.part(kite, LowPoly.box(Vector3(3.0, 3.0, 0.08)), cols[i], Vector3.ZERO, Vector3(0, 0, 45))
		LowPoly.part(kite, LowPoly.box(Vector3(0.12, 4.2, 0.1)), cream, Vector3(0, 0, 0.06))
		LowPoly.part(kite, LowPoly.box(Vector3(4.2, 0.12, 0.1)), cream, Vector3(0, 0, 0.06))
		for k in 4:
			LowPoly.part(kite, LowPoly.box(Vector3(0.5, 0.3, 0.05)), cols[(i + k + 1) % 3], Vector3(0, -2.6 - k * 0.9, 0), Vector3(0, 0, 20 * (k % 2 * 2 - 1)))
		_no_shadow(kite)
		var sway := a.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(kite, "rotation:z", 0.18, 2.6 + i * 0.4)
		sway.tween_property(kite, "rotation:z", -0.18, 2.6 + i * 0.4)


static func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)
