class_name UltFx
extends RefCounted
## 대검 말고 나머지 필살기 14종의 이펙트 (2026-12). 플레이어와 AI, 온라인 상대가 같이 쓴다. 판정은 여기 없다.
## 터지는 소리(ult_*)는 여기서 낸다: 화면과 같은 순간에 나고, 누가 쓰든 같다 (소리는 tools/audio/ult_sounds.py).
## 무기마다 색과 모양이 다르다 (STYLE). 모으기(cast) → 터지기(무기별 함수) → 맞음(hit) → 남는 흔적(crack·연기·불티).
##
##   한손검  얼음빛 검광      쌍단검  진분홍 그림자 베기   대낫    짙은 보라 영혼불    사슬낫  진홍 소용돌이
##   수리검  물빛 칼날 고리   맨몸    불주먹               망치    흙먼지와 돌, 갈라진 땅  창   번개 두른 빛의 창
##   봉      초록 회전 바람   방패    상아빛 육각 방벽     활      짙은 파랑 관통 빛줄기   권총 총구 불꽃과 화약 연기
##   마법    하늘빛 벼락      쌍부채  옥빛 회오리
##
## 렉 걱정: 조각은 Vfx.Sprites 하나(그리기 한 번), 나머지는 셰이더 판 몇 장. 난수는 Vfx.rng 만.

const FISSURE := preload("res://scripts/shaders/fx_fissure.gdshader")
const SLASH := preload("res://scripts/shaders/fx_slash.gdshader")
const BEAM := preload("res://scripts/shaders/fx_beam.gdshader")
const SPIN := preload("res://scripts/shaders/fx_spin.gdshader")
const TUBE := preload("res://scripts/shaders/fx_tube.gdshader")
const SHIELD := preload("res://scripts/shaders/fx_shield.gdshader")

const DUST := Color(0.60, 0.47, 0.33)
const ROCK := Color(0.47, 0.38, 0.28)
const HOT := Color(1.0, 0.45, 0.1)   # 막 튀어 오른 돌의 열기

## c 주된 빛, deep 어두운 쪽(연기·잔불), arms 발밑 고리의 날 수, bit 튀는 조각 그림
const STYLE := {
	"colossus": {"c": Color(1.0, 0.60, 0.13), "deep": Color(0.56, 0.38, 0.22), "arms": 2.0, "bit": Vfx.T_DOT},   # 대검 (GiantFx) 색 미리 보기용
	"vow": {"c": Color(0.36, 0.68, 1.0), "deep": Color(0.62, 0.76, 0.92), "arms": 2.0, "bit": Vfx.T_STREAK},
	"dance": {"c": Color(1.0, 0.16, 0.58), "deep": Color(0.20, 0.05, 0.17), "arms": 5.0, "bit": Vfx.T_STREAK},
	"javelin": {"c": Color(1.0, 0.80, 0.22), "deep": Color(0.70, 0.60, 0.42), "arms": 1.0, "bit": Vfx.T_BOLT},
	"spinwall": {"c": Color(0.22, 0.95, 0.42), "deep": Color(0.56, 0.68, 0.50), "arms": 2.0, "bit": Vfx.T_STREAK},
	"orbit": {"c": Color(0.12, 0.80, 0.95), "deep": Color(0.55, 0.62, 0.72), "arms": 6.0, "bit": Vfx.T_STREAK},
	"meteor": {"c": Color(1.0, 0.46, 0.08), "deep": Color(0.20, 0.13, 0.10), "arms": 3.0, "bit": Vfx.T_DOT},
	"vortex": {"c": Color(1.0, 0.13, 0.16), "deep": Color(0.27, 0.07, 0.07), "arms": 1.0, "bit": Vfx.T_STREAK},
	"snipe": {"c": Color(0.16, 0.36, 1.0), "deep": Color(0.30, 0.38, 0.62), "arms": 4.0, "bit": Vfx.T_STREAK},
	"leap": {"c": Color(1.0, 0.56, 0.14), "deep": DUST, "arms": 4.0, "bit": Vfx.T_DOT},
	"gundance": {"c": Color(1.0, 0.70, 0.20), "deep": Color(0.62, 0.61, 0.60), "arms": 3.0, "bit": Vfx.T_STREAK},
	"bolt": {"c": Color(0.30, 0.62, 1.0), "deep": Color(0.34, 0.38, 0.52), "arms": 6.0, "bit": Vfx.T_BOLT},
	"bulwark": {"c": Color(1.0, 0.76, 0.30), "deep": Color(0.72, 0.62, 0.45), "arms": 6.0, "bit": Vfx.T_DOT},
	"reap": {"c": Color(0.50, 0.14, 1.0), "deep": Color(0.13, 0.06, 0.24), "arms": 2.0, "bit": Vfx.T_DOT},
	"tempest": {"c": Color(0.22, 0.90, 0.80), "deep": Color(0.66, 0.78, 0.74), "arms": 3.0, "bit": Vfx.T_STREAK},
}

static var _meshes := {}


## 지금부터 만드는 이펙트의 주인: 그 사람이 숙련도로 연 이펙트 색을 입힌다 (WeaponMastery). null = 기본 색.
## 두 사람 이펙트가 번갈아 나오므로, 이펙트를 만드는 곳은 부르기 바로 앞에서 늘 use 를 부른다.
static var _paint := {}

static func use(who: Node) -> void:
	var b = who.get("build") if is_instance_valid(who) else null
	_paint = WeaponMastery.COLORS.get(b.paint.fx, {}) if b is CharacterBuild else {}


## 숙련도 색을 입힌 빛·연기 색 (기본 색이면 그대로). 흙먼지·연기는 제 색을 반쯤 남긴다
static func glow(c: Color) -> Color:
	return _paint.get("c", c)


## 튀는 불티 색 (오로라는 두 번째 색)
static func spark(c: Color) -> Color:
	return _paint.get("c2", _paint.get("c", c))


static func shade(deep: Color) -> Color:
	return deep.lerp(_paint.deep, 0.6) if not _paint.is_empty() else deep


static func style(effect: String) -> Dictionary:
	var st: Dictionary = STYLE.get(effect, STYLE.vow)
	if _paint.is_empty():
		return st
	st = st.duplicate()
	st.c = glow(st.c)
	st.deep = shade(st.deep)
	return st


static func color(effect: String) -> Color:
	return style(effect).c


# ---------------- 메시 (한 번 만들어 두고 같이 쓴다) ----------------

static func _mesh(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


## 바닥에 눕는 사각판. UV2 = -1~1
static func disc_mesh() -> Mesh:
	return _mesh("disc", func(): return GiantFx._flat_quad(1.0))


## 빛줄기용 띠. 자리는 셰이더가 정한다
static func _beam_mesh() -> Mesh:
	return _mesh("beam", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: float in [0.0, 1.0]:
			for u: float in [0.0, 1.0]:
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(u, 0, v))
		GiantFx._strip_index(st, 2)
		return st.commit())


## 둥근 벽: 아래 반지름 r0, 위 반지름 1, 높이 1. bow 는 허리가 들어간 정도
static func tube_mesh(r0: float, bow := 0.0) -> Mesh:
	return _mesh("tube%.2f_%.2f" % [r0, bow], func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 33
		var rows := 7 if bow > 0.0 else 2
		for j in rows - 1:
			for i in n:
				var a := TAU * float(i) / float(n - 1)
				for e in 2:
					var v := float(j + e) / float(rows - 1)
					var r := lerpf(r0, 1.0, pow(v, 1.0 + bow))
					st.set_uv(Vector2(float(i) / float(n - 1), v))
					st.set_normal(Vector3(cos(a), 0, sin(a)))
					st.add_vertex(Vector3(cos(a) * r, v, sin(a) * r))
			GiantFx._strip_index(st, n, j * n * 2)
		return st.commit())


## 반지름 1 짜리 옆으로 누운 호 (XZ 평면, 앞 = -Z, 오른쪽 → 왼쪽). inner = 안쪽 반지름
static func arc_mesh(deg: float, inner: float) -> Mesh:
	return _mesh("arc%d_%.2f" % [int(deg), inner], func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 30
		for i in n:
			var u := float(i) / float(n - 1)
			var a := deg_to_rad(lerpf(deg * 0.5, -deg * 0.5, u))
			for v: float in [0.0, 1.0]:
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(sin(a), 0, -cos(a)) * lerpf(inner, 1.0, v))
		GiantFx._strip_index(st, n)
		return st.commit())


## 날아가는 초승달: 바깥 날에서 안쪽으로 위아래로 벌어지는 두 장 (맞는 쪽·쏜 쪽에서 봐도 얇은 선으로 안 보이게)
static func _moon_mesh() -> Mesh:
	return _mesh("moon", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 26
		var j := 0
		for s: float in [-1.0, 1.0]:
			for i in n:
				var u := float(i) / float(n - 1)
				var a := deg_to_rad(lerpf(82.0, -82.0, u))
				for v: float in [0.0, 1.0]:
					st.set_uv(Vector2(u, v))
					st.add_vertex(Vector3(sin(a), 0, -cos(a)) * lerpf(0.35, 1.0, v) + Vector3.UP * s * (1.0 - v) * 0.42 * sin(u * PI))
			GiantFx._strip_index(st, n, j * n * 2)
			j += 1
		return st.commit())


