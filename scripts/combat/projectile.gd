class_name Projectile
extends Node3D
## 날아가는 수리검. 플레이어와 AI 가 같이 쓴다.
## 매 프레임 지나간 길을 광선으로 검사해서, 처음 닿은 것에 맞는다.
##   사람(플레이어/AI)  : 근접 공격과 같은 판정 (막기, 튕겨내기, 피하기가 그대로 된다)
##   기둥/허수아비 : take_hit
##   벽과 바닥          : 꽂혀서 잠깐 남았다 사라진다
## 막히면 튕겨 나가 떨어진다. 맞기 직전에 막으면(튕겨내기) 던진 사람에게 되돌아간다. 피하면 그대로 지나간다.
## 멀리 날아갈수록 약해진다 (Weapons.falloff_mult). 떨어진 수리검은 던진 사람이 가까이 지나가면 주워 간다.
## 내가 던진 수리검은 잘 보이고 줍기 쉽다: 바닥에 떠서 빛나고(벽 너머로도 표시), 다가가면 끌려온다.

const GRAVITY := 3.0           # 아주 조금 떨어진다 (멀리 던지면 살짝 낮게)
const LIFE := 2.2
const STUCK_LIFE := 1.6
const SPIN := 34.0             # 초당 회전 (라디안)
const PICK_LIFE := 10.0        # 주울 수 있는 수리검이 바닥에 남아 있는 시간
const PICK_RADIUS := 1.7       # 이만큼 가까이 지나가면 줍는다
const MY_PICK_LIFE := 20.0     # 내 수리검은 더 오래 남는다
const MAGNET_RADIUS := 3.6     # 내 수리검은 이 안에 들면 끌려온다 (사이에 벽이 없을 때)
const MAGNET_HEIGHT := 3.0
const MAGNET_SPEED := 9.0      # 끌려오기 시작할 때 빠르기 (점점 빨라진다)
const SETTLE_TIME := 0.3       # 꽂힌 뒤 이만큼 있다가 떠오른다 (벽이면 바닥으로 떨어진다)
const HOVER := 0.4             # 바닥에서 떠 있는 높이
const BEACON_COLOR := Color(0.78, 0.16, 1.0)   # 맵에 잘 안 쓰는 보라: 금빛·청록·흰 배경 어디서나 띈다
const REFLECT_SPEED := 0.9     # 튕겨 돌려보낼 때 빠르기 배율
const AIM_RADIUS := 0.42       # 노린 상대 몸 둘레 이만큼 안을 지나가면 맞는다 (얇은 몸에 너무 깐깐하지 않게)

var velocity := Vector3.ZERO
var thrower: Node3D
var target: Node3D             # 노리는 상대 (조금씩 따라 휜다)
var homing := 0.0              # 초당 방향을 틀어 주는 정도
var info := {}
var origin := Vector3.ZERO     # 던진 곳 (거리에 따른 약화)

var _life := LIFE
var _stuck := false
var _bounced := false
var _model: MeshInstance3D
var _ray := PhysicsRayQueryParameters3D.new()
var _hit_any := false


## 수리검 하나를 던진다. dir: 날아갈 방향, info: 맞았을 때 판정 (근접 공격과 같은 모양)
static func launch(world: Node, from: Vector3, dir: Vector3, speed: float, hit_info: Dictionary,
		by: Node3D, aim_at: Node3D = null, homing_power := 0.0) -> Projectile:
	var p := Projectile.new()
	p.velocity = dir.normalized() * speed
	p.thrower = by
	p.target = aim_at
	p.homing = homing_power
	p.info = hit_info.duplicate()
	p.info["projectile"] = true
	world.add_child(p)
	p.global_position = from
	p.origin = from
	if aim_at != null and aim_at.has_method("on_incoming_object"):
		aim_at.on_incoming_object(p)
	return p


