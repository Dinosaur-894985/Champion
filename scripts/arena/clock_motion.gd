class_name ClockMotion
extends Node3D
## F 거대 시계탑을 움직이는 것들. 20초마다 종이 울리면 길이 바뀐다.
## - 시곗바늘 다리: 하늘(윗면 6.35m)에 걸린 큰 바늘. 종이 울릴 때마다 90도 돌아 동서 탑 / 남북 시계함을 번갈아 잇는다.
## - 종 계단: 시계함 앞 기둥 넷. 종이 울리면 오르는 차례가 뒤집힌다.
## - 톱니 승강기 둘: 바구니 넷이 달린 큰 바퀴가 쉬지 않고 돈다. 아래에서 올라타 시계함 위에서 내린다.
## - 큰 추 둘: 바깥 고리를 가로질러 오간다. 부딪치면 밀려난다.
## 시간은 대결 시간(ArenaDirector.time)이라 온라인에서도 두 사람에게 같다.

const TOLL := 20.0               # 종이 울리는 간격
const TURN := 2.2                # 길이 바뀌는 데 걸리는 시간
const WARN := 2.5
const WHEEL_T := 20.0
const BASKET := Vector3(1.8, 0.24, 1.8)
const PEND_Y := 26.0
const PEND_L := 24.2
const PEND_A := 34.0
const PEND_T := 6.5
const BOB_R := 1.5
const DAMAGE := 14

var arena: Arena
var fighters: Array = []
var hand: AnimatableBody3D
var pistons: Array = []          # [AnimatableBody3D, 자리 번호, 바닥 자리]
var wheels: Array = []           # [바퀴 겉모습, 바퀴 축 자리, 도는 방향, [바구니 AnimatableBody3D]]
var pendulums: Array = []        # [매단 노드, 추 매단 자리, 위상]
var state := 0                   # 0 동서(탑끼리), 1 남북(시계함끼리)
var hits := 0
var _t := 0.0
var _nav := [[], []]             # 상태마다 켜지는 길목
var _nav_on := -2
var _cool := {}
var _said := -1
var _rung := 0
var _gears: Array = []           # [도는 노드, 각속도, 축]
var _bell: Node3D
var _bell_t := 99.0
var _pusher: Node3D
var _dropped := false


static func build(a: Arena) -> ClockMotion:
	if not Arena.LAYOUTS[a.layout].get("clockwork", false):
		return null
	var cm := ClockMotion.new()
	cm.name = "ClockMotion"
	cm.arena = a
	a.add_child(cm)
	cm._pusher = Node3D.new()
	cm.add_child(cm._pusher)
	cm._build_hand()
	cm._build_pistons()
	cm._build_wheels()
	cm._build_pendulums()
	cm._build_walls()
	for r in a._rings:
		for g in r.get_children():
			if g.is_in_group("clock_gear"):
				cm._gears.append([g, float(g.get_meta("spin")), Vector3.UP])
	cm._pose(0.0)
	return cm


func set_fighters(list: Array) -> void:
	fighters = list


func _put(p: Node3D, name: String, xf := Transform3D.IDENTITY, shadow := true, swap := {}) -> MeshInstance3D:
	return ClockLayout.put(p, name, arena._mats, xf, shadow, swap)


func _mover(size: Vector3, at: Vector3) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.sync_to_physics = true
	b.set_meta("no_climb", true)
	b.set_meta("no_grapple", true)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	col.position = Vector3(0, -size.y * 0.5, 0)
	b.add_child(col)
	b.position = at
	add_child(b)
	return b


func _build_hand() -> void:
	hand = _mover(Vector3(ClockLayout.HAND_LEN, 0.45, ClockLayout.HAND_W), Vector3(0, ClockLayout.HAND_TOP, 0))
	hand.remove_meta("no_grapple")
	var v := Node3D.new()
	hand.add_child(v)
	_put(v, "hand")
	LowPoly.merge_static(v)
	# 바늘을 매단 굴대와 종 (함께 돌지 않는다)
	var hang := Node3D.new()
	hang.position = Vector3(0, ClockLayout.HAND_TOP, 0)
	add_child(hang)
	_put(hang, "arbor", Transform3D.IDENTITY, false)
	LowPoly.merge_static(hang)
	_bell = Node3D.new()
	_bell.position = Vector3(0, 27.0, 0)
	add_child(_bell)
	_put(_bell, "bell", Transform3D.IDENTITY, false)
	LowPoly.merge_static(_bell)