## 살짝 휜 육각 방패 (앞 = -Z). UV2 = -1~1
static func _shield_mesh() -> Mesh:
	return _mesh("shield", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings := 5
		for r in rings:
			for i in 6:
				for t in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i], [r + 1, i + 1], [r, i + 1]]:
					var k := float(t[0]) / float(rings)
					var a := TAU * float(t[1]) / 6.0
					var p := Vector2(cos(a), sin(a)) * k
					st.set_uv2(p)
					st.add_vertex(Vector3(p.x, p.y, 0.34 * p.length_squared()))
		return st.commit())


# ---------------- 재료 ----------------

static func _look(dir: Vector3) -> Basis:
	dir = dir.normalized()
	return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)


## 값을 넣고 재질을 돌려준다 (트윈하려면 처음 값이 있어야 한다)
static func _vals(mi: MeshInstance3D, vals: Dictionary) -> ShaderMaterial:
	var m := mi.material_override as ShaderMaterial
	GiantFx._start_values(m, vals)
	return m


## 빛줄기(bolt=false) / 번개(bolt=true). 뻗는 데 grow 초, 뒤에서부터 지워지게 하려면 wipe
static func beam(world: Node, a: Vector3, b: Vector3, c: Color, width: float, life: float, bolt := false, wipe := false, grow := 0.0) -> MeshInstance3D:
	if world == null or a.distance_to(b) < 0.05:
		return null
	var mi := Vfx.plane(world, _beam_mesh(), BEAM, c, 3)
	mi.top_level = true
	mi.global_transform = Transform3D.IDENTITY
	mi.custom_aabb = AABB(a, Vector3.ZERO).expand(b).grow(width)
	var m := _vals(mi, {"a": a, "b": b, "width": width, "fade": 1.0, "tail": 0.0, "head": 0.0 if grow > 0.0 else 1.0,
			"bolt": 1.0 if bolt else 0.0, "seed": Vfx.rand(0.0, 50.0)})
	var tw := mi.create_tween()
	if grow > 0.0:
		tw.tween_property(m, "shader_parameter/head", 1.0, grow).from(0.0)
	tw.tween_property(m, "shader_parameter/fade", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
	if wipe:
		tw.parallel().tween_property(m, "shader_parameter/tail", 1.0, life).from(0.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)
	return mi


## 바닥에서 솟아 퍼지는 고리 파동
static func ring_wave(world: Node, pos: Vector3, c: Color, r0: float, r1: float, height: float, life: float) -> void:
	if world == null:
		return
	var mi := Vfx.plane(world, tube_mesh(0.86), TUBE, c, 1)
	mi.global_position = pos + Vector3.UP * 0.02
	mi.scale = Vector3(r0, height * 0.6, r0)
	var m := _vals(mi, {"mode": 1, "fade": 1.0, "seed": Vfx.rand(0.0, 50.0)})
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(r1, height, r1), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "shader_parameter/fade", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## 바닥에 둥글게 갈라져 식어 가는 금
static func crack(world: Node, pos: Vector3, c: Color, radius: float, life := 2.6) -> void:
	if world == null:
		return
	var mi := Vfx.plane(world, _mesh("crack", func(): return GiantFx._flat_quad(4.0)), FISSURE, c, -3)
	mi.global_position = pos + Vector3.UP * 0.05
	mi.scale = Vector3(radius / 3.6, 1, radius / 3.6)
	var m := _vals(mi, {"radial": true, "seed": Vfx.rand(0.0, 40.0), "front": 1.0, "heat": 1.0, "amount": 1.0})
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/front", 3.6, 0.12).from(1.0)
	tw.parallel().tween_property(m, "shader_parameter/heat", 0.0, life * 0.75).from(1.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "shader_parameter/amount", 0.0, life * 0.25)
	tw.tween_callback(mi.queue_free)


## 지나가는 베기 호. xf 의 앞(-Z)을 오른쪽에서 왼쪽으로 가른다
static func slash(world: Node, xf: Transform3D, c: Color, deg := 150.0, inner := 0.45, sweep := 0.08, life := 0.3, delay := 0.0) -> void:
	if world == null:
		return
	var mi := Vfx.plane(world, arc_mesh(deg, inner), SLASH, c, 2)
	mi.top_level = true
	mi.global_transform = xf
	var m := _vals(mi, {"head": 0.0, "fade": 1.0, "seed": Vfx.rand(0.0, 50.0)})
	var tw := mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(m, "shader_parameter/head", 1.05, sweep).from(0.0)
	tw.tween_property(m, "shader_parameter/fade", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


## 도는 원판을 parent 에 붙인다. spin_disc 를 움직이려면 shader_parameter/phase 를 바꾼다
static func spin_disc(parent: Node, c: Color, radius: float, vals: Dictionary, order := 1) -> MeshInstance3D:
	var mi := Vfx.plane(parent, disc_mesh(), SPIN, c, order)
	mi.scale = Vector3(radius, 1, radius)
	var v := {"phase": 0.0, "amount": 1.0, "flash": 0.0}
	v.merge(vals, true)
	_vals(mi, v)
	return mi


static func _dir(up := -0.3) -> Vector3:
	return Vector3(Vfx.rand(-1, 1), Vfx.rand(up, 1), Vfx.rand(-1, 1)).normalized()


## 사방으로 튀는 빛 조각
static func _bits(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, v0: float, v1: float, o := {}) -> void:
	_bits2(s, n, pos, along, c, spark(c), v0, v1, o)   # 두 색짜리 숙련도 색이면 반은 두 번째 색


## 두 색을 직접 정하는 빛 조각. 스킬은 이것을 쓴다: 앞사람의 숙련도 색이 묻지 않게
static func _bits2(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, c2: Color, v0: float, v1: float, o := {}) -> void:
	for i in Vfx.count(n):
		var d := (_dir() + along).normalized()
		var opt := {"size": 0.075, "size2": 0.018, "life": Vfx.rand(0.2, 0.5), "stretch": 0.32, "grav": 10.0, "drag": 2.2, "bright": 3.6}
		opt.merge(o, true)
		s.add(Vfx.T_STREAK, Vfx.GLOW, pos, d * Vfx.rand(v0, v1), c if i % 2 == 0 else c2, opt)


static func _smoke(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, size: float, speed: float, o := {}) -> void:
	for i in Vfx.count(n):
		var opt := {"size": size * 0.4, "size2": size * Vfx.rand(0.8, 1.3), "life": Vfx.rand(0.5, 1.0), "drag": 3.2, "spin": Vfx.rand(-1.2, 1.2), "bright": 0.7}
		opt.merge(o, true)
		s.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, pos + _dir() * size * 0.2, (_dir(-0.1) + along) * speed * Vfx.rand(0.5, 1.1), c, opt)


static func _flames(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, size: float, speed: float, o := {}) -> void:
	for i in Vfx.count(n):
		var opt := {"size": size * 0.4, "size2": size * Vfx.rand(0.8, 1.2), "life": Vfx.rand(0.25, 0.45), "drag": 3.0, "spin": Vfx.rand(-2, 2), "bright": 1.0}
		opt.merge(o, true)
		s.add(Vfx.pick(GiantFx.FLAMES), Vfx.FIRE, pos + _dir() * size * 0.2, (_dir(-0.1) + along) * speed * Vfx.rand(0.5, 1.1), c, opt)


## 바닥에 깔리는 먼지 고리 + 사방으로 밀려나는 먼지
static func _dust_ring(s: Vfx.Sprites, pos: Vector3, c: Color, radius: float, puffs: int) -> void:
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, pos + Vector3.UP * 0.12, Vector3.ZERO, c, {"size": radius * 0.25, "size2": radius, "life": 0.6, "bright": 0.6})
	var n := Vfx.count(puffs)
	for i in n:
		var a := TAU * (float(i) + Vfx.rand(-0.3, 0.3)) / float(n)
		var d := Vector3(cos(a), 0, sin(a))
		s.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, pos + d * radius * 0.2 + Vector3.UP * 0.2, d * radius * Vfx.rand(1.6, 2.6) + Vector3.UP * Vfx.rand(0.3, 1.2), c,
				{"size": radius * 0.12, "size2": radius * Vfx.rand(0.26, 0.4), "life": Vfx.rand(0.6, 1.1), "drag": 3.2, "spin": Vfx.rand(-1, 1), "bright": 0.7})


## 빨려 드는 빛줄기 (따라다닌다)
class Charge extends Node3D:
	var c := Color.WHITE
	var grow := 1.0           # 다 모이는 데 걸리는 시간
	var far := 1.6
	var _pull: Vfx.Sprites
	var _t := 0.0

	func _ready() -> void:
		_pull = Vfx.Sprites.new()
		for i in Vfx.count(30):
			var d := UltFx._dir(-1.0)
			var life := Vfx.rand(0.25, 0.5)
			var r := far * Vfx.rand(0.5, 1.0)
			_pull.add(Vfx.T_STREAK, Vfx.GLOW, d * r, -d * r / life, c,
					{"size": 0.06, "size2": 0.015, "life": life, "delay": Vfx.rand(0.0, 0.5), "stretch": 0.9, "bright": 3.0})
		_pull.add(Vfx.T_STAR, Vfx.GLOW, Vector3.ZERO, Vector3.ZERO, c, {"size": 0.12, "size2": 0.34, "life": 0.3, "rot": 0.0, "bright": 1.8})
		_pull.play(get_tree().current_scene if get_tree().current_scene else get_tree().root, -1000.0, true, 3)
		_pull.strength(0.0)

	func _process(delta: float) -> void:
		_t += delta
		if is_instance_valid(_pull):
			_pull.follow(global_position)
			_pull.strength(clampf(_t / maxf(grow, 0.01), 0.15, 1.0))

	func _exit_tree() -> void:
		if is_instance_valid(_pull):
			_pull.fade_out = 0.15


