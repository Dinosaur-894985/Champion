class_name GrappleLine
extends Node3D
## 갈고리 줄 (플레이어 1인칭, AI, 온라인 상대가 같이 쓴다). 보이기만 한다 (움직임은 부르는 쪽).
##   fire(손, 걸 곳, 면 방향) : 갈고리 머리가 손에서 휙 날아가 박힌다. 줄은 채찍처럼 출렁이다 팽팽해진다
##   tick(손, 걸린 곳)        : 매 프레임 (걸린 곳이 움직이면 따라간다)
##   release()               : 갈고리가 빠져 줄과 함께 손으로 감겨 돌아오고 사라진다
## 줄은 카메라를 향한 띠 두 겹(가는 하얀 심 + 옅은 빛)으로 하나의 ImmediateMesh 에 그린다 (웹 물체 수 절약).

const T_OUT := 0.11         # 손에서 걸 곳까지 날아가는 시간
const T_BACK := 0.16        # 놓은 뒤 손으로 감겨 돌아오는 시간
const SEG := 22
const CORE_W := 0.011
const GLOW_W := 0.04
const HOOK_SIZE := 2.4

var attached := false        # 걸려 있다 (날아가는 중 포함)
var slack := 0.0             # 그네 줄이 느슨한 정도 0~1 (Player 가 넣는다)
var _phase := ""             # "out" / "hold" / "back" / ""
var _t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _normal := Vector3.UP
var _hook_at := Vector3.ZERO  # 놓을 때 갈고리가 있던 자리
var _seed := 0.0
var _bite_ok := true          # 벽·땅에 박혔다 (상대 몸이면 false)

var _mesh: MeshInstance3D
var _im: ImmediateMesh
var _mat: StandardMaterial3D
var _hook: Node3D
var _hook_glow: StandardMaterial3D
var _bite: Node3D              # 박힌 자리에 갈라진 자국
var _bite_mat: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_im = ImmediateMesh.new()
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _im
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_fog = true
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_build_hook()
	_build_bite()
	_hide_all()


## 갈고리 머리: 가운데 자루 + 바깥으로 휜 갈퀴 셋 + 빛나는 고리. -Z 가 박히는 쪽
func _build_hook() -> void:
	_hook = Node3D.new()
	add_child(_hook)
	var steel := LowPoly.mat(Color(0.34, 0.37, 0.44), 0.3, 0.8)
	_hook_glow = StandardMaterial3D.new()
	_hook_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hook_glow.albedo_color = SkillFx.C_WEB
	_hook_glow.disable_fog = true
	var s := HOOK_SIZE
	LowPoly.part(_hook, LowPoly.cyl(0.011 * s, 0.013 * s, 0.11 * s, 6), steel, Vector3(0, 0, 0.01 * s), Vector3(90, 0, 0))
	LowPoly.part(_hook, LowPoly.prism(Vector3(0.03 * s, 0.05 * s, 0.03 * s)), steel, Vector3(0, 0, -0.065 * s), Vector3(-90, 0, 0))
	LowPoly.part(_hook, LowPoly.cyl(0.02 * s, 0.02 * s, 0.012 * s, 8), _hook_glow, Vector3(0, 0, 0.065 * s), Vector3(90, 0, 0))
	for i in 3:
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(0, 0, 120.0 * i)
		_hook.add_child(arm)
		# 갈퀴: 자루 앞쪽에서 바깥 뒤로 휘어 나간다 (두 마디)
		LowPoly.part(arm, LowPoly.box(Vector3(0.012 * s, 0.05 * s, 0.012 * s)), steel, Vector3(0, 0.022 * s, -0.035 * s), Vector3(-35, 0, 0))
		LowPoly.part(arm, LowPoly.prism(Vector3(0.014 * s, 0.035 * s, 0.012 * s)), steel, Vector3(0, 0.043 * s, -0.005 * s), Vector3(-150, 0, 0))
	_hook.top_level = true
	for m in _hook.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 박힌 자리 자국: 어두운 작은 구멍과 바깥으로 뻗은 금 여섯 갈래. +Y 가 면 바깥
func _build_bite() -> void:
	_bite = Node3D.new()
	_bite.top_level = true
	add_child(_bite)
	_bite_mat = StandardMaterial3D.new()
	_bite_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bite_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bite_mat.albedo_color = Color(0.12, 0.13, 0.16, 0.7)
	_bite_mat.disable_fog = true
	var s := HOOK_SIZE
	LowPoly.part(_bite, LowPoly.cyl(0.035 * s, 0.035 * s, 0.004, 7), _bite_mat)
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.4 * sin(float(i) * 2.3)
		var l := (0.07 + 0.035 * float(i % 3)) * s
		var c := LowPoly.part(_bite, LowPoly.box(Vector3(0.008 * s, 0.004, l)), _bite_mat,
				Vector3(sin(a), 0, cos(a)) * (l * 0.5 + 0.02 * s), Vector3(0, rad_to_deg(a), 0))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _bite.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _hide_all() -> void:
	_mesh.visible = false
	_hook.visible = false
	_bite.visible = false
	_im.clear_surfaces()


## 줄을 쏜다. normal = 걸리는 면이 바라보는 쪽 (상대 몸이면 쏜 쪽을 향한 방향)
func fire(from: Vector3, to: Vector3, normal := Vector3.ZERO) -> void:
	attached = true
	_phase = "out"
	_t = 0.0
	_from = from
	_to = to
	_bite_ok = normal.length() > 0.1
	_normal = normal if _bite_ok else (from - to).normalized()
	_seed = SkillFx.rng.randf_range(0.0, TAU)
	_mesh.visible = true
	_hook.visible = true
	_draw(0.0)


