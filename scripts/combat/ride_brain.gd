class_name RideBrain
extends RefCounted
## AI 가 맵 장치를 타는 판단과 동작 (Duelist 하나에 하나씩). 장치의 시간표는 RideMap 에 있다.
## 상대가 멀거나 다른 층에 있을 때, 그냥 가는 길과 장치로 가는 길의 시간을 견주어 비슷하면 장치를 고른다.
##   움직이는 발판: 길목까지 걸어가 때를 기다렸다가 뛰어 올라타고, 상대 위를 지나면 내려찍거나 지붕으로 건너뛴다
##   버섯·바람 기둥: 튀어 오르거나 떠올라 지붕이나 움직이는 발판으로 건너간다
##   짚라인·바람 발판·승강기: 길찾기 길(Duelist._nav_move)을 그 장치를 지나게 짜서 넘긴다
## 뛰는 동안은 상대 발판이 그때 있을 자리를 내다보고 옆 빠르기를 맞춘다.

const SLACK := 3.5           # 그냥 가는 것보다 이만큼(초) 늦어도 움직이는 장치를 탄다
const SLACK_ROUTE := 1.0     # 짚라인·바람 발판·승강기는 이만큼만
const NEW := 4.0             # 이번 판에 아직 안 타 본 장치는 이만큼 좋게 본다
const MAX_WAIT := 4.5        # 길목에서 이보다 오래 기다려야 하면 안 탄다
const MAX_RIDE := 9.0
const REST := 7.0            # 한 번 타고 나서 쉬는 시간
const TRY := 1.2             # 다시 살펴보는 간격
const CHANCE := 0.7          # 길을 찾는 중에 장치를 고를 확률
const CHANCE_FAR := 0.25     # 곧장 갈 수 있지만 떨어져 있을 때
const FAR := 6.5
const PLUNGE_R := 5.5        # 발판이 상대에게 이만큼 다가오면 내려찍을 수 있다

var d: Duelist
var phase := ""              # "" 안 탐, route, walk, wait, cap, draft, air, ride
var plan := {}
var _cd := 1.0
var _t := 0.0                # 지금 단계에 들어선 뒤 지난 시간
var _check := 0.0
var _off_t := 0.0
var _bounces := 0
var _still_at := Vector2.INF
var _still_t := 0.0
var _wedge_at := Vector3.INF
var _wedge_t := 0.0
var _land := ""              # 내려앉은 뒤 단계
var _used := {}              # 이번 판에 타 본 장치 (안 타 본 것을 먼저 골라 보게)
var _rng := RandomNumberGenerator.new()
var _leave: int


func _init(duelist: Duelist) -> void:
	d = duelist
	_rng.seed = randi()
	_leave = d.platform_on_leave


func busy() -> bool:
	return phase != ""


## 길목으로 걸어가는 중이면 길찾기 목표를 여기로 바꾼다
func walking() -> bool:
	return phase == "walk"


func goal() -> Vector3:
	return _node(plan.from)


