class_name HammerTwist
extends Node
## 망치 머리 돌리기: 때리는 면(모델 +X)이 휘두르는 쪽을 보게 자루 축으로 돌린다.
## - 서 있기·막기·찌르기: 왼쪽 (몸 가운데 쪽)
## - 왼→오 휘두르기(slash1): 준비부터 오른쪽, 오→왼(slash2): 왼쪽, 내려찍기·위에서 내려치기: 앞(내리치는 면)
## 준비 동작 동안 손목을 돌리듯 돌아간다. 보이는 모양만 돌린다 (판정·자루 길이는 그대로).
## Weapons._use_model 이 망치 모델에 붙인다. 1인칭(Player)과 3인칭(Duelist) 모두 지금 동작 이름을 읽는다.

const TURN_RATE := 14.0       # 돌아가는 빠르기
## 동작 → 면이 볼 쪽 (몸 기준). 없으면 서 있기 (왼쪽)
const FACE := {"slash1": Vector3.RIGHT, "slash2": Vector3.LEFT, "slash3": Vector3.FORWARD,
		"overhead": Vector3.FORWARD, "heavy": Vector3.FORWARD, "plunge": Vector3.FORWARD}
const REST := Vector3.LEFT

var model: Node3D             # 돌릴 모델 (Weapons 의 "Model")
var root: Node3D              # 무기 기준점 (자루 축 = Y)
var _body: Node3D


func _ready() -> void:
	# 되감기 연출(LooseWeapon)이 무기를 통째로 복사하면 이 노드도 복사되는데, 그때는 model/root 가 비어 있다
	if root == null or model == null:
		set_process(false)
		return
	var n := root.get_parent()
	while n != null and not (n is CharacterBody3D):
		n = n.get_parent()
	_body = n as Node3D


## 지금 하는 동작 이름 (없으면 "")
func _current_move() -> String:
	if _body is Player:
		var p := _body as Player
		return p._move if p._attack_phase != "" else ""
	if _body is Duelist:
		var d := _body as Duelist
		return d._attack if d.sm.state in ["windup", "strike", "recover", "plunge"] else ""
	return ""


func _process(delta: float) -> void:
	if model == null or root == null or not root.is_inside_tree() or delta <= 0.0:
		return
	var local_dir: Vector3 = FACE.get(_current_move(), REST)
	var bb: Basis = _body.global_basis.orthonormalized() if _body else Basis.IDENTITY
	var want := bb * local_dir
	var rb := root.global_basis.orthonormalized()
	var ax := rb.y
	# 원하는 방향을 자루에 수직인 면에 눕혀, 자루 축(Y) 둘레 각도로
	var flat := want - ax * want.dot(ax)
	if flat.length_squared() < 0.04:
		return   # 자루가 그 방향으로 누워 있으면 그대로 둔다
	var local := rb.inverse() * flat
	var ang := atan2(-local.z, local.x)
	model.rotation.y = lerp_angle(model.rotation.y, ang, 1.0 - exp(-TURN_RATE * delta))
