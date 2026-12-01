class_name FaceGear
extends RefCounted
## 얼굴 가리개: 모든 결투사는 얼굴을 가린다 (사용자 요청 2026-11-29).
## '모자' 칸에서 고른다 (CharacterBuild.parts.head). 세 갈래, 갈래마다 셋:
##   A 결투사   : 기사 투구, 철가면, 두건 복면
##   B 미래     : 바이저 헬멧, 빛 가면, 고글 방독면
##   C 자연·전통: 여우 탈, 나무 탈, 삿갓 가리개
## 모양은 머리 관절(BodyRig._head) 기준으로 만든다: -Z 가 앞, +Y 가 위, 원점은 목 위 머리뼈 자리.
## 고품질 몸의 머리는 이 공간에서 x ±0.11, y -0.05~0.22, z -0.14(코끝)~0.10 (tests/_probe 로 잰 값).
## 조각들은 재질별로 합쳐서 그릴 물체 수를 늘리지 않는다 (웹 버전 한계).

const ORDER := ["helm", "iron", "hood", "visor", "plate", "goggle", "fox", "wood", "kasa"]
## 이름, 갈래, 머리카락 (hair 보임 / hood 레인저 두건 / none 안 보임)
const INFO := {
	"helm": {"name": "기사 투구", "group": "A", "head": "none"},
	"iron": {"name": "철가면", "group": "A", "head": "hair"},
	"hood": {"name": "두건 복면", "group": "A", "head": "hood"},
	"visor": {"name": "바이저 헬멧", "group": "B", "head": "none"},
	"plate": {"name": "빛 가면", "group": "B", "head": "hair"},
	"goggle": {"name": "고글 방독면", "group": "B", "head": "none"},
	"fox": {"name": "여우 탈", "group": "C", "head": "hair"},
	"wood": {"name": "나무 탈", "group": "C", "head": "hair"},
	"kasa": {"name": "삿갓 가리개", "group": "C", "head": "none"},
}
const GROUP_NAMES := {"A": "결투사", "B": "미래", "C": "전통"}
## 예전 '모자' 칸 값(옷 한 벌 이름) → 가리개. 저장된 캐릭터도 이걸로 얼굴을 가린다.
const FROM_STYLE := {
	"knight": "iron", "heavy": "helm", "rogue": "hood", "lancer": "visor",
	"monk": "wood", "shadow": "goggle", "brawler": "fox",
	"guard": "helm", "gale": "hood", "pilgrim": "kasa", "mech": "visor",
}

## 머리 크기 (고품질 몸 기준). 가리개 겉면은 이 타원 밖에 둔다.
const C := Vector3(0, 0.088, -0.018)
const R := Vector3(0.118, 0.142, 0.13)


static func valid(id: String) -> String:
	if INFO.has(id):
		return id
	return FROM_STYLE.get(id, "iron")


static func label(id: String) -> String:
	var v := valid(id)
	return "%s · %s" % [INFO[v].group, INFO[v].name]


## 머리카락을 그릴까: "hair" / "hood" / "none"
static func head_kind(id: String) -> String:
	return INFO[valid(id)].head


## head 아래에 가리개를 만든다. 만든 (합친) 메시들을 돌려준다.
static func build(head: Node3D, id: String, b: CharacterBuild) -> Array[MeshInstance3D]:
	var g := Node3D.new()
	g.name = "FaceGear"
	head.add_child(g)
	var m := _mats(b)
	match valid(id):
		"helm": _helm(g, m)
		"iron": _iron(g, m)
		"hood": _hood(g, m)
		"visor": _visor(g, m)
		"plate": _plate(g, m)
		"goggle": _goggle(g, m)
		"fox": _fox(g, m)
		"wood": _wood(g, m)
		"kasa": _kasa(g, m)
	LowPoly.merge_children(g)
	var out: Array[MeshInstance3D] = []
	for c in g.find_children("*", "MeshInstance3D", true, false):
		out.append(c as MeshInstance3D)
	return out