func cooldown(delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	_wedge_tick(delta)


## 길을 찾는 중인데 4초 동안 한자리에 끼어 있으면 (구조물 사이 틈, 낮은 천장 밑 난간): 트인 쪽 길목으로 뛰어 빠져나온다
func _wedge_tick(delta: float) -> void:
	if not d.active or d.dead or d.tutor or d.spar or _map() == null or phase in ["wait", "draft", "air", "cap", "ride"] \
			or not d._needs_nav() or d._path.is_empty() or d.state not in ["approach", "climb", "hang"] or d._riding_lift() \
			or d.global_position.distance_to(_wedge_at) > 1.2:
		_wedge_at = d.global_position
		_wedge_t = 0.0
		return
	_wedge_t += delta
	if _wedge_t < 4.0:
		return
	_wedge_t = 0.0
	stop(TRY)
	var near := []
	for i in d.arena._node_pos.size():
		var l := _node(i).distance_to(d.global_position)
		if l > 1.8 and l < 8.0 and _map().node_on(i) and d.arena._node_area[i] != "clock_move" and not d.arena.is_doomed(_node(i)):
			near.append(i)
	for k in mini(near.size(), 40):
		var i: int = near[_rng.randi() % near.size()]
		if _jump(RideMap.JUMP, _still(_node(i)), "out", null) or _jump(2.5, _still(_node(i)), "out", null):
			d.sm.go("approach")
			_count("unwedge")
			return


func _map() -> RideMap:
	return d.arena.ride_map if d.arena else null


func _node(i: int) -> Vector3:
	return d.arena._node_pos[i]


func _count(k: String) -> void:
	d.stats[k] = int(d.stats.get(k, 0)) + 1


func _go(p: String) -> void:
	phase = p
	_t = 0.0
	_check = 0.0
	_off_t = 0.0


func stop(rest := REST) -> void:
	if phase == "":
		return
	if phase in ["air", "cap"]:
		d._flying = false
	d.platform_on_leave = _leave
	d._repath_t = 0.0
	phase = ""
	plan = {}
	_cd = rest


# ---------------- 고르기 ----------------

## 장치를 탈지 정한다. 타기로 했으면 true
func consider() -> bool:
	var rm := _map()
	if rm == null or _cd > 0.0 or d.tutor or d.spar or not d.is_on_floor() or d._seeking():
		return false
	if d._direct and (d._dist < FAR or d.squad != null and d.squad.together()):
		return false   # 협공 중에는 동료와 함께 덤비는 게 먼저다
	_cd = TRY
	if _rng.randf() > (CHANCE_FAR if d._direct else CHANCE):
		return false
	if d.arena.is_doomed(d.global_position):
		return false
	var tp := d._nav_goal()
	var under := rm.ride_under(tp)
	var plain := _path_time(d.arena.find_path(d.global_position, tp, d.traits.get("wall_climb", false)))
	if under != null:
		plain = 20.0   # 상대가 움직이는 발판 위에 있다: 걸어서는 못 간다
	var best := {}
	var best_s := minf(plain + SLACK, 25.0)   # 길이 없는 곳(99)은 장치로도 못 가면 그만둔다
	for p in _options(rm, tp, under):
		var s: float = p.time - _rng.randf() * 2.5   # 늘 같은 장치만 고르지 않게
		if p.kind == "route":
			s += SLACK - SLACK_ROUTE
		if not _used.has(_kind(p)):
			s -= NEW
		if s < best_s:
			best_s = s
			best = p
	if best.is_empty():
		return false
	plan = best
	_used[_kind(best)] = true
	_bounces = 0
	_count("ride_plan")
	if plan.kind == "route":
		d._path = plan.path
		d._path_i = 1
		d._repath_t = float(plan.time) + 3.0
		_go("route")
	else:
		d._repath_t = 0.0
		_go("walk")
	return true


## 장치 종류 이름 (버섯을 타고 그네로 가면 그네로 친다)
func _kind(p: Dictionary) -> String:
	if p.kind == "route":
		return p.path[-1].kind
	return p.ride.name if p.get("ride") != null else p.lifter.name


func _path_time(path: Array) -> float:
	if path.is_empty():
		return 99.0
	var sp := maxf(d._speed() * 1.1, 1.0)
	var t := 0.0
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1].pos
		var b: Vector3 = path[i].pos
		match path[i].kind:
			"climb": t += absf(b.y - a.y) / 3.0 + 0.6
			"lift": t += 5.0
			"zip": t += a.distance_to(b) / 9.0 + 0.6
			"launch": t += 1.9
			_: t += a.distance_to(b) / sp
	return t


## 가까운 길목 몇 곳만: [길목 번호, 표, 걸어가는 시간]
func _entries(list: Array, limit: int) -> Array:
	var rm := _map()
	var me := d.global_position
	var near := []
	for e in list:
		if rm.node_on(e[0]) and _node(e[0]).distance_to(me) < 20.0 and not d.arena.is_doomed(_node(e[0])):
			near.append(e)
	near.sort_custom(func(x, y): return _node(x[0]).distance_squared_to(me) < _node(y[0]).distance_squared_to(me))
	var out := []
	for e in near.slice(0, limit):
		var path := d.arena.find_path(me, _node(e[0]), d.traits.get("wall_climb", false))
		var t := _path_time(path)
		if t < 9.0:
			out.append([e[0], e[1], t])
	return out


