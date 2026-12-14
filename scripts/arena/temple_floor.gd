class_name TempleFloor
extends RefCounted
## 하늘 결투 신전 바닥: 칠한 선 대신 진짜 돌로 깐 바닥.
## - 가운데 고리: 결투 원을 중심으로 동심원 돌판 (가운데 청회색 원판에 청동 문장 상감, 결투 원 둘레 청동 띠)
## - 바깥 고리: 길이·폭이 제각각인 넓적 돌판을 엇갈려 깔고, 고리 경계와 맨 가장자리는 청회색 돌 띠
## - 돌판은 줄눈보다 3cm 높고 모서리를 깎아서 이음매에 그늘이 진다 (밟는 높이는 그대로 0)
## - 줄눈 사이로 풀·들꽃이 자란다 (바깥 고리일수록 많다, 고리마다 MultiMesh 하나)
## 고리마다 따로 만들어 고리가 무너질 때 같이 떨어진다.

const GAP := 0.045        # 돌판 사이 틈 (위)
const BEVEL := 0.025      # 위 모서리 깎기
const DEPTH := 0.035      # 줄눈 깊이
const DUEL_R := 7.5       # 결투 원 반지름 (청동 띠)
const MOTIF_R := 1.35     # 가운데 원판

var arena: Arena
var sts: Array
var rng := RandomNumberGenerator.new()
var pal: Dictionary
var stone_a: Color
var stone_b: Color
var slate: Color
var bronze := Color(0.66, 0.52, 0.32)
var verdigris := Color(0.40, 0.60, 0.52)
var grng := RandomNumberGenerator.new()   # 새긴 무늬 돌 고르기 (돌판 모양 난수와 따로)
var grout: Color


static func build(a: Arena, surface_tools: Array) -> void:
	var f := TempleFloor.new()
	f.arena = a
	f.sts = surface_tools
	f.rng.seed = 20261213
	f.grng.seed = 1214
	f.pal = a._pal
	f.stone_a = Color(0.86, 0.80, 0.70)
	f.stone_b = Color(0.80, 0.73, 0.62)
	f.slate = Color(0.42, 0.41, 0.40)
	f.grout = Color(0.36, 0.33, 0.29)
	f._run()


func _run() -> void:
	var rings: Array = arena.rings
	for r in rings.size():
		for s in arena._ring_strips(r):
			var c: Vector2 = s[0]
			var sz: Vector2 = s[1]
			var lo := c - sz * 0.5
			var hi := c + sz * 0.5
			_flat_rect(r, lo, hi, -DEPTH, grout)
			if r == 0:
				_radial(lo, hi)
			else:
				_courses(r, lo, hi)
	_grass()


# ---------------- 돌판 모양 ----------------

## 가운데 고리: 동심원 돌판 (사각 고리 경계에서 자른다)
func _radial(lo: Vector2, hi: Vector2) -> void:
	# 가운데 원판: 청회색 + 청동 문장
	var disc: Array = []
	for k in 24:
		var a := TAU * k / 24.0
		disc.append(Vector2(cos(a), sin(a)) * MOTIF_R)
	_slab(0, disc, slate.lightened(0.05))
	_emblem(0, Vector2.ZERO, 1.6)
	var radii := [MOTIF_R, 2.45, 3.5, 4.5, 5.5, 6.5, DUEL_R - 0.12]
	for i in radii.size() - 1:
		_annulus(radii[i], radii[i + 1], 1.15, i * 0.37, lo, hi, false)
	_motif()
	# 결투 원 둘레: 청동 띠 (상감, 돌판보다 살짝 낮게)
	_annulus(DUEL_R - 0.12, DUEL_R + 0.12, 0.6, 0.0, lo, hi, true)
	var r := DUEL_R + 0.12
	var w := 1.0
	var row := 0
	while r < (hi - lo).length() * 0.5 + 0.5:
		var w2 := w + rng.randf_range(-0.15, 0.25)
		_annulus(r, r + w2, 1.3 + row * 0.05, row * 0.53, lo, hi, false)
		r += w2
		row += 1


