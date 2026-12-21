extends SceneTree
## 길찾기 넓게 점검: 맵의 길찾기 점(지붕·기둥·다리 등)마다 플레이어를 세우고 AI 가 가운데에서 찾아오는지 본다.
## godot --headless --fixed-fps 60 -s res://tests/nav_probe.gd -- map=b [n=16] [secs=25] [climb=1]
## 결과: 목표마다 걸린 시간, 쓴 길(짚라인·발판·바람 발판·벽 타기), 막힘(unstuck)·추락(void). 못 간 곳은 FAIL.

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _goals: Array = []
var _gi := -1
var _start := 0
var _n := 16
var _secs := 25
var _climb := true
var _fail := []
var _base := {}
var _sum := {}
var _times: Array = []


func _initialize() -> void:
	seed(20261220)
	Game.map_choice = "a"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="):
			Game.map_choice = a.substr(4)
		elif a.begins_with("n="):
			_n = int(a.substr(2))
		elif a.begins_with("secs="):
			_secs = int(a.substr(5))
		elif a == "climb=0":
			_climb = false
		elif a.begins_with("mix="):
			Game.mix_override = int(a.substr(4))
	Game.opponent_mode = "preset"
	Game.difficulty = "normal"
	Game.opponent_preset = "검객"
	Game.current_opponent = null
	Game.test_player_build = CharacterBuild.new()
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _pick_goals(arena: Arena) -> void:
	# 높은 곳(1m 넘는 점)을 위주로, 서로 4m 넘게 떨어진 점을 고른다
	var pts: Array = []
	for i in arena._node_pos.size():
		var p: Vector3 = arena._node_pos[i]
		if p.y > 1.0 and Vector2(p.x, p.z).length() > 2.0:
			pts.append(p)
	pts.shuffle()
	for p in pts:
		var ok := true
		for g in _goals:
			if (g as Vector3).distance_to(p) < 4.0:
				ok = false
				break
		if ok:
			_goals.append(p)
		if _goals.size() >= _n:
			break


func _process(_delta: float) -> bool:
	_frame += 1
	if _game == null:
		return false
	var player: Player = _game.player
	var ai: Duelist = _game.duelist
	if _frame == 3:
		_game.hud.hide_menu()
		player.hp = 100000
		_game.arena.director.items = false
		_pick_goals(_game.arena)
		print("NAV map=%s nodes=%d goals=%d zips=%d lifts=%d pads=%d" % [Game.map_choice, _game.arena._node_pos.size(), _goals.size(),
				_game.arena.ziplines.size(), _game.arena.lifts.size(), _game.arena.pads.size()])
	if not ai.active or _goals.is_empty():
		return false
	player.hp = 100000
	ai.hp = 100000
	_game.arena.director.time = 0.0   # 바닥이 무너지지 않게 (길찾기만 본다)
	if _gi < 0:
		_next(player, ai)
		return false
	var g: Vector3 = _goals[_gi]
	var to_ai := ai.global_position - player.global_position
	player.rotation.y = atan2(-to_ai.x, -to_ai.z)
	# 플레이어를 목표 위에 붙잡아 둔다 (움직이는 발판에 실려 가지 않게)
	if player.global_position.distance_to(g) > 1.5:
		player.global_position = g + Vector3(0, 0.1, 0)
		player.velocity = Vector3.ZERO
	var took := _frame - _start
	var near := Vector2(ai.global_position.x - g.x, ai.global_position.z - g.z).length() < 3.0 \
			and absf(ai.global_position.y - g.y) < 1.2
	if near or took > _secs * 60:
		var used := []
		for k in ["climb", "zip", "launch", "unstuck", "void", "hang"]:
			var d := int(ai.stats.get(k, 0)) - int(_base.get(k, 0))
			_sum[k] = int(_sum.get(k, 0)) + d
			if d > 0:
				used.append("%s=%d" % [k, d])
		print("GOAL %d (%.1f,%.1f,%.1f) %.1fs %s %s" % [_gi, g.x, g.y, g.z, took / 60.0,
				" ".join(used), "OK" if near else "FAIL ai=(%.1f,%.1f,%.1f) state=%s" % [
				ai.global_position.x, ai.global_position.y, ai.global_position.z, ai.state]])
		if near:
			_times.append(took / 60.0)
		else:
			# 길이 아예 없는 곳(벽을 타야만 가는 곳)인지, 길은 있는데 못 간 것인지
			var path: Array = _game.arena.find_path(Vector3(0, 0.1, 0), g, _climb)
			var kinds := {}
			for w in path:
				kinds[w.kind] = int(kinds.get(w.kind, 0)) + 1
			print("   path from center: %d steps %s" % [path.size(), kinds])
			if not path.is_empty():
				_fail.append("%d" % _gi)
		_next(player, ai)
	return false


func _next(player: Player, ai: Duelist) -> void:
	_gi += 1
	if _gi >= _goals.size():
		var avg := 0.0
		for t in _times:
			avg += t
		avg /= maxf(_times.size(), 1)
		print("NAV_SUM map=%s reached=%d/%d avg=%.1fs used=%s" % [Game.map_choice, _times.size(), _goals.size(), avg, _sum])
		print("NAV => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit()
		return
	var g: Vector3 = _goals[_gi]
	player.global_position = g + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player._zip_cd = 999.0
	if player.sm.is_in(["zip"]):
		player.sm.go("free")
	ai.traits["wall_climb"] = _climb
	ai.skills._cd["grapple"] = 999.0
	ai.global_position = _game.arena.safe_spawn(ai) if _gi % 2 == 1 else Vector3(0, 0.1, 0)
	ai.velocity = Vector3.ZERO
	ai._repath_t = 0.0
	_base = ai.stats.duplicate()
	_start = _frame
