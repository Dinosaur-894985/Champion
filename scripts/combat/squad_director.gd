class_name SquadDirector
extends Node3D
## AI 여러 명과 싸우기 (1대2 · 1대3).
## 여럿이 한꺼번에 덤비면 막을 수도 피할 수도 없어 불공평하다. 그래서 '공격 차례'를 한 명에게만 준다.
##  - 차례를 가진 한 명(머리 위 붉은 표시)만 다가와 싸운다.
##  - 나머지는 내 앞쪽 양옆(눈에 보이는 곳)에 떨어져 서서 기회를 노리며 기다린다. 서로 겹치지 않게 벌려 선다.
##  - 차례는 몇 초 지나거나, 차례 가진 AI 가 크게 휘청이면 다음 사람에게 넘어간다.
##    넘어갈 땐 잠깐 쉬는 틈이 있어 숨을 돌릴 수 있다. 다음 차례는 되도록 내 앞쪽에 있는 AI.
##  - 기다리던 AI 에게 내가 바짝 다가가면 그 AI 가 차례를 넘겨받아 맞서 싸운다 (등 뒤 공격이 아니라 내 선택).
## Duelist 는 squad.may_attack(self) 로 차례인지 묻고, 아니면 squad.wait_point(self) 로 가서 기다린다.

## 한 명이 공격하는 시간 (초)
const TURN := {"easy": 5.5, "normal": 4.5, "hard": 3.4}
## 차례가 넘어가는 사이 아무도 공격하지 않는 틈 (초)
const GAP := {"easy": 1.8, "normal": 1.5, "hard": 0.9}
## 기다리는 AI 가 서는 거리, 내 앞쪽에서 벌어진 각도
const WAIT_RADIUS := 6.2
const WAIT_ANGLES := {1: [60.0], 2: [-55.0, 55.0]}
## 이만큼 가까이 다가가면 기다리던 AI 가 차례를 넘겨받는다
const POKE_DIST := 2.4
## 차례를 마친 AI 가 다가가도 차례를 되찾지 않는 시간 (기다리는 자리로 물러날 틈)
const REST := 2.5
## AI 끼리 이보다 가까우면 서로 밀어낸다
const SEPARATION := 1.7
## 사람 수에 따른 AI 한 명의 체력 배율 (여럿이라 한 명은 조금 약하게)
const HP_SCALE := {1: 1.0, 2: 0.5, 3: 0.38}
## 한 명 쓰러뜨릴 때마다 내 체력을 이만큼(최대 체력 대비) 되찾는다
const HEAL_ON_DOWN := 0.3

signal holder_changed(d: Duelist)

var members: Array = []
var target: Player
var difficulty := "normal"
var holder: Duelist = null
var running := false
var _hold_t := 0.0
var _gap_t := 0.4
var _last: Duelist = null
var _rest_t := 0.0
var _next: Duelist = null     # 쉬는 틈 동안 다음 차례로 정해져 천천히 다가오는 AI
## 다음 차례 AI 가 쉬는 틈 동안 서서 기다리는 거리 (칼이 닿지 않는 곳)
const NEXT_DIST := 3.8
## 방금 차례를 마친 AI 가 이만큼 물러나야 다음 AI 가 덤빈다
const LEAVE_DIST := 3.4
var _face_yaw := 0.0          # 내가 보는 방향 (천천히 따라간다: 고개를 휙 돌려도 AI 가 우왕좌왕하지 않게)
var _marker: MeshInstance3D
var _marker_t := 0.0
var swaps := 0                # 점검용: 차례가 넘어간 횟수


func setup(list: Array, player: Player, diff: String) -> void:
	members = list.duplicate()
	target = player
	difficulty = diff if TURN.has(diff) else "normal"
	for d in members:
		(d as Duelist).squad = self
	_face_yaw = player.rotation.y
	_build_marker()


static func hp_scale(n: int) -> float:
	return float(HP_SCALE.get(n, 0.5))


func alive() -> Array:
	var out := []
	for d in members:
		if is_instance_valid(d) and not d.dead:
			out.append(d)
	return out


