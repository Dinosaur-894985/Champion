class_name MatchFx
extends Control
## 경기 순간 연출 (2D, HUD 맨 위):
## - versus(): 라운드 시작 전 "나 VS 상대" 판이 양쪽에서 미끄러져 들어와 부딪힘
## - count(n): 숫자 둘레 금빛 고리가 줄어들며 '퐁' (3 · 2 · 1)
## - fight(): "싸워라!" 위로 비스듬한 칼빛이 지나가며 번쩍
## - finisher(): 마지막 한 방 — 하얗게 번쩍 + 충격 고리 + 속도선 (느린 화면 동안)
## 모두 먹선(UiStyle.INK_LINE) 테두리로 HUD·캐릭터 그림체와 맞춘다.
## 움직이는 동안만 다시 그리고, 시간은 실제 시간(느린 화면과 무관)으로 잰다.

var _vs := {}          # {t0, me, foe, sub}
var _num := {}         # {t0, text}
var _fight := -10.0
var _fin := -10.0
var _lines := 0.0      # 속도선 세기 (0~1)
var _lines_target := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func versus(me: String, foe: String, sub: String) -> void:
	_vs = {"t0": _now(), "me": me, "foe": foe, "sub": sub}
	queue_redraw()


func count(text: String) -> void:
	_num = {"t0": _now(), "text": text}
	queue_redraw()


func fight() -> void:
	_num = {}
	_fight = _now()
	queue_redraw()


func finisher(won: bool) -> void:
	_fin = _now()
	_fin_won = won
	_lines_target = 1.0
	queue_redraw()


## 느린 화면이 끝나면 속도선을 거둔다
func calm() -> void:
	_lines_target = 0.0


func clear() -> void:
	_vs = {}
	_num = {}
	_fight = -10.0
	_fin = -10.0
	_lines = 0.0
	_lines_target = 0.0
	queue_redraw()


var _fin_won := true
var _warm := []        # 불러오는 화면 뒤에서 미리 그려 둘 글자 (처음 그릴 때 멈칫하지 않게)


## 처음 그리는 큰 글자는 글자 모양을 만드느라 멈칫한다 → 불러오는 화면 뒤에서 한 번씩 그려 둔다
func warm(names: Array) -> void:
	_warm = names
	queue_redraw()


func _busy() -> bool:
	var t := _now()
	return not _warm.is_empty() or not _vs.is_empty() or not _num.is_empty() or t - _fight < 0.9 or t - _fin < 0.8 or _lines > 0.001 or _lines_target > 0.0


var _drawn := false


func _process(delta: float) -> void:
	if not _busy():
		if _drawn:
			_drawn = false
			queue_redraw()   # 화면이 잠깐 멈칫한 사이에 끝났어도 마지막 그림이 남지 않게 한 번 지운다
		return
	_drawn = true
	var real := delta / maxf(Engine.time_scale, 0.01)
	_lines = move_toward(_lines, _lines_target, real * (5.0 if _lines_target > _lines else 1.6))
	var t := _now()
	if not _vs.is_empty() and t - float(_vs.t0) > 1.35:
		_vs = {}
	if not _num.is_empty() and t - float(_num.t0) > 0.72:
		_num = {}
	queue_redraw()


# ---------------- 그리기 ----------------

func _skew(r: Rect2, k: float) -> PackedVector2Array:
	return HudParts.skew_poly(r, k)


func _text(f: Font, p: Vector2, s: String, fs: int, col: Color, outline: int, center := true) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := p - Vector2(w / 2.0 if center else 0.0, -fs * 0.36)
	draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, UiStyle.INK_LINE)
	draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _draw() -> void:
	var c := size / 2.0
	var t := _now()
	if not _warm.is_empty():
		var f := UiStyle.display()
		var y := 60.0
		for item in [["321", 96], ["싸워라!", 104], ["VS", 64], [" ".join(_warm), 38], ["결승 라운드 0123456789:", 26]]:
			_text(f, Vector2(c.x, y), str(item[0]), int(item[1]), Color.WHITE, 8)
			y += 110.0
	if _lines > 0.001:
		_draw_lines(c, t)
	if t - _fin < 0.8:
		_draw_finisher(c, t - _fin)
	if not _vs.is_empty():
		_draw_vs(c, t - float(_vs.t0))
	if not _num.is_empty():
		_draw_num(c + Vector2(0, -150), t - float(_num.t0))
	if t - _fight < 0.9:
		_draw_fight(c + Vector2(0, -150), t - _fight)


