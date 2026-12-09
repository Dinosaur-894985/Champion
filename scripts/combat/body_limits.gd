class_name BodyLimits
extends RefCounted
## 사람 관절이 실제로 움직일 수 있는 범위 + 몸과 무기가 서로 뚫고 지나가지 않게 하는 판정.
##
## 몸은 보이지 않는 캡슐(알약 모양) 몇 개로, 무기는 선분 하나로 본다. 매 프레임 팔 자세를 다 잡은 뒤
## (뼈에 옮겨 담기 전에) 손목을 사람 범위 안으로 돌려놓고, 무기·손·팔꿈치가 몸 캡슐에 파고들면
## 손목(무기 끝 쪽이 파고들 때)이나 어깨를 살짝 돌려 바깥으로 밀어낸다.
## 물리 엔진을 쓰지 않는 단순한 거리 계산이라 한 명에 수십 마이크로초면 된다.

## 손목 범위 (도). 손목 기준: 아래팔 = +Y(팔꿈치 쪽), 손에 든 것 = -Z, 오른손 손바닥 = -X (왼손 +X)
##   twist: 아래팔 돌리기 (손바닥 뒤집기). 실제로는 아래팔 두 뼈가 돌아 준다 (모델도 아래팔이 반을 나눠 진다)
##   radial / ulnar: 든 것이 팔꿈치 쪽(엄지 쪽) / 반대쪽(새끼손가락 쪽)으로 기울기
##   flex / ext: 손바닥 쪽 / 손등 쪽으로 꺾기
## 실제 사람: 손바닥 뒤집기 각 80~90, 엄지 쪽 20, 새끼 쪽 30~35, 손바닥 쪽 70~80, 손등 쪽 60~70.
## 무기를 꽉 쥐면 덜 꺾이니 그보다 조금 좁게 잡는다.
const WRIST := {"twist": 85.0, "radial": 18.0, "ulnar": 32.0, "flex": 55.0, "ext": 45.0}
## 팔꿈치 굽힘 (라디안): 펴진 0 ~ 145도 (뒤로 꺾이지 않는다)
const ELBOW_MAX := 2.53

## 몸 캡슐 (고품질 모델 몸을 재서 정함, 옷 두께 포함): [관절 이름, 끝점 a, 끝점 b, 반지름]
## 관절 공간 기준. torso 는 허리(1.14m), hips 는 발바닥, head 는 목 위, leg/knee 는 엉덩이·무릎 관절 (x 는 오른쪽 기준, 왼쪽은 뒤집는다)
const CAPSULES := [
	["torso", Vector3(-0.08, 0.38, 0.02), Vector3(0.08, 0.38, 0.02), 0.115],    # 윗가슴·어깨 사이
	["torso", Vector3(-0.075, 0.29, 0.01), Vector3(0.075, 0.29, 0.01), 0.135],  # 가슴
	["torso", Vector3(-0.03, 0.13, 0.01), Vector3(0.03, 0.13, 0.01), 0.13],     # 배
	["torso", Vector3(0, 0.45, 0.03), Vector3(0, 0.53, 0.03), 0.065],           # 목
	["hips", Vector3(-0.03, 1.05, 0.035), Vector3(0.03, 1.05, 0.035), 0.14],    # 골반
	["head", Vector3(0, 0.1, -0.005), Vector3(0, 0.12, -0.005), 0.12],          # 머리 (가리개 포함)
	["leg", Vector3(-0.016, -0.08, 0), Vector3(-0.016, -0.4, 0), 0.09],         # 허벅지
	["knee", Vector3(0, -0.05, 0.025), Vector3(0, -0.4, 0.025), 0.08],          # 정강이
]
## 몸통 캡슐 (팔꿈치는 몸통과만 본다: 팔다리끼리는 붙어 있어도 된다)
const TRUNK := [1, 2, 4]   # 가슴·배·골반 (윗가슴은 어깨가 붙어 있어 아래팔과는 안 본다)
const WEAPON_R := 0.028   # 무기 두께 (반지름)
const HAND_R := 0.045     # 주먹
const ELBOW_R := 0.025   # 아래팔 가운데 선 기준: 소매가 옷에 살짝 닿는 것까지는 괜찮다
const MARGIN := 0.006

var _rig: Node3D
var _caps: Array = []     # [노드, a, b, 반지름, 몸통인가]
var _scale := 1.0


