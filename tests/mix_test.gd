extends SceneTree
## 판 바꾸기 점검: 경기장 3곳 × 배치 3가지 × 여러 씨앗으로 경기장을 만들어 본다.
##  - 새 기둥·담·바위가 2~4쌍 세워지고, 점대칭(짝이 -c 자리)인지
##  - 새로 세운 것이 다른 구조물·계단·발판·짚라인 밑·시작 자리를 막지 않는지
##  - AI 길찾기: 바닥(무너지기 전 안쪽 세 고리)의 모든 길목 점에 걸어서 갈 수 있는지,
##    벽을 타는 AI 는 새 기둥·바위 꼭대기까지 갈 수 있는지
##  - 웹이 그릴 수 있을 만큼 물체 수가 적은지
##  - 좌우 뒤집기: place()/yaw() 가 표와 같은 쪽을 가리키는지
## 실행: godot --headless -s res://tests/mix_test.gd   (씨앗 수: -- seeds=40)

var _fail := []
var _done := false


func _process(_delta: float) -> bool:
	if not _done:
		_done = true
		_run()
	return false


func _run() -> void:
	var seeds := 24
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = int(a.substr(6))
	var kinds := {}
	var mirrors := 0
	var built := 0
	for map_id in Arena.MAP_ORDER:
		var theme: String = Arena.MAPS[map_id].theme
		for layout in [Arena.MAPS[map_id].layout]:
			for k in seeds + 1:
				var seed_v: int = 0 if k == 0 else 1000 + k * 7919 + layout.unicode_at(0) * 31
				var ar := Arena.new()
				ar.theme = theme
				ar.layout = layout
				ar.mix_seed = seed_v
				root.add_child(ar)
				built += 1
				var tag: String = "%s/%s/%d" % [theme, layout, seed_v]
				if seed_v != 0:
					_check_mix(ar, tag, kinds)
					if ar.mirrored:
						mirrors += 1
				_check_nav(ar, tag)
				_check_ice(ar, tag, layout)
				_check_meshes(ar, tag)
				ar.free()
	print("MIX built=%d mirrored=%d kinds=%s" % [built, mirrors, kinds])
	if mirrors == 0:
		_fail.append("never mirrored")
	print("MIX => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail.slice(0, 12)])
	quit(0 if _fail.is_empty() else 1)


func _check_mix(ar: Arena, tag: String, kinds: Dictionary) -> void:
	var n := ar.mix_ids.size()
	if n < 2 * int(Arena.LAYOUTS[ar.layout].get("mix_min", 2)) or n % 2 != 0:   # 칸이 좁은 열차 맵은 한 쌍부터
		_fail.append("%s: %d mix blocks" % [tag, n])
	for b in ar._lay.blocks:
		if not b.get("mix", false):
			continue
		kinds[b.style] = int(kinds.get(b.style, 0)) + 1
		# 짝이 가운데 반대편에 있어야 한다
		var twin := false
		for o in ar._lay.blocks:
			if o.get("mix", false) and o.id != b.id and (o.c as Vector2).is_equal_approx(-b.c):
				twin = true
		if not twin:
			_fail.append("%s: %s has no twin" % [tag, b.id])
		# 다른 구조물과 겹치지 않는다
		var r := Rect2(b.c - b.s * 0.5, b.s)
		for o in ar._lay.blocks:
			if o.id != b.id and r.intersects(Rect2(o.c - o.s * 0.5, o.s).grow(1.5)):
				_fail.append("%s: %s too close to %s" % [tag, b.id, o.id])
		if Arena.ring_of(Vector3(b.c.x, 0, b.c.y)) > 2:
			_fail.append("%s: %s in outer ring" % [tag, b.id])


func _check_nav(ar: Arena, tag: String) -> void:
	var start := ar.nearest_node(ar.place(Vector3(0, 0.1, 6.0)))
	if start < 0:
		_fail.append("%s: no start node" % tag)
		return
	var lost := 0
	for i in ar._node_pos.size():
		if ar._node_area[i] != "ground" or ar._node_ring[i] > 2:
			continue
		if ar._astar_walk.get_id_path(start, i).is_empty():
			lost += 1
			print("  lost %s %s" % [tag, ar._node_pos[i]])
	if lost > 0:
		_fail.append("%s: %d ground nodes unreachable on foot" % [tag, lost])
	# 벽 타는 AI 는 새로 세운 것 위로 올라갈 수 있어야 한다 (부서지는 돌기둥 포함)
	for id in ar.mix_ids:
		var top := -1
		for i in ar._node_pos.size():
			if ar._node_area[i] == id:
				top = i
				break
		if top < 0 or ar._astar_climb.get_id_path(start, top).is_empty():
			_fail.append("%s: can't climb onto %s" % [tag, id])
	# 상대 시작 자리까지 가는 길
	var foe := ar.find_path(ar.place(Vector3(0, 0.1, 6.0)), ar.place(Vector3(0, 0.1, -6.0)), false)
	if foe.is_empty():
		_fail.append("%s: no path between spawns" % tag)
	# 뒤집기: 표의 서쪽 집(x<0)은 뒤집으면 동쪽에 있어야 한다 (돌리기 전 기준)
	var probe := Vector3(-14, 0, 3)
	var back := Arena._rot3(ar.place(probe), (4 - int(ar._lay.turn)) % 4)
	if not is_equal_approx(back.x, probe.x * (-1.0 if ar.mirrored else 1.0)) or not is_equal_approx(back.z, probe.z):
		_fail.append("%s: place() mirror wrong" % tag)
	# yaw: 바라보는 방향도 같은 식으로 바뀌어야 한다 (앞 = (-sin, -cos))
	var a := 0.6
	var fwd := Vector3(-sin(a), 0, -cos(a))
	var want := ar.place(fwd)
	var y := ar.yaw(a)
	var got := Vector3(-sin(y), 0, -cos(y))
	if got.distance_to(want) > 0.01:
		_fail.append("%s: yaw() wrong" % tag)


func _check_meshes(ar: Arena, tag: String) -> void:
	var meshes := 0
	var stack: Array = [ar]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			meshes += 1
		stack.append_array(n.get_children())
	# 경기장만으로 이만큼 넘으면 사람·무기·효과까지 더해 웹 한도(smoke_test 750)를 넘는다
	if meshes > 420:
		_fail.append("%s: %d meshes" % [tag, meshes])


## 얼음 연못 위만 미끄럽다 (전용 배치 d)
func _check_ice(ar: Arena, tag: String, layout: String) -> void:
	var raw: Array = Arena.LAYOUTS[layout].get("ice", [])
	for ic in raw:
		var c: Vector2 = ic.c
		var on := ar.place(Vector3(c.x, 0.05, c.y))
		if not is_equal_approx(ar.grip(on), Arena.ICE_GRIP):
			_fail.append("%s: no ice at %s" % [tag, on])
		var off := ar.place(Vector3(c.x + ic.s.x, 0.05, c.y))
		if not is_equal_approx(ar.grip(off), 1.0):
			_fail.append("%s: ice outside pond" % tag)
