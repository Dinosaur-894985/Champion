class_name RewindRun
extends RefCounted
## 되감기: 지나온 길을 짧은 시간 동안 거꾸로 되짚어 간다 (플레이어와 AI 가 같이 쓴다).
## SkillKit.rewind_point() 의 기록(위치·몸 방향·체력)을 지금 → 옛날 순서로 뒤집어,
## 처음엔 천천히, 가운데서 빠르게, 끝에서 다시 천천히 감는다 (테이프를 되감는 느낌).
## 체력도 감는 동안 조금씩 차오른다 (잃은 체력의 heal 비율만큼).
## 몸을 실제로 옮기는 것은 부르는 쪽 (Player / Duelist) 이 pos() 로.

var pts: Array = []     # 지금 → 옛날
var yaws: Array = []
var time := 0.7
var t := 0.0
var hp_from := 0
var hp_to := 0


static func start(pt: Dictionary, now_pos: Vector3, now_yaw: float, now_hp: int, heal: float, travel: float) -> RewindRun:
	var r := RewindRun.new()
	r.pts = (pt.path as Array).duplicate()
	r.pts.append(now_pos)
	r.pts.reverse()
	r.yaws = (pt.get("yaws", []) as Array).duplicate()
	while r.yaws.size() < r.pts.size() - 1:
		r.yaws.push_front(now_yaw)
	r.yaws.append(now_yaw)
	r.yaws.reverse()
	r.time = maxf(travel, 0.05)
	r.hp_from = now_hp
	var lost := int(pt.hp) - now_hp
	r.hp_to = now_hp + (int(ceil(float(lost) * heal)) if lost > 0 else 0)
	return r


## 시간을 흘린다. 다 감았으면 true
func advance(delta: float) -> bool:
	t += delta
	return t >= time


func progress() -> float:
	return clampf(t / time, 0.0, 1.0)


## 0~1, 가운데서 가장 빠르게
func eased() -> float:
	var k := progress()
	return k * k * (3.0 - 2.0 * k)


## 지금 감은 만큼의 자리
func pos() -> Vector3:
	return _sample(pts, eased()) as Vector3


func yaw() -> float:
	if yaws.is_empty():
		return 0.0
	var f := eased() * float(yaws.size() - 1)
	var i := mini(int(f), yaws.size() - 2) if yaws.size() > 1 else 0
	if yaws.size() == 1:
		return float(yaws[0])
	return lerp_angle(float(yaws[i]), float(yaws[i + 1]), f - float(i))


## 지금 감기는 빠르기 (잔상을 얼마나 자주 남길지)
func speed() -> float:
	var k := progress()
	return 6.0 * k * (1.0 - k)


func hp() -> int:
	return int(round(lerpf(float(hp_from), float(hp_to), eased())))


func heal_amount() -> int:
	return hp_to - hp_from


func dest() -> Vector3:
	return pts.back() if not pts.is_empty() else Vector3.ZERO


static func _sample(arr: Array, u: float) -> Variant:
	if arr.size() == 1:
		return arr[0]
	var f := clampf(u, 0.0, 1.0) * float(arr.size() - 1)
	var i := mini(int(f), arr.size() - 2)
	return (arr[i] as Vector3).lerp(arr[i + 1] as Vector3, f - float(i))
