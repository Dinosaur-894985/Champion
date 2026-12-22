class_name SkinModel
extends Node3D
## 결투사의 고품질 몸: Quaternius 의 CC0 사람 모델 (Universal Base Characters + Modular Character Outfits).
## 출처와 라이선스는 assets/characters/LICENSE.md.
##
## 움직임은 지금까지처럼 BodyRig 의 관절 노드(엉덩이, 허리, 머리, 어깨/팔꿈치/손목, 허벅지/무릎)가 정한다.
## 이 노드는 그 관절들의 방향을 매 프레임 모델 뼈대에 옮겨 담기만 한다.
## 그래서 무기별 애니풍 자세, 공격 시간, 판정은 하나도 바뀌지 않는다.
##
## 옷: 부위(모자/몸통/팔/다리/신발)마다 옷 조각을 따로 붙인다 (CharacterBuild.parts).
##   맨살 부위는 기본 몸을 뼈 무게로 부위별로 잘라 보이는 곳만 그린다 (옷 밑으로 살이 비치지 않게).
## 색: 레인저 옷의 초록 천과 평민 옷의 밝은 천을 셰이더로 물들인다 (빌드의 색).

const DIR := "res://assets/characters/"
const BASE_FILE := DIR + "Superhero_Male.glb"
## CharacterBuild.BODIES 순서 (남자, 여자): 기본 몸과 옷 파일. 뼈대(65뼈)와 옷 조각 이름은 같다
const BASE_FILES := [DIR + "Superhero_Male.glb", DIR + "Superhero_Female.glb"]
const OUTFIT_SETS := [
	{"peasant": DIR + "Male_Peasant.glb", "ranger": DIR + "Male_Ranger.glb"},
	{"peasant": DIR + "Female_Peasant.glb", "ranger": DIR + "Female_Ranger.glb"},
]
## CharacterBuild.HAIRS 순서: 짧은 머리, 묶은 머리, 뻗친 머리, 민머리
const HAIR_FILES := ["Hair_SimpleParted", "Hair_Buns", "Hair_Long", "Hair_Buzzed"]
const HAIR_FILES_F := ["Hair_SimpleParted", "Hair_Buns", "Hair_Long", "Hair_BuzzedFemale"]
const SHADER := preload("res://scripts/shaders/character.gdshader")
## 모델 크기 (원래 키 1.82m → 기존 결투사 키에 맞춤)
const MODEL_SCALE := 1.06
## 손바닥 가운데까지 (손목 뼈에서) — 무기 자루를 이만큼 손 안쪽에 둔다
const PALM := 0.045
## 1인칭 발차기 발끝을 펴는 각도 (도)
const FOOT_POINT := 45.0
var _cut_side := ""   # 잘라 낼 때 이 끝말(_r)이 붙은 뼈만 (1인칭 오른다리)

## 부위 모양 → [옷 출처, 물들일 색, 덧붙일 것]. 출처: base(맨살) / peasant / ranger.
## 머리는 여기 없다: 가면(FaceGear)이 정한다 (머리카락 / 레인저 두건 / 안 보임).
## 색: accent(빌드 색), dark(빌드 색 어둡게), leather(갈색 가죽), black(검정), none(원래 색)
const LOOKS := {
	"torso": {
		"knight": ["ranger", "accent", ["belt"]], "heavy": ["ranger", "dark", ["belt"]], "rogue": ["ranger", "accent", []],
		"lancer": ["peasant", "accent", []], "monk": ["peasant", "accent", []], "shadow": ["ranger", "black", []],
		"brawler": ["base", "none", []],
	},
	"arms": {
		"knight": ["ranger", "accent", ["bracer"]], "heavy": ["ranger", "dark", ["bracer", "pauldron"]],
		"rogue": ["ranger", "leather", ["bracer"]], "lancer": ["peasant", "accent", []], "monk": ["peasant", "none", []],
		"shadow": ["ranger", "black", ["bracer"]], "brawler": ["base", "none", []],
	},
	"legs": {
		"knight": ["ranger", "accent", []], "heavy": ["ranger", "dark", []], "rogue": ["ranger", "leather", []],
		"lancer": ["peasant", "accent", []], "monk": ["peasant", "none", []], "shadow": ["ranger", "black", []],
		"brawler": ["peasant", "dark", []],
	},
	"feet": {
		"knight": ["ranger", "none", []], "heavy": ["ranger", "dark", []], "rogue": ["peasant", "leather", []],
		"lancer": ["peasant", "none", []], "monk": ["peasant", "accent", []], "shadow": ["ranger", "black", []],
		"brawler": ["base", "none", []],
	},
}
## 옷 조각 이름 (모델 안 메시 이름의 끝부분) → 부위
const PIECE_PART := {
	"Head_Hood": "head", "Body": "torso", "Body_Belt_1": "torso", "Body_Belt_2": "torso",
	"Arms": "arms", "Arms_Bracer": "arms", "Acc_Pauldron": "arms", "Acc_Pauldrons": "arms", "Legs": "legs", "Feet": "feet", "Feet_Boots": "feet",
}
const PIECE_EXTRA := {"Body_Belt_1": "belt", "Body_Belt_2": "belt", "Arms_Bracer": "bracer", "Acc_Pauldron": "pauldron", "Acc_Pauldrons": "pauldron"}

