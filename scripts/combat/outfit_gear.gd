class_name OutfitGear
extends RefCounted
## 우리만의 옷: 몸 모델(Superhero_Male)의 살을 바깥으로 부풀려 몸에 꼭 맞는 옷과 갑옷 판을 만든다.
## 옷 조각은 기준 자세(T 자세) 공간의 "자르는 함수"(안쪽이 + , 단위 m)로 정한다. 함수가 0 인 곳에서
## 삼각형을 잘라 가장자리가 매끈하고, 가장자리에는 두께 턱(테두리)을 붙인다.
## 몸과 같은 뼈 무게를 그대로 쓰니 관절 따라 구부러진다. 무늬는 gear.gdshader 가 그린다.
## 흔들리는 천(망토, 목도리 꼬리, 허리 천)은 ClothRig 가 뼈를 더해 움직인다.
##
## 기준 자세 좌표: 앞 +Z, 위 +Y, 왼팔 +X 로 뻗음. 목 1.50, 어깨 관절 x 0.21 y 1.455, 팔꿈치 x 0.46,
## 손목 x 0.71, 골반 0.95, 무릎 0.54, 발목 0.09.

const SHADER := preload("res://scripts/shaders/gear.gdshader")
const CLOTH_SHADER := preload("res://scripts/shaders/gear_cloth.gdshader")

## 새 옷 모양 id (CharacterBuild.STYLE_ORDER 에 이어 붙인다)
const STYLES := ["guard", "gale", "pilgrim", "mech"]
## 예전 모양 중 이 옷 조각으로 입히는 부위 (격투가: 흰 도복 + 손 붕대, 맨발은 그대로)
const GEAR_PARTS := {"brawler": ["torso", "arms", "legs"]}
## 도형 몸(고품질 몸을 끈 때)에서 대신 쓰는 예전 모양
const SHAPE_FALLBACK := {"guard": "knight", "gale": "shadow", "pilgrim": "monk", "mech": "heavy"}
## 장신구(등) 칸
const BACK_ORDER := ["none", "cape", "scarf", "tails"]
const BACK_NAMES := ["없음", "짧은 망토", "긴 목도리", "허리 천"]

## 색 (선형으로 바꿔 넣는다). acc = 캐릭터 색
const WHITE := Color(0.9, 0.89, 0.86)
const GOLD := Color(0.86, 0.64, 0.26)
const CHAR := Color(0.13, 0.14, 0.16)
const LIGHT := Color(0.8, 0.79, 0.75)
const CREAM := Color(0.86, 0.8, 0.68)
const SAND := Color(0.66, 0.55, 0.4)
const LEATHER := Color(0.36, 0.22, 0.13)
const GRAPHITE := Color(0.3, 0.32, 0.36)
const STEEL := Color(0.66, 0.68, 0.72)
const SUIT := Color(0.17, 0.18, 0.2)
const OFFWHITE := Color(0.93, 0.91, 0.86)
const RUST := Color(0.6, 0.27, 0.18)

## 미리 구운 조각 메시 자리. 끄면 매번 새로 만든다 (굽기·옷 다듬기용)
const BAKED_DIR := "res://assets/outfits/"
static var use_baked := true
static var _bases := {}       # 몸 모양 번호 → 몸 메시 정보 (한 번만 계산)
static var _cache := {}       # 조각 key → ArrayMesh


# ---------------- 조각 표 ----------------

