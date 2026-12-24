class_name GiantFx
extends RefCounted
## 대검 필살기 '거인의 칼' 이펙트 (2026-12). 플레이어와 AI, 온라인 상대가 같이 쓴다. 판정은 여기 없다.
##   모으기  Blade   : 칼에 빛이 빨려 들고, 발밑 바닥이 갈라지며 돌가루가 떠오른다. 세 단계마다 번쩍
##   터지기  release : 큰 호 검기 → 바닥이 앞으로 갈라지며 빛의 벽이 달려 나가고 돌과 불길이 솟는다
##   남는 것         : 달아오른 금이 천천히 식고, 먼지가 흩어지고, 불티가 떠오른다
##   맞음    hit     : 별빛 번쩍 + 사방으로 튀는 불티와 돌가루

const FISSURE := preload("res://scripts/shaders/fx_fissure.gdshader")
const WAVE := preload("res://scripts/shaders/fx_wave.gdshader")
const SLASH := preload("res://scripts/shaders/fx_slash.gdshader")
const BLADE := preload("res://scripts/shaders/fx_blade.gdshader")

const GOLD := Color(1.0, 0.60, 0.13)
const EMBER := Color(1.0, 0.40, 0.07)
const DUST := Color(0.56, 0.38, 0.22)
const ROCK := Color(0.47, 0.36, 0.25)
const FLAMES := [0, 1, 2, 4]  # 불꽃 모양: 부드러운 연기 그림 셋 + 거친 불 하나
const RUN_TIME := 0.24        # 금이 끝까지 달려가는 시간
const CRACK_LIFE := 3.2       # 바닥 금이 남는 시간

static var _blade_mesh: ArrayMesh
static var _slash_mesh: ArrayMesh


## 지금 주인의 색 (UltFx.use). 숙련도 색을 안 골랐으면 금색과 주황 불티
static func gold() -> Color:
	return UltFx.glow(GOLD)


static func ember() -> Color:
	return UltFx.spark(EMBER)


## ---------------- 모으기 ----------------

