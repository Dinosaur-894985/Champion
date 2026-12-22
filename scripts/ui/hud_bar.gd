class_name HudBar
extends Control
## 싸울 때 보이는 비스듬한 막대 (체력, 기력, 필살기).
## 그림체(캐릭터 셀 명암 + 남색 먹선)에 맞춰: 먹선 테두리 + 두 단 명암(밝은 윗면, 짙은 아랫면) + 윗줄 반짝임.
## - 맞으면 줄어든 만큼 크림색 조각이 잠깐 남았다가 따라 줄어든다 (얼마나 맞았는지 한눈에)
## - segment 마다 먹선 금이 있어 칸 수로 읽을 수 있다
## - mirror 면 오른쪽에서 왼쪽으로 줄어든다 (상대 막대)
## 그리는 것은 모두 다각형 몇 개라 가볍다.

@export var value := 100.0
@export var max_value := 100.0
var color := UiStyle.ME
var segment := 0.0        # 0 이면 금 없음
var mirror := false
var skew := 0.35          # 막대 높이 대비 기울기
var glow := 0.0           # 0~1: 밝게 빛남 (필살기 준비)
var warn := 0.0           # 0~1: 붉게 깜빡임 (체력 낮음)
var outline := 2.5        # 먹선 두께 (0 이면 없음)

var _ghost := 100.0       # 크림색 조각이 남은 곳
var _ghost_wait := 0.0
var _shown := 100.0       # 부드럽게 따라가는 값
var _hit := 0.0           # 맞은 순간 막대가 하얗게 번쩍 (1 → 0)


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
		if value - v >= max_value * 0.02:
			_hit = 1.0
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
	_hit = maxf(_hit - real * 5.0, 0.0)
	queue_redraw()


## 0~1 사이 비율 구간을 비스듬한 판으로. top/bottom: 위아래 범위 (0~1, 막대 높이 대비)
## grow: 바깥으로 넓히는 픽셀 (먹선 테두리용)
func _quad(a: float, b: float, col: Color, top := 0.0, bottom := 1.0, grow := 0.0) -> void:
	var w := size.x
	var h := size.y
	var k := h * skew
	var y0 := top * h - grow
	var y1 := bottom * h + grow
	var pts := PackedVector2Array()
	if not mirror:
		# 위쪽이 오른쪽으로 기운 판: 위 가장자리 k..w, 높이 y 에서 k*y/h 만큼 왼쪽
		var xa := lerpf(k, w, a) - grow
		var xb := lerpf(k, w, b) + grow
		pts = PackedVector2Array([Vector2(xa - k * y0 / h, y0), Vector2(xb - k * y0 / h, y0),
				Vector2(xb - k * y1 / h, y1), Vector2(xa - k * y1 / h, y1)])
	else:
		# 거울: 오른쪽에서 시작, 위쪽이 왼쪽으로 기움
		var xa := lerpf(w - k, 0.0, a) + grow
		var xb := lerpf(w - k, 0.0, b) - grow
		pts = PackedVector2Array([Vector2(xa + k * y0 / h, y0), Vector2(xb + k * y0 / h, y0),
				Vector2(xb + k * y1 / h, y1), Vector2(xa + k * y1 / h, y1)])
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var r := clampf(_shown / max_value, 0.0, 1.0)
	var g := clampf(_ghost / max_value, 0.0, 1.0)
	var inset := 0.14 if size.y >= 14.0 else 0.0
	var lo := inset
	var hi := 1.0 - inset
	# 바탕: 먹선 테두리 + 어두운 남색 판
	if outline > 0.0:
		_quad(0.0, 1.0, UiStyle.INK_LINE, 0.0, 1.0, outline)
	_quad(0.0, 1.0, Color(UiStyle.NAVY_DEEP.darkened(0.2), 0.88))

	if g > r:
		_quad(r, g, Color(1.0, 0.93, 0.80, 0.92), lo, hi)
	if r > 0.0:
		var c := color
		if warn > 0.0:
			c = c.lerp(UiStyle.FOE.lightened(0.1), warn)
		if glow > 0.0:
			c = c.lerp(Color(1.0, 0.95, 0.75), glow * 0.5)
		if _hit > 0.0:
			c = c.lerp(Color.WHITE, _hit * 0.7)
		# 셀 명암: 밝은 윗면 + 짙은 아랫면 (경계가 또렷한 두 단)
		_quad(0.0, r, c, lo, hi)
		_quad(0.0, r, c.darkened(0.28), lerpf(lo, hi, 0.62), hi)
		# 윗줄 반짝임
		if size.y >= 14.0:
			_quad(0.0, r, Color(1, 1, 1, 0.45 + glow * 0.3), lo, lerpf(lo, hi, 0.16))
		# 차오른 끝: 밝은 세로 날
		if r < 0.999 and size.y >= 14.0:
			_quad(maxf(r - 0.006, 0.0), r, Color(1, 1, 1, 0.7), lo, hi)
	if segment > 0.0 and max_value > segment:
		var n := int(ceilf(max_value / segment))
		for i in range(1, n):
			var t := float(i) * segment / max_value
			_quad(t - 0.0035, t + 0.0035, Color(UiStyle.INK_LINE, 0.85), lo, hi)
