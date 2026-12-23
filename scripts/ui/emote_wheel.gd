class_name EmoteWheel
extends Control
## 감정 표현 원형 메뉴: C 를 누르고 있는 동안 화면 가운데에 뜬다. 마우스를 움직인 쪽 칸이 밝아지고, 떼면 그걸 한다.
## 고르기는 EmoteKit 이 하고 여기서는 그리기만 한다 (열려 있을 때만 다시 그린다).

const R_IN := 82.0
const R_OUT := 232.0
const GAP := 5.0
const INK := UiStyle.INK_LINE

var kit: EmoteKit
var _show := 0.0        # 0~1 펼쳐진 정도
var _hot := {}           # 표현 → 밝아진 정도 (0~1)
var _pick := ""


func _init() -> void:
	name = "EmoteWheel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 5
	visible = false


func _process(delta: float) -> void:
	var on := kit != null and kit.open
	if not on and not visible:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	_show = move_toward(_show, 1.0 if on else 0.0, real * (9.0 if on else 12.0))
	visible = _show > 0.0
	if on:
		_pick = kit.picked()
	for id in Emote.ORDER:
		_hot[id] = move_toward(float(_hot.get(id, 0.0)), 1.0 if id == _pick else 0.0, real * 12.0)
	queue_redraw()


func _sector(c: Vector2, a: float, half: float, r0: float, r1: float) -> PackedVector2Array:
	# 칸 사이 틈이 안쪽·바깥쪽에서 같은 너비가 되게 각도를 따로 줄인다
	var pts := PackedVector2Array()
	var h1 := half - GAP * 0.5 / r1
	var h0 := half - GAP * 0.5 / r0
	for i in 13:
		pts.append(c + Vector2.from_angle(a - h1 + h1 * 2.0 * i / 12.0) * r1)
	for i in 9:
		pts.append(c + Vector2.from_angle(a + h0 - h0 * 2.0 * i / 8.0) * r0)
	return pts


func _draw() -> void:
	if kit == null:
		return
	var c := size * 0.5
	var k := 1.0 - pow(1.0 - _show, 3.0)
	var z := lerpf(0.86, 1.0, k)
	draw_set_transform(c, 0.0, Vector2.ONE * z)
	var n := Emote.ORDER.size()
	var half := PI / n
	var full_ok := kit.can_full()
	draw_circle(Vector2.ZERO, R_OUT + 7.0, Color(INK, 0.55 * k), true, -1.0, true)
	for i in n:
		var id: String = Emote.ORDER[i]
		var hot: float = _hot.get(id, 0.0)
		var a := -PI * 0.5 + TAU * i / n
		var ok := full_ok or not Emote.is_full(id)
		var out := R_OUT + 12.0 * hot
		var body := _sector(Vector2.ZERO, a, half, R_IN, out)
		var accent := UiStyle.GOLD if ok else Color(0.6, 0.64, 0.75)
		draw_colored_polygon(body, Color(UiStyle.NAVY_DEEP.lerp(UiStyle.NAVY, hot), (0.7 + 0.22 * hot) * k))
		# 바깥 색 띠
		draw_colored_polygon(_sector(Vector2.ZERO, a, half, out - lerpf(4.0, 10.0, hot), out), Color(accent, lerpf(0.4, 1.0, hot) * k))
		var mid := Vector2.from_angle(a) * (lerpf(R_IN, R_OUT, 0.54) + 6.0 * hot)
		var col := Color.WHITE.lerp(accent, hot)
		col.a = (1.0 if ok else 0.42) * k
		draw_icon(self, id, mid + Vector2(0, -13), 23.0 + 3.0 * hot, col)
		_text(str(Emote.LIST[id].name), mid + Vector2(0, 33), 19, col)
	# 가운데: 고른 것이 하는 말
	draw_circle(Vector2.ZERO, R_IN - 7.0, Color(UiStyle.NAVY_DEEP, 0.9 * k), true, -1.0, true)
	draw_arc(Vector2.ZERO, R_IN - 7.0, 0, TAU, 64, Color(UiStyle.GOLD, 0.55 * k), 2.0, true)
	if _pick == "":
		_text("감정 표현", Vector2(0, -2), 21, Color(UiStyle.TEXT, k))
		_text("마우스로 고르기", Vector2(0, 21), 14, Color(UiStyle.TEXT_DIM, k))
	elif Emote.is_full(_pick) and not full_ok:
		_text("멈춰 서서", Vector2(0, -2), 19, Color(1.0, 0.75, 0.55, k))
		_text("할 수 있어요", Vector2(0, 21), 14, Color(UiStyle.TEXT_DIM, k))
	else:
		var line := str(Emote.LIST[_pick].line)
		_text(line, Vector2(0, -2), 24 if line.length() < 6 else 17, Color(UiStyle.GOLD, k))
		_text("%s 떼기" % GameSettings.key_label("emote"), Vector2(0, 21), 14, Color(UiStyle.TEXT_DIM, k))
	# 마우스가 간 쪽
	if kit.aim.length() > 6.0:
		var d := kit.aim.normalized()
		var tip := d * (R_IN - 1.0)
		var s := d.orthogonal() * 9.0
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 12.0 + s, tip - d * 12.0 - s]), Color(UiStyle.GOLD, k))
	draw_set_transform(Vector2.ZERO)


