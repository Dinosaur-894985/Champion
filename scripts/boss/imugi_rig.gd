class_name ImugiRig
extends BossRig
## 이무기의 몸: 머리가 지나간 길을 몸 마디들이 그대로 따라간다 (뱀처럼). 뼈대 애니메이션 파일은 없다.
##   길(_trail)은 머리에서 뒤로 STEP 간격의 점. 마디는 정해진 거리만큼 뒤의 점에 놓이고 앞 마디를 바라본다.
##   마디의 위쪽은 늘 하늘 쪽이라 등에 올라탈 수 있다 (곧추설 때만 탑 바깥쪽).
## 모든 자리가 세상 기준이라 몸(rig)은 top_level 이다.

const KIT := "res://assets/arena/imugi.glb"
const STEP := 0.4
const NODES := 13                # 마디 12 + 꼬리
const GAP := 1.66                # 마디 사이
const HEAD_BACK := 0.95          # 머리에서 첫 마디까지
const LENGTH := HEAD_BACK + GAP * NODES
const SCALES := [0.78, 0.86, 0.94, 1.0, 1.04, 1.04, 1.02, 0.98, 0.93, 0.86, 0.78, 0.70, 0.66]
const JAW_AT := Vector3(0, -0.12, 0.25)

var head := Transform3D.IDENTITY   # 머리 (앞 = +Z)
var jaw := 0.0                     # 입 벌림 (도)
var wave := 0.0                    # 헤엄치는 물결의 크기 (m)
var nodes := PackedVector3Array()
var _trail := PackedVector3Array()
var _rest := 0.0
var _jaw: MeshInstance3D
var _t := 0.0


func setup(who: Node3D) -> void:
	boss = who
	top_level = true
	_make_mats()
	var h := _part(KIT, "head", [["head"]], [[Vector3(1.9, 1.5, 1.9), Vector3(0, 0.12, 0.35)], [Vector3(1.3, 0.8, 1.7), Vector3(0, 0.12, 2.1)]])
	_jaw = ArenaKit.put(KIT, h, "jaw", mats, Transform3D(Basis(), JAW_AT))
	for i in NODES - 1:
		var k: float = SCALES[i]
		_part(KIT, "seg%d" % i, [["seg_mane" if i in [0, 2, 4, 6, 8, 10] else "seg", Transform3D(Basis.from_scale(Vector3(k, k, 1.0)), Vector3.ZERO)]],
				[[Vector3(1.85 * k, 1.8 * k, 1.8), Vector3.ZERO]])
	_part(KIT, "tail", [["tail", Transform3D(Basis.from_scale(Vector3.ONE * 0.7), Vector3.ZERO)]], [[Vector3(1.0, 1.0, 2.6), Vector3(0, 0, -0.7)]])
	nodes.resize(NODES)
	for n in parts:
		_xf[n] = Transform3D.IDENTITY


func _make_mats() -> void:
	mats.stone = LowPoly.mat(Color(0.16, 0.21, 0.42), 0.55)
	mats.i_scale = LowPoly.mat(Color(0.09, 0.14, 0.34), 0.40, 0.15)
	mats.i_scale2 = LowPoly.mat(Color(0.11, 0.33, 0.46), 0.38, 0.15)
	mats.i_belly = LowPoly.mat(Color(0.78, 0.68, 0.56), 0.75)
	mats.i_bronze = LowPoly.mat(Color(0.80, 0.58, 0.28), 0.42, 0.55)
	mats.i_fin = LowPoly.mat(Color(0.93, 0.36, 0.30), 0.75)
	mats.i_dark = LowPoly.mat(Color(0.07, 0.09, 0.18), 0.8)
	mats.i_ivory = LowPoly.mat(Color(0.95, 0.90, 0.78), 0.45)
	(mats.i_fin as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	glow = StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.66, 0.26)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.52, 0.16)
	glow.emission_energy_multiplier = 2.2
	mats.i_glow = glow
	# 약점 조각은 거상과 같은 것을 쓴다 (같은 결속 봉인)
	mats.c_stone = mats.i_scale
	mats.c_stone2 = mats.i_belly
	mats.c_dark = mats.i_dark
	mats.c_bronze = mats.i_bronze
	mats.c_cloth = mats.i_fin
	mats.c_glow = glow


