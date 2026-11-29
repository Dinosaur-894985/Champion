class_name HudBar
extends Control
## 싸울 때 보이는 비스듬한 막대 (체력, 기력, 필살기).
## - 맞으면 줄어든 만큼 흰 조각이 잠깐 남았다가 따라 줄어든다 (얼마나 맞았는지 한눈에)
## - segment 마다 가는 금이 있어 칸 수로 읽을 수 있다
## - mirror 면 오른쪽에서 왼쪽으로 줄어든다 (상대 막대)

@export var value := 100.0
@export var max_value := 100.0
var color := UiStyle.ME
var segment := 0.0        # 0 이면 금 없음
var mirror := false
var skew := 0.35          # 막대 높이 대비 기울기
var glow := 0.0           # 0~1: 밝게 빛남 (필살기 준비)
var warn := 0.0           # 0~1: 붉게 깜빡임 (체력 낮음)

var _ghost := 100.0       # 흰 조각이 남은 곳
var _ghost_wait := 0.0
var _shown := 100.0       # 부드럽게 따라가는 값


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value_now(v: float, m: float) -> void:
	max_value = maxf(m, 1.0)
	value = v
	_shown = v
	_ghost = v
	queue_redraw()


func set_value(v: float, m: float) -> void:
	max_value = maxf(m, 1.0)
	if v < value:
		_ghost = maxf(_ghost, _shown)
		_ghost_wait = 0.45
	value = v


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	_shown = move_toward(_shown, value, max_value * real * (4.0 if value < _shown else 1.5))
	if _ghost_wait > 0.0:
		_ghost_wait -= real
	else:
		_ghost = move_toward(_ghost, _shown, max_value * real * 0.9)
	_ghost = maxf(_ghost, _shown)
	queue_redraw()


## 0~1 사이 비율 구간을 비스듬한 판으로. y0~y1: 위아래 범위 (0~1, 막대 높이 대비)
func _quad(a: float, b: float, col: Color, top := 0.0, bottom := 1.0) -> void:
	var w := size.x
	var h := size.y
	var k := h * skew
	var y0 := top * h
	var y1 := bottom * h
	var pts := PackedVector2Array()
	if not mirror:
		# 위쪽이 오른쪽으로 기운 판: 위 가장자리 k..w, 높이 y 에서 k*y/h 만큼 왼쪽
		var xa := lerpf(k, w, a)
		var xb := lerpf(k, w, b)
		pts = PackedVector2Array([Vector2(xa - k * y0 / h, y0), Vector2(xb - k * y0 / h, y0),
				Vector2(xb - k * y1 / h, y1), Vector2(xa - k * y1 / h, y1)])
	else:
		# 거울: 오른쪽에서 시작, 위쪽이 왼쪽으로 기움
		var xa := lerpf(w - k, 0.0, a)
		var xb := lerpf(w - k, 0.0, b)
		pts = PackedVector2Array([Vector2(xa + k * y0 / h, y0), Vector2(xb + k * y0 / h, y0),
				Vector2(xb + k * y1 / h, y1), Vector2(xa + k * y1 / h, y1)])
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var r := clampf(_shown / max_value, 0.0, 1.0)
	var g := clampf(_ghost / max_value, 0.0, 1.0)
	# 바탕: 어두운 판 + 얇은 테두리 느낌
	_quad(0.0, 1.0, Color(0.02, 0.03, 0.08, 0.62))

	if g > r:
		_quad(r, g, Color(1, 1, 1, 0.85), 0.12, 0.88)
	if r > 0.0:
		var c := color
		if warn > 0.0:
			c = c.lerp(Color(1.0, 0.25, 0.2), warn)
		if glow > 0.0:
			c = c.lerp(Color(1.0, 0.95, 0.75), glow * 0.5)
		_quad(0.0, r, c, 0.12, 0.88)
		# 위쪽은 조금 밝게, 아래쪽은 조금 어둡게 → 볼록한 느낌
		_quad(0.0, r, Color(1, 1, 1, 0.22 + glow * 0.25), 0.12, 0.42)
		_quad(0.0, r, Color(0, 0, 0, 0.16), 0.7, 0.88)
	if segment > 0.0 and max_value > segment:
		var n := int(ceilf(max_value / segment))
		for i in range(1, n):
			var t := float(i) * segment / max_value
			_quad(t - 0.003, t + 0.003, Color(0.02, 0.03, 0.08, 0.6), 0.12, 0.88)
