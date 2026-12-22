class_name Zipline
extends Node3D
## 짚라인: 높은 곳(a)과 낮은 곳(b)을 잇는 줄. 양쪽 어느 방향으로도 탄다.
## - 양 끝: 끝 아래에 서서 잡기 키(F)를 누르면 매달려 반대쪽 끝으로 간다.
## - 중간: 공중에서 줄에 손이 닿으면 저절로 잡고, 바라보는 방향(줄 위 앞뒤 중 가까운 쪽)으로 이어 간다.
## 방향 s: +1 = a→b (내려감), -1 = b→a (올라감).
## 타는 쪽(플레이어/AI)이 매달리기와 내리기를 직접 처리하고, 여기서는 줄의 모양과 위치 계산만 한다.

const SPEED := 13.0          # 미끄러지는 빠르기 (m/초)
const HANG := 2.05           # 줄에서 발까지 거리
const GRAB_DIST := 1.0       # 손(발 위 HANG 높이)이 줄에서 이만큼 가까우면 잡는다
const UP_SPEED := 0.85       # 올라갈 때는 조금 느리게 (줄을 당겨 오르는 느낌)
const END_REACH := 2.0       # 끝에서 F 로 탈 때: 끝 바로 아래 선 자리에서 이만큼 안 (옆으로)
const END_HEIGHT := 1.4      # 〃 높이 차이
const END_LEFT := 1.6        # 가는 쪽 끝까지 이만큼(m)도 안 남았으면 중간에서 잡지 않는다

var id := ""
var a := Vector3.ZERO        # 높은 쪽 끝
var b := Vector3.ZERO        # 낮은 쪽 끝
var alive := true
var rider_count := 0


func setup(zip_id: String, from: Vector3, to: Vector3, mats: Dictionary) -> void:
	id = zip_id
	a = from
	b = to
	# 줄, 양 끝 기둥, 줄에 매단 것: 배치마다 모양이 다르다 (ArenaDeco)
	ArenaDeco.zipline(self, a, b, HANG, mats)
	LowPoly.merge_children(self)


func length() -> float:
	return a.distance_to(b)


func dir() -> Vector3:
	return (b - a).normalized()


## 방향 s 로 타고 갈 때 앞쪽
func dir_s(s: int) -> Vector3:
	return dir() * float(s)


## 방향 s 로 탈 때 1초에 줄 위 위치(0~1)가 바뀌는 양
func step(s: int, delta: float) -> float:
	var sp := SPEED if s > 0 else SPEED * UP_SPEED
	return sp * delta / length() * float(s)


## 끝까지 다 갔나
func at_end(t: float, s: int) -> bool:
	return t >= 1.0 if s > 0 else t <= 0.0


## 바라보는 방향 look 에 더 가까운 줄 방향 (+1 / -1)
func side_for(look: Vector3) -> int:
	var d := dir()
	return 1 if Vector2(d.x, d.z).dot(Vector2(look.x, look.z)) >= 0.0 else -1

func closest_t(p: Vector3) -> float:
	var ab := b - a
	return clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)


func point(t: float) -> Vector3:
	return a.lerp(b, t)


## 발 위치 feet 의 손이 줄에 닿나. 닿으면 줄 위 위치(0~1), 아니면 -1.
## s 로 가려는 쪽 끝이 너무 가까우면(곧 끝나 버리면) 잡지 않는다.
func grab_t(feet: Vector3, s: int = 1) -> float:
	if not alive:
		return -1.0
	var hands := feet + Vector3.UP * HANG
	var t := closest_t(hands)
	var left := (1.0 - t if s > 0 else t) * length()
	if left < END_LEFT:
		return -1.0
	if point(t).distance_to(hands) <= GRAB_DIST:
		return t
	return -1.0


## 끝 아래에 서 있나 (F 로 타기). 서 있으면 [줄 위 위치, 방향], 아니면 []
func end_near(feet: Vector3) -> Array:
	if not alive:
		return []
	for e in [[0.0, 1], [1.0, -1]]:
		var f := feet_at(e[0])
		var flat := Vector2(f.x - feet.x, f.z - feet.z).length()
		if flat <= END_REACH and absf(f.y - feet.y) <= END_HEIGHT:
			return e
	return []


## 줄 위 위치 t 에 매달린 몸의 발 위치
func feet_at(t: float) -> Vector3:
	return point(t) + Vector3.DOWN * HANG


func remove() -> void:
	alive = false
	var tw := create_tween()
	tw.tween_property(self, "position:y", -40.0, 2.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	# 지우지 않고 숨기기만 한다: 경기장과 AI 가 번호로 이 줄을 기억하고 있어서
	# 지워 버리면 사라진 줄을 부르다 게임이 멈춘다 (alive 가 false 면 아무도 쓰지 않는다)
	tw.tween_callback(hide)
