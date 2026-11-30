class_name Decoy
extends StaticBody3D
## 분신: 스킬을 쓴 자리에 남는 가짜 몸. 맞으면 깨지고, 칼로 때린 쪽은 크게 휘청인다(빈틈).
## 플레이어와 AI 가 같이 쓴다. AI 는 상대가 투명한 동안 분신을 진짜로 알고 덤빈다 (Duelist._fooled).
## 칼 판정용 층(LAYER)에만 있어서 몸으로 부딪히지는 않는다.

const LAYER := 16

var by: Node3D                 # 분신을 남긴 사람
var life := 4.0
var trap := 0.85               # 칼로 때린 쪽이 휘청이는 시간
var rig: BodyRig
var popped := false
var _t := 0.0


## 분신을 세운다. who 의 빌드와 무기 모양 그대로, yaw 방향을 보고 선다.
static func spawn(world: Node, who: Node3D, pos: Vector3, yaw: float, b: CharacterBuild, weapon: String) -> Decoy:
	var d := Decoy.new()
	d.by = who
	var info: Dictionary = CharacterBuild.SKILLS.decoy
	d.life = float(info.life)
	d.trap = float(info.trap)
	d.rig = BodyRig.new()
	d.rig.weapon = weapon
	d.rig.build = b
	d.add_child(d.rig)
	world.add_child(d)
	d.global_position = pos
	d.rotation.y = yaw
	return d


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.85
	col.shape = cap
	col.position.y = 0.925
	add_child(col)
	rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
	Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 20, SkillFx.C_DECOY)


func _process(delta: float) -> void:
	if popped:
		return
	_t += delta
	rig.animate(delta, Vector3.ZERO)
	life -= delta
	if life <= 0.0:
		_vanish(false)


## 칼이나 수리검이 닿았다. 분신을 남긴 사람 자신의 공격은 지나간다.
func take_hit(info: Dictionary, _dir: Vector3, attacker: Node3D = null) -> String:
	if popped or attacker == by:
		return "none"
	var melee := not bool(info.get("projectile", false))
	if melee and attacker != null and is_instance_valid(attacker) and attacker.has_method("decoy_trapped"):
		attacker.decoy_trapped(trap)
	_vanish(true)
	return "decoy"


func alive() -> bool:
	return not popped and is_inside_tree()


func _vanish(hit: bool) -> void:
	if popped:
		return
	popped = true
	collision_layer = 0
	var world := get_parent()
	if world:
		Fx.sparks(world, global_position + Vector3.UP, Vector3.UP, 40 if hit else 18, SkillFx.C_DECOY)
		if hit:
			Audio.play("blink", global_position, -2.0)
	queue_free()
