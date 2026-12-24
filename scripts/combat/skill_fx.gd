class_name SkillFx
extends RefCounted
## 새 특수 스킬(분신, 시간 감속, 반사 방벽, 되감기, 표식, 질주 모드)의 눈에 보이는 효과.
## 플레이어와 AI 가 같이 쓴다. 수치는 CharacterBuild.SKILLS, 지속 상태는 SkillKit.

const MIRROR_SHADER := preload("res://scripts/shaders/fx_mirror.gdshader")
const GHOST_SHADER := preload("res://scripts/shaders/ghost.gdshader")
const DIAL_SHADER := preload("res://scripts/shaders/clock_dial.gdshader")
const SCREEN_SHADER := preload("res://scripts/shaders/skill_screen.gdshader")
const C_REWIND2 := Color(0.45, 0.95, 1.0)
const C_BLINK := Color(0.6, 0.75, 1.0)
const C_HASTE := Color(0.55, 1.0, 0.7)
const C_IRON := Color(1.0, 0.85, 0.4)
const C_WEB := Color(0.85, 0.97, 1.0)

## 효과 모양에만 쓰는 난수 (게임 판단에 쓰는 전역 난수를 건드리지 않게: AI 판단과 점검 결과가 효과 때문에 바뀌지 않는다)
static var rng := RandomNumberGenerator.new()


## 벽타기: 손발이 벽을 차는 자리에 작은 먼지·빛 부스러기
static func wall_puff(world: Node, pos: Vector3, normal: Vector3) -> void:
	SkillVfx.wall_puff(world, pos, normal)


## 갈고리 줄: 가늘고 살짝 빛나는 하얀 줄 (거미줄처럼). 사슬낫 사슬은 따로 (ChainFx)
static func web_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = C_WEB
	m.disable_fog = true
	return m


## 점멸: 출발점에서 도착점까지 몸 모양 잔상이 늘어서며 빠르게 사라진다 + SkillVfx.blink
static func blink_smear(world: Node, rig: Node3D, from: Vector3, to: Vector3) -> void:
	if world == null or rig == null:
		return
	var off := to - from
	if off.length() < 0.3:
		return
	var keep := rig.global_position
	for i in 4:
		var k := float(i) / 4.0
		rig.global_position = from + off * k
		SkillFx.body_ghost(world, rig, SkillVfx.BLINK, 0.2 + 0.1 * k, 0.55 + 0.5 * k, 1.0, -1.0)
	rig.global_position = keep
	SkillVfx.blink(world, from, to)

const C_SLOW := Color(0.45, 0.7, 1.0)
const C_MARK := Color(1.0, 0.3, 0.25)
const C_SPRINT := Color(1.0, 0.72, 0.25)
const C_REWIND := Color(0.65, 0.55, 1.0)
const C_DECOY := Color(0.75, 0.9, 1.0)
const C_STEAL := Color(0.72, 1.0, 0.35)


## 눈앞의 막. parent 앞쪽(-Z)에 붙인다. 보이고 숨기는 것은 부르는 쪽이.
## shield = false 반사 방벽(조각 거울), true 철벽(금빛 육각 방패). clear = 1 이면 가운데를 비운다 (1인칭)
static func make_barrier(parent: Node3D, local_pos: Vector3, size: float, shield := false, clear := 0.0) -> MeshInstance3D:
	var mi := Vfx.plane(parent, UltFx._shield_mesh() if shield else mirror_mesh(), UltFx.SHIELD if shield else MIRROR_SHADER,
			SkillVfx.IRON if shield else SkillVfx.REFLECT, 2)
	mi.scale = Vector3(size, size * 1.1, size) * 0.5
	mi.position = local_pos
	mi.visible = false
	UltFx._vals(mi, {"amount": 0.0, "flash": 0.0, "open": 0.0, "clear": clear})
	return mi


