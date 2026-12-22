class_name FpArms
extends Node3D
## 1인칭 팔: 3인칭 몸과 같은 고품질 모델(SkinModel)에서 팔만 잘라, 화면 속 무기를 쥐게 한다.
## 카메라에 붙는다. 매 프레임 무기 손잡이(쥘 자리)를 보고 두 마디 IK 로 어깨 → 팔꿈치 → 손목을 맞춘다.
## 무기 위치·동작·판정·검기는 그대로이고, 팔은 그걸 따라갈 뿐이다.
##
## 쥘 자리 (set_target): 무기 모양의 기준점(손잡이) Node3D. 그 노드의 +Y 가 날(엄지) 쪽.
##   kind "grip" : 손잡이를 감아쥔다 (칼, 창, 활, 시위)
##   kind "fist" : 손이 곧 무기 — 노드의 -Z 가 주먹 앞, +Z 가 팔뚝 쪽 (맨몸)
##   null        : 그 팔은 화면 아래로 내려 둔다

## 무기 그림과 같은 비율 (Player 의 _weapon_root 크기)
const VIEW_SCALE := 0.72
## 두 어깨 가운데 자리 (카메라 기준). 화면 밖 아래에 있다. 어깨 너비는 모델 그대로
const SHOULDER := Vector3(0.0, -0.4, 0.05)
## 팔꿈치가 향하는 쪽 (오른쪽): 바깥 아래
const POLE := Vector3(0.75, -1.0, 0.15)
## 쓰지 않는 팔을 내려 두는 자리
const HIDE_AT := Vector3(0.32, -0.95, -0.05)
## 손목에서 손잡이 가운데까지 (손바닥 안쪽). SkinModel.PALM + 자루 반지름 정도
const GRIP_DEPTH := 0.085

var model: SkinModel
var _sk: Skeleton3D
var _k_inv := Transform3D()        # 이 노드 공간 → 뼈대 공간
var _kb := Basis()                 # 뼈대 공간 → 이 노드 공간 (회전만)
var _scale := 1.0                  # 뼈대 길이 → 이 노드 길이
var _side := {}                    # "r"/"l" → {bones, cal, len...}
var _targets := {"r": null, "l": null}
var _kinds := {"r": "grip", "l": "grip"}
var _blend := {"r": 1.0, "l": 1.0}  # 1 = 쥘 자리, 0 = 내려 둔 자리
var _straight := {"r": 0.0, "l": 0.0}  # 손목을 아래팔과 한 줄로 펴는 정도 (0~1)
var _hide_pos := {}               # 마지막으로 계산한 손목 자리 (부드럽게 내리기)
## 손목 노드: 손목 관절 자리와 방향을 매 프레임 따라간다 (붕대 같은 것을 붙인다). 길이 단위는 이 노드 공간
var wrist := {}
## 어깨를 무기 흔들림에 맞춰 조금 옮긴다 (Player 가 넣는다)
var shoulder_shift := {"r": Vector3.ZERO, "l": Vector3.ZERO}


static func available() -> bool:
	return SkinModel.available()


func setup(build: CharacterBuild) -> void:
	name = "FpArms"
	model = SkinModel.new()
	model.rotation_degrees = Vector3(0, 180, 0)   # 모델은 +Z 를 본다, 카메라는 -Z 를 본다
	model.scale = Vector3.ONE * SkinModel.MODEL_SCALE * VIEW_SCALE
	add_child(model)
	model.setup_arms(build)
	_sk = model.skeleton
	var k := _chain()
	# 모델의 어깨를 어깨 자리로 옮긴다 (어깨 쪽 살이 제자리에 남아 늘어나지 않게)
	var mid := k * ((_sk.get_bone_global_rest(_sk.find_bone("upperarm_r")).origin
			+ _sk.get_bone_global_rest(_sk.find_bone("upperarm_l")).origin) * 0.5)
	model.position += Vector3(0, SHOULDER.y, SHOULDER.z) - mid
	k = _chain()
	_k_inv = k.affine_inverse()
	_kb = k.basis.orthonormalized()
	_scale = k.basis.get_scale().x
	var pos := func(bone: String) -> Vector3:
		return k * _sk.get_bone_global_rest(_sk.find_bone(bone)).origin
	for s in ["l", "r"]:
		var d := {}
		d.upper = _sk.find_bone("upperarm_" + s)
		d.lower = _sk.find_bone("lowerarm_" + s)
		d.hand = _sk.find_bone("hand_" + s)
		d.clav = _sk.get_bone_parent(d.upper)
		d.clav_g = _sk.get_bone_global_rest(d.clav)
		d.clav_pos = _sk.get_bone_rest(d.clav).origin
		d.spine_b = _sk.get_bone_global_rest(_sk.get_bone_parent(d.clav)).basis
		d.rest_sp = pos.call("upperarm_" + s)
		d.a = (pos.call("lowerarm_" + s) - pos.call("upperarm_" + s)).length()
		d.b = (pos.call("hand_" + s) - pos.call("lowerarm_" + s)).length()
		# 기준 자세: 관절 방향이 모두 0 일 때 팔을 곧게 내린 모습 (SkinModel 과 같은 약속: 뼈가 -Y 로)
		var cal := {}
		for c in [["upperarm_", "lowerarm_", d.upper], ["lowerarm_", "hand_", d.lower], ["hand_", "middle_01_", d.hand]]:
			var dir: Vector3 = (pos.call(c[1] + s) - pos.call(c[0] + s)).normalized()
			var rest_b := (_kb * _sk.get_bone_global_rest(c[2]).basis).orthonormalized()
			cal[c[2]] = (Basis(Quaternion(dir, Vector3.DOWN)) * rest_b).orthonormalized()
		d.cal = cal
		_side[s] = d
		var w := Node3D.new()
		w.name = "Wrist_" + s
		add_child(w)
		wrist[s] = w
	update_arms(0.0)


