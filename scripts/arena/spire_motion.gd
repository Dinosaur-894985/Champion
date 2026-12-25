class_name SpireMotion
extends Node3D
## 승천의 탑: 탑과 발코니를 세우고, 나선 돌판과 차오르는 폭풍을 움직인다 (자리는 SpireLayout 의 표).
## - 폭풍(level): 보스 단계가 정한 높이까지 차오른다. 잠긴 층은 사라진다. 빠진 몸은 바람이 크게 휘감아
##   남아 있는 가장 가까운 층 위로 던져 올린다 (피해 조금). 그래서 떨어져도 싸움이 끊기지 않는다.
## - 나선 돌판: 탑을 돌면서 위아래로 오르내린다.

signal announce(text: String, color: Color)

const LEVELS := {1: -4.0, 2: 5.0, 3: 13.5}
const WARN := 4.0                # 차오르기 전에 알리는 시간
const RISE := 1.8                # 차오르는 빠르기 (m/s)
const SWEEP := 1.25              # 휘감아 올리는 데 걸리는 시간
const HURT := 8
const PLATE_R := 13.3
const PLATE_TIME := 28.0

var arena: Arena
var level := -4.0
var want := -4.0
var tiers: Array[Node3D] = []    # 층마다 구조물 (0 은 바닥 층이라 빈 것)
var fighters: Array = []
var plates: Array[AnimatableBody3D] = []
var updrafts: Array[Updraft] = []
var _zips := []                  # [Zipline, 낮은 쪽 높이]
var _pads := []                  # [LaunchPad, 층]
var _t := 0.0
var _wait := 0.0
var _sea: MeshInstance3D
var _sea_m: ShaderMaterial
var _riding := {}                # 몸 -> {t, a, b, c, d} 폭풍이 던져 올리는 중
var _hurt_at := {}


static func build(a: Arena) -> SpireMotion:
	if a.layout != "spire":
		return null
	var s := SpireMotion.new()
	s.name = "Spire"
	s.arena = a
	a.add_child(s)
	s._build()
	return s


func set_fighters(list: Array) -> void:
	fighters = list
	for u in updrafts:
		u.fighters = list


# ---------------- 세우기 ----------------