static func charge(parent: Node3D, effect: String, grow := 1.0) -> Charge:
	var ch := Charge.new()
	ch.c = color(effect)
	ch.grow = grow
	parent.add_child(ch)
	if effect == "snipe":
		Audio.loop_on(ch, "ult_draw_loop", 0.0, maxf(grow * 0.6, 0.2))   # 당길수록 팽팽하게
	return ch


# ---------------- 발동 ----------------

static func cast(who: Node3D, effect: String) -> void:
	var world := who.get_parent()
	var st := style(effect)
	var c: Color = st.c
	var deep: Color = st.deep
	var p := who.global_position
	# 발밑에서 날개처럼 도는 빛의 고리
	var disc := spin_disc(who, c, 0.5, {"arms": st.arms, "band": 0.84, "band_w": 0.14, "tail": 1.8, "fill": 0.9, "twist": 6.0}, -2)
	disc.position.y = 0.06
	var m := disc.material_override as ShaderMaterial
	var tw := disc.create_tween().set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(1.75, 1, 1.75), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(m, "shader_parameter/phase", 9.0, 0.75).from(0.0).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "shader_parameter/amount", 0.0, 0.3).from(1.0).set_delay(0.45)
	tw.chain().tween_callback(disc.queue_free)
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, p + Vector3.UP * 0.1, Vector3.ZERO, deep.lerp(DUST, 0.4), {"size": 0.4, "size2": 1.9, "life": 0.5, "bright": 0.6})
	# 떠오르는 빛 가루
	for i in Vfx.count(26):
		var a := Vfx.rand(0.0, TAU)
		var r := Vfx.rand(0.4, 1.6)
		s.add(Vfx.T_DOT, Vfx.GLOW, p + Vector3(cos(a) * r, 0.05, sin(a) * r), Vector3(-sin(a) * 1.6, Vfx.rand(1.5, 4.0), cos(a) * 1.6), c,
				{"size": 0.055, "size2": 0.012, "life": Vfx.rand(0.35, 0.7), "delay": Vfx.rand(0.0, 0.2), "stretch": 0.6, "bright": 3.6})
	match effect:
		"dance", "reap":
			_smoke(s, 9, p + Vector3.UP * 0.3, Vector3.UP * 0.5, deep, 0.9, 1.8, {"bright": 0.8})
		"meteor":
			_flames(s, 9, p + Vector3.UP * 0.25, Vector3.UP * 0.9, c, 0.75, 2.2)
		"javelin", "bolt":
			for i in Vfx.count(8):
				s.add(Vfx.T_BOLT, Vfx.GLOW, p + Vector3.UP * Vfx.rand(0.3, 1.9) + _dir(-1.0) * 0.7, Vector3.ZERO, c,
						{"size": 0.32, "size2": 0.42, "life": 0.09, "delay": Vfx.rand(0.0, 0.4), "bright": 2.6})
		"leap", "bulwark":
			_dust_ring(s, p, deep, 1.6, 8)
		"spinwall", "tempest":
			funnel(who, c, 0.95, 2.1, 0.55)
		"gundance":
			_smoke(s, 5, p + Vector3.UP * 0.2, Vector3.ZERO, deep, 0.8, 1.8, {"bright": 0.4})
	s.play(world, p.y, false, 1)
	SkillFx.flash_light(world, p + Vector3.UP * 1.4, c, 2.0, 6.0, 0.4)


## 잠깐 감아 오르는 회오리 (몸 둘레)
static func funnel(parent: Node3D, c: Color, radius: float, height: float, life: float) -> void:
	var mi := Vfx.plane(parent, tube_mesh(0.45, 0.6), TUBE, c, 1)
	mi.scale = Vector3(radius * 0.4, height * 0.4, radius * 0.4)
	var m := _vals(mi, {"mode": 0, "fade": 1.0, "seed": Vfx.rand(0.0, 50.0)})
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, height, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "shader_parameter/fade", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


# ---------------- 맞음 ----------------

static func hit(world: Node, effect: String, pos: Vector3, away: Vector3, power: float) -> void:
	if world == null:
		return
	var st := style(effect)
	var c: Color = st.c
	var s := Vfx.Sprites.new()
	var big := power >= 0.7
	s.add(Vfx.T_STAR_X if big else Vfx.T_STAR, Vfx.GLOW, pos, Vector3.ZERO, c, {"size": 1.25 * power, "size2": 0.4, "life": 0.15, "rot": Vfx.rand(-0.4, 0.4), "bright": 2.0})
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, c, {"size": 0.4 * power, "size2": 1.2 * power, "life": 0.18, "bright": 1.6})
	_bits(s, 8 + int(12.0 * power), pos, away * 0.9, c, 4.0, 11.0)
	match effect:
		"meteor":
			_flames(s, 4, pos, away, c, 0.75 * power, 3.0)
			_smoke(s, 2, pos, away, st.deep, 0.8 * power, 2.0, {"delay": 0.08, "bright": 0.6})
		"dance", "reap", "vortex":
			_flames(s, 3, pos, away, c, 0.7 * power, 3.0)
			_smoke(s, 3, pos, away, st.deep, 0.9 * power, 2.4, {"bright": 0.8})
		"javelin", "bolt":
			for i in Vfx.count(5):
				s.add(Vfx.T_BOLT, Vfx.GLOW, pos + _dir(-1.0) * 0.45 * power, Vector3.ZERO, c, {"size": 0.35 * power, "size2": 0.6 * power, "life": 0.08, "delay": Vfx.rand(0.0, 0.2), "bright": 3.0})
		"leap", "bulwark", "spinwall", "tempest", "gundance":
			_smoke(s, 4, pos, away, st.deep, 0.8 * power, 2.6)
	s.play(world, -1000.0, false, 3)
	if big:
		hit_sound(pos, power)
		Vfx.shock(world, pos, 1.3 * power, 0.26, 0.026)
		SkillFx.flash_light(world, pos, c, 1.6 + power, 3.5 + 2.0 * power, 0.22)


## 제대로 맞은 한 방 밑에 까는 묵직한 소리. 셀수록 크고 낮다 (잘게 여러 번 때리는 것은 무기 소리만)
static func hit_sound(pos: Vector3, power: float) -> void:
	Audio.play("ult_hit", pos, lerpf(-5.0, 0.0, clampf(power - 0.5, 0.0, 1.0)), clampf(1.25 - 0.22 * power, 0.88, 1.12))


## 막아낸 자리: 방패·봉이 튕겨 내는 빛
static func block(world: Node, effect: String, pos: Vector3, out: Vector3) -> void:
	if world == null:
		return
	var c := color(effect)
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR_X, Vfx.GLOW, pos, Vector3.ZERO, c, {"size": 0.9, "size2": 0.3, "life": 0.16, "bright": 2.2})
	_bits(s, 18, pos, out * 1.2, c, 4.0, 10.0)
	s.play(world, -1000.0, false, 3)
	Vfx.shock(world, pos, 1.0, 0.22, 0.025)


# ---------------- 한손검: 맹세의 반격 ----------------

## 받아칠 자세: 칼 둘레로 얼음빛 고리가 조여 든다
static func vow_stance(world: Node, feet: Vector3) -> void:
	var c := color("vow")
	ring_wave(world, feet, c, 1.7, 0.7, 0.7, 0.45)
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR, Vfx.GLOW, feet + Vector3.UP * 1.35, Vector3.ZERO, c, {"size": 1.0, "size2": 0.15, "life": 0.28, "rot": 0.0, "bright": 2.4})
	s.play(world, feet.y, false, 3)


## 받아친 순간: 칼끝에서 터지는 별빛
static func parry(world: Node, pos: Vector3) -> void:
	var c := color("vow")
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR, Vfx.GLOW, pos, Vector3.ZERO, c, {"size": 1.1, "size2": 0.3, "life": 0.25, "rot": 0.0, "bright": 2.4})
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, c, {"size": 0.3, "size2": 1.1, "life": 0.2, "bright": 1.8})
	_bits(s, 30, pos, Vector3.UP * 0.3, c, 4.0, 12.0)
	s.play(world, -1000.0, false, 3)
	Vfx.shock(world, pos, 1.8, 0.3, 0.035)
	SkillFx.flash_light(world, pos, c, 3.0, 5.0, 0.25)
	Audio.play("ult_parry", pos)


## 순간이동하며 베고 지나간 자리
static func dash_trail(world: Node, effect: String, a: Vector3, b: Vector3) -> void:
	var c := color(effect)
	beam(world, a, b, c, 0.38, 0.28, false, true)
	var s := Vfx.Sprites.new()
	var deep: Color = style(effect).deep
	var n := Vfx.count(6)
	for i in n:
		var p := a.lerp(b, (float(i) + 0.5) / float(n))
		if effect == "vow":
			_bits(s, 4, p, (b - a).normalized() * 1.5, c, 1.0, 5.0, {"grav": 0.0})
		else:
			_smoke(s, 1, p, (b - a).normalized() * 0.6, deep, 0.75, 1.0, {"life": Vfx.rand(0.3, 0.55), "bright": 0.8})
	s.play(world, -1000.0, false, 1)


