extends SceneTree
## E 달리는 열차의 움직이는 장치 점검 (scripts/arena/rail_motion.gd)
##  1) 옆 화물차: 위에 올라선 몸이 8초 동안 화물차와 함께 움직인다 (떨어지지 않는다)
##  2) 낮은 신호판: 가운데 길에 서 있으면 맞고, 옆으로 비키거나 앉으면 안 맞는다
##  3) 터널: 높은 컨테이너 위에 서 있으면 맞고, 지붕 바닥에 있으면 안 맞는다
##  4) 칸 분리: 30·60·90초 뒤 충돌이 사라지고 가운데 칸만 남는다
##  5) AI 가 화물차 위 상대에게 건너온다
## 실행: godot --headless --fixed-fps 60 -s res://tests/rail_motion_test.gd

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _f := 0
var _part := 0
var _fail := []
var _v := {}


func _initialize() -> void:
	seed(7)
	Game.map_choice = "e"
	Game.test_player_build = CharacterBuild.new()
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
	_part += 1
	_f = 0
	_v = {}
	if _part > 5:
		print("RAIL_MOTION => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.next_mode = "duel" if _part == 5 else "practice"
	_game = GAME.instantiate()
	root.add_child(_game)


func _check(name: String, ok: bool, info: String) -> void:
	print("%s %s => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _process(_delta: float) -> bool:
	if _part > 5:
		return false
	var p: Player = _game.player
	var ar: Arena = _game.arena
	if _f == 0:
		if not p.controls_enabled:
			return false
		_game.hud.hide_menu()
		p.hp = 100000
	_f += 1
	match _part:
		1:
			var b: Node3D = ar.rail.sides[0][0]
			if _f == 1:
				ar.rail.force = true
				p.global_position = b.global_position + Vector3(0, 0.1, 0)
				p.velocity = Vector3.ZERO
			elif _f == 60:
				_v.off = p.global_position - b.global_position
				_v.z = b.global_position.z
			elif _f == 540:
				var off := p.global_position - b.global_position
				var moved := absf(b.global_position.z - float(_v.z))
				_check("side_train", moved > 3.0 and off.distance_to(_v.off) < 0.6, "moved=%.1f slip=%.2f y=%.2f" % [moved, off.distance_to(_v.off), p.global_position.y])
				_next()
		2:
			_hazard(p, ar, "board", RailMotion.BOARD_AT, Vector3(0, 0.05, 3), Vector3(4.2, 0.05, -4.0))
		3:
			_hazard(p, ar, "tunnel", RailMotion.TUNNEL_AT, Vector3(ar.place(Vector3(-5, 0, 0)).x, RailLayout.TALL + 0.05, -4.9), Vector3(0, 0.05, 3))
		4:
			if _f == 1:
				ar.warn_ring(3)
				ar.collapse_ring(3)
			elif _f == 60:
				ar.warn_ring(2)
				ar.collapse_ring(2)
			elif _f == 200:
				ar.warn_ring(1)
				ar.collapse_ring(1)
			elif _f == 240:
				var solid := []
				var space := p.get_world_3d().direct_space_state
				for q in [Vector3(0, 0, 0), Vector3(3, 0, -9), Vector3(1.5, 0, -14), Vector3(0, 0, -11.2), Vector3(1.5, 0, 34), Vector3(12.3, 0, 0)]:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.0, q + Vector3.DOWN * 3.0, 1))
					solid.append(not hit.is_empty())
				_check("uncouple", solid == [true, true, false, false, false, false], str(solid))
				_next()
		5:
			var ai: Duelist = _game.duelist
			if _f == 1:
				ar.director.items = false
			var b: Node3D = ar.rail.sides[1][0]
			p.global_position = b.global_position + Vector3(0, 0.05, 0)
			p.velocity = Vector3.ZERO
			p.hp = 100000
			if ai.active and ar.rail.on_side(Vector2(ai.global_position.x, ai.global_position.z)) and ai.is_on_floor():
				_check("ai_hop", true, "frames=%d" % _f)
				_next()
			elif _f > 1500:
				_check("ai_hop", false, "ai=%s state=%s" % [ai.global_position, ai.state])
				_next()
	return false


## 위험 자리(bad)에 서서 맞고, 안전한 자리(safe)나 앉은 자세로는 안 맞는지 차례로 본다
func _hazard(p: Player, ar: Arena, kind: String, when: float, bad: Vector3, safe: Vector3) -> void:
	var step := int((_f - 1) / 150.0)
	var k := (_f - 1) % 150
	if step > 2:
		_next()
		return
	if k == 0:
		ar.rail.force = true
		ar.rail._cool.clear()
		_v.before = ar.rail.hits[kind]
		_v.hp = p.hp
		ar.rail._t = when - 1.2
		Input.action_release("crouch")
		p.velocity = Vector3.ZERO
		p.sm.go("free")
		p.global_position = safe if step == 1 else bad
		if step == 2:
			Input.action_press("crouch")
	elif k < 75:
		var at := safe if step == 1 else bad
		p.global_position.x = at.x
		p.global_position.z = at.z
	elif k == 146:
		Input.action_release("crouch")
	elif k == 140:
		var n: int = ar.rail.hits[kind] - int(_v.before)
		_check("%s_%s" % [kind, ["stand", "aside", "crouch"][step]], (n >= 1 and p.hp < int(_v.hp)) if step == 0 else n == 0, "hits=%d hp=%d" % [n, p.hp - int(_v.hp)])
