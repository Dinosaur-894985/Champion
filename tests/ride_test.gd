extends SceneTree
## AI 가 맵 장치를 타는지 점검 (scripts/combat/ride_brain.gd, scripts/arena/ride_map.gd)
## 상대를 바닥과 지붕 여러 곳에 번갈아 세워 두고 AI 가 쫓아다니게 해서, 장치마다 몇 번 탔는지 센다.
## godot --headless --fixed-fps 60 -s res://tests/ride_test.gd -- map=a [secs=150] [climb=0|1] [seed=1] [each=12] [trace] [off]
## 그 맵의 탈것 종류마다 한 번 이상 타고, 놓치거나 낭떠러지로 떨어지는 일이 드물면 OK

const GAME := preload("res://scenes/main.tscn")
const WANT := {"a": ["ferry", "updraft"], "b": ["crane"], "c": ["swing|mushroom"], "d": ["lantern"], "e": [], "f": ["basket"]}

var _game: Node
var _f := 0
var _secs := 150
var _each := 12
var _seed := 1
var _climb := true
var _spots: Array = []
var _i := -1
var _at := 0
var _start := -1
var _phase := ""
var _busy := 0
var _reached := 0
var _maxbusy := 0
var _trace := false
var _off := false      # off: 장치 타기를 끄고 재 본다 (비교용)


func _initialize() -> void:
	Game.map_choice = "a"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="):
			Game.map_choice = a.substr(4)
		elif a.begins_with("secs="):
			_secs = int(a.substr(5))
		elif a.begins_with("each="):
			_each = int(a.substr(5))
		elif a.begins_with("seed="):
			_seed = int(a.substr(5))
		elif a == "climb=0":
			_climb = false
		elif a == "off":
			_off = true
		elif a == "trace":
			_trace = true
	seed(_seed)
	Game.opponent_mode = "preset"
	Game.difficulty = "normal"
	Game.opponent_preset = "검객"
	Game.current_opponent = null
	Game.test_player_build = CharacterBuild.new()
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	var arena: Arena = _game.arena
	if _f == 3:
		_game.hud.hide_menu()
		arena.director.items = false
		var pts := []
		for k in arena._node_pos.size():
			if arena._node_area[k] not in ["clock_move", "ramp", "lift_top"]:
				pts.append(arena._node_pos[k])
		pts.shuffle()
		# 바닥과 높은 곳을 번갈아
		var low := pts.filter(func(q): return q.y < 0.5)
		var high := pts.filter(func(q): return q.y > 2.0)
		for k in 60:
			_spots.append(high[k % high.size()] if k % 2 == 0 else low[k % low.size()])
		print("RIDE slots filled=%d" % arena.slots)
		for r in arena.ride_map.rides:
			print("RIDE %s on=%d off=%d" % [r.name, r.on.size(), r.off.size()])
		for l in arena.ride_map.lifters:
			print("LIFTER %s from=%d to=%d" % [l.name, l.from.size(), l.to.size()])
	if not ai.active:
		return false
	if _start < 0:
		_start = _f
	p.hp = 100000
	ai.hp = 100000
	ai.traits["wall_climb"] = _climb
	if _off:
		ai.rides._cd = 9.0
	ai.skills._cd["grapple"] = 999.0
	# 무너지지 않게, 하지만 시계탑·열차의 시간은 흐르게
	if arena.director.time > 28.0 and not arena.clock:
		arena.director.time = 0.0
	if arena.clock:
		arena.director.time = (_f - _start) / 60.0
		arena.director.set_process(false)
		arena.director.set_physics_process(false)
	var near := p.global_position.distance_to(ai.global_position) < 2.5
	if _i < 0 or _f - _at > _each * 60 or (near and _f - _at > 60):
		if near:
			_reached += 1
		_i += 1
		_at = _f
		p.velocity = Vector3.ZERO
	var g: Vector3 = _spots[_i % _spots.size()]
	if p.global_position.distance_to(g) > 1.2:
		p.global_position = g + Vector3.UP * 0.1
		p.velocity = Vector3.ZERO
	_busy = _busy + 1 if ai.rides.busy() else 0
	_maxbusy = maxi(_maxbusy, _busy)
	if _trace and ai.rides.phase != _phase:
		print("%.2f %s -> %s at %s %s" % [_f / 60.0, _phase, ai.rides.phase, ai.global_position.snapped(Vector3.ONE * 0.1), ai.state])
		_phase = ai.rides.phase
	if (_f - _start) < _secs * 60:
		return false
	var st := {}
	for k in ai.stats:
		if (k as String).begins_with("ride") or k in ["zip", "launch", "void", "unstuck", "unwedge"]:
			st[k] = ai.stats[k]
	var fail := []
	for w in WANT.get(Game.map_choice, []):
		var n := 0
		for k in (w as String).split("|"):
			n += int(st.get("ride_" + k, 0))
		if n < 1:
			fail.append("%s 안 탐" % w)
	if int(st.get("ride_miss", 0)) > maxi(2, int(st.get("ride_on", 0)) / 3):
		fail.append("자주 놓침")
	if int(st.get("ride_void", 0)) > 1:
		fail.append("낭떠러지로 떨어짐")
	if _maxbusy > 40 * 60:
		fail.append("장치에서 멈춤 %d초" % (_maxbusy / 60))
	print("RIDES map=%s spots=%d reached=%d longest=%.0fs %s" % [Game.map_choice, _i, _reached, _maxbusy / 60.0, st])
	print("RIDES => %s %s" % ["OK" if fail.is_empty() else "FAIL", fail])
	quit(0 if fail.is_empty() else 1)
	return false
