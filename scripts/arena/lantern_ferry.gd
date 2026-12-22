class_name LanternFerry
extends AnimatableBody3D
## 하늘 등불 발판·열기구 발판 (TempleMotion 이 만든다). 멈추는 자리(stops)를 차례로 돌며, 자리마다 잠깐 멈추고
## 사이는 부드럽게 (천천히 떠나 천천히 닿게) 살짝 위로 휘며 날아간다. 위에 선 몸은 엔진이 함께 옮긴다 (sync_to_physics).

const RADIUS := 1.3
const THICK := 0.25
const SPEED := 2.2           # 옮겨 가는 빠르기 (m/s, 평균)
const ARC := 0.6             # 옮겨 가는 길이 위로 휘는 높이

var stops: Array = []        # [{"at": Vector3 (발판 윗면 가운데), "wait": 초}]
var phase := 0.0
var _legs: Array = []        # [시작 시각, 끝 시각, 출발 자리, 도착 자리, 멈춤 끝 시각]
var _period := 1.0
var _visual: Node3D


## look: "temple" (D 설산 사원 등불 발판), "balloon" (협곡 훈련장 열기구 발판), 그 밖은 간단한 나무판
func setup(st: Array, ph: float, M: Dictionary, look: String) -> void:
	stops = st
	phase = ph
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	set_meta("no_climb", true)
	set_meta("no_grapple", true)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = RADIUS
	sh.height = THICK
	col.shape = sh
	col.position.y = -THICK * 0.5
	add_child(col)
	_visual = Node3D.new()
	add_child(_visual)
	if look == "temple":
		TempleKit.put(_visual, "lantern_deck", M, Transform3D.IDENTITY)
	elif look == "balloon":
		CanyonKit.put(_visual, "balloon_deck", M, Transform3D.IDENTITY)
	else:
		LowPoly.part(_visual, LowPoly.cyl(RADIUS, RADIUS, THICK, 8), M.wood_dark, Vector3(0, -THICK * 0.5, 0))
		LowPoly.part(_visual, LowPoly.cyl(0.45, 0.4, 0.6, 8), M.glow, Vector3(0, -0.6, 0))
	LowPoly.merge_static(_visual)
	# 시간표: 멈춤 → 옮겨 감 → 멈춤 ...
	var t := 0.0
	for i in stops.size():
		var a: Vector3 = stops[i].at
		var b: Vector3 = stops[(i + 1) % stops.size()].at
		var wait := float(stops[i].get("wait", 1.5))
		var move := maxf(2.0, a.distance_to(b) / SPEED)
		_legs.append([t + wait, t + wait + move, a, b, t])
		t += wait + move
	_period = t
	at_time(0.0)


## 가장 낮게 내려앉는 자리 (AI 가 피할 곳)
func lowest() -> Vector3:
	var best: Vector3 = stops[0].at
	for s in stops:
		if (s.at as Vector3).y < best.y:
			best = s.at
	return best


## 시각 t 의 발판 윗면 가운데 자리
func spot(t: float) -> Vector3:
	var u := fposmod(t + phase * _period, _period)
	for leg in _legs:
		if u < float(leg[0]):
			return leg[2]
		if u < float(leg[1]):
			var k := (u - float(leg[0])) / (float(leg[1]) - float(leg[0]))
			var e := k * k * (3.0 - 2.0 * k)
			return (leg[2] as Vector3).lerp(leg[3], e) + Vector3.UP * ARC * sin(PI * e)
	return _legs[0][2]


func at_time(t: float) -> void:
	transform = Transform3D(Basis(Vector3.UP, t * 0.15), spot(t))