## 부위 하나의 옷 조각들. 조각: {key, clip: (p, region)->float, t: float|Callable, mat: Dictionary, fp: 1인칭에도}
static func pieces(style: String, part: String) -> Array:
	var out := []
	match style + ":" + part:
		# ---- 하늘 근위대: 흰 판갑 + 금 테두리 + 색 천 ----
		"guard:torso":
			out.append(_pc("suit_torso", _torso_clip(0.9, 1.53), 0.006, _cloth("acc_dark")))
			# 가슴판: 앞뒤를 감싸는 흉갑, 아래 배는 겹친 판 3장
			out.append(_pc("guard_cuirass", func(p, _r): return minf(_slab(p.y, 1.13, 1.47), 0.165 - absf(p.x)),
					func(p): return 0.024 + 0.014 * _bump(p.y, 1.33, 0.12) * maxf(p.z, 0.0) / 0.12,
					_plate(WHITE, GOLD, 0.012, Vector3.UP, 0.0)))
			out.append(_pc("guard_faulds", func(p, _r): return minf(_slab(p.y, 0.98, 1.15), 0.16 - absf(p.x)), 0.02,
					_plate(WHITE, GOLD, 0.008, Vector3.UP, 0.055, 1.0)))
			# 목 가리개 (금)
			out.append(_pc("guard_gorget", func(p, _r): return minf(_slab(p.y, 1.45, 1.535), 0.12 - absf(p.x)), 0.03,
					_plate(GOLD, WHITE, 0.0, Vector3.UP, 0.0, 0.0, 0.85)))
			# 허리띠 (가죽 + 금 테)
			out.append(_pc("guard_belt", func(p, _r): return minf(_slab(p.y, 0.95, 1.0), 0.2 - absf(p.x)), 0.03,
					_plate(LEATHER, GOLD, 0.006, Vector3.UP, 0.0, 0.0, 0.0, 0.6)))
		"guard:arms":
			out.append(_pc("suit_arms", _arm_clip(0.2, 0.69), 0.006, _cloth("acc_dark"), true))
			# 왼쪽 어깨만 큰 어깨 갑옷 (두 겹), 오른쪽은 작은 것
			# (영웅 실루엣: 어깨 갑옷을 크고 두껍게 해서 어깨가 넓어 보이게)
			out.append(_pc("guard_pauldron_l", func(p, _r): return minf(_sphere(p, Vector3(0.23, 1.47, -0.05), 0.2), p.y - 1.31 - (p.x - 0.2) * 0.25) if p.x > 0.0 else -1.0,
					func(p): return 0.04 + 0.045 * clampf((p.y - 1.31) / 0.2, 0.0, 1.0), _plate(WHITE, GOLD, 0.014, Vector3(0.2, 1, 0), 0.06)))
			out.append(_pc("guard_pauldron_l2", func(p, _r): return minf(_sphere(p, Vector3(0.25, 1.5, -0.05), 0.12), p.y - 1.42) if p.x > 0.0 else -1.0,
					0.105, _plate(WHITE, GOLD, 0.012, Vector3.UP, 0.0)))
			out.append(_pc("guard_pauldron_r", func(p, _r): return minf(_sphere(p, Vector3(-0.23, 1.48, -0.05), 0.15), p.y - 1.38) if p.x < 0.0 else -1.0,
					0.05, _plate(WHITE, GOLD, 0.012, Vector3.UP, 0.0)))
			# 팔뚝 갑옷 (금 테)
			out.append(_pc("guard_vambrace", _arm_clip(0.5, 0.675), func(p): return 0.016 + 0.012 * clampf((absf(p.x) - 0.5) / 0.17, 0, 1),
					_plate(WHITE, GOLD, 0.01, Vector3.RIGHT, 0.0), true))
			out.append(_pc("glove_dark", _arm_clip(0.69, 1.0), 0.004, _cloth(LEATHER, 0.75), true))
		"guard:legs":
			out.append(_pc("suit_legs", _legs_clip(0.1, 1.0), 0.006, _cloth("acc_dark")))
			# 허벅지 앞 판 (늘어진 판 두 장)
			out.append(_pc("guard_tasset", func(p, _r): return minf(minf(_slab(p.y, 0.7, 0.96), p.z + 0.01), _slab(absf(p.x), 0.03, 0.2)),
					0.022, _plate(WHITE, GOLD, 0.01, Vector3.UP, 0.13)))
			# 무릎 받이 (금)
			out.append(_pc("guard_knee", func(p, _r): return _sphere(p, Vector3(signf(p.x) * 0.114, 0.55, 0.06), 0.06), 0.02,
					_plate(GOLD, WHITE, 0.0, Vector3.UP, 0.0, 0.0, 0.85)))
		"guard:feet":
			out.append(_pc("guard_greave", func(p, _r): return _slab(p.y, 0.02, 0.44), func(p): return 0.014 + 0.01 * clampf(p.z / 0.1, 0, 1),
					_plate(WHITE, GOLD, 0.01, Vector3.UP, 0.1)))
			out.append(_pc("sole_dark", func(p, _r): return 0.035 - p.y, 0.016, _cloth(CHAR, 0.8)))

		# ---- 격투가: 흰 도복 (반팔, V 깃, 색 띠) + 손 붕대 ----
		"brawler:torso":
			# 웃옷: 엉덩이까지 내려오고 앞은 V 로 파였다
			out.append(_pc("dobok_top", func(p, _r): return minf(_torso_clip(0.9, 1.53).call(p, _r), maxf(_dobok_v(p), 0.015 - p.z)),
					0.014, _cloth(OFFWHITE, 0.9), false, 4))
			# 띠 (캐릭터 색)
			out.append(_pc("dobok_belt", func(p, _r): return minf(_slab(p.y, 0.95, 1.01), 0.2 - absf(p.x)), 0.024,
					_plate("acc", "acc_dark", 0.006, Vector3.UP, 0.0, 0.0, 0.0, 0.8, 0)))
		"brawler:arms":
			# 반팔: 어깨에서 팔꿈치 위까지, 넉넉하게
			out.append(_pc("dobok_sleeve", _arm_clip(0.17, 0.37), 0.018, _cloth(OFFWHITE, 0.9), true, 4))
			# 손 붕대: 팔뚝 끝에서 손가락 마디까지 감은 줄
			out.append(_pc("brawler_wrap", _arm_clip(0.6, 0.8), 0.007, _wrap(CREAM, Vector3.RIGHT, 0.016), true, 3))
		"brawler:legs":
			# 바지: 발목 위까지 넉넉하게
			out.append(_pc("dobok_pants", _legs_clip(0.13, 1.0), 0.016, _cloth(OFFWHITE, 0.9), false, 4))

		# ---- 질풍: 몸에 붙는 먹색 전투복 + 색 띠 + 밝은 감개 ----
		"gale:torso":
			out.append(_pc("suit_torso_dark", _torso_clip(0.9, 1.6), 0.006, _cloth(CHAR, 0.82)))
			# 가슴을 비스듬히 가로지르는 색 띠 (왼쪽 어깨 → 오른쪽 허리)
			out.append(_pc("gale_sash", func(p, _r): return minf(0.045 - absf(p.y - 1.2 - p.x * 1.1), _torso_clip(0.92, 1.52).call(p, _r)), 0.011,
					_plate("acc", "acc_light", 0.006, Vector3.UP, 0.0, 0.0, 0.0, 0.55, 0)))
			# 높은 깃 (색)
			out.append(_pc("gale_collar", func(p, _r): return minf(_slab(p.y, 1.48, 1.6), 0.11 - absf(p.x)), 0.014,
					_plate("acc", "acc_light", 0.006, Vector3.UP, 0.0, 0.0, 0.0, 0.55, 0)))
			out.append(_pc("gale_belt", func(p, _r): return minf(_slab(p.y, 0.95, 1.01), 0.2 - absf(p.x)), 0.016,
					_plate(LIGHT, "acc", 0.008, Vector3.UP, 0.0, 0.0, 0.0, 0.6, 0)))
		"gale:arms":
			out.append(_pc("suit_arms_dark", _arm_clip(0.2, 0.69), 0.006, _cloth(CHAR, 0.82), true))
			# 위팔 바깥 색 줄
			out.append(_pc("gale_stripe", func(p, _r): return minf(_arm_clip(0.24, 0.44).call(p, _r), 0.022 - absf(p.y - 1.49)), 0.009,
					_plate("acc", "acc", 0.0, Vector3.UP, 0.0, 0.0, 0.0, 0.55, 0), true))
			# 왼쪽 어깨 가죽 받이 (색 테) — 날렵한 옷에도 눈에 띄는 어깨 실루엣
			out.append(_pc("gale_shoulder", func(p, _r): return minf(_sphere(p, Vector3(0.23, 1.48, -0.04), 0.14), p.y - 1.38) if p.x > 0.0 else -1.0,
					0.04, _plate(LEATHER, "acc", 0.014, Vector3(0.2, 1, 0), 0.045, 0.0, 0.0, 0.6, 0)))
			# 팔뚝 감개
			out.append(_pc("gale_wrap_arm", _arm_clip(0.5, 0.7), 0.012, _wrap(LIGHT, Vector3.RIGHT, 0.024), true))
			out.append(_pc("gale_glove", _arm_clip(0.7, 1.0), 0.004, _cloth(CHAR, 0.8), true))
		"gale:legs":
			out.append(_pc("suit_legs_dark", _legs_clip(0.1, 1.0), 0.006, _cloth(CHAR, 0.82)))
			# 허벅지 바깥 색 줄
			out.append(_pc("gale_leg_stripe", func(p, _r): return minf(minf(_slab(p.y, 0.5, 0.92), _slab(absf(p.x), 0.13, 0.3)), 0.02 - absf(p.z + 0.01)), 0.009,
					_plate("acc", "acc", 0.0, Vector3.UP, 0.0, 0.0, 0.0, 0.55, 0)))
			# 정강이 감개
			out.append(_pc("gale_wrap_leg", _legs_clip(0.1, 0.42), 0.014, _wrap(LIGHT, Vector3.UP, 0.028)))
		"gale:feet":
			out.append(_pc("gale_shoe", func(p, _r): return 0.11 - p.y, 0.013, _plate(CHAR, "acc", 0.016, Vector3.UP, 0.0, 0.0, 0.0, 0.7, 0)))

		# ---- 노을 순례자: 겹쳐 입은 크림색 천 + 색 허리띠 + 가죽 감개 ----
		"pilgrim:torso":
			out.append(_pc("pilgrim_tunic", _torso_clip(0.86, 1.52), 0.014, _cloth(OFFWHITE), false, 4))
			# 앞에서 엇갈려 여민 겉자락 (오른쪽 위 → 왼쪽 아래), 테두리는 모래색
			out.append(_pc("pilgrim_wrap", func(p, _r): return minf(_torso_clip(0.9, 1.5).call(p, _r), minf(p.z + 0.02, (p.y - 1.25) * 0.9 - p.x)),
					0.024, _plate(RUST, CREAM, 0.018, Vector3.UP, 0.0, 0.0, 0.0, 0.85, 0), false, 4))
			# 넓은 허리띠 (색, 감은 무늬)
			out.append(_pc("pilgrim_sash", func(p, _r): return minf(_slab(p.y, 0.93, 1.08), 0.2 - absf(p.x)), 0.03, _wrap("acc", Vector3.UP, 0.04)))
		"pilgrim:arms":
			# 팔꿈치 쪽으로 넓어지는 소매
			out.append(_pc("pilgrim_sleeve", _arm_clip(0.19, 0.53), func(p): return 0.012 + 0.03 * clampf((absf(p.x) - 0.3) / 0.23, 0, 1),
					_plate(RUST, CREAM, 0.016, Vector3.UP, 0.0, 0.0, 0.0, 0.85, 0), true, 4))
			# 어깨를 덮는 짧은 숄 (겉자락과 같은 천, 모래색 테)
			out.append(_pc("pilgrim_shoulder", func(p, _r): return minf(_sphere(p, Vector3(signf(p.x) * 0.2, 1.47, -0.03), 0.16), p.y - 1.35),
					0.04, _plate(RUST, CREAM, 0.02, Vector3.UP, 0.0, 0.0, 0.0, 0.85, 0), false, 4))
			out.append(_pc("pilgrim_wrist", _arm_clip(0.55, 0.71), 0.011, _wrap(LEATHER, Vector3.RIGHT, 0.022), true))
		"pilgrim:legs":
			# 아래로 갈수록 넉넉한 바지 (다리 안쪽은 덜 부풀린다)
			out.append(_pc("pilgrim_pants", _legs_clip(0.28, 1.0), func(p): return 0.012 + 0.03 * clampf((0.75 - p.y) / 0.45, 0, 1) * clampf((absf(p.x) - 0.06) / 0.08, 0.25, 1),
					_cloth(SAND)))
			out.append(_pc("pilgrim_ankle", _legs_clip(0.1, 0.3), 0.018, _wrap(LEATHER, Vector3.UP, 0.03)))
		"pilgrim:feet":
			out.append(_pc("pilgrim_shoe", func(p, _r): return 0.1 - p.y, 0.008, _plate(LEATHER, SAND, 0.01, Vector3.UP, 0.0, 0.0, 0.0, 0.7, 0)))

		# ---- 수정 기갑: 흑연 판 + 밝은 판 + 캐릭터 색으로 빛나는 이음선 ----
		"mech:torso":
			out.append(_pc("suit_torso_black", _torso_clip(0.9, 1.56), 0.005, _cloth(SUIT, 0.78)))
			out.append(_pc("mech_chest", func(p, _r): return minf(minf(_slab(p.y, 1.17, 1.47), 0.16 - absf(p.x)), 0.02 - (p.y - 1.47) * 0.0 + p.z + 0.08),
					func(p): return 0.028 + 0.01 * _bump(p.y, 1.32, 0.12), _glow_plate(STEEL, Vector3.RIGHT, 0.09, 0.0)))
			out.append(_pc("mech_back", func(p, _r): return minf(minf(_slab(p.y, 1.17, 1.47), 0.15 - absf(p.x)), -0.02 - p.z),
					0.03, _glow_plate(STEEL, Vector3.UP, 0.1, 0.02)))
			out.append(_pc("mech_abs", func(p, _r): return minf(_slab(p.y, 0.98, 1.15), 0.13 - absf(p.x)), 0.018, _glow_plate(GRAPHITE, Vector3.UP, 0.056, 0.0)))
			# 가슴 가운데 빛나는 핵
			out.append(_pc("mech_core", func(p, _r): return _sphere(p, Vector3(0, 1.33, 0.14), 0.045), 0.05, _core()))
			out.append(_pc("mech_collar", func(p, _r): return minf(_slab(p.y, 1.46, 1.55), 0.12 - absf(p.x)), 0.026, _glow_plate(GRAPHITE, Vector3.UP, 0.0, 0.0)))
		"mech:arms":
			out.append(_pc("suit_arms_black", _arm_clip(0.2, 0.69), 0.005, _cloth(SUIT, 0.78), true))
			out.append(_pc("mech_shoulder", func(p, _r): return minf(_sphere(p, Vector3(signf(p.x) * 0.24, 1.48, -0.04), 0.16), p.y - 1.38), 0.065,
					_glow_plate(GRAPHITE, Vector3.RIGHT, 0.07, 0.25)))
			out.append(_pc("mech_upper", _arm_clip(0.3, 0.43), 0.02, _glow_plate(STEEL, Vector3.RIGHT, 0.0, 0.0), true))
			out.append(_pc("mech_gauntlet", _arm_clip(0.49, 0.69), func(p): return 0.022 + 0.014 * clampf((absf(p.x) - 0.49) / 0.2, 0, 1),
					_glow_plate(GRAPHITE, Vector3.RIGHT, 0.08, 0.5), true))
			out.append(_pc("mech_glove", _arm_clip(0.69, 1.0), 0.006, _plate(STEEL, GRAPHITE, 0.0, Vector3.UP, 0.0, 0.0, 0.6, 0.45, 3), true))
		"mech:legs":
			out.append(_pc("suit_legs_black", _legs_clip(0.1, 1.0), 0.005, _cloth(SUIT, 0.78)))
			out.append(_pc("mech_thigh", func(p, _r): return minf(_slab(p.y, 0.62, 0.9), p.z + 0.03), 0.024, _glow_plate(STEEL, Vector3.UP, 0.0, 0.0)))
			out.append(_pc("mech_knee", func(p, _r): return _sphere(p, Vector3(signf(p.x) * 0.114, 0.55, 0.07), 0.07), 0.034, _glow_plate(GRAPHITE, Vector3.UP, 0.0, 0.0)))
		"mech:feet":
			out.append(_pc("mech_shin", func(p, _r): return _slab(p.y, 0.1, 0.47), func(p): return 0.018 + 0.016 * clampf(p.z / 0.1, 0, 1),
					_glow_plate(STEEL, Vector3.UP, 0.0, 0.0)))
			out.append(_pc("mech_boot", func(p, _r): return 0.11 - p.y, 0.022, _glow_plate(GRAPHITE, Vector3.UP, 0.0, 0.0)))
		# ---- 장신구에 딸린 조각 ----
		"scarf:back":
			# 목에 두껍게 감은 목도리 (꼬리는 ClothRig)
			out.append(_pc("scarf_wrap", func(p, _r): return minf(_slab(p.y, 1.45, 1.585), 0.1 - Vector2(p.x, (p.z + 0.03) * 1.15).length()),
					func(p): return 0.03 + 0.012 * clampf((1.53 - p.y) / 0.08, 0, 1), _wrap("acc", Vector3.UP, 0.035)))
	return out


