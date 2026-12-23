class_name SkillWall
extends StaticBody3D
## 벽 세우기: 땅에서 솟아 잠깐 서 있는 돌벽. 화살·총알을 막고, 밟고 올라설 수 있다.
##   - 앞을 보고 쓰면 앞에 넓은 벽, 발밑을 보고 쓰면 네모 돌기둥이 솟아 나를 태우고 올라간다
##   - 솟는 자리에 있던 사람은 누구든 위로 태워진다. 칼·투사체에 맞으면 금이 가다 무너지고, 필살기에는 한 번에 부서진다
##   - 한 사람이 하나만 세운다 (새로 세우면 앞의 것은 무너진다)
## 온라인: 벽마다 주인(세운 사람) 컴퓨터가 내구도를 정한다 (live). 다른 컴퓨터는 칼이 닿으면 주인에게 알리기만 한다.
## 수치는 CharacterBuild.SKILLS.barricade

const GROUP := "skill_walls"
const WALL := Vector3(3.4, 2.25, 0.62)     # 앞에 세우는 벽 (너비, 높이, 두께)
const PILLAR := Vector3(1.9, 2.7, 1.9)     # 발밑에서 솟는 기둥
const RISE := 0.24                         # 솟는 시간
const SINK := 0.45                         # 무너지고 사라지는 시간
const AHEAD := 2.3                         # 앞에 세울 때 거리
const LOOK_DOWN := -0.85                   # 이보다 아래(라디안)를 보면 발밑에 세운다
const POP := 4.2                           # 다 솟으면 태운 사람을 살짝 튕겨 올리는 빠르기
const MELEE := 2.5                         # 칼은 화살보다 벽을 잘 부순다 (서너 번이면 무너진다)
const COLOR := Color(1.0, 0.78, 0.38)

var by: Fighter
var live := true                # 이 컴퓨터가 내구도를 정한다 (세운 쪽)
var size := WALL
var hp := 65
var max_hp := 65
var life := 6.0
var broken := false
var _t := 0.0
var _top := 0.0                 # 지금 솟은 높이
var _risen := false
var _slab: CollisionShape3D
var _visual: Node3D
var _chunks: Array[Node3D] = []
var _cracks: Array[Node3D] = []
var _glow: StandardMaterial3D
var _flash := 0.0
var _ground: Node3D             # 딛고 선 땅 (움직이는 발판이면 같이 움직인다)
var _ground_xf := Transform3D.IDENTITY


## who 가 세울 자리 {pos, yaw, pillar, h}. 세울 땅이 없으면 {}
static func spot(who: Fighter, fwd: Vector3, pitch: float) -> Dictionary:
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var under := pitch < LOOK_DOWN
	var s := PILLAR if under else WALL
	var from := who.global_position + Vector3.UP * 1.0
	var ahead := 0.0
	if not under:
		# 앞이 막혀 있으면 그 앞까지만 (벽 속에 세우지 않게)
		ahead = AHEAD
		var block := _ray(who, from, from + fwd * (AHEAD + 0.5))
		if not block.is_empty():
			ahead = from.distance_to(block.position) - 0.5
			if ahead < 1.0:
				return {}
	var at := from + fwd * ahead
	var hit := _ray(who, at + Vector3.UP * 0.8, at + Vector3.DOWN * 3.6)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.6:
		return {}
	var h := s.y
	if under:
		# 머리 위가 낮으면 끼이지 않게 덜 솟는다
		var roof := _ray(who, from, from + Vector3.UP * (s.y + 1.2))
		if not roof.is_empty():
			h = minf(h, (roof.position as Vector3).y - (hit.position as Vector3).y - 2.0)
			if h < 0.9:
				return {}
	return {"pos": hit.position, "yaw": atan2(-fwd.x, -fwd.z), "pillar": under, "h": h}


