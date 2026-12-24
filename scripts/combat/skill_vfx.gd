class_name SkillVfx
extends RefCounted
## 특수 스킬 13종의 터지는 순간 이펙트 (2026-12). 플레이어, AI, 온라인 상대가 같이 쓴다. 판정은 여기 없다.
## 재료는 Vfx(조각·돌·일그러짐)와 UltFx(빛줄기·고리·파동). 계속 떠 있는 문양·막·방벽·잔상은 SkillFx.
##
##   점멸  남빛으로 접히고 펼쳐짐     질풍  초록 바람 감기       철벽    금빛 육각 껍데기 + 땅울림
##   분신  흰 연막과 깨지는 유리       시간  푸른 물비늘 구역     반사    하늘빛 조각 거울
##   되감기 보랏빛이 안으로 빨려 듦   표식  붉은 조준과 폭발     질주    발밑 불꽃 자국
##   자리 바꾸기 분홍·하늘 두 기둥    벽    흙먼지와 튀는 돌     훔치기  연두 불꽃이 딸려 옴
##   갈고리 하얀 고리와 돌 부스러기
##
## fp = 1인칭인 본인: 눈앞을 가리는 조각은 빼고 발밑과 둘레만 그린다. 난수는 Vfx.rng 만.

const BLINK := Color(0.26, 0.42, 1.0)
const HASTE := Color(0.18, 0.95, 0.40)
const IRON := Color(1.0, 0.72, 0.22)
const DECOY := Color(0.66, 0.70, 1.0)
const SLOW := Color(0.16, 0.48, 1.0)
const REFLECT := Color(0.04, 0.66, 0.95)
const REWIND := Color(0.52, 0.26, 1.0)
const MARK := Color(1.0, 0.10, 0.12)
const SPRINT := Color(1.0, 0.56, 0.12)
const SWAP_A := Color(1.0, 0.24, 0.72)
const SWAP_B := Color(0.14, 0.72, 1.0)
const STEAL := Color(0.48, 1.0, 0.10)
const HOOK := Color(0.10, 0.70, 0.95)
const AIR := Color(0.20, 0.52, 1.0)

const MIST := Color(0.78, 0.80, 0.88)     # 흰 연막
const DUST := UltFx.DUST


# ---------------- 공용 ----------------

static func _bits(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, v0: float, v1: float, o := {}) -> void:
	UltFx._bits2(s, n, pos, along, c, c, v0, v1, o)


static func _star(s: Vfx.Sprites, pos: Vector3, c: Color, size: float, life := 0.18, x := false) -> void:
	s.add(Vfx.T_STAR_X if x else Vfx.T_STAR, Vfx.GLOW, pos, Vector3.ZERO, c, {"size": size, "size2": size * 0.25, "life": life, "rot": 0.0, "bright": 2.0})


## 바깥에서 at 으로 모여드는 빛줄기
static func _gather(s: Vfx.Sprites, n: int, at: Vector3, c: Color, far: float, life: float) -> void:
	for i in Vfx.count(n):
		var d := UltFx._dir(-0.8)
		var t := life * Vfx.rand(0.6, 1.0)
		var r := far * Vfx.rand(0.6, 1.0)
		s.add(Vfx.T_STREAK, Vfx.GLOW, at + d * r, -d * r / t, c, {"size": 0.07, "size2": 0.02, "life": t, "stretch": 0.5, "bright": 3.2})


## 발밑에서 감아 오르는 빛줄기 (turn: 도는 쪽)
static func _spiral(s: Vfx.Sprites, n: int, feet: Vector3, c: Color, r0: float, turn: float, up: float, life := 0.6) -> void:
	for i in Vfx.count(n):
		var a := Vfx.rand(0.0, TAU)
		var d := Vector3(cos(a), 0, sin(a))
		var r := r0 * Vfx.rand(0.7, 1.2)
		s.add(Vfx.T_STREAK, Vfx.GLOW, feet + d * r + Vector3.UP * Vfx.rand(0.0, 0.8), Vector3(-d.z, 0, d.x) * turn + Vector3.UP * up * Vfx.rand(0.6, 1.4), c,
				{"size": 0.065, "size2": 0.015, "life": life * Vfx.rand(0.5, 1.0), "delay": Vfx.rand(0.0, 0.18), "stretch": 0.45, "drag": 1.6, "bright": 3.2})


