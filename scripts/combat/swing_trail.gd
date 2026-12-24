class_name SwingTrail
extends MeshInstance3D
## 휘두른 자리에 남는 빛 자취 (검기).
##
## 무기 끝(tip)과 손잡이 쪽(base) 두 점이 지나간 길을 이어 얇은 띠를 만든다.
## - 앞(방금 지나간 곳)은 밝고 따뜻한 색, 뒤로 갈수록 가늘어지고 차가운 색으로 사라진다.
## - 시간은 게임 시간으로 흐른다: 맞는 순간 멈춤(히트스톱) 동안에는 자취도 그대로 멈춘다.
## - 점 사이는 곡선으로 메워서 빠르게 휘둘러도 각지지 않는다.
## - 설정에서 끄면 (GameSettings.trails) 아무것도 그리지 않는다.
##
## 쓰는 법: SwingTrail.attach(붙일 곳, 끝 노드, 손잡이 노드, 무기 이름) 후 emitting 을 켜고 끈다.
## 붙일 곳이 카메라면 1인칭 화면 기준으로 남고, null 이면 경기장(세계)에 남는다.

## 무기마다 자취 모양.
##   life : 자취가 남는 시간(초)   base : 손잡이 쪽 점이 끝에서 얼마나 떨어졌나 (0 = 끝, 1 = 손잡이)
##   head : 앞쪽 색   tail : 뒤쪽 색 (차갑게)   alpha : 가장 진한 곳의 불투명도
const STYLES := {
	# 칼: 넓고 긴 자취. 하얀 금빛에서 하늘색으로
	"sword": {"life": 0.2, "base": 0.62, "head": Color(1.0, 0.95, 0.72), "tail": Color(0.18, 0.55, 1.0), "alpha": 0.9},
	# 대검: 더 두껍고 오래 남는 묵직한 자취. 주황빛에서 짙은 남보라로
	"greatsword": {"life": 0.27, "base": 0.82, "head": Color(1.0, 0.78, 0.42), "tail": Color(0.32, 0.28, 0.95), "alpha": 0.92},
	# 단검: 짧고 빠른 자취 (두 손 모두)
	"daggers": {"life": 0.11, "base": 0.7, "head": Color(0.85, 1.0, 0.9), "tail": Color(0.05, 0.78, 0.8), "alpha": 0.88},
	# 창: 날 쪽만 가늘고 곧게
	"spear": {"life": 0.16, "base": 0.3, "head": Color(1.0, 0.97, 0.82), "tail": Color(0.15, 0.7, 1.0), "alpha": 0.9},
	# 봉: 쥔 곳(가운데)부터 끝까지 둥근 호
	"staff": {"life": 0.22, "base": 0.58, "head": Color(1.0, 0.85, 0.5), "tail": Color(0.55, 0.3, 1.0), "alpha": 0.82},
	# 수리검 들고 근접: 가는 자취
	"shuriken": {"life": 0.1, "base": 0.6, "head": Color(0.92, 0.96, 1.0), "tail": Color(0.25, 0.65, 1.0), "alpha": 0.82},
	# 맨몸: 주먹 끝에 아주 짧은 번쩍임
	"fists": {"life": 0.08, "base": 1.0, "head": Color(1.0, 0.92, 0.6), "tail": Color(1.0, 0.45, 0.15), "alpha": 0.85},
	# 사슬낫: 낫 끝의 휘어진 자취. 붉은 금빛에서 짙은 보라로
	"kusarigama": {"life": 0.17, "base": 0.55, "head": Color(1.0, 0.82, 0.55), "tail": Color(0.75, 0.2, 0.55), "alpha": 0.88},
	# 활: 후려칠 때 활대 끝
	"bow": {"life": 0.12, "base": 0.5, "head": Color(1.0, 0.95, 0.75), "tail": Color(0.3, 0.8, 0.45), "alpha": 0.75},
	# 망치: 머리가 그리는 두껍고 짧은 호. 달아오른 쇠빛에서 짙은 붉은색으로
	"hammer": {"life": 0.24, "base": 0.5, "head": Color(1.0, 0.72, 0.35), "tail": Color(0.85, 0.25, 0.15), "alpha": 0.92},
	# 권총: 총자루로 칠 때 짧은 번쩍임
	"pistol": {"life": 0.09, "base": 0.9, "head": Color(1.0, 0.92, 0.65), "tail": Color(0.9, 0.55, 0.2), "alpha": 0.8},
	# 마법 지팡이: 수정 끝이 그리는 빛의 호
	"magic": {"life": 0.24, "base": 0.35, "head": Color(0.85, 0.95, 1.0), "tail": Color(0.45, 0.35, 1.0), "alpha": 0.85},
	# 방패와 한손검: 짧고 곧은 자취. 하얀빛에서 청동빛으로
	"shield": {"life": 0.17, "base": 0.6, "head": Color(1.0, 0.97, 0.85), "tail": Color(0.95, 0.6, 0.25), "alpha": 0.88},
	# 대낫: 날 끝이 그리는 아주 넓은 초승달. 옅은 연보라에서 짙은 보라로
	"scythe": {"life": 0.27, "base": 0.5, "head": Color(0.92, 0.85, 1.0), "tail": Color(0.5, 0.15, 0.85), "alpha": 0.9},
	# 부채: 살랑이는 바람결 (두 손 모두)
	"fan": {"life": 0.2, "base": 0.55, "head": Color(0.9, 1.0, 0.96), "tail": Color(0.25, 0.85, 0.7), "alpha": 0.75},
	# 날아가는 방패 뒤의 넓은 꼬리
	"shield_tail": {"life": 0.2, "base": 1.0, "head": Color(1.0, 0.95, 0.75), "tail": Color(0.95, 0.55, 0.2), "alpha": 0.7},
	# 날아가는 총알 뒤의 가는 빛줄기
	"bullet_tail": {"life": 0.07, "base": 1.0, "head": Color(1.0, 0.95, 0.75), "tail": Color(1.0, 0.6, 0.2), "alpha": 0.8},
	# 마력 구슬 뒤의 굵은 꼬리
	"orb_tail": {"life": 0.22, "base": 1.0, "head": Color(0.85, 0.95, 1.0), "tail": Color(0.4, 0.35, 1.0), "alpha": 0.7},
	# 날아가는 화살 뒤의 꼬리
	"arrow_tail": {"life": 0.18, "base": 1.0, "head": Color(1.0, 0.96, 0.8), "tail": Color(0.35, 0.85, 0.5), "alpha": 0.7},
	# 날아가는 수리검 뒤의 가는 꼬리
	"star_tail": {"life": 0.14, "base": 1.0, "head": Color(0.9, 0.96, 1.0), "tail": Color(0.2, 0.6, 1.0), "alpha": 0.75},
	# 질주 모드: 몸 뒤로 남는 금빛 띠 (상대가 읽을 수 있게 설정에서 꺼도 남는다)
	"sprint": {"life": 0.32, "base": 1.0, "head": Color(1.0, 0.86, 0.45), "tail": Color(1.0, 0.35, 0.18), "alpha": 0.7},
}

