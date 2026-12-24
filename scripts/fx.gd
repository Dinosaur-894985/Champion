class_name Fx
extends RefCounted
## 눈에 보이는 효과: 칼끼리 부딪힐 때 불꽃, 몸에 맞을 때 먼지 튀김.


## 칼과 칼이 부딪힌 자리에 불꽃을 튀긴다. amount 가 클수록 크게 번쩍인다 (HitFx.sparks)
static func sparks(world: Node, pos: Vector3, normal: Vector3 = Vector3.UP, amount: int = 26,
		color: Color = Color(1.0, 0.78, 0.35)) -> void:
	HitFx.sparks(world, pos, normal, amount, color)


## 맞은 자리에서 조각들이 튄다. 붉은색이면 몸, 다른 색이면 그 색의 벽·바닥이 부서진 것
static func impact(world: Node, pos: Vector3, dir: Vector3, color: Color, amount: int = 16) -> void:
	if color.r > 0.6 and color.g < 0.2:
		HitFx.body(world, pos, dir, amount)
	else:
		HitFx.debris(world, pos, dir, color, amount)


## 맞는 순간 멈춤(히트스톱): 아주 잠깐 시간을 거의 멈춰 '쿵' 하는 손맛을 준다.
## 무거운 무기일수록 길다 (Weapons.HITSTOP). 다른 느린 화면(쓰러질 때 등)이 시작되면 그걸 덮어쓰지 않는다.
const HITSTOP_SCALE := 0.06
static var _stop_token := 0

static func hitstop(node: Node, seconds: float) -> void:
	if seconds <= 0.0 or not node.is_inside_tree():
		return
	# 이미 더 느린 화면이면(다른 연출 중) 건드리지 않는다
	if Engine.time_scale < HITSTOP_SCALE - 0.001:
		return
	if Engine.time_scale > HITSTOP_SCALE + 0.001 and Engine.time_scale < 0.999:
		return
	_stop_token += 1
	var my := _stop_token
	Engine.time_scale = HITSTOP_SCALE
	await node.get_tree().create_timer(seconds, true, false, true).timeout
	if my == _stop_token and is_equal_approx(Engine.time_scale, HITSTOP_SCALE):
		Engine.time_scale = 1.0