## p 에서 상대에게 가는 데 드는 시간: 위에서 내려찍을 수 있으면 금방
func _rest_time(p: Vector3, tp: Vector3, from_ride := false) -> float:
	var flat := Vector2(p.x - tp.x, p.z - tp.z).length()
	if p.y - tp.y > 1.8 and p.y - tp.y < 9.0 and flat < PLUNGE_R:
		return 0.6
	return 99.0 if from_ride else _path_time(d.arena.find_path(p, tp, d.traits.get("wall_climb", false)))


## 탈것 r 에 at 초 뒤에 올랐을 때 가장 좋은 내리기: {time, to(길목 또는 -1), drop(바닥으로 뛰어내리는 때)}
func _exit(r: RideMap.Ride, at: float, tp: Vector3, under: RideMap.Ride) -> Dictionary:
	if r == under:
		return {"time": at, "to": -1}
	var best := {"time": 99.0, "to": -1}
	# 상대 위를 지나갈 때 내려찍기
	var k := 0.5
	while k < MAX_RIDE:
		var p := r.pos(at + k)
		if _rest_time(p, tp, true) < 1.0:
			best = {"time": at + k + 0.6, "to": -1, "due": k}
			break
		if k >= 1.5 and tp.y < 1.0:
			var flat := Vector2(p.x - tp.x, p.z - tp.z).length()
			var walk := at + k + 1.2 + maxf(flat - 4.0, 0.0) / maxf(d._speed(), 1.0)
			if walk < float(best.time):
				best = {"time": walk, "to": -1, "drop": k, "due": k}
		k += 0.5
	var offs := r.off.duplicate()
	offs.sort_custom(func(x, y): return _node(x[0]).distance_squared_to(tp) < _node(y[0]).distance_squared_to(tp))
	for e in offs.slice(0, 3):
		if not _map().node_on(e[0]):
			continue
		var w := r.next(e[1], at + 0.8)
		if w - at > MAX_RIDE:
			continue
		var t := w + 1.0 + _rest_time(_node(e[0]), tp)
		if t < float(best.time):
			best = {"time": t, "to": e[0], "due": w - at}
	return best


func _options(rm: RideMap, tp: Vector3, under: RideMap.Ride) -> Array:
	var out := []
	for x in rm.rides:
		var r: RideMap.Ride = x
		if not r.alive():
			continue
		for e in _entries(r.on, 2):
			var w := r.next(e[1], e[2])
			if w - float(e[2]) > MAX_WAIT:
				continue
			var ex := _exit(r, w + 1.0, tp, under)
			out.append({"kind": "ride", "time": ex.time, "from": e[0], "ride": r, "to": ex.to, "drop": ex.get("drop", 99.0), "due": ex.get("due", MAX_RIDE)})
	for x in rm.lifters:
		var l: RideMap.Lifter = x
		if not l.alive() or d.arena.is_doomed(l.center):
			continue
		for e in _entries(l.from, 1):
			var up: float = float(e[2]) + (1.6 if l.speed > 0.0 else 2.6)
			for o in l.to:
				if rm.node_on(o[0]):
					var t := up + 1.5 + _rest_time(_node(o[0]), tp)
					out.append({"kind": "lifter", "time": t, "from": e[0], "lifter": l, "to": o[0], "ride": null})
			# 튀어 올라 움직이는 발판으로
			for y in rm.rides:
				var r: RideMap.Ride = y
				if not r.alive():
					continue
				var k := 0.0
				while k < 4.0:
					var q := r.pos(up + k + 1.2)
					if rm.hops(l.off_at(), q, l.off_speed()):
						var ex := _exit(r, up + k + 1.2, tp, under)
						out.append({"kind": "lifter", "time": ex.time, "from": e[0], "lifter": l, "to": ex.to, "drop": ex.get("drop", 99.0), "due": ex.get("due", MAX_RIDE), "ride": r})
						break
					k += 0.5
	for f in rm.fixed:
		if not rm.node_on(f.a) or not rm.node_on(f.b) or _node(f.a).distance_to(d.global_position) > 20.0:
			continue
		var climb: bool = d.traits.get("wall_climb", false)
		var p1: Array = d.arena.find_path(d.global_position, _node(f.a), climb)
		if p1.is_empty() or _path_time(p1) > 9.0:
			continue
		var t := _path_time(p1) + float(f.time) + _rest_time(_node(f.b), tp)
		var path := p1.duplicate()
		path.append({"pos": _node(f.b), "kind": f.kind, "ref": f.ref})
		out.append({"kind": "route", "time": t, "path": path})
	return out


