class_name AltarProp
extends AnimatableBody3D
## 거상의 제단에서 거상이 부수는 기물: 봉인 탑, 둥근 기둥, 담, 수정, 돌손.
## 사람은 부술 수 없고 오르거나 숨는 데 쓴다. 거상의 공격이 닿으면 부서진다 (smash):
##   탑·기둥  맞은 쪽으로 쓰러진다. 덮칠 자리가 바닥에 보이고, 깔리면 크게 다친다
##   담·돌손  토막이 사방으로 날아간다 (하나는 가까운 사람 쪽으로)
##   수정     날카로운 조각 여럿이 튄다
## 부서진 자리엔 돌무더기가 남고, 단계가 바뀌면 땅에서 다시 솟는다 (regrow). 위에 서 있으면 함께 떠오른다.

signal smashed(prop: AltarProp)

const KINDS := {
	"tower": {"box": Vector3(2.9, 8.0, 2.9), "parts": [["tower_base", 0.0], ["tower_mid", 2.6], ["tower_top", 5.2]], "fall": 1.15, "crush": 30, "chunks": 3, "r": 1.9, "half": 1.7},
	"pillar": {"box": Vector3(1.45, 6.2, 1.45), "parts": [["pillar_base", 0.0], ["pillar_mid", 2.2], ["pillar_top", 4.4]], "fall": 0.95, "crush": 24, "chunks": 2, "r": 1.2, "half": 1.1},
	"wall": {"box": Vector3(4.4, 3.0, 0.9), "parts": [["wall", 0.0]], "chunks": 5, "r": 1.7},
	"crystal": {"box": Vector3(1.6, 2.2, 1.6), "parts": [["crystal", 0.0]], "chunks": 7, "r": 1.2, "piece": "shard"},
	"hand": {"box": Vector3(2.5, 2.5, 2.0), "parts": [["hand", 0.0]], "chunks": 5, "r": 1.5},
}
const PIECES := ["chunk_a", "chunk_b", "chunk_c"]

var arena: Arena
var kind := ""
var ring := 0
var broken := false
var spec := {}
var _visual: Node3D
var _rubble: StaticBody3D
var _home := Vector3.ZERO
var _fall_dir := Vector3.ZERO
var _busy: Tween


## 켜 둔 채로 자리를 옮기면 엔진이 제자리(0,0)로 되돌린다: 태어날 때부터 끈다
func _init() -> void:
	sync_to_physics = false


func setup(a: Arena, kind_: String, at: Vector3, yaw: float, ring_: int) -> void:
	arena = a
	kind = kind_
	ring = ring_
	spec = KINDS[kind]
	_home = at
	position = at
	rotation.y = deg_to_rad(yaw)
	collision_layer = 1
	collision_mask = 0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = spec.box
	c.shape = b
	c.position.y = b.size.y * 0.5
	add_child(c)
	_visual = Node3D.new()
	add_child(_visual)
	for p in spec.parts:
		ColossusLayout.put(_visual, p[0], a._mats, Transform3D(Basis(), Vector3(0, p[1], 0)))
	LowPoly.merge_children(_visual)


func reach() -> float:
	return float(spec.r)


func tall() -> bool:
	return spec.has("fall")


## 거상의 공격에 닿았다. dir: 밀린 쪽, by: 거상
func smash(dir: Vector3, by: Node3D) -> void:
	if broken or ring > arena.alive_ring:
		return
	if by is Colossus:
		if by.puppet and not by.replaying:
			return   # 손님 화면: 방장의 거상이 부쉈을 때만
		by.tell("smash", [arena.props.find(self), dir])
	broken = true
	collision_layer = 0
	if _busy and _busy.is_valid():
		_busy.kill()
	position = _home
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3.BACK.rotated(Vector3.UP, Vfx.rand(0, TAU))
	_fall_dir = dir
	Audio.play("pillar_crack", global_position + Vector3.UP * 1.5, 3.0, 0.8)
	smashed.emit(self)
	if tall():
		_topple(by)
	else:
		_visual.visible = false
		_burst(by, int(spec.chunks), global_position + Vector3.UP * float(spec.box.y) * 0.55)
		_leave_rubble()