func _build_pistons() -> void:
	for s in [-1.0, 1.0]:
		for i in 4:
			var x: float = ClockLayout.PISTON_X[i]
			var q := arena._xf2(Vector2(x, s * ClockLayout.PISTON_Z))
			var b := _mover(Vector3(ClockLayout.PISTON.x, 6.0, ClockLayout.PISTON.y), Vector3(q.x, 1.2, q.y))
			var v := Node3D.new()
			b.add_child(v)
			_put(v, "piston")
			LowPoly.merge_static(v)
			pistons.append([b, i if s < 0.0 else 3 - i, q])


func _build_wheels() -> void:
	for s in [1.0, -1.0]:
		var q := arena._xf2(Vector2(ClockLayout.WHEEL.x, ClockLayout.WHEEL.z) * s)
		var hub := Vector3(q.x, ClockLayout.WHEEL.y, q.y)
		var v := Node3D.new()
		v.position = hub
		add_child(v)
		_put(v, "wheel")
		LowPoly.merge_static(v)
		var post := Node3D.new()
		post.position = Vector3(q.x, 0, q.y)
		add_child(post)
		_put(post, "wheel_post")
		LowPoly.merge_static(post)
		var bk := []
		for k in 4:
			var b := _mover(BASKET, hub)
			var bv := Node3D.new()
			b.add_child(bv)
			_put(bv, "basket")
			LowPoly.merge_static(bv)
			bk.append(b)
		# 시계함 쪽으로 올라가며 지나가게 돈다
		wheels.append([v, hub, -signf(q.x), bk, post])


func _build_pendulums() -> void:
	for s in [-1.0, 1.0]:
		var n := Node3D.new()
		n.position = Vector3(0, PEND_Y, s * ClockLayout.PEND_Z)
		add_child(n)
		_put(n, "pendulum", Transform3D.IDENTITY, true)
		LowPoly.merge_static(n)
		pendulums.append([n, n.position, 0.0 if s < 0.0 else 0.5])


## 벽과 천장 가까이에서 천천히 도는 큰 톱니들 (충돌 없음)
func _build_walls() -> void:
	for k in [1, 3, 5, 7]:
		var yaw := deg_to_rad(k * 45.0)
		var b := Basis(Vector3.UP, yaw)
		for g in [[Vector3(-9, 4, 3.0), 1.0, 0.16, "brass"], [Vector3(8.4, 10.5, 3.6), 0.72, -0.222, "brass2"], [Vector3(9, -8, 3.0), 0.9, 0.178, "brass"]]:
			var n := Node3D.new()
			var at: Vector3 = g[0]
			n.transform = Transform3D(b, b * Vector3(at.x, at.y, -ClockLayout.HALL_R + at.z))
			add_child(n)
			var spin := Node3D.new()
			n.add_child(spin)
			_put(spin, "gear_big", Transform3D(Basis.from_scale(Vector3(g[1], g[1], 1)), Vector3.ZERO), false, {"brass": g[3]})
			LowPoly.merge_static(spin)
			_gears.append([spin, g[2], Vector3.BACK])
	# 발밑 깊은 곳의 큰 톱니 (바닥이 무너지면 보인다)
	for g in [[Vector3(-26, -30, 10), 2.4, 0.07, "brass"], [Vector3(20, -38, -18), 3.0, -0.056, "brass2"]]:
		var n := Node3D.new()
		n.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), g[0])
		add_child(n)
		var spin := Node3D.new()
		n.add_child(spin)
		_put(spin, "gear_big", Transform3D(Basis.from_scale(Vector3(g[1], g[1], 1.5)), Vector3.ZERO), false, {"brass": g[3]})
		LowPoly.merge_static(spin)
		_gears.append([spin, g[2], Vector3.BACK])


# ---------------- 길찾기 ----------------