## 1인칭: 앞에서 양옆으로 스쳐 지나가는 빛줄기 (가운데는 비운다)
static func _rush(s: Vfx.Sprites, n: int, feet: Vector3, dir: Vector3, c: Color) -> void:
	var b := UltFx._look(dir)
	for i in Vfx.count(n):
		var a := Vfx.rand(-0.35, PI + 0.35)
		var d := b.x * cos(a) + Vector3.UP * sin(a)
		var p := feet + Vector3.UP * 1.3 + d * Vfx.rand(1.0, 1.9) + dir * Vfx.rand(2.5, 5.0)
		s.add(Vfx.T_STREAK, Vfx.GLOW, p, -dir * Vfx.rand(14.0, 24.0), c, {"size": 0.13, "size2": 0.06, "life": Vfx.rand(0.2, 0.34), "delay": Vfx.rand(0.0, 0.14), "stretch": 0.16, "bright": 3.2})


## 깨진 유리·돌 조각
static func _shards(world: Node, at: Vector3, n: int, c: Color, speed: float, along := Vector3.ZERO, size := 0.09) -> void:
	var r := Vfx.Rocks.new()
	for i in Vfx.count(n):
		var d := (UltFx._dir(-0.2) + along).normalized()
		r.add(at + d * Vfx.rand(0.1, 0.45), d * speed * Vfx.rand(0.4, 1.0) + Vector3.UP * Vfx.rand(0.5, speed * 0.5), size * Vfx.rand(0.35, 1.1),
				c.lerp(Color.WHITE, Vfx.rand(0.0, 0.35)), Vfx.rand(0.7, 1.4), 0.0, 0.0)
	r.play(world)


## 몸을 비스듬히 감으며 위로 번지는 바람 고리 셋
static func _wind_rings(world: Node, feet: Vector3, c: Color) -> void:
	for i in 3:
		var tilt := Vector3(0.28 if i % 2 == 0 else -0.24, 1.0, 0.18 * (i - 1))
		SkillFx.ring(world, feet + Vector3.UP * (0.45 + 0.55 * i), c, 1.15 - 0.12 * i, 0.42 + 0.1 * i, tilt)


# ---------------- 점멸 ----------------

static func blink(world: Node, from: Vector3, to: Vector3, fp := false) -> void:
	if world == null or from.distance_to(to) < 0.3:
		return
	var dir := (to - from).normalized()
	var a := from + Vector3.UP * 1.05
	var b := to + Vector3.UP * 1.05
	UltFx.beam(world, a, b, BLINK, 0.62, 0.32, false, true)
	var s := Vfx.Sprites.new()
	# 떠난 자리: 빛이 한 점으로 접힌다
	_gather(s, 18, a, BLINK, 1.3, 0.22)
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, a, Vector3.ZERO, BLINK, {"size": 1.1, "size2": 0.1, "life": 0.24, "bright": 1.6})
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, from + Vector3.UP * 0.1, Vector3.ZERO, BLINK.lerp(DUST, 0.6), {"size": 0.3, "size2": 1.3, "life": 0.4, "bright": 0.6})
	# 지나간 길에 흩날리는 빛
	for i in Vfx.count(26):
		var p := a.lerp(b, Vfx.rand(0.0, 0.8 if fp else 1.0)) + UltFx._dir(-1.0) * Vfx.rand(0.1, 0.6)
		s.add(Vfx.T_STREAK, Vfx.GLOW, p, dir * Vfx.rand(3.0, 11.0), BLINK, {"size": 0.06, "size2": 0.014, "life": Vfx.rand(0.18, 0.45), "stretch": 0.4, "drag": 3.0, "bright": 3.4})
	if not fp:
		# 닿은 자리: 앞으로 터져 나온다
		_star(s, b, BLINK, 1.25)
		s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, b, Vector3.ZERO, BLINK, {"size": 0.3, "size2": 1.2, "life": 0.2, "bright": 1.5})
		_bits(s, 16, b, dir * 1.3, BLINK, 3.0, 9.0)
		SkillFx.ring(world, b, BLINK, 1.35, 0.3, dir)
		Vfx.shock(world, b, 1.5, 0.28, 0.03)
	else:
		_rush(s, 30, to, dir, BLINK)
		UltFx.ring_wave(world, to, BLINK, 1.0, 3.6, 0.45, 0.35)
	UltFx._smoke(s, 5, to + Vector3.UP * 0.15, dir * 0.9, DUST, 0.6, 2.2, {"bright": 0.55, "life": 0.45})
	s.play(world, -1000.0, false, 2)
	SkillFx.flash_light(world, b, BLINK, 2.2, 4.5, 0.22)


# ---------------- 질풍 ----------------