# ---------------- 판단 (Duelist._think) ----------------

## 타는 중의 판단. 계속 타면 true, 평소처럼 싸울 때면 false
func think() -> bool:
	if d.target.dead:
		stop(TRY)
		return false
	if phase == "ride":
		if _can_plunge():
			stop()
			_count("ride_plunge")
			d._leap_plunge()
			return true
		if d._direct and d._dist < 3.4:
			stop()          # 상대도 같은 발판 위: 여기서 싸운다
			return false
	elif phase in ["route", "walk", "wait"]:
		if d._direct and d._dist < 3.4 or d.arena.is_doomed(d.global_position):
			stop(3.0)
			return false
	if d.state not in ["approach", "circle"]:
		d.sm.go("approach")
	return true


func _can_plunge() -> bool:
	return d._dy < -1.8 and d._dy > -9.0 and d._dist < PLUNGE_R and d.is_on_floor() \
			and d.stamina > float(d._mv("plunge").cost) and d._clear_line_to_target() \
			and not d.arena.is_doomed(d.target.global_position)


# ---------------- 움직이기 (Duelist._neutral_update) ----------------

func step(delta: float) -> Vector3:
	_t += delta
	_check -= delta
	var me := d.global_position
	match phase:
		"route":
			# 바람 발판은 길목에 닿기 전에 날려 보내기도 한다: 날아가 내려앉았으면 끝 (발판으로 되돌아가지 않게)
			if d._flying:
				plan.flew = true
			elif plan.has("flew"):
				stop()
				return Vector3.ZERO
			if not is_same(d._path, plan.path) or d._path_i >= d._path.size() or _t > float(plan.time) + 5.0 or _stalled(delta):
				stop()
				return Vector3.ZERO
			return d._wall_steer(d._nav_move(delta))
		"walk":
			var to := goal() - me
			if d.is_on_floor() and Vector2(to.x, to.z).length() < 0.9 and absf(to.y) < 0.7:
				if plan.kind == "ride":
					_go("wait")
				elif (plan.lifter as RideMap.Lifter).speed > 0.0:
					_go("wait")
				else:
					_go("draft")
				return Vector3.ZERO
			if _t > 12.0 or not _alive() or _stalled(delta):
				stop(TRY)
				return Vector3.ZERO
			return d._wall_steer(d._nav_move(delta))
		"wait":
			return _wait_step()
		"draft":
			return _draft_step()
		"ride":
			return _ride_step(delta)
	return Vector3.ZERO


## 길에서 3초 동안 옆으로 한 걸음도 못 갔나 (승강기를 기다리거나 짚라인을 탈 때는 빼고)
func _stalled(delta: float) -> bool:
	var at := Vector2(d.global_position.x, d.global_position.z)
	if at.distance_to(_still_at) > 0.6 or plan.kind == "route" and plan.path[-1].kind == "lift":
		_still_at = at
		_still_t = 0.0
	_still_t += delta
	return _still_t > 3.0


func _alive() -> bool:
	if plan.get("ride") != null and not (plan.ride as RideMap.Ride).alive():
		return false
	return not plan.has("lifter") or (plan.lifter as RideMap.Lifter).alive()