## 모든 조각 (굽기용): [[모양, 부위], ...]
static func all_parts() -> Array:
	var out := []
	for st in STYLES:
		for part in ["torso", "arms", "legs", "feet"]:
			out.append([st, part])
	for st in GEAR_PARTS:
		for part in GEAR_PARTS[st]:
			out.append([st, part])
	for b in BACK_ORDER:
		out.append([b, "back"])
	return out


## 장신구(등)를 고르지 않았을 때 한 벌마다 어울리는 것
const SET_BACK := {"guard": "cape", "gale": "scarf", "pilgrim": "tails"}


static func _pc(key: String, clip: Callable, t, mat: Dictionary, fp := false, smooth := -1, rigid = null) -> Dictionary:
	if smooth < 0:
		# 판·신발은 많이, 몸에 붙는 천은 조금 (몸 굴곡이 살짝 남게)
		smooth = 2 if int(mat.get("pat", 0)) == 0 else 5
		if key.contains("shoe") or key.contains("boot") or key.contains("sole") or key.contains("greave"):
			smooth = 40
	if rigid == null:
		rigid = RIGID.get(key, null)
	# 어깨 판은 뼈 무게를 넓게 고르게 펴서 팔을 내려도 찌그러지지 않게
	var ws := 8 if key.contains("pauldron") or key.contains("shoulder") else 3
	return {"key": key, "clip": clip, "t": t, "mat": mat, "fp": fp, "smooth": smooth, "rigid": rigid, "wsmooth": ws}