## ahead = 1인칭에서 바라보는 쪽 (3인칭이면 비워 둔다)
static func haste(world: Node, feet: Vector3, ahead := Vector3.ZERO) -> void:
	if world == null:
		return
	var fp := ahead != Vector3.ZERO
	var s := Vfx.Sprites.new()
	if fp:
		_rush(s, 24, feet, ahead, HASTE)
	UltFx._dust_ring(s, feet, HASTE.lerp(DUST, 0.75), 1.6, 9)
	_spiral(s, 30, feet, HASTE, 0.95 if not fp else 1.4, 6.0, 3.4)
	UltFx.ring_wave(world, feet, HASTE, 0.4, 1.7 if not fp else 3.8, 0.6, 0.42)
	if not fp:
		_wind_rings(world, feet, HASTE)
	SkillFx.ring(world, feet + Vector3.UP * 0.08, HASTE, 1.7, 0.45)
	s.play(world, feet.y, false, 1)
	SkillFx.flash_light(world, feet + Vector3.UP, HASTE, 1.8, 4.5, 0.3)


# ---------------- 철벽 ----------------

static func iron(world: Node, feet: Vector3, fp := false) -> void:
	if world == null:
		return
	UltFx.ring_wave(world, feet, IRON, 0.5, 2.0, 0.75, 0.4)
	UltFx.crack(world, feet, IRON, 1.5, 1.6)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, feet, UltFx.STYLE.bulwark.deep, 1.8, 10)
	_bits(s, 20, feet + Vector3.UP * 0.2, Vector3.UP * 1.0, IRON, 3.0, 8.0)
	if not fp:
		_star(s, feet + Vector3.UP * 1.2, IRON, 1.5, 0.16, true)
	s.play(world, feet.y, false, 1)
	_shards(world, feet, 7, UltFx.ROCK, 4.5, Vector3.UP, 0.07)
	if not fp:
		Vfx.shock(world, feet + Vector3.UP, 1.8, 0.3, 0.03)
	SkillFx.flash_light(world, feet + Vector3.UP * 1.2, IRON, 2.4, 5.0, 0.3)


# ---------------- 분신 ----------------

## 연막이 '펑' 터지고 그 안에서 갈라져 나온다
static func decoy_split(world: Node, feet: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	UltFx._smoke(s, 13, feet + Vector3.UP * 0.55, Vector3.UP * 0.15, MIST, 1.05, 2.6, {"life": Vfx.rand(0.5, 0.8), "bright": 1.0})
	UltFx._dust_ring(s, feet, MIST, 1.7, 8)
	_bits(s, 16, feet + Vector3.UP, Vector3.ZERO, DECOY, 3.0, 8.0)
	s.play(world, feet.y, false, 1)
	SkillFx.ring(world, feet + Vector3.UP * 0.08, DECOY, 1.4, 0.4)
	SkillFx.flash_light(world, feet + Vector3.UP, DECOY, 1.8, 4.0, 0.25)


## 분신이 사라진다. hit = 베여서 유리처럼 깨짐
static func decoy_pop(world: Node, feet: Vector3, hit: bool) -> void:
	if world == null:
		return
	var at := feet + Vector3.UP * 1.05
	var s := Vfx.Sprites.new()
	if hit:
		_star(s, at, DECOY, 1.7, 0.2, true)
		s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, at, Vector3.ZERO, DECOY, {"size": 0.5, "size2": 1.7, "life": 0.22, "bright": 1.6})
		_bits(s, 30, at, Vector3.ZERO, DECOY, 4.0, 12.0)
		_shards(world, at, 26, Color(0.62, 0.70, 0.95), 6.5)
		SkillFx.ring(world, at, DECOY, 1.7, 0.35)
		Vfx.shock(world, at, 1.8, 0.3, 0.035)
		SkillFx.flash_light(world, at, DECOY, 2.6, 5.0, 0.28)
	UltFx._smoke(s, 5 if hit else 6, at - Vector3.UP * 0.5, Vector3.UP * 0.4, MIST, 0.95, 2.4, {"life": Vfx.rand(0.5, 0.9), "bright": 0.95})
	for i in Vfx.count(12):
		s.add(Vfx.T_DOT, Vfx.GLOW, at + UltFx._dir(-1.0) * 0.6, Vector3.UP * Vfx.rand(0.6, 1.8), DECOY, {"size": 0.05, "size2": 0.012, "life": Vfx.rand(0.4, 0.9), "bright": 3.0})
	s.play(world, feet.y, false, 1)


