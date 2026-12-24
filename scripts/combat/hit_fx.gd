class_name HitFx
extends RefCounted
## 기본 공격 이펙트: 베인 자국, 부딪힌 불꽃, 튀는 돌, 총구 불꽃. (필살기는 UltFx, 스킬은 SkillVfx)
##
## 재료는 Vfx(그리기 한 번짜리 조각 묶음)와 fx_cut 셰이더. 난수는 Vfx.rng 만 쓴다.
## 기본 공격은 1초에도 여러 번 나오므로 한 번에 그리기 1~3번, 0.5초 안에 끝나게 짧게 만든다.
## 색은 부르는 쪽이 준다 (무기 자취 색 SwingTrail). UltFx 의 색 함수는 쓰지 않는다: 필살기 색이 섞이지 않게.

const CUT := preload("res://scripts/shaders/fx_cut.gdshader")
const ORB := preload("res://scripts/shaders/fx_orb.gdshader")
const DUST := Color(0.62, 0.52, 0.40)
const HURT := Color(1.0, 0.20, 0.14)

static var _quad: QuadMesh


static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2, 2)
	return _quad


# ---------------- 재료 ----------------

## 사방으로 튀는 불똥
static func bits(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, v0: float, v1: float, o := {}) -> void:
	for i in Vfx.count(n):
		var d := (UltFx._dir(-0.7) + along).normalized()
		var opt := {"size": 0.055, "size2": 0.014, "life": Vfx.rand(0.14, 0.34), "stretch": 0.30, "grav": 11.0, "drag": 2.5, "bright": 3.2}
		opt.merge(o, true)
		s.add(Vfx.T_STREAK, Vfx.GLOW, pos, d * Vfx.rand(v0, v1), c, opt)


## 작은 돌·나무 조각
static func chips(world: Node, n: int, pos: Vector3, along: Vector3, c: Color, speed: float, size := 0.035, hot := 0.0) -> void:
	var r := Vfx.Rocks.new()
	for i in Vfx.count(n):
		r.add(pos, (UltFx._dir(-0.2) + along) * speed * Vfx.rand(0.5, 1.0), size * Vfx.rand(0.5, 1.3), c.lerp(DUST, Vfx.rand(0.0, 0.3)), Vfx.rand(0.5, 0.9), 0.0, hot)
	r.play(world)


## 휘두른 방향(axis)으로 그어지는 베인 자국. facing = 때린 방향(나 → 상대)
static func cut(world: Node, pos: Vector3, facing: Vector3, axis: Vector3, length: float, width: float, c: Color, edge: Color, life: float, bend := 0.0) -> void:
	var x := axis.normalized()
	var z := -facing.normalized()
	z -= x * z.dot(x)
	if z.length() < 0.1:
		z = Vector3.UP.cross(x)
	if z.length() < 0.1:
		z = Vector3.RIGHT.cross(x)
	z = z.normalized()
	var mi := Vfx.plane(world, quad(), CUT, c, 4)
	mi.top_level = true
	mi.global_transform = Transform3D(Basis(x * length * 0.5, z.cross(x) * width, z), pos - facing.normalized() * 0.25)
	var m := UltFx._vals(mi, {"k": 0.0, "bend": bend, "seed": Vfx.rand(0.0, 50.0), "edge": edge})
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/k", 1.0, life).from(0.0)
	tw.tween_callback(mi.queue_free)


## 가운데서 번쩍하는 별
static func flash(s: Vfx.Sprites, pos: Vector3, c: Color, size: float, life := 0.12) -> void:
	s.add(Vfx.T_STAR_X, Vfx.GLOW, pos, Vector3.ZERO, c, {"size": size, "size2": size * 0.4, "life": life, "rot": Vfx.rand(-0.4, 0.4), "bright": 1.9})
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, c, {"size": size * 0.3, "size2": size * 0.8, "life": life * 1.2, "bright": 1.4})


static func puffs(s: Vfx.Sprites, n: int, pos: Vector3, along: Vector3, c: Color, size: float, speed: float) -> void:
	UltFx._smoke(s, n, pos, along, c, size, speed, {"life": Vfx.rand(0.3, 0.55), "bright": 0.8})


# ---------------- 무기로 맞힌 자리 ----------------

