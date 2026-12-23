class_name RideMap
extends RefCounted
## 움직이는 장치를 AI 가 탈 수 있게 정리한 표 (Arena._build_nav 가 만든다). 누가 언제 탈지는 RideBrain 이 정한다.
## - 탈것(Ride): 정해진 시간표대로 움직이는 발판. 떠다니는 돌판·기중기 캡슐·그네 통나무·등불/열기구 발판·톱니 승강기 바구니.
##   pos(dt) 로 dt 초 뒤 윗면 가운데 자리를 미리 안다. 길목마다 올라탈 수 있는 때(on)와 내릴 수 있는 때(off)를 미리 적어 둔다.
## - 튕김(Lifter): 버섯과 바람 기둥. 가만히 있고, 밟으면 위로 솟는다. 닿을 수 있는 길목(to)을 미리 적어 둔다.

const JUMP := 6.3            # AI 가 뛰는 빠르기 (Duelist 의 점프와 같다)
const REACH := 7.0           # 공중에서 옆으로 가는 빠르기 한도 (m/s)
const STEP := 0.25           # 시간표를 훑는 간격 (초)
const SPREAD := 2.4          # 한 탈것에 적는 길목끼리 떨어진 거리


class Ride:
	var name := ""           # 점검 기록에 남는 이름 (ferry, crane, swing, lantern, basket)
	var body: Node3D
	var half := 1.2          # 가운데에서 이만큼까지는 밟을 수 있다
	var period := 1.0
	var clock := Callable()  # 지금 시각
	var at := Callable()     # 시각 → 윗면 가운데 자리
	var on: Array = []       # [길목 번호, [탈 수 있는 때(주기 안의 초)...]]
	var off: Array = []      # [길목 번호, [내릴 수 있는 때...]]

	func alive() -> bool:
		return is_instance_valid(body) and not body.is_queued_for_deletion() and (body as CollisionObject3D).collision_layer != 0

	func pos(dt := 0.0) -> Vector3:
		return at.call(float(clock.call()) + dt)

	## 앞으로 after 초 뒤부터 보아 times 가운데 가장 먼저 오는 때까지 남은 시간
	func next(times: Array, after: float) -> float:
		var now := float(clock.call())
		var best := INF
		for u in times:
			best = minf(best, after + fposmod(float(u) - now - after, period))
		return best

	## p 에 선 몸이 이 발판 위에 있나
	func carries(p: Vector3) -> bool:
		if not alive():
			return false
		var c := body.global_position
		return absf(p.y - c.y) < 0.6 and Vector2(p.x - c.x, p.z - c.z).length() < half + 0.7


class Lifter:
	var name := ""           # mushroom, updraft
	var body: Node3D
	var center := Vector3.ZERO
	var top := 0.0           # 버섯: 갓 높이, 바람 기둥: 맴도는 높이
	var speed := 0.0         # 버섯: 튀어 오르는 빠르기
	var from: Array = []     # 다가가는 바닥 길목
	var to: Array = []       # 닿을 수 있는 길목

	func alive() -> bool:
		return is_instance_valid(body) and body.is_visible_in_tree()

	## 솟구쳐 떠나는 자리와 빠르기 (바람 기둥은 맴돌기 직전까지 Updraft.RISE 로 오른다)
	func off_at() -> Vector3:
		return center + Vector3.UP * (top if speed > 0.0 else top - 2.5)

	func off_speed() -> float:
		return speed if speed > 0.0 else Updraft.RISE


var arena: Arena
var rides: Array = []
var lifters: Array = []
var fixed: Array = []        # 길찾기에 이미 있는 장치 길: {kind: zip/launch/lift, a, b, ref, time}
var _g := 9.8


static func build(a: Arena) -> RideMap:
	var rm := RideMap.new()
	rm.arena = a
	rm._g = ProjectSettings.get_setting("physics/3d/default_gravity")
	rm._collect()
	for r in rm.rides:
		rm._schedule(r)
	for l in rm.lifters:
		rm._reach(l)
	for key in a._edge_ref:
		var ab: PackedStringArray = (key as String).split(">")
		var i := int(ab[0])
		var j := int(ab[1])
		var kind: String = a._edge_kind[key]
		if kind == "lift" and a._node_pos[j].y < a._node_pos[i].y:
			continue   # 내려갈 때는 뛰어내리는 게 낫다
		var t := 5.0 if kind == "lift" else (1.9 if kind == "launch" else a._node_pos[i].distance_to(a._node_pos[j]) / 9.0 + 0.6)
		rm.fixed.append({"kind": kind, "a": i, "b": j, "ref": a._edge_ref[key], "time": t})
	return rm


# ---------------- 장치 모으기 ----------------

func _collect() -> void:
	if arena.motion:
		for f in arena.motion.ferries:
			var fr: SkyFerry = f
			_ride("ferry", fr, SkyFerry.SIZE * 0.5, fr.period, func(): return fr._t, func(t: float): return fr._xf(t).origin)
		for u in arena.motion.updrafts:
			var up: Updraft = u
			_lifter("updraft", up, up.position, up.top, 0.0)
	if arena.harbor:
		var hm: HarborMotion = arena.harbor
		for c in hm.cargos:
			var cg: HarborCargo = c
			_ride("crane", cg, HarborMotion.CARGO.z * 0.5, cg.period, func(): return hm._t, func(t: float): return cg._xf(t).origin)
	if arena.forest:
		var fm: ForestMotion = arena.forest
		for s in fm.swings:
			var sw: ForestSwing = s
			_ride("swing", sw, ForestSwing.SIZE.z * 0.5, sw.period, func(): return fm._t, sw.spot)
		for m in fm.mushrooms:
			var mu: BounceMushroom = m
			_lifter("mushroom", mu, mu.position, BounceMushroom.CAP_TOP, mu.bounce_speed(_g))
	if arena.temple:
		var tm: TempleMotion = arena.temple
		for l in tm.lanterns:
			var lf: LanternFerry = l
			_ride("lantern", lf, LanternFerry.RADIUS, lf._period, func(): return tm._t, lf.spot)
	if arena.clock:
		var cm: ClockMotion = arena.clock
		for w in cm.wheels.size():
			for k in 4:
				_ride("basket", cm.wheels[w][3][k], ClockMotion.BASKET.x * 0.5, ClockMotion.WHEEL_T, cm.clock_time,
						ClockMotion.basket_at.bind(cm.wheels[w][1], float(cm.wheels[w][2]), k))