## 무기마다 자취의 결 (fx_trail.gdshader): [결의 촘촘함, 뒤쪽이 찢어지는 정도, 날 끝 선의 밝기]
const GRAIN := {
	"sword": [22.0, 0.45, 1.0], "greatsword": [13.0, 0.95, 1.15], "daggers": [34.0, 0.3, 1.2], "spear": [30.0, 0.35, 1.1],
	"staff": [18.0, 0.5, 0.9], "shuriken": [34.0, 0.3, 1.0], "fists": [10.0, 0.8, 0.9], "kusarigama": [24.0, 0.7, 1.05],
	"bow": [24.0, 0.5, 0.9], "hammer": [9.0, 1.0, 1.1], "pistol": [16.0, 0.5, 0.9], "magic": [16.0, 0.8, 1.2],
	"shield": [20.0, 0.45, 1.0], "scythe": [15.0, 0.9, 1.1], "fan": [44.0, 0.6, 0.75],
}
const GRAIN_ANY := [14.0, 0.6, 1.0]
const TRAIL := preload("res://scripts/shaders/fx_trail.gdshader")

## 필살기는 더 진하고 오래 남는다
const SPECIAL_BOOST := {"life": 1.5, "alpha": 1.15}

const SUBDIV := 3           # 두 점 사이를 곡선으로 몇 번 더 나눌지
const MAX_POINTS := 48      # 너무 오래 휘둘러도 이 이상은 기억하지 않는다

