class_name SkillSwap
extends RefCounted
## 자리 바꾸기: 나와 상대의 위치를 맞바꾼다. 둘 다 반대로 돌아서서 서로를 계속 마주 본다 (배경만 뒤집힌다).
## 상대가 하던 공격은 끊긴다. 대시로 피하는 순간, 되감는 중, 필살기 중에는 바뀌지 않는다.
## 온라인: 끌려오는 쪽 컴퓨터가 바뀔 수 있는지 정하고, 답을 받은 뒤 쓴 쪽이 움직인다 (NetMatch / TeamMatch "swr").

const COLOR := Color(1.0, 0.42, 0.82)
const COLOR2 := Color(0.45, 0.85, 1.0)


## who 가 노리는 b 까지 벽이 없나
static func sees(who: Node3D, b: Node3D) -> bool:
	return UltKit.clear(who, who.global_position + Vector3.UP * 1.4, b.global_position + Vector3.UP * 1.1)


## 같은 컴퓨터의 두 몸을 바로 바꾼다. 바뀌었으면 true
static func swap(a: Fighter, b: Node3D) -> bool:
	if not can_move(b):
		return false
	var pa := a.global_position
	var pb := b.global_position
	a.swap_to(pb, b)
	b.call("swap_to", pa, a)
	fx(a.get_parent(), pa, pb)
	return true


static func can_move(b: Node3D) -> bool:
	return b != null and is_instance_valid(b) and b.has_method("swap_to") and (not b.has_method("can_be_swapped") or b.call("can_be_swapped"))


## 두 자리에 갈라진 빛 고리와 빛기둥, 사이를 잇는 두 가닥 빛
static func fx(world: Node, pa: Vector3, pb: Vector3) -> void:
	for p in [[pa, COLOR], [pb, COLOR2]]:
		var at: Vector3 = p[0]
		var c: Color = p[1]
		SkillFx.sigil(world, at, c, 1.5, 0.6, 0)
		SkillFx.pillar(world, at, c, 2.8, 0.6, 0.4)
		SkillFx.ring(world, at + Vector3.UP * 1.0, c, 1.5, 0.35)
		Fx.sparks(world, at + Vector3.UP, Vector3.UP, 22, c)
		Audio.play("swap", at + Vector3.UP)
	var side := (pb - pa).cross(Vector3.UP).normalized() * 0.3
	SkillFx.beam(world, pa + Vector3.UP * 1.3 + side, pb + Vector3.UP * 1.3 + side, COLOR, 0.09, 0.4)
	SkillFx.beam(world, pb + Vector3.UP * 0.8 - side, pa + Vector3.UP * 0.8 - side, COLOR2, 0.09, 0.4)
	SkillFx.flash_light(world, (pa + pb) * 0.5 + Vector3.UP * 1.5, COLOR, 2.5, 7.0, 0.3)
