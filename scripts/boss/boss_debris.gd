class_name BossDebris
extends Node3D
## 거상이 부순 기물에서 날아오는 돌덩이·수정 조각. 떨어질 자리가 바닥에 미리 보이고, 다 차오르는 순간 떨어진다.
## 그 밖에 바닥을 훑는 충격파(wave)와, 사람을 다치게 하는 공통 함수(hurt).

const GRAVITY := 22.0

var arena: Arena
var source: Node3D               # 다치게 한 쪽 (거상)
var from := Vector3.ZERO
var to := Vector3.ZERO
var time := 1.0
var radius := 1.5
var damage := 12
var _t := 0.0
var _vel := Vector3.ZERO
var _spin := Vector3.ZERO
var _model: Node3D
var _hot := false


## 조각 하나를 from 에서 to 로 던진다. time 초 뒤에 떨어진다. 함께 하는 보스전이면 방장이 정한 것을 모두가 똑같이 본다
static func toss(a: Arena, by: Node3D, piece: String, p0: Vector3, p1: Vector3, sec: float, r: float, dmg: int, size := 1.0) -> BossDebris:
	if by is Boss:
		if by.puppet and not by.replaying:
			return null
		by.tell("toss", [piece, p0, p1, sec, r, dmg, size])
	var d := BossDebris.new()
	d.arena = a
	d.source = by
	d.from = p0
	var lim := edge(a)
	p1.x = clampf(p1.x, -lim, lim)
	p1.z = clampf(p1.z, -lim, lim)
	p1.y = 0.0
	d.to = p1
	d.time = sec
	d.radius = r
	d.damage = dmg
	d._hot = piece == "shard"
	a.add_child(d)
	d.global_position = p0
	d._model = ColossusLayout.put(d, piece, a._mats, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO), false)
	BossMark.disc(a, p1, r, sec, BossMark.DEBRIS)
	return d


## 아직 남아 있는 바닥의 반 너비 (가장자리 조금 안쪽)
static func edge(a: Arena) -> float:
	return float(a.rings[clampi(a.alive_ring, 0, 3)]) - 0.8


func _ready() -> void:
	_vel = (to - from) / time
	_vel.y = (to.y - from.y) / time + 0.5 * GRAVITY * time
	_spin = Vector3(Vfx.rand(-7, 7), Vfx.rand(-5, 5), Vfx.rand(-7, 7))


func _physics_process(delta: float) -> void:
	_t += delta
	_vel.y -= GRAVITY * delta
	global_position += _vel * delta
	_model.rotation += _spin * delta
	if _t >= time:
		_land()


func _land() -> void:
	set_physics_process(false)
	for f in targets(arena):
		var d: Vector3 = f.global_position - to
		var dy := d.y
		d.y = 0.0
		if d.length() < radius + 0.3 and dy < 2.0:
			hurt(f, source, damage, to - d.normalized() * 0.3, {"react": "stagger" if damage >= 15 else "flinch", "guard": "normal", "projectile": true, "push": 4.0, "lift": 2.5})
	UltFx.use(null)
	UltFx._throw_rocks(arena, to, 7, 5.0, 0.0)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, to, Color(0.62, 0.86, 0.88) if _hot else Color(0.80, 0.77, 0.68), radius, 7)
	s.play(arena, to.y, false, 1)
	Audio.play("ult_shatter" if _hot else "pillar_break", to, -9.0 if _hot else -8.0, Vfx.rand(1.1, 1.4))
	queue_free()


## 이 컴퓨터가 움직이는, 살아 있는 사람들 (다치는 것은 저마다 자기 화면에서 정한다)
static func targets(a: Arena) -> Array:
	var out := []
	for f in a.fighters:
		if is_instance_valid(f) and not f.dead and f.get("net_puppet") != true:
			out.append(f)
	return out


## 온라인 친구까지 모두 (거상이 노릴 사람을 고를 때)
static func everyone(a: Arena) -> Array:
	return a.fighters.filter(func(f): return is_instance_valid(f) and not f.dead)


## 거상 쪽 공격이 사람에게 닿았다. 결과는 근접 공격과 같다 ("hit", "parried", "dodged" ...)
static func hurt(f: Node3D, by: Node3D, dmg: int, at: Vector3, more := {}) -> String:
	var k: float = by.damage_mult if by and by.get("damage_mult") != null else 1.0
	var info := {"move": "boss", "damage": maxi(1, roundi(dmg * k)), "react": "stagger", "guard": "break", "dir": "", "from": at}
	info.merge(more, true)
	return str(f.receive_attack(info, by if by else f))


## 바닥을 훑고 퍼지는 충격파: 뛰어서 넘는다. speed m/s 로 reach 까지
static func wave(a: Arena, by: Node3D, center: Vector3, reach: float, speed: float, dmg: int) -> void:
	if by is Boss:
		if by.puppet and not by.replaying:
			return
		by.tell("wave", [center, reach, speed, dmg])
	var w := Wave.new()
	w.arena = a
	w.by = by
	w.reach = reach
	w.speed = speed
	w.damage = dmg
	a.add_child(w)
	w.global_position = Vector3(center.x, center.y + 0.02, center.z)


class Wave extends Node3D:
	const CLEAR := 0.42       # 발이 이만큼 떠 있으면 넘은 것
	var arena: Arena
	var by: Node3D
	var reach := 14.0
	var speed := 10.0
	var damage := 16
	var _r := 1.6
	var _done := {}
	var _rings: Array[MeshInstance3D] = []

	func _ready() -> void:
		for i in 2:
			var mi := Vfx.plane(self, UltFx.tube_mesh(0.9), UltFx.TUBE, Color(1.0, 0.46, 0.14) if i == 0 else Color(1.0, 0.82, 0.45), 1)
			var m := mi.material_override as ShaderMaterial
			m.set_shader_parameter("mode", 1)
			m.set_shader_parameter("fade", 1.0)
			m.set_shader_parameter("seed", Vfx.rand(0.0, 50.0))
			_rings.append(mi)
		_size()

	func _size() -> void:
		var h := 1.0
		_rings[0].scale = Vector3(_r, h, _r)
		_rings[1].scale = Vector3(_r * 0.97, h * 0.6, _r * 0.97)

	func _physics_process(delta: float) -> void:
		var was := _r
		_r += speed * delta
		_size()
		var left := clampf((reach - _r) / (reach * 0.25), 0.0, 1.0)
		for mi in _rings:
			(mi.material_override as ShaderMaterial).set_shader_parameter("fade", left)
		for f in BossDebris.targets(arena):
			if _done.has(f):
				continue
			var d: Vector3 = f.global_position - global_position
			var y := d.y
			d.y = 0.0
			if d.length() < was - 0.5 or d.length() > _r + 0.35:
				continue
			if d.length() < _r - 0.7:
				_done[f] = true   # 이미 지나갔다
				continue
			if y < CLEAR and y > -1.0:
				_done[f] = true
				BossDebris.hurt(f, by, damage, global_position, {"react": "stagger", "guard": "unblockable", "push": 5.0, "lift": 4.5})
		if _r >= reach:
			queue_free()