func _ride(n: String, body: Node3D, half: float, period: float, clock: Callable, at: Callable) -> void:
	var r := Ride.new()
	r.name = n
	r.body = body
	r.half = half
	r.period = period
	r.clock = clock
	r.at = at
	rides.append(r)


func _lifter(n: String, body: Node3D, c: Vector3, top: float, speed: float) -> void:
	var l := Lifter.new()
	l.name = n
	l.body = body
	l.center = c
	l.top = top
	l.speed = speed
	lifters.append(l)


# ---------------- 뛰어서 닿기 ----------------

## vy 로 뛰어 dy 만큼 높은(낮은) 곳에 내려앉을 때까지 걸리는 시간. 못 닿으면 -1
static func air_time(vy: float, dy: float, g: float) -> float:
	var d := vy * vy - 2.0 * g * dy
	return -1.0 if d < 0.0 else (vy + sqrt(d)) / g


## a 에서 뛰어 b 에 닿나 (둘 다 가만히 있을 때)
func hops(a: Vector3, b: Vector3, vy := JUMP) -> bool:
	var dy := b.y - a.y
	var t := air_time(vy, dy + 0.15, _g)   # 발이 살짝 넘어 올라설 만큼
	return t > 0.0 and Vector2(b.x - a.x, b.z - a.z).length() <= REACH * 0.9 * t


## 날아가는 길에 걸리는 것이 없나 (몸 가운데 높이로 다섯 토막)
func arc_clear(a: Vector3, b: Vector3, vy: float, t: float, skip: Array[RID]) -> bool:
	var space := arena.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.exclude = skip
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	for h in [0.35, 1.6]:
		var prev: Vector3 = a + Vector3.UP * float(h)
		for k in 5:
			var u := t * (k + 1) / 5.0 * 0.94
			var p: Vector3 = a + flat * (u / t) + Vector3.UP * (vy * u - 0.5 * _g * u * u + h)
			q.from = prev
			q.to = p
			if not space.intersect_ray(q).is_empty():
				return false
			prev = p
	return true


func node_on(i: int) -> bool:
	return not arena._astar_climb.is_point_disabled(i)


# ---------------- 시간표 ----------------

func _schedule(r: Ride) -> void:
	var n := maxi(8, int(ceilf(r.period / STEP)))
	var way := PackedVector3Array()
	var box := AABB(r.at.call(0.0), Vector3.ZERO)
	for k in n:
		var p: Vector3 = r.at.call(r.period * k / n)
		way.append(p)
		box = box.expand(p)
	box = box.grow(5.5)
	for i in arena._node_pos.size():
		var q: Vector3 = arena._node_pos[i]
		if arena._node_area[i] in ["clock_move", "side", "ramp", "lift_top"] or not box.has_point(q):
			continue
		var on := []
		var off := []
		var near := INF
		for k in n:
			var p := way[k]
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d > 6.5 or d < r.half + 0.5:
				continue   # 너무 멀거나 바로 밑·위
			near = minf(near, d)
			if hops(q, p):
				on.append(r.period * k / n)
			if q.y > 1.0 and hops(p, q):
				off.append(r.period * k / n)
		if not on.is_empty():
			r.on.append([i, on, near])
		if not off.is_empty():
			r.off.append([i, off, near])
	r.on = _spread(r.on)
	r.off = _spread(r.off)


## 탈것에 가까운 길목부터, 서로 SPREAD 넘게 떨어진 것만 남긴다
func _spread(list: Array) -> Array:
	list.sort_custom(func(x, y): return x[2] < y[2])
	var out := []
	for e in list:
		var ok := true
		for o in out:
			if (arena._node_pos[o[0]] as Vector3).distance_to(arena._node_pos[e[0]]) < SPREAD:
				ok = false
				break
		if ok:
			out.append(e)
	return out


func _reach(l: Lifter) -> void:
	var near := []
	var to := []
	for i in arena._node_pos.size():
		var q: Vector3 = arena._node_pos[i]
		var d := Vector2(q.x - l.center.x, q.z - l.center.z).length()
		if arena._node_area[i] == "ground":
			if d < 6.0 and d > 1.8 and arena.walk_clear(q, l.center):
				near.append([i, [], d])
		elif q.y > 2.0 and not arena._node_area[i] in ["clock_move", "side", "ramp", "lift_top"]:
			if hops(l.off_at(), q, l.off_speed()):
				to.append([i, [], d])
	near.sort_custom(func(x, y): return x[2] < y[2])
	l.from = near.slice(0, 3)
	l.to = _spread(to)


## 지금 p 에 선 몸이 타고 있는 탈것 (없으면 null)
func ride_under(p: Vector3) -> Ride:
	for r in rides:
		if (r as Ride).carries(p):
			return r
	return null