## AI 가 바닥으로 지나가지 않을 자리 (추는 낮게 지나는 가운데만)
static func nav_obstacles(a: Arena) -> Array:
	var out := ClockLayout.keep_clear(a).slice(0)
	for i in out.size():
		var r: Rect2 = out[i]
		if r.size.x > 20.0:
			out[i] = Rect2(-8.7, r.position.y, 17.4, r.size.y)
	return out


func build_nav() -> void:
	var a := arena
	for s in 2:
		var dir := Vector3(1, 0, 0) if s == 0 else Vector3(0, 0, 1)
		var ends := ["tower_w", "tower_e"] if s == 0 else ["cabinet_n", "cabinet_s"]
		if s == 0 and a.mirrored:
			ends.reverse()
		var line := []
		for k in 5:
			line.append(a._add_node(Vector3(0, ClockLayout.HAND_TOP, 0) + dir * (-11.4 + k * 5.7), "clock_move", 1))
		for k in 4:
			a._link(line[k], line[k + 1], "walk")
		a._link(a._nearest_in_area(a._node_pos[line[0]], ends[0]), line[0], "jump")
		a._link(a._nearest_in_area(a._node_pos[line[4]], ends[1]), line[4], "jump")
		_nav[s].append_array(line)
		for side in 2:
			var set4: Array = pistons.slice(side * 4, side * 4 + 4)
			var order := []
			for h in 4:
				for p in set4:
					if _rank(p[1], s) == h:
						order.append(p)
			var prev := -1
			for h in 4:
				var q: Vector2 = order[h][2]
				var id := a._add_node(Vector3(q.x, ClockLayout.PISTON_H[h], q.y), "clock_move", 1)
				_nav[s].append(id)
				if h == 0:
					var foot := a._add_node(Vector3(q.x, 0, q.y - signf(q.y) * 1.8), "ground", 0)
					a._connect_nearest(foot, "ground", 3.6, 3)
					a._link(foot, id, "jump")
				else:
					a._link(prev, id, "jump")
				prev = id
			var top := a._nearest_in_area(Vector3(order[3][2].x, ClockLayout.TOP, signf(order[3][2].y) * 13.4), "cabinet_n" if order[3][2].y < 0.0 else "cabinet_s")
			a._link(prev, top, "jump")
	_nav_for(0)


func _nav_for(s: int) -> void:
	if _nav_on == s:
		return
	_nav_on = s
	for k in 2:
		arena.set_nodes_enabled(_nav[k], k == s)


## 종 계단 i 번이 상태 s 에서 몇 번째로 높은가
static func _rank(i: int, s: int) -> int:
	return i if s == 0 else 3 - i


# ---------------- 매 프레임 ----------------

func clock_time() -> float:
	if arena.director and (arena.director.running or arena.director.time > 0.0):
		return arena.director.time
	return 0.0 if fighters.size() > 1 else _t


## 시각 t 에 남북 쪽으로 돈 정도 (0 = 동서, 1 = 남북, 사이는 부드럽게)와 반 바퀴 번호
static func turn_at(t: float) -> float:
	var n := floorf(t / TOLL)
	if n < 1.0:
		return 0.0
	var k := clampf((t - n * TOLL) / TURN, 0.0, 1.0)
	return n - 1.0 + k * k * (3.0 - 2.0 * k)


## 추가 흔들리는 각 (라디안)
static func swing_at(t: float, ph: float) -> float:
	return deg_to_rad(PEND_A) * sin(TAU * (t / PEND_T + ph))


static func bob_at(pivot: Vector3, ang: float) -> Vector3:
	return pivot + Vector3(sin(ang), -cos(ang), 0) * PEND_L


## 시각 t 에 톱니 승강기 바구니 k 가 있는 자리 (윗면 가운데). dir: 바퀴가 도는 방향
static func basket_at(t: float, hub: Vector3, dir: float, k: int) -> Vector3:
	var an := TAU * t / WHEEL_T * dir + TAU * k / 4.0
	return hub + Vector3(cos(an), sin(an), 0) * ClockLayout.WHEEL_R