## 칼끝에 붙는 빛 칼날. 부르는 쪽이 scale 을 (1+k, 0.6+2.2k, 1) 로 키우면 나머지는 스스로 따라간다.
class Blade extends MeshInstance3D:
	var who: Node3D            # 발밑 금과 돌가루가 따라갈 몸
	var _m: ShaderMaterial
	var _crack: MeshInstance3D
	var _rise: Vfx.Sprites
	var _pull: Vfx.Sprites
	var _k := 0.0
	var _lv := 0
	var _flash := 0.0
	var _done := false
	var _hum: AudioStreamPlayer3D    # 모으는 동안 땅이 떠는 소리
	var _light: OmniLight3D    # 칼빛이 팔과 바닥을 비춘다

	func _ready() -> void:
		_m = ShaderMaterial.new()
		_m.shader = BLADE
		_m.set_shader_parameter("tint", GiantFx.gold())
		_m.set_shader_parameter("fade", 1.0)
		_m.render_priority = 2
		material_override = _m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if who == null or not who.is_inside_tree():
			return
		_hum = Audio.loop_on(self, "ult_charge_loop", -14.0, 0.0)
		var world := who.get_parent()
		_crack = Vfx.plane(world, GiantFx._flat_quad(1.8), FISSURE, GiantFx.gold(), -3)
		var cm := _crack.material_override as ShaderMaterial
		cm.set_shader_parameter("radial", true)
		cm.set_shader_parameter("seed", Vfx.rand(0.0, 40.0))
		cm.set_shader_parameter("amount", 0.0)
		if GameSettings.quality != "low":
			_light = OmniLight3D.new()
			_light.light_color = GiantFx.gold()
			_light.omni_range = 5.5
			_light.light_energy = 0.0
			world.add_child(_light)
		# 발밑에서 떠오르는 불티와 먼지
		_rise = Vfx.Sprites.new()
		for i in Vfx.count(9):
			var a := Vfx.rand(0.0, TAU)
			var r := Vfx.rand(0.5, 1.4)
			_rise.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, Vector3(cos(a) * r, 0.1, sin(a) * r), Vector3(cos(a) * 0.5, 0.45, sin(a) * 0.5), DUST,
					{"size": 0.25, "size2": 0.75, "life": Vfx.rand(0.7, 1.1), "delay": Vfx.rand(0.0, 1.0), "spin": Vfx.rand(-0.8, 0.8), "bright": 0.42})
		for i in Vfx.count(46):
			var a := Vfx.rand(0.0, TAU)
			var r := Vfx.rand(0.35, 3.0)
			_rise.add(Vfx.T_DOT, Vfx.GLOW, Vector3(cos(a) * r, 0.0, sin(a) * r), Vector3(-sin(a) * 0.5, Vfx.rand(1.4, 3.4), cos(a) * 0.5), GiantFx.ember(),
					{"size": 0.05, "size2": 0.012, "life": Vfx.rand(0.5, 0.9), "delay": Vfx.rand(0.0, 0.9), "stretch": 0.8, "bright": 4.0})
		_rise.play(world, who.global_position.y, true, 1)
		# 칼로 빨려 드는 빛줄기
		_pull = Vfx.Sprites.new()
		for i in Vfx.count(30):
			var d := Vector3(Vfx.rand(-1, 1), Vfx.rand(-1, 1), Vfx.rand(-1, 1)).normalized()
			var life := Vfx.rand(0.28, 0.5)
			var far := Vfx.rand(0.9, 1.9)
			_pull.add(Vfx.T_STREAK, Vfx.GLOW, d * far, -d * far / life, GiantFx.gold(),
					{"size": 0.07, "size2": 0.02, "life": life, "delay": Vfx.rand(0.0, 0.5), "stretch": 1.1, "bright": 3.2})
		_pull.play(world, -1000.0, true, 3)
		for s in [_rise, _pull]:
			s.strength(0.0)

	func _process(delta: float) -> void:
		_flash = maxf(_flash - delta * 4.0, 0.0)
		_m.set_shader_parameter("flash", _flash)
		if _done or not is_instance_valid(who) or not is_instance_valid(_crack):
			return
		_k = clampf((scale.y - 0.6) / 2.2, 0.0, 1.0)
		_m.set_shader_parameter("power", _k)
		Audio.loop_level(_hum, lerpf(-14.0, 0.0, sqrt(_k)))
		var feet := who.global_position
		_crack.global_position = feet + Vector3.UP * 0.05
		var cm := _crack.material_override as ShaderMaterial
		cm.set_shader_parameter("front", 0.5 + 1.25 * _k)
		cm.set_shader_parameter("heat", 0.35 + 0.65 * _k + _flash * 0.3)
		# 공중에서는 바닥 금을 감춘다
		var on_floor: bool = not (who is CharacterBody3D) or (who as CharacterBody3D).is_on_floor()
		cm.set_shader_parameter("amount", smoothstep(0.02, 0.35, _k) if on_floor else 0.0)
		if is_instance_valid(_light):
			_light.global_position = feet + Vector3.UP * 1.9 - who.global_transform.basis.z * 0.5
			_light.light_energy = 2.2 * _k + 2.0 * _flash
		if is_instance_valid(_rise):
			_rise.follow(feet)
			_rise.strength(smoothstep(0.0, 0.4, _k))
		if is_instance_valid(_pull):
			_pull.follow(global_transform * Vector3(0, 0.45, 0))
			_pull.strength(smoothstep(-0.1, 0.3, _k))
		var lv := int(floor(_k * 3.0 + 0.06))
		if lv > _lv:
			_lv = lv
			_flash = 0.5 + 0.25 * lv
			UltFx.use(who)
			GiantFx.level_up(who.get_parent(), feet, global_transform * Vector3(0, 0.75, 0), lv)

	## 놓는 순간: 칼날은 가늘어지며 꺼지고, 모으던 것들은 흩어진다
	func release() -> void:
		_drop()
		_flash = 1.0
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(0.2, scale.y, 1), 0.25)
		tw.parallel().tween_property(_m, "shader_parameter/fade", 0.0, 0.25).set_ease(Tween.EASE_IN)

	func _drop() -> void:
		if _done:
			return
		_done = true
		if is_instance_valid(_hum):
			_hum.queue_free()
		for s in [_rise, _pull]:
			if is_instance_valid(s):
				s.fade_out = 0.25
		if is_instance_valid(_light):
			_light.queue_free()
		if is_instance_valid(_crack):
			var tw := _crack.create_tween()
			tw.tween_property(_crack.material_override, "shader_parameter/amount", 0.0, 0.5)
			tw.tween_callback(_crack.queue_free)

	func _exit_tree() -> void:
		_drop()   # 맞아서 끊겨도 발밑 금이 남지 않게