const SHIELD_RANGE := 17.0      # 던진 방패가 나가는 거리 (더 가면 돌아온다)
const SHIELD_BACK := 24.0       # 돌아올 때 빠르기 (점점 빨라진다)
const SHIELD_RADIUS := 0.65     # 방패는 넓어서 몸에서 이만큼 떨어져 지나가도 맞는다
const SHIELD_BACK_RADIUS := 0.9 # 돌아올 때는 조금 더 넉넉하게
const SHIELD_TARGET_RADIUS := 1.1  # 돌아오는 방패가 연습용 표적에 닿는 거리 (과녁 반지름 0.55 + 방패)
const SHIELD_BACK_DAMAGE := 0.6 # 돌아오며 맞으면 던질 때 피해의 이만큼
var _touched := []              # 방패: 이번 길에서 이미 닿은 상대 (한 번 던져 같은 상대를 두 번 때리지 않게)
var _returning := false        # 방패: 던진 사람 손으로 돌아가는 중
var _back_t := 0.0
var _arrow := false            # 활의 화살 (돌지 않고 나는 쪽을 향한다)
var _arrow_node: Node3D
var _shot := ""                # "arrow" 화살, "bullet" 총알, "orb" 마력 구슬, "shield" 방패, "" 수리검
var _straight := false         # 돌지 않고 나는 쪽을 향한다 (화살·총알·구슬)


func _ready() -> void:
	_shot = str(info.get("shot", ""))
	_arrow = _shot == "arrow"
	_straight = _shot in ["arrow", "bullet", "orb"]
	if _shot in ["bullet", "orb"]:
		_arrow_node = _build_shot(_shot, info.get("accent", Color(0.55, 0.8, 1.0)), info.get("guard", "") == "break")
	if _arrow:
		_arrow_node = Weapons.build_arrow(self, Color(0.9, 0.35, 0.25))
		_arrow_node.position = Vector3(0, 0, 0.38)   # 화살 가운데가 날아가는 점
		if info.get("guard", "") == "break":
			for m in _arrow_node.find_children("*", "MeshInstance3D", true, false):
				var mm := (m as MeshInstance3D).material_override as StandardMaterial3D
				if mm:
					mm = mm.duplicate()
					mm.emission_enabled = true
					mm.emission = Color(1.0, 0.75, 0.35)
					mm.emission_energy_multiplier = 0.9
					m.material_override = mm
	_model = MeshInstance3D.new()
	_model.mesh = Weapons.shuriken_mesh()
	var m := LowPoly.mat(Color(0.86, 0.88, 0.92), 0.35, 0.45)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.45)
	m.emission_energy_multiplier = 0.6 if info.get("guard", "") == "break" else 0.15
	_model.material_override = m
	_model.scale = Vector3.ONE * 1.35
	_model.visible = not _straight
	if _shot == "shield":
		# 방패: 앞면을 위로 비스듬히 눕혀 원반처럼 돌며 난다
		_model.mesh = null
		_model.material_override = null
		_model.scale = Vector3.ONE
		var hold := Node3D.new()
		hold.rotation_degrees = Vector3(55, 0, 0)
		_model.add_child(hold)
		Weapons.build_model(hold, "shield", true, {"accent": info.get("accent", Color(0.08, 0.55, 0.56))})
	add_to_group("projectiles")
	add_child(_model)
	_ray.collision_mask = 1 | 2 | 4 | Decoy.LAYER
	_ray.hit_from_inside = false
	if thrower is CollisionObject3D:
		_ray.exclude = [(thrower as CollisionObject3D).get_rid()]
	if thrower is Duelist and (thrower as Duelist).squad:
		# 협공하는 AI 끼리는 서로의 화살·수리검에 맞지 않는다 (되튕겨 나온 것은 _reflect 에서 다시 정한다)
		for mate in (thrower as Duelist).squad.alive():
			if mate != thrower:
				_ray.exclude = _ray.exclude + [(mate as Duelist).get_rid()]
	_face()
	_make_tail.call_deferred()


## 날아가는 수리검 뒤의 가는 꼬리 (빛 자취). 수리검이 사라져도 꼬리는 잠깐 남았다가 지워진다.
var _tail: SwingTrail

func _make_tail() -> void:
	if not is_inside_tree():
		return
	var a := Node3D.new()
	a.position = Vector3(0, 0.035, 0)
	add_child(a)
	var b := Node3D.new()
	b.position = Vector3(0, -0.035, 0)
	add_child(b)
	var style := "star_tail"
	if _arrow:
		style = "arrow_tail"
	elif _shot == "bullet":
		style = "bullet_tail"
	elif _shot == "shield":
		style = "shield_tail"
		a.position = Vector3(0.22, 0, 0)
		b.position = Vector3(-0.22, 0, 0)
	elif _shot == "orb":
		style = "orb_tail"
		a.position.y = 0.07
		b.position.y = -0.07
	var by = thrower.get("build") if is_instance_valid(thrower) else null
	_tail = SwingTrail.attach(null, get_parent(), a, b, style, by.paint.trail if by is CharacterBuild else "")
	_tail.auto_free = true
	_tail.emitting = true


