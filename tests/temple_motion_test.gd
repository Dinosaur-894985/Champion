extends SceneTree
## D 설산 사원의 움직이는 장치 점검 (scripts/arena/temple_motion.gd)
##  1) 하늘 등불 발판: 위에 올라선 몸이 6초 동안 발판과 함께 날아간다 (떨어지지 않는다)
##  2) 등불 발판이 한 바퀴 도는 동안 본전·탑·제단·디딤돌 같은 구조물을 뚫지 않는다
## 실행: godot --headless --fixed-fps 60 -s res://tests/temple_motion_test.gd [-- map=p  (협곡 훈련장 열기구 발판)]

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.map_choice = "d"
	if OS.get_cmdline_user_args().has("map=p"):
		Game.test_practice_map = true   # 협곡 훈련장의 열기구 발판 (같은 장치)
	Game.test_player_build = CharacterBuild.new()
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > 2:
		print("TEMPLE_MOTION => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _part > 2:
		return false
	var p: Player = _game.player
	if not p.controls_enabled:
		return false
	_f += 1
	var arena: Arena = _game.arena
	var tm: TempleMotion = arena.temple
	if tm == null or tm.lanterns.is_empty():
		_fail.append("장치 없음")
		_part = 2
		_next()
		return false
	match _part:
		1:
			var l: LanternFerry = tm.lanterns[0]
			if _f <= 3:
				p.global_position = l.global_position + Vector3.UP * 0.05
				p.velocity = Vector3.ZERO
			if _f == 4:
				_v.start = l.global_position
				_v.far = 0.0
			if _f > 4:
				_v.far = maxf(_v.far, (l.global_position - (_v.start as Vector3)).length())
			if _f == 364:
				var d := Vector2(p.global_position.x - l.global_position.x, p.global_position.z - l.global_position.z).length()
				var dy := p.global_position.y - l.global_position.y
				print("lantern moved=%.2f off=%.2f dy=%.2f" % [_v.far, d, dy])
				if float(_v.far) < 3.0:
					_fail.append("등불 발판이 안 움직임")
				if d > LanternFerry.RADIUS or absf(dy) > 0.5:
					_fail.append("등불 발판에서 떨어짐 off=%.2f dy=%.2f" % [d, dy])
				_next()
		2:
			if _f == 2:
				var space := p.get_world_3d().direct_space_state
				var sh := CylinderShape3D.new()
				sh.radius = LanternFerry.RADIUS - 0.05
				sh.height = LanternFerry.THICK + 0.8   # 발판 + 밑에 매단 등 (바닥에서 0.1m 위까지)
				var mine := []
				for l in tm.lanterns:
					mine.append((l as LanternFerry).get_rid())
				var hits := 0
				for l in tm.lanterns:
					var lf: LanternFerry = l
					for k in 120:
						var at := lf.spot(lf._period * k / 120.0)
						var q := PhysicsShapeQueryParameters3D.new()
						q.shape = sh
						q.transform = Transform3D(Basis.IDENTITY, at + Vector3.DOWN * (sh.height * 0.5 + 0.01))
						q.collision_mask = 1
						q.exclude = mine
						for r in space.intersect_shape(q, 4):
							if r.collider is StaticBody3D or r.collider is BreakablePillar:
								hits += 1
								print("lantern hits ", r.collider.name, " at ", at)
								break
				if hits > 0:
					_fail.append("등불 발판이 구조물을 뚫음 %d" % hits)
				_next()
	return false
