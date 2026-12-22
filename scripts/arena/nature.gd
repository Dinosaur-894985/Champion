class_name Nature
extends RefCounted
## 나무·바위·덤불 (assets/nature/*.glb, Quaternius CC0 를 블렌더로 다듬은 것: tools/blender/make_nature.py).
## 모델의 재질 이름(bark/leaves/rock/flowers/snow/grass)을 보고 맵 색으로 다시 칠한다.
## 많이 놓을 때는 Batch 로 모아 MultiMesh 하나로 그린다 (모델·재질마다 그리기 한 번).
##
##   var b := Nature.Batch.new(parent, {"leaves": Color.GREEN, "leaf_tex": "round"}, false)
##   b.add("tree_round_1", pos, yaw, Nature.scale_to("tree_round_1", 6.0))
##   b.done()

const DIR := "res://assets/nature/"
const LEAF_TEX := {"round": "leaves_round", "maple": "leaves_maple", "pine": "leaves_pine"}
## 맵 색이 없을 때 쓰는 기본 색
const BASE := {"bark": Color(0.42, 0.31, 0.24), "leaves": Color(0.40, 0.62, 0.36), "rock": Color(0.58, 0.55, 0.52),
		"flowers": Color(1, 1, 1), "snow": Color(0.95, 0.97, 1.0), "grass": Color(0.50, 0.66, 0.38)}

static var _meshes := {}
static var _height := {}
static var _mats := {}
static var _painted := {}
static var _tex := {}


## 모델 메시 (한 번만 읽는다)
static func mesh(model: String) -> ArrayMesh:
	if not _meshes.has(model):
		var scene: PackedScene = load(DIR + model + ".glb")
		var root := scene.instantiate()
		var found: ArrayMesh = null
		var stack: Array = [root]
		while not stack.is_empty() and found == null:
			var n: Node = stack.pop_back()
			if n is MeshInstance3D:
				found = (n as MeshInstance3D).mesh
			stack.append_array(n.get_children())
		root.free()
		_meshes[model] = found
		_height[model] = found.get_aabb().end.y if found else 1.0
	return _meshes[model]


## 모델 높이 (m)
static func height(model: String) -> float:
	mesh(model)
	return _height[model]


## 이 높이가 되려면 얼마나 키워야 하나
static func scale_to(model: String, h: float) -> float:
	return h / maxf(height(model), 0.01)


static func _texture(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(DIR + name + ".png")
	return _tex[name]


## 재질 하나 (종류, 색, 잎 그림 이름)
static func material(kind: String, color: Color, leaf_tex := "round", cull_back := false) -> Material:
	var key := "%s|%s|%s|%s" % [kind, color.to_html(), leaf_tex, cull_back]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match kind:
		"leaves", "flowers", "snow":
			# 잎 그림의 모양대로 오려 낸다 (눈은 바늘잎 위에 쌓인 흰 잎)
			m = StandardMaterial3D.new()
			m.albedo_color = color
			m.albedo_texture = _texture("flowers" if kind == "flowers" else LEAF_TEX.get(leaf_tex, "leaves_round"))
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_BACK if cull_back else BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.9
			# 잎 뒤로 해가 비치면 살짝 밝아진다 (얇은 잎 느낌)
			m.backlight_enabled = true
			m.backlight = Color(color.r, color.g, color.b) * 0.35
			m.rim_enabled = true
			m.rim = 0.2
			m.rim_tint = 0.7
		_:
			m = LowPoly.mat(color, 0.95)
	m.vertex_color_use_as_albedo = true   # 블렌더에서 구운 그늘
	_mats[key] = m
	return m


## 맵 색으로 칠한 메시 (모델·색 조합마다 한 번)
static func painted(model: String, colors: Dictionary) -> ArrayMesh:
	var key := model + "|" + var_to_str(colors)
	if _painted.has(key):
		return _painted[key]
	var src := mesh(model)
	var m: ArrayMesh = src.duplicate()
	var pine := model.begins_with("pine")
	for s in m.get_surface_count():
		var kind := src.surface_get_name(s)
		if kind == "":
			var sm := src.surface_get_material(s)
			kind = sm.resource_name if sm else "bark"
		kind = kind.to_lower()
		var col: Color = colors.get(kind, BASE.get(kind, Color.WHITE))
		var tex: String = colors.get("leaf_tex", "pine" if pine else ("maple" if model.begins_with("tree_maple") else "round"))
		m.surface_set_material(s, material(kind, col, tex, pine))
	_painted[key] = m
	return m


## 하나만 놓기 (가까이 있는 한두 개용)
static func place(parent: Node3D, model: String, colors: Dictionary, pos: Vector3, yaw := 0.0, sc: Variant = 1.0, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = painted(model, colors)
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = sc if sc is Vector3 else Vector3.ONE * float(sc)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_merge", true)
	parent.add_child(mi)
	return mi


## 많이 놓기: 모아 두었다가 done() 에서 모델마다 MultiMesh 하나로
class Batch:
	var parent: Node3D
	var colors: Dictionary
	var shadow: bool
	var _items := {}   # 열쇠 -> [[모델, 맵 색], [[Transform3D, 색], ...]]

	func _init(p: Node3D, c: Dictionary, cast_shadow := false) -> void:
		parent = p
		colors = c
		shadow = cast_shadow

	## tint: 밝기(숫자) 또는 색 (모델 전체에 곱한다). paint: 이 하나만 다른 맵 색으로
	func add(model: String, pos: Vector3, yaw := 0.0, sc: Variant = 1.0, tint: Variant = 1.0, paint: Dictionary = {}) -> void:
		var s3: Vector3 = sc if sc is Vector3 else Vector3.ONE * float(sc)
		var b := Basis(Vector3.UP, yaw).scaled(s3)
		var col: Color = tint if tint is Color else Color(float(tint), float(tint), float(tint))
		var key := [model, paint if not paint.is_empty() else colors]
		var ks := var_to_str(key)
		if not _items.has(ks):
			_items[ks] = [key, []]
		_items[ks][1].append([Transform3D(b, pos), col])

	## 높이로 크기 맞춰 놓기
	func add_h(model: String, pos: Vector3, yaw: float, h: float, tint: Variant = 1.0, paint: Dictionary = {}) -> void:
		add(model, pos, yaw, Nature.scale_to(model, h), tint, paint)

	func done() -> void:
		for ks in _items:
			var model: String = _items[ks][0][0]
			var list: Array = _items[ks][1]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = Nature.painted(model, _items[ks][0][1])
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i][0])
				mm.set_instance_color(i, list[i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Nature_" + model
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.set_meta("no_merge", true)
			parent.add_child(mmi)
		_items.clear()