## 뼈대 공간 → 이 노드 공간
func _chain() -> Transform3D:
	var k := Transform3D()
	var n: Node = _sk
	while n != self and n != null:
		k = (n as Node3D).transform * k
		n = n.get_parent()
	return k


## 그 팔이 쥘 자리. node 가 null 이면 팔을 내려 둔다
## straight: 손목을 아래팔과 한 줄로 펴는 정도 (주먹은 기본 0.85: 꺾이지 않은 곧은 주먹)
func set_target(s: String, node: Node3D, kind := "grip", straight := -1.0) -> void:
	_targets[s] = node
	_kinds[s] = kind
	_straight[s] = straight if straight >= 0.0 else (0.85 if kind == "fist" else 0.0)


func set_meshes_visible(v: bool) -> void:
	model.visible = v


func update_arms(delta: float) -> void:
	for s in ["r", "l"]:
		var node: Node3D = _targets[s]
		var want := 1.0 if node != null and node.is_visible_in_tree() else 0.0
		_blend[s] = want if delta <= 0.0 else move_toward(_blend[s], want, delta * 6.0)
		_solve(s, node)


func _solve(s: String, node: Node3D) -> void:
	var d: Dictionary = _side[s]
	var sg := 1.0 if s == "r" else -1.0
	var sp: Vector3 = d.rest_sp + shoulder_shift[s]
	var pole := Vector3(POLE.x * sg, POLE.y, POLE.z).normalized()
	var c := GRIP_DEPTH * VIEW_SCALE
	# 손목 자리와 손 방향
	var wp: Vector3
	var hb: Basis
	var low := Vector3(HIDE_AT.x * sg, HIDE_AT.y, HIDE_AT.z)
	if node != null and _blend[s] > 0.001:
		var g := global_transform.affine_inverse() * node.global_transform
		var gb := g.basis.orthonormalized()
		if gb.determinant() < 0.0:
			gb.x = -gb.x   # 거울 무기(왼손) 는 X 만 뒤집혀 있다
		if _kinds[s] == "fist":
			# 주먹: 손이 앞(-Z)을 향하고, 엄지는 안쪽 위로 (손바닥이 아래 안쪽)
			var y := gb.z
			var inward := -gb.x * sg
			var z := -(inward + gb.y * 0.8).normalized()
			z = (z - y * z.dot(y)).normalized()
			hb = Basis(y.cross(z), y, z)
			wp = g.origin + gb.z * 0.02
		else:
			# 손잡이를 감아쥔다: 엄지(손 -Z)는 날 쪽, 손바닥 가운데로 자루가 지나간다.
			# 손이 자루를 축으로 어느 쪽에서 쥐는지는 어깨 쪽에서 오도록 고른다
			var ax := gb.y
			var to_sh := sp - g.origin
			var y := to_sh - ax * to_sh.dot(ax)
			if y.length() < 0.01:
				y = gb.z
			y = y.normalized()
			var z := -ax
			hb = Basis(y.cross(z), y, z)
			wp = g.origin + y * c
		if _blend[s] < 0.999:
			var t: float = _blend[s]
			t = t * t * (3.0 - 2.0 * t)
			wp = low.lerp(wp, t)
			var lb := Basis(Quaternion(Vector3.DOWN, (low - sp).normalized()))
			hb = Basis(Quaternion(lb).slerp(Quaternion(hb), t))
	else:
		wp = low
		hb = Basis(Quaternion(Vector3.DOWN, (low - sp).normalized()))

	var ik := _ik(s, sp, wp, hb, node, pole)
	# 손목 펴기: 손(주먹·시위 쥔 손)이 아래팔과 한 줄이 되도록 손 방향을 아래팔 쪽으로 돌리고 다시 푼다
	var st: float = _straight[s] * _blend[s]
	if node != null and st > 0.001:
		for _pass in 2:
			var fy0 := ((ik[1] as Vector3) - wp).normalized()
			if _kinds[s] == "fist":
				var y := hb.y.slerp(fy0, st).normalized()
				var z := hb.z - y * hb.z.dot(y)
				if z.length() > 0.01:
					z = z.normalized()
					hb = Basis(y.cross(z), y, z)
			else:
				var ax := -hb.z
				var y := fy0 - ax * fy0.dot(ax)
				if y.length() > 0.01:
					y = hb.y.slerp(y.normalized(), st)
					y = (y - ax * y.dot(ax)).normalized()
					var z := -ax
					var g0 := wp - hb.y * c
					hb = Basis(y.cross(z), y, z)
					wp = g0 + y * c
			ik = _ik(s, sp, wp, hb, node, pole)
	sp = ik[0]
	var e: Vector3 = ik[1]
	var perp: Vector3 = ik[2]

	# 관절 방향 (뼈가 -Y 로 뻗는다). 팔꿈치는 팔뚝이 앞(-Z)으로 접히는 경첩
	var uy := (sp - e).normalized()
	var uf := (wp - e) - uy * (wp - e).dot(uy)
	if uf.length() < 0.001:
		uf = -perp
	var uz := -uf.normalized()
	var ub := Basis(uy.cross(uz), uy, uz)
	var fy := (e - wp).normalized()
	var hz := hb.z - fy * hb.z.dot(fy)
	var pz := ub.z - fy * ub.z.dot(fy)
	var fz := (hz.normalized() * 0.6 + pz.normalized() * 0.4) if hz.length() > 0.01 and pz.length() > 0.01 else pz
	if fz.length() < 0.001:
		fz = ub.z
	fz = fz.normalized()
	var fb := Basis(fy.cross(fz), fy, fz)

	# 뼈에 옮겨 담기 (이 노드 공간 → 뼈대 공간)
	var cal: Dictionary = d.cal
	var kib := _kb.inverse()
	var g_up := (kib * ub * (cal[d.upper] as Basis)).orthonormalized()
	var g_lo := (kib * fb * (cal[d.lower] as Basis)).orthonormalized()
	var g_ha := (kib * hb * (cal[d.hand] as Basis)).orthonormalized()
	var clav: Transform3D = d.clav_g
	# 어깨가 옮겨 간 만큼 빗장뼈째 옮긴다
	var moved := _k_inv.basis * (sp - (d.rest_sp as Vector3))
	_sk.set_bone_pose_position(d.clav, (d.clav_pos as Vector3) + (d.spine_b as Basis).inverse() * moved)
	_sk.set_bone_pose_rotation(d.upper, (clav.basis.orthonormalized().inverse() * g_up).get_rotation_quaternion())
	_sk.set_bone_pose_rotation(d.lower, (g_up.inverse() * g_lo).get_rotation_quaternion())
	_sk.set_bone_pose_rotation(d.hand, (g_lo.inverse() * g_ha).get_rotation_quaternion())
	(wrist[s] as Node3D).transform = Transform3D(hb, wp)


