class_name SkyMotion
extends Node3D
## A 하늘 결투 신전을 더 역동적으로 만드는 움직이는 장치 (원래 길·발판·짚라인·승강기는 그대로 두고 새 길을 더한다).
## - 떠다니는 돌판 둘 (SkyFerry): 경기장 둘레 높은 곳(7.5m)을 천천히 돈다. 기둥 꼭대기·동쪽 탑에서 뛰어 올라타
##   다른 기둥으로 건너가거나, 위에서 내려찍기를 노린다.
## - 바람 기둥 둘 (Updraft): 들어서면 몸이 두둥실 떠올라 10m 쯤에서 맴돈다. 방향키로 지붕·돌판·하늘 고리로 건너간다.
## - 하늘 고리: 결투 원 위 11.5m 에 뜬 청동 고리 (사슬로 네 기둥에 매여 있음). 안쪽 육각별은 천천히 돈다.
##   바깥 테는 둥글어서 돌아도 모양이 같으니 부딪힘은 가만히 두고, 갈고리를 걸어 결투 원 위를 크게 흔들어 건넌다.
## 배치 표(Arena.LAYOUTS a)의 "ferries", "updrafts", "sky_ring" 로 정한다. 겉모습은 블렌더 조각(RuinKit).

var arena: Arena
var ferries: Array = []
var updrafts: Array = []
var _inner: Node3D
var _inner2: Node3D


static func build(a: Arena) -> SkyMotion:
	var lay: Dictionary = a._lay
	if lay.get("ferries", []).is_empty() and lay.get("updrafts", []).is_empty() and not lay.has("sky_ring"):
		return null
	var sm := SkyMotion.new()
	sm.name = "SkyMotion"
	sm.arena = a
	a.add_child(sm)
	var M: Dictionary = a._mats
	for f in lay.get("ferries", []):
		var fr := SkyFerry.new()
		fr.setup(float(f.r), float(f.y), float(f.period), float(f.phase), M)
		sm.add_child(fr)
		sm.ferries.append(fr)
	for u in lay.get("updrafts", []):
		var c: Vector2 = u.c
		var up := Updraft.new()
		# 바람 기둥은 바닥 고리와 함께 무너진다
		a._rings[a.ring_at(Vector3(c.x, 0, c.y))].add_child(up)
		up.setup(Vector3(c.x, 0, c.y), float(u.top), M)
		sm.updrafts.append(up)
	if lay.has("sky_ring"):
		sm._build_ring(lay.sky_ring, M)
	return sm


func set_fighters(list: Array) -> void:
	for f in ferries:
		f.fighters = list
	for u in updrafts:
		u.fighters = list


func _build_ring(spec: Dictionary, M: Dictionary) -> void:
	var y: float = spec.y
	var root := Node3D.new()
	root.position = Vector3(0, y, 0)
	add_child(root)
	var still := Node3D.new()   # 안 도는 것 (바깥 테·사슬): 한 덩어리로 합친다
	add_child(still)
	var outer := MeshInstance3D.new()
	outer.mesh = RuinKit.mesh("sky_ring_outer", M)
	outer.position = root.position
	still.add_child(outer)
	_inner = Node3D.new()
	root.add_child(_inner)
	var im := MeshInstance3D.new()
	im.mesh = RuinKit.mesh("sky_ring_inner", M)
	_inner.add_child(im)
	# 부딪힘: 바깥 테를 짧은 상자 24개로 (둥글어서 돌지 않아도 된다)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var n := 24
	var R := 4.6
	for k in n:
		var a := TAU * (k + 0.5) / n
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(TAU * R / n + 0.05, 0.4, 0.4)
		cs.shape = sh
		cs.position = Vector3(cos(a) * R, 0, sin(a) * R)
		cs.rotation.y = -a + PI * 0.5
		body.add_child(cs)
	body.set_meta("no_climb", true)
	# 네 기둥 꼭대기로 늘어진 사슬 (장식)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var top := Vector3(cos(a) * R, y, sin(a) * R)
		var foot := Vector3(signf(cos(a)) * 6.1, Arena.TIER3 + 0.35, signf(sin(a)) * 6.1)
		var d := top - foot
		var ch := MeshInstance3D.new()
		ch.mesh = RuinKit.mesh("chain", M)
		var up := d.normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		ch.transform = Transform3D(Basis(side, up * d.length(), side.cross(up)), foot)
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		still.add_child(ch)
	LowPoly.merge_static(still)


func _process(delta: float) -> void:
	if _inner:
		_inner.rotation.y += delta * 0.18
