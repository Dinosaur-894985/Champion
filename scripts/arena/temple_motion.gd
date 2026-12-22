class_name TempleMotion
extends Node3D
## D 설산 사원을 더 역동적으로 만드는 움직이는 장치 (원래 떠 있는 디딤돌·제단·짚라인·얼음 연못은 그대로 두고 새 길을 더한다).
## - 하늘 등불 발판 둘 (북동·남서): 큰 종이 등을 매단 팔각 나무 발판이 땅 가까이 (윗면 1.15m) 내려앉았다가
##   하늘 제단 옆 (5.25m) → 본전 지붕 옆 (3m) 을 거쳐 다시 내려온다. 자리마다 잠깐 멈춘다.
##   땅에서 뛰어올라 타면 디딤돌을 돌지 않고 제단으로, 제단에서 본전 지붕으로 건너간다. 위에서 내려찍기도 된다.
##   발판은 AnimatableBody3D 라 위에 선 몸을 엔진이 함께 옮긴다 (SkyFerry 와 같음). 갈고리는 걸리지 않는다.
## 시간은 경기 시작부터 잰다: 두 사람이 같은 때 시작하면 온라인에서도 같은 자리에 있다.
## 배치 표(Arena.LAYOUTS d)의 "lanterns" 로 정한다. 겉모습은 블렌더 조각(TempleKit).
## 협곡 훈련장(PracticeLayout.BALLOONS)도 같은 장치를 열기구 발판 모양(CanyonKit)으로 쓴다.

var arena: Arena
var lanterns: Array = []     # LanternFerry
var _t := 0.0


static func build(a: Arena) -> TempleMotion:
	var lay: Dictionary = a._lay
	if lay.get("lanterns", []).is_empty():
		return null
	var tm := TempleMotion.new()
	tm.name = "TempleMotion"
	tm.arena = a
	a.add_child(tm)
	var M: Dictionary = a._mats
	var look := "temple" if TempleKit.ok(M) else ("balloon" if CanyonKit.ok(M) else "")
	for l in lay.lanterns:
		var lf := LanternFerry.new()
		tm.add_child(lf)
		lf.setup(l.stops, float(l.get("phase", 0.0)), M, look)
		tm.lanterns.append(lf)
		# 땅 가까이 내려앉는 자리: AI 는 길찾기에서 피한다 (내려오는 발판에 밀리지 않게)
		var low: Vector3 = lf.lowest()
		a._obstacles.append(Rect2(Vector2(low.x, low.z) - Vector2.ONE * 1.6, Vector2.ONE * 3.2))
	return tm


func set_fighters(_list: Array) -> void:
	pass


func _physics_process(delta: float) -> void:
	_t += delta
	for l in lanterns:
		(l as LanternFerry).at_time(_t)
