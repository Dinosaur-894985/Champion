class_name ArenaDeco
extends RefCounted
## 경기장 구조물(밟고 뛰는 것들)의 모양: 배치마다 다른 세 가지 모양.
##   a 고대 유적 : 하늘 경기장은 흰 돌과 놋쇠, 노을 정원은 붉은 옻칠 나무와 석등
##   b 미래 경기장: 하얀 매끈한 판, 어두운 금속, 빛나는 줄
##   c 노을 숲   : 이끼 낀 바위, 나무 뿌리와 덩굴 (garden 테마에서는 ForestKit 블렌더 조각: 고목 밑동·옛 돌 회랑·육각 비석)
## 충돌 상자는 Arena 가 따로 만든다. 여기서는 보이는 모양만, 충돌 상자 안팎으로 크게 벗어나지 않게 만든다.
## 밟는 윗면은 충돌 윗면과 같은 높이 (장식 판은 LIFT 만큼 띄워 깜빡이지 않게).
## M: Arena._mats (재질 + "deco" 모양 이름 + "theme" 경기장 이름)

const LIFT := 0.025


static func _p(p: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO, jitter := 0.0, seed_v := 0) -> MeshInstance3D:
	return LowPoly.part(p, mesh, m, pos, rot, jitter, seed_v)


