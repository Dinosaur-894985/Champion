class_name MocapLayer
extends RefCounted
## 믹사모(Mixamo)·Quaternius UAL 몸 동작을 결투사 몸(BodyRig 관절)에 입힌다.
##
## 동작 자료: assets/motions/*.res (MocapClip, tools/mixamo_convert.gd · tools/ual_convert.gd 가 만든다).
## 쓰는 곳
##   아래 몸 (다리, 엉덩이, 허리 기울기): 서 있기, 걷기/달리기/옆걸음/뒷걸음, 점프·떨어지기·착지, 맞기 2가지
##     + UAL: 전력 질주(빠르게 달려들 때), 미끄러지기(다리 베기), 넘어졌다 일어나기, 막기 깨져 휘청
##     팔과 무기 드는 자세는 지금처럼 무기별 코드(BodyRig/AnimStyle)가 정한다.
##     허리는 동작의 기울기만 받고 몸이 보는 방향(좌우 돌림)은 빼서, 공격 방향이 지금과 똑같이 보이게 한다.
##   온몸: 쓰러지기 3가지, 승리 3가지 (팔까지 동작대로. 무기는 손에 붙은 채로 따라간다)
## 공격 판정, 시간, 막기는 이 층과 상관없다 (보이는 몸만 바뀐다).
##
## 뼈 옮기기: 동작 자료는 "T 자세에서 세계 기준으로 얼마나 돌았나"를 담고 있다.
##   그 회전을 우리 몸 쉬는 자세에 곱하면 같은 동작이 되고(뼈 길이·비율이 달라도 된다),
##   SkinModel 이 관절 노드 → 뼈로 옮기는 식을 거꾸로 풀어 관절 노드 회전을 구한다.

const DIR := "res://assets/motions/"
## 관절 순서는 MocapClip.BONES 와 같다:
##   0 엉덩이, 1 허리, 2 머리, 3~5 왼 다리(허벅지, 무릎, 발목), 6~8 오른 다리, 9~11 왼팔, 12~14 오른팔
const PARENT := [-1, 0, 1, 0, 3, 4, 0, 6, 7, 1, 9, 10, 1, 12, 13]
const LOWER := [0, 1, 3, 4, 5, 6, 7, 8]
const COUNT := 15
## 원래 동작의 이동 빠르기 (m/s, 믹사모 X Bot 크기). 걸음과 실제 이동 빠르기를 맞춘다
const NATIVE_SPEED := {
	"walk": 1.5, "run": 4.6, "run_back": 3.2,
	"strafe_l_walk": 1.73, "strafe_r_walk": 1.73, "strafe_l_run": 4.5, "strafe_r_run": 4.5,
}
const SRC_HIPS := 1.04
## 전력 질주: 이 빠르기(m/s)부터 섞기 시작해 +SPRINT_SPAN 에서 다 바뀐다 (걷기 3.9, 달려들기 7.2)
const SPRINT_FROM := 5.4
const SPRINT_SPAN := 1.4
## 큰 반응 (UAL): [동작들(이어서), 재생 빠르기]. 넘어짐은 게임 경직 1.05초 안에 넘어졌다 일어난다
const REACTS := {
	"knockdown": [["knockback", "get_up"], [1.75, 2.9]],
	"guard_break": [["guard_break"], [1.35]],
}
## 방향별 [걷기, 달리기] 동작
const DIRS := [["walk", "run"], ["run_back", "run_back"], ["strafe_l_walk", "strafe_l_run"], ["strafe_r_walk", "strafe_r_run"]]
## 맞기: [동작, 재생 빠르기]
const HITS := {"light": ["hit_light", 2.4], "heavy": ["hit_heavy", 1.9]}
const VICTORY := ["victory_a", "victory_b", "victory_idle"]
const CLIP_NAMES := ["idle", "walk", "run", "run_back", "strafe_l_walk", "strafe_r_walk", "strafe_l_run", "strafe_r_run",
		"jump_up", "fall", "land", "hit_light", "hit_heavy", "die_fwd", "die_back", "victory_a", "victory_b", "victory_idle",
		"sprint", "slide", "slide_in", "knockback", "get_up", "guard_break", "die_side"]