## 갈고리를 뺀다: 손으로 감겨 돌아온다
func release() -> void:
	if not attached:
		return
	attached = false
	_hook_at = _hook_pos()
	_phase = "back"
	_t = 0.0


## 바로 감춘다 (죽었을 때 등)
func clear() -> void:
	attached = false
	_phase = ""
	_hide_all()


func is_active() -> bool:
	return _phase != ""


func tick(from: Vector3, to: Vector3) -> void:
	_from = from
	if attached:
		_to = to


func _process(delta: float) -> void:
	if _phase == "":
		return
	_t += delta
	if _phase == "out" and _t >= T_OUT:
		_phase = "hold"
		_t = 0.0
	elif _phase == "back" and _t >= T_BACK:
		_phase = ""
		_hide_all()
		return
	_draw(delta)


func _hook_pos() -> Vector3:
	match _phase:
		"out":
			var k := clampf(_t / T_OUT, 0.0, 1.0)
			return _from.lerp(_to, 1.0 - (1.0 - k) * (1.0 - k))
		"back":
			var k := clampf(_t / T_BACK, 0.0, 1.0)
			return _hook_at.lerp(_from, k * k)
	return _to


func _draw(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var tip := _hook_pos()
	var d := tip - _from
	var L := d.length()
	_im.clear_surfaces()
	if L < 0.05:
		_hook.visible = false
		return
	var dir := d / L
	# 갈고리 방향: 날아갈 땐 가는 쪽, 박힌 뒤엔 면 안쪽으로, 돌아올 땐 손 반대쪽을 향한 채
	var fwd := dir
	if _phase == "hold":
		fwd = (dir * 0.45 - _normal * 0.55).normalized()
	_hook.visible = true
	var up := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	var hb := Basis.looking_at(fwd, up)
	var spin := 0.0
	if _phase == "out":
		spin = _t * 40.0 + _seed
	elif _phase == "hold":
		spin = T_OUT * 40.0 + _seed
	_hook.global_transform = Transform3D(hb * Basis(Vector3.BACK, spin), tip)
	# 박힌 자리 자국 (상대 몸에 걸린 줄은 자국 없음). 돌아오는 동안 옅어진다
	_bite.visible = _bite_ok and _phase in ["hold", "back"]
	if _bite.visible:
		var n := _normal.normalized()
		var bx := n.cross(Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
		var at := _to if _phase == "hold" else _hook_at
		_bite.global_transform = Transform3D(Basis(bx, n, bx.cross(n)), at + n * 0.012)
		_bite_mat.albedo_color.a = 0.7 * (1.0 - clampf(_t / T_BACK, 0.0, 1.0) if _phase == "back" else minf(_t / 0.05, 1.0))
	# 박히는 순간 살짝 파고든다
	if _phase == "hold" and _t < 0.08:
		_hook.global_position += fwd * 0.06 * sin(_t / 0.08 * PI)

	# 줄의 모양: 날아가는 동안 채찍처럼 출렁이고, 박힌 뒤 짧게 떨다가 팽팽해진다. 돌아올 땐 늘어진다
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.1:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var upv := side.cross(dir).normalized()
	var amp := 0.0
	var sag := 0.0
	var waves := 2.5
	match _phase:
		"out":
			amp = 0.09 * (1.0 - _t / T_OUT) + 0.03
			waves = 3.5
		"hold":
			amp = 0.07 * exp(-_t * 9.0) + 0.004
			waves = 1.5
			sag = 0.06 * L * slack   # 그네 줄이 느슨하면 늘어진다
		"back":
			sag = 0.12 * L * sin(clampf(_t / T_BACK, 0.0, 1.0) * PI) + 0.05 * L
			amp = 0.04
	var now := Time.get_ticks_msec() * 0.001
	var pts: Array[Vector3] = []
	for i in SEG + 1:
		var u := float(i) / float(SEG)
		var env := sin(u * PI)
		var w := sin(u * waves * TAU - now * 28.0 + _seed) * amp * env * minf(L, 12.0) * 0.25
		var w2 := cos(u * waves * TAU * 0.7 - now * 21.0 + _seed) * amp * env * minf(L, 12.0) * 0.12
		pts.append(_from + d * u + side * w + upv * w2 + Vector3.DOWN * sag * 4.0 * u * (1.0 - u))
	var cam_pos := cam.global_position if cam else _from + Vector3.BACK
	var tension := 1.0 if _phase == "hold" else 0.7
	_strip(pts, cam_pos, GLOW_W, Color(0.45, 0.8, 1.0, 0.38 * tension))
	_strip(pts, cam_pos, CORE_W, Color(1, 1, 1, 0.95))
	_hook_glow.albedo_color = SkillFx.C_WEB.lerp(Color(0.55, 0.85, 1.0), 0.5 + 0.5 * sin(now * 12.0))


## 카메라를 향한 띠 (가까운 쪽 끝은 조금 가늘게)
func _strip(pts: Array[Vector3], cam_pos: Vector3, width: float, c: Color) -> void:
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var n := pts.size()
	for i in n:
		var p: Vector3 = pts[i]
		var tang: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)])
		var to_cam := cam_pos - p
		var dist := to_cam.length()
		var s := tang.cross(to_cam).normalized() * width * clampf(dist / 1.2, 0.35, 1.0)
		var l := p - s
		var r := p + s
		if i > 0:
			var ca := Color(c, c.a * (0.55 + 0.45 * float(i) / float(n)))
			for v in [prev_l, prev_r, r, prev_l, r, l]:
				_im.surface_set_color(ca)
				_im.surface_add_vertex(v)
		prev_l = l
		prev_r = r
	_im.surface_end()