func _face() -> void:
	if velocity.length() > 0.1:
		var up := Vector3.UP if absf(velocity.normalized().y) < 0.95 else Vector3.FORWARD
		look_at(global_position + velocity, up)


func _physics_process(delta: float) -> void:
	# 던진 사람이 시간 감속에 걸려 있으면 날아가는 것도 느리다
	if is_instance_valid(thrower) and thrower.get("skills") is SkillKit:
		delta *= (thrower.skills as SkillKit).time_mult()
	_life -= delta
	if _stuck:
		if _life <= 0.0:
			queue_free()
		elif _beacon != null:
			_wait_pick(delta)
		elif info.get("ammo", false) and not info.get("no_pick", false) and is_instance_valid(thrower) and thrower.has_method("pick_up_star"):
			var d := thrower.global_position + Vector3.UP * 0.9 - global_position
			if Vector2(d.x, d.z).length() < PICK_RADIUS and absf(d.y) < 2.2 and thrower.pick_up_star():
				queue_free()
		return
	if _returning:
		_fly_back(delta)
		return
	if _shot == "shield" and (_life <= 0.0 or origin.distance_to(global_position) > SHIELD_RANGE):
		_come_back()
		return
	if _life <= 0.0:
		queue_free()
		return
	if _bounced:
		velocity.y -= 18.0 * delta
	else:
		if _shot != "shield":
			velocity.y -= GRAVITY * delta
		if homing > 0.0 and is_instance_valid(target) and target.get("dead") != true:
			var want := (_aim_point(target) - global_position)
			if want.dot(velocity) > 0.0:   # 이미 지나쳤으면 따라가지 않는다
				var spd := velocity.length()
				velocity = velocity.normalized().slerp(want.normalized(), clampf(homing * delta, 0.0, 1.0)) * spd
	var step := velocity * delta
	var from := global_position
	var to := from + step
	# 노린 상대: 몸 둘레를 지나가면 맞는다 (광선이 얇은 몸을 비껴가는 것을 막는다)
	if _shot == "shield":
		var near := _shield_touch(from, to, SHIELD_RADIUS)
		if near != null:
			_strike(near, step.normalized())
			return
	elif not _bounced and is_instance_valid(target) and target != thrower:
		var c := _aim_point(target)
		var cl := Geometry3D.get_closest_point_to_segment(c, from, to)
		if cl.distance_to(c) < AIM_RADIUS and _clear(from, cl):
			global_position = cl
			_strike(target, step.normalized())
			return
	_ray.from = from
	_ray.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		global_position = to
		if _straight:
			if _bounced:
				rotate_object_local(Vector3.RIGHT, 14.0 * delta)   # 튕겨난 화살은 빙글빙글 떨어진다
			else:
				_face()
			return
		_model.rotate_object_local(Vector3.UP, SPIN * delta)
		_face_keep_spin()
		return
	var col: Object = hit.collider
	global_position = hit.position
	if _bounced:
		_stick(hit.normal)
		return
	if col != null and (col.has_method("receive_attack") or col.has_method("take_hit")) and col != thrower:
		_strike(col as Node3D, step.normalized())
	else:
		_stick(hit.normal)


func _face_keep_spin() -> void:
	var spin := _model.transform.basis
	_face()
	_model.transform.basis = spin


func _aim_point(n: Node3D) -> Vector3:
	return n.global_position + Vector3.UP * 1.15