func _init(rig: Node3D, joints: Dictionary) -> void:
	_rig = rig
	for i in CAPSULES.size():
		var c: Array = CAPSULES[i]
		var key: String = c[0]
		if key in ["leg", "knee"]:
			for side in ["l", "r"]:
				var m := Vector3(-1, 1, 1) if side == "l" else Vector3.ONE
				_caps.append([joints[key + "_" + side], (c[1] as Vector3) * m, (c[2] as Vector3) * m, c[3], false])
		else:
			_caps.append([joints[key], c[1], c[2], c[3], TRUNK.has(i)])


## 손에 든 무기의 길이 방향 선분 (손 노드 기준 [끝점 a, 끝점 b, 길이]).
## 쥔 곳에서 무기 끝(tip)까지, 그리고 그 반대쪽으로 무기 모양 상자가 끝나는 곳(자루 끝)까지
static func weapon_segment(hand: Node3D, holder: Node3D, tip: Node3D) -> Array:
	var box := AABB()
	var first := true
	var inv := holder.global_transform.affine_inverse()
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.visible:
			continue
		var bb: AABB = (inv * m.global_transform) * m.mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	if first:
		return []
	var a: Vector3
	var b: Vector3
	if tip != null and holder.is_ancestor_of(tip):
		b = inv * tip.global_position
		var ax := b.normalized()
		var lo := 0.0
		for i in 8:
			lo = minf(lo, box.get_endpoint(i).dot(ax))
		a = ax * lo
	else:
		var k := box.get_longest_axis_index()
		a = box.get_center()
		b = a
		a[k] = box.position[k]
		b[k] = box.end[k]
	var to_hand := hand.global_transform.affine_inverse() * holder.global_transform
	return [to_hand * a, to_hand * b, a.distance_to(b)]


# ---------------- 손목 범위 ----------------

## 손목 회전(아래팔 기준)을 [twist, dev, flex] (라디안) 로 나눈다. w = Ry(twist) * Rx(dev) * Rz(flex)
static func wrist_parts(w: Basis) -> Vector3:
	var a := -w.z
	var dev := asin(clampf(a.y, -1.0, 1.0))
	var tw := atan2(-a.x, -a.z)
	var w0 := Basis(Vector3.UP, tw) * Basis(Vector3.RIGHT, dev)
	var m := w0.inverse() * w
	return Vector3(tw, dev, atan2(m.x.y, m.x.x))


static func wrist_from(parts: Vector3) -> Basis:
	return Basis(Vector3.UP, parts.x) * Basis(Vector3.RIGHT, parts.y) * Basis(Vector3.BACK, parts.z)


## side: 1 = 오른손, -1 = 왼손. 범위를 넘는 만큼 (도, 0 이면 범위 안)
static func wrist_over(w: Basis, side: float) -> float:
	var p := wrist_parts(w) * (180.0 / PI)
	var fx := p.z * side   # + 손등 쪽, - 손바닥 쪽
	return maxf(absf(p.x) - WRIST.twist, 0.0) + maxf(p.y - WRIST.radial, 0.0) + maxf(-p.y - WRIST.ulnar, 0.0) \
			+ maxf(fx - WRIST.ext, 0.0) + maxf(-fx - WRIST.flex, 0.0)


## 손목이 얼마나 억지로 꺾였나 (0 = 편함). 범위를 넘는 만큼을 크게 센다
static func wrist_cost(w: Basis, side: float) -> float:
	var p := wrist_parts(w) * (180.0 / PI)
	return absf(p.x) * 0.15 + absf(p.y) * 0.5 + absf(p.z) * 0.6 + wrist_over(w, side) * 4.0


## 사람 손목이 꺾일 수 있는 만큼만 남긴다
static func wrist_clamp(w: Basis, side: float) -> Basis:
	var p := wrist_parts(w)
	p.x = clampf(p.x, -deg_to_rad(WRIST.twist), deg_to_rad(WRIST.twist))
	p.y = clampf(p.y, -deg_to_rad(WRIST.ulnar), deg_to_rad(WRIST.radial))
	var lo := -deg_to_rad(WRIST.flex)
	var hi := deg_to_rad(WRIST.ext)
	p.z = clampf(p.z, lo, hi) if side > 0.0 else clampf(p.z, -hi, -lo)
	return wrist_from(p)


# ---------------- 몸 캡슐 ----------------