## kind = FpFeel 의 fx. pos 맞은 자리, dir 때린 방향, axis 휘두른 방향, head/tail 무기 자취 색, k 큰 공격이면 1.35
static func weapon(world: Node, kind: String, pos: Vector3, dir: Vector3, axis: Vector3, head: Color, tail: Color, k: float) -> void:
	if world == null:
		return
	dir = dir.normalized()
	var at := pos - dir * 0.25
	# 밝은 경기장에서 하얗게 날아가지 않게: 자취의 앞 색에 뒤 색을 섞은 진한 색으로 그린다
	var hot := head
	head = head.lerp(tail, 0.6)
	var s := Vfx.Sprites.new()
	match kind:
		"cleave":
			cut(world, pos, dir, axis, 2.1 * k, 0.24 * k, hot, tail, 0.30)
			cut(world, pos + Vector3.DOWN * 0.12, dir, axis.rotated(dir, 0.16), 1.5 * k, 0.12 * k, hot, tail, 0.36)
			flash(s, at, hot, 0.55 * k)
			UltFx._flames(s, 4, at, axis * 0.8, hot, 0.34 * k, 3.0, {"life": Vfx.rand(0.18, 0.3)})
			bits(s, int(16 * k), at, axis * 1.2, hot, 4.0, 10.0)
			chips(world, int(5 * k), at, -dir + Vector3.UP, tail.darkened(0.3), 3.6)
		"flurry":
			var up := axis.cross(dir).normalized()
			cut(world, pos, dir, axis + up * 0.8, 0.95 * k, 0.085, head, tail, 0.18)
			cut(world, pos, dir, axis - up * 0.8, 0.95 * k, 0.085, head, tail, 0.22)
			bits(s, int(9 * k), at, -dir * 0.6, head, 3.0, 8.0)
		"pierce":
			# 꿰뚫고 나가는 불똥: 때린 방향으로 좁고 빠르게
			flash(s, at, tail, 0.60 * k, 0.12)
			var side := axis.cross(dir).normalized()
			cut(world, pos, dir, axis + side * 0.35, 1.0 * k, 0.07, head, tail, 0.16)
			cut(world, pos, dir, side - axis * 0.35, 0.7 * k, 0.06, head, tail, 0.20)
			bits(s, int(16 * k), at, dir * 3.4, head, 8.0, 17.0, {"grav": 3.0, "size": 0.07})
			bits(s, int(5 * k), at, -dir, tail, 2.0, 6.0)
			SkillFx.ring(world, at, tail, 0.42 * k, 0.2, dir)
		"blunt":
			flash(s, at, tail, 0.5 * k)
			SkillFx.ring(world, at, head, 0.68 * k, 0.24, dir)
			puffs(s, 4, at, -dir * 0.5, Color(0.86, 0.80, 0.70), 0.34 * k, 1.8)
			bits(s, int(8 * k), at, -dir * 0.6 + Vector3.UP * 0.3, head, 3.0, 7.0)
		"crush":
			flash(s, at, head, 0.75 * k, 0.15)
			SkillFx.ring(world, at, head, 1.05 * k, 0.3, dir)
			UltFx._flames(s, 4, at, Vector3.UP * 0.4, hot, 0.42 * k, 2.6, {"life": Vfx.rand(0.2, 0.34)})
			puffs(s, 4, at, Vector3.UP * 0.5, DUST, 0.36 * k, 2.6)
			bits(s, int(14 * k), at, Vector3.UP * 0.5 - dir * 0.3, head, 4.0, 10.0)
			chips(world, int(10 * k), at, Vector3.UP - dir * 0.4, Color(0.6, 0.52, 0.42), 4.6, 0.05, 0.5)
			Vfx.shock(world, at, 1.1 * k, 0.24, 0.022)
		"hook":
			# 낫이 걸려 끌려오는 자국: 휘어지고, 불똥은 내 쪽으로
			cut(world, pos, dir, axis + Vector3.UP * 0.3, 1.6 * k, 0.30 * k, head, tail, 0.26, 0.55)
			cut(world, pos + axis * 0.12, dir, axis - Vector3.UP * 0.2, 1.1 * k, 0.20 * k, head, tail, 0.32, -0.4)
			bits(s, int(12 * k), at, -dir * 1.3 + axis * 0.6, head.lerp(tail, 0.4), 3.0, 9.0)
			puffs(s, 2, at, -dir * 0.6, tail.darkened(0.45), 0.34 * k, 1.6)
		"arcane":
			flash(s, at, tail, 0.6 * k, 0.16)
			SkillFx.ring(world, at, tail, 0.8 * k, 0.28, dir)
			UltFx._flames(s, 5, at, -dir * 0.3, tail, 0.36 * k, 2.2, {"life": Vfx.rand(0.2, 0.36)})
			bits(s, int(14 * k), at, -dir * 0.4, tail, 2.5, 7.5, {"grav": 0.0, "drag": 4.0, "life": Vfx.rand(0.25, 0.5)})
		_:
			cut(world, pos, dir, axis, 1.55 * k, 0.15 * k, head, tail, 0.22)
			flash(s, at, head, 0.34 * k, 0.09)
			bits(s, int(12 * k), at, axis * 1.3, head, 4.0, 10.0)
	s.play(world, -1000.0, false, 3)