## 살짝 오목한 둥근 거울 (앞 = -Z). UV2 = -1~1
static func mirror_mesh() -> Mesh:
	return UltFx._mesh("mirror", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings := 5
		var n := 28
		for r in rings:
			for i in n:
				for t in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i], [r + 1, i + 1], [r, i + 1]]:
					var a := TAU * float(t[1]) / float(n)
					var p := Vector2(cos(a), sin(a)) * float(t[0]) / float(rings)
					st.set_uv2(p)
					st.add_vertex(Vector3(p.x, p.y, 0.42 * p.length_squared()))
		return st.commit())


## 방벽 밝기 (left_ratio: 남은 비율, flash: 막는 순간 번쩍). 켜지면 가운데서부터 조각이 맞춰진다
static func set_barrier(mi: MeshInstance3D, on: bool, left_ratio: float, flash: float) -> void:
	if mi == null:
		return
	var m := mi.material_override as ShaderMaterial
	if on != mi.visible:
		mi.visible = on
		m.set_shader_parameter("open", 0.0)
	if not on:
		return
	m.set_shader_parameter("open", minf(float(m.get_shader_parameter("open")) + mi.get_process_delta_time() * 7.0, 1.0))
	m.set_shader_parameter("amount", clampf(0.55 + left_ratio * 0.6, 0.0, 1.0))
	m.set_shader_parameter("flash", flash)


## 표식: 머리 위에 뜨는 붉은 조준 문양 (네 갈래 꺾쇠 + 도는 마름모). 늘 화면을 보고, 벽에 가려도 보인다.
static func make_mark(parent: Node3D, height: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.78, 0.78)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = SIGIL_TOP_SHADER
	m.set_shader_parameter("tint", SkillVfx.MARK)
	m.set_shader_parameter("tint2", Color(1.0, 0.92, 0.85))
	m.set_shader_parameter("style", 2)
	m.set_shader_parameter("billboard", true)
	m.render_priority = 11
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, height, 0)
	mi.visible = false
	parent.add_child(mi)
	return mi


static func animate_mark(mi: MeshInstance3D, on: bool, t: float, height: float) -> void:
	if mi == null:
		return
	mi.visible = on
	if on:
		var m := mi.material_override as ShaderMaterial
		m.set_shader_parameter("spin", t * 2.4)
		# 꺾쇠가 맥박처럼 조였다 풀린다
		m.set_shader_parameter("open", 0.75 + 0.25 * sin(t * 6.0))
		m.set_shader_parameter("amount", 0.95)
		mi.position.y = height + sin(t * 4.0) * 0.05