func _build() -> void:
	var M: Dictionary = arena._mats
	for t in 4:
		var n := Node3D.new()
		n.name = "Tier%d" % t
		add_child(n)
		tiers.append(n)
	# 가운데 탑
	var core := Node3D.new()
	add_child(core)
	for k in 6:
		SpireLayout.put(core, "spire_a" if k % 2 == 0 else "spire_b", M, Transform3D(Basis(), Vector3(0, k * 5.5, 0)))
	SpireLayout.put(core, "spire_cap", M, Transform3D(Basis(), Vector3(0, SpireLayout.TOP, 0)))
	_prism(core, _ngon(SpireLayout.SPIRE_R), 0.0, SpireLayout.TOP + 1.6)
	SpireLayout.put(core, "gate", M, SpireLayout.turned(0.0, Vector3(0, 0, -17.2)))
	for s in [-1.0, 1.0]:
		_box(core, Vector3(s * 2.9, 2.7, -17.2), Vector3(1.3, 5.4, 1.3))
	for t in [1, 2, 3]:
		_deck(t, M)
	for c in SpireLayout.COVERS:
		var p := SpireLayout.at(c[1], c[2], SpireLayout.TIERS[c[0]])
		SpireLayout.put(tiers[c[0]], "cover_pillar", M, SpireLayout.turned(c[1], p))
		var body := StaticBody3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.74
		sh.height = 3.4
		var cs := CollisionShape3D.new()
		cs.shape = sh
		body.add_child(cs)
		body.position = p + Vector3.UP * 1.7
		tiers[c[0]].add_child(body)
	for i in SpireLayout.ISLETS:
		var p := SpireLayout.at(i[2], SpireLayout.ISLET_R, i[3])
		SpireLayout.put(tiers[i[1]], "islet", M, Transform3D(Basis(), p))
		_prism(tiers[i[1]], _ngon(2.35), -0.5, 0.0, p)
		SpireLayout.put(tiers[i[1]], "lamp", M, ArenaKit.at(p + SpireLayout.at(i[2], 1.95)), false)
	for d in SpireLayout.PADS:
		var to: Array = d[3]
		var pad := LaunchPad.new()
		var from := SpireLayout.at(d[1], d[2], SpireLayout.TIERS[d[0]])
		tiers[d[0]].add_child(pad)
		pad.setup("spire_%d_%d" % [d[0], d[1]], from, SpireLayout.at(to[0], to[1], to[2]), d[4], M)
		arena.pads.append(pad)
		_pads.append([pad, d[0]])
	for z in SpireLayout.ZIPS:
		var zl := Zipline.new()
		add_child(zl)
		zl.setup(z[0], SpireLayout.at(z[1], SpireLayout.ISLET_R - 0.8, z[2] + 2.45), SpireLayout.at(z[3], SpireLayout.ISLET_R - 0.8, z[4] + 2.35), M)
		arena.ziplines.append(zl)
		_zips.append([zl, z[4]])
	for deg in [0.0, 180.0]:
		var u := Updraft.new()
		add_child(u)
		u.setup(SpireLayout.at(deg, SpireLayout.DRAFT_R), SpireLayout.DRAFT_TOP, M)
		updrafts.append(u)
	for k in 2:
		var b := AnimatableBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		b.sync_to_physics = true
		b.set_meta("no_climb", true)
		b.set_meta("no_grapple", true)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.45
		sh.height = 0.45
		cs.shape = sh
		cs.position.y = -0.225
		b.add_child(cs)
		SpireLayout.put(b, "plate", M)
		b.transform = _plate_xf(k)
		add_child(b)
		plates.append(b)
	LowPoly.merge_static(core)
	for t in tiers:
		LowPoly.merge_static(t)
	_sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(760, 760)
	pm.subdivide_width = 90
	pm.subdivide_depth = 90
	_sea.mesh = pm
	_sea_m = ShaderMaterial.new()
	_sea_m.shader = preload("res://scripts/shaders/storm_sea.gdshader")
	_sea_m.set_shader_parameter("noise_tex", RenderStyle.cloud_texture())
	_sea_m.set_shader_parameter("haze", SpireLayout.ENV.fog)
	_sea.material_override = _sea_m
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea.position.y = level
	add_child(_sea)


func _deck(t: int, M: Dictionary) -> void:
	var y: float = SpireLayout.TIERS[t]
	for s in SpireLayout.SEGS[t]:
		SpireLayout.put(tiers[t], "deck_seg", M, SpireLayout.turned(s, Vector3(0, y, 0)))
		var pts := PackedVector2Array()
		for k in 5:
			var p := SpireLayout.at(float(s) - 15.0 + k * 7.5, SpireLayout.R_OUT)
			pts.append(Vector2(p.x, p.z))
		for k in 2:
			var p := SpireLayout.at(float(s) + 15.0 - k * 30.0, SpireLayout.R_IN)
			pts.append(Vector2(p.x, p.z))
		_prism(tiers[t], pts, -SpireLayout.THICK, 0.0, Vector3(0, y, 0))
		# 바깥 가장자리 등 (이음매마다)
		if int(s) % 60 == 0 or int(s) % 60 == 45 or int(s) % 60 == -15:
			SpireLayout.put(tiers[t], "lamp", M, ArenaKit.at(SpireLayout.at(s, SpireLayout.R_OUT - 0.32, y)), false)
	# 탑과 잇는 들보: 바람 기둥이 없는 쪽에만. 걸어서 탑에 붙을 수 있다
	for deg in [60.0, 120.0, 240.0, 300.0]:
		if not SpireLayout.has_deck(t, deg):
			continue
		var mid := SpireLayout.at(deg, 4.7, y - 0.28)
		var beam := LowPoly.part(tiers[t], LowPoly.box(Vector3(3.7, 0.5, 0.95)), M.stone2, mid)
		beam.rotation.y = -deg_to_rad(deg)
		var body := _box(tiers[t], mid, Vector3(3.7, 0.5, 0.95))
		body.rotation.y = -deg_to_rad(deg)


