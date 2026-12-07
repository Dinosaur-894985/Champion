class_name TimeField
extends Node3D
## 시간 감속 구역 (2026-12-07). 시전한 자리에 둥근 막과 바닥 시계가 duration 동안 남는다.
##   - 쓰는 순간: 퍼지는 파동이 reach 안의 모든 상대(결투사·허수아비·대련 상대)를 duration 동안 느리게 한다.
##   - 남아 있는 동안: 막 안으로 들어온 상대도 느려진다 (나갈 때까지 + TAIL 초).
## live = false 면 보이기만 한다 (온라인 상대 화면: 느려짐은 각자 컴퓨터가 건다).
## 상대 고르기는 UltKit.foes (AI 는 자기 상대 하나, 플레이어는 둘레 모두).

const TAIL := 0.6
const CHECK_EVERY := 0.1

var by: Node3D
var radius := 7.0
var duration := 3.0
var slow := 0.42
var live := true
var _t := 0.0
var _check := 0.0
var _dome: MeshInstance3D
var _dial: MeshInstance3D
var _mote_t := 0.0


## 구역을 세우고, 쓰는 순간의 파동으로 reach 안의 상대를 느리게 한다. 걸린 상대 수를 돌려준다.
static func cast(world: Node, who: Node3D, pos: Vector3, reach: float, area: float, t: float, amt: float, is_live := true) -> int:
	var f := TimeField.new()
	f.by = who
	f.radius = area
	f.duration = t
	f.slow = amt
	f.live = is_live
	world.add_child(f)
	f.global_position = pos
	var n := 0
	if is_live:
		for b in UltKit.foes(who, reach):
			if _slow_body(b, amt, t):
				n += 1
	SkillFx.wave(world, pos + Vector3.UP, SkillFx.C_SLOW, reach * 0.7, 0.55)
	SkillFx.ring(world, pos + Vector3.UP * 0.1, SkillFx.C_SLOW, area, 0.5)
	SkillFx.flash_light(world, pos + Vector3.UP * 1.5, SkillFx.C_SLOW, 2.5, area, 0.4)
	return n


static func _slow_body(b: Node, amt: float, t: float) -> bool:
	var k = b.get("skills")
	if not (k is SkillKit):
		return false
	(k as SkillKit).apply_slow(amt, t, "time")
	return true


func _ready() -> void:
	_dome = SkillFx.make_dome(self, SkillFx.C_SLOW, radius)
	_dome.scale = Vector3(1.0, 0.62, 1.0)   # 납작한 반구처럼 (바닥 아래 반은 묻힌다)
	var m := _dome.material_override as ShaderMaterial
	m.set_shader_parameter("flow", -0.2)
	m.set_shader_parameter("density", 1.4)
	m.set_shader_parameter("base", 0.2)   # 막 안(시전자 1인칭)에서도 푸른 막이 보이게
	_dial = SkillFx.make_dial(self, global_position, radius)
	(_dial.material_override as ShaderMaterial).set_shader_parameter("tint", SkillFx.C_SLOW)
	(_dial.material_override as ShaderMaterial).set_shader_parameter("tint2", Color(0.85, 0.95, 1.0))


func _process(delta: float) -> void:
	_t += delta
	var left := duration - _t
	# 펼쳐지고(0.25초) 머물다가 끝 0.4초에 사라진다
	var grow := clampf(_t / 0.25, 0.0, 1.0)
	var fade := clampf(left / 0.4, 0.0, 1.0)
	_dome.scale = Vector3(1.0, 0.62, 1.0) * lerpf(0.3, 1.0, ease(grow, 0.4))
	SkillFx.set_dome(_dome, 0.55 * fade * grow, maxf(1.0 - _t * 4.0, 0.0))
	SkillFx.set_dial(_dial, -_t * 1.4, 0.75 * fade * grow, 0.0)
	_dial.scale = Vector3.ONE * lerpf(0.4, 1.0, ease(grow, 0.4))
	# 막 안에 천천히 떠오르는 빛 알갱이 (시간이 멈춘 듯)
	_mote_t -= delta
	if _mote_t <= 0.0 and fade > 0.5:
		_mote_t = 0.18
		var a := SkillFx.rng.randf() * TAU
		var r := sqrt(SkillFx.rng.randf()) * radius * 0.9
		Fx.sparks(get_parent(), global_position + Vector3(cos(a) * r, 0.2 + SkillFx.rng.randf() * 1.6, sin(a) * r), Vector3.UP, 2, Color(0.75, 0.88, 1.0))
	if live and left > 0.0:
		_check -= delta
		if _check <= 0.0:
			_check = CHECK_EVERY
			var bodies: Array = UltKit.foes(by) if is_instance_valid(by) else []
			for b in bodies:
				var d := (b as Node3D).global_position - global_position
				d.y = 0.0
				if d.length() <= radius and absf((b as Node3D).global_position.y - global_position.y) < radius * 0.62:
					_slow_body(b, slow, TAIL)
	if left <= 0.0:
		queue_free()


## 아직 남아 있나 (점검용)
func active() -> bool:
	return _t < duration