## 끄면 예전 코드 움직임만 (비교 사진용)
static var enabled := true

static var _clips := {}        # 이름 → MocapClip
static var _loc := {}          # 이름 → 관절 지역 회전 (frames × COUNT × 4)
static var _root := {}         # 이름 → 엉덩이 옮김 (rig 공간, m)
static var _ready := false
static var _pivot := Vector3.ZERO   # 엉덩이가 도는 자리 (rig 공간)

## 이번 프레임 자세 (관절 지역 회전) 와 엉덩이 옮김
var pose: Array[Quaternion] = []
var root := Vector3.ZERO
## 허리: 좌우 돌림을 뺀 지역 회전 (BodyRig 가 공격 비틀기를 그 위에 얹는다)
var torso_q := Quaternion.IDENTITY

var _phase := 0.0
var _idle_t := 0.0
var _move := 0.0
var _runk := 0.0
var _sprk := 0.0
var _slide := 0.0
var _slide_t := 0.0
var _react := ""
var _react_i := 0
var _react_t := 99.0
var _react_w := 0.0
var _dirw := [1.0, 0.0, 0.0, 0.0]
var _air := 0.0
var _was_air := false
var _jump_t := 99.0
var _fall_t := 0.0
var _land_t := 99.0
var _land_pow := 0.0
var _hit := ""
var _hit_t := 99.0
var _full := ""
var _full_next := ""
var _full_t := 0.0
var _full_speed := 1.0
var _acc := PackedFloat32Array()
var _acc_w := PackedFloat32Array()


static func available() -> bool:
	return enabled and ResourceLoader.exists(DIR + "idle.res")


## geo: SkinModel.mocap_geometry() — 모든 결투사 몸이 같은 모델이라 처음 한 번만 바꿔 둔다
func _init(geo: Dictionary) -> void:
	pose.resize(COUNT)
	pose.fill(Quaternion.IDENTITY)
	_acc.resize(COUNT * 4)
	if not _ready:
		_prepare(geo)


static func _prepare(geo: Dictionary) -> void:
	_ready = true
	_pivot = geo.pivot
	var kq: Quaternion = geo.kb
	var kqi := kq.inverse()
	var m: Array = geo.m
	var scale: float = geo.pelvis_h
	for n in CLIP_NAMES:
		if not ResourceLoader.exists(DIR + n + ".res"):
			continue
		var clip: MocapClip = load(DIR + n + ".res")
		_clips[n] = clip
		var loc := PackedFloat32Array()
		loc.resize(clip.frames * COUNT * 4)
		var roots := PackedVector3Array()
		var glob: Array[Quaternion] = []
		glob.resize(COUNT)
		for f in clip.frames:
			for b in COUNT:
				var d := clip._q(f, b)
				glob[b] = (kq * d * kqi * (m[b] as Quaternion)).normalized()
			for b in COUNT:
				var p: int = PARENT[b]
				var l: Quaternion = glob[b] if p < 0 else (glob[p].inverse() * glob[b]).normalized()
				var o := (f * COUNT + b) * 4
				loc[o] = l.x
				loc[o + 1] = l.y
				loc[o + 2] = l.z
				loc[o + 3] = l.w
			roots.append(Basis(kq) * clip.root[f] * scale)
		_loc[n] = loc
		_root[n] = roots


## 원래 동작의 이동 빠르기 (믹사모 크기 m/s). UAL 동작은 담아 둔 한 바퀴 거리로 구한다
static func _native(n: String) -> float:
	if NATIVE_SPEED.has(n):
		return NATIVE_SPEED[n]
	var c: MocapClip = _clips.get(n)
	return c.stride.length() * SRC_HIPS / c.length() if c and c.length() > 0.0 else 1.0