static func blade(parent: Node3D, who: Node3D) -> Blade:
	if _blade_mesh == null:
		_blade_mesh = _make_blade_mesh()
	var b := Blade.new()
	b.mesh = _blade_mesh
	b.who = who
	parent.add_child(b)
	b.scale = Vector3(1, 0.01, 1)
	return b


## 한 단계 찼을 때: 칼끝 별빛 + 발밑 먼지 고리
static func level_up(world: Node, feet: Vector3, tip: Vector3, lv: int) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_SMOKE_RING, Vfx.FLAT, feet + Vector3.UP * 0.12, Vector3.ZERO, DUST, {"size": 0.5, "size2": 1.5 + 0.5 * lv, "life": 0.55, "bright": 0.6})
	s.add(Vfx.T_STAR, Vfx.GLOW, tip, Vector3.ZERO, GiantFx.gold(), {"size": 0.5 + 0.25 * lv, "size2": 0.1, "life": 0.22, "rot": 0.0, "bright": 3.0})
	for i in Vfx.count(6 + lv * 5):
		var d := Vector3(Vfx.rand(-1, 1), Vfx.rand(-0.4, 1), Vfx.rand(-1, 1)).normalized()
		s.add(Vfx.T_STREAK, Vfx.GLOW, tip, d * Vfx.rand(3.0, 7.0), GiantFx.gold(), {"size": 0.07, "size2": 0.02, "life": Vfx.rand(0.2, 0.4), "stretch": 0.35, "grav": 9.0, "drag": 2.0, "bright": 3.5})
	s.play(world, feet.y, false, 3)
	SkillFx.flash_light(world, tip, GiantFx.gold(), 1.2 + 0.8 * lv, 5.0, 0.25)
	Audio.play("ult_shatter", feet, -6.0 + 2.0 * lv, 1.1 - 0.12 * lv)


## ---------------- 터지기 ----------------

## feet 에서 fwd 로 length 만큼 가른다. k = 모은 정도 0~1
static func release(who: Node3D, feet: Vector3, fwd: Vector3, length: float, k: float) -> void:
	if who == null or not who.is_inside_tree():
		return
	var world := who.get_parent()
	fwd.y = 0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var space := who.get_world_3d().direct_space_state
	# 0.5m 마다 바닥 높이를 재서 계단·비탈을 따라가게 한다 (바닥이 없는 곳은 비운다)
	var n := int(ceil(length / 0.5)) + 1
	var pts := PackedVector3Array()
	var ok := PackedFloat32Array()
	var y := feet.y
	for i in n:
		var p := feet + fwd * (length * float(i) / float(n - 1))
		p.y = y
		var g := Vfx.ground(space, p)
		ok.append(0.0 if is_inf(g) else 1.0)
		y = y if is_inf(g) else g
		pts.append(Vector3(p.x, y, p.z))
	var seed := Vfx.rand(0.0, 40.0)
	_fissure(world, pts, ok, side, length, 0.95 + 0.55 * k, seed)
	_wave(world, pts, ok, side, fwd, length, 1.5 + 1.5 * k, seed)
	overhead(world, feet, fwd, 2.7 + 1.5 * k, GiantFx.gold(), seed)
	_debris(world, pts, ok, side, fwd, length, k)
	Vfx.shock(world, feet + fwd * 1.6 + Vector3.UP * 0.7, 2.6 + 1.6 * k, 0.38, 0.03 + 0.02 * k)
	_run_light(world, pts, fwd, k)
	Audio.play("ult_fissure", feet + fwd * 1.5, -4.0 * (1.0 - k), 1.1 - 0.16 * k)


