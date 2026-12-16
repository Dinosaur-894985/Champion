extends SceneTree
## B 미래 항구의 움직이는 장치 점검 (scripts/arena/harbor_motion.gd)
##  1) 매달린 짐 캡슐: 위에 올라선 몸이 3초 동안 캡슐과 함께 움직인다 (떨어지지 않는다)
##  2) 짐 컨베이어: 가만히 서 있어도 실려 가는 쪽으로 2m 넘게 옮겨진다
##  3) 캡슐이 오가는 길이 탑·단·벽·등대 같은 구조물을 뚫지 않는다 (한 바퀴 동안)
## 실행: godot --headless --fixed-fps 60 -s res://tests/harbor_motion_test.gd

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.map_choice = "b"
	Game.test_player_build = CharacterBuild.new()
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > 3:
		print("HARBOR_MOTION => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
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
	var hm: HarborMotion = arena.harbor
	if hm == null:
		_fail.append("장치 없음")
		_part = 3
		_next()
		return false
	match _part:
		1:
			var c: HarborCargo = hm.cargos[0]
			if _f <= 3:
				p.global_position = c.global_position + Vector3.UP * 0.05
				p.velocity = Vector3.ZERO
			if _f == 4:
				_v.start = c.global_position
			if _f == 184:
				var d := Vector2(p.global_position.x - c.global_position.x, p.global_position.z - c.global_position.z).length()
				var dy := p.global_position.y - c.global_position.y
				var moved := (c.global_position - (_v.start as Vector3)).length()
				print("cargo moved=%.2f off=%.2f dy=%.2f" % [moved, d, dy])
				if moved < 2.0:
					_fail.append("캡슐이 안 움직임")
				if d > HarborMotion.CARGO.x * 0.5 or absf(dy) > 0.5:
					_fail.append("캡슐에서 떨어짐 off=%.2f dy=%.2f" % [d, dy])
				_next()
		2:
			var b: Array = hm.belts[0]
			var a: Vector3 = b[1]
			var e: Vector3 = b[2]
			if _f <= 3:
				p.global_position = a.lerp(e, 0.2) + Vector3.UP * 0.2
				p.velocity = Vector3.ZERO
			if _f == 4:
				_v.start = p.global_position
			if _f == 64:
				var moved := (p.global_position - (_v.start as Vector3)).dot((e - a).normalized())
				print("belt moved=%.2f" % moved)
				if moved < 2.0:
					_fail.append("컨베이어가 안 실어 감 %.2f" % moved)
				_next()
		3:
			if _f == 2:
				# 캡슐 상자가 한 바퀴 동안 구조물(정적 충돌)과 겹치지 않는지
				var space := p.get_world_3d().direct_space_state
				var sh := BoxShape3D.new()
				sh.size = HarborMotion.CARGO - Vector3(0.1, 0.1, 0.1)
				var hits := 0
				for c in hm.cargos:
					var hc: HarborCargo = c
					for k in 80:
						var xf := hc._xf(hc.period * k / 80.0)
						var q := PhysicsShapeQueryParameters3D.new()
						q.shape = sh
						q.transform = xf.translated_local(Vector3(0, -HarborMotion.CARGO.y * 0.5, 0))
						q.collision_mask = 1
						q.exclude = [hc.get_rid()]
						for o in hm.cargos:
							q.exclude.append((o as HarborCargo).get_rid())
						var res := space.intersect_shape(q, 4)
						for r in res:
							if r.collider is StaticBody3D or r.collider is BreakablePillar:
								hits += 1
								print("cargo hits ", r.collider.name, " at ", xf.origin)
								break
				if hits > 0:
					_fail.append("캡슐이 구조물을 뚫음 %d" % hits)
				_next()
	return false