## ---------------- 잔상 (몸 모양 그대로 멈춘 빛 껍데기) ----------------
## root(BodyRig) 아래 보이는 모든 몸·옷·무기를 지금 자세 그대로 복사해 빛나는 껍데기로 남긴다.
## 뼈대가 있는 몸은 뼈대를 지금 자세로 얼린 복사본에 붙인다 (그림은 같은 모델을 같이 쓴다).
## life 동안 strength → 0 으로 사라진다. rise 만큼 위로 떠오르고, grow 만큼 커진다.
static func body_ghost(world: Node, root: Node3D, color: Color, life := 0.45, strength := 1.0,
		lines := 0.0, flow := 1.0, rise := 0.0, grow := 0.0) -> Node3D:
	if world == null or root == null or not root.is_inside_tree() or not root.is_visible_in_tree():
		return null
	var g := Node3D.new()
	g.top_level = true
	world.add_child(g)
	var m := ShaderMaterial.new()
	m.shader = GHOST_SHADER
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("fade", strength)
	m.set_shader_parameter("lines", lines)
	m.set_shader_parameter("flow", flow)
	var skels := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh is ImmediateMesh or mi.top_level or not mi.is_visible_in_tree():
			continue
		if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == GHOST_SHADER:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = mi.mesh
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.material_override = m
		if mi.skin != null:
			var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
			if sk == null:
				continue
			var sk2: Skeleton3D = skels.get(sk)
			if sk2 == null:
				sk2 = _freeze_skeleton(sk)
				g.add_child(sk2)
				sk2.global_transform = sk.global_transform
				skels[sk] = sk2
			sk2.add_child(copy)
			copy.transform = sk.global_transform.affine_inverse() * mi.global_transform
			copy.skin = mi.skin
			copy.skeleton = NodePath("..")
		else:
			g.add_child(copy)
			copy.global_transform = mi.global_transform
	if g.get_child_count() == 0:
		g.queue_free()
		return null
	var tw := g.create_tween()
	tw.tween_property(m, "shader_parameter/fade", 0.0, life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if rise != 0.0 or grow != 0.0:
		var p := root.global_position
		tw.parallel().tween_method(func(k: float):
			if is_instance_valid(g):
				var sc := 1.0 + grow * k
				g.global_transform = Transform3D(Basis().scaled(Vector3.ONE * sc), p * (1.0 - sc) + Vector3.UP * rise * k)
		, 0.0, 1.0, life)
	tw.tween_callback(g.queue_free)
	return g


static func _freeze_skeleton(sk: Skeleton3D) -> Skeleton3D:
	var s := Skeleton3D.new()
	var n := sk.get_bone_count()
	for b in n:
		s.add_bone(sk.get_bone_name(b))
	for b in n:
		s.set_bone_parent(b, sk.get_bone_parent(b))
		s.set_bone_rest(b, sk.get_bone_rest(b))
		s.set_bone_pose_position(b, sk.get_bone_pose_position(b))
		s.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b))
		s.set_bone_pose_scale(b, sk.get_bone_pose_scale(b))
	s.motion_scale = sk.motion_scale
	return s


## ---------------- 되감기 시계 문양 ----------------

