extends SceneTree
## F 거대 시계탑의 움직이는 장치 점검 (scripts/arena/clock_motion.gd)
##  1) 시곗바늘 다리: 종이 울려 90도 도는 동안 위에 선 몸이 함께 돌아 남북 시계함 앞까지 간다
##  2) 톱니 승강기: 맨 아래 바구니에 타면 시계함보다 높이 올라간다
##  3) 종 계단: 종이 울리면 높낮이 차례가 뒤집히고, AI 길도 바뀐다
##  4) 큰 추: 지나가는 길에 서 있으면 밀려난다
##  5) 붕괴: 가운데 바로 바깥이 무너지면 종 계단과 승강기의 충돌이 사라진다
##  6) 톱니 계단: 위에 선 몸이 톱니와 함께 돈다
## 실행: godot --headless --fixed-fps 60 -s res://tests/clock_motion_test.gd

const GAME := preload("res://scenes/main.tscn")
const PARTS := 6

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.map_choice = "f"
	Game.test_player_build = CharacterBuild.new()
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > PARTS:
		print("CLOCK_MOTION => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.next_mode = "practice"
	_game = GAME.instantiate()
	root.add_child(_game)


func _check(name: String, ok: bool, info: String) -> void:
	print("%s %s => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _process(_delta: float) -> bool:
	if _part > PARTS:
		return false
	var p: Player = _game.player
	var ar: Arena = _game.arena
	var ck := ar.clock
	if _f == 0:
		if not p.controls_enabled:
			return false
		_game.hud.hide_menu()
		p.hp = 100000
	_f += 1
	match _part:
		1:
			if _f == 1:
				ck._t = ClockMotion.TOLL - 1.5
				p.global_position = Vector3(9.0, ClockLayout.HAND_TOP + 0.05, 0)
				p.velocity = Vector3.ZERO
			elif _f == 300:
				var q := p.global_position
				_check("hand_ride", absf(q.x) < 1.1 and absf(q.z) > 7.0 and q.y > ClockLayout.HAND_TOP - 0.2, "at=%s" % q)
				_next()
		2:
			if _f == 1:
				ck._t = 0.0
				_v.top = 0.0
				# 바구니 하나가 맨 아래에 오는 때
				ck._t = ClockMotion.WHEEL_T * 0.25
			elif _f == 4:
				var low: Node3D = null
				for b in ck.wheels[0][3]:
					if low == null or b.global_position.y < low.global_position.y:
						low = b
				p.global_position = low.global_position + Vector3.UP * 0.06
				p.velocity = Vector3.ZERO
			elif _f > 4:
				_v.top = maxf(_v.top, p.global_position.y)
				if _f == 60 * 9:
					_check("wheel_ride", _v.top > ClockLayout.TOP + 1.0, "top=%.2f" % _v.top)
					_next()
		3:
			if _f == 1:
				ck._t = ClockMotion.TOLL - 1.0
			elif _f == 4:
				_v.h = _heights(ck)
				_v.path = _path_y(ar)
			elif _f == 300:
				var h := _heights(ck)
				var rev: Array = _v.h.duplicate()
				rev.reverse()
				var same := true
				for i in 4:
					if absf(h[i] - rev[i]) > 0.05:
						same = false
				_check("piston_flip", same and absf(h[0] - _v.h[0]) > 1.0, "%s -> %s" % [_v.h, h])
				var on := 0
				for i in ck._nav[1]:
					if not ar._astar_climb.is_point_disabled(i):
						on += 1
				var off := 0
				for i in ck._nav[0]:
					if ar._astar_climb.is_point_disabled(i):
						off += 1
				_check("nav_flip", on == ck._nav[1].size() and off == ck._nav[0].size(), "on=%d off=%d path=%s" % [on, off, _path_y(ar)])
				_next()
		4:
			if _f == 1:
				ck._t = 0.4
				_v.hp = p.hp
			if _f < 260 and ck.hits == 0:
				p.global_position = Vector3(1.0, 0.05, -ClockLayout.PEND_Z)
				p.velocity = Vector3.ZERO
			elif not _v.has("end"):
				_v.end = _f + 20
			elif _f >= _v.end:
				_check("pendulum", ck.hits >= 1 and p.hp < int(_v.hp), "hits=%d hp=%d x=%.1f" % [ck.hits, p.hp - int(_v.hp), p.global_position.x])
				_next()
		5:
			if _f == 1:
				for r in [3, 2, 1]:
					ar.warn_ring(r)
					ar.collapse_ring(r)
			elif _f == 30:
				var space := p.get_world_3d().direct_space_state
				var solid := []
				for q in [Vector3(3.3, 5.0, -11.9), Vector3(0, 7, 0), Vector3(3, 1, 3), Vector3(0, 6.0, -14.6)]:
					solid.append(not space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP, q + Vector3.DOWN * 7.0, 1)).is_empty())
				_check("collapse", solid == [false, true, true, false], str(solid))
			elif _f == 300:
				_next()
		6:
			if _f == 1:
				var g := ar.place(Vector3(-8.4, 1.25, 6.0))
				p.global_position = g + Vector3(0.9, 0, 0)
				p.velocity = Vector3.ZERO
				_v.c = g
			elif _f == 40:
				_v.a = atan2(p.global_position.z - _v.c.z, p.global_position.x - _v.c.x)
			elif _f == 220:
				var a := atan2(p.global_position.z - _v.c.z, p.global_position.x - _v.c.x)
				_check("gear_turn", absf(angle_difference(_v.a, a)) > 0.5 and p.global_position.y > 1.0, "turned=%.2f y=%.2f" % [angle_difference(_v.a, a), p.global_position.y])
				_next()
	return false


func _heights(ck: ClockMotion) -> Array:
	var out := []
	for i in 4:
		out.append(snappedf((ck.pistons[i][0] as Node3D).global_position.y, 0.01))
	return out


## 벽을 못 타는 AI 가 북쪽 시계함 위로 가는 길의 점 수
func _path_y(ar: Arena) -> int:
	return ar.find_path(Vector3(0, 0, -6), Vector3(0, ClockLayout.TOP, -14.6), false).size()
