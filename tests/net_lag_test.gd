extends SceneTree
## 지연 보정 점검 (인터넷 없이, 몇 초면 끝난다. CI 포함)
##
##  1) 느린 인터넷 흉내(NetSim): 믿을 수 있는 메시지는 순서가 안 바뀌고 빠짐없이, 빠른 메시지는 비율만큼 사라지나
##  2) 상대 몸 그리기: 상대가 좌우로 오가며 다가올 때, 들쭉날쭉한 인터넷에서
##     예전 방식(마지막 위치 + 앞질러 그리기)과 새 방식(NetInterp)을 같은 조건으로 그려
##     "떨림"(화면에서 몸이 갑자기 꺾이는 정도)을 비교한다. 새 방식이 훨씬 작아야 통과.
##  3) 공정한 판정(NetMatch.far_in_history): 멀리 피한 뒤 날아온 공격은 빗나감, 근처에 있었으면 맞음
##
## 실행: godot --headless -s res://tests/net_lag_test.gd   → 끝에 "LAGTEST => OK"

var _fail := []


func _initialize() -> void:
	_test_sim()
	for c in [[60.0, 0.0, 0.0], [120.0, 40.0, 0.03], [200.0, 80.0, 0.08]]:
		_test_smooth(c[0], c[1], c[2])
	_test_far()
	print("LAGTEST => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
	quit(0 if _fail.is_empty() else 1)


func _test_sim() -> void:
	var s := NetSim.new(100.0, 60.0, 0.2, 1234)
	var got_rel := []
	var got_fast := 0
	var t := 0.0
	for i in 600:
		s.hold("in", i, true, t)
		s.hold("in", [i], false, t)
		t += 1000.0 / 60.0
		for e in s.due(t):
			if e.reliable:
				got_rel.append(e.data)
			else:
				got_fast += 1
	for e in s.due(t + 5000.0):
		if e.reliable:
			got_rel.append(e.data)
		else:
			got_fast += 1
	var ordered := true
	for i in got_rel.size():
		if got_rel[i] != i:
			ordered = false
			break
	if got_rel.size() != 600 or not ordered:
		_fail.append("sim reliable: %d, ordered=%s" % [got_rel.size(), ordered])
	# 20% 사라짐 + 순서가 뒤바뀐 옛것은 버림 → 40~85% 사이가 도착
	if got_fast < 240 or got_fast > 510:
		_fail.append("sim fast delivered %d/600" % got_fast)
	print("LAG sim: reliable %d/600 in order=%s, fast %d/600" % [got_rel.size(), ordered, got_fast])


## 상대의 실제 움직임: 좌우로 오가며(방향을 자주 바꾸며) 앞으로 온다
func _true_pos(t: float) -> Vector3:
	return Vector3(sin(t * 2.6) * 2.2 + sin(t * 0.9) * 1.5, 0.0, -t * 3.0)


func _true_vel(t: float) -> Vector3:
	return Vector3(cos(t * 2.6) * 2.6 * 2.2 + cos(t * 0.9) * 0.9 * 1.5, 0.0, -3.0)


func _test_smooth(lag: float, jitter: float, loss: float) -> void:
	# 받는 쪽만 늦춘다: lag 를 두 배로 줘야 한쪽 길이 lag 만큼 늦는다
	var sim := NetSim.new(lag * 2.0, jitter * 2.0, loss, 99)
	var interp := NetInterp.new()
	var clock_skew := 123456.0   # 두 컴퓨터 시계는 다르다
	var dt := 1.0 / 60.0
	var old_pos := Vector3.INF
	var old_snap := {}
	var new_pos := Vector3.INF
	var old_path := []
	var new_path := []
	var new_err := 0.0
	var n_err := 0
	var send_acc := 0.0
	var t := 0.0
	for frame in 600:
		t = frame * dt
		var now := t * 1000.0
		# 보내는 쪽: 초당 60번이지만 실제 컴퓨터처럼 조금씩 어긋난다
		send_acc += dt
		while send_acc >= dt * 0.98:
			send_acc -= dt
			var st := t - send_acc
			sim.hold("in", [st * 1000.0 + clock_skew, _true_pos(st), _true_vel(st)], false, st * 1000.0)
		for e in sim.due(now):
			var d: Array = e.data
			old_snap = {"pos": d[1], "vel": d[2], "at": now}
			interp.push(float(d[0]), now, d[1], d[2], 0.0)
		if old_snap.is_empty():
			continue
		# 예전 방식
		var age := clampf((now - float(old_snap.at)) * 0.001, 0.0, 0.15)
		var want: Vector3 = old_snap.pos + old_snap.vel * age
		if old_pos == Vector3.INF:
			old_pos = want
		old_pos += (want - old_pos) * clampf(dt * 18.0, 0.0, 1.0)
		old_path.append(old_pos)
		# 새 방식 (NetDuelist._follow 와 같게)
		var s := interp.sample(now)
		if new_pos == Vector3.INF:
			new_pos = s.pos
		new_pos += (s.vel as Vector3) * dt
		new_pos = new_pos.lerp(s.pos, 1.0 - exp(-NetDuelist.SMOOTH * dt))
		new_path.append(new_pos)
		if frame > 120:
			# 실제 위치와 얼마나 다른가 (기본 지연 lag 만큼 지난 모습과 견준다)
			new_err += new_pos.distance_to(_true_pos(t - lag * 0.001))
			n_err += 1
	var j_old := _jerk(old_path, dt)
	var j_new := _jerk(new_path, dt)
	var label := "핑 %d + 흔들림 %d + 손실 %d%%" % [int(lag * 2), int(jitter), int(loss * 100)]
	print("LAG smooth [%s]: 떨림 예전 %.1f → 새 %.1f (%.0f%% 줄어듦), 새 방식 위치 차이 평균 %.2fm, 기다림 %.0fms" % [
		label, j_old, j_new, (1.0 - j_new / maxf(j_old, 0.001)) * 100.0, new_err / maxf(n_err, 1), interp.delay_ms])
	if jitter > 0.0 and j_new > j_old * 0.6:
		_fail.append("not smoother at %s: %.1f vs %.1f" % [label, j_new, j_old])
	if new_err / maxf(n_err, 1) > 0.5:
		_fail.append("too far from real position at %s: %.2f" % [label, new_err / maxf(n_err, 1)])


## 떨림: 프레임마다 속도가 얼마나 갑자기 바뀌나 (가속도 변화의 평균, 앞 2초는 뺀다)
func _jerk(path: Array, dt: float) -> float:
	var sum := 0.0
	var n := 0
	for i in range(maxi(120, 1), path.size() - 1):
		var a: Vector3 = (path[i + 1] - path[i] * 2.0 + path[i - 1]) / (dt * dt)
		sum += a.length()
		n += 1
	return sum / maxf(n, 1)


func _test_far() -> void:
	var h := []
	# 0.7초 동안 제자리에 있다가 0.2초 만에 옆으로 4m 피했다
	for i in 120:
		var t := i * 1000.0 / 120.0
		var x := 0.0 if t < 700.0 else minf((t - 700.0) / 200.0 * 4.0, 4.0)
		h.append([t, Vector3(x, 0, 0)])
	var now := 1000.0
	# 0.3초 전 자리(제자리)를 보고 휘둘렀다: 그때는 거기 있었으니 맞는다
	if NetMatch.far_in_history(h, Vector3(0.3, 0, 0), now, 300.0):
		_fail.append("far: should hit (was there 0.3s ago)")
	# 같은 공격이지만 되돌아보는 시간이 짧다(핑이 낮음): 이미 피했다 → 빗나감
	if not NetMatch.far_in_history(h, Vector3(0.3, 0, 0), now, 120.0):
		_fail.append("far: should miss (dodged before attacker could see)")
	# 지금 자리 근처면 당연히 맞는다
	if NetMatch.far_in_history(h, Vector3(3.8, 0, 0.5), now, 120.0):
		_fail.append("far: should hit (near now)")
	# 기록이 없으면 판단하지 않는다 (맞음)
	if NetMatch.far_in_history([], Vector3(9, 0, 0), now, 300.0):
		_fail.append("far: empty history should not miss")
	print("LAG far: checked")