static func _mats(b: CharacterBuild) -> Dictionary:
	var acc := b.accent()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = acc.lightened(0.2)
	glow.emission_enabled = true
	glow.emission = acc.lightened(0.3)
	glow.emission_energy_multiplier = 3.0
	glow.roughness = 0.3
	var glass := LowPoly.mat(Color(0.05, 0.06, 0.08), 0.12, 0.4)
	glass.emission_enabled = true
	glass.emission = acc.darkened(0.35)
	glass.emission_energy_multiplier = 0.6
	return {
		"accent": LowPoly.mat(acc, 0.7),
		"accent_dark": LowPoly.mat(acc.darkened(0.45), 0.8),
		"steel": LowPoly.mat(Color(0.66, 0.68, 0.73), 0.32, 0.75),
		"steel_dark": LowPoly.mat(Color(0.28, 0.3, 0.34), 0.42, 0.65),
		"brass": LowPoly.mat(Color(0.8, 0.6, 0.27), 0.38, 0.75),
		"slit": LowPoly.mat(Color(0.02, 0.02, 0.03), 0.9),
		"cloth": LowPoly.mat(Color(0.12, 0.12, 0.14), 0.95),
		"cloth_acc": LowPoly.mat(acc.darkened(0.25), 0.95),
		"white": LowPoly.mat(Color(0.84, 0.85, 0.88), 0.25, 0.05),
		"white_soft": LowPoly.mat(Color(0.95, 0.92, 0.86), 0.55),
		"rubber": LowPoly.mat(Color(0.17, 0.18, 0.2), 0.65),
		"glow": RenderStyle.finish(glow),
		"glass": glass,
		"red": LowPoly.mat(Color(0.78, 0.12, 0.12), 0.6),
		"wood": LowPoly.mat(Color(0.52, 0.33, 0.18), 0.8),
		"wood_dark": LowPoly.mat(Color(0.3, 0.18, 0.1), 0.85),
		"straw": LowPoly.mat(Color(0.78, 0.66, 0.42), 0.95),
		"gold": LowPoly.mat(Color(0.95, 0.74, 0.3), 0.4, 0.6),
	}