## 두 마디 IK → [어깨 자리, 팔꿈치 자리, 팔꿈치 굽는 쪽]
func _ik(s: String, sp: Vector3, wp: Vector3, hb: Basis, node: Node3D, pole: Vector3) -> Array:
	var d: Dictionary = _side[s]
	var a: float = d.a
	var b: float = d.b
	# 두 마디 IK: 손이 닿지 않으면 어깨가 따라 나온다 (화면 밖이라 보이지 않는다)
	var dv := wp - sp
	var L := dv.length()
	var reach := a + b - 0.002
	if L > reach:
		# 먼저 어깨를 앞으로만 내민다 (위로 올라오면 화면을 가린다)
		var fwd := Vector3(dv.x * 0.3, 0.0, dv.z).normalized()
		# |dv - fwd*t| = reach 인 가장 작은 t
		var bq := dv.dot(fwd)
		var disc := bq * bq - (L * L - reach * reach)
		if disc >= 0.0:
			sp += fwd * (bq - sqrt(disc))
		else:
			sp += fwd * bq
			var r := wp - sp
			sp = wp - r.normalized() * reach
			sp.y = minf(sp.y, SHOULDER.y + 0.06)
		dv = wp - sp
		L = minf(dv.length(), reach)
	L = maxf(L, absf(a - b) + 0.01)
	var dn := dv.normalized()
	if node != null and _blend[s] > 0.001:
		# 팔꿈치를 손이 향한 쪽(손목 뒤 = 손 +Y)으로 끌어 손목이 덜 꺾이게 한다.
		# 아래팔이 손과 한 줄이 되는 팔꿈치 자리 쪽으로 pole 을 기울인다 (바깥 아래 기본값과 반씩)
		var ideal := wp + hb.y * b - sp
		var ip := ideal - dn * ideal.dot(dn)
		if ip.length() > 0.01:
			pole = (pole.normalized() * 0.4 + ip.normalized() * 0.6 * _blend[s]).normalized()
	var perp := pole - dn * pole.dot(dn)
	if perp.length() < 0.001:
		perp = Vector3(0, -1, 0) - dn * -dn.y
	perp = perp.normalized()
	var cos_a := clampf((a * a + L * L - b * b) / (2.0 * a * L), -1.0, 1.0)
	var e := sp + dn * a * cos_a + perp * a * sqrt(1.0 - cos_a * cos_a)

	return [sp, e, perp]