var tip: Node3D
var base: Node3D
var emitting := false:
	set(v):
		if v and not emitting:
			_seg += 1     # 새로 휘두르면 앞 자취와 잇지 않는다
			_seg_run = _run
		emitting = v
var boost := false         # 필살기 중
var force := false         # 설정에서 빛 자취를 꺼도 그린다 (질주 모드처럼 싸움에 필요한 표시)
var auto_free := false     # 끝 노드가 사라지고 자취도 다 사라지면 스스로 지운다 (날아가는 수리검)
var style := {}
var weapon_name := ""
var tail_shape := false    # 날아가는 것·질주의 꼬리: 양쪽 가장자리가 같고 가운데로 가늘어진다

var _pts: Array = []       # [끝 위치, 손잡이 위치, 나이, 몇 번째 휘두름, 지나온 거리, 이번에 휘두른 거리]
var _seg := 0
var _im := ImmediateMesh.new()
var _mat: ShaderMaterial
var _seg_run := 0.0        # 이번에 휘두르기 시작했을 때의 거리
var _run := 0.0            # 지나온 거리 (결 무늬가 자취에 붙어 있게)


## 자취를 만들어 붙인다. space 가 null 이면 owner_node 아래에 세계 기준으로 둔다.
static func attach(space: Node3D, owner_node: Node, tip_node: Node3D, base_node: Node3D, weapon: String, paint := "") -> SwingTrail:
	var t := SwingTrail.new()
	t.tip = tip_node
	t.weapon_name = weapon
	t.tail_shape = weapon.ends_with("_tail") or weapon == "sprint"
	t.base = base_node
	t.style = look(weapon, paint)
	if space != null:
		space.add_child(t)
	else:
		t.top_level = true
		owner_node.add_child(t)
		t.global_transform = Transform3D.IDENTITY
	return t


## 이 무기의 자취 모양. paint 가 있으면 색만 숙련도로 연 색으로 바꾼다 (WeaponMastery.COLORS)
static func look(weapon: String, paint := "") -> Dictionary:
	var st: Dictionary = STYLES.get(weapon, STYLES.sword)
	if WeaponMastery.COLORS.has(paint):
		st = st.duplicate()
		st.head = WeaponMastery.COLORS[paint].head
		st.tail = WeaponMastery.COLORS[paint].tail
	return st


## 손잡이 쪽 점을 무기 끝과 같은 부모 안에 만든다 (style.base 만큼 손잡이 쪽으로)
static func make_base(tip_node: Node3D, weapon: String) -> Node3D:
	var b := Node3D.new()
	var k: float = float(STYLES.get(weapon, STYLES.sword).base)
	b.position = tip_node.position * (1.0 - k)
	tip_node.get_parent().add_child(b)
	return b


func _ready() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = TRAIL
	_mat.render_priority = 1
	var g: Array = GRAIN.get(weapon_name, GRAIN_ANY)
	_mat.set_shader_parameter("lines", g[0])
	_mat.set_shader_parameter("tear", g[1])
	_mat.set_shader_parameter("glow", g[2])
	_mat.set_shader_parameter("both", tail_shape)
	_mat.set_shader_parameter("seed", Vfx.rand(0.0, 50.0))
	material_override = _mat
	extra_cull_margin = 16.0
	if top_level:
		global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	if not GameSettings.trails and not force:
		if not _pts.is_empty():
			_pts.clear()
			_im.clear_surfaces()
		return
	var life := float(style.life) * (SPECIAL_BOOST.life if boost else 1.0)
	for p in _pts:
		p[2] += delta
	while not _pts.is_empty() and _pts[0][2] > life:
		_pts.pop_front()
	if auto_free and not is_instance_valid(tip) and _pts.is_empty():
		queue_free()
		return
	if emitting and is_instance_valid(tip) and is_instance_valid(base) and tip.is_visible_in_tree():
		var at := to_local(tip.global_position)
		if not _pts.is_empty() and _pts[-1][3] == _seg:
			_run += at.distance_to(_pts[-1][0])
		_pts.append([at, to_local(base.global_position), 0.0, _seg, _run, _run - _seg_run])
		if _pts.size() > MAX_POINTS:
			_pts.pop_front()
	_rebuild(life)


