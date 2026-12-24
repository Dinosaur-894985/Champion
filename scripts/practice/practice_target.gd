class_name PracticeTarget
extends StaticBody3D
## 연습용 표적. 칼·활·총·마법 무엇으로든 맞히면 피해 숫자가 뜨고 쓰러졌다가 다시 선다.
##   "stand"  : 기둥 위 둥근 과녁. 맞으면 뒤로 젖혀졌다가 일어선다
##   "slide"  : 레일 위를 왔다 갔다 하는 과녁 (travel 만큼, period 초에 한 번 왕복)
##   "float"  : 공중에 둥실 떠 있는 빛나는 고리 과녁. 맞으면 터졌다가 다시 생긴다
##   "button" : 맵 고르기 버튼 (에임 연습장 앞). 치면 pressed 가 울린다. 쓰러지지 않는다
## 바라보는 쪽은 노드의 +Z (rotation.y 로 돌린다).

signal hit_taken(damage: int, target: PracticeTarget)
signal pressed(id: String)

const DOWN_TIME := 2.0
const RADIUS := 0.55

var kind := "stand"
var travel := Vector3.ZERO     # slide: 가운데에서 이만큼 양쪽으로 움직인다 (부모 공간)
var period := 4.0
var id := ""                   # button: 누르면 알려 줄 이름
var caption := ""              # button: 위에 적을 글
var color := Color(0.93, 0.47, 0.22)
var height := 1.5              # 과녁 가운데 높이 (stand, slide)
## 한 번 맞고 사라지면 다시 생기지 않는다 (에임 도전에서 쓴다)
var one_shot := false

var down := false
var _face: Node3D
var _home := Vector3.ZERO
var _t := 0.0
var _flip := 0.0
var _flash := 0.0
var _flash_mat: StandardMaterial3D
var _col: CollisionShape3D
var _press_cd := 0.0
var _caption_label: Label3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if kind != "button":
		add_to_group("practice_targets")
	_home = position
	_t = randf() * period
	_build()