## 이 AI 가 지금 공격해도 되나
func may_attack(d: Duelist) -> bool:
	return d == holder or alive().size() <= 1


func _physics_process(delta: float) -> void:
	var live := alive()
	_update_marker(delta, live)
	if not running or target == null or not is_instance_valid(target):
		return
	_face_yaw = lerp_angle(_face_yaw, target.rotation.y, clampf(delta * 1.6, 0.0, 1.0))
	_rest_t -= delta
	_unstack(live, delta)
	if holder != null and (not is_instance_valid(holder) or holder.dead):
		_release()
	if live.size() <= 1:
		holder = live[0] if live.size() == 1 else null
		return
	# 기다리던 AI 에게 내가 바짝 붙었다: 그 AI 가 맞서 싸운다
	for d in live:
		# (방금 차례를 마친 AI 는 아직 내 옆에 서 있으니 잠깐 빼 준다: 안 그러면 곧바로 차례를 되찾아 한 명만 계속 덤빈다)
		if d == _last and _rest_t > 0.0:
			continue
		if d != holder and _flat_dist(d) < POKE_DIST and (holder == null or (_flat_dist(holder) > POKE_DIST + 1.5 and _hold_t > 1.2)):
			_give(d)
			return
	if holder == null:
		_gap_t -= delta
		# 방금 싸운 AI 가 조금 물러난 뒤에 다음 AI 가 들어온다 (둘이 엉키지 않게, 너무 오래 기다리지는 않게)
		var cleared := not is_instance_valid(_last) or _last.dead or _flat_dist(_last) > LEAVE_DIST or _gap_t < -1.5
		if _gap_t <= 0.0 and cleared:
			_give(_next if is_instance_valid(_next) and not _next.dead else _pick_next(live))
		return
	_hold_t += delta
	var turn := float(TURN[difficulty])
	var calm: bool = holder.state in ["idle", "approach", "circle", "block"]
	if (_hold_t > turn and calm) or (holder.state == "stagger" and _hold_t > turn * 0.5) or _hold_t > turn * 2.0:
		_release()


func _release() -> void:
	_last = holder if is_instance_valid(holder) else null
	holder = null
	_gap_t = float(GAP[difficulty])
	_rest_t = REST
	# 다음 차례를 미리 정해 둔다: 그 AI 는 칼이 닿지 않는 곳까지 다가와 기다리고, 나머지는 양옆 자리로
	var live := alive()
	_next = _pick_next(live) if live.size() > 1 else null
	holder_changed.emit(null)


func _give(d: Duelist) -> void:
	if d == holder:
		return
	holder = d
	_next = null
	_hold_t = 0.0
	swaps += 1
	holder_changed.emit(d)


## 다음 차례: 내 앞쪽에 있고 가까운 AI (방금 한 AI 는 빼고). 어려움은 앞뒤를 덜 가린다
func _pick_next(live: Array) -> Duelist:
	var fwd := Vector3(-sin(target.rotation.y), 0, -cos(target.rotation.y))
	var view_w := 2.0 if difficulty == "hard" else 4.0
	var best: Duelist = null
	var best_s := -INF
	for d in live:
		var to: Vector3 = d.global_position - target.global_position
		to.y = 0
		var s := -to.length() * 0.4 + fwd.dot(to.normalized()) * view_w + randf() * 0.8
		if d == _last and live.size() > 1:
			continue   # 방금 공격한 AI 는 쉬게 한다 (점수만 깎으면 내 앞에 있는 그 AI 가 거의 늘 다시 뽑혀 한 명만 계속 덤볐다)
		if s > best_s:
			best_s = s
			best = d
	return best


func _flat_dist(d: Node3D) -> float:
	var v := d.global_position - target.global_position
	v.y = 0
	return v.length()