## 반지름 r0~r1 고리를 seg_len 쯤 되는 조각으로 (phase: 이음매 엇갈림)
func _annulus(r0: float, r1: float, seg_len: float, phase: float, lo: Vector2, hi: Vector2, inlay: bool) -> void:
	var n := maxi(6, int(TAU * (r0 + r1) * 0.5 / seg_len))
	var steps := maxi(2, int(TAU * r1 / n / 0.5))
	for i in n:
		var a0 := TAU * (i + phase) / n
		var a1 := TAU * (i + 1 + phase) / n
		var poly: Array = []
		for k in steps + 1:
			var a := lerpf(a0, a1, float(k) / steps)
			poly.append(Vector2(cos(a), sin(a)) * r1)
		for k in range(steps, -1, -1):
			var a := lerpf(a0, a1, float(k) / steps)
			poly.append(Vector2(cos(a), sin(a)) * r0)
		poly = _clip(poly, lo, hi)
		if poly.size() < 3:
			continue
		if inlay:
			_slab(0, poly, bronze, 0.6, -0.006)
		else:
			_slab(0, poly, _stone_col(0))


## 바깥 고리 띠: 엇갈려 쌓은 넓적 돌판. 안쪽 경계에 청회색 돌 띠, 맨 바깥 고리는 가장자리에도
func _courses(r: int, lo: Vector2, hi: Vector2) -> void:
	var d0: float = arena.rings[r - 1]
	var long_x := (hi.x - lo.x) >= (hi.y - lo.y)
	var a_lo := lo.x if long_x else lo.y
	var a_hi := hi.x if long_x else hi.y
	var b_lo := lo.y if long_x else lo.x
	var b_hi := hi.y if long_x else hi.x
	# 경계 띠: 안쪽(d0 쪽) 0.5m, 맨 바깥 고리는 바깥 가장자리 0.6m
	var inner_at_lo := absf(b_lo) < absf(b_hi)   # 이 띠의 안쪽 변
	var band := 0.5
	var edge := 0.6 if r == arena.rings.size() - 1 else 0.0
	var p_lo := b_lo + (band if inner_at_lo else edge)
	var p_hi := b_hi - (edge if inner_at_lo else band)
	_band(r, a_lo, a_hi, b_lo if inner_at_lo else b_hi - band, band, long_x, 0.9)
	if edge > 0.0:
		_band(r, a_lo, a_hi, b_hi - edge if inner_at_lo else b_lo, edge, long_x, 1.2)
	# 가운데: 줄 높이 제각각
	var y := p_lo
	while y < p_hi - 0.05:
		var h := minf(rng.randf_range(0.9, 1.6), p_hi - y)
		if p_hi - (y + h) < 0.5:
			h = p_hi - y
		var x := a_lo - rng.randf_range(0.0, 1.2)
		while x < a_hi - 0.05:
			var w := rng.randf_range(0.8, 2.3)
			var rect := _rect(x, x + w, y, y + h, long_x)
			var poly := _clip(rect, lo, hi)
			if poly.size() >= 3:
				var sc := _stone_col(r)
				_slab(r, poly, sc)
				if w * h > 1.3 and grng.randf() < 0.07:
					_glyph(r, poly, sc)
			x += w
		y += h


## 청회색 경계 띠 (짧은 돌로 끊어서)
func _band(r: int, a_lo: float, a_hi: float, b0: float, w: float, long_x: bool, piece: float) -> void:
	var x := a_lo
	while x < a_hi - 0.02:
		var l := minf(piece + rng.randf_range(-0.2, 0.3), a_hi - x)
		_slab(r, _rect(x, x + l, b0, b0 + w, long_x), slate.lerp(stone_b, rng.randf_range(0.0, 0.2)))
		x += l


func _rect(a0: float, a1: float, b0: float, b1: float, long_x: bool) -> Array:
	if long_x:
		return [Vector2(a0, b0), Vector2(a1, b0), Vector2(a1, b1), Vector2(a0, b1)]
	return [Vector2(b0, a0), Vector2(b0, a1), Vector2(b1, a1), Vector2(b1, a0)]