## 단단한 판: 조각 → [[뼈, 무게], ...] (팔다리 뼈는 왼쪽/오른쪽을 저절로 붙인다)
const RIGID := {
	"guard_cuirass": [["spine_03", 1.0]], "guard_gorget": [["spine_03", 1.0]], "guard_belt": [["pelvis", 1.0]],
	"guard_vambrace": [["lowerarm", 1.0]],
	"guard_tasset": [["thigh", 0.75], ["pelvis", 0.25]],
	"mech_chest": [["spine_03", 1.0]], "mech_back": [["spine_03", 1.0]], "mech_core": [["spine_03", 1.0]],
	"mech_collar": [["spine_03", 1.0]],
	"mech_upper": [["upperarm", 1.0]], "mech_gauntlet": [["lowerarm", 1.0]], "mech_thigh": [["thigh", 1.0]],
"gale_belt": [["pelvis", 1.0]], "pilgrim_sash": [["pelvis", 0.6], ["spine_01", 0.4]],
}


# 자르는 함수 도우미 (안쪽 +, 단위 m)
static func _slab(v: float, lo: float, hi: float) -> float:
	return minf(v - lo, hi - v)


static func _sphere(p: Vector3, c: Vector3, r: float) -> float:
	return r - p.distance_to(c)


## 도복 앞 V 파임: 0 보다 크면 옷, 작으면 파인 곳 (가슴 가운데 1.39 에서 목 옆으로 올라감)
static func _dobok_v(p: Vector3) -> float:
	return 1.39 + absf(p.x) * 1.3 - p.y


static func _bump(v: float, c: float, w: float) -> float:
	var d := (v - c) / w
	return maxf(0.0, 1.0 - d * d)