static func _ray(who: Fighter, a: Vector3, b: Vector3) -> Dictionary:
	var skip: Array[RID] = []
	for n in who.get_tree().get_nodes_in_group("grabbable"):
		if n is CollisionObject3D:
			skip.append((n as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, skip)
	return who.get_world_3d().direct_space_state.intersect_ray(q)


static func raise(who: Fighter, at: Dictionary, is_live := true) -> SkillWall:
	if is_instance_valid(who.skill_wall):
		who.skill_wall.crumble()
	var d: Dictionary = CharacterBuild.SKILLS.barricade
	var w := SkillWall.new()
	w.by = who
	w.live = is_live
	w.max_hp = int(d.hp)
	w.hp = w.max_hp
	w.life = float(d.duration)
	w.size = PILLAR if at.pillar else WALL
	w.size.y = clampf(float(at.h), 0.9, w.size.y)
	w.position = at.pos
	w.rotation.y = float(at.yaw)
	who.get_parent().add_child(w)
	who.skill_wall = w
	return w


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 1 | 2
	collision_mask = 0
	_slab = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_slab.shape = box
	_slab.position.y = -size.y * 0.5
	add_child(_slab)
	_build()
	var hit := _ray(by, global_position + Vector3.UP * 0.4, global_position + Vector3.DOWN * 0.6)
	if not hit.is_empty() and hit.collider is Node3D:
		_ground = hit.collider
		_ground_xf = _ground.global_transform.affine_inverse() * global_transform
	Audio.play("wall_rise", global_position + Vector3.UP)
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, COLOR, maxf(size.x, size.z) * 0.75, 0.4)
	for i in 3:
		var x := (float(i) - 1.0) * size.x * 0.36
		Fx.impact(get_parent(), to_global(Vector3(x, 0.1, 0)), Vector3.UP, Color(0.78, 0.7, 0.58), 12)