## 투명한 몸에서 아주 가끔 새는 빛 (눈치챌 수 있는 작은 단서)
static func shimmer(world: Node, at: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	for i in 3:
		s.add(Vfx.T_STAR, Vfx.GLOW, at + UltFx._dir(-1.0) * 0.35, Vector3.UP * 0.4, DECOY, {"size": 0.13, "size2": 0.03, "life": 0.3, "delay": 0.05 * i, "rot": 0.0, "bright": 2.4})
	s.play(world, -1000.0, false, 1)


# ---------------- 시간 감속 ----------------

## 파동이 퍼지고, 구역 안의 빛 가루가 거의 멈춘 채 떠 있는다 (time 동안)
static func time_cast(world: Node, feet: Vector3, reach: float, area: float, time: float) -> void:
	if world == null:
		return
	SkillFx.wave(world, feet, SLOW, reach * 0.7, 0.6)
	UltFx.ring_wave(world, feet, SLOW, 0.6, area, 0.9, 0.55)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, feet, SLOW.lerp(DUST, 0.6), 2.6, 9)
	_gather(s, 20, feet + Vector3.UP * 1.1, SLOW, 2.4, 0.3)
	for i in Vfx.count(70):
		var a := Vfx.rand(0.0, TAU)
		var r := sqrt(Vfx.rand(0.02, 1.0)) * area * 0.92
		var late := Vfx.rand(0.05, maxf(time - 1.0, 0.1))
		s.add(Vfx.T_DOT if i % 5 else Vfx.T_STAR, Vfx.GLOW, feet + Vector3(cos(a) * r, Vfx.rand(0.15, 2.4), sin(a) * r),
				Vector3(-sin(a) * 0.25, Vfx.rand(0.05, 0.25), cos(a) * 0.25), SLOW,
				{"size": 0.05 if i % 5 else 0.16, "size2": 0.035 if i % 5 else 0.05, "life": minf(Vfx.rand(0.8, 1.6), time - late), "delay": late, "rot": 0.0, "bright": 3.0})
	s.play(world, feet.y, false, 1)
	SkillFx.flash_light(world, feet + Vector3.UP * 1.5, SLOW, 2.6, area, 0.4)


# ---------------- 반사 방벽 ----------------

static func reflect_open(world: Node, at: Vector3, out: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	var b := UltFx._look(out)
	for i in Vfx.count(24):
		var a := Vfx.rand(0.0, TAU)
		var d := b.x * cos(a) + b.y * sin(a)
		s.add(Vfx.T_STREAK, Vfx.GLOW, at + d * 0.5, d * Vfx.rand(3.0, 6.0), REFLECT, {"size": 0.06, "size2": 0.014, "life": Vfx.rand(0.15, 0.35), "stretch": 0.35, "drag": 4.0, "bright": 3.2})
	s.play(world, -1000.0, false, 2)
	SkillFx.flash_light(world, at, REFLECT, 1.8, 4.0, 0.25)


## 막아 낸 순간. broke = 칼을 막고 거울이 깨짐
static func reflect_hit(world: Node, at: Vector3, out: Vector3, broke: bool) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	_star(s, at, REFLECT, 1.2 if broke else 0.95, 0.17, true)
	_bits(s, 24 if broke else 16, at, out * 1.4, REFLECT, 4.0, 12.0)
	if broke:
		UltFx._smoke(s, 4, at, out, MIST, 0.7, 2.2, {"bright": 0.7, "life": 0.4})
		_shards(world, at, 22, Color(0.45, 0.80, 0.95), 6.0, out * 0.9)
	s.play(world, -1000.0, false, 3)
	SkillFx.ring(world, at, REFLECT, 1.3, 0.28, out)
	Vfx.shock(world, at, 1.4, 0.26, 0.03)
	SkillFx.flash_light(world, at, REFLECT, 2.2, 4.0, 0.2)


## 시간이 다 돼 스러진다
static func reflect_fade(world: Node, at: Vector3, out: Vector3, radius: float) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	var b := UltFx._look(out)
	for i in Vfx.count(22):
		var a := Vfx.rand(0.0, TAU)
		var d := (b.x * cos(a) + b.y * sin(a)) * radius * sqrt(Vfx.rand(0.1, 1.0))
		s.add(Vfx.T_STREAK, Vfx.GLOW, at + d, d * 1.2 + Vector3.UP * 0.6, REFLECT, {"size": 0.05, "size2": 0.012, "life": Vfx.rand(0.2, 0.5), "stretch": 0.5, "grav": 4.0, "bright": 2.8})
	s.play(world, -1000.0, false, 2)


# ---------------- 되감기 ----------------

static func rewind_start(world: Node, feet: Vector3, fp := false) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	_gather(s, 34, feet + Vector3.UP * 1.1, REWIND, 2.6, 0.45)
	_spiral(s, 18, feet, REWIND, 1.3, -6.0, 1.2)
	if not fp:
		s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, feet + Vector3.UP * 1.1, Vector3.ZERO, REWIND, {"size": 1.6, "size2": 0.15, "life": 0.35, "bright": 1.4})
		Vfx.shock(world, feet + Vector3.UP, 2.0, 0.35, 0.035)
	s.play(world, feet.y, false, 1)
	SkillFx.flash_light(world, feet + Vector3.UP, REWIND, 2.0, 5.0, 0.3)