## 기다리는 AI 가 설 자리: 내 앞쪽 양옆, 조금 떨어진 곳. 왼쪽에 있는 AI 가 왼쪽 자리.
func wait_point(d: Duelist) -> Vector3:
	if d == _next and holder == null:
		var v := d.global_position - target.global_position
		v.y = 0
		return target.global_position + (v.normalized() if v.length() > 0.1 else Vector3.FORWARD) * NEXT_DIST
	var waiting := []
	for m in alive():
		if m != holder and not (m == _next and holder == null):
			waiting.append(m)
	if not waiting.has(d):
		return d.global_position
	var angles: Array = WAIT_ANGLES.get(waiting.size(), WAIT_ANGLES[2])
	# 내가 보는 방향 기준 각도로 줄 세워 자리를 나눈다 (서로 엇갈려 지나가지 않게)
	var fwd_yaw := _face_yaw
	waiting.sort_custom(func(a, b): return _rel_angle(a, fwd_yaw) < _rel_angle(b, fwd_yaw))
	var i := waiting.find(d)
	var ang: float
	if waiting.size() == 1:
		ang = deg_to_rad(float(angles[0])) * (1.0 if _rel_angle(d, fwd_yaw) >= 0.0 else -1.0)
	else:
		ang = deg_to_rad(float(angles[mini(i, angles.size() - 1)]))
	var yaw := fwd_yaw + ang
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	var r := WAIT_RADIUS + (0.6 if d.ammo_max > 0 or Weapons.get_weapon(d.weapon).has("shot") else 0.0)
	return target.global_position + dir * r


## 내가 보는 방향에서 이 AI 가 왼쪽(+)·오른쪽(-)으로 얼마나 벌어져 있나 (라디안)
func _rel_angle(d: Node3D, fwd_yaw: float) -> float:
	var to := d.global_position - target.global_position
	return wrapf(atan2(-to.x, -to.z) - fwd_yaw, -PI, PI)


## AI 끼리는 서로 부딪히지 않는다(충돌층이 다름). 걸을 때는 separation() 으로 비켜 서지만,
## 막기·휘청·공격 중엔 걷지 않아 맞고 밀리다 서로 몸이 겹칠 수 있다 → 어떤 상태든 아주 가까우면 살짝 떼어 놓는다 (벽은 통과하지 않게)
const UNSTACK_DIST := 1.0
const UNSTACK_SPEED := 3.0


func _unstack(live: Array, delta: float) -> void:
	for i in live.size():
		for j in range(i + 1, live.size()):
			var a: Duelist = live[i]
			var b: Duelist = live[j]
			var v: Vector3 = a.global_position - b.global_position
			v.y = 0
			var l := v.length()
			if l >= UNSTACK_DIST:
				continue
			var n := v / l if l > 0.01 else Vector3(1, 0, 0)
			var step := n * UNSTACK_SPEED * (1.0 - l / UNSTACK_DIST + 0.3) * delta
			a.move_and_collide(step)
			b.move_and_collide(-step)


## AI 끼리 겹치지 않게 서로 밀어내는 힘
func separation(d: Duelist) -> Vector3:
	var push := Vector3.ZERO
	for m in members:
		if m == d or not is_instance_valid(m) or m.dead:
			continue
		var v: Vector3 = d.global_position - m.global_position
		v.y = 0
		var l := v.length()
		if l < SEPARATION:
			if l < 0.05:
				v = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
				l = 0.05
			push += v / l * (SEPARATION - l) * 4.0
	return push


# ---------------- 차례 표시 ----------------

## 공격 차례인 AI 머리 위의 작은 붉은 마름모 (여럿일 때만)
func _build_marker() -> void:
	var m := PrismMesh.new()
	m.size = Vector3(0.26, 0.3, 0.26)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.38, 0.28)
	mat.no_depth_test = true
	mat.render_priority = 10
	m.material = mat
	_marker = MeshInstance3D.new()
	_marker.mesh = m
	_marker.rotation_degrees.x = 180.0   # 끝이 아래를 향한다
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


func _update_marker(delta: float, live: Array) -> void:
	if _marker == null:
		return
	var show := running and holder != null and is_instance_valid(holder) and not holder.dead and live.size() > 1
	_marker.visible = show
	if not show:
		return
	_marker_t += delta
	_marker.global_position = holder.global_position + Vector3.UP * (2.35 + sin(_marker_t * 5.0) * 0.06)
	_marker.rotation.y += delta * 2.5