## 나 VS 상대: 비스듬한 두 판이 양쪽에서 들어와 가운데서 '쾅'
func _draw_vs(c: Vector2, e: float) -> void:
	var a := clampf(e / 0.12, 0.0, 1.0) * clampf((1.35 - e) / 0.25, 0.0, 1.0)
	var k := _ease_out(e / 0.32)
	var bump := maxf(0.0, 1.0 - absf(e - 0.32) / 0.1) * 10.0   # 부딪히는 순간 살짝 겹침
	var w := 430.0
	var h := 74.0
	var y := c.y - 150.0
	var lx := lerpf(-w - 80.0, c.x - w - 18.0 + bump, k)
	var rx := lerpf(size.x + 80.0, c.x + 18.0 - bump, k)
	var left := _skew(Rect2(Vector2(lx, y - h / 2.0), Vector2(w, h)), 16.0)
	var right := _skew(Rect2(Vector2(rx, y - h / 2.0), Vector2(w, h)), 16.0)
	for poly_col in [[left, UiStyle.ME], [right, UiStyle.FOE]]:
		var poly: PackedVector2Array = poly_col[0]
		var col: Color = poly_col[1]
		draw_colored_polygon(HudParts.grow_poly(poly, 4.0), Color(UiStyle.INK_LINE, a))
		draw_colored_polygon(poly, Color(UiStyle.NAVY_DEEP, 0.94 * a))
		# 색 띠 (안쪽 끝)
		var inner: Vector2 = poly[1] if col == UiStyle.ME else poly[0]
		var inner_b: Vector2 = poly[2] if col == UiStyle.ME else poly[3]
		var d := 12.0 if col == UiStyle.ME else -12.0
		draw_colored_polygon(PackedVector2Array([inner - Vector2(d, 0), inner, inner_b, inner_b - Vector2(d, 0)]), Color(col, a))
	var f := UiStyle.display()
	_text(f, Vector2(lx + w / 2.0, y), str(_vs.me), 38, Color(1, 1, 1, a), 8)
	_text(f, Vector2(rx + w / 2.0, y), str(_vs.foe), 38, Color(1, 1, 1, a), 8)
	# 가운데 VS: 부딪힌 뒤 '퐁'
	var pop := _ease_out((e - 0.28) / 0.2)
	if pop > 0.0:
		var s := 1.0 + (1.0 - pop) * 0.8
		draw_set_transform(Vector2(c.x, y) * (1.0 - s), 0.0, Vector2(s, s))
		_text(f, Vector2(c.x, y), "VS", 64, Color(UiStyle.GOLD, a * pop), 12)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 부딪힌 자리 불꽃 (선 몇 개)
		var burst := clampf(1.0 - (e - 0.32) / 0.3, 0.0, 1.0)
		if burst > 0.0:
			for i in 10:
				var ang := TAU * i / 10.0 + 0.3
				var r0 := 50.0 + (1.0 - burst) * 40.0
				var r1 := r0 + 26.0 * burst
				draw_line(Vector2(c.x, y) + Vector2.from_angle(ang) * r0, Vector2(c.x, y) + Vector2.from_angle(ang) * r1,
						Color(1.0, 0.95, 0.75, burst), 3.0, true)
	if str(_vs.sub) != "":
		_text(UiStyle.display(), Vector2(c.x, y + 72.0), str(_vs.sub), 26, Color(1, 1, 1, a * clampf((e - 0.35) / 0.2, 0.0, 1.0)), 7)


