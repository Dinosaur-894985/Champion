class_name OutfitHard
extends RefCounted
## 옷의 단단한 장식 (블렌더 모델, tools/blender/make_gear.py → assets/outfits/hard/<조각>.glb).
## 어깨 갑옷·가슴 보석·등 짐·브로치처럼 모양이 또렷해야 하는 것. 몸에 덧입힌 천·판(OutfitGear) 위에 얹는다.
## 모델은 남자 몸 기준 자세(T 자세) 공간에 있고, 여기서 정점마다 뼈 무게를 붙여 몸 뼈대로 움직인다.
## 여자 몸은 뼈가 옮겨 간 만큼 옮기고 조금 줄인다 (어깨가 좁고 팔이 가늘다).

const DIR := "res://assets/outfits/hard/"

## 조각 → [모양(옷 id 또는 장신구 id), 부위, 뼈 무게 방식]
## 방식: arm = 빗장뼈→위팔 (바깥쪽일수록 위팔), torso = 높이대로 가슴→허리→골반, pelvis, calf, neck
const PIECES := {
	"guard_pauldron": ["guard", "arms", "arm"], "guard_crest": ["guard", "torso", "torso"],
	"gale_pauldron": ["gale", "arms", "arm"], "gale_clasp": ["gale", "torso", "neck"],
	"pilgrim_pauldron": ["pilgrim", "arms", "arm"], "pilgrim_gear": ["pilgrim", "torso", "torso"],
	"mech_pauldron": ["mech", "arms", "arm"], "mech_reactor": ["mech", "torso", "torso"],
	"mech_knee": ["mech", "legs", "calf"],
	"cape_clasp": ["cape", "back", "torso"], "scarf_pin": ["scarf", "back", "neck"], "tails_belt": ["tails", "back", "pelvis"],
}

## 여자 몸 줄임 (뼈 옮김 뒤, 붙는 자리 둘레로)
const FEMALE_SCALE := {"arm": Vector3(0.86, 0.82, 0.82), "torso": Vector3(0.92, 1, 1), "neck": Vector3(0.92, 0.95, 0.95),
		"pelvis": Vector3.ONE, "calf": Vector3(0.92, 0.92, 0.92)}
## 여자 몸 가슴이 앞으로 더 나온 만큼 (가슴 높이 앞쪽 장식을 앞으로)
const FEMALE_CHEST := 0.024

static var _meshes := {}   # "몸번호:조각" → ArrayMesh (없으면 null)
static var _src := {}      # 조각 → 원본 Mesh
static var _mats := {}     # "재질:색" → Material


## 이 모양·부위에 붙는 조각 이름들
static func keys_for(style: String, part: String) -> Array:
	var out := []
	for k in PIECES:
		if PIECES[k][0] == style and PIECES[k][1] == part:
			out.append(k)
	return out


static func _source(key: String) -> Mesh:
	if not _src.has(key):
		var path := DIR + key + ".glb"
		var mesh: Mesh = null
		if ResourceLoader.exists(path):
			var inst := (load(path) as PackedScene).instantiate()
			var found := inst.find_children("*", "MeshInstance3D", true, false)
			if not found.is_empty():
				mesh = (found[0] as MeshInstance3D).mesh
			inst.free()
		_src[key] = mesh
	return _src[key]


## 정점 자리(남자 기준) → [[뼈 이름, 무게], ...]
static func weights(mode: String, p: Vector3) -> Array:
	var side := "_l" if p.x > 0.0 else "_r"
	match mode:
		"arm":
			# 몸 쪽(빗장뼈)에서 팔 쪽(위팔)으로 고르게: 팔을 들고 내려도 어깨에 붙어 따라간다
			var t := clampf((absf(p.x) - 0.16) / 0.15, 0.0, 1.0)
			t = t * t * (3.0 - 2.0 * t)
			if t <= 0.0:
				return [["clavicle" + side, 0.7], ["spine_03", 0.3]]
			return [["upperarm" + side, t], ["clavicle" + side, 1.0 - t]]
		"torso":
			if p.y >= 1.25:
				return [["spine_03", 1.0]]
			if p.y >= 1.05:
				var k := (p.y - 1.05) / 0.2
				return [["spine_03", k], ["spine_01", 1.0 - k]]
			if p.y >= 0.97:
				var k2 := (p.y - 0.97) / 0.08
				return [["spine_01", k2], ["pelvis", 1.0 - k2]]
			return [["pelvis", 1.0]]
		"neck":
			return [["neck_01", 0.5], ["spine_03", 0.5]]
		"calf":
			return [["calf" + side, 1.0]]
	return [["pelvis", 1.0]]


## 붙는 자리 (여자 몸 줄일 때 가운데)
static func _anchor(mode: String, p: Vector3, skel: Skeleton3D) -> Vector3:
	var side := "_l" if p.x > 0.0 else "_r"
	match mode:
		"arm":
			var ua := skel.get_bone_global_rest(skel.find_bone("upperarm" + side)).origin
			return Vector3(ua.x, ua.y, ua.z - 0.005)
		"calf":
			return skel.get_bone_global_rest(skel.find_bone("calf" + side)).origin
		"neck":
			return skel.get_bone_global_rest(skel.find_bone("neck_01")).origin
	return Vector3(0.0, p.y, skel.get_bone_global_rest(skel.find_bone("spine_03")).origin.z)