# ---------------- 부채 바람 · 대낫 갈고리 ----------------

## 바람결 초승달 셋이 돌며 앞으로 퍼지고, 가는 바람 줄기와 먼지가 따라간다 (up = 위로 올려 치는 바람)
static func gust(world: Node, from: Vector3, dir: Vector3, reach: float, up: bool, c: Color) -> void:
	if world == null:
		return
	dir = dir.normalized()
	var b := UltFx._look(dir)
	var to := from + dir * reach * (0.55 if up else 0.88) + (Vector3.UP * reach * 0.35 if up else Vector3.ZERO)
	for i in 3:
		var holder := Node3D.new()
		world.add_child(holder)
		holder.global_transform = Transform3D(b * Basis(Vector3.BACK, deg_to_rad(-55.0 + 50.0 * i)), from)
		var m := UltFx.moon(holder, c, 0.55)
		var t := 0.30 + 0.05 * i
		var tw := holder.create_tween().set_parallel(true)
		tw.tween_property(holder, "global_position", to, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(holder, "scale", Vector3.ONE * (2.0 + 0.3 * i), t).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "shader_parameter/fade", 0.0, t).from(1.0).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(holder.queue_free)
	var s := Vfx.Sprites.new()
	var go := (to - from).normalized()
	for i in Vfx.count(16):
		var v := (go + b.x * Vfx.rand(-0.45, 0.45) + b.y * Vfx.rand(-0.3, 0.3)) * reach * Vfx.rand(1.6, 3.2)
		s.add(Vfx.T_STREAK, Vfx.GLOW, from + go * 0.3, v, c, {"size": 0.05, "size2": 0.014, "life": Vfx.rand(0.22, 0.4), "stretch": 0.3, "drag": 2.0, "bright": 2.4})
	puffs(s, 4, from + go * 0.9, go * 1.6, c.lerp(Color(0.85, 0.85, 0.82), 0.6), 0.5, 3.5)
	s.play(world, -1000.0, false, 1)