## 앞이 벽에 막혀 있지 않나
func _clear(a: Vector3, b: Vector3, body: Node3D = target) -> bool:
	if a.distance_to(b) < 0.05:
		return true
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = _ray.exclude
	if is_instance_valid(body) and body is CollisionObject3D:
		q.exclude = q.exclude + [(body as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 돌풍에 날려 되돌아간다 (WeaponKit.deflect). 되돌렸으면 true
func blow_back(by: Node3D) -> bool:
	if _stuck or _bounced or _returning or not is_instance_valid(thrower) or thrower == by or bool(thrower.get("dead")):
		return false
	if by is Fighter and (by as Fighter).is_ally(thrower):
		return false
	Fx.sparks(get_parent(), global_position, -velocity.normalized(), 14, UltKit.C_TEMPEST)
	Audio.play("parry", global_position, -5.0, 1.3)
	if _shot == "shield":
		_touched.append(by)
		_come_back(true)
		return true
	_reflect(by, 1.0)
	info.reflected = true
	return true


## 방패: from→to 길 둘레 radius 안에 있는 상대 (이번 길에서 이미 닿은 상대는 빼고). 있으면 방패를 그 자리로 옮긴다
func _shield_touch(from: Vector3, to: Vector3, radius: float) -> Node3D:
	if not is_instance_valid(thrower):
		return null
	var best: Node3D = null
	var best_d := INF
	var at := to
	for f in UltKit.foes(thrower):
		if f in _touched:
			continue
		var c := _aim_point(f)
		var cl := Geometry3D.get_closest_point_to_segment(c, from, to)
		var d := from.distance_to(cl)
		if cl.distance_to(c) < radius and d < best_d and _clear(from, cl, f):
			best = f
			best_d = d
			at = cl
	if best != null:
		global_position = at
	return best


## 방패: 어디에 닿았든 던진 사람 손으로 돌아간다. 가는 길에 피한 상대도 돌아오는 길에는 맞을 수 있다.
## hit: 방금 닿은 상대에게서 되돌아오는 길인가 (그 상대는 다시 맞지 않는다)
func _come_back(hit := false) -> void:
	_touched = _touched.slice(-1) if hit else []
	if not _returning:
		Audio.play("swing_shield", global_position, -4.0, 1.15)
	_returning = true
	target = null
	_back_t = 0.0
	if is_in_group("projectiles"):
		remove_from_group("projectiles")


## 돌아오는 길에 닿은 연습용 표적을 모두 맞힌다 (표적은 싸우는 상대가 아니라 UltKit.foes 에 없다)
func _touch_targets(from: Vector3, to: Vector3) -> void:
	for n in get_tree().get_nodes_in_group("practice_targets"):
		var t := n as PracticeTarget
		if t.down or t in _touched:
			continue
		var c := t.center()
		var cl := Geometry3D.get_closest_point_to_segment(c, from, to)
		if cl.distance_to(c) < SHIELD_TARGET_RADIUS and _clear(from, cl, t):
			_strike_back(t, (to - from).normalized())


func _fly_back(delta: float) -> void:
	_back_t += delta
	if not is_instance_valid(thrower) or thrower.get("dead") == true:
		queue_free()
		return
	var to := thrower.global_position + Vector3.UP * 1.1
	var from := global_position
	var next := from.move_toward(to, (SHIELD_BACK + 30.0 * _back_t) * delta)
	var near := _shield_touch(from, next, SHIELD_BACK_RADIUS)
	if near != null:
		_strike_back(near, (to - from).normalized())
	_touch_targets(from, next)
	global_position = next
	_model.rotate_object_local(Vector3.UP, SPIN * delta)
	if global_position.distance_to(to) < 0.7 or _back_t > 2.0:
		if thrower.has_method("catch_shield"):
			thrower.catch_shield()
		queue_free()


## 돌아오는 방패가 상대를 스친다: 약하게 때리고 멈추지 않고 손으로 온다. 뒤에서 오므로 앞을 막고 있어도 맞는다
func _strike_back(body: Node3D, dir: Vector3) -> void:
	_touched.append(body)
	if body.get("net_puppet") == true:
		return   # 온라인 상대 몸은 상대 컴퓨터가 판정한다
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	var back := info.duplicate()
	back.damage = maxi(1, int(round(float(info.damage) * SHIELD_BACK_DAMAGE)))
	back.react = "flinch"
	back.guard = "normal"
	back.from = body.global_position - flat * 2.0
	var result := ""
	if body.has_method("receive_attack"):
		result = str(body.receive_attack(back, thrower))
	else:
		result = str(body.take_hit(back, flat, thrower))
	if thrower.has_method("on_projectile_result"):
		thrower.on_projectile_result(result, back, body)
	if UltKit.landed(result):
		Fx.impact(get_parent(), global_position, dir + Vector3.UP * 0.2, Color(0.75, 0.1, 0.08), 8)
		Audio.play("hit_shield", global_position, -2.0)
		Fx.hitstop(get_parent(), Weapons.hitstop_time("shield", false))
	elif result not in ["dodged", "none"]:
		Fx.sparks(get_parent(), global_position, -dir, 12, Color(1.0, 0.85, 0.5))


func _strike(body: Node3D, dir: Vector3) -> void:
	_touched.append(body)
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	var result := ""
	var hit_info := info
	if info.has("falloff_w"):
		# 멀리서 맞으면 약해진다
		hit_info = info.duplicate()
		hit_info.damage = maxi(1, int(round(float(info.damage) * Weapons.falloff_mult(str(info.falloff_w), origin.distance_to(global_position)))))
	if body.has_method("receive_attack"):
		result = str(body.receive_attack(hit_info, thrower if is_instance_valid(thrower) else self))
	else:
		result = str(body.take_hit(hit_info, flat, thrower))
	if is_instance_valid(thrower) and thrower.has_method("on_projectile_result"):
		thrower.on_projectile_result(result, info, body)
	if _shot == "shield" and (result not in ["dodged", "none"] or body.get("net_puppet") == true):
		# 방패는 맞든 막히든 튕겨 돌아온다 (온라인 상대 몸은 상대 컴퓨터가 판정한다)
		if UltKit.landed(result):
			Fx.impact(get_parent(), global_position, dir + Vector3.UP * 0.2, Color(0.75, 0.1, 0.08), 10)
			Audio.play("hit_shield", global_position)
			Fx.hitstop(get_parent(), Weapons.hitstop_time("shield", str(info.get("guard", "")) == "break"))
		Fx.sparks(get_parent(), global_position, -dir, 16, Color(1.0, 0.85, 0.5))
		_come_back(true)
		return
	match result:
		"dodged", "none":
			# 피했다: 그대로 지나간다 (다시 맞지 않게 그 상대는 빼고)
			target = null
			if body is CollisionObject3D:
				_ray.exclude = _ray.exclude + [(body as CollisionObject3D).get_rid()]
			global_position += dir * 0.3
		"parried":
			Fx.sparks(get_parent(), global_position, -dir, 18, Color(1.0, 0.85, 0.5))
			if is_instance_valid(thrower) and thrower != body and info.get("ammo", false) and not bool(thrower.get("dead")):
				_reflect(body)
			else:
				_bounce(dir)
		"blocked":
			Fx.sparks(get_parent(), global_position, -dir, 14, Color(1.0, 0.85, 0.5))
			_bounce(dir)
		"reflected":
			# 반사 방벽: 막은 사람의 것이 되어 던진 사람에게 되돌아간다 (센 그대로)
			Fx.sparks(get_parent(), global_position, -dir, 24, Color(0.55, 0.9, 1.0))
			if is_instance_valid(thrower) and thrower != body and not bool(thrower.get("dead")):
				_reflect(body, float(CharacterBuild.SKILLS.reflect.reflect_mult))
				info.reflected = true
			else:
				_bounce(dir)
		"decoy":
			queue_free()
		_:
			Fx.impact(get_parent(), global_position, dir + Vector3.UP * 0.2, Color(0.75, 0.1, 0.08), 8)
			Audio.play({"arrow": "arrow_hit", "bullet": "bullet_hit", "orb": "orb_hit"}.get(_shot, "shuriken_hit"), global_position)
			if _shot == "orb":
				var c: Color = info.get("accent", Color(0.55, 0.8, 1.0))
				HitFx.weapon(get_parent(), "arcane", global_position, dir, dir.cross(Vector3.UP), c.lightened(0.3), c.lightened(0.15), 1.35 if info.get("guard", "") == "break" else 1.0)
			elif not body is Player:   # 내가 맞을 때는 눈앞을 가리지 않게 붉은 불똥만
				# 꼬리와 같은 색 (숙련도 색도 따라온다)
				var st: Dictionary = _tail.style if is_instance_valid(_tail) else SwingTrail.STYLES.star_tail
				HitFx.weapon(get_parent(), "pierce", global_position, dir, dir.cross(Vector3.UP) + Vector3.DOWN * 0.4, st.head, st.tail,
						1.35 if info.get("guard", "") == "break" else 1.0)
			Fx.hitstop(get_parent(), Weapons.hitstop_time({"arrow": "bow", "bullet": "pistol", "orb": "magic"}.get(_shot, "shuriken"), str(info.get("guard", "")) == "break"))
			queue_free()


## 총알 / 마력 구슬 모양 (앞 = -Z)
func _build_shot(kind: String, accent_c: Color, strong: bool) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	if kind == "bullet":
		var m := LowPoly.mat(Color(0.95, 0.75, 0.4), 0.3, 0.8)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.3)
		m.emission_energy_multiplier = 1.6 if strong else 0.8
		LowPoly.part(n, LowPoly.cyl(0.012, 0.016, 0.05, 6), m, Vector3.ZERO, Vector3(-90, 0, 0))
		LowPoly.part(n, LowPoly.sphere(0.012, 6, 3), m, Vector3(0, 0, -0.026))
	else:
		HitFx.orb(n, accent_c.lightened(0.15), strong)
	return n


## 막혀서 튕겨 나가 떨어진다
func _bounce(dir: Vector3) -> void:
	_bounced = true
	target = null
	velocity = (-dir * 3.0 + Vector3.UP * 3.5 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 1.5)
	_life = 3.0 if _is_my_star() else 1.2   # 내 수리검은 높은 곳에서 튕겨도 바닥까지 떨어지게


## 튕겨내기: 막은 사람의 수리검이 되어 던진 사람에게 되돌아간다 (조금 약하게, 주울 수는 없다)
func _reflect(by: Node3D, mult := 0.7) -> void:
	var back_to := thrower
	thrower = by
	target = back_to
	homing = maxf(homing, 3.0)
	info = info.duplicate()
	info.erase("ammo")
	info.erase("falloff_w")
	info.damage = maxi(1, int(round(float(info.damage) * mult)))
	info.guard = "normal"
	origin = global_position
	velocity = (_aim_point(back_to) - global_position).normalized() * velocity.length() * REFLECT_SPEED
	_life = LIFE
	_ray.exclude = [(by as CollisionObject3D).get_rid()] if by is CollisionObject3D else []
	global_position += velocity.normalized() * 0.3
	if back_to.has_method("on_incoming_object"):
		back_to.on_incoming_object(self)


func _stick(normal: Vector3) -> void:
	if _shot == "shield":
		Audio.play("clash_shield", global_position, -5.0)
		Fx.sparks(get_parent(), global_position, normal, 10, Color(1.0, 0.85, 0.5))
		_come_back()
		return
	_stuck = true
	if is_instance_valid(_tail):
		_tail.emitting = false
	_life = PICK_LIFE if info.get("ammo", false) and not info.get("no_pick", false) else STUCK_LIFE
	if _shot in ["bullet", "orb"]:
		# 총알·구슬은 꽂히지 않고 바로 사라진다
		_life = 0.05
		if _arrow_node:
			_arrow_node.visible = false
		Audio.play("bullet_ricochet" if _shot == "bullet" else "orb_hit", global_position, -6.0)
		Fx.sparks(get_parent(), global_position, normal, 8, Color(1.0, 0.85, 0.5) if _shot == "bullet" else info.get("accent", Color(0.55, 0.8, 1.0)))
		return
	Audio.play("arrow_stick" if _arrow else "shuriken_stick", global_position, -4.0)
	Fx.sparks(get_parent(), global_position, normal, 5, Color(1.0, 0.85, 0.5))
	global_position += normal * 0.02
	if _is_my_star():
		_life = MY_PICK_LIFE
		_rest = global_position
		_wall_normal = normal if normal.y < 0.6 else Vector3.ZERO
		_build_beacon()


# ---------------- 내가 던진 수리검 줍기 ----------------

var _beacon: Node3D            # 떨어진 자리를 알려 주는 빛기둥과 표시
var _rest := Vector3.ZERO      # 떠서 기다리는 자리
var _wall_normal := Vector3.ZERO   # 벽에 꽂혔으면 그 벽의 방향 (곧 바닥으로 떨어진다)
var _wait_t := 0.0
var _move_v := 0.0
var _lifted := false
var _magnet_v := 0.0           # 0 보다 크면 끌려오는 중


## 내가(이 컴퓨터의 플레이어) 던져서 다시 주울 수 있는 수리검인가
func _is_my_star() -> bool:
	return _shot == "" and thrower is Player and info.get("ammo", false) and not info.get("no_pick", false)


func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.visible = false
	add_child(_beacon)
	# 위로 갈수록 옅어지는 빛기둥
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.08
	cyl.height = 1.4
	cyl.radial_segments = 8
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.position.y = cyl.height * 0.5 + 0.15
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.material_override = _beam_material()
	_beacon.add_child(beam)
	# 멀리서도, 벽 너머로도 보이는 작은 표시
	var mark := Label3D.new()
	mark.text = "◆"
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.fixed_size = true
	mark.font_size = 64
	mark.outline_size = 14
	mark.pixel_size = 0.0006
	mark.modulate = BEACON_COLOR
	mark.outline_modulate = Color(1, 1, 1)
	mark.position.y = 1.75
	_beacon.add_child(mark)


static var _beam_mat: StandardMaterial3D

static func _beam_material() -> StandardMaterial3D:
	if _beam_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(1, 1, 1, 0.75))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 4
		t.height = 32
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 0.5)   # 원기둥 옆면은 무늬의 위쪽 절반을 쓴다
		_beam_mat = StandardMaterial3D.new()
		_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beam_mat.albedo_color = BEACON_COLOR
		_beam_mat.albedo_texture = t
	return _beam_mat