## X 자 베기: 엇갈린 큰 칼자국 둘
static func cross(world: Node, effect: String, at: Vector3, face: Vector3, radius := 1.7) -> void:
	if world == null:
		return
	face.y = 0
	face = face.normalized() if face.length() > 0.01 else Vector3.FORWARD
	var c := color(effect)
	var base := _look(face)
	var i := 0
	for roll: float in [52.0, 128.0]:
		var b := base * Basis(Vector3.BACK, deg_to_rad(roll))
		slash(world, Transform3D(b.scaled(Vector3.ONE * radius), at - face * radius * 0.62), c, 130.0, 0.55, 0.06, 0.34, 0.05 * i)
		var ax := b.x.normalized()
		beam(world, at + ax * radius * 0.95, at - ax * radius * 0.95, c, 0.16, 0.26)
		i += 1
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR_X, Vfx.GLOW, at, Vector3.ZERO, c, {"size": 1.7, "size2": 0.5, "life": 0.18, "rot": 0.0, "bright": 1.9})
	_bits(s, 26, at, face * 0.7, c, 5.0, 13.0)
	s.play(world, -1000.0, false, 3)
	Vfx.shock(world, at, 2.0, 0.3, 0.035)
	SkillFx.flash_light(world, at, c, 2.6, 5.0, 0.28)
	Audio.play("ult_cross", at)


## 날아가는 초승달 검기를 parent 에 붙인다 (앞 = -Z)
static func moon(parent: Node3D, c: Color, radius := 1.75) -> ShaderMaterial:
	var mi := Vfx.plane(parent, _moon_mesh(), SLASH, c, 2)
	mi.scale = Vector3.ONE * radius
	mi.position.z = radius * 0.55
	mi.rotation.z = deg_to_rad(24.0)   # 비스듬히: 옆에서도 앞에서도 면이 보인다
	return _vals(mi, {"head": 1.0, "fade": 1.0, "even": true, "seed": Vfx.rand(0.0, 50.0)})


## 곧게 날아가는 것 뒤에 남는 빛 가루와 연기. 미리 다 뿌려 두고 시간에 맞춰 나온다. 멈추면 cut
static func flight(world: Node, effect: String, from: Vector3, dir: Vector3, speed: float, time: float, spread: float) -> Vfx.Sprites:
	var st := style(effect)
	var side := _look(dir).x
	var s := Vfx.Sprites.new()
	var n := Vfx.count(int(clampf(speed * time * 4.0, 16.0, 84.0)))
	for i in n:
		var t := time * float(i) / float(n)
		var p := from + dir * speed * t + side * Vfx.rand(-spread, spread) + Vector3.UP * Vfx.rand(-0.15, 0.15)
		s.add(Vfx.T_STREAK, Vfx.GLOW, p, dir * Vfx.rand(1.0, 6.0) + _dir(-1.0) * 1.0, st.c,
				{"size": 0.07, "size2": 0.015, "life": Vfx.rand(0.3, 0.6), "delay": t, "stretch": 0.5, "drag": 2.0, "bright": 3.4})
	s.play(world, -1000.0, false, 1)
	return s


static func cut(s: Vfx.Sprites) -> void:
	if is_instance_valid(s):
		s.stop()


## 날아가던 것이 벽에 부딪혀 부서진다
static func shatter(world: Node, effect: String, pos: Vector3, out: Vector3, power := 1.0) -> void:
	if world == null:
		return
	var st := style(effect)
	var s := Vfx.Sprites.new()
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, st.c, {"size": 0.4 * power, "size2": 1.1 * power, "life": 0.18, "bright": 1.8})
	_bits(s, int(16 * power), pos, out, st.c, 3.0, 9.0)
	_smoke(s, int(5 * power), pos, out, DUST, 0.8 * power, 2.4)
	s.play(world, -1000.0, false, 2)
	Audio.play("ult_shatter", pos, linear_to_db(clampf(power, 0.3, 1.5)))


# ---------------- 쌍단검: 그림자 연무 ----------------

## 한 번 옮겨 가 베기. last 는 마지막 X 자
static func dance_cut(world: Node, from: Vector3, to: Vector3, target: Vector3, i: int, last: bool) -> void:
	if world == null:
		return
	var c := color("dance")
	dash_trail(world, "dance", from, to)
	var face := target - to
	face.y = 0
	if last:
		cross(world, "dance", target, face, 1.9)
		return
	Audio.play("ult_cut", to, 0.0, 0.94 + 0.05 * i)
	# 매번 다른 기울기로 벤다
	var b := _look(face if face.length() > 0.05 else Vector3.FORWARD) * Basis(Vector3.BACK, deg_to_rad([24.0, -32.0, 78.0, -64.0][i % 4]))
	slash(world, Transform3D(b.scaled(Vector3.ONE * 1.7), to + Vector3.UP * 0.05), c, 165.0, 0.5, 0.05, 0.26)


# ---------------- 창: 번개 창 ----------------

## 날아가는 창에 두르는 빛 (앞 = -Z)
static func spear_aura(parent: Node3D) -> void:
	var c := color("javelin")
	var mi := Vfx.plane(parent, tube_mesh(0.02, 0.5), TUBE, c, 2)
	# 창끝(-Z)에서 뒤로 벌어지는 원뿔
	mi.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)).scaled_local(Vector3(0.42, 3.4, 0.42)), Vector3(0, 0, -1.45))
	_vals(mi, {"mode": 0, "fade": 1.0, "spin": 4.0, "twist": 1.6, "seed": 3.0})


static func spear_land(world: Node, pos: Vector3, dir: Vector3) -> void:
	var c := color("javelin")
	shatter(world, "javelin", pos, -dir, 1.2)
	for i in 3:
		beam(world, pos, pos + (_dir() - dir * 0.6).normalized() * Vfx.rand(0.9, 1.7), c, 0.3, 0.22, true)
	Vfx.shock(world, pos, 1.5, 0.26, 0.03)
	SkillFx.flash_light(world, pos, c, 2.4, 5.0, 0.3)
	Audio.play("ult_spear_land", pos)


## 뒤따라 날아와 내리찍는다
static func spear_slam(world: Node, feet: Vector3, radius: float) -> void:
	if world == null:
		return
	var c := color("javelin")
	crack(world, feet, c, radius)
	ring_wave(world, feet, c, 0.5, radius * 1.05, 0.9, 0.4)
	for i in 5:
		var a := TAU * (float(i) + Vfx.rand(-0.2, 0.2)) / 5.0
		beam(world, feet + Vector3.UP * 1.3, feet + Vector3(cos(a), 0.03, sin(a)) * radius * Vfx.rand(0.7, 1.0), c, 0.34, 0.24, true)
	var s := Vfx.Sprites.new()
	_dust_ring(s, feet, style("javelin").deep, radius, 10)
	_bits(s, 24, feet + Vector3.UP * 0.2, Vector3.UP * 0.8, c, 4.0, 10.0)
	s.play(world, feet.y, false, 1)
	_throw_rocks(world, feet, 10, 5.5)
	Vfx.shock(world, feet + Vector3.UP * 0.6, radius, 0.32, 0.03)
	Audio.play("ult_spear_slam", feet)


static func _throw_rocks(world: Node, feet: Vector3, n: int, speed: float, hot := 0.6) -> void:
	var rocks := Vfx.Rocks.new()
	for i in Vfx.count(n):
		var a := Vfx.rand(0.0, TAU)
		var d := Vector3(cos(a), 0, sin(a))
		rocks.add(feet + d * Vfx.rand(0.2, 1.0) + Vector3.UP * 0.05, d * Vfx.rand(0.8, speed * 0.6) + Vector3.UP * Vfx.rand(speed * 0.5, speed * 1.3),
				Vfx.rand(0.035, 0.13), ROCK.lerp(DUST, Vfx.rand(0.0, 0.7)), Vfx.rand(1.2, 2.2), 0.0, Vfx.rand(0.0, hot))
	rocks.play(world, glow(HOT))


# ---------------- 봉: 회전 방벽 ----------------

## 앞을 막는 도는 원판 (앞 = -Z). 스스로 돈다. flash() 로 막아낸 순간 번쩍
class Wheel extends Node3D:
	var radius := 1.0
	var _m: Array[ShaderMaterial] = []
	var _t := 0.0
	var _flash := 0.0
	var _wind: Vfx.Sprites
	var first_person := false

	func _ready() -> void:
		var c := UltFx.color("spinwall")
		for i in 2:
			var d := UltFx.spin_disc(self, c, radius * (1.0 if i == 0 else 1.28), {"arms": 2.0, "band": 0.88 if i == 0 else 0.9,
					"band_w": 0.12 if i == 0 else 0.05, "tail": 1.6 if i == 0 else 3.0,
					"fill": (0.45 if first_person else 1.2) if i == 0 else 0.0, "twist": 4.0, "amount": 0.55 if first_person else 1.0}, 1 + i)
			d.rotation_degrees.x = 90.0
			d.position.z = -0.12 * i
			_m.append(d.material_override as ShaderMaterial)
		Audio.loop_on(self, "ult_wheel_loop", 0.0, 0.2)
		if first_person:
			return
		# 바퀴 둘레로 쓸려 나가는 먼지
		_wind = Vfx.Sprites.new()
		for i in Vfx.count(16):
			var a := Vfx.rand(0.0, TAU)
			var r := Vfx.rand(0.7, 1.5)
			_wind.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, Vector3(cos(a) * r, 0.12, sin(a) * r), Vector3(-sin(a) * 2.6 + cos(a), 0.4, cos(a) * 2.6 + sin(a)), UltFx.style("spinwall").deep,
					{"size": 0.15, "size2": 0.6, "life": Vfx.rand(0.4, 0.7), "delay": Vfx.rand(0.0, 0.7), "drag": 1.5, "bright": 0.45})
		_wind.play(get_parent().get_parent(), get_parent().global_position.y, true, -1)

	func flash() -> void:
		_flash = 1.0

	func _process(delta: float) -> void:
		_t += delta
		_flash = maxf(_flash - delta * 5.0, 0.0)
		for i in _m.size():
			_m[i].set_shader_parameter("phase", _t * (24.0 if i == 0 else -15.0))
			_m[i].set_shader_parameter("flash", _flash)
		if is_instance_valid(_wind):
			_wind.follow((get_parent() as Node3D).global_position)

	func _exit_tree() -> void:
		if is_instance_valid(_wind):
			_wind.fade_out = 0.3