## 처음 자리: 점 줄(머리 쪽부터)을 따라 몸을 늘어놓는다
func lay(points: PackedVector3Array) -> void:
	_trail = PackedVector3Array()
	var n := int(ceilf(LENGTH / STEP)) + 4
	var i := 0
	var at := points[0]
	_trail.append(at)
	while _trail.size() < n:
		if i + 1 < points.size():
			var to := points[i + 1]
			if at.distance_to(to) < STEP:
				i += 1
				continue
			at = at.move_toward(to, STEP)
		else:
			at += (at - _trail[_trail.size() - 2] if _trail.size() > 1 else Vector3.DOWN * STEP).normalized() * STEP
		_trail.append(at)
	_rest = 0.0
	head.origin = points[0]
	place(0.0)


## 머리가 to 로 갔다: 길을 늘이고 몸을 다시 놓는다
func advance(to: Transform3D, delta: float) -> void:
	var was := head.origin
	head = to
	var d := was.distance_to(to.origin)
	if d > 0.0:
		var dir := (to.origin - was) / d
		var gone := STEP - _rest
		while gone <= d:
			_trail.insert(0, was + dir * gone)
			_trail.resize(_trail.size() - 1)
			gone += STEP
		_rest = fposmod(_rest + d, STEP)
	place(delta)


## 머리에서 뒤로 d 만큼 (몸길이)
func back(d: float) -> Vector3:
	if d <= _rest:
		return head.origin.lerp(_trail[0], d / maxf(_rest, 0.001))
	var f := (d - _rest) / STEP
	var i := mini(int(f), _trail.size() - 2)
	return _trail[i].lerp(_trail[i + 1], clampf(f - i, 0.0, 1.0))


func place(delta: float) -> void:
	_t += delta
	for i in NODES:
		var p := back(HEAD_BACK + GAP * i)
		if wave > 0.01:
			var k := minf(i / 4.0, 1.0) * wave
			p.y += sin(_t * 2.6 - i * 0.75) * k
		nodes[i] = p
	pose()


## 마디 자리에서 온몸의 방향을 정한다 (손님 화면도 이것만 부른다)
func pose() -> void:
	_put("head", head)
	_jaw.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(jaw)), JAW_AT)
	for i in NODES:
		var ahead: Vector3 = nodes[i - 1] if i > 0 else head.origin - head.basis.z * 0.3
		var behind: Vector3 = nodes[i + 1] if i < NODES - 1 else nodes[i]
		_put("seg%d" % i if i < NODES - 1 else "tail", Transform3D(facing(ahead - behind, nodes[i]), nodes[i]))


func _put(n: String, xf: Transform3D) -> void:
	_xf[n] = xf
	(parts[n] as Node3D).global_transform = xf


## 앞(+Z)이 dir 인 방향. 위는 하늘, 곧추서면 탑 바깥쪽
static func facing(dir: Vector3, at_: Vector3) -> Basis:
	var z := dir.normalized() if dir.length() > 0.001 else Vector3.BACK
	var up := Vector3.UP
	var steep := smoothstep(0.75, 0.98, absf(z.y))
	if steep > 0.0:
		var out := Vector3(at_.x, 0, at_.z)
		out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
		up = up.lerp(out, steep)
	var x := up.cross(z)
	x = x.normalized() if x.length() > 0.001 else Vector3.RIGHT
	return Basis(x, z.cross(x), z)


## 입 앞 (숨결과 구슬이 나오는 곳)
func eye_at() -> Vector3:
	return at("head", Vector3(0, 0.0, 2.7))


func net_pose() -> PackedFloat32Array:
	var q := head.basis.get_rotation_quaternion()
	var out := PackedFloat32Array([head.origin.x, head.origin.y, head.origin.z, q.x, q.y, q.z, q.w, jaw])
	for p in nodes:
		out.append(p.x)
		out.append(p.y)
		out.append(p.z)
	return out


func pose_size() -> int:
	return 8 + NODES * 3


func take_net_pose(a: PackedFloat32Array, b: PackedFloat32Array, k: float) -> void:
	var v := PackedFloat32Array()
	v.resize(a.size())
	for i in a.size():
		v[i] = lerpf(a[i], b[i], k)
	var qa := Quaternion(a[3], a[4], a[5], a[6])
	var qb := Quaternion(b[3], b[4], b[5], b[6])
	var q := qa.normalized().slerp(qb.normalized(), k) if qa.length() > 0.5 and qb.length() > 0.5 else Quaternion.IDENTITY
	head = Transform3D(Basis(q), Vector3(v[0], v[1], v[2]))
	jaw = v[7]
	for i in NODES:
		nodes[i] = Vector3(v[8 + i * 3], v[9 + i * 3], v[10 + i * 3])
	pose()