## 길목에 서서 발판이 올 때를 기다렸다가 뛴다 (버섯은 기다릴 것 없이 갓 위로)
func _wait_step() -> Vector3:
	var to := goal() - d.global_position
	to.y = 0
	if _t > MAX_WAIT + 2.5 or to.length() > 2.5 or not _alive():
		stop(TRY)
		return Vector3.ZERO
	if plan.kind == "lifter":
		var l: RideMap.Lifter = plan.lifter
		if d.is_on_floor() and not _jump(RideMap.JUMP, _still(l.center + Vector3.UP * l.top), "cap", l.body):
			stop(TRY)
		return Vector3.ZERO
	var r: RideMap.Ride = plan.ride
	var look := r.pos() - d.global_position
	d._face = Vector3(look.x, 0, look.z).normalized()
	if _check <= 0.0 and d.is_on_floor():
		_check = 0.05
		if _jump(RideMap.JUMP, r.pos, "ride", r.body):
			return Vector3.ZERO
	return to * 3.0


## 바람 기둥: 한가운데로 들어가 떠오르다가, 충분히 높아지면 건너간다
func _draft_step() -> Vector3:
	var l: RideMap.Lifter = plan.lifter
	var c := l.center - d.global_position
	c.y = 0
	if _t > 7.0 or not _alive():
		stop(TRY)
		return Vector3.ZERO
	if d.global_position.y > 2.0 and _check <= 0.0:
		_check = 0.05
		if _fly_on(d.velocity.y):
			return Vector3.ZERO
	return (c * 3.0).limit_length(d._speed() * 1.15)


## 튀어 오른 뒤 (또는 떠오른 뒤) 다음 자리로: 고른 발판이나 지붕, 여러 번 안 되면 닿는 지붕 아무 데나
func _fly_on(vy: float) -> bool:
	if plan.ride != null:
		var r: RideMap.Ride = plan.ride
		if d.global_position.y + maxf(vy, 0.0) * 0.4 > r.pos().y and _jump(vy, r.pos, "ride", r.body):
			return true
	elif _jump(vy, _still(_node(plan.to)), "done", null):
		return true
	if _bounces >= 3 or phase == "draft" and _t > 5.0:
		for o in (plan.lifter as RideMap.Lifter).to:
			if _map().node_on(o[0]) and _jump(vy, _still(_node(o[0])), "done", null):
				return true
	return false


func _ride_step(delta: float) -> Vector3:
	var r: RideMap.Ride = plan.ride
	if not r.carries(d.global_position) or not d.is_on_floor():
		_off_t += delta
		if _off_t > 0.4 or not r.alive():
			stop()
			return Vector3.ZERO
	else:
		_off_t = 0.0
	if _check <= 0.0 and _t > 0.5 and d.is_on_floor():
		_check = 0.1
		if _hop_off(r):
			return Vector3.ZERO
	# 가운데에 서서 상대를 노려본다 (엔진이 발판과 함께 옮긴다)
	var c := r.body.global_position - d.global_position
	c.y = 0
	return (c * 3.0).limit_length(3.0) if c.length() > 0.25 else Vector3.ZERO


## 내릴 자리가 닿으면 건너뛴다: 고른 지붕, 상대에게 훨씬 가까운 지붕, 너무 오래 탔으면 아무 데나
func _hop_off(r: RideMap.Ride) -> bool:
	var tp := d.target.global_position
	var now := d.global_position.distance_to(tp)
	var bored := _t > float(plan.due) + 1.5   # 뜻대로 안 됐다 (상대가 옮겨 갔다 등): 닿는 곳 가운데 상대와 가장 가까운 데로
	if _map().ride_under(tp) == r and not bored:
		return false
	var offs := r.off.duplicate()
	offs.sort_custom(func(x, y): return _node(x[0]).distance_squared_to(tp) < _node(y[0]).distance_squared_to(tp))
	for e in offs:
		var p := _node(e[0])
		if not _map().node_on(e[0]) or d.arena.is_doomed(p):
			continue
		var good: bool = e[0] == plan.to or bored or (p.distance_to(tp) < 7.0 and p.distance_to(tp) < now - 3.0)
		if good and _jump(RideMap.JUMP, _still(p), "done", r.body):
			return true
	if _t < float(plan.drop) and not bored:
		return false
	# 상대 쪽 바닥으로 뛰어내린다 (내릴 지붕이 없거나 너무 오래 탔을 때도)
	var to := tp - d.global_position
	to.y = 0
	var down := d.global_position + to.limit_length(4.5)
	var n := d.arena.nearest_node(Vector3(down.x, 0.0, down.z))
	return n >= 0 and not d.arena.is_doomed(_node(n)) and _jump(RideMap.JUMP, _still(_node(n)), "done", r.body)