## 켜 두면 고품질 몸, 끄면 예전 도형 몸 (비교 사진용)
static var enabled := true

static var _base_cut := {}      # 맨살 부위 조합 → 잘라 낸 기본 몸 메시
static var _region_of := {}     # 뼈 이름 → 부위

var skeleton: Skeleton3D
var meshes: Array[MeshInstance3D] = []
## 흔들리는 천 (장신구). 없으면 null
var cloth: ClothRig
## 몸 모양 (CharacterBuild.BODIES 번호: 0 남자, 1 여자)
var body := 0

# 뼈 옮겨 담기
var _rig: Node3D
var _k_inv := Basis()          # rig 공간 → 뼈대 공간 (회전만)
var _cal := {}                 # 뼈 번호 → 팔다리를 내린 기준 자세의 rig 공간 방향
var _map := []                 # [뼈 번호, 관절 노드, 섞기 (spine 나눔용: [노드A, 노드B, 비율])]
var _local_rest := []          # 뼈 번호 → 쉬는 자세 지역 회전
var _parent := PackedInt32Array()
var _grip := {}                # 손가락 뼈 번호 → 쥐는 자세 지역 회전
var _kb := Basis()             # 뼈대 공간 → rig 공간 (회전만)
var _pelvis := Vector3.ZERO    # 골반 쉬는 자리 (rig 공간)
var _twist := {}               # 아래팔 뼈 번호 → 손목 관절: 손바닥 뒤집기의 반을 아래팔이 나눠 진다 (사람 팔처럼)
const TWIST_SHARE := 0.5


static func available() -> bool:
	return enabled and ResourceLoader.exists(BASE_FILE)