static func clip_length(n: String) -> float:
	var c: MocapClip = _clips.get(n)
	return c.length() if c else 0.0


# ---------------- 섞기 ----------------

func _begin() -> void:
	_acc.fill(0.0)


## 동작 n 의 프레임 f(소수) 자세를 무게 w 로 더한다 (bones 관절만)
func _add(n: String, f: float, w: float, bones: Array) -> void:
	if w <= 0.001:
		return
	var c: MocapClip = _clips[n]
	var loc: PackedFloat32Array = _loc[n]
	var i0 := int(f)
	var i1 := i0 + 1
	if i1 >= c.frames:
		i1 = 0 if c.loop else c.frames - 1
	var t := f - float(i0)
	for b in bones:
		var o0: int = (i0 * COUNT + b) * 4
		var o1: int = (i1 * COUNT + b) * 4
		var q := Quaternion(loc[o0], loc[o0 + 1], loc[o0 + 2], loc[o0 + 3]).slerp(
				Quaternion(loc[o1], loc[o1 + 1], loc[o1 + 2], loc[o1 + 3]), t)
		var a: int = b * 4
		if _acc[a] * q.x + _acc[a + 1] * q.y + _acc[a + 2] * q.z + _acc[a + 3] * q.w < 0.0:
			q = -q
		_acc[a] += q.x * w
		_acc[a + 1] += q.y * w
		_acc[a + 2] += q.z * w
		_acc[a + 3] += q.w * w


func _root_at(n: String, f: float) -> Vector3:
	var c: MocapClip = _clips[n]
	var r: PackedVector3Array = _root[n]
	var i0 := int(f)
	var i1 := (i0 + 1) % c.frames if c.loop else mini(i0 + 1, c.frames - 1)
	return r[i0].lerp(r[i1], f - float(i0))


## 섞은 결과를 pose 로 (더한 것이 없으면 그대로)
func _end(bones: Array, keep: float = 0.0) -> void:
	for b in bones:
		var a: int = b * 4
		var q := Quaternion(_acc[a], _acc[a + 1], _acc[a + 2], _acc[a + 3])
		if q.length_squared() < 1e-8:
			continue
		q = q.normalized()
		pose[b] = q if keep <= 0.0 else q.slerp(pose[b], keep)


func _frame(n: String, t: float) -> float:
	return (_clips[n] as MocapClip).frame_at(t)


## 한 번 하는 동작: 위에 얹을 무게와 함께 pose 에 섞는다
func _overlay(n: String, t: float, w: float, bones: Array) -> void:
	if w <= 0.001:
		return
	var keep := pose.duplicate()
	_begin()
	_add(n, _frame(n, t), 1.0, bones)
	_end(bones)
	for b in bones:
		pose[b] = (keep[b] as Quaternion).slerp(pose[b], w)
	root = root.lerp(_root_at(n, _frame(n, t)), w)


# ---------------- 아래 몸 ----------------

