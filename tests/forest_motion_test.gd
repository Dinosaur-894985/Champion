extends SceneTree
## C 노을 숲의 움직이는 장치 점검 (scripts/arena/forest_motion.gd)
##  1) 그네 통나무: 위에 올라선 몸이 3초 동안 발판과 함께 흔들린다 (떨어지지 않는다)
##  2) 튀어 오르는 버섯: 갓 위에 떨어진 몸이 5m 넘게 튕겨 오른다
##  3) 그네가 흔들리는 길과 버섯 자리가 구조물을 뚫지 않는다 (한 번 흔들리는 동안)
## 실행: godot --headless --fixed-fps 60 -s res://tests/forest_motion_test.gd

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.map_choice = "c"
	Game.test_player_build = CharacterBuild.new()
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > 3:
		print("FOREST_MOTION => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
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
	var fm: ForestMotion = arena.forest
	if fm == null or fm.swings.is_empty() or fm.mushrooms.is_empty():
		_fail.append("장치 없음")
		_part = 3
		_next()
		return false
	match _part:
		1:
			var s: ForestSwing = fm.swings[0]
			if _f <= 3:
				p.global_position = s.global_position + Vector3.UP * 0.05
				p.velocity = Vector3.ZERO
			if _f == 4:
				_v.start = s.global_position
				_v.far = 0.0
			if _f > 4:
				_v.far = maxf(_v.far, (s.global_position - (_v.start as Vector3)).length())
			if _f == 184:
				var d := Vector2(p.global_position.x - s.global_position.x, p.global_position.z - s.global_position.z).length()
				var dy := p.global_position.y - s.global_position.y
				print("swing moved=%.2f off=%.2f dy=%.2f" % [_v.far, d, dy])
				if float(_v.far) < 3.0:
					_fail.append("그네가 안 흔들림")
				if d > ForestSwing.SIZE.x * 0.5 or absf(dy) > 0.5:
					_fail.append("그네에서 떨어짐 off=%.2f dy=%.2f" % [d, dy])
				_next()
		2:
			var mu: BounceMushroom = fm.mushrooms[0]
			var top := mu.global_position.y + BounceMushroom.CAP_TOP
			if _f <= 3:
				p.global_position = mu.global_position + Vector3.UP * (BounceMushroom.CAP_TOP + 0.6)
				p.velocity = Vector3.ZERO
				_v.best = 0.0
			if _f > 3:
				_v.best = maxf(_v.best, p.global_position.y - top)
			if _f == 120:
				print("mushroom bounce=%.2f" % _v.best)
				if float(_v.best) < 5.0:
					_fail.append("버섯이 안 튕김 %.2f" % _v.best)
				_next()
		3:
			if _f == 2:
				var space := p.get_world_3d().direct_space_state
				var sh := BoxShape3D.new()
				sh.size = ForestSwing.SIZE - Vector3(0.1, 0.1, 0.1)
				var hits := 0
				var mine := []
				for s in fm.swings:
					mine.append((s as ForestSwing).get_rid())
				for s in fm.swings:
					var fs: ForestSwing = s
					for k in 60:
						var t := fs.period * k / 60.0
						var q := PhysicsShapeQueryParameters3D.new()
						q.shape = sh
						q.transform = Transform3D(fs.transform.basis, fs.spot(t) + Vector3.DOWN * ForestSwing.SIZE.y * 0.5)
						q.collision_mask = 1
						q.exclude = mine
						for r in space.intersect_shape(q, 4):
							if r.collider is StaticBody3D or r.collider is BreakablePillar:
								hits += 1
								print("swing hits ", r.collider.name, " at ", q.transform.origin)
								break
				for m in fm.mushrooms:
					var mu: BounceMushroom = m
					var q := PhysicsShapeQueryParameters3D.new()
					var cs := CylinderShape3D.new()
					cs.radius = BounceMushroom.CAP_R
					cs.height = BounceMushroom.CAP_TOP - 0.1
					q.shape = cs
					q.transform = Transform3D(Basis.IDENTITY, mu.global_position + Vector3.UP * (BounceMushroom.CAP_TOP * 0.5 + 0.05))
					q.collision_mask = 1
					q.exclude = [mu.get_rid()]
					for r in space.intersect_shape(q, 4):
						if (r.collider is StaticBody3D and r.collider.name != "Floor") or r.collider is BreakablePillar:
							print("mushroom hits ", r.collider.name, " at ", mu.global_position)
				if hits > 0:
					_fail.append("그네가 구조물을 뚫음 %d" % hits)
				_next()
	return false