static func rewind_end(world: Node, feet: Vector3, fp := false) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	UltFx.ring_wave(world, feet, REWIND, 0.4, 2.1, 0.9, 0.45)
	UltFx._dust_ring(s, feet, REWIND.lerp(DUST, 0.65), 1.7, 8)
	_spiral(s, 30, feet, REWIND, 0.9, 5.0, 3.2, 0.7)
	if not fp:
		_star(s, feet + Vector3.UP * 1.1, REWIND, 1.6, 0.22)
		_wind_rings(world, feet, REWIND)
		Vfx.shock(world, feet + Vector3.UP, 1.9, 0.3, 0.035)
	s.play(world, feet.y, false, 1)
	SkillFx.flash_light(world, feet + Vector3.UP, REWIND, 2.6, 5.5, 0.35)


# ---------------- 표식 ----------------

## 눈에서 뻗은 붉은 빛이 머리 위에서 조여 든다
static func mark_cast(world: Node, eye: Vector3, head: Vector3) -> void:
	if world == null:
		return
	UltFx.beam(world, eye, head, MARK, 0.26, 0.4, false, true, 0.06)
	var s := Vfx.Sprites.new()
	_star(s, head, MARK, 1.0, 0.25)
	_gather(s, 20, head, MARK, 1.3, 0.3)
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, head, Vector3.ZERO, MARK, {"size": 0.2, "size2": 0.9, "life": 0.22, "bright": 1.5})
	s.play(world, -1000.0, false, 3)
	SkillFx.flash_light(world, head, MARK, 1.8, 4.0, 0.25)


## 표식 폭발: 붉은 불꽃과 조각난 문양
static func mark_burst(world: Node, at: Vector3) -> void:
	if world == null:
		return
	for i in 5:
		var d := UltFx._dir(-0.4)
		UltFx.beam(world, at + d * 0.2, at + d * Vfx.rand(1.0, 1.7), MARK, 0.24, 0.24, false, true)
	var s := Vfx.Sprites.new()
	_star(s, at, MARK, 1.9, 0.2, true)
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, at, Vector3.ZERO, MARK, {"size": 0.5, "size2": 1.8, "life": 0.22, "bright": 1.6})
	UltFx._flames(s, 6, at, Vector3.UP * 0.3, MARK, 0.95, 3.0)
	UltFx._smoke(s, 6, at, Vector3.UP * 0.4, Color(0.24, 0.05, 0.06), 1.0, 2.6, {"delay": 0.05, "bright": 0.8})
	_bits(s, 30, at, Vector3.ZERO, MARK, 5.0, 13.0)
	s.play(world, -1000.0, false, 3)
	SkillFx.ring(world, at, MARK, 1.9, 0.38)
	Vfx.shock(world, at, 2.0, 0.3, 0.04)
	SkillFx.flash_light(world, at, MARK, 3.2, 6.0, 0.3)


# ---------------- 질주 모드 ----------------

static func sprint_on(world: Node, feet: Vector3, back: Vector3, fp := false) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	UltFx._smoke(s, 4, feet + Vector3.UP * 0.2, back * 1.4, DUST, 0.7, 2.6, {"bright": 0.65})
	UltFx._dust_ring(s, feet, DUST, 1.5, 5)
	UltFx._flames(s, 11, feet + Vector3.UP * 0.25, back * 1.7 + Vector3.UP * 0.3, SPRINT, 0.68, 3.0, {"life": Vfx.rand(0.3, 0.45)})
	_bits(s, 24, feet + Vector3.UP * 0.3, back + Vector3.UP * 0.8, SPRINT, 3.0, 9.0)
	if fp:
		_rush(s, 28, feet, -back, SPRINT)
	s.play(world, feet.y, false, 1)
	UltFx.ring_wave(world, feet, SPRINT, 0.4, 1.8 if not fp else 3.8, 0.6, 0.4)
	if not fp:
		SkillFx.ring(world, feet + Vector3.UP * 1.0, SPRINT, 1.2, 0.3, back)
	SkillFx.flash_light(world, feet + Vector3.UP * 0.8, SPRINT, 2.0, 4.5, 0.3)


