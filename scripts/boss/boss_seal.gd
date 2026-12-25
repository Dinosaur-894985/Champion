class_name BossSeal
extends StaticBody3D
## 거상의 약점: 결속 봉인(발목·손목·목덜미)과 가슴 속 심장. 열려 있을 때만 맞고, 갑옷보다 훨씬 크게 다친다.
## 다른 상대처럼 '몸'으로 보이게 만들었다: 원점은 약점 가운데에서 1.15m 아래라서 조준 보정, 화살, 필살기, 표식이 그대로 통한다.

const AIM_UP := 1.15

var boss: Node3D
var id := ""
var label := ""
var part := ""                   # 붙어 있는 몸 조각 (BossRig.parts)
var local := Transform3D.IDENTITY
var mult := 1.0                  # 피해 배율
var max_hp := 0                  # 이만큼 맞으면 부서진다 (0 = 부서지지 않는다)
var hp := 0
var open := false
var broken := false
var radius := 0.7
var skills: SkillKit
var size := 1.0
var dead: bool:
	get: return not open
var down: bool:
	get: return not open

var _model: Node3D
var _gem: MeshInstance3D
var _gem_mat: StandardMaterial3D
var _mark_fx: MeshInstance3D
var _slow_dial: MeshInstance3D
var _flash := 0.0
var _show := 0.0
var _t := 0.0


func setup(who: Node3D, rig: BossRig, d: Dictionary) -> void:
	boss = who
	id = d.id
	label = d.label
	part = d.part
	mult = d.mult
	radius = d.get("radius", 0.7)
	local = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(d.get("yaw", 0.0)), 0)) * Basis(Vector3.RIGHT, deg_to_rad(d.get("tilt", 0.0))), d.at)
	name = "Seal_" + id
	collision_layer = 0
	collision_mask = 0
	add_to_group("grabbable")
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	c.shape = s
	c.position.y = AIM_UP
	add_child(c)
	var b := CharacterBuild.new()
	b.skills = []
	skills = SkillKit.new(self, b)
	# 겉모습은 몸 조각에 붙어 함께 움직인다
	_model = Node3D.new()
	_model.transform = local
	(rig.parts[part] as Node3D).add_child(_model)
	_gem_mat = rig.glow.duplicate()
	var M := rig.mats.duplicate()
	if d.has("gem"):
		_gem = ArenaKit.put(ImugiRig.KIT, _model, d.gem, M, Transform3D.IDENTITY, false)   # 여의주
	elif id == "heart":
		_gem = ArenaKit.put(ColossusRig.KIT, _model, "heart", M, Transform3D.IDENTITY, false)
	else:
		ArenaKit.put(ColossusRig.KIT, _model, "seal", M, Transform3D.IDENTITY, false)
		_gem = ArenaKit.put(ColossusRig.KIT, _model, "seal_gem", M, Transform3D(Basis(), Vector3(0, 0, 0.05)), false)
	_gem.material_override = _gem_mat
	_mark_fx = SkillFx.make_mark(self, AIM_UP)
	_slow_dial = SkillFx.make_slow_dial(self, 0.75)


func center() -> Vector3:
	return _model.global_position


func face() -> Vector3:
	return _model.global_basis.z.normalized()


func set_open(on: bool) -> void:
	if broken:
		on = false
	if on == open:
		return
	open = on
	collision_layer = BossRig.GHOST if on else 0


## 다시 채워서 되살린다 (마지막 단계의 발목)
func restore(new_hp: int) -> void:
	broken = false
	max_hp = new_hp
	hp = new_hp
	_model.visible = true


func shatter() -> void:
	broken = true
	set_open(false)
	var p := center()
	UltFx.use(null)
	UltFx.shatter(boss.get_parent(), "javelin", p, face(), 1.8)
	SkillFx.flash_light(boss.get_parent(), p, Color(1.0, 0.6, 0.25), 5.0, 9.0, 0.5)
	Audio.play("ult_shatter", p, 3.0, 0.8)
	Audio.play("guard_break", p, 2.0, 0.7)
	_model.visible = id == "heart"


func take_hit(info: Dictionary, dir: Vector3, attacker: Node3D = null) -> String:
	return boss.seal_hit(self, info, dir, attacker) if open else "none"


func take_grab(info: Dictionary, attacker: Node3D) -> String:
	if not open:
		return "none"
	boss.seal_hit(self, {"damage": info.damage, "react": "stagger", "move": "grab"}, face() * -1.0, attacker)
	return "thrown"


func can_be_swapped() -> bool:
	return false


func flash() -> void:
	_flash = 1.0


func follow() -> void:
	global_position = _model.global_position - Vector3.UP * AIM_UP


func _process(delta: float) -> void:
	_t += delta
	skills.tick(delta)
	_flash = maxf(_flash - delta * 5.0, 0.0)
	_show = move_toward(_show, 1.0 if open else 0.0, delta * 3.0)
	var beat := 0.5 + 0.5 * sin(_t * (9.0 if hp < max_hp * 0.4 else 5.0))
	_gem_mat.emission_energy_multiplier = 0.25 + _show * (0.9 + beat * 0.9) + _flash * 6.0
	_gem_mat.albedo_color = Color(0.35, 0.26, 0.22).lerp(Color(1.0, 0.36, 0.22) if id == "heart" else Color(1.0, 0.60, 0.20), _show).lerp(Color.WHITE, _flash)
	_gem.scale = Vector3.ONE * (0.85 + 0.15 * _show + 0.05 * beat * _show + 0.2 * _flash)
	SkillFx.animate_mark(_mark_fx, open and skills.is_marked(), _t, AIM_UP + 0.9)
	SkillFx.set_slow_dial(_slow_dial, open and skills.time_mult() < 1.0, _t)
