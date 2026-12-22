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
	# 갈라져 나오는 순간: 발밑 문양이 번쩍 펼쳐지고, 몸 모양 빛 껍데기가 옆으로 퍼진다
	_split_t = 0.02   # 자리를 잡은 뒤(첫 프레임) 문양과 빛 껍데기를 낸다 (_ready 땐 아직 자리가 0,0,0)


var _split_t := 0.0
var _glint_t := 0.6


func _process(delta: float) -> void:
	if popped:
		return
	_t += delta
	rig.animate(delta, Vector3.ZERO)
	if _split_t > 0.0:
		_split_t -= delta
		if _split_t <= 0.0:
			SkillFx.sigil(get_parent(), global_position, SkillFx.C_DECOY, 1.2, 0.55, 0)
			Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 20, SkillFx.C_DECOY)
			SkillFx.body_ghost(get_parent(), rig, SkillFx.C_DECOY, 0.4, 1.2, 1.0, 1.0, 0.0, 0.12)
	# 아주 가끔 몸에 빛줄이 스친다 (눈치 빠르면 알아챌 수 있는 작은 단서)
	_glint_t -= delta
	if _glint_t <= 0.0:
		_glint_t = SkillFx.rng.randf_range(0.9, 1.5)
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_DECOY, 0.25, 0.35, 1.0, 1.0)
	life -= delta
	if life <= 0.0:
		_vanish(false)


## 칼이나 수리검이 닿았다. 분신을 남긴 사람 자신의 공격은 지나간다.
func take_hit(info: Dictionary, _dir: Vector3, attacker: Node3D = null) -> String:
	if popped or attacker == by or (is_instance_valid(by) and by is Fighter and (by as Fighter).is_ally(attacker)):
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
			# 유리처럼 깨진다: 몸 모양이 크게 부풀며 터지고 빛 구가 번쩍
			SkillFx.body_ghost(world, rig, Color(0.9, 0.97, 1.0), 0.35, 1.6, 1.0, 1.0, 0.0, 0.35)
			SkillFx.burst(world, global_position + Vector3.UP * 1.0, SkillFx.C_DECOY, 1.2)
			Audio.play("blink", global_position, -2.0)
		else:
			# 시간이 다 돼 사라질 때: 위로 녹아 없어진다
			SkillFx.body_ghost(world, rig, SkillFx.C_DECOY, 0.5, 1.0, 1.0, 1.0, 0.6, 0.05)
	queue_free()