static func _ngon(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 8:
		var a := TAU * k / 8.0 + PI / 8.0
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


func _prism(parent: Node3D, base: PackedVector2Array, y0: float, y1: float, pos := Vector3.ZERO) -> StaticBody3D:
	var pts := PackedVector3Array()
	for p in base:
		pts.append(Vector3(p.x, y0, p.y))
		pts.append(Vector3(p.x, y1, p.y))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)
	return body


func _box(parent: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	return arena._static_box_in(parent, pos, size)


# ---------------- 자리 묻기 (보스와 폭풍이 쓴다) ----------------

## 폭풍에 잠기지 않은 가장 낮은 층
func low_tier() -> int:
	for t in 4:
		if SpireLayout.TIERS[t] > maxf(level, want) + 0.5:
			return t
	return 3


## p 가 있는 높이의 층 (발밑에 가장 가까운, 잠기지 않은 층)
func tier_of(p: Vector3) -> int:
	var best := low_tier()
	for t in range(best, 4):
		if p.y > float(SpireLayout.TIERS[t]) - 1.5:
			best = t
	return best


## p 발밑의 바닥. 허공이면 가장 가까운 발코니 위
func floor_under(p: Vector3) -> Vector3:
	for t in range(3, low_tier() - 1, -1):
		var y: float = SpireLayout.TIERS[t]
		if p.y < y - 0.6:
			continue
		var r := Vector2(p.x, p.z).length()
		if t == 0:
			if r < SpireLayout.HALF - 0.4 and r > SpireLayout.SPIRE_R + 0.8:
				return Vector3(p.x, 0.0, p.z)
		elif r > SpireLayout.R_IN and r < SpireLayout.R_OUT and SpireLayout.has_deck(t, SpireLayout.deg_of(p)):
			return Vector3(p.x, y, p.z)
		for i in SpireLayout.ISLETS:
			if i[1] == t and absf(p.y - float(i[3])) < 3.0:
				var c := SpireLayout.at(i[2], SpireLayout.ISLET_R, i[3])
				if Vector2(p.x - c.x, p.z - c.z).length() < 2.3:
					return Vector3(p.x, c.y, p.z)
	return perch(p)


## p 에 가장 가까운 설 자리: 층 가운데 줄 위 (바닥 층이면 탑 둘레)
func perch(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for t in range(low_tier(), 4):
		var deg := SpireLayout.near_deck(t, SpireLayout.deg_of(p), 8.0)
		var q := SpireLayout.at(deg, 7.9 if t > 0 else clampf(Vector2(p.x, p.z).length(), 9.0, 16.0), SpireLayout.TIERS[t])
		var d := q.distance_to(p)
		if d < best_d:
			best_d = d
			best = q
	return best


func pickup_spots() -> Array:
	var out := []
	for i in SpireLayout.ISLETS:
		if float(i[3]) > maxf(level, want) + 1.0:
			out.append({"id": "islet_%d" % i[2], "pos": SpireLayout.at(i[2], SpireLayout.ISLET_R, i[3]), "ring": 0, "name": i[0]})
	return out


# ---------------- 폭풍 ----------------

## 보스 단계가 바뀌었다: 잠깐 알린 뒤 차오른다
func set_phase(p: int) -> void:
	want = LEVELS[p]
	_wait = WARN if want > level else 0.0
	if want > level:
		announce.emit("폭풍이 차오른다! 위층으로 올라가라!", Color(0.62, 0.82, 1.0))
		Audio.play("floor_warn")
		Audio.play("ult_gale", Vector3(0, level + 4.0, 0), 4.0, 0.6)


## 점검·사진: 바로 그 높이로
func jump_to(p: int) -> void:
	want = LEVELS[p]
	level = want
	_wait = 0.0
	_drown()


func _drown() -> void:
	_sea.position.y = level
	for t in range(1, 4):
		var gone: bool = float(SpireLayout.TIERS[t]) + 1.2 < level
		if tiers[t].visible == gone:
			tiers[t].visible = not gone
			for b in tiers[t].find_children("*", "StaticBody3D", true, false):
				(b as StaticBody3D).collision_layer = 0 if gone else 1
	for z in _zips:
		var on: bool = z[1] + 1.0 > level
		z[0].alive = on
		z[0].visible = on


func _plate_xf(k: int) -> Transform3D:
	var f := _t / PLATE_TIME + k * 0.5
	var lo := maxf(1.2, level + 2.6)
	var y := lerpf(lo, SpireLayout.TIERS[3] - 0.2, 0.5 - 0.5 * cos(f * TAU))
	return Transform3D(Basis(Vector3.UP, -f * TAU * 1.5), SpireLayout.at(rad_to_deg(f * TAU * 1.5) + 90.0, PLATE_R, y))


func _physics_process(delta: float) -> void:
	_t += delta
	for k in plates.size():
		plates[k].transform = _plate_xf(k)
	if _wait > 0.0:
		_wait -= delta
	elif level != want:
		level = move_toward(level, want, RISE * delta)
		_drown()
	var angry := 1.0 if level != want else 0.0
	_sea_m.set_shader_parameter("anger", move_toward(float(_sea_m.get_shader_parameter("anger") if _sea_m.get_shader_parameter("anger") != null else 0.0), angry, delta))
	for f in fighters:
		if not is_instance_valid(f) or f.get("net_puppet") == true:
			continue
		if _riding.has(f):
			_sweep(f, delta)
		elif f.global_position.y < level + 0.1:
			_catch(f)


## 폭풍에 닿았다: 바깥으로 크게 휘돌아 남은 층 위로 던져 올린다 (도중에 발코니 밑에 부딪히지 않게)
func _catch(f: Node3D) -> void:
	var to := perch(f.global_position)
	if f.dead:
		f.global_position = to + Vector3.UP * 0.1   # 쓰러진 몸은 친구가 일으킬 수 있게 위로 옮긴다
		f.velocity = Vector3.ZERO
		return
	if f.sm.state != "free":
		f.sm.go("free")
	var from := f.global_position
	var out := to
	out.y = 0.0
	out = out.normalized() if out.length() > 0.5 else Vector3.RIGHT
	var here := Vector3(from.x, 0, from.z)
	here = here.normalized() if here.length() > 0.5 else out
	_riding[f] = {"t": 0.0, "a": from, "b": here * 19.0 + Vector3.UP * (from.y + 1.0), "c": out * 16.0 + Vector3.UP * (to.y + 7.0), "d": to + Vector3.UP * 0.4}
	f._iframes = maxf(f._iframes, SWEEP)
	f.vkit.reset_fall()
	Audio.play("ult_gale", from, 2.0, 1.1)
	SkillFx.ring(arena, from + Vector3.UP * 0.4, Color(0.62, 0.86, 1.0), 2.6, 0.5)
	if arena.director.running and _t - float(_hurt_at.get(f, -9.0)) > 1.0:
		_hurt_at[f] = _t
		f._take_damage(mini(HURT, maxi(f.hp - 1, 0)), Vector3.ZERO)   # 폭풍만으로 쓰러지지는 않는다
	if f is Player:
		f.combat_event.emit("폭풍이 몸을 띄워 올린다!", Color(0.62, 0.86, 1.0))


func _sweep(f: Node3D, delta: float) -> void:
	var r: Dictionary = _riding[f]
	r.t += delta / SWEEP
	if r.t >= 1.0 or f.dead:
		_riding.erase(f)
		f.velocity = Vector3.DOWN * 2.0
		return
	var p: Vector3 = (r.a as Vector3).bezier_interpolate(r.b, r.c, r.d, smoothstep(0.0, 1.0, r.t) * 0.6 + r.t * 0.4)
	f.velocity = Vector3.ZERO
	f.global_position = p
	f.vkit.reset_fall()