## 모델을 만들어 rig 에 붙이고, rig 관절 위치를 모델 비율에 맞춘다.
## joints: {"hips","torso","head","leg_l","leg_r","knee_l","knee_r","arm_l","arm_r","elbow_l","elbow_r","wrist_l","wrist_r"}
## 돌려주는 값: 팔/다리 길이 {"upper","fore","thigh","shin"}
func setup(rig: Node3D, build: CharacterBuild, joints: Dictionary) -> Dictionary:
	_rig = rig
	name = "SkinModel"
	rotation_degrees = Vector3(0, 180, 0)   # 모델은 +Z 를 본다, 결투사는 -Z 를 본다
	scale = Vector3.ONE * MODEL_SCALE
	rig.add_child(self)
	_load_base(build)
	_dress(build)

	# 뼈대 공간 → rig 공간
	var k := Transform3D()
	var n: Node = skeleton
	while n != rig and n != null:
		k = (n as Node3D).transform * k
		n = n.get_parent()
	var kb := k.basis.orthonormalized()
	_kb = kb
	_k_inv = kb.inverse()
	var count := skeleton.get_bone_count()
	_parent.resize(count)
	for i in count:
		_parent[i] = skeleton.get_bone_parent(i)
		_local_rest.append(skeleton.get_bone_rest(i).basis.orthonormalized())
	var pos := func(bone: String) -> Vector3:
		return k * skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	var rest_b := func(i: int) -> Basis:
		return (kb * skeleton.get_bone_global_rest(i).basis).orthonormalized()

	# 기준 자세: 팔과 다리를 곧게 내린 모습 (rig 관절이 모두 0 일 때와 같은 모습)
	for i in count:
		_cal[i] = rest_b.call(i)
	for side in ["l", "r"]:
		var chains := [["upperarm_", "lowerarm_"], ["lowerarm_", "hand_"], ["hand_", "middle_01_"],
				["thigh_", "calf_"], ["calf_", "foot_"]]
		var q_of := {}
		for c in chains:
			var a: String = c[0] + side
			var b: String = c[1] + side
			var d: Vector3 = (pos.call(b) - pos.call(a)).normalized()
			q_of[a] = Quaternion(d, Vector3.DOWN)
		q_of["foot_" + side] = q_of["calf_" + side]
		for bn in q_of:
			var bi := skeleton.find_bone(bn)
			_cal[bi] = (Basis(q_of[bn]) * rest_b.call(bi)).orthonormalized()
		# 손가락은 손을 따라간다
		var hand_q: Quaternion = q_of["hand_" + side]
		for f in ["index", "middle", "ring", "pinky", "thumb"]:
			for j in [1, 2, 3]:
				var fi := skeleton.find_bone("%s_0%d_%s" % [f, j, side])
				if fi >= 0:
					_cal[fi] = (Basis(hand_q) * rest_b.call(fi)).orthonormalized()

	# rig 관절 위치를 모델 비율에 맞춘다
	var torso: Node3D = joints.torso
	var torso_pos: Vector3 = pos.call("spine_01")
	torso_pos.x = 0.0
	torso.position = torso_pos
	var lens := {}
	for side in ["l", "r"]:
		var leg: Node3D = joints["leg_" + side]
		var knee: Node3D = joints["knee_" + side]
		var arm: Node3D = joints["arm_" + side]
		var elbow: Node3D = joints["elbow_" + side]
		var wrist: Node3D = joints["wrist_" + side]
		leg.position = pos.call("thigh_" + side)
		lens.thigh = (pos.call("calf_" + side) - pos.call("thigh_" + side)).length()
		lens.shin = (pos.call("foot_" + side) - pos.call("calf_" + side)).length()
		knee.position = Vector3(0, -lens.thigh, 0)
		arm.position = pos.call("upperarm_" + side) - torso_pos
		lens.upper = (pos.call("lowerarm_" + side) - pos.call("upperarm_" + side)).length()
		var fore: float = (pos.call("hand_" + side) - pos.call("lowerarm_" + side)).length()
		elbow.position = Vector3(0, -lens.upper, 0)
		wrist.position = Vector3(0, -fore, 0)
		lens.fore = fore + PALM
		# 손에 든 것은 손바닥 가운데로
		for c in wrist.get_children():
			(c as Node3D).position.y -= PALM
	var head: Node3D = joints.head
	head.position = pos.call("Head") - torso_pos
	_pelvis = pos.call("pelvis")
	_pelvis.x = 0.0
	for side in ["l", "r"]:
		if joints.has("ankle_" + side):
			(joints["ankle_" + side] as Node3D).position = Vector3(0, -lens.shin, 0)

	# 뼈 ↔ 관절
	var hips: Node3D = joints.hips
	_add_map("pelvis", hips)
	_add_map("spine_01", [hips, torso, 0.4])
	_add_map("spine_02", [hips, torso, 0.75])
	_add_map("spine_03", torso)
	_add_map("neck_01", [torso, head, 0.5])
	_add_map("Head", head)
	for side in ["l", "r"]:
		_add_map("upperarm_" + side, joints["arm_" + side])
		_add_map("lowerarm_" + side, joints["elbow_" + side])
		_add_map("hand_" + side, joints["wrist_" + side])
		_twist[skeleton.find_bone("lowerarm_" + side)] = joints["wrist_" + side]
		_add_map("thigh_" + side, joints["leg_" + side])
		_add_map("calf_" + side, joints["knee_" + side])
		_add_map("foot_" + side, joints.get("ankle_" + side, joints["knee_" + side]))
	_setup_grip()
	return lens


## 믹사모 동작을 관절 노드 회전으로 바꿀 때 쓰는 값 (MocapLayer)
##   kb: 뼈대 → rig 회전, m: 뼈마다 (쉬는 자세 ÷ 기준 자세), pivot: 골반 자리
func mocap_geometry() -> Dictionary:
	var m: Array[Quaternion] = []
	for bn in MocapClip.BONES:
		var i := skeleton.find_bone(bn)
		var rest := (_kb * skeleton.get_bone_global_rest(i).basis).orthonormalized()
		m.append((rest * (_cal[i] as Basis).inverse()).get_rotation_quaternion())
	return {"kb": _kb.get_rotation_quaternion(), "m": m, "pivot": _pelvis, "pelvis_h": _pelvis.y}


## 빌드의 몸 모양에 맞는 기본 몸을 붙인다
func _load_base(build: CharacterBuild) -> void:
	body = clampi(build.body, 0, BASE_FILES.size() - 1)
	var base: Node3D = (load(BASE_FILES[body]) as PackedScene).instantiate()
	add_child(base)
	skeleton = base.find_children("*", "Skeleton3D", true, false)[0]
	_hero_proportions()


