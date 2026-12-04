class_name DamageNumber
## 맞은 자리 위로 떠올랐다 사라지는 피해 숫자 (허수아비, 표적, 연습 상대).
## 센 공격(휘청·넘어뜨림)은 크고 노랗게, 보통은 하얗게.


static func spawn(parent: Node, pos: Vector3, damage: int, heavy := false, tint := Color(0, 0, 0, 0)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var label := Label3D.new()
	label.text = str(damage)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96 if heavy else 72
	label.outline_size = 18
	label.pixel_size = 0.003
	label.modulate = tint if tint.a > 0.0 else (Color(1.0, 0.85, 0.3) if heavy else Color(1, 1, 1))
	label.outline_modulate = Color(0.15, 0.05, 0.0)
	parent.add_child(label)
	label.global_position = pos + Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.1, 0.1))
	var y := label.position.y
	var tw := label.create_tween().set_parallel(true)
	tw.tween_property(label, "position:y", y + 0.7, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(label.queue_free)


## 숫자 글자를 크기별로 미리 그려 둔다 (글자를 처음 만들 때 멈칫한다)
static func warmup(parent: Node, pos: Vector3) -> void:
	for size in [72, 96]:
		var label := Label3D.new()
		label.text = "0123456789"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = size
		label.outline_size = 18
		label.pixel_size = 0.0005
		parent.add_child(label)
		label.global_position = pos
		parent.get_tree().create_timer(0.3, false).timeout.connect(label.queue_free)