## 달리는 발 뒤에 남는 자국 (0.1초쯤마다 한 번). kind: sprint 불꽃 / haste 초록 바람
static func wake(world: Node, kind: String, feet: Vector3, vel: Vector3) -> void:
	if world == null or vel.length() < 0.5:
		return
	var dir := Vector3(vel.x, 0, vel.z).normalized()
	var side := dir.cross(Vector3.UP)
	var c := SPRINT if kind == "sprint" else HASTE
	var s := Vfx.Sprites.new()
	if kind == "sprint":
		UltFx._flames(s, 4, feet + Vector3.UP * 0.2, -dir * 0.3 + Vector3.UP * 0.5, c, 0.6, 1.4)
		UltFx._smoke(s, 1, feet + Vector3.UP * 0.15, -dir * 0.5, DUST, 0.6, 1.4, {"bright": 0.55, "life": 0.5})
	else:
		UltFx._smoke(s, 1, feet + Vector3.UP * 0.15, -dir * 0.5, HASTE.lerp(DUST, 0.75), 0.55, 1.4, {"bright": 0.5, "life": 0.45})
	for i in Vfx.count(6):
		s.add(Vfx.T_STREAK, Vfx.GLOW, feet + side * Vfx.rand(-0.5, 0.5) + Vector3.UP * Vfx.rand(0.1, 1.6), vel * Vfx.rand(0.2, 0.5), c,
				{"size": 0.055, "size2": 0.012, "life": Vfx.rand(0.2, 0.4), "stretch": 0.5, "drag": 1.0, "bright": 3.0})
	s.play(world, feet.y, false, 1)


# ---------------- 자리 바꾸기 ----------------

## pa 에 있던 사람과 pb 에 있던 사람이 바뀌었다. eye 에 가까운 쪽(1인칭 본인)은 눈앞을 비운다
static func swap(world: Node, pa: Vector3, pb: Vector3) -> void:
	if world == null:
		return
	var cam := world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
	for p in [[pa, SWAP_A], [pb, SWAP_B]]:
		var at: Vector3 = p[0]
		var c: Color = p[1]
		var near := cam != null and cam.global_position.distance_to(at + Vector3.UP * 1.6) < 0.8
		UltFx.ring_wave(world, at, c, 1.5, 0.5, 0.8, 0.4)
		SkillFx.ring(world, at + Vector3.UP * 0.08, c, 1.7, 0.5)
		var s := Vfx.Sprites.new()
		_spiral(s, 30, at, c, 0.9, 5.0, 4.2)
		UltFx._dust_ring(s, at, c.lerp(DUST, 0.7), 1.5, 7)
		if not near:
			UltFx.ring_wave(world, at, c, 0.95, 0.5, 3.0, 0.5)   # 몸을 감싸는 빛기둥
			_star(s, at + Vector3.UP * 1.1, c, 1.6, 0.2)
			_bits(s, 16, at + Vector3.UP * 1.1, Vector3.ZERO, c, 3.0, 9.0)
			Vfx.shock(world, at + Vector3.UP, 1.7, 0.3, 0.035)
		s.play(world, at.y, false, 1)
	# 두 빛이 엇갈려 지나간다
	var off := (pb - pa).cross(Vector3.UP).normalized() * 0.35
	UltFx.beam(world, pa + Vector3.UP * 1.35 + off, pb + Vector3.UP * 1.35 + off, SWAP_A, 0.42, 0.42, false, true, 0.05)
	UltFx.beam(world, pb + Vector3.UP * 0.85 - off, pa + Vector3.UP * 0.85 - off, SWAP_B, 0.42, 0.42, false, true, 0.05)
	SkillFx.flash_light(world, (pa + pb) * 0.5 + Vector3.UP * 1.5, SWAP_A, 2.6, 7.0, 0.3)


# ---------------- 벽 세우기 ----------------