## 매 프레임. local_vel: 몸 기준 이동 속도 (x 오른쪽, z 뒤쪽). landed: 이번에 착지했으면 세기(0~1)
## low: 미끄러지기 (0~1, BodyRig.low)
func update(delta: float, local_vel: Vector3, airborne: bool, vy: float, landed: float, low: float = 0.0) -> void:
	var speed := Vector2(local_vel.x, local_vel.z).length()
	var sk: float = 1.0
	_move = lerpf(_move, smoothstep(0.15, 1.4, speed), clampf(delta * 10.0, 0, 1))
	if speed > 0.3:
		var fwd := -local_vel.z / speed
		var side := local_vel.x / speed
		var want := [maxf(fwd, 0.0), maxf(-fwd, 0.0), maxf(-side, 0.0), maxf(side, 0.0)]
		var s: float = want[0] + want[1] + want[2] + want[3]
		for i in 4:
			_dirw[i] = lerpf(_dirw[i], want[i] / s, clampf(delta * 9.0, 0, 1))
	_runk = lerpf(_runk, clampf((speed - 2.4) / 2.4, 0.0, 1.0), clampf(delta * 6.0, 0, 1))
	var has_sprint := _clips.has("sprint")
	_sprk = lerpf(_sprk, clampf((speed - SPRINT_FROM) / SPRINT_SPAN, 0.0, 1.0) if has_sprint else 0.0, clampf(delta * 6.0, 0, 1))
	# 걸음 한 바퀴에 나아가는 거리를 섞어, 발이 땅에서 미끄러지지 않을 빠르기로 돌린다
	var scale := _pivot.y / SRC_HIPS
	var cyc := 0.0
	for i in 4:
		var d: Array = DIRS[i]
		var lw: float = _native(d[0]) * clip_length(d[0])
		var lr: float = _native(d[1]) * clip_length(d[1])
		if i == 0 and _sprk > 0.001:
			lr = lerpf(lr, _native("sprint") * clip_length("sprint"), _sprk)
		cyc += _dirw[i] * lerpf(lw, lr, _runk) * scale
	if cyc > 0.01:
		_phase = fposmod(_phase + delta * speed / cyc, 1.0)
	_idle_t += delta

	_begin()
	_add("idle", _frame("idle", _idle_t), 1.0 - _move, LOWER)
	var r := _root_at("idle", _frame("idle", _idle_t)) * (1.0 - _move)
	if _move > 0.001:
		for i in 4:
			var w: float = _dirw[i] * _move
			if w < 0.01:
				continue
			var d: Array = DIRS[i]
			for j in 2:
				var n: String = d[j]
				var wj: float = w * (_runk if j == 1 else 1.0 - _runk)
				if d[0] == d[1]:
					wj = w if j == 0 else 0.0
				if wj < 0.01:
					continue
				if i == 0 and j == 1 and _sprk > 0.001:
					# 앞으로 빨리 달리면 전력 질주로 바뀐다
					var cs: MocapClip = _clips["sprint"]
					var fs := fposmod(_phase + cs.sync, 1.0) * cs.frames
					_add("sprint", fs, wj * _sprk, LOWER)
					r += _root_at("sprint", fs) * wj * _sprk
					wj *= 1.0 - _sprk
					if wj < 0.01:
						continue
				var c: MocapClip = _clips[n]
				var f := fposmod(_phase + c.sync, 1.0) * c.frames
				_add(n, f, wj, LOWER)
				r += _root_at(n, f) * wj
	_end(LOWER)
	root = r

	# 공중: 뛰어오를 때는 점프 동작, 그다음엔 떨어지는 동작
	if airborne and not _was_air:
		_jump_t = 0.0 if vy > 1.0 else 99.0
		_fall_t = 0.0
	_was_air = airborne
	_air = lerpf(_air, 1.0 if airborne else 0.0, clampf(delta * (12.0 if airborne else 18.0), 0, 1))
	if _air > 0.01:
		_jump_t += delta * 1.3
		_fall_t += delta
		var jl := clip_length("jump_up")
		var to_fall := clampf((_jump_t - jl * 0.6) / (jl * 0.4), 0.0, 1.0) if _jump_t < 50.0 else 1.0
		var keep := pose.duplicate()
		var keep_root := root
		_begin()
		_add("jump_up", _frame("jump_up", _jump_t), 1.0 - to_fall, LOWER)
		_add("fall", _frame("fall", _fall_t), to_fall, LOWER)
		_end(LOWER)
		var ar := _root_at("fall", _frame("fall", _fall_t)) * to_fall \
				+ (_root_at("jump_up", _frame("jump_up", _jump_t)) * (1.0 - to_fall) if to_fall < 1.0 else Vector3.ZERO)
		ar.y = minf(ar.y, 0.0)    # 몸이 떠오르는 것은 물리가 한다
		ar.x = 0.0
		ar.z = 0.0
		for b in LOWER:
			pose[b] = (keep[b] as Quaternion).slerp(pose[b], _air)
		root = keep_root.lerp(ar, _air)

	# 착지: 무릎으로 받았다가 일어선다 (움직이고 있으면 금방 걷기로 넘어간다)
	if landed > 0.0:
		_land_t = 0.0
		_land_pow = landed
	if _land_t < 50.0:
		_land_t += delta * 1.25
		var ll := clip_length("land")
		if _land_t >= ll:
			_land_t = 99.0
		else:
			var env := 1.0 - smoothstep(0.15, ll, _land_t)
			var w := env * clampf(_land_pow * 1.2, 0.35, 1.0) * (1.0 - _move * 0.65) * (1.0 - _air)
			_overlay("land", _land_t, w, LOWER)

	# 미끄러지기: 몸을 땅까지 낮추고 한 다리를 앞으로 뻗는다 (들어가는 동작 → 미끄러지는 자세)
	if _clips.has("slide"):
		if low > 0.01:
			_slide_t += delta
		else:
			_slide_t = 0.0
		_slide = lerpf(_slide, clampf(low, 0.0, 1.0), clampf(delta * 14.0, 0, 1))
		if _slide > 0.01:
			var il := clip_length("slide_in")
			var tin := _slide_t * 1.6 + il * 0.25    # 서서 숙이는 앞부분은 건너뛴다
			if tin < il:
				_overlay("slide_in", tin, _slide, LOWER)
			else:
				_overlay("slide", _slide_t, _slide, LOWER)

	# 맞기
	if _hit != "":
		var h: Array = HITS[_hit]
		var hn: String = h[0]
		_hit_t += delta * float(h[1])
		var hl := clip_length(hn)
		if _hit_t >= hl:
			_hit = ""
		else:
			var env := smoothstep(0.0, 0.08, _hit_t) * (1.0 - smoothstep(hl * 0.45, hl, _hit_t))
			_overlay(hn, _hit_t, env * (1.0 - _air) * sk, LOWER)

	# 큰 반응: 넘어졌다 일어나기, 막기가 깨져 휘청 (공중에 떠 있어도 한다)
	_react_w = 0.0
	if _react != "":
		var rc: Array = REACTS[_react]
		var names: Array = rc[0]
		var rn: String = names[_react_i]
		_react_t += delta * float(rc[1][_react_i])
		var rl := clip_length(rn)
		if _react_t >= rl and _react_i + 1 < names.size():
			_react_t -= rl
			_react_i += 1
			rn = names[_react_i]
			rl = clip_length(rn)
		if _react_t >= rl:
			_react = ""
		else:
			var last := _react_i == names.size() - 1
			var env := (smoothstep(0.0, 0.06, _react_t) if _react_i == 0 else 1.0) \
					* (1.0 - smoothstep(rl * 0.7, rl, _react_t) if last else 1.0)
			_react_w = env
			_overlay(rn, _react_t, env, LOWER)

	# 허리: 좌우로 돈 만큼 빼서 윗몸은 늘 앞을 본다 (공격 방향이 지금과 같게)
	var g := pose[0] * pose[1]
	var twist := Quaternion(0.0, g.y, 0.0, g.w).normalized()
	torso_q = (pose[0].inverse() * (twist.inverse() * g)).normalized()
	# 공중 동작은 허리를 크게 숙인다: 무기를 든 윗몸이 보이게 덜 숙인다
	if _air > 0.01:
		var no_tilt := pose[0].inverse()   # 윗몸이 곧게 선 자세
		torso_q = torso_q.slerp(no_tilt.normalized(), 0.6 * _air)