func _stone_col(r: int) -> Color:
	var c := stone_a.lerp(stone_b, rng.randf())
	var roll := rng.randf()
	if roll < 0.05:
		c = c.lerp(slate, 0.35)          # 가끔 짙은 돌
	elif roll < 0.12:
		c = c.lightened(0.06)            # 가끔 새로 바꿔 끼운 밝은 돌
	return c.darkened(r * 0.015 + rng.randf() * 0.03)


# ---------------- 돌판 그리기 ----------------

## 볼록 다각형 돌판: 윗면(틈만큼 줄이고 모서리 깎음) + 옆면(줄눈까지)
func _slab(r: int, poly: Array, col: Color, bevel_scale := 1.0, top_y := 0.0) -> void:
	var st: SurfaceTool = sts[r]
	poly = _ccw(poly)
	var top := _shrink(poly, GAP * 0.5 + BEVEL * bevel_scale)
	var mid := _shrink(poly, GAP * 0.5)
	if top.size() < 3 or mid.size() < 3:
		return
	var y1 := top_y
	var y0 := top_y - BEVEL * 0.6 * bevel_scale
	var c2 := top[0] as Vector2
	for i in range(1, top.size() - 1):
		_v(st, Vector3(c2.x, y1, c2.y), Vector3.UP, col)
		_v(st, Vector3(top[i].x, y1, top[i].y), Vector3.UP, col)
		_v(st, Vector3(top[i + 1].x, y1, top[i + 1].y), Vector3.UP, col)
	var side := col.darkened(0.12)
	var n := top.size()
	for i in n:
		var j := (i + 1) % n
		var e := (mid[j] - mid[i]) as Vector2
		var nrm := Vector3(e.y, 0, -e.x).normalized()
		var nb := (nrm + Vector3.UP).normalized()
		_quad4(st, Vector3(top[i].x, y1, top[i].y), Vector3(top[j].x, y1, top[j].y), Vector3(mid[j].x, y0, mid[j].y), Vector3(mid[i].x, y0, mid[i].y), nb, side)
		_quad4(st, Vector3(mid[i].x, y0, mid[i].y), Vector3(mid[j].x, y0, mid[j].y), Vector3(mid[j].x, -DEPTH, mid[j].y), Vector3(mid[i].x, -DEPTH, mid[i].y), nrm, side.darkened(0.15))


func _flat_rect(r: int, lo: Vector2, hi: Vector2, y: float, col: Color) -> void:
	_quad4(sts[r], Vector3(lo.x, y, lo.y), Vector3(hi.x, y, lo.y), Vector3(hi.x, y, hi.y), Vector3(lo.x, y, hi.y), Vector3.UP, col)


func _quad4(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, col: Color) -> void:
	_v(st, a, nrm, col)
	_v(st, b, nrm, col)
	_v(st, c, nrm, col)
	_v(st, a, nrm, col)
	_v(st, c, nrm, col)
	_v(st, d, nrm, col)


func _v(st: SurfaceTool, p: Vector3, nrm: Vector3, col: Color) -> void:
	st.set_normal(nrm)
	st.set_color(col)
	st.add_vertex(p)


## 가운데 원판의 청동 문장 상감: 육각 고리 + 세로 칼날 (깃발·문장판과 같은 모양)
func _emblem(r: int, c: Vector2, s: float) -> void:
	var ro := 0.42 * s
	var ri := 0.32 * s
	for k in 6:
		var a0 := TAU * k / 6.0 + PI / 6.0
		var a1 := TAU * (k + 1) / 6.0 + PI / 6.0
		var q := [c + Vector2(cos(a0), sin(a0)) * ri, c + Vector2(cos(a1), sin(a1)) * ri,
				c + Vector2(cos(a1), sin(a1)) * ro, c + Vector2(cos(a0), sin(a0)) * ro]
		_inlay(r, q)
	_inlay(r, [c + Vector2(0, -0.62) * s, c + Vector2(0.09, -0.1) * s, c + Vector2(0.065, 0.48) * s, c + Vector2(0, 0.6) * s,
			c + Vector2(-0.065, 0.48) * s, c + Vector2(-0.09, -0.1) * s])