static func wheel(parent: Node3D, radius: float, first_person := false) -> Wheel:
	var w := Wheel.new()
	w.radius = radius
	w.first_person = first_person
	parent.add_child(w)
	return w


## 끝의 쳐올리기: 바람이 솟구친다
static func staff_end(world: Node, feet: Vector3, fwd: Vector3) -> void:
	if world == null:
		return
	var c := color("spinwall")
	ring_wave(world, feet, c, 0.5, 2.1, 1.1, 0.4)
	var holder := Node3D.new()
	world.add_child(holder)
	holder.global_position = feet
	funnel(holder, c, 1.3, 3.4, 0.5)
	holder.create_tween().tween_callback(holder.queue_free).set_delay(0.6)
	var up := _look(fwd) * Basis(Vector3.BACK, deg_to_rad(90.0))
	slash(world, Transform3D(up.scaled(Vector3.ONE * 2.2), feet - fwd * 1.0 + Vector3.UP * 0.9), c, 150.0, 0.5, 0.08, 0.3)
	var s := Vfx.Sprites.new()
	_dust_ring(s, feet, style("spinwall").deep, 1.9, 9)
	_bits(s, 24, feet + Vector3.UP * 0.4, Vector3.UP * 1.4, c, 4.0, 11.0)
	s.play(world, feet.y, false, 1)
	Audio.play("ult_gale", feet + Vector3.UP)


# ---------------- 수리검: 칼날 고리 ----------------

## 여섯 날의 꼬리를 한 장에. phase 를 날의 각도로 맞춘다
static func blade_ring(parent: Node3D, radius: float, count: int) -> ShaderMaterial:
	var c := color("orbit")
	# 날이 가르는 바람: 낮은 원통으로 감겨 돈다
	var mi := Vfx.plane(parent, tube_mesh(0.86), TUBE, c, 1)
	mi.scale = Vector3(radius * 1.06, 0.75, radius * 1.06)
	mi.position.y = -0.38
	_vals(mi, {"mode": 0, "fade": 0.85, "spin": -1.6, "twist": 0.35, "seed": 5.0})
	var d := spin_disc(parent, c, radius * 1.25, {"arms": float(count), "band": 0.8, "band_w": 0.13, "tail": 1.5, "fill": 0.22, "twist": 2.0}, 1)
	return d.material_override as ShaderMaterial


# ---------------- 맨몸: 불주먹 ----------------

## 파고드는 동안 몸을 감싸는 불꼬리 (이미 뿌려 둔 조각이 시간에 맞춰 나온다)
static func meteor_rush(world: Node, from: Vector3, dir: Vector3, speed: float, time: float) -> void:
	if world == null:
		return
	var c := color("meteor")
	var s := Vfx.Sprites.new()
	var n := Vfx.count(18)
	for i in n:
		var t := time * float(i) / float(n)
		var p := from + dir * (speed * t - 0.5) + Vector3.UP * Vfx.rand(0.5, 1.5)
		_flames(s, 1, p, dir * 0.6, c, 0.85, 2.0, {"delay": t})
		if i % 2 == 0:
			_smoke(s, 1, p + Vector3.UP * 0.1, Vector3.UP * 0.4, style("meteor").deep, 0.8, 1.2, {"delay": t + 0.1, "bright": 0.6})
		s.add(Vfx.T_DOT, Vfx.GLOW, p, _dir() * 2.0 + dir * 3.0, c, {"size": 0.05, "size2": 0.012, "life": Vfx.rand(0.4, 0.8), "delay": t, "stretch": 0.5, "drag": 1.5, "bright": 4.0})
	s.play(world, from.y, false, 1)


## 공중 연타 한 방: 때린 쪽으로 뚫고 나가는 불줄기
static func meteor_punch(world: Node, pos: Vector3, dir: Vector3, i: int) -> void:
	if world == null:
		return
	var c := color("meteor")
	var side := dir.cross(Vector3.UP).normalized() * (0.35 if i % 2 == 0 else -0.35)
	beam(world, pos + side - dir * 0.9, pos + dir * 0.9 - side * 0.4, c, 0.42, 0.2, false, true)
	var s := Vfx.Sprites.new()
	_flames(s, 4, pos, dir * 1.6, c, 0.6, 4.5)
	_bits(s, 12, pos, dir * 1.2, c, 4.0, 10.0)
	s.play(world, -1000.0, false, 2)
	Audio.play("ult_fist", pos, 0.0, 1.0 + 0.05 * i)


## 내리꽂기: 불기둥과 갈라진 땅
static func meteor_slam(who: Node3D, at: Vector3) -> void:
	if who == null or not who.is_inside_tree():
		return
	var world := who.get_parent()
	var c := color("meteor")
	var g := Vfx.ground(who.get_world_3d().direct_space_state, at, 0.6, 6.0)
	var hit_pos := at + Vector3.UP * 1.0
	var s := Vfx.Sprites.new()
	_flames(s, 7, hit_pos, Vector3.DOWN * 0.3, c, 1.3, 4.0)
	_bits(s, 30, hit_pos, Vector3.ZERO, c, 5.0, 13.0)
	s.add(Vfx.T_STAR_X, Vfx.GLOW, hit_pos, Vector3.ZERO, c, {"size": 1.9, "size2": 0.6, "life": 0.17, "bright": 1.9})
	var low := -1000.0
	if not is_inf(g):
		var feet := Vector3(at.x, g, at.z)
		low = g
		beam(world, hit_pos + Vector3.UP * 0.6, feet, c, 0.6, 0.25, false, true)
		crack(world, feet, c, 2.3)
		ring_wave(world, feet, c, 0.5, 2.4, 1.0, 0.42)
		for i in Vfx.count(14):
			var a := TAU * float(i) / 14.0
			var d := Vector3(cos(a), 0, sin(a))
			_flames(s, 1, feet + d * 0.5 + Vector3.UP * 0.3, d * 1.6 + Vector3.UP * 0.5, c, Vfx.rand(0.8, 1.3), 4.0, {"delay": 0.05, "life": Vfx.rand(0.35, 0.6)})
		s.add(Vfx.T_JET, Vfx.JET, feet, Vector3.ZERO, c, {"size": 0.9, "size2": 1.5, "life": 0.4, "stretch": 1.5})
		_dust_ring(s, feet, DUST, 2.2, 10)
		_throw_rocks(world, feet, 14, 6.5, 2.0)
	s.play(world, low, false, 2)
	Vfx.shock(world, hit_pos, 2.4, 0.34, 0.04)
	SkillFx.flash_light(world, hit_pos, c, 3.4, 7.0, 0.4)
	Audio.play("ult_fist_slam", hit_pos)


# ---------------- 사슬낫: 진홍 소용돌이 ----------------

## 바닥에서 안으로 휘감겨 드는 결 + 사슬 머리가 그리는 원. [바닥, 원]
static func vortex_floor(parent: Node3D, radius: float) -> Array[ShaderMaterial]:
	var c := color("vortex")
	var f := spin_disc(parent, c, radius, {"arms": 4.0, "band": 0.93, "band_w": 0.035, "tail": 1.2, "fill": 1.1, "twist": -9.0, "amount": 0.0}, -2)
	f.position.y = 0.06
	var t := spin_disc(parent, c, 0.1, {"arms": 1.0, "band": 0.88, "band_w": 0.16, "tail": 2.0, "fill": 0.4, "twist": 1.0}, 1)
	t.position.y = 2.0
	return [f.material_override as ShaderMaterial, t.material_override as ShaderMaterial]


## 바깥에서 안으로 쓸려 드는 먼지 (따라다닌다)
static func vortex_wind(world: Node, feet: Vector3, radius: float) -> Vfx.Sprites:
	var st := style("vortex")
	var s := Vfx.Sprites.new()
	for i in Vfx.count(46):
		var a := Vfx.rand(0.0, TAU)
		var r := radius * Vfx.rand(0.55, 1.0)
		var life := Vfx.rand(0.45, 0.8)
		var d := Vector3(cos(a), 0, sin(a))
		var v := (-d * 0.85 + Vector3(-d.z, 0, d.x) * 0.75) * r / life
		if i % 3 == 0:
			s.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, d * r + Vector3.UP * 0.25, v + Vector3.UP * 0.6, st.deep.lerp(DUST, Vfx.rand(0.0, 0.8)),
					{"size": 0.55, "size2": 0.3, "life": life, "delay": Vfx.rand(0.0, 0.8), "spin": 2.0, "bright": 0.5})
		else:
			s.add(Vfx.T_STREAK, Vfx.GLOW, d * r + Vector3.UP * Vfx.rand(0.1, 1.6), v, st.c,
					{"size": 0.06, "size2": 0.02, "life": life, "delay": Vfx.rand(0.0, 0.8), "stretch": 0.35, "bright": 2.8})
	s.play(world, feet.y, true, 1)
	s.follow(feet)
	return s