## 큰 반응 (REACTS 의 이름: "knockdown", "guard_break"). 동작이 없으면 아무것도 안 한다
func react(kind: String) -> void:
	if not REACTS.has(kind):
		return
	for n in REACTS[kind][0]:
		if not _clips.has(n):
			return
	_react = kind
	_react_i = 0
	_react_t = 0.0
	_hit = ""


## 큰 반응·미끄러지기가 몸을 얼마나 차지하고 있나 (0~1). BodyRig 가 차분한 서 있기를 그만큼 뺀다
func busy() -> float:
	return maxf(_react_w, _slide)


## 미끄러지기 동작이 있나 (없으면 BodyRig 의 예전 코드 자세)
func has_slide() -> bool:
	return _clips.has("slide")


## 맞았을 때 (strength: BodyRig.hit_kick 의 세기)
func hit(strength: float) -> void:
	if _react != "":
		return   # 넘어지는 중에 또 맞아도 넘어지는 동작을 끊지 않는다
	_hit = "heavy" if strength >= 1.8 else "light"
	_hit_t = 0.0


## 관절 노드에 아래 몸 자세를 넣는다. nodes: MocapClip.BONES 순서 (없는 것은 null)
func apply_lower(nodes: Array) -> void:
	for b in [0, 3, 4, 5, 6, 7, 8]:
		var n: Node3D = nodes[b]
		if n != null:
			n.quaternion = pose[b]
	_pivot_hips(nodes[0])