func _inlay(r: int, poly: Array, col := Color(-1, 0, 0), y := 0.004) -> void:
	if col.r < 0.0:
		col = bronze
	poly = _ccw(poly)
	var st: SurfaceTool = sts[r]
	for i in range(1, poly.size() - 1):
		_v(st, Vector3(poly[0].x, y, poly[0].y), Vector3.UP, col)
		_v(st, Vector3(poly[i].x, y, poly[i].y), Vector3.UP, col)
		_v(st, Vector3(poly[i + 1].x, y, poly[i + 1].y), Vector3.UP, col)


## 상감 선 (a→b, 폭 w). 끝을 w/2 늘려 꺾이는 곳이 비지 않게
func _line(r: int, a: Vector2, b: Vector2, w: float, col: Color, y := 0.004) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * (w * 0.5)
	a -= d * (w * 0.5)
	b += d * (w * 0.5)
	_inlay(r, [a - n, b - n, b + n, a + n], col, y)


## 가운데 결투 무늬 (Aicron 시안 참고): 녹청 고리, 겹친 두 세모(육각별), 안쪽 육각, 결투 원 안쪽 세모 표지 여섯
func _motif() -> void:
	var n := 56
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		_inlay(0, [Vector2(cos(a0), sin(a0)) * 3.4, Vector2(cos(a1), sin(a1)) * 3.4,
				Vector2(cos(a1), sin(a1)) * 3.62, Vector2(cos(a0), sin(a0)) * 3.62], verdigris)
	for t in 2:
		var pts: Array = []
		for k in 3:
			var a := TAU * k / 3.0 + t * PI / 3.0 + PI / 6.0
			pts.append(Vector2(cos(a), sin(a)) * 3.2)
		for k in 3:
			_line(0, pts[k], pts[(k + 1) % 3], 0.13, bronze, 0.005)
	var hexp: Array = []
	for k in 6:
		var a := TAU * k / 6.0
		hexp.append(Vector2(cos(a), sin(a)) * 1.85)
	for k in 6:
		_line(0, hexp[k], hexp[(k + 1) % 6], 0.1, bronze, 0.005)
	# 세모 표지: 별 끝과 같은 방향, 안쪽을 가리킴 (속이 빈 세모 + 안쪽 녹청 세모)
	for k in 6:
		var a := TAU * k / 6.0 + PI / 6.0
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		var tip := dir * 5.25
		var b0 := dir * 6.45 + side * 0.78
		var b1 := dir * 6.45 - side * 0.78
		_line(0, tip, b0, 0.11, bronze, 0.005)
		_line(0, b0, b1, 0.11, bronze, 0.005)
		_line(0, b1, tip, 0.11, bronze, 0.005)
		_inlay(0, [dir * 5.75, dir * 6.2 + side * 0.3, dir * 6.2 - side * 0.3], verdigris, 0.005)


## 새긴 무늬 돌 (디딤돌처럼): 돌판 가운데에 얕게 판 고리·갈고리 무늬
func _glyph(r: int, poly: Array, col: Color) -> void:
	var c := Vector2.ZERO
	for q in poly:
		c += q
	c /= poly.size()
	var s := 0.32
	var rot := grng.randf_range(0.0, TAU)
	var dark := col.darkened(0.32)
	var kind := grng.randi_range(0, 2)
	var pts: Array = []
	match kind:
		0:   # 소용돌이
			for i in 9:
				var a := i * 0.75
				pts.append(Vector2(cos(a), sin(a)) * s * (0.25 + i * 0.09))
		1:   # 갈고리 둘
			pts = [Vector2(-0.9, -0.6), Vector2(-0.9, 0.5), Vector2(0.0, 0.8), Vector2(0.9, 0.5), Vector2(0.9, -0.1), Vector2(0.2, -0.1)]
			for i in pts.size():
				pts[i] *= s
		_:   # 물결
			for i in 7:
				pts.append(Vector2(-0.9 + i * 0.3, sin(i * 1.3) * 0.35) * s)
	for i in pts.size() - 1:
		_line(r, c + (pts[i] as Vector2).rotated(rot), c + (pts[i + 1] as Vector2).rotated(rot), 0.055, dark, 0.002)


# ---------------- 다각형 도우미 ----------------