## 끝 베기: 한 바퀴 크게
static func vortex_end(world: Node, feet: Vector3, fwd: Vector3) -> void:
	if world == null:
		return
	var c := color("vortex")
	for i in 2:
		var b := _look(fwd if i == 0 else -fwd) * Basis(Vector3.BACK, deg_to_rad(15.0))
		slash(world, Transform3D(b.scaled(Vector3.ONE * 3.4), feet + Vector3.UP * 1.05), c, 200.0, 0.5, 0.09, 0.34, 0.06 * i)
	ring_wave(world, feet, c, 1.0, 3.5, 0.9, 0.42)
	var s := Vfx.Sprites.new()
	_dust_ring(s, feet, style("vortex").deep.lerp(DUST, 0.5), 3.0, 12)
	for i in Vfx.count(30):
		var a := Vfx.rand(0.0, TAU)
		var d := Vector3(cos(a), 0.15, sin(a))
		s.add(Vfx.T_STREAK, Vfx.GLOW, feet + d * 1.8 + Vector3.UP, d * Vfx.rand(4.0, 10.0) + Vector3(-d.z, 0, d.x) * 5.0, c, {"size": 0.08, "size2": 0.02, "life": Vfx.rand(0.25, 0.5), "stretch": 0.35, "drag": 2.0, "bright": 3.4})
	s.play(world, feet.y, false, 2)
	Vfx.shock(world, feet + Vector3.UP, 3.2, 0.34, 0.035)
	Audio.play("ult_vortex_end", feet + Vector3.UP)


# ---------------- 활: 관통 빛줄기 ----------------

static func snipe(who: Node3D, a: Vector3, b: Vector3, wall: Dictionary, power: float) -> void:
	if who == null or not who.is_inside_tree():
		return
	var world := who.get_parent()
	var c := color("snipe")
	var dir := (b - a).normalized()
	beam(world, a, b, c, 0.42 + 0.4 * power, 0.55, false, true)
	# 빛줄기를 따라 늘어선 고리: 공기를 뚫고 지나간 자국
	for i in 3 + int(power * 3.0):
		var at := a + dir * (1.2 + 2.6 * i)
		var d := spin_disc(world, c, 0.15, {"arms": 3.0, "band": 0.82, "band_w": 0.14, "tail": 0.8, "fill": 0.0}, 2)
		d.global_transform = Transform3D((_look(dir) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * 0.15), at)
		var m := d.material_override as ShaderMaterial
		var tw := d.create_tween().set_parallel(true)
		var life := 0.34 + 0.05 * i
		tw.tween_property(d, "scale", Vector3.ONE * (0.75 + 0.65 * power) * (1.0 - 0.09 * i), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(m, "shader_parameter/amount", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
		tw.tween_property(m, "shader_parameter/phase", 5.0, life).from(0.0)
		tw.chain().tween_callback(d.queue_free)
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR, Vfx.GLOW, a, Vector3.ZERO, c, {"size": 0.9 + power, "size2": 0.3, "life": 0.18, "rot": 0.0, "bright": 2.0})
	for i in Vfx.count(40):
		var t := Vfx.rand(0.5, 24.0)
		s.add(Vfx.T_STREAK, Vfx.GLOW, a + dir * t + _dir(-1.0) * 0.12, _dir(-1.0) * Vfx.rand(0.5, 1.6) + dir * Vfx.rand(1.0, 5.0), c,
				{"size": 0.05, "size2": 0.012, "life": Vfx.rand(0.4, 0.9), "delay": Vfx.rand(0.0, 0.1), "stretch": 0.5, "drag": 1.8, "bright": 3.4})
	_smoke(s, 4, a + dir * 0.4, dir * 2.0, style("snipe").deep, 0.6, 3.0, {"life": 0.4, "bright": 0.35})
	s.play(world, -1000.0, false, 2)
	Vfx.shock(world, a + dir * 0.6, 1.4 + power, 0.3, 0.03 + 0.02 * power)
	SkillFx.flash_light(world, a, c, 2.4 + power * 1.6, 6.0, 0.3)
	if not wall.is_empty():
		shatter(world, "snipe", wall.position, wall.normal, 1.0 + power * 0.6)
	Audio.play("ult_snipe", a, -3.0 * (1.0 - power), 1.12 - 0.14 * power)


# ---------------- 망치: 땅 울리기 ----------------

static func leap_jump(world: Node, feet: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	_dust_ring(s, feet, DUST, 1.8, 10)
	_smoke(s, 5, feet + Vector3.UP * 0.2, Vector3.UP * 1.4, DUST, 0.8, 2.6)
	s.play(world, feet.y, false, 0)
	_throw_rocks(world, feet, 6, 4.0, 0.0)
	crack(world, feet, color("leap"), 1.2, 1.2)


static func leap_land(who: Node3D, feet: Vector3, radius: float) -> void:
	if who == null or not who.is_inside_tree():
		return
	var world := who.get_parent()
	var c := color("leap")
	crack(world, feet, c, radius, 3.4)
	ring_wave(world, feet, c, 0.6, radius * 1.1, 1.3, 0.5)
	var back := Vfx.Sprites.new()
	var top := Vfx.Sprites.new()
	_dust_ring(back, feet, DUST, radius * 1.05, 16)
	# 고리를 따라 두 번에 걸쳐 솟는 흙기둥
	var space := who.get_world_3d().direct_space_state
	var rocks := Vfx.Rocks.new()
	for ring in 2:
		var n := 6 + ring * 4
		var r := radius * (0.38 if ring == 0 else 0.78)
		for i in n:
			var a := TAU * (float(i) + 0.5 * ring + Vfx.rand(-0.15, 0.15)) / float(n)
			var d := Vector3(cos(a), 0, sin(a))
			var g := Vfx.ground(space, feet + d * r)
			if is_inf(g):
				continue
			var p := Vector3(feet.x + d.x * r, g, feet.z + d.z * r)
			var late := 0.03 + 0.11 * ring
			_smoke(back, 2, p + Vector3.UP * 0.4, d * 0.5 + Vector3.UP * 2.3, DUST.lerp(Color(0.34, 0.24, 0.16), Vfx.rand(0.0, 1.0)), 1.25, 3.4, {"delay": late, "life": Vfx.rand(0.7, 1.3), "bright": 0.75})
			_bits(top, 3, p, Vector3.UP * 1.5, c, 4.0, 9.0, {"delay": late})
			for j in Vfx.count(3):
				rocks.add(p, d * Vfx.rand(0.5, 3.0) + Vector3.UP * Vfx.rand(3.5, 8.5), Vfx.rand(0.05, 0.17), ROCK.lerp(DUST, Vfx.rand(0.0, 0.6)), Vfx.rand(1.4, 2.4), late, Vfx.rand(0.0, 0.8))
	top.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, feet + Vector3.UP * 0.4, Vector3.ZERO, c, {"size": 0.8, "size2": 2.2, "life": 0.16, "bright": 1.5})
	_bits(top, 26, feet + Vector3.UP * 0.2, Vector3.UP * 0.7, c, 5.0, 12.0)
	back.play(world, feet.y - 0.05, false, -1)
	top.play(world, feet.y, false, 2)
	rocks.play(world, glow(HOT))
	Vfx.shock(world, feet + Vector3.UP * 0.7, radius * 1.1, 0.4, 0.045)
	SkillFx.flash_light(world, feet + Vector3.UP * 1.0, c, 3.0, 8.0, 0.4)
	Audio.play("ult_leap_land", feet)


# ---------------- 권총: 총잡이의 춤 ----------------

static func gun_shot(world: Node, a: Vector3, b: Vector3) -> void:
	if world == null:
		return
	var st := style("gundance")
	var dir := (b - a).normalized()
	beam(world, a, b, st.c, 0.17, 0.2, false, true)
	var s := Vfx.Sprites.new()
	# 총구 불꽃: 앞으로 길게 하나, 둘레로 짧게
	s.add(Vfx.T_STAR_X, Vfx.GLOW, a + dir * 0.12, Vector3.ZERO, st.c, {"size": 0.62, "size2": 0.25, "life": 0.08, "bright": 2.4})
	for i in 3:
		_flames(s, 1, a + dir * (0.15 + 0.2 * i), dir * 2.5, st.c, 0.42 - 0.08 * i, 2.0, {"life": 0.14, "bright": 1.3})
	for i in Vfx.count(5):
		_smoke(s, 1, a + dir * 0.18 * i, dir * 1.6 + Vector3.UP * 0.5, st.deep, 0.5, 2.6, {"life": Vfx.rand(0.35, 0.75), "bright": 0.38})
	_bits(s, 9, a, dir * 1.6, st.c, 4.0, 12.0, {"life": 0.22})
	# 탄피
	s.add(Vfx.T_DOT, Vfx.GLOW, a - dir * 0.15, dir.cross(Vector3.UP) * 2.2 + Vector3.UP * 2.6, st.c, {"size": 0.018, "size2": 0.016, "life": 0.6, "grav": 11.0, "stretch": 0.2, "bright": 1.8})
	s.play(world, -1000.0, false, 3)
	SkillFx.flash_light(world, a, st.c, 2.0, 4.5, 0.1)
	Audio.play("ult_shot", a)


## 구르며 이는 먼지
static func roll_puff(world: Node, feet: Vector3, dir: Vector3) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	_smoke(s, 8, feet + Vector3.UP * 0.2, -dir * 0.8, DUST, 0.75, 2.4, {"bright": 0.65})
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, feet + Vector3.UP * 0.1, -dir, DUST, {"size": 0.3, "size2": 1.2, "life": 0.45, "bright": 0.6})
	s.play(world, feet.y, false, 0)


