class_name BossParty
extends TeamStrip
## 함께 하는 보스전 화면 표시: 내 체력 위에 친구 카드들, 머리 위 이름표.
## 쓰러진 친구에게는 벽 너머로도 보이는 '일으키기' 고리가 뜨고, 곁에 서 있으면 차오른다.

var link: BossMatch


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(link):
		return
	camera = cam
	var boss := link.fight.boss
	for i in members.size():
		var d: Duelist = members[i]
		if not is_instance_valid(d) or link.left_seats.has(d.seat):
			continue
		var r := Rect2(Vector2(44, size.y - 172 - i * (CARD.y + 8)), CARD)
		_team_card(r, d, ALLY)
		if boss.active and boss.target == d and not d.dead:
			draw_rect(r.grow(1.5), Color(1.0, 0.38, 0.28, 0.75 + 0.25 * sin(_t * 8.0)), false, 2.5)
		if d.dead:
			_draw_save(d)
		else:
			mate = d   # 우리 편 모양의 이름표로 그린다
			_draw_tag(d)
	if me and me.dead and link.started and not link.game.round_over:
		var left := int(ceilf(BossMatch.ALONE - float(link.down_for.get(me.seat, 0.0))))
		_ring(Vector2(size.x * 0.5, size.y * 0.62), 34.0, float(link.saving.get(me.seat, 0.0)))
		_line("일어나는 중!" if link.helpers(me) > 0 else "친구를 기다리는 중  ·  %d초 뒤 혼자 일어나요" % maxi(left, 0), Vector2(size.x * 0.5, size.y * 0.62 + 64), 18)


func _draw_save(d: Duelist) -> void:
	var p := d.global_position + Vector3.UP * 0.9
	if camera.is_position_behind(p):
		return
	var at := camera.unproject_position(p) * (size / get_viewport_rect().size)
	_ring(at, 22.0, float(link.saving.get(d.seat, 0.0)))
	var far := camera.global_position.distance_to(p)
	_line("%s 일으키기" % title_of(d) + ("" if far < BossMatch.SAVE_R + 0.6 else "  %dm" % roundi(far)), at + Vector2(0, 44), 16)


func _ring(at: Vector2, r: float, k: float) -> void:
	draw_circle(at, r + 3.0, Color(0.04, 0.06, 0.12, 0.6))
	draw_arc(at, r, 0.0, TAU, 40, Color(1, 1, 1, 0.3), 5.0, true)
	if k > 0.01:
		draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * k, 40, Color(0.55, 1.0, 0.7), 6.0, true)
	var c := Color(0.55, 1.0, 0.7, 0.7 + 0.3 * sin(_t * 6.0))
	draw_rect(Rect2(at - Vector2(3, 10), Vector2(6, 20)), c)
	draw_rect(Rect2(at - Vector2(10, 3), Vector2(20, 6)), c)


func _line(text: String, at: Vector2, px: int) -> void:
	var p := at - Vector2(_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0)
	draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.02, 0.03, 0.08, 0.8))
	draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