func _topple(by: Node3D) -> void:
	var h := float(spec.box.y)
	var t := float(spec.fall)
	var yaw := atan2(_fall_dir.x, _fall_dir.z)
	BossMark.line(arena, global_position + _fall_dir * float(spec.r) * 0.4, yaw, h, float(spec.half) * 2.0, t, BossMark.DANGER)
	_burst(by, int(spec.chunks), global_position + Vector3.UP * h * 0.6)
	var axis := (global_basis.inverse() * Vector3.UP.cross(_fall_dir)).normalized()
	_busy = create_tween()
	_busy.tween_method(func(a: float): _visual.basis = Basis(axis, a), 0.0, deg_to_rad(86.0), t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	_busy.tween_callback(_crush.bind(by))
	_busy.tween_interval(0.25)
	_busy.tween_property(_visual, "position:y", -2.6, 0.7).set_ease(Tween.EASE_IN)
	_busy.tween_callback(func(): _visual.visible = false)


func _crush(by: Node3D) -> void:
	var h := float(spec.box.y)
	var side := Vector3(-_fall_dir.z, 0, _fall_dir.x)
	for f in BossDebris.targets(arena):
		var to: Vector3 = f.global_position - global_position
		var along := to.dot(_fall_dir)
		if along > 0.2 and along < h + 0.5 and absf(to.dot(side)) < float(spec.half) + 0.3 and to.y < 2.6:
			BossDebris.hurt(f, by, int(spec.crush), global_position, {"guard": "unblockable", "knockdown": true, "push": 4.0, "lift": 2.0})
	UltFx.use(null)
	for k in 3:
		var p := global_position + _fall_dir * h * (0.3 + 0.32 * k)
		UltFx._throw_rocks(arena, p, 8, 6.0, 0.0)
		var s := Vfx.Sprites.new()
		UltFx._dust_ring(s, p, Color(0.82, 0.80, 0.72), 2.6, 8)
		s.play(arena, 0.0, false, 1)
	Audio.play("pillar_break", global_position + _fall_dir * h * 0.6, 3.0, 0.75)
	_leave_rubble()


## 조각들이 날아간다: 하나는 가장 가까운 사람이 있는 곳으로, 나머지는 흩어진다
func _burst(by: Node3D, n: int, at: Vector3) -> void:
	if by is Colossus and by.puppet:
		return   # 조각은 방장이 던진 것을 받는다
	var folk := BossDebris.everyone(arena)
	folk.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for i in n:
		var a := atan2(_fall_dir.x, _fall_dir.z) + Vfx.rand(-1.25, 1.25)
		var land := global_position + Vector3(sin(a), 0, cos(a)) * Vfx.rand(4.0, 11.0)
		var sec := Vfx.rand(1.0, 1.45)
		if i == 0 and not folk.is_empty() and folk[0].global_position.distance_to(global_position) < 20.0:
			var v: Vector3 = folk[0].velocity
			land = folk[0].global_position + Vector3(v.x, 0, v.z) * sec * 0.45
		var shard: bool = spec.get("piece", "") == "shard"
		BossDebris.toss(arena, by, "shard" if shard else PIECES[i % 3], at + Vector3(Vfx.rand(-0.6, 0.6), Vfx.rand(-0.5, 0.5), Vfx.rand(-0.6, 0.6)), land,
				sec, 1.1 if shard else 1.45, 9 if shard else 13, 1.5 if shard else Vfx.rand(1.0, 1.35))


func _leave_rubble() -> void:
	if _rubble == null:
		_rubble = StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = 1.15
		s.height = 0.7
		c.shape = s
		c.position.y = 0.35
		_rubble.add_child(c)
		ColossusLayout.put(_rubble, "rubble", arena._mats)
		get_parent().add_child(_rubble)
		_rubble.position = _home
	_rubble.visible = true
	_rubble.collision_layer = 1


## 돌무더기가 다시 날아오른다 (거상이 땅을 내리쳤을 때). 남은 것이 없으면 false
func fling_rubble(by: Node3D, land: Vector3) -> bool:
	if _rubble == null or not _rubble.visible or ring > arena.alive_ring:
		return false
	_rubble.visible = false
	_rubble.collision_layer = 0
	if by is Colossus:
		if by.puppet:
			return true
		by.tell("fling", [arena.props.find(self)])
	BossDebris.toss(arena, by, "boulder", global_position + Vector3.UP * 0.5, land, 1.5, 2.1, 18, 1.0)
	return true


func has_rubble() -> bool:
	return broken and _rubble != null and _rubble.visible


## 땅에서 다시 솟는다
func regrow() -> void:
	if not broken or ring > arena.alive_ring:
		return
	broken = false
	if _busy and _busy.is_valid():
		_busy.kill()
	if _rubble:
		_rubble.visible = false
		_rubble.collision_layer = 0
	var h := float(spec.box.y)
	_visual.basis = Basis.IDENTITY
	_visual.position = Vector3.ZERO
	_visual.visible = true
	position = _home + Vector3.DOWN * (h + 0.1)
	collision_layer = 1
	Audio.play("floor_warn", _home, -6.0, 0.7)
	UltFx.use(null)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, _home, Color(0.62, 0.90, 0.88), reach() * 1.5, 8)
	s.play(arena, 0.0, false, 1)
	_busy = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_busy.tween_property(self, "position:y", _home.y, 1.6 if tall() else 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