static func _box(p: Node3D, size: Vector3, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _p(p, LowPoly.box(size), m, pos, rot)


## 구조물 옆면 네 곳: [바깥 방향, 옆 방향, 그 면까지 거리, 옆으로 반 너비]
static func _faces(size: Vector3) -> Array:
	var out := []
	for f in 4:
		var d := Vector3(cos(f * PI * 0.5), 0, sin(f * PI * 0.5)).snapped(Vector3.ONE * 0.001)
		var along := Vector3(-d.z, 0, d.x)
		var half := size.x * 0.5 if f % 2 == 0 else size.z * 0.5
		var span := size.z * 0.5 if f % 2 == 0 else size.x * 0.5
		out.append([d, along, half, span])
	return out


static func _garden(M: Dictionary) -> bool:
	return str(M.get("theme", "sky")) in ["garden", "snow"]   # 사원 모양 (붉은 옻칠 나무, 석등)


# ---------------- 손잡이 (벽 타기 표시) ----------------

## 벽을 탈 수 있다는 표시: a 놋쇠 고리/나무 못, b 빛나는 손잡이, c 덩굴과 튀어나온 돌
static func holds(p: Node3D, center: Vector3, size: Vector3, from_y: float, rows: int, M: Dictionary) -> void:
	var deco: String = M.get("deco", "a")
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		var along: Vector3 = fc[1]
		var half: float = fc[2]
		var span: float = fc[3]
		if deco == "c":
			# 덩굴 두 줄기가 벽을 타고 내려온다 + 잎
			for j in 2:
				var off := (j - 0.5) * 0.8
				var top_y := from_y + rows * 1.0 + 0.3
				var base := Vector3(center.x, 0, center.z) + d * (half + 0.04) + along * off
				var vine := _p(p, LowPoly.cyl(0.035, 0.05, top_y - from_y + 0.6, 6), M.bark, base + Vector3.UP * ((top_y + from_y) * 0.5 - 0.3))
				for k in rows + 1:
					var lp := base + Vector3.UP * (from_y + k * 1.0 + j * 0.4) + along * (0.12 if k % 2 == 0 else -0.12)
					_p(p, LowPoly.sphere(0.14, 6, 4), M.moss, lp + d * 0.04, Vector3(0, 0, 0), 0.04, k * 5 + j)
			continue
		var tidy := str(M.get("theme", "")) == "sky" and deco == "a"
		for k in rows:
			for j in 2:
				var off := (j - 0.5) * 0.7 + (0.25 if k % 2 == 0 else -0.25)
				var yy := from_y + k * 1.0 + j * 0.45
				if tidy:
					# 하늘 신전: 면 가운데 한 줄로 가지런히 (사다리처럼) — 흩어 놓으면 아무렇게나 붙인 것처럼 보인다
					off = 0.0
					yy = from_y + k * 1.0 + j * 0.5
				var pos := Vector3(center.x, yy, center.z) + d * (half + 0.03) + along * off
				var yaw := rad_to_deg(atan2(d.x, d.z))
				match deco:
					"b":
						_box(p, Vector3(0.2, 0.2, 0.05), M.metal, pos, Vector3(0, yaw, 0))
						_box(p, Vector3(0.1, 0.1, 0.03), M.tech_glow, pos + d * 0.03, Vector3(0, yaw, 0))
					_:
						if _garden(M):
							_p(p, LowPoly.cyl(0.05, 0.06, 0.16, 6), M.wood_dark, pos + d * 0.04, Vector3(90, yaw, 0))
							_p(p, LowPoly.cyl(0.065, 0.065, 0.03, 8), M.gold, pos + d * 0.12, Vector3(90, yaw, 0))
						elif str(M.get("theme", "")) == "sky":
							# 하늘 유적: 벽돌을 조금 내밀어 깎은 손발 디딤 (벽과 같은 돌, 아래 그늘 홈)
							_soft(p, _rot(Vector3(0.34, 0.1, 0.13), d), 0.03, M.stone2, pos + d * 0.035)
							_box(p, _rot(Vector3(0.3, 0.035, 0.05), d), M.carve, pos + d * 0.01 + Vector3.DOWN * 0.065)
						else:
							_p(p, LowPoly.cyl(0.03, 0.03, 0.26, 6), M.brass, pos + d * 0.05, Vector3(0, yaw, 90))
							for s in [-1.0, 1.0]:
								_box(p, Vector3(0.04, 0.04, 0.08), M.brass, pos + along * s * 0.12, Vector3(0, yaw, 0))


# ---------------- 큰 기둥 (가운데 네 기둥, 탑, 바위 기둥) ----------------

static func pillar(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	match str(M.get("deco", "a")):
		"b":
			if HarborKit.ok(M) and HarborKit.pillar(p, center, size, M):   # 짐 캡슐 탑 (scripts/arena/harbor_kit.gd)
				holds(p, center, size, bottom + 0.8, maxi(1, int(size.y) - 1), M)
				return
			# 하얀 판 기둥: 아래 어두운 받침, 판 사이 홈, 네 모서리 빛 줄, 꼭대기 빛 테두리
			_box(p, Vector3(size.x - 0.06, size.y, size.z - 0.06), M.white, center)
			_box(p, Vector3(size.x + 0.24, 0.6, size.z + 0.24), M.metal, c0 + Vector3.UP * (bottom + 0.3))
			_box(p, Vector3(size.x + 0.26, 0.05, size.z + 0.26), M.tech_glow, c0 + Vector3.UP * (bottom + 0.62))
			# 판 사이 세로 홈 (면마다 둘) + 가운데 한 줄 가로 띠
			for fc in _faces(size):
				for s in [-1.0, 1.0]:
					_box(p, Vector3(0.05, size.y - 1.4, 0.05), M.metal,
							c0 + fc[0] * (fc[2] - 0.02) + fc[1] * s * fc[3] * 0.34 + Vector3.UP * ((bottom + top) * 0.5 + 0.1))
			_box(p, Vector3(size.x + 0.02, 0.22, size.z + 0.02), M.metal, c0 + Vector3.UP * (bottom + size.y * 0.55))
			_box(p, Vector3(size.x + 0.04, 0.04, size.z + 0.04), M.tech_glow, c0 + Vector3.UP * (bottom + size.y * 0.55))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_box(p, Vector3(0.12, size.y - 1.0, 0.12), M.tech_glow,
							c0 + Vector3(sx * (size.x * 0.5 - 0.02), (bottom + top) * 0.5 + 0.2, sz * (size.z * 0.5 - 0.02)))
			_box(p, Vector3(size.x + 0.16, 0.3, size.z + 0.16), M.metal, c0 + Vector3.UP * (top - 0.15 + LIFT))
			for s in [-1.0, 1.0]:
				_box(p, Vector3(size.x + 0.18, 0.05, 0.08), M.tech_glow, c0 + Vector3(0, top - 0.12 + LIFT, s * (size.z * 0.5 + 0.06)))
				_box(p, Vector3(0.08, 0.05, size.z + 0.18), M.tech_glow, c0 + Vector3(s * (size.x * 0.5 + 0.06), top - 0.12 + LIFT, 0))
			_p(p, LowPoly.cyl(0.55, 0.55, 0.03, 20), M.tech_glow, c0 + Vector3.UP * (top + LIFT * 2.0))
			_p(p, LowPoly.cyl(0.45, 0.45, 0.04, 20), M.metal, c0 + Vector3.UP * (top + LIFT * 2.4))
		"c":
			if ForestKit.ok(M):
				ForestKit.pillar(p, center, size, M)   # 고목 밑동 (scripts/arena/forest_kit.gd). 나무껍질 골이 손잡이를 대신한다
				return
			# 이끼 낀 바위 기둥: 울퉁불퉁한 바위, 아래 수정 무리, 꼭대기 풀
			_p(p, LowPoly.box(Vector3(size.x, size.y, size.z)), M.rock, center, Vector3.ZERO, 0.1, int(center.x * 3 + center.z))
			# 층층이 튀어나온 바위 턱
			for k in 3:
				var ky := bottom + 1.4 + k * 1.3
				var kd: Array = _faces(size)[(k + int(absf(center.x))) % 4]
				_p(p, LowPoly.box(Vector3(0.9, 0.4, 0.9)), M.rock2, c0 + kd[0] * (kd[2] - 0.15) + kd[1] * (0.3 - k * 0.3) + Vector3.UP * ky, Vector3(0, k * 25, 0), 0.08, k + 70)
			_p(p, LowPoly.box(Vector3(size.x + 0.5, 1.2, size.z + 0.5)), M.rock2, c0 + Vector3.UP * (bottom + 0.5), Vector3(0, 12, 0), 0.12, int(center.z * 5))
			_p(p, LowPoly.box(Vector3(size.x + 0.08, 0.2, size.z + 0.08)), M.moss, c0 + Vector3.UP * (top - 0.1 + LIFT), Vector3.ZERO, 0.03, 4)
			_crystals(p, c0, size, M, int(absf(center.x * 7 + center.z * 3)))
			for k in 5:
				var a := TAU * k / 5.0 + center.x
				_p(p, LowPoly.sphere(0.2, 6, 4), M.moss, c0 + Vector3(cos(a) * size.x * 0.52, top - 0.25, sin(a) * size.z * 0.52), Vector3.ZERO, 0.05, k)
		_:
			if _garden(M):
				_pillar_wood(p, center, size, M)
			else:
				_pillar_stone(p, center, size, M)
	holds(p, center, size, bottom + 0.8, maxi(1, int(size.y) - 1), M)


## 면 방향 d 에 맞게 돌린 크기 (x 가 면을 따라)
static func _rot(v: Vector3, d: Vector3) -> Vector3:
	return v if absf(d.z) > 0.5 else Vector3(v.z, v.y, v.x)


## 모서리를 크게 둥글린 상자 (기둥·건물이 사각 상자처럼 보이지 않게). r: 모서리 반지름
static func _soft(p: Node3D, size: Vector3, r: float, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = LowPoly.rounded_box(size, r, 2 if r >= 0.15 else 1)   # 작은 홈은 비스듬히 깎기만 (삼각형 아끼기)
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi


## A 하늘: 흰 돌 기둥. 모서리를 둥글게 깎은 기둥몸, 면마다 세로 홈,
## 아래는 층층이 넓어지는 받침(주춧돌), 위는 바깥으로 벌어지는 기둥머리, 놋쇠 띠, 꼭대기 청록 원판.
## 충돌은 네모 상자 그대로라 벽 타기·밟기는 같다 (둥근 모서리는 0.15m 안쪽).
static func _pillar_stone(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	if RuinKit.ok(M) and RuinKit.pillar(p, center, size, M):   # 블렌더 조각 기둥 (scripts/arena/ruin_kit.gd)
		return
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	var w := minf(size.x, size.z)
	var r := w * 0.24
	_soft(p, Vector3(size.x - 0.08, size.y - 1.4, size.z - 0.08), r, M.stone, center + Vector3.UP * 0.1)
	# 주춧돌: 세 층 (아래가 가장 넓고 둥글다)
	_soft(p, Vector3(size.x + 0.42, 0.3, size.z + 0.42), r + 0.2, M.stone2, c0 + Vector3.UP * (bottom + 0.15))
	_soft(p, Vector3(size.x + 0.24, 0.26, size.z + 0.24), r + 0.12, M.stone, c0 + Vector3.UP * (bottom + 0.42))
	_soft(p, Vector3(size.x + 0.08, 0.16, size.z + 0.08), r + 0.04, M.brass, c0 + Vector3.UP * (bottom + 0.62))
	# 세로 홈: 둥근 모서리를 피해 평평한 면 안에만
	for fc in _faces(size):
		var d: Vector3 = fc[0]
		var along: Vector3 = fc[1]
		var half: float = fc[2]
		var flat: float = maxf(fc[3] - r - 0.05, 0.2)
		for k in 3:
			var off := (k - 1) * flat * 0.62
			_soft(p, Vector3(0.12, size.y - 2.2, 0.12), 0.05, M.carve,
					c0 + d * (half - 0.06) + along * off + Vector3.UP * (bottom + 0.8 + (size.y - 2.2) * 0.5))
	_soft(p, Vector3(size.x - 0.02, 0.18, size.z - 0.02), r + 0.03, M.brass, c0 + Vector3.UP * (bottom + size.y * 0.4))
	# 기둥머리: 목 띠 → 바깥으로 벌어지는 두 층 → 넓적한 머리 돌 (밟는 윗면)
	_soft(p, Vector3(size.x + 0.02, 0.14, size.z + 0.02), r + 0.02, M.brass, c0 + Vector3.UP * (top - 0.95))
	_soft(p, Vector3(size.x + 0.12, 0.26, size.z + 0.12), r + 0.07, M.stone2, c0 + Vector3.UP * (top - 0.75))
	_soft(p, Vector3(size.x + 0.26, 0.24, size.z + 0.26), r + 0.13, M.stone, c0 + Vector3.UP * (top - 0.52))
	_soft(p, Vector3(size.x + 0.36, 0.34, size.z + 0.36), r + 0.18, M.stone, c0 + Vector3.UP * (top - 0.17 + LIFT))
	_soft(p, Vector3(size.x + 0.38, 0.06, size.z + 0.38), r + 0.19, M.brass, c0 + Vector3.UP * (top - 0.36 + LIFT))
	_p(p, LowPoly.cyl(0.6, 0.6, 0.03, 24), M.teal, c0 + Vector3.UP * (top + LIFT * 2.0))
	_p(p, LowPoly.cyl(0.66, 0.66, 0.02, 24), M.brass, c0 + Vector3.UP * (top + LIFT * 1.4))


## A 정원: 붉은 옻칠 나무 기둥, 모서리 검은 기둥, 돌 주춧돌, 매달린 등
static func _pillar_wood(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	_box(p, Vector3(size.x - 0.2, size.y, size.z - 0.2), M.lacquer, center)
	_box(p, Vector3(size.x + 0.3, 0.6, size.z + 0.3), M.stone2, c0 + Vector3.UP * (bottom + 0.3))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(p, Vector3(0.28, size.y - 0.3, 0.28), M.wood_dark, c0 + Vector3(sx * (size.x * 0.5 - 0.12), center.y + 0.15, sz * (size.z * 0.5 - 0.12)))
	# 가로 들보 두 줄
	for y in [size.y * 0.45, size.y - 0.5]:
		_box(p, Vector3(size.x + 0.08, 0.16, size.z + 0.08), M.wood_dark, c0 + Vector3.UP * (bottom + y))
	# 꼭대기: 나무 마루 + 금 모서리
	_box(p, Vector3(size.x + 0.2, 0.3, size.z + 0.2), M.wood_dark, c0 + Vector3.UP * (top - 0.15 + LIFT))
	for k in 5:
		_box(p, Vector3(size.x - 0.1, 0.02, (size.z - 0.1) / 5.0 - 0.04), M.wood if k % 2 == 0 else M.wood_dark,
				c0 + Vector3(0, top + LIFT * 2.0, -size.z * 0.5 + 0.05 + (k + 0.5) * (size.z - 0.1) / 5.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(p, Vector3(0.22, 0.08, 0.22), M.gold, c0 + Vector3(sx * (size.x * 0.5 + 0.02), top - 0.02, sz * (size.z * 0.5 + 0.02)))
	# 들보에 매단 작은 등 (두 면)
	for s in [-1.0, 1.0]:
		var lp := c0 + Vector3(s * (size.x * 0.5 + 0.22), bottom + size.y - 0.95, 0)
		_lantern(p, lp, M, 0.7)


## 작은 종이 등: 빛나는 몸통 + 나무 뚜껑 (sc 크기)
static func _lantern(p: Node3D, pos: Vector3, M: Dictionary, sc := 1.0) -> void:
	_p(p, LowPoly.cyl(0.13 * sc, 0.13 * sc, 0.26 * sc, 10), M.glow, pos)
	_p(p, LowPoly.cyl(0.06 * sc, 0.16 * sc, 0.06 * sc, 10), M.wood_dark, pos + Vector3.UP * 0.16 * sc)
	_p(p, LowPoly.cyl(0.14 * sc, 0.1 * sc, 0.04 * sc, 10), M.wood_dark, pos - Vector3.UP * 0.15 * sc)


## 바닥에서 솟은 수정 무리 (구조물 모서리)
static func _crystals(p: Node3D, c0: Vector3, size: Vector3, M: Dictionary, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var sz := 1.0 if (seed_v + k) % 2 == 0 else -1.0
		var base := c0 + Vector3(sx * (size.x * 0.5 + 0.15), 0, sz * (size.z * 0.5 + 0.15))
		for j in 3:
			var h := rng.randf_range(0.5, 1.2) * (1.0 if j == 0 else 0.65)
			var tilt := Vector3(rng.randf_range(-22, 22), rng.randf_range(0, 360), rng.randf_range(-22, 22))
			_p(p, LowPoly.cyl(0.0, rng.randf_range(0.1, 0.18), h, 5), M.crystal,
					base + Vector3(rng.randf_range(-0.2, 0.2), h * 0.42, rng.randf_range(-0.2, 0.2)), tilt, 0.01, seed_v + j)


# ---------------- 떠 있는 다리 ----------------

static func bridge(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var top := center.y + size.y * 0.5
	var bottom := center.y - size.y * 0.5
	var lx := size.x >= size.z
	var long_ax := Vector3.RIGHT if lx else Vector3.BACK
	var short_ax := Vector3.BACK if lx else Vector3.RIGHT
	var long_len := size.x if lx else size.z
	var short_len := size.z if lx else size.x
	var c0 := Vector3(center.x, 0, center.z)
	var ax := func(v: Vector3) -> Vector3: return v if lx else Vector3(v.z, v.y, v.x)
	match str(M.get("deco", "a")):
		"b":
			# 하얀 판 + 양쪽 빛 줄 + 밑의 어두운 뼈대와 떠 있게 하는 빛 원판
			_box(p, size, M.white, center)
			for s in [-1.0, 1.0]:
				_box(p, ax.call(Vector3(long_len, 0.06, 0.1)), M.tech_glow, c0 + short_ax * s * (short_len * 0.5 - 0.05) + Vector3.UP * (top + 0.005))
				_box(p, ax.call(Vector3(long_len + 0.04, 0.2, 0.06)), M.metal, c0 + short_ax * s * (short_len * 0.5 + 0.02) + Vector3.UP * (top - 0.12))
			_box(p, ax.call(Vector3(long_len - 0.6, 0.25, short_len * 0.5)), M.metal, c0 + Vector3.UP * (bottom - 0.12))
			for k in [-1, 0, 1]:
				var q: Vector3 = c0 + long_ax * (k * long_len * 0.32) + Vector3.UP * (bottom - 0.26)
				_p(p, LowPoly.cyl(0.36, 0.42, 0.08, 18), M.metal, q)
				_p(p, LowPoly.cyl(0.28, 0.28, 0.04, 18), M.tech_glow, q + Vector3.DOWN * 0.05)
		"c":
			if ForestKit.ok(M):
				ForestKit.bridge(p, center, size, M)   # 윗면을 깎은 쓰러진 통나무
				return
			# 통나무 다리: 굵은 통나무, 윗면 이끼 띠, 아래로 늘어진 덩굴
			# 둥근 통나무의 윗면을 평평하게 깎아 걷는 판을 만든 모양 (판 높이 = 밟는 높이)
			var r := short_len * 0.5 + 0.02
			var cy := top - r * 0.82
			var rot := Vector3(0, 0, 90) if lx else Vector3(90, 0, 0)
			_p(p, LowPoly.cyl(r, r, long_len, 16), M.bark, c0 + Vector3.UP * cy, rot)
			# 나무껍질 골 (길게 난 줄)
			for k in 9:
				var a := PI * (0.15 + k * 0.1) + PI
				var off := short_ax * cos(a) * (r + 0.01) + Vector3.UP * sin(a) * (r + 0.01)
				_box(p, ax.call(Vector3(long_len - 0.3 - float(k % 3) * 0.6, 0.07, 0.07)), M.wood_dark, c0 + Vector3.UP * cy + off)
			for e in [-1.0, 1.0]:
				_p(p, LowPoly.cyl(r - 0.06, r - 0.06, 0.04, 16), M.wood, c0 + long_ax * e * (long_len * 0.5 + 0.01) + Vector3.UP * cy, rot)
				_p(p, LowPoly.cyl(r * 0.5, r * 0.5, 0.045, 12), M.wood2, c0 + long_ax * e * (long_len * 0.5 + 0.012) + Vector3.UP * cy, rot)
			_box(p, ax.call(Vector3(long_len - 0.1, 0.08, short_len - 0.1)), M.wood, c0 + Vector3.UP * (top - 0.04 + LIFT))
			_p(p, LowPoly.box(ax.call(Vector3(long_len * 0.45, 0.06, short_len * 0.5))), M.moss, c0 + long_ax * long_len * 0.18 + Vector3.UP * (top + 0.01 + LIFT), Vector3.ZERO, 0.02, 3)
			# 가지 그루터기
			for k in 2:
				_p(p, LowPoly.cyl(0.1, 0.14, 0.45, 7), M.bark, c0 + long_ax * ((k - 0.5) * long_len * 0.45) + short_ax * (0.9 if k == 0 else -0.9) * r + Vector3.UP * (cy - 0.1),
						Vector3(0, 0, 70) if not lx else Vector3(70 * (1 if k == 0 else -1), 0, 0))
			for k in 6:
				var t := (k + 0.5) / 6.0 - 0.5
				var len := 0.6 + float((k * 7) % 5) * 0.18
				var vp := c0 + long_ax * (t * long_len * 0.9) + short_ax * ((k % 2) - 0.5) * short_len * 0.6
				var v := _p(p, LowPoly.cyl(0.025, 0.03, len, 5), M.leaf_dark, vp + Vector3.UP * (cy - r * 0.6 - len * 0.5))
				v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_p(p, LowPoly.sphere(0.09, 6, 4), M.moss, vp + Vector3.UP * (cy - r * 0.6 - len), Vector3.ZERO, 0.03, k)
		_:
			if _garden(M):
				# 나무 다리: 가로 널판, 붉은 옆 들보, 밑에 매단 등
				_box(p, size - Vector3(0.0, 0.1, 0.0), M.wood_dark, center - Vector3.UP * 0.05)
				var n := int(long_len / 0.5)
				for k in n:
					_box(p, ax.call(Vector3(0.44, 0.06, short_len - 0.2)), M.wood if k % 2 == 0 else M.wood2,
							c0 + long_ax * (-long_len * 0.5 + (k + 0.5) * long_len / n) + Vector3.UP * (top - 0.03 + LIFT))
				for s in [-1.0, 1.0]:
					_box(p, ax.call(Vector3(long_len + 0.1, 0.3, 0.14)), M.lacquer, c0 + short_ax * s * (short_len * 0.5 + 0.02) + Vector3.UP * (top - 0.2))
				for k in [-1, 1]:
					_lantern(p, c0 + long_ax * (k * long_len * 0.3) + Vector3.UP * (bottom - 0.45), M, 1.1)
					_box(p, Vector3(0.02, 0.3, 0.02), M.wood_dark, c0 + long_ax * (k * long_len * 0.3) + Vector3.UP * (bottom - 0.15))
			else:
				# 돌다리: 놋쇠 가장자리, 아래 아치 돌, 늘어진 깃발
				_box(p, size, M.stone, center)
				for s in [-1.0, 1.0]:
					_box(p, ax.call(Vector3(long_len, 0.06, 0.16)), M.brass, c0 + short_ax * s * (short_len * 0.5 - 0.08) + Vector3.UP * (top + 0.02))
				if RuinKit.ok(M):
					RuinKit.bridge_arch(p, c0 + Vector3.UP * bottom, long_ax, long_len, short_len, M)
				for k in (0 if RuinKit.ok(M) else 9):
					var t := (k + 0.5) / 9.0 - 0.5
					var depth := 0.5 * (1.0 - pow(absf(t) * 2.0, 2.0)) + 0.15
					_box(p, ax.call(Vector3(long_len / 9.0 - 0.05, depth, short_len - 0.2)), M.stone2,
							c0 + long_ax * (t * long_len) + Vector3.UP * (bottom - depth * 0.5 + 0.02))
				for k in [-1, 1]:
					if RuinKit.ok(M):
						# 문장 깃발 (블렌더 조각): 다리 밑 들보에 매단다, 양쪽 같은 디자인
						RuinKit.no_shadow(RuinKit.banner(p, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 0.28), short_ax, M))
						_box(p, ax.call(Vector3(1.3, 0.08, 0.08)), M.brass, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 0.25))
						continue
					var m: Material = M.teal if k < 0 else M.coral
					var banner := _box(p, ax.call(Vector3(1.2, 1.4, 0.04)), m, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 0.95))
					banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					_p(p, LowPoly.prism(Vector3(1.2, 0.4, 0.04)), m, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 1.85), Vector3(0, 0 if lx else 90, 180))
					_box(p, ax.call(Vector3(1.3, 0.08, 0.08)), M.brass, c0 + long_ax * (k * 2.4) + Vector3.UP * (bottom - 0.25))


# ---------------- 낮은 받침, 단상 ----------------

static func plinth(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var top := center.y + size.y * 0.5
	var bottom := center.y - size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	match str(M.get("deco", "a")):
		"b":
			if HarborKit.ok(M) and HarborKit.plinth(p, center, size, M):   # 짐 썰매
				return
			_box(p, size - Vector3(0.06, 0.0, 0.06), M.white, center)
			_box(p, Vector3(size.x + 0.1, 0.25, size.z + 0.1), M.metal, c0 + Vector3.UP * (bottom + 0.125))
			_box(p, Vector3(size.x + 0.12, 0.04, size.z + 0.12), M.tech_glow, c0 + Vector3.UP * (bottom + 0.27))
			_box(p, Vector3(size.x + 0.04, 0.12, size.z + 0.04), M.metal, c0 + Vector3.UP * (top - 0.06 + LIFT))
			_box(p, Vector3(size.x - 0.5, 0.02, size.z - 0.5), M.white2, c0 + Vector3.UP * (top + LIFT * 2.0))
			for s in [-1.0, 1.0]:
				_box(p, Vector3(size.x - 0.4, 0.03, 0.06), M.tech_glow, c0 + Vector3(0, top + LIFT * 2.2, s * (size.z * 0.5 - 0.35)))
		"c":
			_p(p, LowPoly.box(size), M.rock, center, Vector3.ZERO, 0.05, int(center.x * 5))
			_p(p, LowPoly.box(Vector3(size.x + 0.05, 0.16, size.z + 0.05)), M.moss, c0 + Vector3.UP * (top - 0.07 + LIFT), Vector3.ZERO, 0.03, 7)
			_crystals(p, c0, size * 0.8, M, int(absf(center.z * 11 + 3)))
		_:
			if _garden(M):
				# 석등 받침: 돌 몸통, 네 면에 불 켜진 창
				_box(p, size - Vector3(0.1, 0.0, 0.1), M.stone2, center)
				_box(p, Vector3(size.x + 0.14, 0.2, size.z + 0.14), M.stone, c0 + Vector3.UP * (bottom + 0.1))
				_box(p, Vector3(size.x + 0.1, 0.14, size.z + 0.1), M.stone, c0 + Vector3.UP * (top - 0.07 + LIFT))
				for fc in _faces(size):
					var d: Vector3 = fc[0]
					var along: Vector3 = fc[1]
					var half: float = fc[2]
					var span: float = fc[3]
					_box(p, Vector3(0.36, 0.3, 0.36), M.glow, c0 + d * (half - 0.14) + Vector3.UP * (center.y + 0.05))
			elif RuinKit.ok(M):
				# 맹세 제단: 돌 몸통, 청회색 받침, 청동 테, 네 면에 문장판
				_box(p, size - Vector3(0.08, 0.0, 0.08), M.stone, center)
				_soft(p, Vector3(size.x + 0.16, 0.22, size.z + 0.16), 0.05, M.slate, c0 + Vector3.UP * (bottom + 0.11))
				_soft(p, Vector3(size.x + 0.1, 0.12, size.z + 0.1), 0.04, M.brass, c0 + Vector3.UP * (top - 0.06 + LIFT))
				for fc in _faces(size):
					var d: Vector3 = fc[0]
					RuinKit.medallion(p, c0 + d * (float(fc[2]) - 0.04) + Vector3.UP * (center.y + 0.04), d, M, 0.62)
				_box(p, Vector3(size.x - 0.4, 0.02, size.z - 0.4), M.slate, c0 + Vector3.UP * (top + LIFT * 2.0))
			else:
				_box(p, size - Vector3(0.08, 0.0, 0.08), M.stone, center)
				_box(p, Vector3(size.x + 0.14, 0.2, size.z + 0.14), M.stone2, c0 + Vector3.UP * (bottom + 0.1))
				_box(p, Vector3(size.x + 0.1, 0.12, size.z + 0.1), M.brass, c0 + Vector3.UP * (top - 0.06 + LIFT))
				for fc in _faces(size):
					var d: Vector3 = fc[0]
					var along: Vector3 = fc[1]
					var half: float = fc[2]
					var span: float = fc[3]
					for s in [-1.0, 1.0]:
						_box(p, Vector3(0.07, size.y * 0.5, 0.07), M.teal, c0 + d * (half - 0.02) + along * s * span * 0.6 + Vector3.UP * center.y)
				_box(p, Vector3(size.x - 0.5, 0.02, size.z - 0.5), M.teal, c0 + Vector3.UP * (top + LIFT * 2.0))


# ---------------- 밟고 오르는 단 ----------------

static func step(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, idx: int) -> void:
	var top := center.y + size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	match str(M.get("deco", "a")):
		"b":
			if HarborKit.ok(M):
				HarborKit.step(p, center, size, M, idx)   # 주황 짐 상자 쌓기
				return
			_box(p, size - Vector3(0.1, 0.0, 0.1), M.metal, center)
			var y := 0.55
			while y < size.y - 0.2:
				_box(p, Vector3(size.x - 0.04, 0.05, size.z - 0.04), M.tech_glow, c0 + Vector3.UP * y)
				y += 1.1
			_box(p, Vector3(size.x + 0.04, 0.16, size.z + 0.04), M.white, c0 + Vector3.UP * (top - 0.08 + LIFT))
			_p(p, LowPoly.cyl(0.35, 0.35, 0.02, 16), M.tech_glow, c0 + Vector3.UP * (top + LIFT * 2.0))
		"c":
			if ForestKit.ok(M):
				ForestKit.step(p, center, size, M, idx)   # 이끼 낀 돌 쌓기
				return
			# 이끼 낀 둥근 바위
			_p(p, LowPoly.box(size + Vector3(0.1, 0, 0.1)), M.rock if idx % 2 == 0 else M.rock2, center, Vector3(0, idx * 23, 0), 0.08, idx * 13 + int(center.x))
			_p(p, LowPoly.box(Vector3(size.x - 0.1, 0.14, size.z - 0.1)), M.moss, c0 + Vector3.UP * (top - 0.05 + LIFT), Vector3(0, idx * 23, 0), 0.03, idx)
		_:
			if _garden(M):
				# 겹쳐 쌓은 디딤돌 (돌 + 나무 테)
				_box(p, size - Vector3(0.1, 0.0, 0.1), M.stone2, center)
				var y := 1.1
				while y < size.y - 0.1:
					_box(p, Vector3(size.x + 0.02, 0.1, size.z + 0.02), M.wood_dark, c0 + Vector3.UP * y)
					y += 1.1
				_box(p, Vector3(size.x + 0.06, 0.12, size.z + 0.06), M.stone, c0 + Vector3.UP * (top - 0.06 + LIFT))
			else:
				# 깎은 돌 블록: 층마다 놋쇠 줄
				_box(p, size - Vector3(0.06, 0.0, 0.06), M.stone2 if idx % 2 == 0 else M.stone, center)
				var y := 1.1
				while y < size.y - 0.1:
					_box(p, Vector3(size.x + 0.02, 0.06, size.z + 0.02), M.brass, c0 + Vector3.UP * y)
					y += 1.1
				_box(p, Vector3(size.x + 0.06, 0.12, size.z + 0.06), M.stone, c0 + Vector3.UP * (top - 0.06 + LIFT))
				_box(p, Vector3(size.x - 0.6, 0.02, size.z - 0.6), M.teal, c0 + Vector3.UP * (top + LIFT * 2.0))


# ---------------- 벽 달리기 벽 ----------------

static func runwall(p: Node3D, center: Vector3, size: Vector3, M: Dictionary) -> void:
	var top := center.y + size.y * 0.5
	var thin_x := size.x <= size.z
	var n_ax := Vector3.RIGHT if thin_x else Vector3.BACK
	var l_ax := Vector3.BACK if thin_x else Vector3.RIGHT
	var half_n := (size.x if thin_x else size.z) * 0.5
	var long_len := size.z if thin_x else size.x
	var c0 := Vector3(center.x, 0, center.z)
	var chev_rot := Vector3(0, PI * 0.5, PI * 0.5) if thin_x else Vector3(0, 0, PI * 0.5)
	var deco := str(M.get("deco", "a"))
	match deco:
		"b":
			if HarborKit.ok(M):
				HarborKit.runwall(p, center, size, M)   # 유리벽
			else:
				_box(p, size - Vector3(0.04, 0.0, 0.04), M.metal, center)
				_box(p, Vector3(size.x + 0.06, 0.2, size.z + 0.06), M.white, c0 + Vector3.UP * (top - 0.1 + LIFT))
				_box(p, Vector3(size.x + 0.06, 0.3, size.z + 0.06), M.white, c0 + Vector3.UP * 0.15)
		"c":
			if ForestKit.ok(M):
				ForestKit.runwall(p, center, size, M)   # 얽힌 뿌리 벽 (달리는 방향 표시는 아래에서 그대로)
			else:
				# 대나무 울타리: 세로 대나무 + 묶은 끈
				_box(p, (size - Vector3(0.1, 0.3, 0.1)) * (l_ax.abs() + Vector3.UP) + n_ax.abs() * 0.2, M.wood_dark, center - Vector3.UP * 0.15)
				var n := int(long_len / 0.3)
				for k in n:
					for row in [-1.0, 1.0]:
						var q: Vector3 = c0 + l_ax * (-long_len * 0.5 + (k + 0.5 + row * 0.25) * long_len / n) + n_ax * row * 0.13
						var h := size.y - 0.2 + float((k * 5 + int(row + 1)) % 4) * 0.08
						_p(p, LowPoly.cyl(0.15, 0.16, h, 8), M.bamboo, q + Vector3.UP * h * 0.5)
						for y in [1.2, 2.5]:
							_p(p, LowPoly.cyl(0.165, 0.165, 0.05, 8), M.leaf_dark, q + Vector3.UP * (y + float(k % 3) * 0.15))
				for y in [1.0, 2.6]:
					_box(p, Vector3(size.x + 0.12, 0.08, size.z + 0.12), M.rope, c0 + Vector3.UP * y)
		_:
			if TempleKit.ok(M):
				TempleKit.snow_wall(p, center, size, M)   # 눈 담장 (scripts/arena/temple_kit.gd)
			elif _garden(M):
				# 나무 틀 + 종이 판 병풍
				_box(p, size - Vector3(0.12, 0.0, 0.12), M.paper, center)
				_box(p, Vector3(size.x + 0.04, 0.22, size.z + 0.04), M.wood_dark, c0 + Vector3.UP * (top - 0.11 + LIFT))
				_box(p, Vector3(size.x + 0.04, 0.3, size.z + 0.04), M.wood_dark, c0 + Vector3.UP * 0.15)
				var n := int(long_len / 1.5)
				for k in n + 1:
					var q := c0 + l_ax * (-long_len * 0.5 + k * long_len / n)
					_box(p, Vector3(size.x + 0.06, size.y, size.z + 0.06) * (n_ax.abs() + Vector3.UP) + l_ax.abs() * 0.14, M.lacquer, q + Vector3.UP * center.y)
			else:
				_box(p, size - Vector3(0.04, 0.0, 0.04), M.stone2, center)
				_box(p, Vector3(size.x + 0.08, 0.25, size.z + 0.08), M.stone, c0 + Vector3.UP * (top - 0.125 + LIFT))
				_box(p, Vector3(size.x + 0.1, 0.35, size.z + 0.1), M.stone, c0 + Vector3.UP * 0.175)
	# 달리는 방향 표시 (모든 모양 공통, 재질만 다르게)
	var chev_m: Material = M.tech_glow if deco == "b" else (M.gold if deco == "c" else (M.coral if _garden(M) else M.brass))
	for side in [-1.0, 1.0]:
		for k in range(-2, 3):
			var q: Vector3 = Vector3(center.x, 1.9, center.z) + n_ax * side * (half_n + (0.16 if deco == "c" else (0.08 if TempleKit.ok(M) else 0.02))) + l_ax * (k * 1.1)
			var chev := _p(p, LowPoly.prism(Vector3(0.6, 0.42, 0.04)), chev_m, q)
			chev.rotation = chev_rot


# ---------------- 화분 / 덤불 (낮은 엄폐물) ----------------

static func planter(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, seed_v: int) -> void:
	var bottom := center.y - size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	var pot_h := size.y - 0.4
	match str(M.get("deco", "a")):
		"b":
			if HarborKit.ok(M):
				HarborKit.planter(p, c0 + Vector3.UP * bottom, size, pot_h, M)   # 육각 화분
				bush(p, c0 + Vector3.UP * (bottom + pot_h - 0.06), size * 0.92, M, seed_v, "bush_1")
				return
			# 하얀 화분 + 빛 테 + 다듬은 둥근 나무
			_box(p, Vector3(size.x - 0.1, pot_h, size.z - 0.1), M.white, c0 + Vector3.UP * (bottom + pot_h * 0.5))
			_box(p, Vector3(size.x, 0.08, size.z), M.metal, c0 + Vector3.UP * (bottom + pot_h - 0.04))
			_box(p, Vector3(size.x + 0.02, 0.03, size.z + 0.02), M.tech_glow, c0 + Vector3.UP * (bottom + 0.2))
			bush(p, c0 + Vector3.UP * (bottom + pot_h - 0.06), size, M, seed_v, "bush_1")
		"c":
			# 이끼 바위 + 고사리 덤불 + 버섯
			if ForestKit.ok(M):
				ForestKit.moss_rock(p, c0 + Vector3.UP * bottom, size, pot_h + 0.43, M, seed_v)
			else:
				_p(p, LowPoly.box(Vector3(size.x, pot_h + 0.1, size.z)), M.rock2, c0 + Vector3.UP * (bottom + (pot_h + 0.1) * 0.5), Vector3(0, seed_v % 40, 0), 0.08, seed_v)
				_p(p, LowPoly.box(Vector3(size.x - 0.1, 0.46, size.z - 0.1)), M.moss, c0 + Vector3.UP * (bottom + pot_h + 0.2), Vector3.ZERO, 0.08, seed_v + 1)
			for k in 3:
				var a := TAU * k / 3.0 + seed_v
				var q := c0 + Vector3(cos(a) * size.x * 0.55, 0, sin(a) * size.z * 0.55)
				_p(p, LowPoly.cyl(0.03, 0.04, 0.22, 6), M.paper, q + Vector3.UP * 0.11)
				_p(p, LowPoly.cyl(0.02, 0.14, 0.08, 10), M.coral, q + Vector3.UP * 0.24)
			# 이끼 위 풀·꽃 포기 (Nature 모델)
			var moss: Color = (M.moss as StandardMaterial3D).albedo_color
			var top := bottom + pot_h + 0.43
			Nature.place(p, "grass_1", {"grass": moss.darkened(0.1)}, c0 + Vector3(size.x * 0.22, top, -size.z * 0.18), seed_v * 0.7, 1.1)
			Nature.place(p, "flowers_1", {"leaves": moss, "flowers": Color(1, 1, 1)}, c0 + Vector3(-size.x * 0.2, top, size.z * 0.2), seed_v * 1.3, 1.2)
		_:
			if _garden(M):
				# 나무 통 + 꽃나무 덤불
				_p(p, LowPoly.cyl(size.x * 0.48, size.x * 0.42, pot_h, 12), M.wood, c0 + Vector3.UP * (bottom + pot_h * 0.5))
				for y in [0.15, pot_h - 0.12]:
					_p(p, LowPoly.cyl(size.x * 0.49, size.x * 0.49, 0.06, 12), M.wood_dark, c0 + Vector3.UP * (bottom + y))
				bush(p, c0 + Vector3.UP * (bottom + pot_h - 0.06), size, M, seed_v)
			else:
				# 돌 화분 + 놋쇠 테 + 덤불
				_box(p, Vector3(size.x, pot_h, size.z), M.stone2, c0 + Vector3.UP * (bottom + pot_h * 0.5))
				_box(p, Vector3(size.x + 0.1, 0.12, size.z + 0.1), M.brass, c0 + Vector3.UP * (bottom + pot_h - 0.05))
				_box(p, Vector3(size.x + 0.08, 0.16, size.z + 0.08), M.stone, c0 + Vector3.UP * (bottom + 0.08))
				bush(p, c0 + Vector3.UP * (bottom + pot_h - 0.06), size, M, seed_v)


## 화분 위 덤불 (Nature 모델). 화분 윗면을 덮고 위로 조금만 솟게 (위에 올라서도 발이 묻히지 않게)
static func bush(p: Node3D, base: Vector3, size: Vector3, M: Dictionary, seed_v: int, model := "") -> void:
	if model == "":
		model = "bush_flowers_1" if seed_v % 2 == 0 else "bush_1"
	var m := Nature.mesh(model).get_aabb()
	var sx := (size.x - 0.06) / maxf(m.size.x, 0.1)
	var sz := (size.z - 0.06) / maxf(m.size.z, 0.1)
	var s := minf(sx, sz)
	var sy := 0.62 / maxf(m.size.y, 0.1)
	var leaf: Color = (M.leaf as StandardMaterial3D).albedo_color
	Nature.place(p, model, {"leaves": leaf, "flowers": Color(1, 1, 1)}, base, float(seed_v % 7) * 0.9, Vector3(s, sy, s))


# ---------------- 부서지는 기둥 (BreakablePillar 가 부른다: 밑동이 원점) ----------------

static func obelisk(v: Node3D, s: Vector3, M: Dictionary) -> void:
	var h := s.y
	match str(M.get("deco", "a")):
		"e":
			RailLayout.mast(v, s, M)   # 신호 기둥 (사다리가 손잡이를 대신한다)
			return
		"f":
			ClockLayout.longcase(v, s, M)   # 큰 괘종시계 (조각 장식이 손잡이를 대신한다)
			return
		"b":
			if HarborKit.ok(M):
				HarborKit.beacon(v, s, M)   # 작은 등대
				holds(v, Vector3(0, h * 0.5, 0), s * Vector3(0.84, 1, 0.84), 0.7, int(h / 1.0) - 2, M)
				return
			_box(v, Vector3(s.x - 0.06, h, s.z - 0.06), M.white, Vector3(0, h * 0.5, 0))
			_box(v, Vector3(s.x + 0.25, 0.4, s.z + 0.25), M.metal, Vector3(0, 0.2, 0))
			# 부서진다는 표시: 비스듬한 경고 빛 줄
			for y in [1.3, 2.6]:
				_box(v, Vector3(s.x + 0.04, 0.1, s.z + 0.04), M.warn_glow, Vector3(0, y, 0))
			_box(v, Vector3(s.x + 0.2, 0.3, s.z + 0.2), M.metal, Vector3(0, h - 0.11, 0))
			_box(v, Vector3(s.x + 0.22, 0.04, s.z + 0.22), M.tech_glow, Vector3(0, h - 0.27, 0))
		"c":
			if ForestKit.ok(M):
				ForestKit.rune_stone(v, s, M)   # 육각 구멍 비석
				holds(v, Vector3(0, h * 0.5, 0), s, 0.7, int(h / 1.0) - 2, M)
				return
			# 커다란 수정 기둥 (바위 받침에 박혀 있다)
			_p(v, LowPoly.box(Vector3(s.x * 0.92, h, s.z * 0.92)), M.crystal, Vector3(0, h * 0.5, 0), Vector3(0, 45, 0), 0.02, 3)
			_p(v, LowPoly.box(Vector3(s.x + 0.4, 0.7, s.z + 0.4)), M.rock2, Vector3(0, 0.3, 0), Vector3.ZERO, 0.1, 5)
			for k in 3:
				var a := TAU * k / 3.0
				_p(v, LowPoly.cyl(0.0, 0.16, 0.9, 5), M.crystal, Vector3(cos(a) * s.x * 0.6, 0.6, sin(a) * s.z * 0.6), Vector3(cos(a) * 25, 0, -sin(a) * 25), 0.01, k)
			_p(v, LowPoly.box(Vector3(s.x + 0.05, 0.16, s.z + 0.05)), M.rock, Vector3(0, h - 0.08, 0), Vector3.ZERO, 0.03, 9)
		_:
			if TempleKit.ok(M):
				TempleKit.stone_lantern(v, s, M)   # 큰 석등 (둥근 몸이라 손잡이는 두지 않는다)
				return
			if _garden(M):
				# 석등 기둥: 받침 - 기둥 - 불 켜진 화창 - 지붕돌 (평평한 윗면)
				_box(v, Vector3(s.x - 0.3, h - 1.2, s.z - 0.3), M.stone2, Vector3(0, (h - 1.2) * 0.5, 0))
				_box(v, Vector3(s.x + 0.3, 0.4, s.z + 0.3), M.stone, Vector3(0, 0.2, 0))
				_box(v, Vector3(s.x + 0.1, 0.18, s.z + 0.1), M.stone, Vector3(0, h - 1.3, 0))
				_box(v, Vector3(s.x - 0.2, 0.8, s.z - 0.2), M.glow, Vector3(0, h - 0.8, 0))
				for sx in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						_box(v, Vector3(0.16, 0.8, 0.16), M.stone, Vector3(sx * (s.x * 0.5 - 0.12), h - 0.8, sz * (s.z * 0.5 - 0.12)))
				_box(v, Vector3(s.x + 0.4, 0.3, s.z + 0.4), M.stone, Vector3(0, h - 0.11, 0))
				for y in [1.3, 2.6]:
					_box(v, Vector3(s.x - 0.2, 0.1, s.z - 0.2), M.lacquer, Vector3(0, y, 0))
			elif RuinKit.ok(M):
				RuinKit.stele(v, s, M)   # 맹세 비석 (블렌더 조각)
			else:
				# 사암 오벨리스크: 새긴 줄무늬, 놋쇠 머리띠
				_p(v, LowPoly.box(Vector3(s.x, h, s.z)), M.sand, Vector3(0, h * 0.5, 0), Vector3.ZERO, 0.02, 11)
				_box(v, Vector3(s.x + 0.25, 0.4, s.z + 0.25), M.stone2, Vector3(0, 0.2, 0))
				_box(v, Vector3(s.x + 0.2, 0.3, s.z + 0.2), M.brass, Vector3(0, h - 0.11, 0))
				for y in [1.3, 2.6]:
					_box(v, Vector3(s.x + 0.1, 0.12, s.z + 0.1), M.carve, Vector3(0, y, 0))
				for y in [1.6, 1.9, 2.2]:
					_box(v, Vector3(s.x + 0.04, 0.05, s.z + 0.04), M.brass, Vector3(0, y, 0))
	# 손잡이 (타고 오를 수 있다)
	holds(v, Vector3(0, h * 0.5, 0), s, 0.7, int(h / 1.0) - 1, M)


# ---------------- 오르내리는 발판 (ArenaLift: 윗면이 원점) ----------------

static func lift_platform(l: Node3D, size: float, M: Dictionary) -> void:
	match str(M.get("deco", "a")):
		"b":
			_box(l, Vector3(size, 0.5, size), M.metal, Vector3(0, -0.235, 0))
			_box(l, Vector3(size - 0.3, 0.02, size - 0.3), M.white, Vector3(0, 0.022, 0))
			_p(l, LowPoly.cyl(size * 0.32, size * 0.32, 0.02, 24), M.tech_glow, Vector3(0, 0.03, 0))
			_p(l, LowPoly.cyl(size * 0.26, size * 0.26, 0.02, 24), M.white, Vector3(0, 0.036, 0))
			for s in [-1.0, 1.0]:
				_box(l, Vector3(size + 0.04, 0.05, 0.1), M.tech_glow, Vector3(0, -0.02, s * size * 0.5))
				_box(l, Vector3(0.1, 0.05, size + 0.04), M.tech_glow, Vector3(s * size * 0.5, -0.02, 0))
		"c":
			_box(l, Vector3(size, 0.5, size), M.wood_dark, Vector3(0, -0.235, 0))
			for k in 5:
				_box(l, Vector3(size - 0.04, 0.05, size / 5.0 - 0.04), M.wood if k % 2 == 0 else M.wood2, Vector3(0, 0.0, -size * 0.5 + (k + 0.5) * size / 5.0))
			for s in [-1.0, 1.0]:
				_box(l, Vector3(0.1, 0.08, size + 0.04), M.rope, Vector3(s * size * 0.4, 0.01, 0))
		_:
			var trim: Material = M.lacquer if _garden(M) else M.brass
			_box(l, Vector3(size, 0.5, size), M.stone2 if not _garden(M) else M.wood_dark, Vector3(0, -0.235, 0))
			_box(l, Vector3(size - 0.5, 0.02, size - 0.5), M.stone if not _garden(M) else M.wood, Vector3(0, 0.022, 0))
			for s in [-1.0, 1.0]:
				_box(l, Vector3(size + 0.04, 0.06, 0.14), trim, Vector3(0, 0.0, s * size * 0.5))
				_box(l, Vector3(0.14, 0.06, size + 0.04), trim, Vector3(s * size * 0.5, 0.0, 0))
	var arrow := _p(l, LowPoly.prism(Vector3(0.8, 0.7, 0.02)), M.tech_glow if M.get("deco", "a") == "b" else M.gold, Vector3(0, 0.04, 0), Vector3(-90, 0, 0))
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 발판 양옆 길잡이 기둥 (Arena 가 고리 노드에 붙인다)
static func lift_rails(p: Node3D, c: Vector2, h: float, ax: Vector3, size: float, M: Dictionary) -> void:
	var deco := str(M.get("deco", "a"))
	for sx in [-1.0, 1.0]:
		var q: Vector3 = Vector3(c.x, h * 0.5, c.y) + ax * sx * (size * 0.5 + 0.25)
		match deco:
			"b":
				_box(p, Vector3(0.22, h, 0.22), M.metal, q)
				_box(p, Vector3(0.06, h - 0.6, 0.24), M.tech_glow, q)
			"c":
				_p(p, LowPoly.cyl(0.12, 0.15, h, 8), M.bamboo, q)
				for y in range(1, int(h), 2):
					_p(p, LowPoly.cyl(0.155, 0.155, 0.06, 8), M.wood_dark, Vector3(q.x, y, q.z))
				_p(p, LowPoly.sphere(0.25, 6, 4), M.moss, Vector3(q.x, h - 0.1, q.z), Vector3.ZERO, 0.05, int(sx + 3))
			_:
				var post: Material = M.wood_dark if _garden(M) else M.stone2
				_box(p, Vector3(0.24, h, 0.24), post, q)
				for y in range(1, int(h), 2):
					_box(p, Vector3(0.3, 0.12, 0.3), M.lacquer if _garden(M) else M.brass, Vector3(q.x, y, q.z))
	var beam: Material = M.white if deco == "b" else (M.bark if deco == "c" else (M.lacquer if _garden(M) else M.brass))
	var along_x := absf(ax.x) > 0.5
	_box(p, Vector3(size + 0.8, 0.18, 0.22) if along_x else Vector3(0.22, 0.18, size + 0.8), beam, Vector3(c.x, h, c.y))
	if deco == "a" and _garden(M):
		_lantern(p, Vector3(c.x, h - 0.35, c.y), M, 1.0)


# ---------------- 바람 발판 (LaunchPad: 원점이 바닥 가운데) ----------------

static func launch_pad(l: Node3D, r: float, dir: Vector3, M: Dictionary) -> void:
	var yaw := rad_to_deg(atan2(dir.x, dir.z))
	match str(M.get("deco", "a")):
		"b":
			_p(l, LowPoly.cyl(r + 0.25, r + 0.35, 0.14, 24), M.metal, Vector3(0, 0.07, 0))
			_p(l, LowPoly.cyl(r + 0.05, r + 0.05, 0.03, 24), M.tech_glow, Vector3(0, 0.15, 0))
			_p(l, LowPoly.cyl(r - 0.1, r - 0.1, 0.04, 24), M.white, Vector3(0, 0.16, 0))
			for k in 3:
				_p(l, LowPoly.cyl(0.25 + k * 0.22, 0.25 + k * 0.22, 0.02, 24), M.tech_glow if k % 2 == 0 else M.metal, Vector3(0, 0.19 + k * 0.002, 0))
			for k in 2:
				_p(l, LowPoly.prism(Vector3(0.5, 0.36, 0.03)), M.tech_glow, dir * (0.45 + k * 0.36) + Vector3.UP * 0.22, Vector3(90, yaw, 0))
		"c":
			# 커다란 꽃: 꽃잎 여덟 장, 가운데 꽃술
			_p(l, LowPoly.cyl(r + 0.2, r + 0.3, 0.12, 12), M.moss, Vector3(0, 0.06, 0), Vector3.ZERO, 0.03, 2)
			for k in 8:
				var a := TAU * k / 8.0
				var petal := _p(l, LowPoly.sphere(0.5, 10, 6), M.petal, Vector3(cos(a) * r * 0.62, 0.16, sin(a) * r * 0.62))
				petal.scale = Vector3(0.75, 0.12, 0.38)
				petal.rotation = Vector3(0, -a, 0.15)
			_p(l, LowPoly.cyl(0.3, 0.34, 0.08, 12), M.gold, Vector3(0, 0.2, 0))
			for k in 2:
				_p(l, LowPoly.prism(Vector3(0.5, 0.36, 0.03)), M.gold, dir * (0.55 + k * 0.32) + Vector3.UP * 0.24, Vector3(90, yaw, 0))
		_:
			if _garden(M):
				# 돌 원판 + 연꽃잎 테두리
				_p(l, LowPoly.cyl(r + 0.25, r + 0.35, 0.14, 16), M.stone2, Vector3(0, 0.07, 0))
				_p(l, LowPoly.cyl(r, r, 0.04, 16), M.stone, Vector3(0, 0.16, 0))
				for k in 10:
					var a := TAU * k / 10.0
					var petal := _p(l, LowPoly.prism(Vector3(0.34, 0.3, 0.04)), M.coral, Vector3(cos(a) * (r + 0.12), 0.2, sin(a) * (r + 0.12)))
					petal.rotation = Vector3(deg_to_rad(-60), -a + PI * 0.5, 0)
			else:
				# 돌 원판 + 놋쇠 바람개비 창살
				_p(l, LowPoly.cyl(r + 0.25, r + 0.35, 0.14, 16), M.stone2, Vector3(0, 0.07, 0))
				_p(l, LowPoly.cyl(r, r, 0.04, 16), M.teal, Vector3(0, 0.16, 0))
				for k in 6:
					var a := TAU * k / 6.0
					_box(l, Vector3(r * 0.9, 0.03, 0.08), M.brass, Vector3(cos(a) * r * 0.45, 0.19, sin(a) * r * 0.45), Vector3(0, -rad_to_deg(a) - 20, 0))
				_p(l, LowPoly.cyl(r + 0.02, r + 0.02, 0.03, 16), M.brass, Vector3(0, 0.15, 0))
			_p(l, LowPoly.cyl(0.3, 0.3, 0.05, 12), M.gold, Vector3(0, 0.2, 0))
			for k in 2:
				_p(l, LowPoly.prism(Vector3(0.55, 0.4, 0.03)), M.gold, dir * (0.5 + k * 0.36) + Vector3.UP * 0.22, Vector3(90, yaw, 0))


## 바람 고리 색 (모양마다)
static func gust_color(M: Dictionary) -> Color:
	match str(M.get("deco", "a")):
		"b":
			return Color(0.55, 0.95, 1.0, 0.0)
		"c":
			return Color(1.0, 0.85, 0.95, 0.0)
	return Color(0.75, 1.0, 0.95, 0.0)


# ---------------- 짚라인 (Zipline: 원점이 경기장 원점) ----------------

static func zipline(z: Node3D, a: Vector3, b: Vector3, hang: float, M: Dictionary) -> void:
	var deco := str(M.get("deco", "a"))
	# 줄
	var cable := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.06, 0.06, 1.0)
	cable.mesh = cm
	cable.material_override = M.tech_glow if deco == "b" else (M.rope if deco == "c" or _garden(M) else M.navy)
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z.add_child(cable)
	cable.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5)
	cable.scale = Vector3(1, 1, a.distance_to(b))
	var side := b - a
	side.y = 0
	side = Vector3(-side.z, 0, side.x).normalized()
	var beam_basis := Basis(side, Vector3.UP, side.cross(Vector3.UP)).orthonormalized()
	for end in [a, b]:
		var q: Vector3 = end
		var post_h := hang + 0.5
		for s in [-1.0, 1.0]:
			var pp: Vector3 = q + side * s * 0.7 + Vector3.DOWN * (post_h * 0.5 - 0.35)
			match deco:
				"b":
					_box(z, Vector3(0.14, post_h, 0.14), M.metal, pp)
					_box(z, Vector3(0.04, post_h - 0.4, 0.16), M.tech_glow, pp)
				"c":
					_p(z, LowPoly.cyl(0.08, 0.1, post_h, 7), M.bark, pp)
					_p(z, LowPoly.sphere(0.16, 6, 4), M.moss, pp + Vector3.UP * (post_h * 0.5 - 0.05), Vector3.ZERO, 0.04, int(s + 2))
				_:
					if _garden(M):
						_p(z, LowPoly.cyl(0.09, 0.1, post_h, 10), M.lacquer, pp)
					elif RuinKit.ok(M):
						RuinKit.zip_post(z, pp - Vector3.UP * post_h * 0.5, post_h, M)
						_soft(z, Vector3(0.36, 0.22, 0.36), 0.06, M.slate, pp - Vector3.UP * (post_h * 0.5 - 0.11))
						_box(z, Vector3(0.3, 0.08, 0.3), M.brass, pp + Vector3.UP * (post_h * 0.5 - 0.25))
					else:
						_box(z, Vector3(0.18, post_h, 0.18), M.stone2, pp)
						_box(z, Vector3(0.22, 0.08, 0.22), M.brass, pp + Vector3.UP * (post_h * 0.5 - 0.25))
		var beam_m: Material = M.white if deco == "b" else (M.bark if deco == "c" else (M.wood_dark if _garden(M) else M.brass))
		var beam := _box(z, Vector3(1.7, 0.14, 0.16), beam_m, q + Vector3.UP * 0.32)
		beam.basis = beam_basis
		if deco == "a" and _garden(M):
			# 도리이를 닮지 않게, 위에 얇은 두 번째 들보만 하나 더
			var b2 := _box(z, Vector3(1.9, 0.08, 0.12), M.lacquer, q + Vector3.UP * 0.5)
			b2.basis = beam_basis
		_p(z, LowPoly.cyl(0.12, 0.12, 0.1, 8), M.tech_glow if deco == "b" else M.gold, q + Vector3.UP * 0.12, Vector3(90, 0, 0))
	# 줄을 따라 매단 것: a 깃발(하늘) / 등(정원), b 빛 구슬, c 잎과 꽃
	var n := int(a.distance_to(b) / 3.0)
	for i in range(1, n):
		var t := float(i) / n
		var q := a.lerp(b, t)
		var it: MeshInstance3D
		match deco:
			"b":
				it = _p(z, LowPoly.sphere(0.09, 8, 5), M.tech_glow, q)
			"c":
				it = _p(z, LowPoly.sphere(0.13, 6, 4), M.moss if i % 2 == 0 else M.petal, q + Vector3.DOWN * 0.12, Vector3.ZERO, 0.03, i)
			_:
				if _garden(M):
					it = _p(z, LowPoly.cyl(0.1, 0.1, 0.2, 8), M.glow, q + Vector3.DOWN * 0.22)
				else:
					it = _p(z, LowPoly.prism(Vector3(0.3, 0.32, 0.02)), M.coral if i % 2 == 0 else M.gold, q + Vector3.DOWN * 0.2, Vector3(0, 0, 180))
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------- 건물 (집, 회랑, 테라스) : b, c 모양 ----------------
## a 모양은 Arena 의 원래 건물 모양을 그대로 쓴다. 문/창은 경기장 가운데를 보는 면(face)에.
static func building(p: Node3D, center: Vector3, size: Vector3, M: Dictionary, face: Vector3, face_half: float) -> void:
	var top := center.y + size.y * 0.5
	var bottom := center.y - size.y * 0.5
	var c0 := Vector3(center.x, 0, center.z)
	var x_face := face.x != 0.0
	var along := Vector3.BACK if x_face else Vector3.RIGHT
	var span := (size.z if x_face else size.x)
	var fp := c0 + face * (face_half + 0.02)
	var ax := func(v: Vector3) -> Vector3: return v if x_face else Vector3(v.z, v.y, v.x)
	if ForestKit.ok(M):
		ForestKit.building(p, center, size, M)   # 무너진 옛 돌 회랑 (아치 칸에 덩굴이 늘어져 손잡이를 대신한다)
		return
	if HarborKit.ok(M):
		HarborKit.building(p, center, size, M, face, face_half)   # 부두 사무소
	elif str(M.get("deco", "a")) == "b":
		_box(p, size - Vector3(0.06, 0.0, 0.06), M.white, center)
		_box(p, Vector3(size.x + 0.1, 0.5, size.z + 0.1), M.metal, c0 + Vector3.UP * (bottom + 0.25))
		_box(p, Vector3(size.x + 0.12, 0.04, size.z + 0.12), M.tech_glow, c0 + Vector3.UP * (bottom + 0.52))
		_box(p, Vector3(size.x + 0.1, 0.3, size.z + 0.1), M.metal, c0 + Vector3.UP * (top - 0.15 + LIFT))
		_box(p, Vector3(size.x - 1.0, 0.02, size.z - 1.0), M.white2, c0 + Vector3.UP * (top + LIFT * 2.0))
		# 가운데를 보는 면: 길게 빛나는 창 띠 + 문
		var n := maxi(1, int(span / 2.6))
		for k in n:
			var off := (k + 0.5 - n * 0.5) * span / n
			_box(p, ax.call(Vector3(0.06, 0.55, span / n - 0.5)), M.glass, fp + along * off + Vector3.UP * (top - 1.0))
			_box(p, ax.call(Vector3(0.08, 0.04, span / n - 0.5)), M.tech_glow, fp + along * off + Vector3.UP * (top - 0.7))
		_box(p, ax.call(Vector3(0.06, maxf(size.y - 1.2, 1.0), 0.06)), M.tech_glow, fp + along * (span * 0.5 - 0.1) + Vector3.UP * (bottom + size.y * 0.5))
		_box(p, ax.call(Vector3(0.06, maxf(size.y - 1.2, 1.0), 0.06)), M.tech_glow, fp - along * (span * 0.5 - 0.1) + Vector3.UP * (bottom + size.y * 0.5))
	else:
		# 무너진 옛 건물: 이끼 낀 돌, 무너진 모서리 돌, 아치 구멍, 늘어진 덩굴
		_p(p, LowPoly.box(size - Vector3(0.04, 0.0, 0.04)), M.stone2, center, Vector3.ZERO, 0.03, int(center.x + center.z * 3))
		_p(p, LowPoly.box(Vector3(size.x + 0.1, 0.18, size.z + 0.1)), M.moss, c0 + Vector3.UP * (top - 0.08 + LIFT), Vector3.ZERO, 0.04, 21)
		_p(p, LowPoly.box(Vector3(size.x + 0.2, 0.5, size.z + 0.2)), M.rock2, c0 + Vector3.UP * (bottom + 0.2), Vector3.ZERO, 0.08, 22)
		var n := maxi(1, int(span / 3.0))
		for k in n:
			var off := (k + 0.5 - n * 0.5) * span / n
			_box(p, ax.call(Vector3(0.05, 1.0, 1.1)), M.window, fp + along * off + Vector3.UP * (bottom + 0.9))
			_p(p, LowPoly.cyl(0.55, 0.55, 0.05, 10), M.window, fp + along * off + Vector3.UP * (bottom + 1.4), Vector3(0, 0, 90) if x_face else Vector3(90, 0, 0))
			for j in 3:
				var len := 0.8 + float((k * 3 + j) % 4) * 0.35
				var v := _p(p, LowPoly.cyl(0.03, 0.035, len, 5), M.leaf_dark, fp + face * 0.04 + along * (off + (j - 1) * 0.45) + Vector3.UP * (top - len * 0.5))
				v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 무너져 쌓인 돌
		for k in 3:
			var q := c0 + face * (face_half + 0.5) + along * ((k - 1) * span * 0.38) + Vector3.UP * 0.25
			_p(p, LowPoly.box(Vector3(0.6, 0.5, 0.5)), M.rock, q, Vector3(0, k * 30, 0), 0.08, k + 40)
		_crystals(p, c0, size, M, int(absf(center.x * 13 + center.z)))
	holds(p, center, size, bottom + 0.6, maxi(1, int(size.y) - 1), M)
