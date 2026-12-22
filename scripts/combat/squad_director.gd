class_name SquadDirector
extends Node3D
## AI 여러 명과 싸우기 (1대2 · 1대3): 모두 함께 덤비는 협공.
##  - 둘러싸기: 한 명은 내 앞에서 맞붙고, 나머지는 옆과 뒤로 돌아 들어온다 (slot). 내가 돌아서면 역할이 바뀐다.
##  - 엇박자: 여럿이 동시에 준비 동작을 하되, 칼이 닿는 순간은 조금씩(SPACING) 어긋난다.
##    → 하나를 막으면 다음이 온다. 완전히 같은 순간에 닿아 손쓸 수 없는 일은 줄인다.
##  - 도와주기: 내가 한 명을 때리려 하면, 노려지지 않은 AI 가 막는 대신 빈틈을 친다 (Duelist._cover_mate).
##    동료의 공격이 맞거나 동료가 휘청이면 나머지가 바로 이어 들어온다 (call_press).
##  - 숨 돌릴 틈: 짧은 사이에 여러 대를 맞으면 잠깐(LULL) 아무도 새 공격을 시작하지 않는다. 갇혀서 끝나지 않게.
## Duelist 는 공격을 시작하기 전에 may_start 로 묻고, 빙빙 돌 때 slot_move 로 자리를 잡는다. 한 명만 남으면 1대1 과 같다.

## 서로 다른 AI 의 공격이 닿는 순간 사이의 최소 간격 (초)
const SPACING := {"easy": 0.75, "normal": 0.3, "hard": 0.22}
## 동시에 공격 동작을 하는 AI 수
const MAX_ATTACKERS := {"easy": 2, "normal": 3, "hard": 3}
## 숨 돌릴 틈: LULL_WINDOW 초 안에 hits 대를 맞으면 time 초 동안 새 공격을 멈춘다
const LULL := {"easy": {"hits": 2, "time": 1.6}, "normal": {"hits": 3, "time": 1.0}, "hard": {"hits": 4, "time": 0.7}}
const LULL_WINDOW := 1.6
## 동료를 도우러 들어올 확률
const COVER := {"easy": 0.3, "normal": 0.65, "hard": 0.85}
## 둘러서는 각도: 앞을 맡은 AI 에서 이만큼 옆뒤로 (도)
const FLANK := 120.0
## 필살기끼리 띄우는 시간 (초)
const ULT_GAP := 2.5
## AI 끼리 이보다 가까우면 서로 밀어낸다
const SEPARATION := 1.7
## 사람 수에 따른 AI 한 명의 체력 배율 (여럿이라 한 명은 조금 약하게)
const HP_SCALE := {1: 1.0, 2: 0.5, 3: 0.34}
## 사람 수에 따른 AI 한 명의 피해 배율: 함께 때리므로 한 대는 조금 가볍게 (안 그러면 1대3 은 몇 초 만에 끝난다)
const DAMAGE_SCALE := {1: 1.0, 2: 0.9, 3: 0.78}
## 한 명 쓰러뜨릴 때마다 내 체력을 이만큼(최대 체력 대비) 되찾는다
const HEAL_ON_DOWN := 0.3

var members: Array = []
var target: Player
var difficulty := "normal"
## 지금 가장 급한 위협: 공격 중인 AI 가운데 가장 먼저 닿을 AI (없으면 null). 방향 표시가 따라간다
var threat: Duelist = null
var running := false
var _face_yaw := 0.0          # 내가 보는 방향 (천천히 따라간다: 고개를 휙 돌려도 AI 가 우왕좌왕하지 않게)
var _now := 0.0
var _impact := {}             # AI -> 그 공격이 닿을 것으로 보이는 때 (_now 기준)
var _hits: Array[float] = []  # 내가 최근 맞은 때
var _lull_t := 0.0
var _ult_t := 0.0
var _slots := {}              # AI -> 둘러서는 자리의 방향 (세상 기준, 라디안)
var _slot_t := 0.0
var _markers := {}            # AI -> 머리 위 붉은 표시
var _marker_t := 0.0


func setup(list: Array, player: Player, diff: String) -> void:
	members = list.duplicate()
	target = player
	difficulty = diff if SPACING.has(diff) else "normal"
	for d in members:
		(d as Duelist).squad = self
		(d as Duelist)._damage_scale *= damage_scale()
		_markers[d] = _build_marker()
	_face_yaw = player.rotation.y
	player.took_damage.connect(_on_target_hurt)


static func hp_scale(n: int) -> float:
	return float(HP_SCALE.get(n, 0.5))


func damage_scale() -> float:
	return float(DAMAGE_SCALE.get(members.size(), 0.78))


func alive() -> Array:
	var out := []
	for d in members:
		if is_instance_valid(d) and not d.dead:
			out.append(d)
	return out


## 둘 이상 남아 함께 싸우는 중인가 (한 명만 남으면 1대1 처럼 싸운다)
func together() -> bool:
	return alive().size() > 1


static func attacking(d: Duelist) -> bool:
	return d.state in ["windup", "strike"]