## 땅을 뚫고 솟는다. xf = 벽 밑동, size = 벽 크기
static func wall_rise(world: Node, xf: Transform3D, size: Vector3) -> void:
	if world == null:
		return
	var feet := xf.origin
	var s := Vfx.Sprites.new()
	var rocks := Vfx.Rocks.new()
	var n := Vfx.count(16)
	for i in n:
		var u := (float(i) + 0.5) / float(n) - 0.5
		var out := 1.0 if i % 2 == 0 else -1.0
		var p := xf * Vector3(u * size.x * 1.05, 0.1, out * size.z * 0.55)
		var d := (xf.basis.z * out).normalized()
		UltFx._smoke(s, 2, p, d * 0.9 + Vector3.UP * 0.9, DUST.lerp(UltFx.ROCK, Vfx.rand(0.0, 0.5)), 0.95, 2.6, {"life": Vfx.rand(0.6, 1.1), "bright": 0.72})
		_bits(s, 1, p, Vector3.UP * 1.5, IRON, 3.0, 7.0)
		for j in Vfx.count(2):
			rocks.add(p, d * Vfx.rand(0.6, 2.6) + Vector3.UP * Vfx.rand(2.5, 6.5), Vfx.rand(0.04, 0.13), UltFx.ROCK.lerp(DUST, Vfx.rand(0.0, 0.7)), Vfx.rand(1.1, 2.0), 0.0, Vfx.rand(0.0, 0.5))
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, feet + Vector3.UP * 0.12, Vector3.ZERO, DUST, {"size": 0.6, "size2": maxf(size.x, size.z) * 0.95, "life": 0.6, "bright": 0.6})
	s.play(world, feet.y, false, 0)
	rocks.play(world)
	UltFx.crack(world, feet, IRON, maxf(size.x, size.z) * 0.75, 2.4)
	SkillFx.flash_light(world, feet + Vector3.UP * 0.8, IRON, 1.6, 5.0, 0.3)


## 맞아서 돌이 튄다
static func wall_chip(world: Node, at: Vector3, out: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	UltFx._smoke(s, 4, at, out, DUST, 0.65, 2.4, {"bright": 0.7, "life": 0.5})
	_bits(s, 8, at, out, IRON, 3.0, 8.0)
	s.add(Vfx.pick(Vfx.T_DIRT), Vfx.SMOKE, at, out * 0.5, UltFx.ROCK, {"size": 0.2, "size2": 0.7, "life": 0.3, "bright": 0.8})
	s.play(world, -1000.0, false, 1)
	_shards(world, at, 9, UltFx.ROCK, 4.5, out, 0.08)


## 무너진다. hard = 부서짐, 아니면 시간이 다 돼 가라앉음
static func wall_fall(world: Node, xf: Transform3D, size: Vector3, dir: Vector3, hard: bool) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	var k := 1.0 if hard else 0.55
	for i in Vfx.count(int(18 * k)):
		var p := xf * Vector3(Vfx.rand(-0.5, 0.5) * size.x, Vfx.rand(0.1, 0.9 if hard else 0.3) * size.y, Vfx.rand(-0.5, 0.5) * size.z)
		UltFx._smoke(s, 1, p, dir * 1.2 + Vector3.UP * 0.2, DUST.lerp(UltFx.ROCK, Vfx.rand(0.0, 0.6)), 1.15, 2.4 * k, {"life": Vfx.rand(0.7, 1.3), "delay": Vfx.rand(0.0, 0.2), "bright": 0.7})
		if hard:
			_bits(s, 1, p, dir, IRON, 3.0, 9.0)
	s.play(world, xf.origin.y, false, 0)
	if hard:
		var rocks := Vfx.Rocks.new()
		for i in Vfx.count(34):
			var p := xf * Vector3(Vfx.rand(-0.5, 0.5) * size.x, Vfx.rand(0.1, 1.0) * size.y, 0)
			rocks.add(p, dir * Vfx.rand(1.0, 6.0) + UltFx._dir() * 1.6 + Vector3.UP * Vfx.rand(0.5, 3.0), Vfx.rand(0.06, 0.22), UltFx.ROCK.lerp(DUST, Vfx.rand(0.0, 0.7)), Vfx.rand(1.2, 2.2), 0.0, Vfx.rand(0.0, 0.4))
		rocks.play(world)
		Vfx.shock(world, xf.origin + Vector3.UP * size.y * 0.5, 2.0, 0.3, 0.03)


# ---------------- 스킬 훔치기 ----------------

## from(상대) 에게서 연두 불꽃이 뜯겨 to(훔친 쪽) 로 딸려 온다
static func steal(world: Node, from: Vector3, to: Vector3, fp := false) -> void:
	if world == null:
		return
	var a := from + Vector3.UP * 1.2
	var b := to + Vector3.UP * (1.2 if not fp else 0.7)
	UltFx.beam(world, a, b, STEAL, 0.5, 0.35, true)
	var s := Vfx.Sprites.new()
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, a, Vector3.ZERO, STEAL, {"size": 0.4, "size2": 1.3, "life": 0.2, "bright": 1.5})
	_bits(s, 14, a, (b - a).normalized(), STEAL, 3.0, 8.0)
	for i in Vfx.count(26):
		var life := Vfx.rand(0.3, 0.5)
		var p := a + UltFx._dir(-1.0) * 0.55
		var q := a.lerp(b, 0.8 if fp else 1.0) + UltFx._dir(-1.0) * 0.2
		var late := Vfx.rand(0.0, 0.28)
		# 빨려 오는 기운: 작은 불꽃 꼬리가 달린 긴 빛줄기들
		if i % 2 == 0:
			s.add(Vfx.pick(GiantFx.FLAMES), Vfx.FIRE, p, (q - p) / life, STEAL, {"size": 0.3, "size2": 0.1, "life": life, "delay": late, "spin": 4.0, "bright": 0.7})
		s.add(Vfx.T_STREAK, Vfx.GLOW, p, (q - p) / life, STEAL, {"size": 0.2, "size2": 0.08, "life": life, "delay": late, "stretch": 0.32, "bright": 2.6})
	# 훔친 스킬 덩어리 하나가 마지막에 끌려온다
	for k in 3:
		s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, a, (b - a) / 0.42, STEAL, {"size": 0.55 - 0.12 * k, "size2": 0.4 - 0.1 * k, "life": 0.42, "delay": 0.1 + 0.03 * k, "spin": 6.0, "bright": 2.2})
	if not fp:
		s.add(Vfx.T_STAR, Vfx.GLOW, b, Vector3.ZERO, STEAL, {"size": 0.3, "size2": 1.2, "life": 0.25, "delay": 0.4, "rot": 0.0, "bright": 1.8})
	s.play(world, -1000.0, false, 2)
	UltFx.ring_wave(world, to, STEAL, 1.6, 0.5, 0.7, 0.5)
	SkillFx.ring(world, to + Vector3.UP * 0.08, STEAL, 1.5, 0.45)
	SkillFx.flash_light(world, a, STEAL, 2.0, 4.5, 0.3)


