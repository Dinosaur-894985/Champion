class_name BossGhost
extends Fighter
## 함께 하는 보스전: 친구가 노리고 있는 곳. 친구 몸(NetDuelist)은 늘 '상대'를 보고 휘두르고 던지게 되어 있어서,
## 거상의 약점 자리에 보이지도 부딪히지도 않는 이 표적을 세워 준다.


func _init() -> void:
	collision_layer = 0
	collision_mask = 0
	build = CharacterBuild.new()
	build.skills = []
	skills = SkillKit.new(self, build)


func take_hit(_info: Dictionary, _dir: Vector3, _attacker: Node3D = null) -> String:
	return "hit"


func can_be_swapped() -> bool:
	return false