## 영웅 비율: 평범한 사람 비율의 무료 몸을 히어로 게임처럼 다듬는다.
## 손을 키우고 다리를 조금 길게 한다. (어깨 뼈를 넓히면 창·봉 자세가 몸을 뚫어서, 넓은 어깨는 옷의 어깨 장식으로 낸다)
## 뼈의 쉬는 자리를 바꾸면 rig 관절 자리·팔다리 길이도 이 값으로 다시 재서(setup) 판정·자세가 그대로 맞는다.
## 옷 조각도 같은 뼈를 따라가서 함께 바뀐다. 무기는 손 크기와 상관없이 원래 크기 (BodyRig._fix_hands).
const HERO := {"hand": 1.15, "leg": 1.05}
static var hero := true
var _first_person := false
func _hero_proportions() -> void:
	if not hero or _first_person:
		return
	var grow := func(bone: String, k: float) -> void:
		var i := skeleton.find_bone(bone)
		if i < 0:
			return
		var r := skeleton.get_bone_rest(i)
		r.origin *= k
		skeleton.set_bone_rest(i, r)
	for side in ["l", "r"]:
		grow.call("calf_" + side, HERO.leg)
		grow.call("foot_" + side, HERO.leg)
		var h := skeleton.find_bone("hand_" + side)
		if h >= 0:
			var r := skeleton.get_bone_rest(h)
			r.basis = r.basis.scaled_local(Vector3.ONE * HERO.hand)
			skeleton.set_bone_rest(h, r)
	skeleton.reset_bone_poses()


static var _male_rest := {}


## 남자 몸 뼈의 쉬는 자리 (뼈대 공간). 옷 조각·천 자리는 남자 몸 기준이라 여자 몸은 이만큼 옮겨 쓴다
static func male_rest(bone: String) -> Vector3:
	if _male_rest.is_empty():
		var male: Node3D = (load(BASE_FILES[0]) as PackedScene).instantiate()
		var msk: Skeleton3D = male.find_children("*", "Skeleton3D", true, false)[0]
		for i in msk.get_bone_count():
			_male_rest[msk.get_bone_name(i)] = msk.get_bone_global_rest(i).origin
		male.free()
	return _male_rest.get(bone, Vector3.ZERO)


## 기본 몸 메시 이름 (SuperHero_Male, Superhero_Female)
static func is_body_mesh(n: String) -> bool:
	return n.to_lower().begins_with("superhero")


func _add_map(bone: String, src) -> void:
	var i := skeleton.find_bone(bone)
	if i >= 0:
		_map.append([i, src])


## 손 모양 (HandShapes 표 이름). 무기를 들면 BodyRig/Player 가 set_hand_shape 로 바꾼다
var hand_shape := {"r": "wrap", "l": "wrap"}


## 처음 손 모양: 두 손 모두 자루를 감아쥔 손
func _setup_grip() -> void:
	for side in ["l", "r"]:
		set_hand_shape(side, hand_shape[side])


## 손가락 뼈 회전을 HandShapes 표대로 만든다. 쉬는 자세(T 자세)에서 손바닥은 아래(-Y)를 본다.
## 손가락은 손바닥 쪽(아래)으로, 엄지는 손바닥 가운데 쪽으로 굽힌다. 축을 뼈마다 계산하니 양손 모두 맞다.
func set_hand_shape(side: String, shape_name: String) -> void:
	if skeleton == null:
		return
	hand_shape[side] = shape_name
	var sh := HandShapes.shape(shape_name)
	var mid := _rest_pos("middle_01_" + side)
	var palm := mid + Vector3(0, -0.05, 0)
	for f in HandShapes.FINGERS:
		var angs: Array = sh[f]
		var b1 := skeleton.find_bone("%s_01_%s" % [f, side])
		if b1 < 0:
			continue
		# 벌리기: 가운뎃손가락에서 멀어지는 쪽으로 (뿌리 마디만)
		var spread_axis := Vector3.ZERO
		if f != "middle" and f != "thumb":
			var p1 := _rest_pos("%s_01_%s" % [f, side])
			var d1 := (_rest_pos("%s_02_%s" % [f, side]) - p1).normalized()
			var lat := (p1 - mid)
			lat = (lat - d1 * lat.dot(d1)).normalized()
			spread_axis = d1.cross(lat)
		for j in [1, 2, 3]:
			var bi := skeleton.find_bone("%s_0%d_%s" % [f, j, side])
			var ci := skeleton.find_bone("%s_0%d_%s" % [f, j + 1, side]) if j < 3 else -1
			if bi < 0:
				continue
			var p := _rest_pos(skeleton.get_bone_name(bi))
			var d: Vector3
			if ci >= 0:
				d = (_rest_pos(skeleton.get_bone_name(ci)) - p).normalized()
			else:
				d = skeleton.get_bone_global_rest(bi).basis.y.normalized()
			var to := Vector3.DOWN if f != "thumb" else (palm - p).normalized()
			var axis := d.cross(to)
			if axis.length() < 0.01:
				continue
			var g := skeleton.get_bone_global_rest(bi).basis.orthonormalized()
			var local := _local_rest[bi] as Basis
			if j == 1 and spread_axis.length() > 0.01 and float(sh.spread) != 0.0:
				local = local * Basis((g.inverse() * spread_axis).normalized(), deg_to_rad(float(sh.spread)))
			local = local * Basis((g.inverse() * axis).normalized(), deg_to_rad(float(angs[j - 1])))
			_grip[bi] = local
			skeleton.set_bone_pose_rotation(bi, local.get_rotation_quaternion())