# ---------------- 갈고리, 뛰기 ----------------

## 갈고리가 박힌 자리
static func hook_hit(world: Node, at: Vector3, normal: Vector3) -> void:
	if world == null:
		return
	normal = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var s := Vfx.Sprites.new()
	_star(s, at + normal * 0.08, HOOK, 0.75, 0.18)
	UltFx._smoke(s, 4, at + normal * 0.1, normal, DUST, 0.5, 2.0, {"bright": 0.65, "life": 0.5})
	_bits(s, 14, at, normal * 1.2, HOOK, 3.0, 8.0)
	s.play(world, -1000.0, false, 1)
	SkillFx.ring(world, at + normal * 0.05, HOOK, 0.95, 0.35, normal)
	_shards(world, at, 6, UltFx.ROCK, 3.5, normal, 0.06)


## 공중에서 한 번 더 뛴다 (이중 점프). big = 갈고리 슈퍼 점프·부채 띄우기
static func air_jump(world: Node, feet: Vector3, c := AIR, big := false) -> void:
	if world == null:
		return
	var k := 1.35 if big else 1.0
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, feet + Vector3.UP * 0.02, Vector3.DOWN * 0.8, MIST, {"size": 0.25 * k, "size2": 1.25 * k, "life": 0.42, "bright": 0.85})
	for i in Vfx.count(int(12 * k)):
		var a := Vfx.rand(0.0, TAU)
		s.add(Vfx.T_STREAK, Vfx.GLOW, feet + Vector3(cos(a), 0, sin(a)) * 0.35, Vector3(cos(a) * 1.5, -Vfx.rand(3.0, 7.0), sin(a) * 1.5), c,
				{"size": 0.05, "size2": 0.012, "life": Vfx.rand(0.15, 0.32), "stretch": 0.4, "drag": 2.0, "bright": 3.0})
	s.play(world, -1000.0, false, 1)
	SkillFx.ring(world, feet, c, 1.15 * k, 0.4)
	UltFx.ring_wave(world, feet - Vector3.UP * 0.1, c, 0.25, 0.95 * k, 0.3 * k, 0.3)


## 벽타기: 발이 차는 자리의 먼지
static func wall_puff(world: Node, at: Vector3, normal: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	UltFx._smoke(s, 2, at, normal * 0.8, DUST.lerp(MIST, 0.4), 0.34, 1.3, {"bright": 0.6, "life": 0.4})
	_bits(s, 2, at, normal, AIR, 1.5, 4.0)
	s.play(world, -1000.0, false, 0)
