class_name BossRig
extends Node3D
## 보스의 몸 바탕: 블렌더 조각마다 충돌 몸(Part)이 하나씩 있어 딛고, 매달리고, 갈고리를 걸 수 있다.
## 조각을 어디에 둘지는 보스마다 다르다 (ColossusRig 관절 자세, ImugiRig 머리를 따라가는 긴 몸).

const GHOST := Decoy.LAYER                     # 맞기만 하고 몸을 막지 않는 층
const SOLID := 1 | 2


## 몸 조각 하나. 맞으면 보스에게 알린다 (갑옷이라 조금만 다친다)
class Part extends AnimatableBody3D:
	var boss: Node3D
	var part := ""

	func take_hit(info: Dictionary, dir: Vector3, attacker: Node3D = null) -> String:
		return boss.part_hit(self, info, dir, attacker) if boss else "none"

	func set_solid(on: bool) -> void:
		var l := BossRig.SOLID if on else BossRig.GHOST
		if collision_layer != l and collision_layer != 0:
			collision_layer = l


var boss: Node3D
var parts := {}                  # 이름 -> Part
var mats := {}
var glow: StandardMaterial3D     # 봉인 결의 빛
var _xf := {}                    # 이름 -> 보스 기준 자리 (이번 틀)


## 조각 하나: meshes [[이름, 자리], ...], shapes [[상자 크기, 가운데], ...]
func _part(kit: String, name_: String, meshes: Array, shapes: Array) -> Part:
	var b := Part.new()
	b.name = name_
	b.part = name_
	b.boss = boss
	b.sync_to_physics = false
	b.collision_layer = SOLID
	b.collision_mask = 0
	b.add_to_group("boss_part")
	for m in meshes:
		ArenaKit.put(kit, b, m[0], mats, m[1] if m.size() > 1 else Transform3D.IDENTITY)
	for sh in shapes:
		var c := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sh[0]
		c.shape = bx
		c.position = sh[1]
		b.add_child(c)
	add_child(b)
	parts[name_] = b
	return b


## 조각 기준 점의 세상 자리
func at(part: String, local: Vector3) -> Vector3:
	return global_transform * ((_xf[part] as Transform3D) * local)


func part_xf(part: String) -> Transform3D:
	return global_transform * (_xf[part] as Transform3D)


func eye_at() -> Vector3:
	return at("head", Vector3.ZERO)


## 온라인: 자세를 숫자로 (방장), 두 장 사이의 자세로 (손님)
func net_pose() -> PackedFloat32Array:
	return PackedFloat32Array()


func pose_size() -> int:
	return 0


func take_net_pose(_a: PackedFloat32Array, _b: PackedFloat32Array, _k: float) -> void:
	pass