static func _p(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := LowPoly.part(parent, mesh, mat, pos, rot)
	if scl != Vector3.ONE:
		mi.scale = scl
	return mi


## 공을 늘려 만든 타원 (cen 에, 반지름 r)
static func _ell(parent: Node3D, mat: Material, cen: Vector3, r: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _p(parent, LowPoly.sphere(1.0, 20, 12), mat, cen, rot, r)


## 타원 (cen, r) 앞쪽 겉면에서 (x, y) 자리의 z
static func _front(cen: Vector3, r: Vector3, x: float, y: float) -> float:
	var k := 1.0 - pow((x - cen.x) / r.x, 2) - pow((y - cen.y) / r.y, 2)
	return cen.z - r.z * sqrt(maxf(k, 0.0))


## 앞쪽 겉면에 붙이는 조각: 겉면 기울기를 따라 살짝 돌린다
static func _on_front(parent: Node3D, mesh: Mesh, mat: Material, cen: Vector3, r: Vector3, x: float, y: float,
		out := 0.0, roll := 0.0) -> MeshInstance3D:
	var z := _front(cen, r, x, y) - out
	var yaw := -atan2(x - cen.x, (cen.z - z)) * 0.8
	var pitch := atan2(y - cen.y, (cen.z - z)) * 0.6
	return _p(parent, mesh, mat, Vector3(x, y, z), Vector3(rad_to_deg(pitch), rad_to_deg(yaw), roll))


## 머리를 다 덮는 껍데기 (투구, 헬멧, 복면): 머리 타원보다 grow 만큼 크다
static func _shell(parent: Node3D, mat: Material, grow: float, cut_y := -0.03) -> MeshInstance3D:
	var r := R + Vector3.ONE * grow
	var mi := _ell(parent, mat, C + Vector3(0, 0.004, 0), r)
	return mi


# ---------------- A 결투사 ----------------

## 기사 투구: 닫힌 둥근 투구, 가운데 능선, T 자 눈틈, 볏(빌드 색), 목 가리개
static func _helm(g: Node3D, m: Dictionary) -> void:
	var r := R + Vector3(0.024, 0.02, 0.028)
	var cen := C + Vector3(0, 0.0, -0.004)
	_ell(g, m.steel, cen, r)
	# 얼굴 쪽 앞판 (조금 더 튀어나온 뾰족한 앞)
	var fr := Vector3(0.11, 0.13, 0.07)
	var fc := Vector3(0, 0.07, -0.1)
	_ell(g, m.steel, fc, fr)
	_p(g, LowPoly.box(Vector3(0.02, 0.2, 0.05)), m.steel, Vector3(0, 0.07, _front(fc, fr, 0, 0.07) + 0.012))
	# T 자 눈틈
	for s in [-1.0, 1.0]:
		_on_front(g, LowPoly.box(Vector3(0.07, 0.016, 0.02)), m.slit, fc, fr, 0.045 * s, 0.11, -0.004, -6 * s)
	_on_front(g, LowPoly.box(Vector3(0.012, 0.06, 0.02)), m.slit, fc, fr, 0.0, 0.06, -0.002)
	# 숨구멍
	for i in 3:
		for s in [-1.0, 1.0]:
			_on_front(g, LowPoly.box(Vector3(0.012, 0.006, 0.02)), m.slit, fc, fr, 0.05 * s, 0.03 - i * 0.017, -0.004)
	# 이마 띠 (놋쇠), 가운데 능선
	_p(g, LowPoly.cyl(r.x + 0.004, r.x + 0.004, 0.026, 28), m.brass, cen + Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1, 1, r.z / r.x))
	# 볏
	for i in 7:
		var a := deg_to_rad(-60 + i * 22)
		var p := cen + Vector3(0, sin(-a + PI * 0.5) * (r.y + 0.03), cos(-a + PI * 0.5) * (r.z + 0.03))
		_ell(g, m.accent, p, Vector3(0.016, 0.045 - absf(i - 3) * 0.004, 0.03), Vector3(rad_to_deg(a), 0, 0))
	# 목 가리개
	_p(g, LowPoly.cyl(0.115, 0.135, 0.07, 24), m.steel_dark, Vector3(0, -0.045, 0.0), Vector3.ZERO, Vector3(1, 1, 1.05))
	for s in [-1.0, 1.0]:
		_p(g, LowPoly.sphere(0.012, 8, 5), m.brass, Vector3(0.128 * s, 0.07, -0.02))


## 철가면: 얼굴 전체를 덮는 매끈한 쇠 가면 + 눈틈 + 놋쇠 못 + 머리 뒤로 묶는 가죽 끈
static func _iron(g: Node3D, m: Dictionary) -> void:
	var fr := Vector3(0.122, 0.152, 0.08)
	var fc := Vector3(0, 0.08, -0.078)
	_ell(g, m.steel_dark, fc, fr)
	# 이마와 코 능선
	_p(g, LowPoly.box(Vector3(0.016, 0.12, 0.03)), m.steel, Vector3(0, 0.1, _front(fc, fr, 0, 0.1) + 0.006), Vector3(-6, 0, 0))
	_on_front(g, LowPoly.box(Vector3(0.17, 0.018, 0.024)), m.steel, fc, fr, 0.0, 0.142, -0.004)
	for s in [-1.0, 1.0]:
		_on_front(g, LowPoly.box(Vector3(0.05, 0.012, 0.022)), m.slit, fc, fr, 0.04 * s, 0.108, -0.003, -10 * s)
		# 뺨의 놋쇠 못
		for i in 2:
			_on_front(g, LowPoly.sphere(0.008, 8, 5), m.brass, fc, fr, 0.075 * s, 0.05 - i * 0.04, -0.002)
	# 입 자리 숨구멍 줄
	for i in 4:
		_on_front(g, LowPoly.box(Vector3(0.006, 0.026, 0.02)), m.slit, fc, fr, -0.022 + i * 0.015, 0.012, -0.003)
	# 머리 뒤로 두르는 끈 (빌드 색)
	_p(g, LowPoly.cyl(0.124, 0.124, 0.02, 28), m.accent_dark, Vector3(0, 0.12, C.z + 0.008), Vector3.ZERO, Vector3(1, 1, 1.08))


## 두건 복면: (두건은 레인저 옷 조각) 눈 가리개 띠 + 코·입을 덮는 천 + 늘어진 끝자락
static func _hood(g: Node3D, m: Dictionary) -> void:
	# 머리를 감싼 검은 천 (두건 안쪽), 눈 자리만 가늘게 트였다
	var hr := R + Vector3.ONE * 0.006
	_shell(g, m.cloth, 0.006)
	var er := Vector3(0.1, 0.016, 0.04)
	for s in [-1.0, 1.0]:
		_on_front(g, LowPoly.box(Vector3(0.046, 0.012, 0.02)), m.slit, C, hr, 0.04 * s, 0.104, -0.002, -6 * s)
	# 코와 입을 덮은 빌드 색 천 (아래로 늘어진다)
	var lr := Vector3(0.124, 0.07, 0.08)
	var lc := Vector3(0, 0.03, -0.07)
	_ell(g, m.cloth_acc, lc, lr)
	_p(g, LowPoly.prism(Vector3(0.12, 0.08, 0.03)), m.cloth_acc, Vector3(0, -0.05, -0.125), Vector3(180, 0, 0))
	# 목을 감싼 천
	_p(g, LowPoly.cyl(0.085, 0.1, 0.09, 20), m.cloth, Vector3(0, -0.035, -0.01))
	# 천 주름
	for i in 3:
		_on_front(g, LowPoly.box(Vector3(0.15 - i * 0.02, 0.006, 0.012)), m.cloth, lc, lr, 0.0, 0.07 - i * 0.025, -0.001)
	# 뒤통수 매듭과 늘어진 끝자락
	_p(g, LowPoly.sphere(0.022, 10, 6), m.cloth_acc, Vector3(0, 0.11, 0.12))
	for s in [-1.0, 1.0]:
		_p(g, LowPoly.box(Vector3(0.03, 0.11, 0.008)), m.cloth_acc, Vector3(0.02 * s, 0.05, 0.13), Vector3(14, 0, 10 * s))


# ---------------- B 미래 ----------------

## 바이저 헬멧: 하얀 매끈한 헬멧, 앞을 크게 가로지르는 빛나는 바이저, 귀 장치, 정수리 지느러미
static func _visor(g: Node3D, m: Dictionary) -> void:
	var r := R + Vector3(0.026, 0.024, 0.03)
	var cen := C
	_ell(g, m.white, cen, r)
	# 바이저: 앞쪽에 얹은 납작한 타원 + 빛 줄
	var vr := Vector3(r.x + 0.008, 0.055, r.z + 0.012)
	var vc := Vector3(0, 0.1, cen.z - 0.006)
	_ell(g, m.glass, vc, vr)
	_ell(g, m.glow, Vector3(0, 0.1, cen.z - 0.006), Vector3(vr.x + 0.002, 0.012, vr.z + 0.003))
	# 턱 가리개
	var jr := Vector3(0.11, 0.06, 0.08)
	var jc := Vector3(0, 0.015, -0.07)
	_ell(g, m.white, jc, jr)
	for i in 3:
		_on_front(g, LowPoly.box(Vector3(0.05, 0.006, 0.02)), m.rubber, jc, jr, 0.0, 0.0 - i * 0.012, -0.003)
	# 귀 장치 (빌드 색 빛 고리)
	for s in [-1.0, 1.0]:
		_p(g, LowPoly.cyl(0.04, 0.045, 0.03, 20), m.rubber, Vector3(s * (r.x + 0.005), 0.075, -0.01), Vector3(0, 0, 90))
		_p(g, LowPoly.cyl(0.026, 0.026, 0.034, 20), m.glow, Vector3(s * (r.x + 0.008), 0.075, -0.01), Vector3(0, 0, 90))
	# 정수리 지느러미
	_p(g, LowPoly.box(Vector3(0.016, 0.03, 0.16)), m.accent, cen + Vector3(0, r.y + 0.002, 0.03), Vector3(-6, 0, 0))
	# 목 받침
	_p(g, LowPoly.cyl(0.1, 0.12, 0.06, 24), m.rubber, Vector3(0, -0.045, 0.0))


## 빛 가면: 하얀 얼굴판에 빛나는 눈 선과 이마 선, 옆 연결 장치. 머리카락은 보인다.
static func _plate(g: Node3D, m: Dictionary) -> void:
	var fr := Vector3(0.122, 0.155, 0.078)
	var fc := Vector3(0, 0.078, -0.078)
	_ell(g, m.white, fc, fr)
	# 눈: 비스듬한 빛 선
	for s in [-1.0, 1.0]:
		_on_front(g, LowPoly.box(Vector3(0.058, 0.016, 0.02)), m.slit, fc, fr, 0.042 * s, 0.105, -0.002, -14 * s)
		_on_front(g, LowPoly.box(Vector3(0.05, 0.009, 0.02)), m.glow, fc, fr, 0.042 * s, 0.105, -0.004, -14 * s)
		# 눈 밑 홈
		_on_front(g, LowPoly.box(Vector3(0.006, 0.05, 0.02)), m.rubber, fc, fr, 0.062 * s, 0.05, -0.001, 18 * s)
	# 이마 가운데 빛 점, 입 자리 빛 줄
	_on_front(g, LowPoly.box(Vector3(0.012, 0.03, 0.02)), m.glow, fc, fr, 0.0, 0.17, -0.003)
	_on_front(g, LowPoly.box(Vector3(0.05, 0.005, 0.02)), m.accent, fc, fr, 0.0, 0.0, -0.002)
	# 옆 연결 장치와 머리띠
	for s in [-1.0, 1.0]:
		_p(g, LowPoly.cyl(0.028, 0.032, 0.03, 18), m.rubber, Vector3(s * 0.118, 0.085, -0.03), Vector3(0, 0, 90))
		_p(g, LowPoly.cyl(0.016, 0.016, 0.034, 14), m.glow, Vector3(s * 0.12, 0.085, -0.03), Vector3(0, 0, 90))
	_p(g, LowPoly.cyl(0.124, 0.124, 0.018, 28), m.rubber, Vector3(0, 0.085, 0.0), Vector3.ZERO, Vector3(1, 1, 1.1))


## 고글 방독면: 머리를 감싼 검은 복면 + 둥근 빛 고글 + 아래 얼굴 호흡기 (거르개 두 개)
static func _goggle(g: Node3D, m: Dictionary) -> void:
	_shell(g, m.cloth, 0.008)
	# 고글
	var hr := R + Vector3.ONE * 0.008
	for s in [-1.0, 1.0]:
		var p := Vector3(0.044 * s, 0.104, _front(C, hr, 0.044 * s, 0.104) - 0.012)
		_p(g, LowPoly.cyl(0.032, 0.034, 0.03, 22), m.rubber, p, Vector3(90, -14 * s, 0))
		_p(g, LowPoly.cyl(0.024, 0.024, 0.034, 22), m.glow, p + Vector3(0, 0, -0.002), Vector3(90, -14 * s, 0))
	_p(g, LowPoly.cyl(hr.x + 0.004, hr.x + 0.004, 0.022, 28), m.rubber, Vector3(0, 0.104, C.z), Vector3.ZERO, Vector3(1, 1, hr.z / hr.x))
	# 호흡기
	var mr := Vector3(0.075, 0.06, 0.06)
	var mc := Vector3(0, 0.028, -0.11)
	_ell(g, m.steel_dark, mc, mr)
	_on_front(g, LowPoly.cyl(0.024, 0.026, 0.024, 18), m.rubber, mc, mr, 0.0, 0.025, -0.006)
	for s in [-1.0, 1.0]:
		var fp := Vector3(0.06 * s, 0.012, -0.14)
		_p(g, LowPoly.cyl(0.026, 0.026, 0.035, 18), m.accent, fp, Vector3(70, 30 * s, 0))
		_p(g, LowPoly.cyl(0.02, 0.02, 0.038, 18), m.rubber, fp, Vector3(70, 30 * s, 0))


# ---------------- C 자연·전통 ----------------

## 여우 탈: 하얀 탈, 앞으로 튀어나온 주둥이, 뾰족한 귀, 붉은 무늬, 가는 눈. 뒤로 묶은 끈.
static func _fox(g: Node3D, m: Dictionary) -> void:
	var fr := Vector3(0.12, 0.145, 0.08)
	var fc := Vector3(0, 0.085, -0.078)
	_ell(g, m.white_soft, fc, fr)
	# 주둥이
	var sr := Vector3(0.05, 0.042, 0.06)
	var sc := Vector3(0, 0.05, -0.158)
	_ell(g, m.white_soft, sc, sr)
	_p(g, LowPoly.sphere(0.014, 10, 6), m.slit, Vector3(0, 0.07, -0.215))   # 코
	_on_front(g, LowPoly.box(Vector3(0.05, 0.006, 0.02)), m.red, sc, sr, 0.0, 0.028, -0.002)   # 입
	# 귀
	for s in [-1.0, 1.0]:
		var ep := Vector3(0.07 * s, 0.23, -0.06)
		_p(g, LowPoly.prism(Vector3(0.07, 0.1, 0.028)), m.white_soft, ep, Vector3(-10, 0, -14 * s))
		_p(g, LowPoly.prism(Vector3(0.04, 0.065, 0.03)), m.red, ep + Vector3(0, -0.012, -0.003), Vector3(-10, 0, -14 * s))
		# 가는 눈과 붉은 눈꼬리
		_on_front(g, LowPoly.box(Vector3(0.044, 0.008, 0.02)), m.slit, fc, fr, 0.042 * s, 0.11, -0.003, 18 * s)
		_on_front(g, LowPoly.box(Vector3(0.05, 0.01, 0.02)), m.red, fc, fr, 0.058 * s, 0.13, -0.002, 30 * s)
		# 뺨 무늬
		for i in 2:
			_on_front(g, LowPoly.box(Vector3(0.03, 0.007, 0.02)), m.red, fc, fr, 0.085 * s, 0.06 - i * 0.02, -0.002, 10 * s)
	# 이마 무늬 (빌드 색)
	_on_front(g, LowPoly.prism(Vector3(0.03, 0.04, 0.02)), m.accent, fc, fr, 0.0, 0.17, -0.003)
	# 뒤로 묶은 끈과 술
	_p(g, LowPoly.cyl(0.124, 0.124, 0.014, 28), m.red, Vector3(0, 0.1, 0.0), Vector3.ZERO, Vector3(1, 1, 1.12))
	_p(g, LowPoly.cyl(0.012, 0.02, 0.07, 10), m.red, Vector3(0.03, 0.06, 0.15), Vector3(20, 0, 10))


## 나무 탈: 깎은 나무 탈, 굵은 눈썹, 금테 두른 둥근 눈, 이를 드러낸 입, 작은 뿔. 머리띠에 잎.
static func _wood(g: Node3D, m: Dictionary) -> void:
	var fr := Vector3(0.124, 0.16, 0.082)
	var fc := Vector3(0, 0.075, -0.078)
	_ell(g, m.wood, fc, fr)
	for s in [-1.0, 1.0]:
		# 눈썹
		_on_front(g, LowPoly.box(Vector3(0.06, 0.02, 0.026)), m.wood_dark, fc, fr, 0.042 * s, 0.14, -0.006, 12 * s)
		# 눈: 금테 + 구멍
		_on_front(g, LowPoly.cyl(0.022, 0.022, 0.012, 18), m.gold, fc, fr, 0.042 * s, 0.105, -0.001).rotation_degrees.x += 90
		_on_front(g, LowPoly.cyl(0.015, 0.015, 0.014, 18), m.slit, fc, fr, 0.042 * s, 0.105, -0.002).rotation_degrees.x += 90
		# 뿔
		_p(g, LowPoly.cyl(0.002, 0.018, 0.07, 12), m.white_soft, Vector3(0.06 * s, 0.24, -0.05), Vector3(-20, 0, -22 * s))
		# 뺨 붉은 칠
		_on_front(g, LowPoly.cyl(0.018, 0.018, 0.01, 16), m.red, fc, fr, 0.07 * s, 0.05, -0.0).rotation_degrees.x += 90
	# 코
	_on_front(g, LowPoly.prism(Vector3(0.036, 0.05, 0.03)), m.wood_dark, fc, fr, 0.0, 0.07, -0.01)
	# 입: 검은 틈 + 이
	_on_front(g, LowPoly.box(Vector3(0.07, 0.022, 0.02)), m.slit, fc, fr, 0.0, 0.015, -0.002)
	for i in 4:
		_on_front(g, LowPoly.box(Vector3(0.012, 0.01, 0.02)), m.white_soft, fc, fr, -0.022 + i * 0.015, 0.021, -0.004)
	# 머리띠(빌드 색)와 잎
	_p(g, LowPoly.cyl(0.124, 0.124, 0.024, 28), m.accent, Vector3(0, 0.125, C.z + 0.006), Vector3.ZERO, Vector3(1, 1, 1.08))
	for i in 3:
		_p(g, LowPoly.sphere(0.022, 10, 6), m.accent_dark, Vector3(-0.04 + i * 0.04, 0.13, 0.12), Vector3(0, 0, 30 * (i - 1)), Vector3(1, 0.4, 1.4))


## 삿갓 가리개: 넓은 삿갓 + 둘레에서 늘어진 천 (얼굴을 다 가린다), 앞 천엔 빌드 색 무늬
static func _kasa(g: Node3D, m: Dictionary) -> void:
	var hat_y := 0.2
	_p(g, LowPoly.cyl(0.012, 0.3, 0.11, 32), m.straw, Vector3(0, hat_y + 0.04, -0.01))
	_p(g, LowPoly.cyl(0.302, 0.302, 0.012, 32), m.wood_dark, Vector3(0, hat_y - 0.016, -0.01))
	for i in 3:
		_p(g, LowPoly.cyl(0.3 - i * 0.08 - 0.06, 0.3 - i * 0.08 - 0.055, 0.008, 32), m.wood_dark, Vector3(0, hat_y + 0.005 + i * 0.03, -0.01))
	_p(g, LowPoly.sphere(0.02, 10, 6), m.accent, Vector3(0, hat_y + 0.1, -0.01))
	# 늘어진 천: 안쪽이 보이도록 양면 재질
	var veil_m: StandardMaterial3D = (m.cloth as StandardMaterial3D).duplicate()
	veil_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil_m.albedo_color = Color(0.16, 0.15, 0.17)
	veil_m.albedo_color = Color(0.22, 0.22, 0.27)
	var veil := LowPoly.cyl(0.16, 0.2, 0.23, 28)
	veil.cap_top = false
	veil.cap_bottom = false
	_p(g, veil, veil_m, Vector3(0, hat_y - 0.125, -0.01))
	# 천 주름: 세로로 접힌 자국
	var fold_m: StandardMaterial3D = veil_m.duplicate()
	fold_m.albedo_color = Color(0.13, 0.13, 0.17)
	for k in 18:
		var a := TAU * (k + 0.5) / 18.0
		var out := Vector3(sin(a), 0, cos(a))
		var fold := _p(g, LowPoly.box(Vector3(0.014, 0.23, 0.006)), fold_m, Vector3(0, hat_y - 0.125, -0.01) + out * 0.181)
		var up := (Vector3.UP * 0.23 - out * 0.04).normalized()   # 원뿔 겉면을 따라 기운다
		var side := up.cross(out).normalized()
		fold.basis = Basis(side, up, side.cross(up))
	# 앞 천 무늬와 아래 가장자리 띠
	_p(g, LowPoly.box(Vector3(0.05, 0.12, 0.006)), m.accent, Vector3(0, hat_y - 0.12, -0.198), Vector3(-4, 0, 0))
	_p(g, LowPoly.cyl(0.187, 0.187, 0.02, 28), m.accent_dark, Vector3(0, hat_y - 0.245, -0.01))
	# 끈
	for s in [-1.0, 1.0]:
		_p(g, LowPoly.box(Vector3(0.008, 0.06, 0.008)), m.red, Vector3(0.12 * s, hat_y - 0.03, -0.01))
