class_name SquadStrip
extends Control
## 1대2 · 1대3 화면 표시 (scripts/combat/squad_director.gd 와 짝).
##  - 위 가운데 큰 체력 막대 아래에 상대마다 작은 카드: 옷 색 점, 무기, 체력 막대.
##    공격 차례인 상대는 붉은 테두리와 '공격', 쓰러진 상대는 흐리게.
##  - 공격 차례인 상대가 화면 밖(옆, 뒤)에 있으면 화면 가장자리에 붉은 화살표로 어디서 오는지 알려 준다.
##    휘두르려고 준비하면 화살표가 빠르게 깜빡인다.

const CARD := Vector2(176, 40)
const GAP := 10.0
const TOP := 152.0   # 경기장 소식(다음 붕괴 몇 초) 줄 아래

var members: Array = []
var squad: SquadDirector
var focus: Duelist
var camera: Camera3D
var _font: Font
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = UiStyle.body(700)


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.05)
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if members.is_empty():
		return
	var n := members.size()
	var total := n * CARD.x + (n - 1) * GAP
	var x0 := size.x * 0.5 - total * 0.5
	for i in n:
		var d: Duelist = members[i]
		if not is_instance_valid(d):
			continue
		_draw_card(Rect2(Vector2(x0 + i * (CARD.x + GAP), TOP), CARD), d)
	_draw_arrow()


func _draw_card(r: Rect2, d: Duelist) -> void:
	var holder := squad != null and squad.holder == d and not d.dead
	var a := 0.35 if d.dead else 1.0
	draw_rect(r, Color(0.06, 0.08, 0.14, 0.62 * a))
	if holder:
		var pulse := 0.75 + 0.25 * sin(_t * 8.0)
		draw_rect(r.grow(1.5), Color(1.0, 0.38, 0.28, pulse), false, 2.5)
	elif d == focus and not d.dead:
		draw_rect(r.grow(1.0), Color(1, 1, 1, 0.55), false, 1.5)
	# 옷 색 점 (경기장에서 누구인지 알아보게)
	draw_circle(r.position + Vector2(14, 14), 6.0, Color(d.build.accent(), a))
	var label := Weapons.display_name(d.weapon)
	if d.dead:
		label += "  ·  쓰러짐"
	elif holder:
		label += "  ·  공격"
	draw_string(_font, r.position + Vector2(26, 19), label, HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 30, 14,
			Color(1.0, 0.72, 0.62, a) if holder else Color(1, 1, 1, 0.9 * a))
	# 체력 막대
	var bar := Rect2(r.position + Vector2(8, 27), Vector2(CARD.x - 16, 7))
	draw_rect(bar, Color(1, 1, 1, 0.12 * a))
	var k := clampf(float(d.hp) / maxf(float(d.max_hp), 1.0), 0.0, 1.0)
	if k > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color(UiStyle.FOE, a))


## 공격 차례인 상대가 화면 밖이면 그쪽 가장자리에 화살표
func _draw_arrow() -> void:
	if squad == null or camera == null or not is_instance_valid(camera):
		return
	var d := squad.holder
	if d == null or not is_instance_valid(d) or d.dead or squad.alive().size() <= 1:
		return
	_arrow_to(d)


func _arrow_to(d: Duelist) -> void:
	var p := d.global_position + Vector3.UP * 1.2
	var vp := size
	var behind := camera.is_position_behind(p)
	var sp := camera.unproject_position(p)
	var margin := 70.0
	if not behind and sp.x > margin and sp.x < vp.x - margin and sp.y > margin and sp.y < vp.y - margin:
		return   # 화면 안에 보인다
	var c := vp * 0.5
	# 카메라 기준 방향 (뒤에 있으면 좌우가 뒤집히지 않게 직접 계산)
	var local := camera.global_transform.affine_inverse() * p
	var dir := Vector2(local.x, -local.y)
	if local.z > 0.0 and dir.length() < 0.01:
		dir = Vector2(0, 1)
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	# 화면 가장자리 타원 위의 자리
	var rx := vp.x * 0.5 - margin
	var ry := vp.y * 0.5 - margin
	var at := c + Vector2(dir.x * rx, dir.y * ry)
	var winding := d.state == "windup"
	var blink := 0.6 + 0.4 * sin(_t * (18.0 if winding else 6.0))
	var col := Color(1.0, 0.3 if winding else 0.42, 0.25, blink)
	var s := 26.0 if winding else 20.0
	var side := Vector2(-dir.y, dir.x)
	var tip := at + dir * s
	draw_colored_polygon(PackedVector2Array([tip, at - dir * s * 0.4 + side * s * 0.8, at - dir * s * 0.4 - side * s * 0.8]), col)
	draw_circle(at - dir * s * 1.1, 5.0, Color(d.build.accent(), blink))