## 꽂힘 → (벽이면 바닥으로 떨어짐) → 떠서 빛남 → 다가가면 끌려감
func _wait_pick(delta: float) -> void:
	_wait_t += delta
	if _wait_t < SETTLE_TIME:
		return
	if not is_instance_valid(thrower):
		queue_free()
		return
	if not _lifted:
		_lift_star()
	var me := thrower as Player
	var need := me.ammo < me.ammo_max and not me.dead
	if _magnet_v > 0.0:
		_fly_to(me, need, delta)
		return
	if global_position.distance_to(_rest) > 0.01:
		_move_v += 18.0 * delta
		global_position = global_position.move_toward(_rest, _move_v * delta)
	else:
		_move_v = 0.0
	# 늘 넓은 면이 나를 보게 하고 천천히 돈다 (얇은 날이 옆으로 서면 안 보인다)
	var eye := me.camera.global_position
	if global_position.distance_to(eye) > 0.3 and absf((eye - global_position).normalized().y) < 0.98:
		look_at(eye, Vector3.UP)
		_beacon.global_basis = Basis.IDENTITY
	_model.rotate_z(2.5 * delta)
	# 가득 차 있으면 주울 필요가 없으니 표시를 끈다. 사라지기 직전엔 깜빡인다
	_beacon.visible = need and (_life > 3.0 or fmod(_life, 0.4) > 0.16)
	if need and _in_reach(me):
		_magnet_v = MAGNET_SPEED
		_beacon.visible = false


