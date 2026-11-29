class_name Zipline
extends Node3D
## 짚라인: 높은 곳(a)에서 낮은 곳(b)으로 이어진 줄. 공중에서 줄에 손이 닿으면 매달려 미끄러져 내려간다.
## 타는 쪽(플레이어/AI)이 매달리기와 내리기를 직접 처리하고, 여기서는 줄의 모양과 위치 계산만 한다.

const SPEED := 13.0          # 미끄러지는 빠르기 (m/초)
const HANG := 2.05           # 줄에서 발까지 거리
const GRAB_DIST := 1.0       # 손(발 위 HANG 높이)이 줄에서 이만큼 가까우면 잡는다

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


func closest_t(p: Vector3) -> float:
	var ab := b - a
	return clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)


func point(t: float) -> Vector3:
	return a.lerp(b, t)


## 발 위치 feet 의 손이 줄에 닿나. 닿으면 줄 위 위치(0~1), 아니면 -1
func grab_t(feet: Vector3) -> float:
	if not alive:
		return -1.0
	var hands := feet + Vector3.UP * HANG
	var t := closest_t(hands)
	if t > 0.93:
		return -1.0
	if point(t).distance_to(hands) <= GRAB_DIST:
		return t
	return -1.0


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
