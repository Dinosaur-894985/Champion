extends SceneTree
## A 하늘 결투 신전의 움직이는 장치 점검 (scripts/arena/sky_motion.gd)
##  1) 바람 기둥: 들어서면 6m 넘게 떠오르고, 꼭대기(top) 근처에서 맴돈다 (너무 높이 날아가지 않는다)
##  2) 떠다니는 돌판: 위에 올라선 몸이 3초 동안 돌판과 함께 움직인다 (떨어지지 않는다)
##  3) 하늘 고리: 위에서 내려다보면 바깥 테에 부딪힌다 (갈고리를 걸 수 있다)
## 실행: godot --headless --fixed-fps 60 -s res://tests/sky_motion_test.gd

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.map_choice = "a"
	Game.test_player_build = CharacterBuild.new()
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > 3:
		print("SKY_MOTION => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _part > 3:
		return false
	var p: Player = _game.player
	if not p.controls_enabled:
		return false
	_f += 1
	var arena: Arena = _game.arena
	var mo: SkyMotion = arena.motion
	if mo == null:
		_fail.append("장치 없음")
		_part = 3
		_next()
		return false
	match _part:
		1:
			var up: Updraft = mo.updrafts[0]
			if _f == 1:
				p.global_position = up.global_position + Vector3.UP * 0.1
				p.velocity = Vector3.ZERO
			var h := p.global_position.y - up.global_position.y
			_v.max_h = maxf(float(_v.get("max_h", 0.0)), h)
			if _f == 300:
				print("updraft max_h=%.2f now=%.2f" % [_v.max_h, h])
				if float(_v.max_h) < 6.0:
					_fail.append("바람 기둥이 덜 띄움 %.1f" % _v.max_h)
				if float(_v.max_h) > up.top + 3.0:
					_fail.append("바람 기둥이 너무 높이 %.1f" % _v.max_h)
				_next()
		2:
			var fr: SkyFerry = mo.ferries[0]
			if _f <= 3:
				p.global_position = fr.global_position + Vector3.UP * 0.05
				p.velocity = Vector3.ZERO
			if _f == 4:
				_v.start = fr.global_position
			if _f == 184:
				var d := Vector2(p.global_position.x - fr.global_position.x, p.global_position.z - fr.global_position.z).length()
				var dy := p.global_position.y - fr.global_position.y
				var moved := (fr.global_position - (_v.start as Vector3)).length()
				print("ferry moved=%.2f off=%.2f dy=%.2f" % [moved, d, dy])
				if moved < 2.0:
					_fail.append("돌판이 안 움직임")
				if d > SkyFerry.SIZE * 0.5 or absf(dy) > 0.5:
					_fail.append("돌판에서 떨어짐 off=%.2f dy=%.2f" % [d, dy])
				_next()
		3:
			if _f == 10:
				var y: float = arena._lay.sky_ring.y
				var q := PhysicsRayQueryParameters3D.create(Vector3(4.6, y + 3.0, 0), Vector3(4.6, y - 3.0, 0), 1)
				var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
				print("ring hit=", not hit.is_empty())
				if hit.is_empty():
					_fail.append("하늘 고리에 안 닿음")
				_next()
	return false