## 바닥(도착 자리)에 눕는 시계 문양. 부르는 쪽이 set_dial 로 돌리고, 끝나면 fade_dial.
static func make_dial(world: Node, pos: Vector3, radius := 1.15) -> MeshInstance3D:
	if world == null:
		return null
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = DIAL_SHADER
	m.set_shader_parameter("tint", SkillVfx.REWIND)
	m.set_shader_parameter("tint2", C_REWIND2)
	m.set_shader_parameter("amount", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = pos + Vector3.UP * 0.06
	return mi


static func set_dial(mi: MeshInstance3D, spin: float, amount: float, close: float) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("spin", spin)
	m.set_shader_parameter("amount", amount)
	m.set_shader_parameter("close", close)


## 도착: 번쩍 하고 바깥으로 퍼지며 사라진다
static func fade_dial(mi: MeshInstance3D, spin: float) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("amount", 1.8)
	m.set_shader_parameter("close", 0.0)
	m.set_shader_parameter("spin", spin)
	var tw := mi.create_tween()
	tw.tween_property(m, "shader_parameter/amount", 0.0, 0.45).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3.ONE * 1.6, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(mi.queue_free)


## ---------------- 퍼지는 고리, 빛 구, 빛줄기 ----------------

## 바닥(또는 normal 방향)에 납작한 빛 고리가 퍼진다 (이중 점프, 표식 폭발, 도착)
static func ring(world: Node, pos: Vector3, color: Color, radius := 1.6, life := 0.4, normal := Vector3.UP) -> void:
	if world == null:
		return
	var mi := UltFx.spin_disc(world, color, 0.2, {"arms": 3.0, "band": 0.86, "band_w": 0.13, "tail": 1.1, "fill": 0.35, "twist": 5.0}, 1)
	mi.global_position = pos
	if absf(normal.normalized().dot(Vector3.UP)) < 0.99:
		mi.global_basis = Basis(Quaternion(Vector3.UP, normal.normalized()))
	mi.scale = Vector3.ONE * radius * 0.2
	var m := mi.material_override as ShaderMaterial
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "shader_parameter/phase", 5.0, life).from(0.0).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "shader_parameter/amount", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## 둥글게 퍼지는 빛 막 (시간 감속: 시전자에서 퍼져 나가는 파동)
static func wave(world: Node, pos: Vector3, color: Color, radius := 6.0, life := 0.6) -> void:
	if world == null:
		return
	var mi := make_dome(world, color, 1.0)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.3
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("foot", 1.0)
	m.set_shader_parameter("base", 0.0)
	set_dome(mi, 1.0, 0.3)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(m, "shader_parameter/fade", 0.0, life).from(1.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

## a 에서 b 로 쏘아지는 가는 빛줄기 (표식: 눈에서 상대에게, 점멸: 출발점과 도착점 사이)
static func beam(world: Node, a: Vector3, b: Vector3, color: Color, width := 0.09, life := 0.35) -> void:
	UltFx.beam(world, a, b, color, width * 3.0, life, false, true)

## ---------------- 1인칭 화면 효과 ----------------

## 화면 전체에 덮는 스킬 효과 (skill_screen.gdshader). 3D 위, HUD 아래에 그린다.
static func make_screen(parent: Node) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = -1
	parent.add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SCREEN_SHADER
	r.material = m
	r.visible = false
	layer.add_child(r)
	return r


## 값들 {rewind, slow, mark, cloak, sprint, blink, spin} 을 넣는다. 모두 0 이면 숨긴다 (그리는 값을 아낀다)
static func set_screen(r: ColorRect, vals: Dictionary) -> void:
	if r == null:
		return
	var any := false
	var m := r.material as ShaderMaterial
	for k in vals:
		m.set_shader_parameter(k, vals[k])
		if k != "spin" and float(vals[k]) > 0.002:
			any = true
	r.visible = any


## 질주 모드: 몸 뒤로 남는 금빛 자취 (머리 높이와 허리 높이 사이 띠). 상대가 보고 읽을 수 있게.
## 돌려주는 자취의 emitting 을 켜고 끈다.
static func attach_sprint_trail(body: Node3D) -> SwingTrail:
	var a := Node3D.new()
	a.position = Vector3(0, 1.55, 0.12)
	body.add_child(a)
	var b := Node3D.new()
	b.position = Vector3(0, 0.75, 0.12)
	body.add_child(b)
	var t := SwingTrail.attach(null, body, a, b, "sprint")
	t.force = true
	return t


## ---------------- 2026-12-07 연출 강화: 문양, 번쩍 빛, 터짐, 빛기둥, 둥근 막 ----------------
## 렉 걱정: 모두 메쉬 하나 + 트윈 하나로 끝나고, 빛(OmniLight)은 그림자 없이 동시에 FLASH_MAX 개까지만.

const SIGIL_SHADER := preload("res://scripts/shaders/sigil.gdshader")
const SIGIL_TOP_SHADER := preload("res://scripts/shaders/sigil_top.gdshader")
const DOME_SHADER := preload("res://scripts/shaders/time_dome.gdshader")
const FLASH_MAX := 3
static var _flashes := 0


## 바닥 문양 (style 0 필살기 마법진, 1 철벽 육각 고리). 펼쳐지며 돌다가 끝 무렵 사라진다.
## follow 가 있으면 그 발밑을 따라다닌다.
static func sigil(world: Node, pos: Vector3, color: Color, radius := 1.8, life := 0.9, style := 0,
		follow: Node3D = null, color2 := Color(1, 1, 1)) -> MeshInstance3D:
	if world == null:
		return null
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = SIGIL_SHADER
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("tint2", color2)
	m.set_shader_parameter("style", style)
	m.set_shader_parameter("open", 0.0)
	m.set_shader_parameter("amount", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = pos + Vector3.UP * 0.07
	var spin0 := rng.randf() * TAU
	var tw := mi.create_tween()
	tw.tween_method(func(k: float):
		if not is_instance_valid(mi):
			return
		if follow != null and is_instance_valid(follow) and follow.is_inside_tree():
			mi.global_position = follow.global_position + Vector3.UP * 0.07
		var t := k * life
		m.set_shader_parameter("open", clampf(t / 0.22, 0.0, 1.0))
		m.set_shader_parameter("spin", spin0 + t * 2.2)
		var fade := 1.0 - clampf((k - 0.7) / 0.3, 0.0, 1.0)
		m.set_shader_parameter("amount", minf(t / 0.08, 1.0) * fade * (1.0 + 0.6 * maxf(1.0 - t / 0.2, 0.0)))
	, 0.0, 1.0, life)
	tw.tween_callback(mi.queue_free)
	return mi


## 아주 잠깐 둘레를 밝히는 빛 (필살기 발동·큰 타격). 그림자 없음, 동시에 FLASH_MAX 개, 낮은 화질에선 안 켠다.
static func flash_light(world: Node, pos: Vector3, color: Color, energy := 3.0, reach := 6.0, life := 0.28) -> void:
	if world == null or _flashes >= FLASH_MAX or GameSettings.quality == "low":
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	world.add_child(l)
	l.global_position = pos
	_flashes += 1
	l.tree_exiting.connect(func(): _flashes = maxi(_flashes - 1, 0))
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(l.queue_free)


## 빛 구가 번쩍 커지며 사라지는 터짐 + 고리 + 불티 (+ 빛). size 1 = 사람 하나 크기.
static func burst(world: Node, pos: Vector3, color: Color, size := 1.0, light := true) -> void:
	if world == null:
		return
	var s := Vfx.Sprites.new()
	s.add(Vfx.T_STAR, Vfx.GLOW, pos, Vector3.ZERO, color, {"size": 1.1 * size, "size2": 0.3 * size, "life": 0.18, "rot": 0.0, "bright": 2.0})
	s.add(Vfx.pick(Vfx.T_BURST), Vfx.GLOW, pos, Vector3.ZERO, color, {"size": 0.35 * size, "size2": 1.2 * size, "life": 0.2, "bright": 1.6})
	UltFx._bits2(s, int(10 + 10 * size), pos, Vector3.ZERO, color, color, 3.0, 9.0)
	s.play(world, -1000.0, false, 3)
	ring(world, pos, color, 1.4 * size, 0.32, Vector3.UP)
	if light:
		flash_light(world, pos, color, 2.2 + size, 4.0 + 2.5 * size, 0.25)

## 둥근 막 하나 (시간 감속 구역, 철벽 껍데기). 보이고 사라지는 것은 부르는 쪽이 fade 로.
static func make_dome(parent: Node, color: Color, radius := 1.0, hex := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 28
	sm.rings = 14
	mi.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = DOME_SHADER
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("hex", hex)
	m.set_shader_parameter("fade", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	return mi


static func set_dome(mi: MeshInstance3D, fade: float, flash := 0.0) -> void:
	if mi == null or not is_instance_valid(mi):
		return
	mi.visible = fade > 0.01
	if mi.visible:
		var m := mi.material_override as ShaderMaterial
		m.set_shader_parameter("fade", fade)
		m.set_shader_parameter("flash", flash)


## 시간 감속에 걸린 몸의 발밑 시계 (거꾸로 천천히 돈다). parent 에 붙여 두고 set_slow_dial 로 켠다.
static func make_slow_dial(parent: Node3D, radius := 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = DIAL_SHADER
	m.set_shader_parameter("tint", SkillVfx.SLOW)
	m.set_shader_parameter("tint2", Color(0.85, 0.95, 1.0))
	m.set_shader_parameter("amount", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.08, 0)
	mi.visible = false
	parent.add_child(mi)
	return mi


static func set_slow_dial(mi: MeshInstance3D, on: bool, t: float) -> void:
	if mi == null:
		return
	var m := mi.material_override as ShaderMaterial
	var a := float(m.get_shader_parameter("amount"))
	a = move_toward(a, 0.9 if on else 0.0, 0.08)
	mi.visible = a > 0.01
	if mi.visible:
		m.set_shader_parameter("amount", a)
		m.set_shader_parameter("spin", -t * 0.9)