## 몸통 기준(허리 관절 공간) 점이 가슴·배·골반 캡슐에 얼마나 파고들었나 (팔 IK 가 팔꿈치 자리를 고를 때)
const TRUNK_LOCAL := [
	[Vector3(-0.075, 0.29, 0.01), Vector3(0.075, 0.29, 0.01), 0.135],
	[Vector3(-0.03, 0.13, 0.01), Vector3(0.03, 0.13, 0.01), 0.13],
	[Vector3(-0.03, -0.09, 0.03), Vector3(0.03, -0.09, 0.03), 0.14],
]


static func trunk_depth(p: Vector3, r: float) -> float:
	# 몸통 둘레 상자 밖이면 바로 0
	if absf(p.x) > 0.21 + r or p.z < -0.15 - r or p.z > 0.2 + r or p.y > 0.43 + r or p.y < -0.24 - r:
		return 0.0
	var worst := 0.0
	for c in TRUNK_LOCAL:
		var a: Vector3 = c[0]
		var ab: Vector3 = (c[1] as Vector3) - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		worst = maxf(worst, float(c[2]) + r - p.distance_to(a + ab * t))
	return worst

## 이번 프레임 캡슐을 전역 좌표로 (몸이 움직인 뒤 한 번 부른다)
var _wa := PackedVector3Array()
var _wb := PackedVector3Array()
var _wc := PackedVector3Array()     # 가운데
var _wr := PackedFloat32Array()     # 반지름
var _wbr := PackedFloat32Array()    # 둘레 구 반지름
var _trunk := PackedByteArray()


func update_caps() -> void:
	_scale = _rig.global_basis.get_scale().x
	var n := _caps.size()
	if _wa.size() != n:
		_wa.resize(n)
		_wb.resize(n)
		_wc.resize(n)
		_wr.resize(n)
		_wbr.resize(n)
		_trunk.resize(n)
	for i in n:
		var c: Array = _caps[i]
		var xf := (c[0] as Node3D).global_transform
		var a := xf * (c[1] as Vector3)
		var b := xf * (c[2] as Vector3)
		var r := float(c[3]) * _scale
		_wa[i] = a
		_wb[i] = b
		_wc[i] = (a + b) * 0.5
		_wr[i] = r
		_wbr[i] = (b - a).length() * 0.5 + r
		_trunk[i] = 1 if c[4] else 0


## 선분(반지름 r)이 가장 깊이 파고든 곳: [깊이, 선분 위 점, 밀어낼 방향, 두 반지름 합]. 안 파고들면 깊이 <= 0
func seg_hit(a: Vector3, b: Vector3, r: float, trunk_only := false) -> Array:
	var best_d := 0.0
	var best_q := a
	var best_n := Vector3.UP
	var best_rs := 0.0
	var rr := r * _scale + MARGIN
	var sm := (a + b) * 0.5
	var d1 := b - a
	var sr := d1.length() * 0.5 + rr
	for i in _wa.size():
		if trunk_only and _trunk[i] == 0:
			continue
		# 멀리 있으면 바로 넘긴다 (둘레 구끼리)
		var lim := sr + _wbr[i]
		if sm.distance_squared_to(_wc[i]) > lim * lim:
			continue
		# 두 선분 사이 가장 가까운 두 점 (배열을 만들지 않게 여기서 바로 계산)
		var p2 := _wa[i]
		var d2 := _wb[i] - p2
		var w := a - p2
		var aa := d1.dot(d1)
		var ee := d2.dot(d2)
		var ff := d2.dot(w)
		var ss := 0.0
		var tt := 0.0
		if aa <= 1e-9:
			tt = clampf(ff / ee, 0.0, 1.0) if ee > 1e-9 else 0.0
		else:
			var cc := d1.dot(w)
			if ee <= 1e-9:
				ss = clampf(-cc / aa, 0.0, 1.0)
			else:
				var bb := d1.dot(d2)
				var den := aa * ee - bb * bb
				ss = clampf((bb * ff - cc * ee) / den, 0.0, 1.0) if den > 1e-9 else 0.0
				tt = (bb * ss + ff) / ee
				if tt < 0.0:
					tt = 0.0
					ss = clampf(-cc / aa, 0.0, 1.0)
				elif tt > 1.0:
					tt = 1.0
					ss = clampf((bb - cc) / aa, 0.0, 1.0)
		var p0 := a + d1 * ss
		var d := p0 - (p2 + d2 * tt)
		var dist := d.length()
		var rs := _wr[i] + rr
		var depth := rs - dist
		if depth > best_d:
			best_d = depth
			best_q = p0
			best_n = d / dist if dist > 1e-5 else (p0 - _rig.global_position).normalized()
			best_rs = rs
	return [best_d, best_q, best_n, best_rs]
