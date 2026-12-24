class_name EmoteStage
extends Node3D
## 온몸 감정 표현(승리 포즈)을 할 때, 내 화면에 내 캐릭터를 세우고 앞에서 비춘다 (평소엔 1인칭이라 내 몸이 없다).
## 마우스로 둘러볼 수 있고, 움직이거나 싸우면 EmoteKit 이 바로 끝낸다.

const DIST := 3.0

var _p: Player
var _rig: BodyRig
var _cam: Camera3D
var _hidden: Array = []
var _yaw := 0.35
var _pitch := 0.08
var _t := 0.0


static func begin(p: Player, id: String) -> EmoteStage:
	var s := EmoteStage.new()
	s.name = "EmoteStage"
	s._p = p
	p.get_parent().add_child(s)
	s.global_transform = Transform3D(Basis(Vector3.UP, p.rotation.y), p.global_position)
	s._rig = BodyRig.new()
	s._rig.build = p.build.duplicate_build()
	s._rig.weapon = p.weapon
	s.add_child(s._rig)
	s._rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
	s._rig.play_emote(id)
	for c in p.camera.get_children():
		if c is Node3D and c.visible:
			s._hidden.append(c)
			c.visible = false
	s._cam = Camera3D.new()
	s._cam.fov = 62.0
	s.add_child(s._cam)
	s._place()
	s._cam.current = true
	return s


func orbit(rel: Vector2) -> void:
	_yaw -= rel.x * Player.MOUSE_SENS * GameSettings.mouse_sens
	_pitch = clampf(_pitch + rel.y * Player.MOUSE_SENS * GameSettings.mouse_sens, -0.25, 0.9)
	_place()


func _process(delta: float) -> void:
	_t += delta
	_rig.animate(delta, Vector3.ZERO)
	_place()


func _place() -> void:
	var chest := global_position + Vector3.UP * 1.15
	var dir := (global_basis * Vector3(0, 0, -1)).rotated(Vector3.UP, _yaw)
	dir = dir.rotated(dir.cross(Vector3.UP).normalized(), _pitch)
	var want := chest + dir * DIST
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, want, 1, [_p.get_rid()]))
	_cam.global_position = want if hit.is_empty() else chest.lerp(hit.position, 0.88)
	_cam.look_at(chest)


## 1인칭으로 돌아간다 (다른 연출이 이미 화면을 가져갔으면 화면은 그대로 둔다)
func finish() -> void:
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = true
	if _cam.current and is_instance_valid(_p):
		_p.camera.current = true
	queue_free()