# ---------------- 방패: 성벽 돌격 ----------------

## 앞세운 육각 빛 방패 (앞 = -Z)
class Wall extends Node3D:
	var size := 1.25
	var first_person := false
	var _m: ShaderMaterial
	var _flash := 1.0
	var _open := 0.0
	var _wake: Vfx.Sprites

	func _ready() -> void:
		var c := UltFx.color("bulwark")
		var mi := Vfx.plane(self, UltFx._shield_mesh(), UltFx.SHIELD, c, 2)
		mi.scale = Vector3(size, size * 1.12, size)
		_m = UltFx._vals(mi, {"amount": 0.7 if first_person else 1.0, "flash": 1.0, "open": 0.0, "clear": 0.85 if first_person else 0.0})
		Audio.loop_on(self, "ult_rush_loop", 0.0, 0.2)
		# 방패 양옆 바닥으로 갈라지는 먼지와 빛
		_wake = Vfx.Sprites.new()
		var deep: Color = UltFx.style("bulwark").deep
		for i in Vfx.count(26):
			var s := -1.0 if i % 2 == 0 else 1.0
			var at := Vector3(s * Vfx.rand(0.5, 1.0) * size, 0.15, Vfx.rand(-0.3, 0.3))
			if i % 3 != 2:
				_wake.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, at, Vector3(s * Vfx.rand(1.0, 2.6), Vfx.rand(0.4, 1.3), 0), deep,
						{"size": 0.2, "size2": Vfx.rand(0.5, 0.9), "life": Vfx.rand(0.35, 0.65), "delay": Vfx.rand(0.0, 0.6), "drag": 2.0, "bright": 0.55})
			else:
				_wake.add(Vfx.T_STREAK, Vfx.GLOW, at, Vector3(s * Vfx.rand(2.0, 5.0), Vfx.rand(2.0, 5.0), 0), c,
						{"size": 0.06, "size2": 0.015, "life": Vfx.rand(0.25, 0.5), "delay": Vfx.rand(0.0, 0.5), "stretch": 0.35, "grav": 12.0, "bright": 3.6})
		_wake.play((get_parent() as Node3D).get_parent(), (get_parent() as Node3D).global_position.y, true, 0)

	func flash() -> void:
		_flash = 1.0

	func _process(delta: float) -> void:
		_open = minf(_open + delta * 5.0, 1.0)
		_flash = maxf(_flash - delta * 2.6, 0.0)
		_m.set_shader_parameter("open", _open)
		_m.set_shader_parameter("flash", _flash)
		if is_instance_valid(_wake):
			_wake.follow(Vector3(global_position.x, (get_parent() as Node3D).global_position.y, global_position.z))

	func _exit_tree() -> void:
		if is_instance_valid(_wake):
			_wake.fade_out = 0.25


static func bulwark(parent: Node3D, size: float, first_person := false) -> Wall:
	var w := Wall.new()
	w.size = size
	w.first_person = first_person
	parent.add_child(w)
	return w


## 끝: 방패가 조각나며 앞으로 터진다. slam = 벽에 밀어붙였을 때
static func bulwark_end(world: Node, feet: Vector3, fwd: Vector3, slam: bool) -> void:
	if world == null:
		return
	var c := color("bulwark")
	var at := feet + Vector3.UP * 1.1
	var k := 1.35 if slam else 1.0
	var mi := Vfx.plane(world, _shield_mesh(), SHIELD, c, 2)
	mi.global_transform = Transform3D(_look(fwd).scaled(Vector3.ONE * 1.2), at)
	var m := _vals(mi, {"amount": 1.0, "flash": 1.0, "open": 1.0, "clear": 0.0})
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 2.2 * k, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "shader_parameter/flash", 0.0, 0.32).from(1.0)
	tw.tween_property(m, "shader_parameter/amount", 0.0, 0.32).from(1.0).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	ring_wave(world, feet, c, 0.5, 2.8 * k, 1.0, 0.42)
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR_X, Vfx.GLOW, at, Vector3.ZERO, c, {"size": 1.6 * k, "size2": 0.5, "life": 0.17, "bright": 1.7})
	_bits(s, int(28 * k), at, fwd * 1.1, c, 5.0, 13.0)
	_dust_ring(s, feet, style("bulwark").deep, 2.4 * k, 10)
	s.play(world, feet.y, false, 1)
	Vfx.shock(world, at, 2.2 * k, 0.34, 0.035)
	SkillFx.flash_light(world, at, c, 2.6 * k, 6.0, 0.3)
	if slam:
		crack(world, feet, c, 2.2)
		_throw_rocks(world, feet, 14, 6.0)
	Audio.play("ult_bulwark_end", at, 0.0 if slam else -2.0, 0.92 if slam else 1.05)


# ---------------- 대낫: 영혼 수확 ----------------

## 앞쪽을 휩쓰는 아주 큰 낫 자국. 지나간 자리에서 영혼불이 가운데로 끌려온다
static func reap(world: Node, feet: Vector3, fwd: Vector3, radius: float) -> void:
	if world == null:
		return
	var st := style("reap")
	var side := fwd.cross(Vector3.UP).normalized()
	for i in 2:
		var b := _look(fwd) * Basis(Vector3.BACK, deg_to_rad(5.0 - 9.0 * i))
		slash(world, Transform3D(b.scaled(Vector3.ONE * radius * (1.0 - 0.24 * i)), feet + Vector3.UP * (0.55 + 0.45 * i)), st.c, 165.0, 0.62 - 0.1 * i, 0.16, 0.36, 0.04 * i)
	var s := Vfx.Sprites.new()
	var n := Vfx.count(22)
	for i in n:
		var u := (float(i) + 0.5) / float(n)
		var a := deg_to_rad(lerpf(78.0, -78.0, u))
		var d := fwd * cos(a) + side * sin(a)
		var r := radius * Vfx.rand(0.65, 0.95)
		var late := 0.16 * u
		_smoke(s, 1, feet + d * r + Vector3.UP * 0.4, -d * 0.7, st.deep, 1.15, 2.2, {"delay": late, "life": Vfx.rand(0.6, 1.0), "bright": 0.85})
		# 영혼불: 꼬리를 끌며 안으로
		var life := Vfx.rand(0.4, 0.6)
		var v := -d * r * 0.8 / life + Vector3.UP * Vfx.rand(0.4, 1.4)
		var p := feet + d * r + Vector3.UP * Vfx.rand(0.3, 1.0)
		s.add(Vfx.pick(GiantFx.FLAMES), Vfx.FIRE, p, v, st.c, {"size": 0.16, "size2": 0.36, "life": life, "delay": late + 0.05, "spin": 2.0, "bright": 0.7})
		s.add(Vfx.T_STREAK, Vfx.GLOW, p, v, st.c, {"size": 0.09, "size2": 0.03, "life": life, "delay": late + 0.05, "stretch": 0.25, "bright": 3.4})
	s.play(world, feet.y, false, 1)


## 거두어 베기: 머리 위에서 떨어지는 큰 낫 + 솟는 영혼불
static func reap_cut(world: Node, feet: Vector3, fwd: Vector3) -> void:
	if world == null:
		return
	var st := style("reap")
	GiantFx.overhead(world, feet - fwd * 1.3, fwd, 3.3, st.c)
	cross(world, "reap", feet + Vector3.UP * 1.1, fwd, 1.6)
	crack(world, feet, st.c, 2.4)
	ring_wave(world, feet, st.c, 0.4, 2.8, 1.3, 0.5)
	var s := Vfx.Sprites.new()
	for i in 7:
		var a := TAU * float(i) / 7.0
		var k := Vfx.rand(0.5, 1.2)
		s.add(Vfx.T_JET, Vfx.JET, feet + Vector3(cos(a), 0, sin(a)) * Vfx.rand(0.5, 1.3), Vector3.ZERO, st.c, {"size": 0.6 * k, "size2": 1.1 * k, "life": Vfx.rand(0.35, 0.6), "delay": Vfx.rand(0.0, 0.12), "stretch": 1.8, "bright": 0.8})
	_smoke(s, 12, feet + Vector3.UP * 0.4, Vector3.UP * 0.6, st.deep, 1.3, 3.4, {"life": Vfx.rand(0.7, 1.2), "bright": 0.85})
	for i in Vfx.count(14):   # 남는 것: 천천히 떠오르는 넋
		s.add(Vfx.T_DOT, Vfx.GLOW, feet + _dir(0.0) * 1.4, Vector3(Vfx.rand(-0.3, 0.3), Vfx.rand(0.7, 1.7), Vfx.rand(-0.3, 0.3)), st.c,
				{"size": 0.07, "size2": 0.02, "life": Vfx.rand(0.9, 1.7), "delay": Vfx.rand(0.1, 0.7), "bright": 4.0})
	s.play(world, feet.y, false, 1)
	Audio.play("ult_reap_cut", feet + Vector3.UP)


# ---------------- 마법 지팡이: 낙뢰 ----------------