## 무기에 맞는 손 모양으로 두 손을 바꾼다
func set_weapon_hands(weapon: String) -> void:
	for side in ["r", "l"]:
		set_hand_shape(side, HandShapes.for_weapon(weapon, side))


func _rest_pos(bone: String) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin


## 관절 노드의 rig 공간 방향
func _rig_basis(node: Node3D) -> Basis:
	var b := Basis()
	var n: Node = node
	while n != _rig and n != null:
		b = (n as Node3D).transform.basis * b
		n = n.get_parent()
	return b.orthonormalized()


## 매 프레임: rig 관절 방향을 뼈에 옮겨 담는다 (BodyRig.animate 끝에서 부른다)
func apply() -> void:
	var targets := {}
	var cache := {}
	for m in _map:
		var src = m[1]
		var b: Basis
		if src is Array:
			var a: Basis = _cached(cache, src[0])
			var c: Basis = _cached(cache, src[1])
			b = Basis(Quaternion(a).slerp(Quaternion(c), float(src[2])))
		else:
			b = _cached(cache, src)
		if _twist.has(m[0]):
			var tw := BodyLimits.wrist_parts((_twist[m[0]] as Node3D).transform.basis).x
			b = b * Basis(Vector3.UP, tw * TWIST_SHARE)
		targets[m[0]] = _k_inv * (b * (_cal[m[0]] as Basis))
	var count := skeleton.get_bone_count()
	var glob: Array[Basis] = []
	glob.resize(count)
	for i in count:
		var p := _parent[i]
		var pg: Basis = glob[p] if p >= 0 else Basis()
		var local: Basis
		if targets.has(i):
			local = (pg.inverse() * (targets[i] as Basis)).orthonormalized()
			skeleton.set_bone_pose_rotation(i, local.get_rotation_quaternion())
		elif _grip.has(i):
			local = _grip[i]
			skeleton.set_bone_pose_rotation(i, local.get_rotation_quaternion())
		else:
			local = _local_rest[i]
		glob[i] = pg * local
	if cloth != null:
		cloth.update()


func _cached(cache: Dictionary, node: Node3D) -> Basis:
	if not cache.has(node):
		cache[node] = _rig_basis(node)
	return cache[node]


# ---------------- 옷 입히기 ----------------

## 1인칭 팔만: 몸에서 팔 부분(소매, 장갑, 손)만 잘라 입힌 모델을 만든다 (FpArms 가 쓴다).
## 어깨·몸통·머리는 그리지 않는다. 손가락은 쥔 모양으로 둔다.
func setup_arms(build: CharacterBuild) -> void:
	name = "FpArmsModel"
	_first_person = true   # 1인칭 팔은 화면 자리를 맞춰 둔 원래 비율 그대로
	_load_base(build)
	_dress(build, true)
	for mi in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var count := skeleton.get_bone_count()
	for i in count:
		_local_rest.append(skeleton.get_bone_rest(i).basis.orthonormalized())
	_setup_grip()


## 1인칭 발차기 다리: 오른다리(허벅지·정강이·발)만 잘라 입힌 모델 (옷·신발은 3인칭과 같다).
## 발끝은 발등 쪽으로 쭉 펴 둔다 (차는 발)
func setup_kick_leg(build: CharacterBuild) -> void:
	name = "FpLegModel"
	_load_base(build)
	_cut_side = "_r"
	_dress(build, false, ["legs", "shins", "feet"])
	for mi in meshes:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fi := skeleton.find_bone("foot_r")
	if fi >= 0:
		var g := skeleton.get_bone_global_rest(fi).basis.orthonormalized()
		var axis := (g.inverse() * Vector3.RIGHT).normalized()
		skeleton.set_bone_pose_rotation(fi, (skeleton.get_bone_rest(fi).basis.orthonormalized() * Basis(axis, deg_to_rad(FOOT_POINT))).get_rotation_quaternion())


## 발차기 다리 모델의 발목 자리와 무릎 자리 (모델 공간, 크기 곱하기 전)
func leg_points() -> Array:
	return [skeleton.get_bone_global_rest(skeleton.find_bone("foot_r")).origin,
			skeleton.get_bone_global_rest(skeleton.find_bone("calf_r")).origin]