## 몸통 (팔은 어깨 관절 조금 안쪽까지, 다리는 빼고)
static func _torso_clip(lo: float, hi: float) -> Callable:
	return func(p: Vector3, r: String) -> float:
		if r == "head" or (r == "legs" and p.y < lo + 0.05):
			return -1.0
		return minf(_slab(p.y, lo, hi), 0.205 - absf(p.x))


## 팔: 어깨에서 |x| 로 (T 자세라 팔은 옆으로 뻗어 있다)
static func _arm_clip(lo: float, hi: float) -> Callable:
	return func(p: Vector3, r: String) -> float:
		if r == "arms" or r == "torso" and p.y > 1.32:
			return _slab(absf(p.x), lo, hi)
		return -1.0


## 다리 (발목 위 lo 부터 허리 hi 까지)
static func _legs_clip(lo: float, hi: float) -> Callable:
	return func(p: Vector3, r: String) -> float:
		if r == "arms" or r == "head" or (r == "feet" and lo > 0.12):
			return -1.0
		return minf(_slab(p.y, lo, hi), 0.24 - absf(p.x))


# 재질 정의
static func _cloth(col, rough := 0.85) -> Dictionary:
	return {"base": col, "pat": 0, "rough": rough}


static func _plate(col, trim, tw: float, gdir: Vector3, gstep: float, goff := 0.0, tmetal := 0.9, rough := 0.34, pat := 1) -> Dictionary:
	return {"base": col, "trim": trim, "tw": tw, "tm": tmetal, "gdir": gdir, "gstep": gstep, "goff": goff,
		"rough": rough, "metal": 0.12 if pat == 1 else 0.0, "pat": pat}


static func _wrap(col, dir: Vector3, step: float) -> Dictionary:
	return {"base": col, "pat": 2, "gdir": dir, "gstep": step, "rough": 0.9}


static func _glow_plate(col, gdir: Vector3, gstep: float, goff: float) -> Dictionary:
	return {"base": col, "trim": "acc_glow", "tw": 0.0045, "tm": 0.2, "gdir": gdir, "gstep": gstep, "goff": goff,
		"rough": 0.4, "metal": 0.35, "pat": 1, "glow": true, "gw": 0.0035}


static func _core() -> Dictionary:
	return {"base": "acc_glow", "trim": GRAPHITE, "tw": 0.012, "tm": 0.6, "rough": 0.2, "pat": 3, "glow": true, "core": true}


# ---------------- 재질 ----------------

static func material(d: Dictionary, acc: Color, cloth := false) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = CLOTH_SHADER if cloth else SHADER
	var gamma := RenderingServer.get_rendering_device() == null
	sm.set_shader_parameter("gamma_space", gamma)
	sm.set_shader_parameter("base_col", _col(d.get("base", WHITE), acc).srgb_to_linear())
	sm.set_shader_parameter("trim_col", _col(d.get("trim", GOLD), acc).srgb_to_linear())
	sm.set_shader_parameter("trim_w", float(d.get("tw", 0.0)))
	sm.set_shader_parameter("trim_metal", float(d.get("tm", 0.0)))
	sm.set_shader_parameter("trim_rough", 0.3)
	sm.set_shader_parameter("metal", float(d.get("metal", 0.0)))
	sm.set_shader_parameter("rough", float(d.get("rough", 0.7)))
	sm.set_shader_parameter("pattern", int(d.get("pat", 0)))
	sm.set_shader_parameter("groove_dir", d.get("gdir", Vector3.UP))
	sm.set_shader_parameter("groove_step", float(d.get("gstep", 0.0)))
	sm.set_shader_parameter("groove_off", float(d.get("goff", 0.0)))
	sm.set_shader_parameter("groove_w", float(d.get("gw", 0.004)))
	sm.set_shader_parameter("inner_dark", cloth)
	if d.get("glow", false):
		var g := _glow_col(acc)
		sm.set_shader_parameter("groove_glow", d.get("gstep", 0.0) > 0.0)
		sm.set_shader_parameter("glow_col", Color(g.r, g.g, g.b, 1.1))
		if d.get("core", false):
			sm.set_shader_parameter("glow_col", Color(g.r, g.g, g.b, 0.0))
			sm.set_shader_parameter("base_col", g * 2.5)
			sm.set_shader_parameter("rough", 0.15)
	return sm


static func _glow_col(acc: Color) -> Color:
	# 어두운 색(먹색 등)도 잘 빛나게 밝고 진하게
	var c := Color.from_hsv(acc.h, clampf(acc.s * 1.1, 0.35, 0.9), 1.0)
	if acc.s < 0.2:
		c = Color(0.55, 0.85, 1.0)
	return c.srgb_to_linear()


static func _col(v, acc: Color) -> Color:
	if v is Color:
		return v
	match str(v):
		"acc":
			return acc
		"acc_dark":
			return acc.darkened(0.35)
		"acc_light":
			return acc.lightened(0.35)
		"acc_glow":
			return Color.from_hsv(acc.h, clampf(acc.s * 1.1, 0.35, 0.9), 1.0)
	return WHITE


# ---------------- 몸 정보 ----------------