## 숫자: 금빛 고리가 줄어들며 숫자는 크게 시작해 제자리로
func _draw_num(p: Vector2, e: float) -> void:
	var k := clampf(e / 0.7, 0.0, 1.0)
	var a := clampf((0.72 - e) / 0.15, 0.0, 1.0)
	var r := 78.0
	draw_circle(p, r + 4.0, Color(UiStyle.INK_LINE, 0.55 * a))
	draw_circle(p, r, Color(UiStyle.NAVY_DEEP, 0.55 * a))
	draw_arc(p, r - 6.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - k), 48, Color(UiStyle.GOLD, a), 8.0, true)
	var s := 1.0 + 0.6 * pow(1.0 - _ease_out(e / 0.18), 2.0)
	draw_set_transform(p * (1.0 - s), 0.0, Vector2(s, s))
	_text(UiStyle.display(), p, str(_num.text), 96, Color(1, 1, 1, a), 14)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## "싸워라!": 글자 위를 비스듬한 칼빛이 지나가고, 퍼지는 고리
func _draw_fight(p: Vector2, e: float) -> void:
	var a := clampf((0.9 - e) / 0.3, 0.0, 1.0)
	var s := 1.0 + 0.5 * pow(1.0 - _ease_out(e / 0.16), 2.0)
	# 칼빛 띠 (왼쪽 아래 → 오른쪽 위)
	var sweep := _ease_out(e / 0.22)
	var dir := Vector2(1.0, -0.22).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var len := 760.0
	var head := p - dir * len * 0.5 + dir * len * sweep
	var tail := p - dir * len * 0.5 + dir * len * maxf(sweep - 0.55, 0.0)
	var wdt := 7.0 * (1.0 - clampf((e - 0.2) / 0.4, 0.0, 1.0))
	if wdt > 0.2:
		draw_colored_polygon(PackedVector2Array([tail, head + nrm * wdt, head + dir * 30.0, head - nrm * wdt]), Color(UiStyle.CORAL.lightened(0.3), 0.95))
	# 퍼지는 고리
	var ring := clampf(e / 0.5, 0.0, 1.0)
	draw_arc(p, 60.0 + ring * 220.0, 0.0, TAU, 64, Color(1.0, 0.95, 0.75, (1.0 - ring) * 0.8), 6.0 * (1.0 - ring) + 1.0, true)
	draw_set_transform(p * (1.0 - s), 0.0, Vector2(s, s))
	_text(UiStyle.display(), p, "싸워라!", 104, Color(1.0, 0.82, 0.38, a), 16)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 마지막 한 방: 번쩍 + 충격 고리 두 겹
func _draw_finisher(c: Vector2, e: float) -> void:
	var col := Color(1.0, 0.95, 0.8) if _fin_won else Color(1.0, 0.45, 0.4)
	var flash := clampf(1.0 - e / 0.18, 0.0, 1.0)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(col, flash * 0.55))
	for q in 2:
		var k := clampf((e - q * 0.08) / 0.6, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var r := 40.0 + _ease_out(k) * size.length() * 0.45
		draw_arc(c, r, 0.0, TAU, 72, Color(col, (1.0 - k) * 0.85), 14.0 * (1.0 - k) + 2.0, true)


## 속도선: 화면 가장자리에서 가운데를 향한 가는 쐐기들 (느린 화면 동안)
func _draw_lines(c: Vector2, t: float) -> void:
	var n := 44
	var far := size.length() * 0.6
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n:
		var sd := float(i) * 0.6180339
		var ang := TAU * fposmod(sd * 1.7, 1.0)
		# 선마다 조금씩 깜빡이며 길이가 바뀐다 (실제 시간으로)
		var flick := 0.5 + 0.5 * sin(t * (9.0 + fposmod(sd * 5.0, 1.0) * 7.0) + i)
		var inner := far * (0.48 + 0.22 * fposmod(sd * 3.3, 1.0) + 0.06 * flick)
		var wdt := 0.006 + 0.01 * fposmod(sd * 2.1, 1.0)
		var a := 0.22 * _lines * (0.6 + 0.4 * flick)
		var d0 := Vector2.from_angle(ang - wdt)
		var d1 := Vector2.from_angle(ang + wdt)
		var tip := c + Vector2.from_angle(ang) * inner
		pts.append_array([tip, c + d0 * far, c + d1 * far])
		var col := Color(1, 1, 1, a)
		cols.append_array([Color(col, 0.0), col, col])
	var idx := PackedInt32Array()
	idx.resize(pts.size())
	for i in pts.size():
		idx[i] = i
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