## only: 그 부위만 잘라 입힌다 (1인칭 다리 등). arms_only 는 1인칭 팔
func _dress(build: CharacterBuild, arms_only := false, only: Array = []) -> void:
	if arms_only:
		only = ["arms"]
	var part_only := not only.is_empty()
	var acc := build.accent()
	var dyes := {
		"accent": acc, "dark": acc.darkened(0.55), "leather": Color(0.42, 0.26, 0.14),
		"black": Color(0.13, 0.13, 0.15), "none": Color.WHITE,
	}
	var looks := {}
	var gear_looks := {}   # 우리만의 옷 (OutfitGear) 부위 → 모양
	for p in CharacterBuild.PART_ORDER:
		if p == "head" or p == "back":
			continue
		var style := build.part(p)
		if style in OutfitGear.STYLES or p in OutfitGear.GEAR_PARTS.get(style, []):
			gear_looks[p] = style
			looks[p] = ["base", "none", []]   # 몸 위에 덧입으니 그 아래 몸은 남긴다
		else:
			looks[p] = LOOKS[p].get(style, LOOKS[p].knight)
	var head_kind := FaceGear.head_kind(build.part("head"))
	if part_only:
		head_kind = ""
	looks["head"] = ["ranger" if head_kind == "hood" else "", "dark", []]
	var skin_tint := _skin_tint(build.skin_color())
	var hair_col := build.hair_color()

	# 기본 몸: 맨살인 부위만 (머리는 항상)
	var bare := ["head"]
	for p in ["torso", "arms", "legs", "feet"]:
		if looks[p][0] == "base":
			bare.append(p)
	if bare.has("legs") or bare.has("feet"):
		bare.append("shins")   # 맨발이면 바지 아래 정강이도 보인다
	if part_only:
		var keep_bare: Array = []
		for b in bare:
			if only.has(b):
				keep_bare.append(b)
		bare = keep_bare
	var body_mesh: Mesh = null
	var body_skin: Skin = null
	for c in skeleton.get_children():
		if c is MeshInstance3D and is_body_mesh(c.name):
			body_mesh = (c as MeshInstance3D).mesh
			body_skin = (c as MeshInstance3D).skin
	for c in skeleton.get_children():
		if not c is MeshInstance3D:
			continue
		var mi := c as MeshInstance3D
		if part_only and (bare.is_empty() or not is_body_mesh(mi.name)):
			mi.queue_free()   # 1인칭: 눈썹 등은 필요 없다
			continue
		if is_body_mesh(mi.name):
			mi.mesh = _cut(mi, bare, "base%d" % body) if part_only else _cut_base(mi, bare)
			mi.material_override = _skin_mat(mi.mesh.surface_get_material(0), skin_tint)
		elif mi.name == "Eyebrows":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = hair_col.darkened(0.1)
			mat.roughness = 0.9
			mi.material_override = mat
		# Godot 4.7 로 다시 가져온 모델은 기본 몸 조각의 뼈대 경로가 비어 있어 (맨머리·눈·눈썹이
		# 뼈를 안 따라가고 쉬는 자리에 떠 있었다) 부모 뼈대를 직접 이어 준다
		if mi.skeleton.is_empty() or mi.get_node_or_null(mi.skeleton) != skeleton:
			mi.skeleton = mi.get_path_to(skeleton)
		meshes.append(mi)

	# 옷 조각
	var wanted := {}   # 파일 → true
	for p in looks:
		var src: String = looks[p][0]
		if OUTFIT_SETS[body].has(src):
			wanted[src] = true
	if head_kind == "hood":
		wanted["ranger"] = true
	for src in wanted:
		var o: Node = (load(OUTFIT_SETS[body][src]) as PackedScene).instantiate()
		var osk: Skeleton3D = o.find_children("*", "Skeleton3D", true, false)[0]
		for c in osk.get_children():
			if not c is MeshInstance3D:
				continue
			var piece := str(c.name).trim_prefix("Female_").trim_prefix("Male_").trim_prefix("Peasant_").trim_prefix("Ranger_")
			var part: String = PIECE_PART.get(piece, "")
			if part == "":
				continue
			var look: Array = looks[part]
			var from: String = look[0]
			if from != src:
				continue
			if PIECE_EXTRA.has(piece) and not (look[2] as Array).has(PIECE_EXTRA[piece]):
				continue
			if part_only and not arms_only:
				# 1인칭 다리: 다리·신발 조각의 그 부위만
				if part not in ["legs", "feet"]:
					continue
				var cut_l := _cut(c as MeshInstance3D, only, "%d%s%s" % [body, src, piece])
				if cut_l == null:
					continue
				(c as MeshInstance3D).mesh = cut_l
			elif arms_only:
				# 1인칭: 팔 조각과, 몸통 조각 중 팔에 걸친 부분(소매)만. 어깨받이는 눈앞을 가려 뺀다
				if part not in ["arms", "torso"] or piece == "Acc_Pauldron" or PIECE_EXTRA.get(piece, "") == "belt":
					continue
				var cut := _cut(c as MeshInstance3D, ["arms"], "%d%s%s" % [body, src, piece])
				if cut == null:
					continue
				(c as MeshInstance3D).mesh = cut
			_attach(c as MeshInstance3D, osk)
			_outfit_mats(c as MeshInstance3D, src, dyes[look[1]], skin_tint, {"black": 0.55, "dark": 0.8}.get(look[1], 1.12))
		o.free()

	# 우리만의 옷 + 장신구(등)
	if not part_only:
		gear_looks["back"] = build.part("back")
	if body_mesh != null and body_skin != null:
		OutfitGear.dress(self, body_mesh, body_skin, gear_looks, acc, arms_only, only if part_only and not arms_only else [])
		if not part_only and build.part("back") != "none":
			cloth = ClothRig.new()
			cloth.setup(self, build.part("back"), acc)

	# 머리카락과 수염
	var hair_files: Array[String] = []
	if head_kind == "hair":
		var hf_list: Array = HAIR_FILES_F if body == 1 else HAIR_FILES
		hair_files.append(hf_list[clampi(build.hair, 0, hf_list.size() - 1)])
	for hf in hair_files:
		var o: Node = (load(DIR + hf + ".glb") as PackedScene).instantiate()
		var osk: Skeleton3D = o.find_children("*", "Skeleton3D", true, false)[0]
		for c in osk.get_children():
			if c is MeshInstance3D:
				_attach(c as MeshInstance3D, osk)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = hair_col
				mat.roughness = 0.72
				mat.rim_enabled = true
				mat.rim = 0.3
				(c as MeshInstance3D).material_override = mat
		o.free()


