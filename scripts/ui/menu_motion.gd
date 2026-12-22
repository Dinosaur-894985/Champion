class_name MenuMotion
extends RefCounted
## 메뉴가 열릴 때의 움직임: 버튼이 하나씩 차례로 미끄러져 들어오고, 제목은 '퐁' 하고 나타난다.
## 게임이 멈춰 있어도(일시정지) 움직이도록 항상 도는 노드(host)에 트윈을 붙인다.
## 느린 시간(라운드 끝 슬로모션) 중에도 같은 빠르기로 보이게 속도를 보정한다.

const STEP := 0.035     # 버튼 사이 간격 (초)
const DUR := 0.22


static func _tween(host: Node) -> Tween:
	var tw := host.create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_speed_scale(1.0 / maxf(Engine.time_scale, 0.05))
	return tw


## 버튼 줄: 차례로 투명 → 보임 + 왼쪽에서 밀려 들어옴.
## MarginContainer(처음 화면 버튼) 는 왼쪽 여백으로, 나머지는 크기(살짝 작게 → 원래)로 움직인다.
static func buttons_in(host: Node, rows: Array, slide := 60.0) -> void:
	var tw := _tween(host)
	var i := 0
	for n in rows:
		var c := n as Control
		if c == null or c.is_queued_for_deletion():
			continue
		var delay := i * STEP
		c.modulate.a = 0.0
		tw.tween_property(c, "modulate:a", 1.0, DUR).set_delay(delay)
		var m := c as MarginContainer
		if m:
			var to := m.get_theme_constant("margin_left")
			m.add_theme_constant_override("margin_left", int(to - slide))
			# 여백 트윈은 그 버튼 자신에게 붙인다: 메뉴가 빨리 바뀌어 버튼이 지워지면 트윈도 같이 멈춘다
			# (host 에 붙이면 지워진 버튼을 붙잡은 함수가 매 프레임 오류를 낸다).
			var setter := func(v: float) -> void:
				m.add_theme_constant_override("margin_left", int(v))
			_tween(m).tween_method(setter, to - slide, float(to), DUR + 0.08).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			c.pivot_offset = c.size / 2.0 if c.size.x > 0.0 else c.custom_minimum_size / 2.0
			c.scale = Vector2(0.94, 0.94)
			tw.tween_property(c, "scale", Vector2.ONE, DUR + 0.06).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


## 제목: 조금 크게 시작해 제자리로 '퐁', 동시에 나타남
static func pop_in(host: Node, c: Control, from := 1.25, delay := 0.0) -> void:
	if c == null:
		return
	var tw := _tween(host)
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(from, from)
	c.modulate.a = 0.0
	tw.tween_property(c, "scale", Vector2.ONE, 0.28).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.16).set_delay(delay)


## 화면 전체를 살짝 어둡게 시작해 밝아지게 (메뉴 바뀔 때 부드럽게)
static func fade_in(host: Node, c: CanvasItem, dur := 0.18) -> void:
	var tw := _tween(host)
	c.modulate.a = 0.0
	tw.tween_property(c, "modulate:a", 1.0, dur)
