class_name HarborMotion
extends Node3D
## B 미래 항구를 더 역동적으로 만드는 움직이는 장치 (원래 탑·승강기·짚라인·바람 발판·벽은 그대로 두고 새 길을 더한다).
## - 항구 기중기 둘 (경기장 남북 끝 바다 위에 선다): 팔이 좌우로 천천히 휘둘러지고, 끝에 매달린 짐 캡슐(윗면 6.6m, 탑 꼭대기 높이)이
##   반지름 19m 호를 그리며 오간다. 탑 꼭대기에서 뛰어내려 타고, 북동쪽 단·벽·등대 쪽으로 건너가거나 위에서 내려찍는다.
##   캡슐은 AnimatableBody3D 라 위에 선 몸을 엔진이 함께 옮긴다 (SkyFerry 와 같음). 갈고리는 걸리지 않는다.
## - 짐 컨베이어 둘 (바깥 고리, 바람 발판 앞): 위에 서면 발판 쪽으로 실려 가 바람 발판에 바로 올라탄다
##   (StaticBody3D.constant_linear_velocity: 엔진이 발판 속도로 몸을 옮긴다). 거슬러 달리면 느려진다.
## 시간은 경기 시작부터 잰다: 두 사람이 같은 때 시작하면 온라인에서도 같은 자리에 있다.
## 배치 표(Arena.LAYOUTS b)의 "cranes", "belts" 로 정한다. 겉모습은 블렌더 조각(HarborKit).

const CARGO := Vector3(4.2, 2.2, 2.8)    # 매달린 짐 캡슐 (x 가 호를 따라, z 가 팔 방향)
const BELT_W := 2.0
const BELT_TOP := 0.04

var arena: Arena
var cargos: Array = []       # HarborCargo
var belts: Array = []        # [StaticBody3D, 시작, 끝]
var _jibs: Array = []        # [팔 노드, 기중기 표]
var _t := 0.0


static func build(a: Arena) -> HarborMotion:
	var lay: Dictionary = a._lay
	if lay.get("cranes", []).is_empty() and lay.get("belts", []).is_empty():
		return null
	var hm := HarborMotion.new()
	hm.name = "HarborMotion"
	hm.arena = a
	a.add_child(hm)
	var M: Dictionary = a._mats
	var kit := HarborKit.ok(M)
	if kit:
		M = plain_mats(M)
	for c in lay.get("cranes", []):
		hm._build_crane(c, M, kit)
	for b in lay.get("belts", []):
		hm._build_belt(b, M, kit)
	return hm


func set_fighters(_list: Array) -> void:
	pass


## 움직이는 장치용 재질: 무늬 없는 같은 질감의 재질로 바꿔, 합칠 때 색을 꼭짓점에 칠해 한 덩어리가 되게 한다
## (기중기 하나가 재질 여섯 번 그리던 것을 빛 줄 포함 두 번으로: 그리는 횟수 줄이기)
static func plain_mats(M: Dictionary) -> Dictionary:
	var P := M.duplicate()
	for k in ["white", "white2", "metal", "coral", "glass", "glass_light", "rubber"]:
		var src := M[k] as StandardMaterial3D
		P[k] = LowPoly.mat(src.albedo_color, 0.45, 0.25)
	return P


# ---------------- 항구 기중기 ----------------

## c: {"pivot": Vector2 (기중기 자리, 경기장 밖), "r": 팔 길이, "y": 캡슐 윗면, "swing": 휘두르는 각도(도), "period": 초, "phase"}
func _build_crane(c: Dictionary, M: Dictionary, kit: bool) -> void:
	var pv: Vector2 = c.pivot
	var base := Vector3(pv.x, 0, pv.y)
	var inward := -Vector3(pv.x, 0, pv.y).normalized()
	var mast := Node3D.new()
	mast.position = base
	mast.basis = Basis(Vector3.UP, atan2(inward.x, inward.z))
	add_child(mast)
	if kit:
		HarborKit.put(mast, "crane_mast", M, Transform3D.IDENTITY, false)   # 그림자는 바다 쪽으로 떨어져 안 보인다
	else:
		LowPoly.part(mast, LowPoly.box(Vector3(2.4, 13.0, 2.4)), M.metal, Vector3(0, 6.5, 0))
	# 바다까지 내려가는 부두 기둥 (멀리서만 보인다: 그림자 없음)
	var leg := LowPoly.part(mast, LowPoly.cyl(1.5, 1.8, 26.0, 12), M.white2, Vector3(0, -19.0, 0))
	leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	LowPoly.merge_static(mast)
	var jib := Node3D.new()
	jib.position = base + Vector3.UP * 13.0
	add_child(jib)
	var r: float = c.r
	var reach := r * (1.0 - 0.2 / 17.0)   # 팔 끝 도르래 자리 (조각 끝에서 0.2m 안쪽)
	if kit:
		HarborKit.put(jib, "crane_jib", M, Transform3D(Basis.from_scale(Vector3(1, 1, r / 17.0)), Vector3.ZERO))
	else:
		LowPoly.part(jib, LowPoly.box(Vector3(1.0, 1.0, r)), M.coral, Vector3(0, 1.5, r * 0.5))
	# 팔 끝에서 내려오는 줄 + 도르래 고리 + 캡슐로 가는 걸이 줄 넷 (캡슐 노드에 붙어 함께 움직인다)
	var cargo := HarborCargo.new()
	add_child(cargo)
	var top: float = c.y
	cargo.setup(self, base, inward, reach, top, float(c.swing), float(c.period), float(c.phase), M, kit)
	var tip_y := 13.0 + 0.55
	var hook_y := top + 3.0
	_cable(jib, Vector3(0, 0.55, reach), Vector3(0, hook_y - 13.0, reach), M)
	if kit:
		HarborKit.put(jib, "crane_hook", M, Transform3D(Basis.IDENTITY, Vector3(0, hook_y - 13.0, reach)), false)
	# 팔·줄·고리는 함께 돈다: 재질별로 한 덩어리로 합쳐 그리는 횟수를 줄인다
	LowPoly.merge_static(jib)
	cargos.append(cargo)
	_jibs.append([jib, c, inward, tip_y])