## 하늘에서 내리꽂는 벼락
static func thunder(world: Node, feet: Vector3, radius: float) -> void:
	if world == null:
		return
	var st := style("bolt")
	var top := feet + Vector3(Vfx.rand(-1.5, 1.5), 22.0, Vfx.rand(-1.5, 1.5))
	beam(world, top, feet, st.c, 1.9, 0.36, true)
	beam(world, top + Vector3(1.2, 0, 0.6), feet, st.c, 1.1, 0.24, true)
	for i in 6:
		var a := TAU * (float(i) + Vfx.rand(-0.25, 0.25)) / 6.0
		beam(world, feet + Vector3.UP * Vfx.rand(0.6, 2.4), feet + Vector3(cos(a), 0.03, sin(a)) * radius * Vfx.rand(0.75, 1.1), st.c, 0.42, 0.3 + 0.04 * i, true)
	crack(world, feet, st.c, radius * 1.15, 3.0)
	ring_wave(world, feet, st.c, 0.4, radius * 1.4, 1.2, 0.42)
	var s := Vfx.Sprites.new()
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, feet + Vector3.UP * 0.5, Vector3.ZERO, st.c, {"size": 1.0, "size2": 2.6, "life": 0.16, "bright": 1.6})
	s.add(Vfx.T_STAR, Vfx.GLOW, feet + Vector3.UP * 0.6, Vector3.ZERO, st.c, {"size": 2.6, "size2": 0.6, "life": 0.18, "rot": 0.0, "bright": 1.7})
	_dust_ring(s, feet, st.deep.lerp(DUST, 0.5), radius * 1.3, 12)
	_smoke(s, 7, feet + Vector3.UP * 0.4, Vector3.UP * 1.0, st.deep, 1.3, 2.6, {"life": Vfx.rand(0.8, 1.4), "delay": 0.05})
	_bits(s, 34, feet + Vector3.UP * 0.3, Vector3.UP * 0.8, st.c, 5.0, 13.0)
	for i in Vfx.count(12):   # 남는 것: 바닥에서 지직거리는 전기
		var a := Vfx.rand(0.0, TAU)
		s.add(Vfx.T_BOLT, Vfx.GLOW, feet + Vector3(cos(a), 0.12, sin(a)) * radius * Vfx.rand(0.2, 0.9), Vector3.ZERO, st.c, {"size": 0.22, "size2": 0.34, "life": 0.08, "delay": Vfx.rand(0.2, 1.3), "bright": 2.6})
	s.play(world, feet.y, false, 2)
	_throw_rocks(world, feet, 12, 6.0)
	Vfx.shock(world, feet + Vector3.UP * 0.8, radius * 1.5, 0.38, 0.045)
	SkillFx.flash_light(world, feet + Vector3.UP * 1.5, st.c, 5.0, 10.0, 0.4)
	Audio.play("bolt_strike", feet + Vector3.UP, 3.0)


## 벼락이 떨어질 자리: 도는 고리와 채워지는 원. [재질, 가운데 모이는 빛]
static func thunder_mark(parent: Node3D, radius: float) -> ShaderMaterial:
	var d := spin_disc(parent, color("bolt"), radius * 1.06, {"arms": 6.0, "band": 0.94, "band_w": 0.06, "tail": 0.9, "fill": 0.6, "twist": 7.0, "amount": 1.0}, -1)
	d.position.y = 0.06
	var s := Charge.new()
	s.c = color("bolt")
	s.grow = 0.5
	s.far = radius
	s.position.y = 0.4
	parent.add_child(s)
	return d.material_override as ShaderMaterial


# ---------------- 쌍부채: 폭풍의 눈 ----------------

## 앞으로 뻗는 바람 초승달 여러 장 (up = 위로 솟는 바람)
static func gust(world: Node, from: Vector3, dir: Vector3, reach: float, up := false) -> void:
	if world == null:
		return
	var st := style("tempest")
	for i in 3:
		var holder := Node3D.new()
		world.add_child(holder)
		holder.global_transform = Transform3D(_look(dir) * Basis(Vector3.BACK, deg_to_rad(-50.0 + 50.0 * i)), from)
		var m := moon(holder, st.c, 0.7)
		var t := 0.32 + 0.06 * i
		var tw := holder.create_tween().set_parallel(true)
		tw.tween_property(holder, "global_position", from + dir * reach * 0.85, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(holder, "scale", Vector3.ONE * (2.0 + 0.35 * i), t).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "shader_parameter/fade", 0.0, t).from(1.0).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(holder.queue_free)
	var s := Vfx.Sprites.new()
	var side := _look(dir)
	for i in Vfx.count(16):
		var v := (dir + side.x * Vfx.rand(-0.45, 0.45) + side.y * Vfx.rand(-0.3, 0.3)) * reach * Vfx.rand(1.6, 3.2)
		s.add(Vfx.T_STREAK, Vfx.GLOW, from, v, st.c, {"size": 0.06, "size2": 0.015, "life": Vfx.rand(0.25, 0.45), "stretch": 0.3, "drag": 2.0, "bright": 2.6})
	_smoke(s, 7, from + dir * 0.4, dir * 1.6, st.deep, 0.8 if not up else 1.2, 5.0, {"bright": 0.38, "life": Vfx.rand(0.35, 0.6)})
	s.play(world, -1000.0, false, 1)


## 나아가는 회오리의 겉모습 (parent 를 따라간다). 두 겹 깔때기 + 휘말린 먼지
static func storm(parent: Node3D, radius: float) -> Array[ShaderMaterial]:
	var c := color("tempest")
	var out: Array[ShaderMaterial] = []
	for i in 2:
		var mi := Vfx.plane(parent, tube_mesh(0.22, 0.7), TUBE, c.lerp(Color(0.80, 0.95, 0.92), 0.5 * i), 1 + i)
		mi.scale = Vector3(radius * (1.0 - 0.35 * i), 4.4 - 0.5 * i, radius * (1.0 - 0.35 * i))
		out.append(_vals(mi, {"mode": 0, "fade": 0.0, "spin": 1.5 + 0.9 * i, "twist": 0.9 + 0.5 * i, "seed": 11.0 * i}))
	var d := spin_disc(parent, c, radius * 1.15, {"arms": 5.0, "band": 0.88, "band_w": 0.07, "tail": 1.4, "fill": 0.6, "twist": 8.0}, -2)
	d.position.y = 0.06
	out.append(d.material_override as ShaderMaterial)
	return out


static func storm_wind(world: Node, feet: Vector3, radius: float) -> Vfx.Sprites:
	var st := style("tempest")
	var s := Vfx.Sprites.new()
	for i in Vfx.count(48):
		var a := Vfx.rand(0.0, TAU)
		var h := Vfx.rand(0.0, 1.0)
		var r := radius * lerpf(0.5, 1.0, h)
		var d := Vector3(cos(a), 0, sin(a))
		var v := Vector3(d.z, 0, -d.x) * Vfx.rand(5.0, 8.0) + Vector3.UP * Vfx.rand(0.8, 2.6)
		if i % 3 == 0:
			s.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, d * r * 0.8 + Vector3.UP * (0.2 + h * 1.4), v * 0.5 + d * 0.6, st.deep.lerp(DUST, Vfx.rand(0.0, 0.7)),
					{"size": 0.25, "size2": 0.8, "life": Vfx.rand(0.35, 0.6), "delay": Vfx.rand(0.0, 0.6), "spin": 2.0, "drag": 1.0, "bright": 0.5})
		else:
			s.add(Vfx.T_STREAK, Vfx.GLOW, d * r + Vector3.UP * (0.1 + h * 3.8), v, st.c,
					{"size": 0.06, "size2": 0.015, "life": Vfx.rand(0.2, 0.35), "delay": Vfx.rand(0.0, 0.35), "stretch": 0.22, "bright": 2.8})
	s.play(world, feet.y, true, 2)
	s.follow(feet)
	return s


static func storm_end(world: Node, feet: Vector3, radius: float) -> void:
	if world == null:
		return
	var st := style("tempest")
	ring_wave(world, feet, st.c, 0.8, radius * 1.8, 1.5, 0.5)
	gust(world, feet + Vector3.UP * 0.5, Vector3.UP, 4.0, true)
	var s := Vfx.Sprites.new()
	_dust_ring(s, feet, st.deep.lerp(DUST, 0.4), radius * 1.5, 14)
	_bits(s, 34, feet + Vector3.UP * 1.3, Vector3.UP * 0.3, st.c, 6.0, 14.0)
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, feet + Vector3.UP * 1.2, Vector3.ZERO, st.c, {"size": 0.8, "size2": 2.2, "life": 0.18, "bright": 1.4})
	s.play(world, feet.y, false, 1)
	Vfx.shock(world, feet + Vector3.UP * 1.2, radius * 1.4, 0.38, 0.045)
	SkillFx.flash_light(world, feet + Vector3.UP * 1.3, st.c, 2.6, 7.0, 0.35)
	Audio.play("ult_storm_end", feet + Vector3.UP, 3.0)


# ---------------- 첫 사용 멈칫 없애기 ----------------

## 새 셰이더들을 경기 시작 전 화면이 가려진 동안 한 번씩 그려 둔다
static func warmup(who: Node3D, pos: Vector3) -> void:
	var world := who.get_parent()
	var box := Node3D.new()
	world.add_child(box)
	box.global_position = pos
	box.scale = Vector3.ONE * 0.03
	var c := color("vow")
	for pair in [[_shield_mesh(), SHIELD], [disc_mesh(), SPIN], [tube_mesh(0.86), TUBE], [tube_mesh(0.22, 0.7), TUBE], [tube_mesh(0.45, 0.6), TUBE],
			[_moon_mesh(), SLASH], [arc_mesh(150.0, 0.45), SLASH], [SkillFx.mirror_mesh(), SkillFx.MIRROR_SHADER]]:
		Vfx.plane(box, pair[0], pair[1], c)
	beam(world, pos, pos + Vector3.UP * 0.1, c, 0.02, 0.3)
	box.create_tween().tween_callback(box.queue_free).set_delay(0.3)
