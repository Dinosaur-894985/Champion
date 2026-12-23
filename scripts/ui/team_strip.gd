class_name TeamStrip
extends SquadStrip
## 2대2 화면 표시.
##  - 위 가운데: 상대 둘의 카드 (이름, 무기, 체력). 내 체력 위: 우리 편 카드
##  - 머리 위 이름표: 우리 편은 파란색이고 벽 너머로도 보인다. 상대는 붉은색이고 눈에 보일 때만 (투명해지면 안 보인다)
##  - 나를 노리고 휘두르는 상대가 화면 밖에 있으면 붉은 화살표 (SquadStrip 과 같은 것)

const ALLY := Color(0.42, 0.78, 1.0)
const TAG_RANGE := 40.0         # 상대 이름표가 보이는 거리

var mate: Duelist
var conquest: Conquest         # 점령전이면 쓰러진 사람 카드에 다시 나올 때까지 남은 초
var top := TOP
var me: Player


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or members.is_empty():
		return
	camera = cam
	var total := members.size() * CARD.x + (members.size() - 1) * GAP
	var x0 := size.x * 0.5 - total * 0.5
	for i in members.size():
		var d: Duelist = members[i]
		if is_instance_valid(d):
			_team_card(Rect2(Vector2(x0 + i * (CARD.x + GAP), top), CARD), d, UiStyle.FOE)
	if is_instance_valid(mate):
		_team_card(Rect2(Vector2(44, size.y - 172), CARD), mate, ALLY)
	for d in members + [mate]:
		if is_instance_valid(d) and not d.dead:
			_draw_tag(d)
	var threat := _threat()
	if threat:
		_draw_arrow(threat)


static func title_of(d: Duelist) -> String:
	return str(d.get_meta("title", d.build.name))


## 이름이 칸보다 길면 뒤를 줄인다
func _fit(text: String, width: float, fs: int) -> String:
	var t := text
	while t.length() > 1 and _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		t = t.left(-1)
	return t if t == text else t.left(-1) + "…"


func _team_card(r: Rect2, d: Duelist, col: Color) -> void:
	var a := 0.4 if d.dead else 1.0
	draw_rect(r, Color(0.06, 0.08, 0.14, 0.66 * a))
	draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(col, a))
	if d == focus and not d.dead:
		draw_rect(r.grow(1.0), Color(1, 1, 1, 0.55), false, 1.5)
	var wait := conquest.down_left(d.seat) if conquest else -1.0
	var fallen := "%d초" % int(ceilf(wait)) if wait >= 0.0 else "쓰러짐"
	var side := fallen if d.dead else ("" if title_of(d).begins_with("AI ") else Weapons.display_name(d.weapon))
	var sw := _font.get_string_size(side, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(_font, r.position + Vector2(12, 19), _fit(title_of(d), CARD.x - 26 - sw, 14), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95 * a))
	draw_string(_font, r.position + Vector2(CARD.x - 8 - sw, 19), side, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.65))
	_bar(Rect2(r.position + Vector2(12, 27), Vector2(CARD.x - 20, 7)), d, Color(col, a))


func _bar(bar: Rect2, d: Duelist, col: Color) -> void:
	draw_rect(bar, Color(1, 1, 1, 0.14 * col.a))
	var k := clampf(float(d.hp) / maxf(float(d.max_hp), 1.0), 0.0, 1.0)
	if k > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), col)


## 머리 위 이름표
func _draw_tag(d: Duelist) -> void:
	var p := d.global_position + Vector3.UP * 2.25
	if camera.is_position_behind(p):
		return
	var dist := camera.global_position.distance_to(p)
	var ally := d == mate
	if not ally and (dist > TAG_RANGE or d.skills.cloaked() or not _in_sight(d)):
		return
	var at := camera.unproject_position(p)
	var fs := int(clampf(20.0 - dist * 0.25, 13.0, 18.0))
	var text := title_of(d)
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col := ALLY if ally else Color(1.0, 0.55, 0.48)
	var pos := at + Vector2(-w * 0.5, -8)
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.02, 0.03, 0.08, 0.75))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if ally:
		_bar(Rect2(at + Vector2(-32, -3), Vector2(64, 5)), d, ALLY)


func _in_sight(d: Duelist) -> bool:
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, d.global_position + Vector3.UP * 1.4, 1)
	return camera.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 나를 노리고 휘두르려는 상대
func _threat() -> Duelist:
	if not is_instance_valid(me) or me.dead:
		return null
	for d in members:
		if is_instance_valid(d) and not d.dead and d.target == me and d.state == "windup" and d.global_position.distance_to(me.global_position) < 12.0:
			return d
	return null