## 뼈 무게를 붙인 조각 메시. body: 0 남자, 1 여자
static func build(key: String, skin: Skin, skel: Skeleton3D, body: int) -> ArrayMesh:
	var ck := "%d:%s" % [body, key]
	if _meshes.has(ck):
		return _meshes[ck]
	var src := _source(key)
	if src == null:
		_meshes[ck] = null
		return null
	var mode: String = PIECES[key][2]
	var bind := {}
	for bi in skin.get_bind_count():
		bind[String(skin.get_bind_name(bi))] = bi
	var shift := {}   # 뼈 이름 → 이 몸 뼈 자리 - 남자 뼈 자리
	if body != 0:
		for bn in bind:
			var bi2 := skel.find_bone(bn)
			if bi2 >= 0:
				shift[bn] = skel.get_bone_global_rest(bi2).origin - SkinModel.male_rest(bn)
	var scl: Vector3 = FEMALE_SCALE.get(mode, Vector3.ONE)
	var anchors := {}   # 왼쪽(+x)/오른쪽 붙는 자리 (몸통은 높이마다 달라 따로)
	if body != 0:
		for sx in [1.0, -1.0]:
			anchors[sx] = _anchor(mode, Vector3(sx, 0, 0), skel)
	var mesh := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bones := PackedInt32Array()
		var ws := PackedFloat32Array()
		bones.resize(verts.size() * 4)
		ws.resize(verts.size() * 4)
		for i in verts.size():
			var p := verts[i]
			var wl := weights(mode, p)
			var d := Vector3.ZERO
			for j in 4:
				if j < wl.size():
					bones[i * 4 + j] = bind.get(wl[j][0], 0)
					ws[i * 4 + j] = wl[j][1]
					d += shift.get(wl[j][0], Vector3.ZERO) * float(wl[j][1])
				else:
					bones[i * 4 + j] = 0
					ws[i * 4 + j] = 0.0
			if body != 0:
				p += d
				var c: Vector3 = anchors[1.0 if p.x > 0.0 else -1.0]
				if mode == "torso" or mode == "pelvis":
					c.y = p.y
				p = c + (p - c) * scl
				if mode == "torso" and p.z > 0.0:
					var k := clampf(1.0 - pow((p.y - 1.33) / 0.11, 2.0), 0.0, 1.0)
					p.z += FEMALE_CHEST * k
				verts[i] = p
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = ws
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var sm := src.surface_get_material(si)
		mesh.surface_set_name(si, sm.resource_name if sm else "")
	_meshes[ck] = mesh
	return mesh


## 재질 이름 → 게임 재질 (무기와 같은 상아·청동·보석)
static func material(name: String, acc: Color) -> Material:
	var ck := "%s:%s" % [name, acc.to_html()]
	if _mats.has(ck):
		return _mats[ck]
	var m: StandardMaterial3D
	match name:
		"ivory":
			m = LowPoly.mat(Color(0.86, 0.8, 0.67), 0.5)
		"feather":
			m = LowPoly.mat(Color(0.94, 0.92, 0.87), 0.7)
		"brass":
			m = LowPoly.mat(Color(0.56, 0.39, 0.25), 0.42, 0.75)
		"leather":
			m = LowPoly.mat(Color(0.3, 0.18, 0.1), 0.85)
		"graphite":
			m = LowPoly.mat(Color(0.24, 0.25, 0.29), 0.45, 0.4)
		"steel":
			m = LowPoly.mat(Color(0.7, 0.72, 0.76), 0.3, 0.8)
		"dark":
			m = LowPoly.mat(Color(0.1, 0.1, 0.12), 0.6)
		"cloth":
			m = LowPoly.mat(OutfitGear.RUST, 0.9)
		"cream":
			m = LowPoly.mat(OutfitGear.CREAM, 0.95)
		"enamel":
			m = LowPoly.mat(acc, 0.4, 0.15)
		"enamel_dark":
			m = LowPoly.mat(acc.darkened(0.35), 0.45, 0.15)
		"gem":
			m = LowPoly.mat(acc.lightened(0.25), 0.15, 0.3)
			m.emission_enabled = true
			m.emission = acc
			m.emission_energy_multiplier = 0.6
		_:
			m = LowPoly.mat(Color(0.8, 0.8, 0.8))
	_mats[ck] = m
	return m


## SkinModel 뼈대에 이 모양·부위의 단단한 장식을 붙인다
static func dress(sm: SkinModel, skin: Skin, style: String, part: String, acc: Color) -> void:
	for key in keys_for(style, part):
		var mesh := build(key, skin, sm.skeleton, sm.body)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Hard_" + key
		mi.mesh = mesh
		mi.skin = skin
		sm.skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		for i in mesh.get_surface_count():
			mi.set_surface_override_material(i, material(mesh.surface_get_name(i), acc))
		sm.meshes.append(mi)