## 빛으로 된 낫날이 앞으로 뻗었다가(시간의 38%) 끌려 돌아온다. 돌아올 때 불똥이 내 쪽으로 딸려 온다
static func hook(world: Node, from: Vector3, dir: Vector3, reach: float, time: float, c: Color) -> void:
	if world == null:
		return
	dir = dir.normalized()
	var holder := Node3D.new()
	world.add_child(holder)
	holder.global_transform = Transform3D(UltFx._look(dir), from + dir * 0.6)
	var m := UltFx.moon(holder, c, 0.95)
	holder.rotate_object_local(Vector3.BACK, deg_to_rad(30.0))   # 1인칭에서도 날의 면이 보이게 더 눕힌다
	holder.rotate_object_local(Vector3.UP, deg_to_rad(65.0))
	var far := from + dir * maxf(reach - 0.9, 0.6)
	var tw := holder.create_tween()
	tw.tween_property(holder, "global_position", far, time * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "rotation:y", holder.rotation.y - deg_to_rad(85.0), time * 0.5)
	tw.tween_property(holder, "global_position", from + dir * 0.9, time * 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(m, "shader_parameter/fade", 0.0, time * 0.8).from(1.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(holder.queue_free)
	var s := Vfx.Sprites.new()
	for i in Vfx.count(12):
		s.add(Vfx.T_STREAK, Vfx.GLOW, far + UltFx._dir(-1.0) * 0.35, -dir * Vfx.rand(3.0, 8.0), c,
				{"size": 0.05, "size2": 0.014, "life": Vfx.rand(0.25, 0.45), "delay": time * 0.45, "stretch": 0.32, "drag": 1.5, "bright": 2.8})
	puffs(s, 3, from + dir * reach * 0.5, dir * 0.5, c.darkened(0.45), 0.36, 1.2)
	s.play(world, -1000.0, false, 1)


# ---------------- 누구나 쓰는 맞음·부딪힘 ----------------

## 몸에 맞았다: 붉은 불똥이 튄다 (무기별 자국은 weapon 이 따로 그린다)
static func body(world: Node, pos: Vector3, dir: Vector3, amount: int) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	var k := clampf(amount / 16.0, 0.5, 1.4)
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, HURT, {"size": 0.12 * k, "size2": 0.42 * k, "life": 0.14, "bright": 1.2})
	bits(s, int(amount * 0.7), pos, dir.normalized() * 0.9, HURT, 2.5, 7.0, {"size": 0.06, "bright": 2.4})
	s.play(world, -1000.0, false, 2)


## 쇠와 쇠가 부딪혔다. 조각이 36개 이상이면 튕겨내기처럼 큰 순간이다
static func sparks(world: Node, pos: Vector3, normal: Vector3, amount: int, c: Color) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	var n := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var big := amount >= 36
	c = c.lerp(c * c, 0.6)   # 밝은 바닥 앞에서도 색이 보이게
	if amount >= 9:
		flash(s, pos, c, clampf(amount * 0.020, 0.2, 0.75), 0.16 if big else 0.10)
	bits(s, int(amount * 0.9), pos, n * 0.7, c, 3.5, 11.0 if big else 8.5, {"size": 0.07})
	if big:
		SkillFx.ring(world, pos, c, 0.85, 0.3, n)
		Vfx.shock(world, pos, 1.0, 0.26, 0.025)
		SkillFx.flash_light(world, pos, c, 2.2, 4.5, 0.2)
	s.play(world, -1000.0, false, 3)


## 벽·바닥·나무가 부서지거나 긁혔다: 그 색의 조각과 먼지
static func debris(world: Node, pos: Vector3, dir: Vector3, c: Color, amount: int) -> void:
	if world == null:
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	chips(world, amount, pos, d * 0.8, c, 4.2, 0.042)
	var s := Vfx.Sprites.new()
	puffs(s, clampi(amount / 4, 2, 6), pos, d * 0.5, c.lerp(DUST, 0.5), clampf(amount * 0.024, 0.25, 0.6), 2.0)
	s.play(world, -1000.0, false, -1)


# ---------------- 쏘기 ----------------

## 총구 불꽃(bullet) / 지팡이 끝에서 마력이 터져 나감(orb). fwd = 쏘는 방향
static func muzzle(world: Node, pos: Vector3, fwd: Vector3, kind: String, c: Color) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	fwd = fwd.normalized()
	if kind == "bullet":
		flash(s, pos + fwd * 0.05, c, 0.42, 0.08)
		for i in 3:
			s.add(Vfx.pick(GiantFx.FLAMES), Vfx.FIRE, pos + fwd * (0.05 + 0.07 * i), fwd * (2.0 + 1.5 * i), c, {"size": 0.21 - 0.045 * i, "size2": 0.08, "life": 0.09, "bright": 1.3})
		bits(s, 10, pos, fwd * 2.6, c, 5.0, 12.0, {"size": 0.05})
		UltFx._smoke(s, 3, pos + fwd * 0.12, fwd * 0.8 + Vector3.UP * 0.3, Color(0.78, 0.76, 0.74), 0.20, 1.0, {"life": Vfx.rand(0.35, 0.6), "bright": 0.7})
	else:
		flash(s, pos, c, 0.30, 0.14)
		bits(s, 9, pos, fwd * 0.8, c, 1.5, 5.0, {"grav": 0.0, "drag": 4.0, "size": 0.045, "life": Vfx.rand(0.2, 0.4)})
		SkillFx.ring(world, pos + fwd * 0.12, c, 0.34, 0.22, fwd)
	s.play(world, -1000.0, false, 3)


## 마력 구슬의 몸 (늘 나를 보는 판 하나)
static func orb(parent: Node3D, c: Color, strong: bool) -> MeshInstance3D:
	var mi := Vfx.plane(parent, quad(), ORB, c, 2)
	(mi.material_override as ShaderMaterial).set_shader_parameter("power", 1.0 if strong else 0.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.62 if strong else 0.42)
	mi.mesh = q
	return mi


## 처음 그릴 때 멈칫하지 않게 미리 그린다
static func warmup(world: Node, pos: Vector3) -> void:
	cut(world, pos, Vector3.FORWARD, Vector3.RIGHT, 0.02, 0.01, HURT, HURT, 0.3)
	chips(world, 1, pos, Vector3.UP, DUST, 0.1, 0.005)
	var o := orb(world, HURT, false)
	o.top_level = true
	o.global_position = pos
	(o.mesh as QuadMesh).size = Vector2.ONE * 0.01
	o.create_tween().tween_callback(o.queue_free).set_delay(0.3)
