class_name ColossusRig
extends Node3D
## 거상의 몸: 블렌더 조각(assets/arena/colossus.glb)을 관절마다 이어 붙이고, '자세'(Dictionary) 하나로 온몸을 움직인다.
## 뼈대 애니메이션 파일은 없다. 손목과 발목이 있을 자리를 정하면 팔꿈치와 무릎은 저절로 접힌다 (두 마디 IK).
##   앞은 +Z, 왼쪽은 +X, 바닥은 y 0. 모든 자리는 거상 기준 (m), 각도는 도.
##   hip 골반 자리(서 있을 때 기준에서 더하는 값), hr 골반 / cr 가슴 / hd 머리 각도, l·r 손목 자리, fl·fr 발목 자리
## 조각마다 충돌 몸(Part)이 있어 딛고, 매달리고, 갈고리를 걸 수 있다.

const KIT := "res://assets/arena/colossus.glb"
const HIP_Y := 3.55
const THIGH := 1.75
const SHIN := 1.6
const UPPER := 1.9
const FORE := 2.0
const ANKLE := 0.55
const SHOULDER := Vector3(1.72, 2.12, 0.0)     # 허리 기준
const HIP_SIDE := 0.62
const GHOST := Decoy.LAYER                     # 맞기만 하고 몸을 막지 않는 층
const SOLID := 1 | 2

## 서 있는 자세: 무릎과 허리를 펴고 가슴을 내민 채, 팔은 몸 옆에 늘어뜨리고 고개만 숙여 내려다본다
const REST := {"hip": Vector3(0, 0.56, 0), "hr": Vector3(-1, 0, 0), "cr": Vector3(-3, 0, 0), "hd": Vector3(12, 0, 0),
	"l": Vector3(2.5, 2.85, 0.3), "r": Vector3(-2.5, 2.85, 0.3)}


## 몸 조각 하나. 맞으면 보스에게 알린다 (갑옷이라 조금만 다친다)
class Part extends AnimatableBody3D:
	var boss: Node3D
	var part := ""

	func take_hit(info: Dictionary, dir: Vector3, attacker: Node3D = null) -> String:
		return boss.part_hit(self, info, dir, attacker) if boss else "none"

	func set_solid(on: bool) -> void:
		var l := ColossusRig.SOLID if on else ColossusRig.GHOST
		if collision_layer != l and collision_layer != 0:
			collision_layer = l


var boss: Node3D
var parts := {}                  # 이름 -> Part
var mats := {}
var glow: StandardMaterial3D     # 봉인 결의 빛 (단계마다 색이 짙어진다)
var pose := {}
var _xf := {}                    # 이름 -> 거상 기준 자리 (이번 틀)


func setup(who: Node3D) -> void:
	boss = who
	_make_mats()
	_part("pelvis", [["pelvis"]], [[Vector3(2.0, 1.2, 1.4), Vector3(0, -0.2, 0)]])
	_part("torso", [["torso"]], [[Vector3(2.0, 1.1, 1.4), Vector3(0, 0.45, 0)], [Vector3(3.2, 1.65, 1.9), Vector3(0, 1.75, 0)]])
	_part("head", [["head"]], [[Vector3(1.2, 1.35, 1.2), Vector3(0, 0.7, 0)]])
	for s in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		_part("upper_" + s, [["upperarm"], ["pauldron", Transform3D(Basis.from_scale(Vector3(side, 1, 1)), Vector3.ZERO)]],
				[[Vector3(0.9, 1.9, 0.9), Vector3(0, -0.95, 0)], [Vector3(1.6, 1.2, 1.7), Vector3(side * 0.15, 0.0, 0)]])
		_part("fore_" + s, [["forearm"], ["fist", Transform3D(Basis(), Vector3(0, -FORE, 0))]],
				[[Vector3(1.15, 2.0, 1.15), Vector3(0, -1.0, 0)], [Vector3(1.2, 1.1, 1.2), Vector3(0, -2.45, 0.1)]])
		_part("thigh_" + s, [["thigh"]], [[Vector3(1.0, 1.6, 1.1), Vector3(0, -0.85, 0)]])
		_part("shin_" + s, [["shin"]], [[Vector3(1.15, 1.6, 1.25), Vector3(0, -0.75, 0)]])
		_part("foot_" + s, [["foot"]], [[Vector3(1.25, 0.6, 2.1), Vector3(0, -0.25, 0.2)]])
	pose = stand_pose()
	apply(pose)


static func stand_pose() -> Dictionary:
	var p := REST.duplicate()
	p.fl = Vector3(0.95, ANKLE, 0.0)
	p.fr = Vector3(-0.95, ANKLE, 0.0)
	return p


func _make_mats() -> void:
	mats.stone = LowPoly.mat(Color(0.37, 0.39, 0.47), 0.9)
	mats.c_stone = LowPoly.mat(Color(0.37, 0.39, 0.47), 0.9)
	mats.c_stone2 = LowPoly.mat(Color(0.53, 0.54, 0.59), 0.88)
	mats.c_dark = LowPoly.mat(Color(0.13, 0.14, 0.20), 0.8)
	mats.c_bronze = LowPoly.mat(Color(0.76, 0.55, 0.28), 0.45, 0.5)
	mats.c_cloth = LowPoly.mat(Color(0.60, 0.16, 0.15), 0.95)
	(mats.c_cloth as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in ["c_stone", "c_stone2"]:
		RenderStyle.surface(mats[k], "rock", 1.8)
		# 움직이는 몸이라 돌 무늬를 세상이 아니라 몸 기준으로 붙인다 (걸을 때 무늬가 미끄러지지 않게)
		(mats[k] as StandardMaterial3D).uv1_world_triplanar = false
	glow = StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.62, 0.22)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.50, 0.14)
	glow.emission_energy_multiplier = 2.2
	mats.c_glow = glow