func _pose(t: float) -> void:
	var u := turn_at(t)
	hand.transform = Transform3D(Basis(Vector3.UP, u * PI * 0.5), Vector3(0, ClockLayout.HAND_TOP, 0))
	if not _dropped:
		var w := pingpong(u, 1.0)
		for p in pistons:
			var h := lerpf(ClockLayout.PISTON_H[_rank(p[1], 0)], ClockLayout.PISTON_H[_rank(p[1], 1)], w)
			(p[0] as AnimatableBody3D).position = Vector3(p[2].x, h, p[2].y)
		for wh in wheels:
			for k in 4:
				(wh[3][k] as AnimatableBody3D).position = basket_at(t, wh[1], float(wh[2]), k)


func _process(delta: float) -> void:
	var t := clock_time()
	for g in _gears:
		if is_instance_valid(g[0]):
			(g[0] as Node3D).rotate_object_local(g[2], float(g[1]) * delta)
	if not _dropped:
		for wh in wheels:
			(wh[0] as Node3D).rotation.z = TAU * t / WHEEL_T * float(wh[2])
	for p in pendulums:
		(p[0] as Node3D).rotation.z = swing_at(t, p[2])
	_bell_t += delta
	_bell.rotation.z = sin(_bell_t * 5.0) * 0.32 * exp(-_bell_t * 0.55)


func _physics_process(delta: float) -> void:
	_t += delta
	var t := clock_time()
	_pose(t)
	state = int(roundf(turn_at(t))) % 2
	var phase := fposmod(t, TOLL)
	var n := int(floorf(t / TOLL))
	# 곧 종이 울린다: 미리 알리고, AI 는 움직일 길을 피한다
	if phase > TOLL - WARN and _said != n:
		_said = n
		if fighters.size() > 1 and arena.director:
			arena.director.announce.emit("곧 종이 울린다! 다리와 계단이 바뀐다", Color(1.0, 0.82, 0.45), false)
		Audio.play("clock_tick", Vector3(0, 6, 0))
	if n > _rung:
		_rung = n
		_bell_t = 0.0
		Audio.play("bell_toll", Vector3(0, 12, 0))
	if phase > TOLL - 1.0 or (n >= 1 and phase < TURN):
		_nav_for(-1)
	else:
		_nav_for(state)
	for k in _cool.keys():
		_cool[k] -= delta
		if _cool[k] <= 0.0:
			_cool.erase(k)
	if t > 0.0:
		_swing_hit(t)


func _swing_hit(t: float) -> void:
	for p in pendulums:
		var ang := swing_at(t, p[2])
		var bob := bob_at(p[1], ang)
		for f in fighters:
			if not is_instance_valid(f) or f.dead or f.get("net_puppet") == true or _cool.has(f):
				continue
			var feet: Vector3 = f.global_position
			var near := Vector3(feet.x, clampf(bob.y, feet.y + 0.35, feet.y + 1.5), feet.z)
			if near.distance_to(bob) > BOB_R + 0.3:
				continue
			_cool[f] = 1.4
			hits += 1
			# 추가 가는 쪽으로 밀려난다
			var way := signf(swing_at(t + 0.02, p[2]) - ang)
			_pusher.global_position = feet - Vector3(way * 2.0, 0, 0)
			var info := {"damage": DAMAGE, "react": "stagger", "guard": "unblockable", "move": "hazard", "dir": "", "push": 9.0, "lift": 0.0}
			if f is Player:
				f.receive_attack(info, _pusher)
			else:
				f.take_hit(info, Vector3(way, 0, 0), _pusher)
			Audio.play("wall_slam", feet)
			Fx.impact(arena, near, Vector3(way, 0.3, 0), arena._pal.gold, 14)


# ---------------- 바닥 붕괴 ----------------

## 가운데 바로 바깥 고리가 무너지면 종 계단과 톱니 승강기도 떨어진다 (시곗바늘 다리와 추는 남는다)
func on_collapse(r: int) -> void:
	if r != 1:
		return
	_dropped = true
	var falling: Array[Node3D] = []
	for p in pistons:
		falling.append(p[0])
	for wh in wheels:
		falling.append_array([wh[0], wh[4]])
		for b in wh[3]:
			falling.append(b)
	for f in falling:
		if f is AnimatableBody3D:
			f.collision_layer = 0
			f.sync_to_physics = false
		var tw := f.create_tween()
		tw.tween_property(f, "position:y", f.position.y - 60.0, 3.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(f.queue_free)
	pistons.clear()
	wheels.clear()