## 몸 메시의 정점 정보와, 같은 자리 정점을 묶은 매끈한 법선
static func _base_info(body: Mesh, skin: Skin, sm: SkinModel) -> Dictionary:
	if _bases.has(sm.body):
		return _bases[sm.body]
	var a := body.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	# 같은 자리 정점 묶기
	var weld := PackedInt32Array()
	weld.resize(verts.size())
	var keyed := {}
	var wpos := PackedVector3Array()
	var wfirst := PackedInt32Array()
	for v in verts.size():
		var k := Vector3i((verts[v] * 20000.0).round())
		if keyed.has(k):
			weld[v] = keyed[k]
		else:
			keyed[k] = wpos.size()
			weld[v] = wpos.size()
			wpos.append(verts[v])
			wfirst.append(v)
	# 면 법선의 방향(감는 순서) 확인 + 묶음마다 매끈한 법선
	var vn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var wn := PackedVector3Array()
	wn.resize(wpos.size())
	var sgn := 0.0
	for t in range(0, idx.size(), 3):
		var p0 := verts[idx[t]]
		var c := (verts[idx[t + 1]] - p0).cross(verts[idx[t + 2]] - p0)
		sgn += c.dot(vn[idx[t]])
		for j in 3:
			wn[weld[idx[t + j]]] += c
	var s := 1.0 if sgn >= 0.0 else -1.0
	for i in wn.size():
		wn[i] = (wn[i] * s).normalized()
	# 묶음마다 부위
	var wreg := PackedStringArray()
	wreg.resize(wpos.size())
	for i in wpos.size():
		var v := wfirst[i]
		var best := -1.0
		var bi := 0
		for j in per:
			if weights[v * per + j] > best:
				best = weights[v * per + j]
				bi = bones[v * per + j]
		wreg[i] = sm._region(String(skin.get_bind_name(bi)) if bi < skin.get_bind_count() else "")
	# 삼각형을 묶음 번호로
	var tris := PackedInt32Array()
	tris.resize(idx.size())
	for i in idx.size():
		tris[i] = weld[idx[i]]
	# 옷 조각 표의 자리(남자 몸 기준 좌표)에서 볼 자리. 여자 몸은 정점마다 뼈 무게대로
	# (남자 뼈 자리 - 여자 뼈 자리)만큼 옮겨 본다: 어깨·허리·무릎 높이가 맞아 같은 옷이 같은 곳에 생긴다
	var cpos := wpos
	if sm.body != 0:
		cpos = PackedVector3Array()
		cpos.resize(wpos.size())
		var shift := _bone_shift(skin, sm.skeleton)
		for i in wpos.size():
			var v := wfirst[i]
			var d := Vector3.ZERO
			for j in per:
				var w := weights[v * per + j]
				if w > 0.0:
					d += shift.get(bones[v * per + j], Vector3.ZERO) * w
			cpos[i] = wpos[i] + d
	var info := {"pos": wpos, "cpos": cpos, "n": wn, "reg": wreg, "first": wfirst, "bones": bones, "weights": weights,
		"per": per, "tris": tris, "sign": s}
	_bases[sm.body] = info
	return info


## 몸 메시의 뼈 번호(skin bind) → 남자 몸 뼈 자리 - 이 몸 뼈 자리 (쉬는 자세)
static func _bone_shift(skin: Skin, skel: Skeleton3D) -> Dictionary:
	var out := {}
	for bi in skin.get_bind_count():
		var bn := skin.get_bind_name(bi)
		var a := skel.find_bone(bn)
		if a >= 0:
			out[bi] = SkinModel.male_rest(bn) - skel.get_bone_global_rest(a).origin
	return out


## 미리 구운 조각 이름 (여자 몸은 앞에 f_)
static func baked_key(key: String, body: int) -> String:
	return key if body == 0 else "f_" + key


# ---------------- 조각 만들기 ----------------

