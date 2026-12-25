class_name BossBar
extends Control
## 보스전 화면 표시 (규칙은 BossFight, Colossus).
##  - 위 가운데: 거상 이름, 단계 눈금이 있는 긴 체력 막대, 휘청임 막대, 봉인 마름모
##  - 그 아래 한 줄: 거상이 지금 하려는 일 ("낮게 쓴다! 뛰어라!")
##  - 열려 있는 약점마다 마름모 표시 (화면 밖이면 가장자리에)

const TOP := 58.0
const BAR := Vector2(720, 20)
const GLOW := Color(1.0, 0.66, 0.26)

var boss: Boss
var camera: Camera3D
var goal := ""                   # 지금 할 일 (작은 글)
var _hp := 1.0
var _trail := 1.0
var _say := ""
var _say_c := Color.WHITE
var _say_t := 0.0
var _show := 0.0
var _t := 0.0
var _font: Font
var _big: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = UiStyle.body(700)
	_big = UiStyle.display()


func say(text: String, color: Color, sec := 1.9) -> void:
	_say = text
	_say_c = color
	_say_t = sec


func _process(delta: float) -> void:
	if not is_instance_valid(boss):
		return
	_t += delta
	_say_t = maxf(_say_t - delta, 0.0)
	_hp = float(boss.hp) / float(boss.max_hp)
	_trail = maxf(move_toward(_trail, _hp, delta * 0.12), _hp)
	_show = move_toward(_show, 1.0 if boss.active or boss.dead else 0.0, delta * 1.6)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(boss) or _show <= 0.0:
		return
	var a := _show
	var mid := size.x * 0.5
	var w := minf(BAR.x, size.x * 0.56) * (0.4 + 0.6 * ease(_show, 0.3))
	var x := mid - w * 0.5
	_text(BossBook.of(boss.kind).title, Vector2(mid, TOP - 14), 26, Color(1, 1, 1, a), _big)
	# 체력: 비스듬한 판 (게임의 다른 막대와 같은 기울기)
	_slab(Rect2(x - 4, TOP - 4, w + 8, BAR.y + 8), Color(UiStyle.INK_LINE, 0.9 * a))
	_slab(Rect2(x, TOP, w, BAR.y), Color(0.22, 0.14, 0.16, 0.9 * a))
	if _trail > 0.002:
		_slab(Rect2(x, TOP, w * _trail, BAR.y), Color(1.0, 0.86, 0.6, 0.8 * a))
	if _hp > 0.002:
		_slab(Rect2(x, TOP, w * _hp, BAR.y), Color(UiStyle.FOE.lerp(GLOW, 0.35), a))
		_slab(Rect2(x, TOP, w * _hp, BAR.y * 0.4), Color(1, 1, 1, 0.16 * a))
	for g in [boss.gates[1], boss.gates[2]]:
		_slab(Rect2(x + w * float(g) - 1.5, TOP - 5, 3, BAR.y + 10), Color(1, 1, 1, 0.9 * a))
	# 휘청임: 다 차면 무릎 꿇는다
	var py := TOP + BAR.y + 8
	_slab(Rect2(x, py, w, 6), Color(UiStyle.INK_LINE, 0.75 * a))
	var full: float = 1.0 if boss.state == "down" else boss.poise / Boss.POISE
	if full > 0.01:
		var pc := Color(0.6, 0.92, 1.0) if boss.state != "down" else Color(1, 1, 1).lerp(GLOW, 0.5 + 0.5 * sin(_t * 12.0))
		_slab(Rect2(x, py, w * full, 6), Color(pc, a))
	if goal != "":
		_text(goal, Vector2(mid, py + 30), 17, Color(1, 1, 1, 0.85 * a), _font)
	if boss.net and boss.active and boss.target is Fighter:
		var me: bool = boss.target is Player
		var who := "나" if me else str(boss.target.get_meta("title", "친구"))
		var tc := Color(1.0, 0.45, 0.35, (0.7 + 0.3 * sin(_t * 9.0)) * a) if me else Color(1, 1, 1, 0.7 * a)
		_text("노리는 사람: " + who, Vector2(x + w - 70, TOP - 14), 17, tc, _font)
	if _say_t > 0.0:
		_text(_say, Vector2(mid, py + 68), 28, Color(_say_c, minf(_say_t / 0.3, 1.0) * a), _big)
	if boss.active:
		for s in boss.open_seals():
			_marker(s)


func _slab(r: Rect2, c: Color) -> void:
	var k := r.size.y * 0.35
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(r.size.x + k, 0),
			r.position + Vector2(r.size.x, r.size.y), r.position + Vector2(0, r.size.y)]), c)


func _text(t: String, at: Vector2, px: int, c: Color, f: Font) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w * 0.5, 0)
	draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(UiStyle.INK_LINE, c.a))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)


## 약점 표시: 가까우면 옅게 (봉인 자체가 보이니까), 멀거나 화면 밖이면 또렷하게
func _marker(s: BossSeal) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var p := s.center()
	var view := get_viewport_rect().size
	var k := size / view
	if absf(camera.to_local(p).z) < 0.05:
		p -= camera.global_basis.z * 0.1   # 눈과 꼭 같은 깊이면 화면 자리를 셀 수 없다
	var behind := camera.is_position_behind(p)
	var at := camera.unproject_position(p) * k
	var m := 70.0
	var edge := Rect2(m, m + 90.0, size.x - m * 2.0, size.y - m * 2.0 - 190.0)
	var out := behind or not edge.has_point(at)
	if out:
		var dir := at - size * 0.5
		if behind:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2.DOWN
		dir = dir.normalized()
		var r := minf(absf(edge.size.x * 0.5 / dir.x) if absf(dir.x) > 0.001 else INF, absf(edge.size.y * 0.5 / dir.y) if absf(dir.y) > 0.001 else INF)
		at = edge.get_center() + dir * r
	var d := camera.global_position.distance_to(p)
	var a := (0.55 if out else clampf((d - 2.5) / 6.0, 0.25, 0.95)) * _show
	var r2 := (11.0 if out else 13.0) + 2.0 * sin(_t * 6.0)
	var hot := s.id in ["heart", "nape"]
	var c := Color(1.0, 0.42, 0.30) if hot else GLOW
	for q in [[r2 + 4.0, Color(UiStyle.INK_LINE, a)], [r2, Color(c, a)], [r2 * 0.45, Color(1, 1, 1, a)]]:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -q[0]), at + Vector2(q[0], 0), at + Vector2(0, q[0]), at + Vector2(-q[0], 0)]), q[1])
	if s.max_hp > 0:
		# 봉인에 남은 힘
		var bw := 44.0
		draw_rect(Rect2(at.x - bw * 0.5 - 1, at.y + r2 + 7, bw + 2, 6), Color(UiStyle.INK_LINE, a))
		draw_rect(Rect2(at.x - bw * 0.5, at.y + r2 + 8, bw * float(s.hp) / float(s.max_hp), 4), Color(c, a))