# ---------------- 뛰기 ----------------

func _still(p: Vector3) -> Callable:
	return func(_dt := 0.0) -> Vector3: return p


## vy 로 뛰어 where(초 뒤 자리) 에 내려앉을 때까지 걸리는 시간과 옆 빠르기: [시간, 빠르기] 또는 []
func _solve(vy: float, where: Callable) -> Array:
	var me := d.global_position
	var g := d._gravity
	var t := maxf(vy / g, 0.0) + 0.05
	while t < 3.2:
		var q: Vector3 = where.call(t)
		var y := me.y + vy * t - 0.5 * g * t * t
		if y <= q.y + 0.08:
			if y < q.y - 0.35:
				return []   # 꼭대기에서도 발판보다 낮다
			return [t, Vector3(q.x - me.x, 0, q.z - me.z) / t]
		t += 0.04
	return []


func _jump(vy: float, where: Callable, land: String, body: Node3D) -> bool:
	var s := _solve(vy, where)
	if s.is_empty() or (s[1] as Vector3).length() > RideMap.REACH:
		return false
	var end: Vector3 = where.call(s[0])
	var skip: Array[RID] = [d.get_rid(), d.target.get_rid()]
	for b in [body, plan.get("ride").body if plan.get("ride") != null else null, plan.lifter.body if plan.has("lifter") else null]:
		if b is CollisionObject3D:
			skip.append((b as CollisionObject3D).get_rid())
	if not _map().arc_clear(d.global_position, end, vy, s[0], skip):
		return false
	plan.where = where
	d.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING   # 발판 빠르기는 이미 셈에 넣었다
	d._push = Vector3.ZERO
	d.velocity = (s[1] as Vector3) + Vector3.UP * vy
	d._flying = true
	d._fly_grace = 0.2
	d.vkit.reset_fall()
	d._play("jump")
	if vy > RideMap.JUMP + 1.0:
		d.rig.flip()
	_land = land
	_go("cap" if land == "cap" else "air")
	return true


## 매 프레임 (Duelist._vertical_tick): 떠 있는 동안 닿을 자리에 맞춰 옆 빠르기를 고치고, 내려앉으면 다음 단계로
func air_tick(delta: float) -> void:
	if phase not in ["air", "cap"]:
		return
	_t += delta
	if d.state not in ["approach", "circle", "idle", "block"]:
		stop()              # 맞았거나 다른 동작을 시작했다
		return
	if phase == "cap" and d.velocity.y > RideMap.JUMP + 1.5:
		# 버섯이 튕겨 올렸다
		_bounces += 1
		if _fly_on(d.velocity.y):
			return
		if _bounces > 4:
			stop()
			return
		d._fly_grace = 0.2
		d._flying = true
	if d.is_on_floor() and _t > 0.15:
		if phase == "cap":
			if _t > 3.0:
				stop()
			return          # 갓이 곧 튕긴다
		_landed()
		return
	if _t > 4.0:
		stop()
		return
	var s := _solve(d.velocity.y, plan.where)
	if not s.is_empty():
		var v := (s[1] as Vector3).limit_length(RideMap.REACH * 1.15)
		d.velocity.x = v.x
		d.velocity.z = v.z


func _landed() -> void:
	d.platform_on_leave = _leave
	if _land == "out":
		stop(TRY)
		return
	if _land == "ride":
		var r: RideMap.Ride = plan.ride
		if r.carries(d.global_position):
			_count("ride_on")
			_count("ride_" + r.name)
			if plan.has("lifter"):
				_count("ride_" + plan.lifter.name)
			_go("ride")
			return
		_count("ride_miss")
	else:
		var q: Vector3 = plan.where.call(0.0)
		if d.global_position.distance_to(q) < 1.6:
			if plan.get("ride") != null:
				_count("ride_off")
			else:
				_count("ride_on")
				_count("ride_" + plan.lifter.name)
		else:
			_count("ride_miss")
	stop()

