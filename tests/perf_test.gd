extends SceneTree
## 성능 점검: 맵·모드마다 실제 싸움을 몇 초 돌리며 한 프레임에 드는 일을 잰다.
##  - 스크립트(_process) 시간, 물리 시간, 한 프레임 전체 시간(평균·가장 느린 1%)
##  - 그리는 횟수(draw calls), 삼각형 수, 화면 속 물체 수, 노드 수, 메모리
## 실행 (화면 포함, 클라우드):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -s "-screen 0 1280x720x24" \
##     godot --resolution 1280x720 -s res://tests/perf_test.gd -- q=low [only=a,b] [secs=12] [budget=1]
## 실행 (계산만, 그림 없음): godot --headless -s res://tests/perf_test.gd
## budget=1 이면 정한 한도를 넘을 때 FAIL 로 끝난다: 화면이 있으면 그리는 횟수(q=medium 기준),
##   headless 면 가장 느린 1% 화면 시간 (script/physics 칸은 엔진이 가끔 튀는 값을 줘서 참고만).
## help=0 이면 연습장 조작법 판을 접고 잰다. census=1 이면 장면마다 물체가 어디서 많이 나오는지 보여 준다.
## 2026-12-05 결과(클라우드 CPU 그림, 1280×720): 그리는 횟수 보통 화질 1대3 580~940, 연습장 750 / 낮음 390~470.

const GAME := preload("res://scenes/main.tscn")

## 장면: [이름, 모드, 맵, 상대 수]
const SCENES := [
	["a 1v1", "duel", "a", 1],
	["a 1v3", "duel", "a", 3],
	["b 1v3", "duel", "b", 3],
	["c 1v3", "duel", "c", 3],
	["d 1v3", "duel", "d", 3],
	["e 1v3", "duel", "e", 3],
	["f 1v3", "duel", "f", 3],
	["practice", "practice", "", 0],
	["boss", "boss", "boss", 0],
	["imugi", "boss", "boss", 0],
]

## 한도: 내장 그래픽 노트북·웹에서도 60fps 를 지키려고 잡은 값
const MAX_DRAWS := 1000         # 보통 화질에서 한 프레임 그리는 횟수 (웹·내장 그래픽은 이게 제일 아프다)
const MAX_SLOW_MS := 16.7       # headless: 가장 느린 1% 화면도 60fps 한 프레임 안에 (계산만 재는 것)

var _game: Game
var _i := -1
var _f := 0
var _secs := 12.0
var _only := []
var _budget := false
var _fail := []
var _rows := []
var _samples := {}
var _last_us := 0
var _t_start := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("q="):
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
		elif a.begins_with("secs="):
			_secs = float(a.substr(5))
		elif a.begins_with("only="):
			_only = a.substr(5).split(",")
		elif a == "help=0":
			load("res://scripts/hud.gd").help_open["practice"] = false
		elif a == "budget=1":
			_budget = true
	seed(20261205)
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.record_results = false
	Game.opponent_mode = "random"
	Game.difficulty = "hard"
	Game.mix_override = 0
	Game.rounds_override = 1
	print("PERF quality=%s renderer=%s" % [GameSettings.quality, RenderingServer.get_video_adapter_name()])
	_next()