func _pivot_hips(hips: Node3D) -> void:
	# 엉덩이 노드는 발밑에 있다: 골반 높이를 축으로 돌게 옮긴다
	hips.position = _pivot - hips.basis * _pivot


# ---------------- 온몸 (쓰러지기, 승리) ----------------

func full_active() -> bool:
	return _full != ""


func play_full(n: String, speed: float = 1.0, then: String = "") -> void:
	if not _clips.has(n):
		return
	_full = n
	_full_next = then
	_full_t = 0.0
	_full_speed = speed


func stop_full() -> void:
	_full = ""
	_full_next = ""


## 온몸 동작을 관절에 넣고 엉덩이 옮김(rig 공간)을 돌려준다
func apply_full(delta: float, nodes: Array) -> Vector3:
	_full_t += delta * _full_speed
	var c: MocapClip = _clips[_full]
	if not c.loop and _full_t >= c.length() and _full_next != "":
		_full = _full_next
		_full_next = ""
		_full_t = 0.0
		_full_speed = 1.0
		c = _clips[_full]
	var f := c.frame_at(_full_t)
	var all := range(COUNT)
	_begin()
	_add(_full, f, 1.0, all)
	var old := pose.duplicate()
	_end(all)
	# 처음 0.2초는 지금 자세에서 부드럽게 넘어간다
	var k := 1.0 if _full_t > 0.25 * _full_speed else clampf(delta * 14.0, 0.0, 1.0)
	for b in COUNT:
		var n: Node3D = nodes[b]
		if n == null:
			continue
		var q: Quaternion = pose[b]
		if k < 1.0:
			q = n.quaternion.slerp(q, k)
		n.quaternion = q
		pose[b] = q
	_pivot_hips(nodes[0])
	return _root_at(_full, f)


## 승리 동작: 세 가지 중 하나. 한 번 하는 것은 끝나면 승리 대기 동작으로 이어진다
func celebrate() -> void:
	var n: String = VICTORY[randi() % VICTORY.size()]
	play_full(n, 1.0, "" if n == "victory_idle" else "victory_idle")


## 쓰러지기: 앞에서 맞으면 주로 뒤로(두 가지 중 하나), 뒤에서 맞으면 앞으로
func die(local_dir: Vector3) -> void:
	# 난수는 예전처럼 한 번만 뽑는다 (AI 점검의 난수 순서가 바뀌지 않게)
	var from_front := local_dir.z > -0.2
	var roll := randf() if from_front else 1.0
	var n := "die_back" if roll < 0.65 else "die_fwd"
	_react = ""
	if roll < 0.25 and _clips.has("die_side"):
		play_full("die_side", 1.6)   # 무릎이 꺾이며 휘청이다 뒤로 넘어간다
		return
	play_full(n, 1.5)