## 반시계 방향(위에서 볼 때 x→z)으로
func _ccw(poly: Array) -> Array:
	var a := 0.0
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	if a < 0.0:
		var out := poly.duplicate()
		out.reverse()
		return out
	return poly


## 볼록 다각형을 사각형으로 자르기
func _clip(poly: Array, lo: Vector2, hi: Vector2) -> Array:
	var out := poly
	for e in 4:
		var inp := out
		out = []
		if inp.is_empty():
			break
		for i in inp.size():
			var p: Vector2 = inp[i]
			var q: Vector2 = inp[(i + 1) % inp.size()]
			var pin := _inside(p, e, lo, hi)
			var qin := _inside(q, e, lo, hi)
			if pin:
				out.append(p)
			if pin != qin:
				out.append(_cross(p, q, e, lo, hi))
	return out


func _inside(p: Vector2, e: int, lo: Vector2, hi: Vector2) -> bool:
	match e:
		0: return p.x >= lo.x
		1: return p.x <= hi.x
		2: return p.y >= lo.y
		_: return p.y <= hi.y


func _cross(p: Vector2, q: Vector2, e: int, lo: Vector2, hi: Vector2) -> Vector2:
	var t := 0.0
	match e:
		0: t = (lo.x - p.x) / (q.x - p.x)
		1: t = (hi.x - p.x) / (q.x - p.x)
		2: t = (lo.y - p.y) / (q.y - p.y)
		_: t = (hi.y - p.y) / (q.y - p.y)
	return p.lerp(q, t)


## 볼록 다각형 안으로 d 만큼 (변을 밀어 넣고 이웃 변과 만나는 점)
func _shrink(poly: Array, d: float) -> Array:
	var n := poly.size()
	var lines: Array = []
	for i in n:
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % n]
		var e := q - p
		if e.length() < 1e-4:
			continue
		var nrm := Vector2(-e.y, e.x).normalized()   # 반시계면 왼쪽이 안쪽
		lines.append([p + nrm * d, e.normalized()])
	var out: Array = []
	var m := lines.size()
	for i in m:
		var l0: Array = lines[(i - 1 + m) % m]
		var l1: Array = lines[i]
		var den: float = (l0[1] as Vector2).cross(l1[1])
		if absf(den) < 1e-5:
			out.append(l1[0])
			continue
		var t: float = ((l1[0] as Vector2) - l0[0]).cross(l1[1]) / den
		out.append((l0[0] as Vector2) + (l0[1] as Vector2) * t)
	# 너무 작아서 뒤집힌 조각은 버린다
	var area := 0.0
	for i in out.size():
		area += (out[i] as Vector2).cross(out[(i + 1) % out.size()])
	return out if area > 0.002 else []


# ---------------- 풀·들꽃 ----------------

func _grass() -> void:
	var colors := {"grass": Color(0.46, 0.55, 0.31)}
	var e: float = arena.edge_half
	for r in arena.rings.size():
		var batch := Nature.Batch.new(arena._rings[r], colors)
		var dens: float = [0.05, 0.16, 0.28, 0.42][mini(r, 3)]
		for s in arena._ring_strips(r):
			var c: Vector2 = s[0]
			var sz: Vector2 = s[1]
			var n := int(sz.x * sz.y * dens)
			for i in n:
				var p := c + Vector2(rng.randf_range(-0.5, 0.5) * sz.x, rng.randf_range(-0.5, 0.5) * sz.y)
				if r == 0 and p.length() < DUEL_R + 0.6:
					continue   # 결투 원 안은 깨끗하게 쓸어 둔다
				var near_edge := maxf(absf(p.x), absf(p.y)) > e - 1.5
				var cnt := 1 + int(rng.randf() * (3.0 if near_edge else 2.0))
				for k in cnt:
					var q := p + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
					var h := rng.randf_range(0.18, 0.42) * (1.3 if near_edge else 1.0)
					batch.add_h("grass_1", Vector3(q.x, -0.03, q.y), rng.randf() * TAU, h, rng.randf_range(0.8, 1.1))
				if r >= 2 and rng.randf() < 0.12:
					batch.add_h("flowers_1", Vector3(p.x, -0.03, p.y), rng.randf() * TAU, rng.randf_range(0.22, 0.32), 1.0)
		batch.done()