## 지금 남은 자취를 다시 그린다
func _rebuild(life: float) -> void:
	_im.clear_surfaces()
	if _pts.size() < 2:
		return
	_mat.set_shader_parameter("head", style.head)
	_mat.set_shader_parameter("tail", style.tail)
	_mat.set_shader_parameter("alpha", minf(float(style.alpha) * (SPECIAL_BOOST.alpha if boost else 1.0), 0.95))
	var mid := 0.5 if tail_shape else 0.0
	var began := false
	var i := 0
	while i < _pts.size() - 1:
		# 같은 휘두름끼리만 잇는다
		if _pts[i][3] != _pts[i + 1][3]:
			i += 1
			continue
		var p0: Array = _pts[i - 1] if i > 0 and _pts[i - 1][3] == _pts[i][3] else _pts[i]
		var p1: Array = _pts[i]
		var p2: Array = _pts[i + 1]
		var p3: Array = _pts[i + 2] if i + 2 < _pts.size() and _pts[i + 2][3] == _pts[i][3] else p2
		for s in SUBDIV:
			var a := float(s) / SUBDIV
			var b := float(s + 1) / SUBDIV
			var ta := _cr(p0[0], p1[0], p2[0], p3[0], a)
			var ba := _cr(p0[1], p1[1], p2[1], p3[1], a)
			var tb := _cr(p0[0], p1[0], p2[0], p3[0], b)
			var bb := _cr(p0[1], p1[1], p2[1], p3[1], b)
			var age_a := clampf(lerpf(p1[2], p2[2], a) / life, 0.0, 1.0)
			var age_b := clampf(lerpf(p1[2], p2[2], b) / life, 0.0, 1.0)
			if not began:
				_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				began = true
			_quad(ta, ba, age_a, Vector2(lerpf(p1[4], p2[4], a), lerpf(p1[5], p2[5], a)), tb, bb, age_b, Vector2(lerpf(p1[4], p2[4], b), lerpf(p1[5], p2[5], b)), mid)
		i += 1
	if began:
		_im.surface_end()


## 한 칸(사각형 = 삼각형 두 개). 뒤로 갈수록(나이가 많을수록) 손잡이 쪽 점이 끝으로 모여 가늘어진다 (꼬리는 가운데로).
func _quad(ta: Vector3, ba: Vector3, age_a: float, run_a: Vector2, tb: Vector3, bb: Vector3, age_b: float, run_b: Vector2, mid: float) -> void:
	var wa := 1.0 - age_a * age_a
	var wb := 1.0 - age_b * age_b
	var ca := ta.lerp(ba, mid)
	var cb := tb.lerp(bb, mid)
	var oa := ca.lerp(ta, wa)
	var ob := cb.lerp(tb, wb)
	var ia := ca.lerp(ba, wa)
	var ib := cb.lerp(bb, wb)
	_v(oa, age_a, 0.0, run_a); _v(ob, age_b, 0.0, run_b); _v(ib, age_b, 1.0, run_b)
	_v(oa, age_a, 0.0, run_a); _v(ib, age_b, 1.0, run_b); _v(ia, age_a, 1.0, run_a)


func _v(p: Vector3, age: float, across: float, run: Vector2) -> void:
	_im.surface_set_uv(Vector2(age, across))
	_im.surface_set_uv2(run)
	_im.surface_add_vertex(p)


## 네 점을 지나는 부드러운 곡선 (Catmull-Rom)
static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## 남은 자취를 바로 지운다 (죽거나 장면이 바뀔 때)
func clear() -> void:
	_pts.clear()
	_im.clear_surfaces()
	emitting = false


## 지금 그리고 있는 자취의 점 개수 (점검용)
func point_count() -> int:
	return _pts.size()
