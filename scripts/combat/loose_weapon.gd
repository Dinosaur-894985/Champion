class_name LooseWeapon
extends Node3D
## 되감기 연출: 되감기 순간 무기가 손에서 잠깐 떨어져 몸 가까이(NEAR m 안)에 떠서 함께 따라오고, 시간이 감기면서
## 빛줄(시간의 끈)에 매달려 손으로 끌려와 다시 쥐어진다. 플레이어(1인칭)와 AI·온라인 상대(3인칭)가 같이 쓴다.
## 진짜 무기 노드는 숨기기만 하고(손 IK·판정은 그대로) 똑같이 생긴 복사본을 세상에 띄운다.
## 떠 있는 자리는 손 기준이라, 몸이 멀리 감겨 가도 무기는 늘 가까이에 있다.

const NEAR := 0.75         # 손에서 떨어져 떠 있는 거리 (m)
const DRIFT_TIME := 0.35   # 그 자리까지 튀어 나가는 시간
const BOB := 0.05          # 떠 있는 동안 살짝 출렁임
const PULL_FROM := 0.42    # 이만큼 감긴 뒤부터 끌려오기 시작
const PULL_TO := 0.96      # 이때 손에 다시 쥐어진다

var duration := 2.0
var t := 0.0
var _items: Array = []     # {src, dup, pos, vel, basis, spin, scale}
var _line: MeshInstance3D
var _line_mat: StandardMaterial3D
var _done := false


## srcs: 손에 든 무기 노드들 (보이는 것만). world: 복사본을 띄울 곳. away: 떠 있을 쪽 (1인칭이면 화면 앞)
static func drop(world: Node, srcs: Array, time: float, away := Vector3.ZERO) -> LooseWeapon:
	if world == null:
		return null
	var lw := LooseWeapon.new()
	lw.duration = maxf(time, 0.2)
	world.add_child(lw)
	var rng := SkillFx.rng
	for s in srcs:
		var src := s as Node3D
		if src == null or not is_instance_valid(src) or not src.is_visible_in_tree():
			continue
		var dup := src.duplicate() as Node3D
		lw.add_child(dup)
		var gx := src.global_transform
		dup.global_transform = gx
		src.visible = false
		var side := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var dir := side * 0.45 + Vector3.UP * 0.35
		if away.length() > 0.01:
			dir = away.normalized() + side * 0.3 + Vector3.UP * 0.2
		lw._items.append({
			"src": src, "dup": dup, "home": dir.normalized() * NEAR,
			"phase": rng.randf_range(0.0, TAU),
			"q": Quaternion(gx.basis.orthonormalized()), "scale": gx.basis.get_scale(),
			"spin": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(5.0, 8.0),
		})
	if lw._items.is_empty():
		lw._done = true   # 지워지기 전 이번 프레임에 _process 가 돌면 끈(_line)이 없어 오류가 났다
		lw.queue_free()
		return null
	lw._make_line()
	return lw


func _make_line() -> void:
	_line = MeshInstance3D.new()
	var im := ImmediateMesh.new()
	_line.mesh = im
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mat.vertex_color_use_as_albedo = true
	_line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_mat.disable_fog = true
	_line.material_override = _line_mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_line.top_level = true
	_line.global_transform = Transform3D.IDENTITY


## 0~1: 얼마나 손 쪽으로 끌려왔나
func pull() -> float:
	var k := smoothstep(PULL_FROM, PULL_TO, t / duration)
	return k * k   # 처음엔 살살, 끝에서 확 끌려온다


func _process(delta: float) -> void:
	if _done:
		return
	t += delta
	var p := pull()
	var im := _line.mesh as ImmediateMesh
	im.clear_surfaces()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var drew := false
	for it in _items:
		var src: Node3D = it.src
		var dup: Node3D = it.dup
		if not is_instance_valid(src):
			continue
		# 손에서 튀어 나가 몸 가까이 떠서 천천히 돌다가 (끌리기 시작하면 도는 것이 잦아든다)
		var free_k := 1.0 - p
		var k := clampf(t / DRIFT_TIME, 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
		var off: Vector3 = (it.home as Vector3) * k + Vector3.UP * sin(t * 5.0 + float(it.phase)) * BOB * k
		var w: Vector3 = it.spin * free_k
		if w.length() > 0.001:
			it.q = (Quaternion(w.normalized(), w.length() * delta) * (it.q as Quaternion)).normalized()
		var hand := src.global_transform
		var hq := Quaternion(hand.basis.orthonormalized())
		var q: Quaternion = (it.q as Quaternion).slerp(hq, p)
		var sc: Vector3 = (it.scale as Vector3).lerp(hand.basis.get_scale(), p)
		var pos: Vector3 = hand.origin + off * (1.0 - p)
		dup.global_transform = Transform3D(Basis(q).scaled(sc), pos)
		# 손과 무기를 잇는 시간의 끈 (끌려오기 시작하면 밝아진다)
		var a := clampf(t / duration / PULL_FROM, 0.0, 1.0) * 0.55 + 0.4 * sin(p * PI)
		if pos.distance_to(hand.origin) > 0.08:
			_ribbon(im, hand.origin, pos, a, cam, 0.025 + 0.02 * sin(p * PI), drew)
			drew = true
	if drew:
		im.surface_end()
	if t >= duration * PULL_TO:
		finish()


## 끈을 카메라를 향한 얇은 띠로 그린다 (살짝 출렁이는 곡선)
func _ribbon(im: ImmediateMesh, a: Vector3, b: Vector3, alpha: float, cam: Camera3D, width: float, started: bool) -> void:
	if not started:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	var sag := Vector3.DOWN * a.distance_to(b) * 0.12 * (1.0 - pull())
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in n + 1:
		var u := float(i) / float(n)
		var pt := a.lerp(b, u) + sag * 4.0 * u * (1.0 - u) + Vector3.UP * sin(u * TAU * 2.0 + t * 14.0) * 0.03
		var to_cam := (cam.global_position - pt).normalized() if cam else Vector3.BACK
		var side := (b - a).cross(to_cam).normalized() * width
		var l := pt - side
		var r := pt + side
		if i > 0:
			var c0 := Color(SkillFx.C_REWIND2, alpha * (0.5 + 0.5 * (1.0 - u)))
			for v in [prev_l, prev_r, r, prev_l, r, l]:
				im.surface_set_color(c0)
				im.surface_add_vertex(v)
		prev_l = l
		prev_r = r


## 손에 다시 쥐어진다 (중간에 끝내야 할 때도 부른다)
func finish() -> void:
	if _done:
		return
	_done = true
	for it in _items:
		var src: Node3D = it.src
		if is_instance_valid(src):
			src.visible = true
			if src.is_inside_tree() and get_parent():
				Fx.sparks(get_parent(), src.global_position, Vector3.UP, 8, SkillFx.C_REWIND2)
	queue_free()