## 바닥 금: 바닥 높이를 따라가는 띠 하나
static func _fissure(world: Node, pts: PackedVector3Array, ok: PackedFloat32Array, side: Vector3, length: float, half: float, seed: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in n:
		var d := length * float(i) / float(n - 1)
		for s: float in [-1.0, 1.0]:
			st.set_color(Color(1, 1, 1, ok[i]))
			st.set_uv2(Vector2(s * half, d))
			st.add_vertex(pts[i] + side * s * half + Vector3.UP * 0.045)
	_strip_index(st, n)
	var mi := Vfx.plane(world, st.commit(), FISSURE, GiantFx.gold(), -3)
	mi.top_level = true
	mi.global_transform = Transform3D.IDENTITY
	var m := mi.material_override as ShaderMaterial
	_start_values(m, {"front": 0.6, "heat": 1.0, "amount": 1.0})
	m.set_shader_parameter("length_m", length)
	m.set_shader_parameter("half_w", half)
	m.set_shader_parameter("seed", seed)
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/front", length + 1.0, RUN_TIME).from(0.6)
	tw.parallel().tween_property(m, "shader_parameter/heat", 0.0, CRACK_LIFE * 0.8).from(1.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(m, "shader_parameter/amount", 0.0, CRACK_LIFE * 0.2)
	tw.tween_callback(mi.queue_free)


## 금 양옆으로 벌어지며 달려 나가는 빛의 벽 두 장 (한 메시)
static func _wave(world: Node, pts: PackedVector3Array, ok: PackedFloat32Array, side: Vector3, fwd: Vector3, length: float, height: float, seed: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for s: float in [-1.0, 1.0]:
		for i in n:
			var u := float(i) / float(n - 1)
			for v: float in [0.0, 1.0]:
				st.set_color(Color(1, 1, 1, ok[i]))
				st.set_uv(Vector2(u, v))
				st.add_vertex(pts[i] + side * s * (0.06 + v * height * 0.42) - fwd * v * height * 0.30 + Vector3.UP * (0.02 + v * height))
	_strip_index(st, n)
	_strip_index(st, n, n * 2)
	var mi := Vfx.plane(world, st.commit(), WAVE, GiantFx.gold(), 0)
	mi.top_level = true
	mi.global_transform = Transform3D.IDENTITY
	var m := mi.material_override as ShaderMaterial
	_start_values(m, {"front": 0.08, "fade": 1.0})
	m.set_shader_parameter("length_m", length)
	m.set_shader_parameter("seed", seed)
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/front", 1.0, RUN_TIME).from(0.08)
	tw.tween_property(m, "shader_parameter/fade", 0.0, 0.34).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


## 머리 위에서 바닥까지 내려벤 호
static func overhead(world: Node, feet: Vector3, fwd: Vector3, radius: float, color := GiantFx.gold(), seed := 0.0) -> void:
	if _slash_mesh == null:
		_slash_mesh = _make_slash_mesh()
	var mi := Vfx.plane(world, _slash_mesh, SLASH, color, 1)
	# 살짝 비스듬히: 1인칭에서도 칼이 지나간 면이 보인다
	var b := Basis.looking_at(fwd, Vector3.UP) * Basis(Vector3.FORWARD, deg_to_rad(14.0))
	mi.top_level = true
	mi.global_transform = Transform3D(b.scaled(Vector3.ONE * radius), feet + Vector3.UP * 0.95)
	var m := mi.material_override as ShaderMaterial
	_start_values(m, {"head": 0.45, "fade": 1.0})
	m.set_shader_parameter("seed", seed)
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/head", 1.02, 0.07).from(0.45)
	tw.tween_property(m, "shader_parameter/fade", 0.0, 0.30).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


## 솟는 불기둥·불꽃·먼지·불티와 돌조각. 금이 지나가는 때에 맞춰 차례로 터진다
static func _debris(world: Node, pts: PackedVector3Array, ok: PackedFloat32Array, side: Vector3, fwd: Vector3, length: float, k: float) -> void:
	var back := Vfx.Sprites.new()    # 먼지 (먼저)
	var fire := Vfx.Sprites.new()    # 불꽃과 빛 (위에)
	var rocks := Vfx.Rocks.new()
	var n := pts.size()
	var f0 := pts[0] + fwd * 1.1
	back.add(Vfx.T_SMOKE_RING, Vfx.FLAT, pts[0] + Vector3.UP * 0.14, Vector3.ZERO, DUST, {"size": 0.7, "size2": 2.8 + k, "life": 0.75, "bright": 0.7})
	fire.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, f0 + Vector3.UP * 0.35, Vector3.ZERO, GiantFx.gold(), {"size": 0.8, "size2": 1.6 + k, "life": 0.13, "bright": 1.7})
	fire.add(Vfx.T_STAR, Vfx.GLOW, f0 + Vector3.UP * 0.4, Vector3.ZERO, GiantFx.gold(), {"size": 1.5 + k, "size2": 0.5, "life": 0.12, "rot": 0.0, "bright": 1.8})
	# 금을 따라 1.1m 마다 한 번씩 터진다
	var steps := int(clampf(length / 1.1, 3, 10))
	for i in steps:
		var u := (float(i) + 0.6) / float(steps)
		var idx := clampi(int(round(u * (n - 1))), 0, n - 1)
		if ok[idx] < 0.5:
			continue
		var p := pts[idx]
		var late := u * RUN_TIME
		var big := (0.75 + 0.5 * k) * Vfx.rand(0.8, 1.2) * (1.15 - 0.35 * u)
		fire.add(Vfx.T_JET, Vfx.JET, p + side * Vfx.rand(-0.2, 0.2), Vector3.ZERO, GiantFx.gold(),
				{"size": 0.55 * big, "size2": 0.95 * big, "life": Vfx.rand(0.26, 0.38), "delay": late, "stretch": 1.5, "rot": Vfx.rand(0, TAU), "bright": 1.1})
		for s: float in [-1.0, 1.0]:
			for j in Vfx.count(2):
				back.add(Vfx.pick(Vfx.T_SMOKE), Vfx.SMOKE, p + side * s * Vfx.rand(0.1, 0.5) + Vector3.UP * 0.25,
						side * s * Vfx.rand(2.0, 5.0) + Vector3.UP * Vfx.rand(0.6, 2.2) + fwd * Vfx.rand(0.0, 2.0), DUST.lerp(Color(0.76, 0.60, 0.42), Vfx.rand(0.0, 1.0)),
						{"size": 0.35 * big, "size2": Vfx.rand(0.8, 1.35) * big, "life": Vfx.rand(0.8, 1.5), "delay": late + Vfx.rand(0.0, 0.06), "drag": 3.4,
						"spin": Vfx.rand(-1.2, 1.2), "bright": 0.72})
			fire.add(Vfx.pick(FLAMES), Vfx.FIRE, p + side * s * 0.25 + Vector3.UP * 0.3, side * s * Vfx.rand(1.0, 2.6) + Vector3.UP * Vfx.rand(1.6, 3.6), GiantFx.gold(),
					{"size": 0.35 * big, "size2": 0.95 * big, "life": Vfx.rand(0.28, 0.5), "delay": late, "drag": 3.0, "spin": Vfx.rand(-2, 2), "bright": 1.0})
			for j in Vfx.count(4):
				fire.add(Vfx.T_STREAK, Vfx.GLOW, p + Vector3.UP * 0.1, side * s * Vfx.rand(1.0, 6.0) + Vector3.UP * Vfx.rand(3.0, 9.0) + fwd * Vfx.rand(-1.0, 3.0), GiantFx.ember(),
						{"size": 0.07, "size2": 0.02, "life": Vfx.rand(0.35, 0.8), "delay": late, "stretch": 0.35, "grav": 14.0, "drag": 0.8, "bright": 4.0})
			for j in Vfx.count(3):
				var c := ROCK.lerp(DUST, Vfx.rand(0.0, 0.7))
				rocks.add(p + side * s * 0.2, side * s * Vfx.rand(0.8, 3.6) + Vector3.UP * Vfx.rand(3.0, 7.0 + 2.0 * k) + fwd * Vfx.rand(-0.5, 2.0),
						Vfx.rand(0.035, 0.12) * (1.0 + 0.4 * k), c, Vfx.rand(1.3, 2.4), late, Vfx.rand(0.0, 2.2))
		# 남는 것: 금에서 천천히 떠오르는 불티
		for j in Vfx.count(3):
			fire.add(Vfx.T_DOT, Vfx.GLOW, p + side * Vfx.rand(-0.5, 0.5) + Vector3.UP * 0.05, Vector3(Vfx.rand(-0.3, 0.3), Vfx.rand(0.5, 1.3), Vfx.rand(-0.3, 0.3)), GiantFx.ember(),
					{"size": 0.035, "size2": 0.01, "life": Vfx.rand(0.9, 1.8), "delay": late + Vfx.rand(0.2, 1.1), "bright": 5.0})
	# 비탈·계단에서는 가장 낮은 바닥을 기준으로 (높은 쪽 기준이면 낮은 곳 불꽃이 지워진다)
	var low := pts[0].y
	for p in pts:
		low = minf(low, p.y)
	back.play(world, low - 0.05, false, -1)
	fire.play(world, low, false, 2)
	rocks.play(world, UltFx.glow(UltFx.HOT))


## 금과 함께 달려 나가며 바닥과 벽을 비추는 빛
static func _run_light(world: Node, pts: PackedVector3Array, fwd: Vector3, k: float) -> void:
	SkillFx.flash_light(world, pts[0] + fwd * 1.0 + Vector3.UP * 1.0, GiantFx.gold(), 2.2 + 1.6 * k, 7.0, 0.3)
	SkillFx.flash_light(world, pts[int(pts.size() * 0.65)] + Vector3.UP * 0.9, GiantFx.ember(), 2.0 + 2.0 * k, 8.0, 0.6)


## ---------------- 맞음 ----------------

static func hit(world: Node, pos: Vector3, away: Vector3, power: float) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR_X, Vfx.GLOW, pos, Vector3.ZERO, GiantFx.gold(), {"size": 1.5 * power, "size2": 0.5, "life": 0.16, "rot": Vfx.rand(-0.3, 0.3), "bright": 2.0})
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, GiantFx.gold(), {"size": 0.5 * power, "size2": 1.35 * power, "life": 0.2, "bright": 1.7})
	for i in Vfx.count(3):
		s.add(Vfx.pick(FLAMES), Vfx.FIRE, pos, away * Vfx.rand(1.0, 3.0) + Vector3.UP * Vfx.rand(0.0, 2.0), GiantFx.gold(),
				{"size": 0.3 * power, "size2": 0.85 * power, "life": Vfx.rand(0.25, 0.4), "drag": 3.0, "bright": 1.0})
	for i in Vfx.count(22):
		var d := (Vector3(Vfx.rand(-1, 1), Vfx.rand(-0.5, 1), Vfx.rand(-1, 1)).normalized() + away * 0.9).normalized()
		s.add(Vfx.T_STREAK, Vfx.GLOW, pos, d * Vfx.rand(4.0, 12.0), GiantFx.ember(),
				{"size": 0.08, "size2": 0.02, "life": Vfx.rand(0.2, 0.5), "stretch": 0.3, "grav": 12.0, "drag": 2.2, "bright": 4.0})
	s.play(world, -1000.0, false, 3)
	Vfx.shock(world, pos, 1.5 * power, 0.28, 0.03)
	SkillFx.flash_light(world, pos, GiantFx.gold(), 2.2 + power, 4.0 + 2.5 * power, 0.25)
	UltFx.hit_sound(pos, power)


