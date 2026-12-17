class_name ForestMotion
extends Node3D
## C 노을 숲을 더 역동적으로 만드는 움직이는 장치 (원래 통나무 다리·돌계단·짚라인·바람 발판·벽은 그대로 두고 새 길을 더한다).
## - 그네 통나무 둘 (남북 바깥 고리 위): 경기장 밖 큰 가지 나무가 팔을 뻗어 매단 발판이 좌우로 크게 흔들린다 (윗면 3~5m).
##   위에 서면 엔진이 함께 옮기고, 흔들리는 끝에서 뛰면 그 속도를 받아 멀리 날아가 옛 회랑 지붕이나 비석 위로 건너간다.
##   가지 끝에는 갈고리가 걸려 높이 매달려 흔들 수도 있다 (발판에는 안 걸린다).
## - 튀어 오르는 큰 버섯 넷: 그네 밑 바깥과 비석 옆. 밟으면 6.5m 높이 튕겨 올라 그네·비석 위로 바로 오른다.
## 시간은 경기 시작부터 잰다: 두 사람이 같은 때 시작하면 온라인에서도 같은 자리에 있다.
## 배치 표(Arena.LAYOUTS c)의 "swings", "mushrooms" 로 정한다. 겉모습은 블렌더 조각(ForestKit).

const TIP := Vector3(0, 13.5, 17.5)    # 큰 가지 나무(arch_tree) 조각의 매다는 고리 자리
const BRANCH := [Vector3(0, 15.2, 9.0), Vector3(0, 15.0, 13.5), Vector3(0, 14.2, 17.5), Vector3(0, 13.9, 18.6)]
const BRANCH_R := [0.75, 0.6, 0.5, 0.4]

var arena: Arena
var swings: Array = []       # ForestSwing
var mushrooms: Array = []    # BounceMushroom
var _t := 0.0


static func build(a: Arena) -> ForestMotion:
	var lay: Dictionary = a._lay
	if lay.get("swings", []).is_empty() and lay.get("mushrooms", []).is_empty():
		return null
	var fm := ForestMotion.new()
	fm.name = "ForestMotion"
	fm.arena = a
	a.add_child(fm)
	var M: Dictionary = a._mats
	var kit := ForestKit.ok(M)
	for s in lay.get("swings", []):
		fm._build_swing(s, M, kit)
	for m in lay.get("mushrooms", []):
		var c: Vector2 = m.c
		var at := Vector3(c.x, 0, c.y)
		var ring: Node3D = a._rings[a.ring_at(at)]
		var mu := BounceMushroom.new()
		ring.add_child(mu)
		mu.setup(at, float(m.get("h", 6.5)), M, kit)
		a._ring_bodies[a._rings.find(ring)].append(mu)
		a._obstacles.append(Rect2(c - Vector2.ONE * BounceMushroom.CAP_R, Vector2.ONE * BounceMushroom.CAP_R * 2.0))
		fm.mushrooms.append(mu)
	return fm


func set_fighters(list: Array) -> void:
	for mu in mushrooms:
		mu.fighters = list


## s: {"a": Vector2, "b": Vector2 (흔들리는 두 끝의 발판 자리), "top": 가운데에서 발판 윗면 높이, "rope": 줄 길이, "period": 초, "phase"}
static func swing_info(s: Dictionary) -> Dictionary:
	var a: Vector2 = s.a
	var b: Vector2 = s.b
	var mid := (a + b) * 0.5
	var d := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	var rope: float = s.rope
	var half := a.distance_to(b) * 0.5
	var perp := Vector3(-d.z, 0, d.x)
	var out := perp if perp.dot(Vector3(mid.x, 0, mid.y)) > 0.0 else -perp
	return {"mid": Vector3(mid.x, 0, mid.y), "dir": d, "out": out, "rope": rope,
		"pivot": Vector3(mid.x, float(s.top) + rope, mid.y), "swing": rad_to_deg(asin(clampf(half / rope, 0.0, 0.95)))}


## 큰 가지 나무 밑동 자리와 크기 (가지 끝 고리가 줄 위 끝 바로 위에 오게)
static func tree_at(info: Dictionary) -> Transform3D:
	var pv: Vector3 = info.pivot
	var sc := (pv.y + 0.45 - ForestKit.GROUND_Y) / TIP.y
	var out: Vector3 = info.out
	var b := Basis(Vector3.UP, atan2(-out.x, -out.z)).scaled(Vector3.ONE * sc)
	return Transform3D(b, Vector3(pv.x, ForestKit.GROUND_Y, pv.z) + out * TIP.z * sc)


func _build_swing(s: Dictionary, M: Dictionary, kit: bool) -> void:
	var info := swing_info(s)
	var pv: Vector3 = info.pivot
	var d: Vector3 = info.dir
	var txf := tree_at(info)
	# 나무 + 가지 끝 들보 + 고리에서 들보로 내려오는 줄 (가만히 있다: 한 덩어리로)
	var tree := Node3D.new()
	add_child(tree)
	if kit:
		ForestKit.put(tree, "arch_tree", M, txf, false)
	else:
		LowPoly.part(tree, LowPoly.cyl(1.6, 2.2, 22.0, 10), M.bark, txf.origin + Vector3.UP * 11.0)
	var beam_len := ForestSwing.HANG * 2.0 + 0.6
	var beam := LowPoly.part(tree, LowPoly.cyl(0.2, 0.2, beam_len, 8), M.bark, pv)
	beam.basis = Basis(Vector3.UP.cross(d).normalized(), PI * 0.5)   # 원기둥 세로(y)를 흔들리는 방향으로 눕힌다
	var ring_at := txf * TIP
	for k in [-1.0, 1.0]:
		ForestSwing._line(tree, ring_at, pv + d * k * (ForestSwing.HANG + 0.1), M.rope)
	_no_shadow(tree)
	LowPoly.merge_static(tree)
	# 가지 끝 충돌 (갈고리 걸기): 가지를 따라 상자 셋
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("no_climb", true)
	add_child(body)
	for i in BRANCH.size() - 1:
		var p0: Vector3 = txf * BRANCH[i]
		var p1: Vector3 = txf * BRANCH[i + 1]
		var r: float = BRANCH_R[i] * txf.basis.get_scale().x
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(r * 1.6, r * 1.6, p0.distance_to(p1))
		col.shape = sh
		col.transform = Transform3D(Basis.looking_at(p1 - p0, Vector3.UP), (p0 + p1) * 0.5)
		body.add_child(col)
	var sw := ForestSwing.new()
	add_child(sw)
	sw.setup(self, pv, d, float(info.rope), float(info.swing), float(s.period), float(s.phase), M, kit)
	swings.append(sw)


func _no_shadow(n: Node) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	_t += delta
	for s in swings:
		(s as ForestSwing).at_time(_t)