func _attach(mi: MeshInstance3D, from: Skeleton3D) -> void:
	from.remove_child(mi)
	mi.owner = null
	skeleton.add_child(mi)
	mi.skeleton = NodePath("..")
	meshes.append(mi)


static func _skin_tint(c: Color) -> Color:
	# 모델 피부 그림의 평균 색에 대한 비율
	# 그림보다 밝은 쪽으로는 덜 밝힌다 (너무 밝히면 하얗게 질려 보인다)
	var ref := Color(0.87, 0.67, 0.5)
	var t := [c.r / ref.r, c.g / ref.g, c.b / ref.b]
	for i in 3:
		t[i] = lerpf(1.0, t[i], 0.4 if t[i] > 1.0 else 0.85)
	return Color(t[0], t[1], t[2])


func _tex_of(m: Material) -> Texture2D:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_texture
	return null


func _skin_mat(src: Material, tint: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = SHADER
	sm.set_shader_parameter("gamma_space", RenderingServer.get_rendering_device() == null)
	sm.set_shader_parameter("albedo_tex", _tex_of(src))
	sm.set_shader_parameter("dye_mode", 3)
	sm.set_shader_parameter("dye", tint.srgb_to_linear())
	sm.set_shader_parameter("rough", 0.62)
	sm.set_shader_parameter("rim_amt", 0.32)
	return sm


func _outfit_mats(mi: MeshInstance3D, src: String, dye: Color, skin_tint: Color, shade: float) -> void:
	for s in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(s)
		var mname := str(m.resource_name) if m != null else ""
		if mname.to_lower().contains("male"):   # 옷 조각에 들어 있는 맨살 (손, 목). Male, Female 모두
			mi.set_surface_override_material(s, _skin_mat(m, skin_tint))
			continue
		var sm := ShaderMaterial.new()
		sm.shader = SHADER
		sm.set_shader_parameter("gamma_space", RenderingServer.get_rendering_device() == null)
		sm.set_shader_parameter("albedo_tex", _tex_of(m))
		var dyed := dye != Color.WHITE
		sm.set_shader_parameter("dye_mode", (1 if src == "ranger" else 2) if dyed else 0)
		sm.set_shader_parameter("dye", dye.srgb_to_linear())
		sm.set_shader_parameter("shade", shade)
		sm.set_shader_parameter("rough", 0.82)
		mi.set_surface_override_material(s, sm)


## 기본 몸을 뼈 무게로 부위별로 잘라, bare 부위의 삼각형만 남긴 메시
func _cut_base(mi: MeshInstance3D, bare: Array) -> Mesh:
	bare.sort()
	var key := "%d:" % body + ",".join(bare)
	if _base_cut.has(key):
		return _base_cut[key]
	var src := mi.mesh
	var skin := mi.skin
	var arrays := src.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var per := bones.size() / verts.size()
	# 정점마다 부위
	var vreg := PackedStringArray()
	vreg.resize(verts.size())
	for v in verts.size():
		var best := -1.0
		var bi := 0
		for j in per:
			var w := weights[v * per + j]
			if w > best:
				best = w
				bi = bones[v * per + j]
		var bone_name := skin.get_bind_name(bi) if skin != null and bi < skin.get_bind_count() else StringName()
		vreg[v] = _region(String(bone_name))
	var keep := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		# 세 정점 중 둘 이상이 속한 부위로 (가장자리가 들쭉날쭉하지 않게)
		var a := vreg[idx[t]]
		var b := vreg[idx[t + 1]]
		var c := vreg[idx[t + 2]]
		var r := a if (a == b or a == c) else b if b == c else a
		if bare.has(r):
			keep.append(idx[t])
			keep.append(idx[t + 1])
			keep.append(idx[t + 2])
	arrays[Mesh.ARRAY_INDEX] = keep
	_drop_custom(arrays)
	var out := ArrayMesh.new()
	var flags := 0
	if per == 8:
		flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	out.surface_set_material(0, src.surface_get_material(0))
	_base_cut[key] = out
	return out


## 옷 조각을 뼈 무게로 잘라 regions 부위의 삼각형만 남긴 메시 (모든 면). 남는 게 없으면 null
func _cut(mi: MeshInstance3D, regions: Array, key: String) -> Mesh:
	key += "|" + ",".join(regions) + ("|fp" if _first_person else "")
	if _base_cut.has(key):
		return _base_cut[key]
	var src := mi.mesh
	var skin := mi.skin
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if bones.is_empty() or verts.is_empty():
			continue
		var per := bones.size() / verts.size()
		var vin := PackedByteArray()
		vin.resize(verts.size())
		for v in verts.size():
			var best := -1.0
			var bi := 0
			var arm_w := 0.0   # 팔 부위 뼈에 걸린 무게 합
			for j in per:
				var w := weights[v * per + j]
				var bj := bones[v * per + j]
				if w > best:
					best = w
					bi = bj
				if w > 0.0:
					var nj := String(skin.get_bind_name(bj)) if skin != null and bj < skin.get_bind_count() else ""
					if regions.has(_region(nj)) and not (_cut_side != "" and not nj.ends_with(_cut_side)):
						arm_w += w
			var bone_name := skin.get_bind_name(bi) if skin != null and bi < skin.get_bind_count() else StringName()
			if _first_person:
				# 1인칭 팔: 빗장뼈(어깨)·몸통에 조금이라도 걸린 살은 뺀다. 팔이 화면 가운데로 크게 움직이면
				# 그런 살이 제자리에 남아 길게 늘어난 살색 덩어리가 화면에 튀어나왔다 (망치·대검 휘두르기)
				vin[v] = 1 if arm_w >= 0.7 else 0
				continue
			# 빗장뼈(어깨)에 붙은 살도 팔과 함께 움직이니 팔로 친다
			vin[v] = 1 if regions.has(_region(String(bone_name))) or String(bone_name).begins_with("clavicle") else 0
			if _cut_side != "" and not String(bone_name).ends_with(_cut_side):
				vin[v] = 0
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			# 세 정점이 모두 팔이어야 (몸통에 남는 정점이 있으면 길게 늘어난 띠가 생긴다)
			if vin[idx[t]] + vin[idx[t + 1]] + vin[idx[t + 2]] == 3:
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		if keep.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = keep
		_drop_custom(arrays)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	var res: Mesh = out if out.get_surface_count() > 0 else null
	_base_cut[key] = res
	return res


## 모델의 덧붙은 UV 칸(여자 몸에 있다)은 쓰지 않으니 뺀다 (그대로 넣으면 형식 표시가 없어 거부된다)
static func _drop_custom(arrays: Array) -> void:
	for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		arrays[c] = null


func _region(bone: String) -> String:
	if _region_of.has(bone):
		return _region_of[bone]
	var r := "torso"
	var i := skeleton.find_bone(bone)
	while i >= 0:
		var n := skeleton.get_bone_name(i)
		if n == "Head" or n == "neck_01":
			r = "head"
			break
		if n.begins_with("upperarm") or n.begins_with("lowerarm") or n.begins_with("hand"):
			r = "arms"
			break
		if n.begins_with("foot") or n.begins_with("ball"):
			r = "feet"
			break
		if n.begins_with("calf"):
			r = "shins"
			break
		if n.begins_with("thigh"):
			r = "legs"
			break
		i = skeleton.get_bone_parent(i)
	_region_of[bone] = r
	return r