## 셰이더 값은 한 번 넣어 둔 것만 트윈으로 움직일 수 있다
static func _start_values(m: ShaderMaterial, vals: Dictionary) -> void:
	for key in vals:
		m.set_shader_parameter(key, vals[key])


## ---------------- 메시 ----------------

## 점 두 줄(왼쪽·오른쪽 번갈아)을 띠로 잇는다
static func _strip_index(st: SurfaceTool, n: int, from := 0) -> void:
	for i in n - 1:
		var a := from + i * 2
		for j in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
			st.add_index(j)


static func _flat_quad(half: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [-half, half]:
		for x: float in [-half, half]:
			st.set_color(Color.WHITE)
			st.set_uv2(Vector2(x, z))
			st.add_vertex(Vector3(x, 0, z))
	_strip_index(st, 2)
	return st.commit()


## 십자로 겹친 두 장: 어느 쪽에서 봐도 칼날이 보인다
static func _make_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.42
	var i := 0
	for ax: Vector3 in [Vector3(w, 0, 0), Vector3(0, 0, w * 0.75)]:
		for v: float in [0.0, 1.0]:
			for s: float in [-1.0, 1.0]:
				st.set_uv(Vector2(s * 0.5 + 0.5, v))
				st.add_vertex(ax * s + Vector3.UP * lerpf(-0.3, 1.0, v))   # 칼날 가운데쯤부터 덮는다
		_strip_index(st, 2, i)
		i += 4
	return st.commit()


## 반지름 1 짜리 호: 뒤쪽 위(105도)에서 앞쪽 바닥(-17도)까지. 앞 = -Z
static func _make_slash_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	for i in n:
		var u := float(i) / float(n - 1)
		var a := deg_to_rad(lerpf(118.0, -17.0, u))
		var d := Vector3(0, sin(a), -cos(a))
		for v: float in [0.0, 1.0]:
			st.set_uv(Vector2(u, v))
			st.add_vertex(d * lerpf(0.42, 1.0, v))
	_strip_index(st, n)
	return st.commit()


## 첫 필살기 때 셰이더 준비로 멈칫하지 않게, 경기 시작 전 화면이 가려진 동안 한 번씩 그려 둔다
static func warmup(who: Node3D, pos: Vector3) -> void:
	var world := who.get_parent()
	var pts := PackedVector3Array([pos, pos + Vector3(0, 0, 0.2)])
	var ok := PackedFloat32Array([1.0, 1.0])
	_fissure(world, pts, ok, Vector3.RIGHT, 0.2, 0.1, 0.0)
	_wave(world, pts, ok, Vector3.RIGHT, Vector3.FORWARD, 0.2, 0.1, 0.0)
	overhead(world, pos, Vector3.FORWARD, 0.1)
	Vfx.shock(world, pos, 0.1)
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_DOT, Vfx.GLOW, pos, Vector3.ZERO, GiantFx.gold(), {"size": 0.02, "life": 0.3})
	s.play(world)
	var r := Vfx.Rocks.new()
	r.add(pos, Vector3.UP, 0.01, ROCK, 0.3)
	r.play(world)
	if _blade_mesh == null:
		_blade_mesh = _make_blade_mesh()
	var b := Vfx.plane(world, _blade_mesh, BLADE, GiantFx.gold())
	b.global_position = pos
	b.scale = Vector3.ONE * 0.05
	b.create_tween().tween_callback(b.queue_free).set_delay(0.3)