func _part(name_: String, meshes: Array, shapes: Array) -> void:
	var b := Part.new()
	b.name = name_
	b.part = name_
	b.boss = boss
	b.sync_to_physics = false
	b.collision_layer = SOLID
	b.collision_mask = 0
	b.add_to_group("boss_part")
	for m in meshes:
		ArenaKit.put(KIT, b, m[0], mats, m[1] if m.size() > 1 else Transform3D.IDENTITY)
	for sh in shapes:
		var c := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sh[0]
		c.shape = bx
		c.position = sh[1]
		b.add_child(c)
	add_child(b)
	parts[name_] = b


## 팔이나 다리를 딛을 수 있게(단단하게) / 지나갈 수 있게(맞기만)
func set_limb_solid(limb: String, on: bool) -> void:
	var names: Array = {"arm_l": ["fore_l", "upper_l"], "arm_r": ["fore_r", "upper_r"], "leg_l": ["shin_l", "foot_l", "thigh_l"], "leg_r": ["shin_r", "foot_r", "thigh_r"]}[limb]
	for n in names:
		(parts[n] as Part).set_solid(on)


static func _rot(d: Vector3) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(d.x), deg_to_rad(d.y), deg_to_rad(d.z)))


## -Y 가 dir 을 보고, +Z 가 되도록 pole 쪽을 보는 방향
static func _bone(dir: Vector3, pole: Vector3) -> Basis:
	var y := -dir.normalized()
	var z := pole - y * pole.dot(y)
	z = z.normalized() if z.length() > 0.001 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z).normalized(), y, z)


## 두 마디: 뿌리 a 에서 끝 t 까지 (길이 l1, l2). 가운데 관절 자리를 돌려준다. pole 쪽으로 굽는다
static func _joint(a: Vector3, t: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var to := t - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.01)
	var n := to.normalized() if to.length() > 0.001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var p := pole - n * pole.dot(n)
	p = p.normalized() if p.length() > 0.001 else Vector3.BACK
	return a + n * x + p * h


## 두 자세 사이 (k 0~1). b 에 없는 값은 a 그대로
static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := a.duplicate()
	for key in b:
		out[key] = (a[key] as Vector3).lerp(b[key], k) if a.has(key) else b[key]
	return out


## 왼쪽 오른쪽을 뒤집은 자세
static func mirror(p: Dictionary) -> Dictionary:
	var out := {}
	var swap := {"l": "r", "r": "l", "fl": "fr", "fr": "fl"}
	for key in p:
		var v: Vector3 = p[key]
		if key in ["hr", "cr", "hd"]:
			out[key] = Vector3(v.x, -v.y, -v.z)
		else:
			out[swap.get(key, key)] = Vector3(-v.x, v.y, v.z)
	return out


func apply(p: Dictionary) -> void:
	pose = p
	var hip := Transform3D(_rot(p.hr), Vector3(0, HIP_Y, 0) + p.hip)
	var chest := hip * Transform3D(_rot(p.cr), Vector3(0, 0.35, 0))
	_xf.pelvis = hip
	_xf.torso = chest
	_xf.head = chest * Transform3D(_rot(p.hd), Vector3(0, 2.75, 0.05))
	for s in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		# 팔
		var sh := chest * Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
		var hand: Vector3 = p[s]
		var out := chest.basis.x * side
		var pole := out * 0.9 - chest.basis.z * 0.55 + Vector3.UP * 0.15
		var el := _joint(sh, hand, UPPER, FORE, pole)
		var face := chest.basis.z
		_xf["upper_" + s] = Transform3D(_bone(el - sh, face), sh)
		var fd := hand - el
		_xf["fore_" + s] = Transform3D(_bone(fd, face + Vector3.UP * 0.4), el)
		# 다리
		var hp := hip * Vector3(HIP_SIDE * side, -0.3, 0)
		var an: Vector3 = p["f" + s]
		var kpole := hip.basis.z + out * 0.28 + Vector3.UP * 0.25
		var kn := _joint(hp, an, THIGH, SHIN, kpole)
		_xf["thigh_" + s] = Transform3D(_bone(kn - hp, kpole), hp)
		_xf["shin_" + s] = Transform3D(_bone(an - kn, kpole), kn)
		var toe := Vector3(side * 0.12, 0, 1)
		_xf["foot_" + s] = Transform3D(_bone(Vector3.DOWN, toe), kn + (an - kn).normalized() * SHIN)
	for k in _xf:
		(parts[k] as Node3D).transform = _xf[k]


## 조각 기준 점의 세상 자리
func at(part: String, local: Vector3) -> Vector3:
	return global_transform * ((_xf[part] as Transform3D) * local)


func part_xf(part: String) -> Transform3D:
	return global_transform * (_xf[part] as Transform3D)


func fist_at(s: String) -> Vector3:
	return at("fore_" + s, Vector3(0, -FORE - 0.75, 0.1))


func eye_at() -> Vector3:
	return at("head", Vector3(0, 0.7, 0.72))