func _cable(parent: Node3D, a: Vector3, b: Vector3, M: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.06, 0.06, 1.0)
	mi.mesh = LowPoly.flat(m)   # 합칠 수 있게 (PrimitiveMesh 는 merge_static 이 못 다룬다)
	mi.material_override = M.metal
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var d := b - a
	var up := Vector3.FORWARD if absf(d.normalized().y) > 0.9 else Vector3.UP
	mi.transform = Transform3D(Basis.looking_at(d, up).scaled_local(Vector3(1, 1, d.length())), (a + b) * 0.5)


## 지금 팔 각도 (라디안, 0 = 경기장 가운데를 향함)
static func swing_angle(c: Dictionary, t: float) -> float:
	return deg_to_rad(float(c.swing)) * sin(TAU * (t / float(c.period) + float(c.phase)))


# ---------------- 짐 컨베이어 ----------------

## b: {"a": Vector2 시작, "b": Vector2 끝 (실려 가는 쪽), "speed": m/s}
func _build_belt(b: Dictionary, M: Dictionary, kit: bool) -> void:
	var a2: Vector2 = b.a
	var b2: Vector2 = b.b
	var a := Vector3(a2.x, 0, a2.y)
	var e := Vector3(b2.x, 0, b2.y)
	var dir := (e - a).normalized()
	var length := a.distance_to(e)
	var mid := (a + e) * 0.5
	var ring: Node3D = arena._rings[arena.ring_at(mid)]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.constant_linear_velocity = dir * float(b.speed)
	body.set_meta("no_climb", true)
	body.set_meta("belt", true)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(BELT_W, 0.2, length)
	col.shape = sh
	body.add_child(col)
	body.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), mid + Vector3.UP * (BELT_TOP - 0.1))
	ring.add_child(body)
	arena._ring_bodies[arena._rings.find(ring)].append(body)
	# 띠 면: 실려 가는 쪽으로 흐르는 화살 무늬 (셰이더, 세상 좌표)
	var surf := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(BELT_W - 0.3, length)
	var am := ArrayMesh.new()   # 합치기(merge_static)는 PrimitiveMesh 를 못 다룬다
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.get_mesh_arrays())
	surf.mesh = am
	surf.material_override = _belt_mat(M, float(b.speed))
	surf.position = Vector3.UP * 0.1 + Vector3.UP * 0.003
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surf.set_meta("no_merge", true)
	body.add_child(surf)
	# 양옆 레일 (1m 조각)
	var vis := Node3D.new()
	vis.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z) - PI * 0.5), mid + Vector3.UP * (BELT_TOP - 0.2))
	ring.add_child(vis)
	if kit:
		var n := maxi(1, roundi(length))
		var w := length / n
		for k in n:
			HarborKit.put(vis, "belt_frame", M, Transform3D(Basis.from_scale(Vector3(w, 1, 1)), Vector3(-length * 0.5 + (k + 0.5) * w, 0, 0)), false)
	else:
		for s in [-1.0, 1.0]:
			LowPoly.part(vis, LowPoly.box(Vector3(length, 0.2, 0.24)), M.metal, Vector3(0, 0.1, s * 1.0))
	belts.append([body, a, e])


func _belt_mat(M: Dictionary, speed: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 dark : source_color;
uniform vec3 glow : source_color;
uniform float speed = 4.0;
varying vec2 lp;
void vertex() { lp = VERTEX.xz; }
void fragment() {
	// 띠 진행 방향은 PlaneMesh 의 -z (몸 기준 +z 가 앞이고 판은 그대로) : 화살이 앞으로 흐른다
	float v = lp.y + TIME * speed;
	float cell = fract(v / 1.2);
	float x = abs(lp.x) / 0.85;
	float chev = step(abs(cell - 0.5 - x * 0.35), 0.08) * step(x, 0.8);
	float slat = step(0.92, fract(v / 0.3));
	vec3 c = mix(dark, dark * 1.35, slat);
	ALBEDO = mix(c, glow, chev);
	EMISSION = glow * chev * 1.4;
	ROUGHNESS = 0.6;
}
"""
	sm.shader = sh
	sm.set_shader_parameter("dark", (M.rubber as StandardMaterial3D).albedo_color)
	sm.set_shader_parameter("glow", (M.tech_glow as StandardMaterial3D).albedo_color)
	sm.set_shader_parameter("speed", -speed)
	return sm


# ---------------- 매 프레임 ----------------

func _process(_delta: float) -> void:
	for j in _jibs:
		var jib: Node3D = j[0]
		var inward: Vector3 = j[2]
		jib.basis = Basis(Vector3.UP, atan2(inward.x, inward.z) + swing_angle(j[1], _t))


func _physics_process(delta: float) -> void:
	_t += delta
	for c in cargos:
		(c as HarborCargo).at_time(_t)
