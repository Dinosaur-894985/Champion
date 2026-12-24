class_name BossBoulder
extends Node3D
## 거상이 던진 바위. 사람 쪽으로 크게 휘어 날아가고, 기물에 먼저 닿으면 기물이 대신 부서진다.
## 튕겨내거나(막기 직전) 반사 방벽으로 받으면 거상에게 되돌아가 크게 휘청이게 한다.

const GRAVITY := 13.0
const HIT_R := 1.35

var arena: Arena
var boss: Colossus
var to := Vector3.ZERO
var _vel := Vector3.ZERO
var _back := false
var _model: Node3D
var _t := 0.0
var _life := 6.0


static func hurl(a: Arena, by: Colossus, from: Vector3, at: Node3D) -> BossBoulder:
	var d := from.distance_to(at.global_position)
	var sec := clampf(d / 21.0, 0.55, 1.35)
	var v: Vector3 = at.velocity
	var land := at.global_position + Vector3(v.x, 0, v.z) * sec * 0.55
	var vel := (land + Vector3.UP * 0.7 - from) / sec + Vector3.UP * 0.5 * GRAVITY * sec
	return launch(a, by, from, land, vel, sec)


static func launch(a: Arena, by: Colossus, from: Vector3, land: Vector3, vel: Vector3, sec: float) -> BossBoulder:
	by.tell("rock", [from, land, vel, sec])
	var b := BossBoulder.new()
	b.arena = a
	b.boss = by
	b.to = land
	b._vel = vel
	a.add_child(b)
	b.global_position = from
	b._model = ColossusLayout.put(b, "boulder", a._mats)
	BossMark.disc(a, Vector3(b.to.x, 0.0, b.to.z), 2.3, sec)
	return b


func _physics_process(delta: float) -> void:
	_t += delta
	_life -= delta
	if _back:
		if not is_instance_valid(boss) or boss.dead or _life <= 0.0:
			_shatter()
			return
		var aim := boss.rig.at("torso", Vector3(0, 1.7, 0.8))
		global_position = global_position.move_toward(aim, 30.0 * delta)
		if global_position.distance_to(aim) < 1.0:
			boss.rock_back()
			_shatter()
		return
	_vel.y -= GRAVITY * delta
	var was := global_position
	global_position += _vel * delta
	_model.rotation.x += 6.0 * delta
	for f in BossDebris.targets(arena):
		var c: Vector3 = f.global_position + Vector3.UP * 0.95
		if Geometry3D.get_closest_point_to_segment(c, was, global_position).distance_to(c) < HIT_R:
			var r := BossDebris.hurt(f, boss, 24, was, {"guard": "normal", "projectile": true, "push": 9.0, "lift": 4.0, "knockdown": true})
			if r in ["parried", "reflected", "blocked"]:
				if r == "blocked":
					_shatter()   # 그냥 막으면 눈앞에서 부서진다
					return
				_back = true
				_life = 3.0
				Audio.play("parry", global_position, 3.0, 0.7)
				return
			if r != "dodged":
				_shatter()
				return
	for p in arena.props:
		if not p.broken:
			var d: Vector3 = p.global_position - global_position
			var h := float(p.spec.box.y)
			if Vector2(d.x, d.z).length() < p.reach() + 0.7 and global_position.y < h + 0.6:
				p.smash(_vel, boss)
				_shatter()
				return
	if global_position.y <= 0.5:
		_land()


func _land() -> void:
	for f in BossDebris.targets(arena):
		var d: Vector3 = f.global_position - global_position
		if Vector2(d.x, d.z).length() < 2.5 and d.y < 1.6:
			BossDebris.hurt(f, boss, 18, global_position, {"guard": "normal", "projectile": true, "push": 7.0, "lift": 4.0})
	if is_instance_valid(boss):
		boss.shake(0.6, global_position, 14.0)
	_shatter()


func _shatter() -> void:
	set_physics_process(false)
	UltFx.use(null)
	UltFx._throw_rocks(arena, global_position, 16, 8.0, 0.0)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, Vector3(global_position.x, maxf(global_position.y - 0.4, 0.0), global_position.z), Color(0.70, 0.70, 0.66), 2.8, 9)
	s.play(arena, 0.0, false, 1)
	Audio.play("pillar_break", global_position, 1.0, 0.85)
	queue_free()