## 이 AI 가 지금 공격을 시작해도 되나. windup = 칼이 닿기까지 걸리는 시간
func may_start(d: Duelist, kind: String, windup: float) -> bool:
	if not together() or kind == "counter":
		return true
	if _lull_t > 0.0:
		return false
	if attacking(d):
		return true   # 하던 공격의 방향을 바꾸는 것 (속임수)
	var at := _now + windup
	var busy := 0
	for m in alive():
		if m == d or not attacking(m):
			continue
		busy += 1
		if absf(float(_impact.get(m, -9.0)) - at) < float(SPACING[difficulty]):
			return false
	return busy < int(MAX_ATTACKERS[difficulty])


## 공격을 시작했다: 언제 닿을지 적어 둔다
func started(d: Duelist, kind: String, windup: float) -> void:
	_impact[d] = _now + windup
	if kind == "special":
		_ult_t = ULT_GAP


## 필살기는 한 번에 한 명만
func may_ult() -> bool:
	return not together() or (_ult_t <= 0.0 and _lull_t <= 0.0)


## 내가 이 AI 를 보고 있나 (대략 앞쪽 45도 안)
func is_faced(d: Duelist) -> bool:
	return absf(_rel_angle(d, target.rotation.y)) < deg_to_rad(45.0)


func cover_chance() -> float:
	return float(COVER[difficulty])


## 동료가 틈을 만들었다: 나머지가 바로 이어 들어간다
func call_press(from: Duelist) -> void:
	if not together() or _lull_t > 0.0:
		return
	for m in alive():
		if m != from and randf() < cover_chance():
			(m as Duelist).press()


func _on_target_hurt(_amount: int) -> void:
	_hits.append(_now)
	while not _hits.is_empty() and _now - _hits[0] > LULL_WINDOW:
		_hits.pop_front()
	var l: Dictionary = LULL[difficulty]
	if _hits.size() >= int(l.hits):
		_hits.clear()
		_lull_t = float(l.time)


func _physics_process(delta: float) -> void:
	var live := alive()
	_now += delta
	_find_threat(live)
	_update_markers(delta, live)
	if not running or target == null or not is_instance_valid(target):
		return
	_lull_t = maxf(_lull_t - delta, 0.0)
	_ult_t = maxf(_ult_t - delta, 0.0)
	_face_yaw = lerp_angle(_face_yaw, target.rotation.y, clampf(delta * 1.6, 0.0, 1.0))
	_unstack(live, delta)
	_slot_t -= delta
	if _slot_t <= 0.0:
		_slot_t = 0.25
		_assign_slots(live)


func _find_threat(live: Array) -> void:
	threat = null
	var best := INF
	for d in live:
		if attacking(d) and float(_impact.get(d, _now)) < best:
			best = float(_impact.get(d, _now))
			threat = d


## 둘러서는 자리를 나눈다: 내 앞에 있는 AI 는 그 자리에서 맞붙고, 나머지는 그 AI 를 기준으로 옆뒤로 돈다.
## (내가 보는 쪽이 아니라 앞을 맡은 동료를 기준으로 삼아야, 내가 고개를 돌려도 에워싼 모양이 유지된다)
func _assign_slots(live: Array) -> void:
	_slots.clear()
	if live.size() < 2:
		return
	var front: Duelist = live[0]
	for d in live:
		if absf(_rel_angle(d, _face_yaw)) < absf(_rel_angle(front, _face_yaw)):
			front = d
	var base := _face_yaw + _rel_angle(front, _face_yaw)
	var rest := live.filter(func(d): return d != front)
	rest.sort_custom(func(a, b): return _rel_angle(a, base) > _rel_angle(b, base))
	_slots[front] = base
	if rest.size() == 1:
		_slots[rest[0]] = base + deg_to_rad(FLANK) * (1.0 if _rel_angle(rest[0], base) >= 0.0 else -1.0)
	else:
		_slots[rest[0]] = base + deg_to_rad(FLANK)
		_slots[rest[1]] = base - deg_to_rad(FLANK)


## 자리로 가는 방향과 남은 거리: 나를 가로지르지 않고 둘레를 돌아서 간다. radius = 서고 싶은 거리
func slot_move(d: Duelist, radius: float) -> Vector3:
	var cur := _rel_angle(d, 0.0)
	var yaw := cur + clampf(wrapf(float(_slots.get(d, cur)) - cur, -PI, PI), -0.7, 0.7)
	if _lull_t > 0.0:
		radius += 0.8
	var to := target.global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * radius - d.global_position
	to.y = 0
	return to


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


# ---------------- 공격 표시 ----------------

## 공격해 오는 AI 머리 위의 작은 붉은 마름모 (여럿일 때만)
func _build_marker() -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = Vector3(0.26, 0.3, 0.26)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.38, 0.28)
	mat.no_depth_test = true
	mat.render_priority = 10
	m.material = mat
	var mk := MeshInstance3D.new()
	mk.mesh = m
	mk.rotation_degrees.x = 180.0   # 끝이 아래를 향한다
	mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.visible = false
	add_child(mk)
	return mk


func _update_markers(delta: float, live: Array) -> void:
	_marker_t += delta
	for d in _markers:
		var mk: MeshInstance3D = _markers[d]
		mk.visible = running and live.size() > 1 and live.has(d) and attacking(d)
		if mk.visible:
			mk.global_position = (d as Node3D).global_position + Vector3.UP * (2.35 + sin(_marker_t * 5.0) * 0.06)
			mk.rotation.y += delta * 2.5