## 세로로 선 돌판 여러 장 + 위아래 청동 띠 + 돌판 사이에서 새어 나오는 금빛 결속 무늬
func _build() -> void:
	_visual = Node3D.new()
	_visual.position.y = -size.y
	add_child(_visual)
	var mats: Dictionary = by.arena._mats if by.get("arena") is Arena else {}
	var stone: Material = mats.get("stone", _plain_stone())
	var stone2: Material = mats.get("stone2", stone)
	var band: Material = mats.get("brass", LowPoly.mat(Color(0.7, 0.55, 0.34), 0.58, 0.5))
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = COLOR
	var crack := LowPoly.mat(Color(0.34, 0.26, 0.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 4 if size.x > 2.5 else 2
	var cw := size.x / n
	for i in n:
		var c := Node3D.new()
		c.position = Vector3((float(i) + 0.5) * cw - size.x * 0.5, 0, 0)
		_visual.add_child(c)
		_chunks.append(c)
		var deep := size.z - (0.0 if i % 2 == 0 else 0.1)
		var h := size.y - 0.02
		# 아래는 넓은 받침, 가운데 판, 위는 덮개돌. 판마다 두께가 조금씩 달라 그림자가 진다
		_stone(c, LowPoly.rounded_box(Vector3(cw - 0.05, h - 0.5, deep - 0.12), 0.05), stone if i % 2 == 0 else stone2, Vector3(0, h * 0.5, 0))
		_stone(c, LowPoly.rounded_box(Vector3(cw - 0.01, 0.4, size.z + 0.1), 0.05), stone2, Vector3(0, 0.2, 0))
		_stone(c, LowPoly.rounded_box(Vector3(cw - 0.01, 0.26, size.z), 0.05), stone, Vector3(0, h - 0.13, 0))
		for f in [1.0, -1.0]:
			LowPoly.part(c, LowPoly.box(Vector3(cw - 0.05, 0.07, 0.03)), band, Vector3(0, h - 0.34, f * (deep * 0.5 - 0.055)))
			LowPoly.part(c, LowPoly.box(Vector3(cw - 0.05, 0.07, 0.03)), band, Vector3(0, 0.47, f * (deep * 0.5 - 0.055)))
			# 가운데 새긴 마름모 (청동 테 + 금빛 심)
			var y := h * 0.52
			var z: float = f * (deep * 0.5 - 0.055)
			LowPoly.part(c, LowPoly.box(Vector3(0.3, 0.3, 0.04)), band, Vector3(0, y, z), Vector3(0, 0, 45))
			LowPoly.part(c, LowPoly.box(Vector3(0.17, 0.17, 0.06)), _glow, Vector3(0, y, z), Vector3(0, 0, 45))
			for s in [1.0, -1.0]:
				LowPoly.part(c, LowPoly.box(Vector3(0.035, h * 0.2, 0.04)), _glow, Vector3(0, y + s * h * 0.23, z))
			# 맞을수록 드러나는 금
			for k in 2:
				var m := _crack(crack, rng, h * rng.randf_range(0.3, 0.5))
				m.position = Vector3((rng.randf_range(0.12, 0.34) if k == 0 else rng.randf_range(-0.34, -0.12)) * cw, rng.randf_range(0.5, 0.66) * h, z + f * 0.012)
				c.add_child(m)
				m.visible = false
				_cracks.append(m)
	if size.z > 1.0:
		# 기둥은 옆면도 앞면처럼 꾸민다
		for sx in [1.0, -1.0]:
			var side := _chunks[n - 1 if sx > 0.0 else 0]
			var x: float = sx * (cw * 0.5 - 0.02)
			for y in [0.47, size.y - 0.36]:
				LowPoly.part(side, LowPoly.box(Vector3(0.03, 0.07, size.z - 0.12)), band, Vector3(x, y, 0))
			for z in [-0.45, 0.45]:
				LowPoly.part(side, LowPoly.box(Vector3(0.04, 0.3, 0.3)), band, Vector3(x, size.y * 0.52, z), Vector3(45, 0, 0))
				LowPoly.part(side, LowPoly.box(Vector3(0.06, 0.17, 0.17)), _glow, Vector3(x, size.y * 0.52, z), Vector3(45, 0, 0))
				for s in [1.0, -1.0]:
					LowPoly.part(side, LowPoly.box(Vector3(0.04, size.y * 0.2, 0.035)), _glow, Vector3(x, size.y * (0.52 + s * 0.23), z))
			LowPoly.part(side, LowPoly.box(Vector3(0.04, size.y - 0.75, 0.05)), _glow, Vector3(x, size.y * 0.5, 0))
	# 돌판 사이 틈으로 새는 빛
	for i in n - 1:
		LowPoly.part(_chunks[i], LowPoly.box(Vector3(0.05, size.y - 0.55, size.z - 0.2)), _glow, Vector3(cw * 0.5, size.y * 0.5, 0))


## 지그재그로 갈라진 금 하나 (아래로 갈수록 가늘다)
static func _crack(m: Material, rng: RandomNumberGenerator, length: float) -> Node3D:
	var root := Node3D.new()
	var at := Vector2(0, length * 0.5)
	for i in 5:
		var to := at + Vector2(rng.randf_range(0.05, 0.13) * (1.0 if i % 2 == 0 else -1.0), -length / 5.0)
		var d := to - at
		LowPoly.part(root, LowPoly.box(Vector3(0.036 - 0.005 * i, d.length() + 0.012, 0.012)), m, Vector3((at.x + to.x) * 0.5, (at.y + to.y) * 0.5, 0),
				Vector3(0, 0, rad_to_deg(d.angle()) + 90.0))
		at = to
	return root


## 이미 둥글린 돌 덩어리를 그대로 붙인다 (LowPoly.part 는 기본 도형만 받는다)
static func _stone(parent: Node3D, mesh: ArrayMesh, material: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)


static func _plain_stone() -> Material:
	return RenderStyle.surface(LowPoly.mat(Color(0.72, 0.66, 0.56), 0.9), "stone")


func _physics_process(delta: float) -> void:
	if broken:
		return
	_t += delta
	if is_instance_valid(_ground) and _ground.is_inside_tree():
		var want := _ground.global_transform * _ground_xf
		if want.origin.distance_squared_to(global_position) > 0.000001:
			global_transform = want
	if not _risen:
		_top = size.y * ease(clampf(_t / RISE, 0.0, 1.0), 0.45)
		_risen = _t >= RISE
		_slab.position.y = _top - size.y * 0.5
		_visual.position.y = _top - size.y
		_lift()
	if _t >= life:
		crumble()


func _process(delta: float) -> void:
	if broken:
		return
	_flash = maxf(_flash - delta * 4.0, 0.0)
	# 사라지기 1.5초 전부터 깜빡여 알려 준다
	var left := life - _t
	var pulse := 0.85 + 0.15 * sin(_t * 5.0) if left > 1.5 else 0.55 + 0.45 * sin(_t * 18.0)
	_glow.albedo_color = COLOR.lerp(Color.WHITE, _flash) * Color(pulse, pulse, pulse)


## 솟는 자리에 있는 사람을 위로 태운다 (이 컴퓨터가 움직이는 몸만. 남의 몸은 받은 위치대로)
func _lift() -> void:
	for n in get_tree().get_nodes_in_group("grabbable"):
		var f := n as Fighter
		if f == null or f is NetDuelist or f.dead or not _over(f.global_position, 0.32):
			continue
		var y := f.global_position.y - global_position.y
		if y < -0.5 or y > _top + 0.05:
			continue
		f.global_position.y = global_position.y + _top + 0.02
		f.velocity.y = POP if _risen else maxf(f.velocity.y, 0.0)


func _over(p: Vector3, pad: float) -> bool:
	var l := to_local(p)
	return absf(l.x) < size.x * 0.5 + pad and absf(l.z) < size.z * 0.5 + pad


## 이 사람이 벽 위에 서 있나
func holds(f: Node3D) -> bool:
	var y := f.global_position.y - global_position.y
	return not broken and _over(f.global_position, 0.35) and y > size.y - 0.4 and y < size.y + 1.6


## p 에서 벽 겉면까지 수평 거리
func gap(p: Vector3) -> float:
	var l := to_local(p)
	return Vector2(maxf(absf(l.x) - size.x * 0.5, 0.0), maxf(absf(l.z) - size.z * 0.5, 0.0)).length()


## a → b 선이 이 벽을 지나나 (pad: 몸 굵기만큼 넓게)
func crosses(a: Vector3, b: Vector3, pad := 0.0) -> bool:
	if broken:
		return false
	var box := AABB(Vector3(-size.x * 0.5 - pad, _top - size.y, -size.z * 0.5 - pad), Vector3(size.x + pad * 2.0, size.y, size.z + pad * 2.0))
	return box.intersects_segment(to_local(a), to_local(b)) != null


## p 에서 to 로 갈 때 돌아 나갈 벽 모서리
func corner(p: Vector3, to: Vector3) -> Vector3:
	var a := to_local(p)
	var b := to_local(to)
	var side := signf(a.x + b.x * 0.5)
	if side == 0.0:
		side = 1.0
	var out := Vector3(side * (size.x * 0.5 + 0.75), 0, 0)
	if absf(a.x) > size.x * 0.5 + 0.3:
		out.z = signf(b.z - a.z) * (size.z * 0.5 + 0.6)   # 옆까지 나왔으면 벽 너머로
	var g := to_global(out)
	g.y = p.y
	return g


static func all(n: Node) -> Array:
	return n.get_tree().get_nodes_in_group(GROUP).filter(func(w): return not w.broken) if n.is_inside_tree() else []


## 두 몸 사이(가슴 높이)를 막은 벽. 없으면 null
static func between(a: Node3D, b: Node3D) -> SkillWall:
	for w in all(a):
		if w != b and w.crosses(a.global_position + Vector3.UP * 1.1, b.global_position + Vector3.UP * 1.1):
			return w
	return null


# ---------------- 맞기, 무너지기 ----------------

func take_hit(info: Dictionary, dir: Vector3, attacker: Node3D = null) -> String:
	if broken:
		return "none"
	var shot := bool(info.get("projectile", false))
	var dmg := 999 if str(info.get("move", "")) == "special" else maxi(int(float(info.get("damage", 0)) * (1.0 if shot else MELEE)), 1)
	_struck(dir)
	if live:
		hurt(dmg, dir)
	elif not shot and by is NetDuelist and (by as NetDuelist).link != null and not (attacker is NetDuelist):
		(by as NetDuelist).link.send_wall_hit(by, dmg)
	if not shot:
		Fx.hitstop(get_parent(), 0.04)
	return "blocked" if shot else "none"


## 주인 컴퓨터: 내구도를 깎고, 다 닳으면 무너뜨려 모두에게 알린다
func hurt(dmg: int, dir := Vector3.ZERO) -> void:
	if broken:
		return
	hp -= dmg
	_show_cracks()
	if hp <= 0:
		crumble(dir)
		if is_instance_valid(by) and by.skills:
			by.skills.ended.emit("barricade")


func _struck(dir: Vector3) -> void:
	_flash = 1.0
	Audio.play("pillar_crack", global_position + Vector3.UP * 1.2)
	Fx.impact(get_parent(), global_position + Vector3.UP * 1.2 - dir * 0.4, -dir + Vector3.UP * 0.4, Color(0.8, 0.72, 0.6), 12)
	if not live:
		_show_cracks(1)
	var tw := create_tween()
	tw.tween_property(_visual, "position:z", 0.05, 0.04)
	tw.tween_property(_visual, "position:z", -0.04, 0.05)
	tw.tween_property(_visual, "position:z", 0.0, 0.05)


## 닳은 만큼 금을 드러낸다. more: 내구도를 모르는 쪽은 맞을 때마다 조금씩
func _show_cracks(more := 0) -> void:
	if more > 0:
		hp = maxi(hp - 16, 1)
	var shown := int(ceilf((1.0 - float(maxi(hp, 0)) / max_hp) * _cracks.size()))
	for i in _cracks.size():
		_cracks[(i * 5) % _cracks.size()].visible = i < shown


## 무너진다: 돌판이 조각조각 기울어 가라앉는다
func crumble(dir := Vector3.ZERO) -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	_slab.set_deferred("disabled", true)
	var hard := dir != Vector3.ZERO
	Audio.play("pillar_break", global_position + Vector3.UP, 0.0 if hard else -7.0, 1.25)
	var local := global_basis.inverse() * dir
	var tw := create_tween().set_parallel(true)
	for i in _chunks.size():
		var c := _chunks[i]
		var lean := deg_to_rad(SkillFx.rng.randf_range(35, 70) if hard else SkillFx.rng.randf_range(4, 12))
		var s := signf(local.z) if absf(local.z) > 0.05 else (1.0 if i % 2 == 0 else -1.0)
		var wait := 0.03 * i
		tw.tween_property(c, "rotation", Vector3(lean * s, 0, SkillFx.rng.randf_range(-0.25, 0.25)), SINK).set_delay(wait).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(c, "position:y", -size.y - 0.4, SINK + 0.2).set_delay(wait + (0.18 if hard else 0.0)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		Fx.impact(get_parent(), c.global_position + Vector3.UP * (0.4 + 0.4 * i), dir + Vector3.UP * 0.6, Color(0.8, 0.72, 0.6), 14 if hard else 7)
	tw.chain().tween_callback(queue_free)