func _build() -> void:
	var white := LowPoly.mat(Color(0.97, 0.95, 0.90), 0.6)
	var red := LowPoly.mat(color, 0.6)
	var navy := LowPoly.mat(Color(0.20, 0.20, 0.32), 0.7)
	var gold := LowPoly.mat(Color(1.0, 0.82, 0.32), 0.45, 0.3)
	var wood := LowPoly.mat(Color(0.50, 0.34, 0.22), 0.9)
	_flash_mat = LowPoly.mat(Color(1, 1, 1, 0))
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_face = Node3D.new()
	add_child(_face)
	var shape := BoxShape3D.new()
	_col = CollisionShape3D.new()
	_col.shape = shape
	add_child(_col)
	match kind:
		"button":
			# 받침 기둥 + 둥근 버튼 판 + 글자
			LowPoly.part(self, LowPoly.box(Vector3(0.9, 1.1, 0.5)), navy, Vector3(0, 0.55, 0))
			LowPoly.part(self, LowPoly.box(Vector3(1.0, 0.1, 0.6)), gold, Vector3(0, 1.12, 0))
			_face.position = Vector3(0, 1.5, 0)
			LowPoly.part(_face, LowPoly.cyl(0.42, 0.42, 0.16, 16), red, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(_face, LowPoly.cyl(0.47, 0.47, 0.08, 16), white, Vector3(0, 0, -0.06), Vector3(90, 0, 0))
			LowPoly.part(self, LowPoly.box(Vector3(0.14, 0.5, 0.14)), navy, Vector3(0, 1.2, -0.1))
			var lab := Label3D.new()
			lab.text = caption
			lab.font_size = 64
			lab.outline_size = 14
			lab.pixel_size = 0.004
			lab.modulate = Color(1, 1, 1)
			lab.outline_modulate = Color(0.1, 0.08, 0.16)
			lab.position = Vector3(0, 1.5, 0.12)
			add_child(lab)
			_caption_label = lab
			shape.size = Vector3(1.0, 1.9, 0.7)
			_col.position = Vector3(0, 0.95, 0)
		"float":
			# 빛나는 고리 과녁 (기둥 없음)
			var glow := StandardMaterial3D.new()
			glow.albedo_color = color.lightened(0.2)
			glow.emission_enabled = true
			glow.emission = color
			glow.emission_energy_multiplier = 1.6
			var ring := TorusMesh.new()
			ring.inner_radius = 0.38
			ring.outer_radius = 0.5
			ring.rings = 16
			ring.ring_segments = 6
			LowPoly.part(_face, ring, glow, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(_face, LowPoly.cyl(0.3, 0.3, 0.06, 14), white, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(_face, LowPoly.cyl(0.12, 0.12, 0.08, 10), red, Vector3.ZERO, Vector3(90, 0, 0))
			shape.size = Vector3(1.0, 1.0, 0.4)
		_:
			# 나무 받침 + 기둥 + 과녁 판 (경첩이 아래에 있어 뒤로 젖혀진다)
			LowPoly.part(self, LowPoly.box(Vector3(0.8, 0.12, 0.5)), wood, Vector3(0, 0.06, 0))
			if kind == "slide":
				LowPoly.part(self, LowPoly.box(Vector3(0.5, 0.1, 0.3)), navy, Vector3(0, 0.16, 0))
			LowPoly.part(self, LowPoly.cyl(0.05, 0.06, height - 0.55, 6), wood, Vector3(0, (height - 0.55) * 0.5 + 0.1, 0))
			_face.position = Vector3(0, height - 0.5, 0)
			var disc := Node3D.new()
			disc.position = Vector3(0, 0.5, 0)
			_face.add_child(disc)
			LowPoly.part(disc, LowPoly.cyl(RADIUS, RADIUS, 0.08, 18), white, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(disc, LowPoly.cyl(0.42, 0.42, 0.1, 18), red, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(disc, LowPoly.cyl(0.28, 0.28, 0.12, 16), white, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(disc, LowPoly.cyl(0.13, 0.13, 0.14, 12), gold, Vector3.ZERO, Vector3(90, 0, 0))
			LowPoly.part(disc, LowPoly.cyl(RADIUS + 0.03, RADIUS + 0.03, 0.05, 18), navy, Vector3(0, 0, -0.04), Vector3(90, 0, 0))
			shape.size = Vector3(1.15, 1.15, 0.35)
			_col.position = Vector3(0, height, 0)
	if kind == "float":
		_col.position = Vector3.ZERO
	# 조각을 재질별로 합친다 (연습장엔 표적이 마흔 개쯤 있다). 표적 판(_face)은 통째로 뒤집히고 번쩍이니 그 안에서만 합친다
	LowPoly.merge_children(self, false, [], true)
	LowPoly.merge_children(_face, true, [], true)


## 과녁 가운데
func center() -> Vector3:
	return _col.global_position


func set_caption(t: String) -> void:
	caption = t
	if _caption_label:
		_caption_label.text = t


## 근접 공격·화살·마법 모두 여기로 온다
func take_hit(info: Dictionary, dir: Vector3, _attacker: Node3D = null) -> String:
	if kind == "button":
		if _press_cd <= 0.0:
			_press_cd = 0.6
			_flash = 1.0
			_face.position.z = -0.1
			Audio.play("pickup_get", global_position + Vector3.UP * 1.4)
			pressed.emit(id)
		return "hit"
	if down:
		return "none"
	var damage: int = int(info.get("damage", 0))
	var heavy: bool = str(info.get("react", "")) == "stagger"
	var at := _col.global_position
	DamageNumber.spawn(get_parent(), at + Vector3.UP * 0.7, damage, heavy)
	Audio.play("dummy_hit", at, -2.0, 1.35)
	Fx.impact(get_parent(), at - dir * 0.2, -dir + Vector3.UP * 0.4, color.lightened(0.3), 10)
	hit_taken.emit(damage, self)
	_knock_down()
	return "hit"


func _knock_down() -> void:
	down = true
	_col.set_deferred("disabled", true)
	_flash = 1.0
	if kind == "float":
		var tw := create_tween()
		tw.tween_property(_face, "scale", Vector3.ONE * 1.4, 0.08)
		tw.tween_property(_face, "scale", Vector3.ONE * 0.01, 0.12)
		if one_shot:
			tw.tween_callback(queue_free)
			return
		tw.tween_interval(DOWN_TIME + 0.5)
		tw.tween_property(_face, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_stand_up)
		return
	var tw2 := create_tween()
	tw2.tween_property(self, "_flip", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if one_shot:
		tw2.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3).set_delay(0.4)
		tw2.tween_callback(queue_free)
		return
	tw2.tween_interval(DOWN_TIME)
	tw2.tween_property(self, "_flip", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_callback(_stand_up)


func _stand_up() -> void:
	down = false
	_col.disabled = false


func _physics_process(delta: float) -> void:
	_t += delta
	_press_cd = maxf(_press_cd - delta, 0.0)
	match kind:
		"slide":
			if not down:
				position = _home + travel * sin(_t * TAU / period)
		"float":
			_face.position.y = sin(_t * 1.7) * 0.18
			_face.rotation.y = sin(_t * 0.9) * 0.5
			_col.position = _face.position
		"button":
			_face.position.z = lerpf(_face.position.z, 0.0, clampf(delta * 6.0, 0, 1))
	if kind in ["stand", "slide"]:
		_face.rotation.x = -_flip * deg_to_rad(80.0)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 6.0, 0.0)
		_flash_mat.albedo_color.a = _flash * 0.8
		_set_overlay(_face, _flash_mat if _flash > 0.0 else null)


func _set_overlay(n: Node, m: Material) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_overlay = m
	for c in n.get_children():
		_set_overlay(c, m)