## 조각 메시 (몸의 뼈 무게 그대로). 남는 게 없으면 null
static func build_piece(pc: Dictionary, body: Mesh, skin: Skin, sm: SkinModel) -> ArrayMesh:
	var key: String = baked_key(pc.key, sm.body)
	if _cache.has(key):
		return _cache[key]
	# 미리 구워 둔 메시 (tests/bake_outfits.gd). 옷 모양을 바꾸면 다시 구울 것
	if use_baked and ResourceLoader.exists(BAKED_DIR + key + ".res"):
		var baked: ArrayMesh = load(BAKED_DIR + key + ".res")
		_cache[key] = baked
		return baked
	var B := _base_info(body, skin, sm)
	var pos: PackedVector3Array = B.pos
	var cpos: PackedVector3Array = B.cpos
	var nrm: PackedVector3Array = B.n
	var reg: PackedStringArray = B.reg
	var first: PackedInt32Array = B.first
	var bones: PackedInt32Array = B.bones
	var weights: PackedFloat32Array = B.weights
	var per: int = B.per
	var tris: PackedInt32Array = B.tris
	var clip: Callable = pc.clip
	var tf = pc.t
	var f := PackedFloat32Array()
	f.resize(pos.size())
	for i in pos.size():
		f[i] = clip.call(cpos[i], reg[i])

	var o_pos := PackedVector3Array()
	var o_n := PackedVector3Array()
	var o_uv := PackedVector2Array()
	var o_uv2 := PackedVector2Array()
	var o_b := PackedInt32Array()
	var o_w := PackedFloat32Array()
	var o_rest := PackedVector3Array()   # 부풀리기 전 자리 (턱 만들 때)
	var o_t := PackedFloat32Array()      # 두께
	var o_idx := PackedInt32Array()
	var map := {}   # 묶음 번호 또는 "a_b" → 새 정점 번호

	var add_vert := func(p: Vector3, n: Vector3, e: float, bw: Array, cp: Vector3) -> int:
		o_t.append(tf.call(cp) if tf is Callable else float(tf))
		o_pos.append(p)
		o_n.append(n)
		o_uv.append(Vector2(cp.x, cp.y))
		o_uv2.append(Vector2(cp.z, e))
		for j in 4:
			o_b.append(bw[j][0])
			o_w.append(bw[j][1])
		return o_pos.size() - 1

	var weights_of := func(w: int) -> Array:
		var v := first[w]
		var out := []
		for j in per:
			out.append([bones[v * per + j], weights[v * per + j]])
		return out

	var get_v := func(w: int) -> int:
		if map.has(w):
			return map[w]
		var bw: Array = weights_of.call(w)
		bw.sort_custom(func(x, y): return x[1] > y[1])
		var i: int = add_vert.call(pos[w], nrm[w], f[w], bw.slice(0, 4), cpos[w])
		map[w] = i
		return i

	var get_cut := func(a: int, b: int) -> int:
		var k := Vector2i(mini(a, b), maxi(a, b))
		if map.has(k):
			return map[k]
		var t := f[a] / (f[a] - f[b])
		var p := pos[a].lerp(pos[b], t)
		var n := nrm[a].lerp(nrm[b], t).normalized()
		var acc := {}
		for pair in weights_of.call(a):
			acc[pair[0]] = acc.get(pair[0], 0.0) + pair[1] * (1.0 - t)
		for pair in weights_of.call(b):
			acc[pair[0]] = acc.get(pair[0], 0.0) + pair[1] * t
		var bw := []
		for bi in acc:
			bw.append([bi, acc[bi]])
		bw.sort_custom(func(x, y): return x[1] > y[1])
		bw = bw.slice(0, 4)
		var sum := 0.0
		for e in bw:
			sum += e[1]
		while bw.size() < 4:
			bw.append([0, 0.0])
		for e in bw:
			e[1] = e[1] / maxf(sum, 1e-6)
		var i: int = add_vert.call(p, n, 0.0, bw, cpos[a].lerp(cpos[b], t))
		map[k] = i
		return i

	for t in range(0, tris.size(), 3):
		var tv := [tris[t], tris[t + 1], tris[t + 2]]
		var ins := 0
		for w in tv:
			if f[w] > 0.0:
				ins += 1
		if ins == 0:
			continue
		var poly := []
		if ins == 3:
			poly = [get_v.call(tv[0]), get_v.call(tv[1]), get_v.call(tv[2])]
		else:
			for j in 3:
				var a: int = tv[j]
				var b: int = tv[(j + 1) % 3]
				if f[a] > 0.0:
					poly.append(get_v.call(a))
				if (f[a] > 0.0) != (f[b] > 0.0):
					poly.append(get_cut.call(a, b))
		for j in range(1, poly.size() - 1):
			o_idx.append(poly[0])
			o_idx.append(poly[j])
			o_idx.append(poly[j + 1])
	if o_idx.is_empty():
		_cache[key] = null
		return null

	# 변 목록 (한 삼각형에만 쓰인 변 = 가장자리)
	var edges := {}
	for t in range(0, o_idx.size(), 3):
		for j in 3:
			var a := o_idx[t + j]
			var b := o_idx[t + (j + 1) % 3]
			var k := Vector2i(mini(a, b), maxi(a, b))
			if edges.has(k):
				edges[k] = null
			else:
				edges[k] = [a, b, o_idx[t + (j + 2) % 3]]
	var s: float = B.sign
	var nv := o_pos.size()
	# 매끈하게 (근육·발가락 같은 몸 굴곡을 지운다). 가장자리 점은 가장자리끼리만 맞춰 선이 고르게.
	var iters: int = pc.get("smooth", 2)
	if iters > 0:
		var on_edge := PackedByteArray()
		on_edge.resize(nv)
		for k in edges:
			if edges[k] != null:
				on_edge[k.x] = 1
				on_edge[k.y] = 1
		var nb := []
		nb.resize(nv)
		for i in nv:
			nb[i] = PackedInt32Array()
		for k in edges:
			var a: int = k.x
			var b: int = k.y
			if on_edge[a] == 1 and on_edge[b] == 1 and edges[k] == null:
				continue   # 가장자리 점끼리지만 안쪽 변: 가장자리 선만 따라간다
			if on_edge[a] == 0 or on_edge[b] == 1:
				nb[a].append(b)
			if on_edge[b] == 0 or on_edge[a] == 1:
				nb[b].append(a)
		for it in iters * 2:
			var lam := 0.5 if it % 2 == 0 else -0.53   # 줄어들지 않게 (Taubin)
			var nxt := o_pos.duplicate()
			for i in nv:
				var list: PackedInt32Array = nb[i]
				if list.is_empty():
					continue
				var avg := Vector3.ZERO
				for q in list:
					avg += o_pos[q]
				avg /= list.size()
				nxt[i] = o_pos[i] + (avg - o_pos[i]) * lam
			o_pos = nxt
		# 법선 다시
		var nn := PackedVector3Array()
		nn.resize(nv)
		for t in range(0, o_idx.size(), 3):
			var c := (o_pos[o_idx[t + 1]] - o_pos[o_idx[t]]).cross(o_pos[o_idx[t + 2]] - o_pos[o_idx[t]]) * s
			for j in 3:
				nn[o_idx[t + j]] += c
		for i in nv:
			if nn[i].length() > 1e-9:
				o_n[i] = nn[i].normalized()
	# 뼈 무게: 두꺼운 판은 한두 뼈에 단단히 (어깨·엉덩이에서 찌그러지지 않게), 나머지는 이웃과 고르게
	var rigid = pc.get("rigid", null)
	if rigid != null:
		var bind_idx := {}
		for bi in skin.get_bind_count():
			bind_idx[String(skin.get_bind_name(bi))] = bi
		for i in nv:
			var side := "l" if o_uv[i].x > 0.0 else "r"
			for j in 4:
				o_b[i * 4 + j] = 0
				o_w[i * 4 + j] = 0.0
			var q := 0
			for rw in rigid:
				var bn: String = rw[0]
				if bn in ["upperarm", "lowerarm", "clavicle", "thigh", "calf", "foot", "hand"]:
					bn += "_" + side
				o_b[i * 4 + q] = bind_idx.get(bn, 0)
				o_w[i * 4 + q] = rw[1]
				q += 1
	else:
		var wnb := []
		wnb.resize(nv)
		for i in nv:
			wnb[i] = PackedInt32Array()
		for k in edges:
			wnb[k.x].append(k.y)
			wnb[k.y].append(k.x)
		for it in int(pc.get("wsmooth", 3)):
			var cur := []
			cur.resize(nv)
			for i in nv:
				var d := {}
				for j in 4:
					var w := o_w[i * 4 + j]
					if w > 0.0:
						d[o_b[i * 4 + j]] = d.get(o_b[i * 4 + j], 0.0) + w
				cur[i] = d
			for i in nv:
				var acc := {}
				var own: Dictionary = cur[i]
				for bk in own:
					acc[bk] = own[bk] * 2.0
				for q in wnb[i]:
					var od: Dictionary = cur[q]
					for bk in od:
						acc[bk] = acc.get(bk, 0.0) + od[bk]
				var list := []
				for bk in acc:
					list.append([bk, acc[bk]])
				list.sort_custom(func(x, y): return x[1] > y[1])
				var sum := 0.0
				for j in mini(4, list.size()):
					sum += list[j][1]
				for j in 4:
					o_b[i * 4 + j] = list[j][0] if j < list.size() else 0
					o_w[i * 4 + j] = list[j][1] / sum if j < list.size() else 0.0
	# 무늬 자리는 매끈하게 한 뒤의 자리로 (홈이 곧게), 테두리는 가장자리까지 실제 거리로
	var dist := _edge_distance(o_pos, o_idx, edges)
	for i in nv:
		o_uv[i] = Vector2(o_pos[i].x, o_pos[i].y)
		o_uv2[i] = Vector2(o_pos[i].z, dist[i])
	# 부풀리기
	o_rest.resize(nv)
	for i in nv:
		o_rest[i] = o_pos[i] + o_n[i] * minf(0.0015, o_t[i])
		o_pos[i] = o_pos[i] + o_n[i] * o_t[i]
	# 가장자리 턱: 가장자리 변을 몸 쪽으로 내린다
	for k in edges:
		var e = edges[k]
		if e == null:
			continue
		var a: int = e[0]
		var b: int = e[1]
		var c: int = e[2]
		var dir := (o_pos[b] - o_pos[a])
		if dir.length() < 1e-6:
			continue
		var n := (o_n[a] + o_n[b]).normalized()
		var out_n := dir.cross(n).normalized()
		if out_n.dot(o_pos[c] - o_pos[a]) > 0.0:
			out_n = -out_n
		var quad := [a, b, -1, -1]
		var base := o_pos.size()
		for src in [a, b]:
			for top in [true, false]:
				o_pos.append(o_pos[src] if top else o_rest[src])
				o_rest.append(o_rest[src])
				o_n.append(out_n)
				o_uv.append(o_uv[src])
				o_uv2.append(Vector2(o_uv2[src].x, 0.0))
				for j in 4:
					o_b.append(o_b[src * 4 + j])
					o_w.append(o_w[src * 4 + j])
		# base+0 = a 위, +1 = a 아래, +2 = b 위, +3 = b 아래
		var t1 := [base, base + 2, base + 3]
		var t2 := [base, base + 3, base + 1]
		var g := (o_pos[t1[1]] - o_pos[t1[0]]).cross(o_pos[t1[2]] - o_pos[t1[0]])
		if g.length() > 1e-9 and g.dot(out_n) * s < 0.0:
			t1 = [base, base + 3, base + 2]
			t2 = [base, base + 1, base + 3]
		o_idx.append_array(PackedInt32Array(t1))
		o_idx.append_array(PackedInt32Array(t2))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = o_pos
	arrays[Mesh.ARRAY_NORMAL] = o_n
	arrays[Mesh.ARRAY_TEX_UV] = o_uv
	arrays[Mesh.ARRAY_TEX_UV2] = o_uv2
	arrays[Mesh.ARRAY_BONES] = o_b
	arrays[Mesh.ARRAY_WEIGHTS] = o_w
	arrays[Mesh.ARRAY_INDEX] = o_idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[key] = mesh
	return mesh