func _next() -> void:
	if _game:
		_game.queue_free()
		_game = null
	_i += 1
	while _i < SCENES.size() and not _only.is_empty() and not (SCENES[_i][2] in _only or SCENES[_i][0] in _only):
		_i += 1
	if _i >= SCENES.size():
		_finish()
		return
	var s: Array = SCENES[_i]
	_f = 0
	_samples = {"frame": [], "proc": [], "phys": [], "draws": [], "prims": [], "objs": []}
	Engine.time_scale = 1.0
	paused = false
	Game.reset_match()
	Game.current_opponent = null
	Game.current_squad = []
	Game.squad_size = s[3]
	Game.test_practice_map = s[1] == "practice"
	BossFight.seen_intro = {"colossus": true, "imugi": true}
	BossBook.choose("imugi" if s[0] == "imugi" else "colossus")
	Game.map_choice = s[2] if Arena.MAPS.has(s[2]) else "a"
	Game.next_mode = s[1]
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _game == null:
		return false
	_f += 1
	var now := Time.get_ticks_usec()
	var p := _game.player
	if p:
		p.hp = p.max_hp   # 끝까지 싸우게 (나는 서서 맞기만, 상대들은 스킬·효과를 다 쓴다)
	# 숫자 세기(3초 남짓)가 끝나고 1초 더 기다린 뒤부터 잰다
	if _f == 1:
		_t_start = now
	var t := (now - _t_start) / 1000000.0
	if t > 5.0:
		_samples.frame.append((now - _last_us) / 1000.0)
		_samples.proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		_samples.phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		_samples.draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_samples.prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		_samples.objs.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		# 내 시선을 가장 가까운 상대 쪽으로 (상대와 효과가 화면에 들어오게)
		var foe: Node3D = _game.boss_fight.boss if _game.boss_fight else _game.duelist
		if p and foe and is_instance_valid(foe):
			var to: Vector3 = foe.global_position - p.global_position
			to.y = 0
			if to.length() > 0.5:
				p.rotation.y = atan2(-to.x, -to.z)
	_last_us = now
	if t > 5.0 + _secs:
		_report()
		_next()
	return false


func _avg(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()


func _p99(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[int(b.size() * 0.99) - 1 if b.size() > 1 else 0]


func _report() -> void:
	var s: Array = SCENES[_i]
	var fr: Array = _samples.frame
	var row := {
		"name": s[0],
		"fps": 1000.0 / maxf(_avg(fr), 0.001),
		"frame": _avg(fr), "slow1": _p99(fr),
		"proc": _avg(_samples.proc), "phys": _avg(_samples.phys),
		"draws": _avg(_samples.draws), "draws_max": _samples.draws.max() if not _samples.draws.is_empty() else 0,
		"prims": _avg(_samples.prims), "objs": _avg(_samples.objs),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"mem": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"vram": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	}
	_rows.append(row)
	if OS.get_cmdline_user_args().has("census=1"):
		var c := {}
		census(_game, c)
		var keys := c.keys()
		keys.sort_custom(func(x, y): return c[x] > c[y])
		for k in keys.slice(0, 15):
			print("  CENSUS %4d %s" % [c[k], k])
	print("PERF %-9s fps %5.1f  frame %6.2fms (slow1%% %6.2f)  script %5.2fms  physics %5.2fms  draws %4d (max %4d)  tris %7d  objs %4d  nodes %5d  mem %4dMB  vram %4dMB" % [
		row.name, row.fps, row.frame, row.slow1, row.proc, row.phys, int(row.draws), int(row.draws_max),
		int(row.prims), int(row.objs), int(row.nodes), int(row.mem), int(row.vram)])
	if _budget:
		if row.draws_max > MAX_DRAWS:
			_fail.append("%s draws %d > %d" % [row.name, row.draws_max, MAX_DRAWS])
		if DisplayServer.get_name() == "headless" and row.slow1 > MAX_SLOW_MS:
			_fail.append("%s slow1%% %.2fms > %.1f" % [row.name, row.slow1, MAX_SLOW_MS])


func _finish() -> void:
	Game.test_practice_map = false
	if _fail.is_empty():
		print("PERF => OK")
		quit(0)
	else:
		print("PERF => FAIL ", _fail)
		quit(1)


## 화면 속 물체를 종류·부모별로 센다 (어디서 그리는 횟수가 나오나)
static func census(n: Node, out: Dictionary) -> void:
	if n is GeometryInstance3D and n.is_visible_in_tree():
		var top := n
		while top.get_parent() and top.get_parent().get_parent() and not (top.get_parent() is Game):
			top = top.get_parent()
		var key := "%s (%s)" % [top.name, top.get_class()]
		out[key] = out.get(key, 0) + 1
	for c in n.get_children():
		census(c, out)