func _text(t: String, at: Vector2, fs: int, col: Color) -> void:
	var f := UiStyle.body(800)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w * 0.5, fs * 0.36)
	draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(INK, col.a))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## 표현 그림. c 가운데, r 반지름
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color) -> void:
	var w := r * 0.17
	var at := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * r
	var line := func(pts: Array, width: float) -> void:
		var v := PackedVector2Array()
		for q in pts:
			v.append(at.call(q[0], q[1]))
		ci.draw_polyline(v, col, width, true)
		ci.draw_circle(v[0], width * 0.5, col, true, -1.0, true)
		ci.draw_circle(v[v.size() - 1], width * 0.5, col, true, -1.0, true)
	match id:
		"wave":
			# 쫙 편 손과 흔드는 선
			ci.draw_circle(at.call(0.0, 0.34), r * 0.38, col, true, -1.0, true)
			for f in [[-0.27, 0.2, -0.42, -0.5], [-0.1, 0.1, -0.14, -0.72], [0.1, 0.1, 0.14, -0.7], [0.27, 0.2, 0.38, -0.46]]:
				line.call([[f[0], f[1]], [f[2], f[3]]], r * 0.19)
			line.call([[-0.28, 0.42], [-0.66, 0.08]], r * 0.19)
			ci.draw_arc(at.call(0.0, 0.1), r * 1.0, -0.62, -0.12, 10, col, w * 0.7, true)
			ci.draw_arc(at.call(0.0, 0.1), r * 1.0, PI + 0.12, PI + 0.62, 10, col, w * 0.7, true)
		"thumb":
			line.call([[-0.06, 0.05], [0.12, -0.78]], r * 0.3)
			for i in 4:
				line.call([[-0.1, 0.0 + i * 0.24], [0.56 - i * 0.05, 0.0 + i * 0.24]], r * 0.23)
			ci.draw_colored_polygon(PackedVector2Array([at.call(-0.32, -0.06), at.call(0.12, -0.1), at.call(0.12, 0.8), at.call(-0.32, 0.76)]), col)
			ci.draw_colored_polygon(PackedVector2Array([at.call(-0.72, -0.08), at.call(-0.44, -0.08), at.call(-0.44, 0.82), at.call(-0.72, 0.82)]), col)
		"point":
			line.call([[-0.15, -0.2], [0.82, -0.2]], r * 0.24)
			for i in 3:
				line.call([[-0.1, 0.06 + i * 0.22], [0.28 - i * 0.05, 0.06 + i * 0.22]], r * 0.22)
			line.call([[-0.3, -0.22], [0.12, -0.52]], r * 0.22)
			ci.draw_colored_polygon(PackedVector2Array([at.call(-0.5, -0.3), at.call(0.0, -0.32), at.call(0.0, 0.6), at.call(-0.5, 0.52)]), col)
			ci.draw_colored_polygon(PackedVector2Array([at.call(-0.86, -0.3), at.call(-0.62, -0.3), at.call(-0.62, 0.56), at.call(-0.86, 0.56)]), col)
		"bow":
			# 허리 숙인 사람
			ci.draw_circle(at.call(0.56, -0.26), r * 0.24, col, true, -1.0, true)
			line.call([[0.22, -0.34], [-0.3, -0.42], [-0.42, -0.1], [-0.38, 0.86]], r * 0.27)
			line.call([[0.1, -0.24], [0.2, 0.22], [-0.06, 0.3]], w)
		"victory":
			# 두 팔 든 사람과 별
			ci.draw_circle(at.call(0.0, -0.32), r * 0.22, col, true, -1.0, true)
			line.call([[-0.66, -0.66], [-0.34, 0.0], [0.34, 0.0], [0.66, -0.66]], w * 1.2)
			ci.draw_colored_polygon(PackedVector2Array([at.call(-0.26, -0.02), at.call(0.26, -0.02), at.call(0.18, 0.44), at.call(-0.18, 0.44)]), col)
			line.call([[-0.1, 0.4], [-0.3, 0.92]], w * 1.2)
			line.call([[0.1, 0.4], [0.3, 0.92]], w * 1.2)
			var star := PackedVector2Array()
			for i in 10:
				star.append((at.call(0.0, -0.82) as Vector2) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * r * (0.24 if i % 2 == 0 else 0.1))
			ci.draw_colored_polygon(star, col)
		"laugh":
			ci.draw_arc(c, r * 0.8, 0, TAU, 40, col, w, true)
			line.call([[-0.46, -0.14], [-0.28, -0.32], [-0.1, -0.14]], w * 0.9)
			line.call([[0.1, -0.14], [0.28, -0.32], [0.46, -0.14]], w * 0.9)
			var mouth := PackedVector2Array()
			for i in 13:
				mouth.append((at.call(0.0, 0.12) as Vector2) + Vector2.from_angle(PI * i / 12.0) * r * 0.46)
			ci.draw_colored_polygon(mouth, col)
		"taunt":
			# 손바닥을 위로, 까딱이는 손가락
			line.call([[-0.86, 0.42], [-0.3, 0.42]], r * 0.34)
			line.call([[-0.3, 0.42], [0.26, 0.5]], r * 0.34)
			line.call([[0.26, 0.5], [0.62, 0.34], [0.56, -0.06]], r * 0.21)
			line.call([[-0.24, 0.3], [-0.06, -0.02]], r * 0.21)
			ci.draw_arc(at.call(0.2, -0.02), r * 0.66, -2.6, -0.7, 16, col, w * 0.8, true)
			var tip: Vector2 = (at.call(0.2, -0.02) as Vector2) + Vector2.from_angle(-2.6) * r * 0.66
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.24, -0.06) * r, tip + Vector2(0.2, -0.14) * r, tip + Vector2(-0.06, 0.28) * r]), col)
		"cheer":
			# 치켜든 칼과 빛
			ci.draw_colored_polygon(PackedVector2Array([at.call(0.0, -0.98), at.call(0.13, -0.74), at.call(0.11, 0.32), at.call(-0.11, 0.32), at.call(-0.13, -0.74)]), col)
			line.call([[-0.34, 0.38], [0.34, 0.38]], w * 1.1)
			line.call([[0.0, 0.42], [0.0, 0.9]], w * 1.2)
			for s in [-1.0, 1.0]:
				line.call([[0.34 * s, -0.62], [0.62 * s, -0.8]], w * 0.8)
				line.call([[0.38 * s, -0.3], [0.74 * s, -0.32]], w * 0.8)
				line.call([[0.34 * s, 0.0], [0.6 * s, 0.12]], w * 0.8)
