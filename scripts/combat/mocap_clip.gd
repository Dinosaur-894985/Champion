class_name MocapClip
extends Resource
## 믹사모(Mixamo) 동작 하나를 게임이 바로 쓸 수 있게 바꿔 둔 것 (tools/mixamo_convert.gd 가 만든다).
## 원본 FBX 는 저장소에도 게임에도 넣지 않는다 (믹사모 약관: 동작 파일만 따로 나눠 주면 안 된다).
##
## 프레임마다 뼈 SRC_BONES 의 "쉬는 자세(T 자세)에서 얼마나 돌았나"를 세계 기준 회전(사원수)으로 담는다.
## 뼈대가 달라도(믹사모 X Bot → Quaternius 몸) 같은 회전을 쉬는 자세에 곱하면 같은 동작이 된다.

## 담는 뼈 순서 (게임 몸 이름). 엉덩이, 허리, 머리, 다리, 팔
const BONES := ["pelvis", "spine_03", "Head",
		"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r",
		"upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]

@export var fps := 30.0
@export var frames := 0
@export var loop := false
## frames × BONES.size() × 4 (x, y, z, w)
@export var rot := PackedFloat32Array()
## 프레임마다 엉덩이가 쉬는 자세에서 옮겨 간 거리 (몸 키 1 기준, 앞 = +Z)
@export var root := PackedVector3Array()
## 한 바퀴(걸음 두 번)에 앞으로 나아가는 거리 (몸 키 1 기준). 걷기/달리기 빠르기 맞추기용
@export var stride := Vector3.ZERO
## 걷기 동작끼리 발을 맞추는 자리 (0~1): 왼발이 나아가는 쪽으로 가장 멀리 나간 때
@export var sync := 0.0


func length() -> float:
	return float(frames) / fps


func frame_at(t: float) -> float:
	var f := t * fps
	if loop:
		return fposmod(f, float(frames))
	return clampf(f, 0.0, float(frames - 1))


## 뼈 b 의 회전 (프레임 f 는 소수 가능: 사이를 부드럽게 잇는다)
func rot_at(f: float, b: int) -> Quaternion:
	var i0 := int(f)
	var i1 := i0 + 1
	if i1 >= frames:
		i1 = 0 if loop else frames - 1
	var a := _q(i0, b)
	var c := _q(i1, b)
	return a.slerp(c, f - float(i0))


func root_at(f: float) -> Vector3:
	var i0 := int(f)
	var i1 := mini(i0 + 1, frames - 1) if not loop else (i0 + 1) % frames
	return root[i0].lerp(root[i1], f - float(i0))


func _q(i: int, b: int) -> Quaternion:
	var o := (i * BONES.size() + b) * 4
	return Quaternion(rot[o], rot[o + 1], rot[o + 2], rot[o + 3])