## 정점마다 가장 가까운 가장자리 선분까지 거리 (가까운 선분을 이웃에게 퍼뜨린다). 0.06 m 넘으면 그만
static func _edge_distance(pos: PackedVector3Array, idx: PackedInt32Array, edges: Dictionary) -> PackedFloat32Array:
	var nv := pos.size()
	var dist := PackedFloat32Array()
	dist.resize(nv)
	dist.fill(1.0)
	var seg := PackedInt32Array()     # 정점 → 가장 가까운 선분 번호
	seg.resize(nv)
	seg.fill(-1)
	var segs := []
	var nb := []
	nb.resize(nv)
	for i in nv:
		nb[i] = PackedInt32Array()
	for k in edges:
		nb[k.x].append(k.y)
		nb[k.y].append(k.x)
		if edges[k] != null:
			segs.append(k)
	var seg_d := func(i: int, si: int) -> float:
		var k: Vector2i = segs[si]
		var a := pos[k.x]
		var ab := pos[k.y] - a
		var t := clampf((pos[i] - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
		return pos[i].distance_to(a + ab * t)
	var queue := []
	for si in segs.size():
		var k: Vector2i = segs[si]
		for v in [k.x, k.y]:
			dist[v] = 0.0
			seg[v] = si
			queue.append(v)
	var head := 0
	while head < queue.size():
		var v: int = queue[head]
		head += 1
		for w in nb[v]:
			var d: float = seg_d.call(w, seg[v])
			if d < dist[w] - 1e-5 and d < 0.06:
				dist[w] = d
				seg[w] = seg[v]
				queue.append(w)
	return dist


## 옷 입히기: 부위마다 새 옷 조각을 만들어 SkinModel 뼈대에 붙인다.
## looks: 부위 → 모양 id. arms_only: 1인칭 팔 (fp 조각만, 팔 부분만 잘라서)
## only: 1인칭 다리처럼 그 부위(뼈 부위 이름)만 잘라 입힐 때
static func dress(sm: SkinModel, body: Mesh, skin: Skin, looks: Dictionary, acc: Color, arms_only: bool, only: Array = []) -> void:
	for part in ["torso", "arms", "legs", "feet", "back"]:
		var style: String = looks.get(part, "")
		if not style in STYLES and part != "back" and not part in GEAR_PARTS.get(style, []):
			continue
		for pc in pieces(style, part):
			if arms_only and not pc.fp:
				continue
			if not only.is_empty() and part not in ["legs", "feet"]:
				continue
			var mesh := build_piece(pc, body, skin, sm)
			if mesh == null:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Gear_" + pc.key
			mi.mesh = mesh
			mi.skin = skin
			sm.skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
			if arms_only:
				var cut := sm._cut(mi, ["arms"], "gear_" + pc.key)
				if cut == null:
					mi.free()
					continue
				mi.mesh = cut
			elif not only.is_empty():
				var cut := sm._cut(mi, only, "gear_" + pc.key)
				if cut == null:
					mi.free()
					continue
				mi.mesh = cut
			mi.material_override = material(pc.mat, acc)
			sm.meshes.append(mi)
