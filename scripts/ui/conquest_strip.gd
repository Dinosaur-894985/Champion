class_name ConquestStrip
extends Control
## 점령전 화면 표시 (규칙은 Conquest).
##  - 위 가운데: 우리 팀 / 상대 팀이 지킨 시간 막대, 그 사이 마름모(지금 주인, 차지하는 정도)와 상태 한 줄
##  - 자리 밖에 있으면 자리가 어디인지 마름모 표시와 거리 (화면 밖이면 가장자리에)
##  - 쓰러졌을 때: 다시 나올 때까지 남은 초

const TOP := 176.0
const BAR := Vector2(214, 18)
const GAP := 34.0               # 가운데 마름모 자리

var rule: Conquest
var _font: Font
var _big: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = UiStyle.body(700)
	_big = UiStyle.display()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(rule):
		return
	var me := rule.my_team()
	var mid := Vector2(size.x * 0.5, TOP)
	_time_bar(mid, me, true)
	_time_bar(mid, 1 - me, false)
	_badge(mid, 21.0)
	_text(state_text(), mid + Vector2(0, 42), 16, _state_color(), _font)
	_marker()
	var left := rule.down_left(rule.game.player.seat)
	if left >= 0.0 and not rule.game.round_over:
		_text("%d초 뒤 다시 나가요" % int(ceilf(left)), Vector2(size.x * 0.5, size.y - 196), 30, Color.WHITE, _big)


func _color(t: int) -> Color:
	return CaptureZone.NEUTRAL if t < 0 else (UiStyle.ME if t == rule.my_team() else UiStyle.FOE)


func state_text() -> String:
	var me := rule.my_team()
	if rule.contested():
		return "다투는 중"
	if rule.cap > 0.0 and rule.cap_team >= 0 and rule.inside[rule.cap_team] > 0:
		return "차지하는 중" if rule.cap_team == me else "상대가 차지하는 중!"
	if rule.time > Conquest.LIMIT - 30.0 and rule.time < Conquest.LIMIT:
		return "남은 시간 %d초" % int(ceilf(Conquest.LIMIT - rule.time))
	if rule.holder < 0:
		return "%s 차지하기" % rule.zone_name if rule.time < 12.0 else "빈 자리"
	return "우리가 지키는 중" if rule.holder == me else "상대가 지키는 중"


func _state_color() -> Color:
	if rule.contested():
		return UiStyle.GOLD
	if rule.cap > 0.0 and rule.cap_team >= 0:
		return _color(rule.cap_team).lightened(0.25)
	return Color(1, 1, 1, 0.92)


## 지킨 시간 막대: 바깥에서 가운데로 찬다. 끝에 초
func _time_bar(mid: Vector2, t: int, left: bool) -> void:
	var s := -1.0 if left else 1.0
	var col := _color(t)
	var x0 := mid.x + s * (GAP + BAR.x)     # 바깥 끝
	var x1 := mid.x + s * GAP
	var y := mid.y - BAR.y * 0.5
	var k := clampf(rule.score[t] / Conquest.need, 0.0, 1.0)
	_slab(x0 - s * -3.0, x1 + s * -3.0, y - 3.0, BAR.y + 6.0, UiStyle.INK_LINE)
	_slab(x0, x1, y, BAR.y, Color(UiStyle.NAVY_DEEP, 0.9))
	if k > 0.004:
		_slab(x0, lerpf(x0, x1, k), y, BAR.y, col)
		_slab(x0, lerpf(x0, x1, k), y + BAR.y * 0.65, BAR.y * 0.35, Color(0, 0, 0, 0.16))
	var text := str(int(rule.score[t]))
	var fs := 26
	var w := _big.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(x0 + (-12.0 - w if left else 12.0), mid.y + 9.0)
	draw_string_outline(_big, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, UiStyle.INK_LINE)
	draw_string(_big, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.25) if rule.holder == t else Color.WHITE)


## 다른 HUD 판처럼 비스듬한 조각
func _slab(xa: float, xb: float, y: float, h: float, col: Color) -> void:
	if absf(xa - xb) < 0.5:
		return
	var l := minf(xa, xb)
	var r := maxf(xa, xb)
	var k := h * UiStyle.SKEW
	draw_colored_polygon(PackedVector2Array([Vector2(l + k, y), Vector2(r + k, y), Vector2(r - k, y + h), Vector2(l - k, y + h)]), col)


func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


## 마름모: 바탕은 주인 색, 차지하는 팀 색이 아래에서 차오른다
func _badge(c: Vector2, r: float, alpha := 1.0) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012) if rule.contested() else 0.0
	_diamond(c, r + 4.0 + pulse * 2.0, Color(UiStyle.GOLD if rule.contested() else UiStyle.INK_LINE, alpha))
	_diamond(c, r, Color(_color(rule.holder), alpha) if rule.holder >= 0 else Color(UiStyle.NAVY, alpha))
	if rule.cap > 0.01 and rule.cap_team >= 0:
		var y := c.y + r - 2.0 * r * rule.cap      # 이 높이까지 찬다
		var half := r - absf(y - c.y)
		var pts := PackedVector2Array([Vector2(c.x, c.y + r)])
		if y < c.y:
			pts.append_array([Vector2(c.x + r, c.y), Vector2(c.x + half, y), Vector2(c.x - half, y), Vector2(c.x - r, c.y)])
		else:
			pts.append_array([Vector2(c.x + half, y), Vector2(c.x - half, y)])
		draw_colored_polygon(pts, Color(_color(rule.cap_team), alpha))
	_diamond(c, r * 0.32, Color(1, 1, 1, 0.92 * alpha))


func _text(t: String, c: Vector2, fs: int, col: Color, f: Font) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := c + Vector2(-w * 0.5, fs * 0.36)
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(UiStyle.INK_LINE, 0.9))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## 자리 밖에 있을 때: 자리 위의 표시. 화면 밖이면 가장자리로
func _marker() -> void:
	var p := rule.game.player
	var cam := get_viewport().get_camera_3d()
	if cam == null or p.dead or rule.game.round_over or rule.contains(p.global_position):
		return
	var world := Vector3(0, 2.7, 0)
	var local := cam.global_transform.affine_inverse() * world
	var at := cam.unproject_position(world) if local.z < -0.1 else Vector2.ZERO
	var box := Rect2(Vector2(70, 250), size - Vector2(140, 450))
	if local.z > -0.1 or not box.has_point(at):
		var c := box.get_center()
		var dir := Vector2(local.x, -local.y)
		if local.z > 0.0:
			dir.y = maxf(dir.y, absf(dir.x) * 0.3 + 0.1)   # 뒤에 있으면 아래쪽으로
		dir = dir.normalized()
		var k := minf(box.size.x * 0.5 / maxf(absf(dir.x), 0.001), box.size.y * 0.5 / maxf(absf(dir.y), 0.001))
		at = c + dir * k
	_badge(at, 13.0, 0.9)
	_text("%dm" % roundi(Vector2(p.global_position.x, p.global_position.z).length()), at + Vector2(0, 28), 14, Color.WHITE, _font)