## 바로 세워 크게 띄운다 (넓은 면이 앞 = -Z). 벽이나 천장에 꽂혔으면 바닥 위로 옮긴다
func _lift_star() -> void:
	_lifted = true
	if _wall_normal == Vector3.ZERO:
		_rest += Vector3.UP * HOVER
	else:
		var out := global_position + _wall_normal * 0.3
		var q := PhysicsRayQueryParameters3D.create(out, out + Vector3.DOWN * 40.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		_rest = out   # 아래가 낭떠러지면 벽 앞에 떠 있는다
		if not hit.is_empty():
			_rest = hit.position + Vector3.UP * HOVER
	global_basis = Basis.IDENTITY
	_model.transform = Transform3D(Basis.from_euler(Vector3(PI / 2.0, 0, 0)).scaled(Vector3.ONE * 4.5), Vector3.ZERO)
	var m := _model.material_override as StandardMaterial3D
	m.albedo_color = BEACON_COLOR
	m.metallic = 0.0
	m.emission = BEACON_COLOR
	m.emission_energy_multiplier = 0.35


func _in_reach(me: Player) -> bool:
	var to := me.global_position + Vector3.UP * 0.9
	var d := to - global_position
	var flat := Vector2(d.x, d.z).length()
	if flat < PICK_RADIUS and absf(d.y) < 2.2:
		return true
	return flat < MAGNET_RADIUS and absf(d.y) < MAGNET_HEIGHT and _clear(global_position, to)


func _fly_to(me: Player, need: bool, delta: float) -> void:
	if not need:
		_magnet_v = 0.0   # 오는 사이 가득 찼다: 쉬던 자리로 돌아가 기다린다
		return
	_magnet_v += 40.0 * delta
	var to := me.global_position + Vector3.UP * 0.9
	global_position = global_position.move_toward(to, _magnet_v * delta)
	_model.rotate_z(SPIN * delta)
	if global_position.distance_to(to) < 0.5 and me.pick_up_star():
		queue_free()
