extends SceneTree
## 관절 범위·관통 점검: 무기 12종마다 서 있기, 달리기, 모든 공격(준비→휘두르기), 막기, 대기 동작을 돌려 보며
## 매 프레임 무기·주먹·아래팔이 몸 캡슐에 파고든 깊이와 손목이 사람 범위를 넘은 정도를 잰다.
## 실행: godot --headless --fixed-fps 60 -s res://tests/body_limits_test.gd [-- off] [only=spear]
##   off: 막기를 끄고 잰다 (전후 비교, 끄면 이어지는 파고듦 12~16cm).
## 통과 기준 → "LIMITS => OK"
##   서기·걷기·막기·준비 자세: 3프레임 넘게 이어지는 파고듦 3cm 미만, 다 잡힌 뒤 무기 끝 떨림 8cm 미만 (끈 상태도 5~7cm)
##   휘두르기: 이어지는 파고듦 3cm 미만
##   다 잡힌 자세에서 10cm 넘게 튀는 프레임 전체 3개 이하, 30cm 넘게는 0
##   한두 프레임 순간 파고듦 10cm 미만, 손목 넘침 2도 미만

const DT := 1.0 / 60.0
const MAX_PEN := 0.03         # 3프레임 넘게 이어지는 파고듦 (서기·걷기·막기·준비)
const MAX_PEN_STRIKE := 0.03  # 휘두르기
const MAX_SPIKE := 0.10       # 자세가 막 바뀐 한두 프레임 순간 (1/60초라 눈에 거의 안 띈다)
const MAX_BIG_POPS := 0
const MAX_POPS := 3
const MAX_OVER := 2.0

var _rigs: Array[BodyRig] = []
var _steps: Array = []      # [이름, 자세 또는 null, 속도, 몸 속도, 시간]
var _step := 0
var _t := 0.0
var _started := false
var _worst := {}            # 무기 → [이어진 깊이, 장면, 넘침, 장면, 순간 깊이, 휘두르기 이어진 깊이, 장면]
var _hist := {}             # 무기 → 최근 세 프레임 깊이
var _tip := {}              # 무기 → 지난 프레임 무기 끝 (몸통 기준)
var _shake := {}            # 무기 → [멈춘 자세에서 한 프레임에 무기 끝이 가장 크게 튄 거리, 장면]
const MAX_SHAKE := 0.08     # 다 잡힌 자세에서 한 프레임에 8cm 넘게 튀면 떨림
var _only := ""
var _pops := 0              # 멈춘 자세에서 10cm 넘게 튄 프레임 수
var _pops_strike := 0
var _big_pops := 0          # 30cm 넘게 튄 프레임
var _us := 0
var _n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "off" or a == "limits=off":
			BodyRig.limits_on = false
		elif a.begins_with("only="):
			_only = a.substr(5)
	var i := 0
	for w in Weapons.ORDER:
		if _only != "" and not _only.split(",").has(w):
			continue
		var b := CharacterBuild.new()
		b.weapon = w
		var r := BodyRig.new()
		r.build = b
		r.weapon = w
		r.position = Vector3(i * 3.0, 0, 0)
		root.add_child(r)
		_rigs.append(r)
		_worst[w] = [0.0, "", 0.0, "", 0.0, 0.0, ""]
		_hist[w] = [0.0, 0.0, 0.0]
		_shake[w] = [0.0, ""]
		i += 1


func _plan(w: String) -> Array:
	var s := [["guard", MoveSet.BODY_POSES.guard, 12.0, Vector3.ZERO, 1.0],
			["walk", MoveSet.BODY_POSES.guard, 12.0, Vector3(0, 0, -3.0), 0.8],
			["run", MoveSet.BODY_POSES.guard, 12.0, Vector3(0, 0, -7.0), 0.8],
			["strafe", MoveSet.BODY_POSES.guard, 12.0, Vector3(3.5, 0, 0), 0.6]]
	for bp in ["block", "block_high", "block_mid"]:
		s.append([bp, Weapons.body_pose(w, bp), 16.0, Vector3.ZERO, 0.5])
	for mn in MoveSet.MOVES.keys() + ["special"]:
		var m := Weapons.move(w, mn)
		if not m.has("body"):
			continue
		var body: Dictionary = m.body
		if body.has("windup"):
			s.append([mn + ":windup", body.windup, 14.0, Vector3.ZERO, 0.35])
		if body.has("strike"):
			s.append([mn + ":strike", body.strike, 30.0, Vector3.ZERO, 0.35])
	s.append(["idle_show", MoveSet.BODY_POSES.guard, 12.0, Vector3.ZERO, 7.5])
	return s


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_steps = []
		for r in _rigs:
			_steps.append(_plan(r.weapon))
		_set_step()
		return false
	_t += DT
	var running := false
	for k in _rigs.size():
		var r := _rigs[k]
		var plan: Array = _steps[k]
		if _step >= plan.size():
			continue
		running = true
		var st: Array = plan[_step]
		var t0 := Time.get_ticks_usec()
		r.animate(DT, st[3])
		_us += Time.get_ticks_usec() - t0
		_n += 1
		var a := r.limits_audit()
		var wv: Array = _worst[r.weapon]
		# 자세가 막 바뀐 첫 몇 프레임도 포함해 모든 프레임을 본다
		# 떨림: 가만히 선 자세가 거의 다 잡힌 뒤(단계 뒤쪽 절반)에는 무기 끝이 프레임마다 튀면 안 된다
		var tip := r.blade_tip if r.blade_tip != null else r
		var tl: Vector3 = (r.get("_torso") as Node3D).global_transform.affine_inverse() * tip.global_position
		if _tip.has(r.weapon) and st[3] == Vector3.ZERO and st[0] != "idle_show" and _t > float(st[4]) * 0.5:
			var jump := tl.distance_to(_tip[r.weapon])
			if jump > 0.1 and OS.get_cmdline_user_args().has("dbg"):
				print(r.weapon, " ", st[0], " t=", snappedf(_t, 0.01), " jump ", snappedf(jump, 0.01), " grip ", r._gripping, " show ", r._show_t, " neu ", r._neutral, " tip ", tl.snapped(Vector3.ONE * 0.01))
			var sv: Array = _shake[r.weapon]
			var fast := str(st[0]).ends_with(":strike")
			if jump > 0.3:
				_big_pops += 1
			if jump > 0.1:
				_pops += 1
				if fast:
					_pops_strike += 1
			if not fast and jump > float(sv[0]):
				sv[0] = jump
				sv[1] = st[0]
		_tip[r.weapon] = tl
		var hs: Array = _hist[r.weapon]
		hs.pop_front()
		hs.append(a.x)
		var held: float = hs.min()
		wv[4] = maxf(float(wv[4]), a.x)
		var k0 := 5 if str(st[0]).ends_with(":strike") else 0
		if held > float(wv[k0]):
			wv[k0] = held
			wv[k0 + 1] = st[0] + " " + r.audit_note
		if a.y > float(wv[2]):
			wv[2] = a.y
			wv[3] = st[0]
	var longest := 0.0
	for k in _rigs.size():
		var plan: Array = _steps[k]
		if _step < plan.size():
			longest = maxf(longest, float(plan[_step][4]))
	if _t >= longest:
		_step += 1
		_t = 0.0
		_set_step()
	if not running:
		_report()
		return true
	return false


func _set_step() -> void:
	for k in _rigs.size():
		var plan: Array = _steps[k]
		if _step < plan.size():
			var st: Array = plan[_step]
			_rigs[k].set_pose(st[1], st[2])


func _report() -> void:
	var ok := true
	for w in _worst:
		var v: Array = _worst[w]
		var sv: Array = _shake[w]
		var bad := float(v[0]) >= MAX_PEN or float(v[5]) >= MAX_PEN_STRIKE or float(v[2]) >= MAX_OVER \
				or float(v[4]) >= MAX_SPIKE or float(sv[0]) >= MAX_SHAKE
		ok = ok and not bad
		print("%-10s 파고듦 %4.1fcm (%s)  휘두르기 %4.1fcm (%s)  순간 %.1fcm  손목 넘침 %4.1f도 (%s)  떨림 %.1fcm (%s)%s" % [w, float(v[0]) * 100.0, v[1], float(v[5]) * 100.0, v[6], float(v[4]) * 100.0, float(v[2]), v[3], float(sv[0]) * 100.0, sv[1], "  <-- 넘침" if bad else ""])
	print("다 잡힌 자세에서 10cm 넘게 튄 프레임 %d개 (휘두르기 %d), 30cm 넘게 %d개" % [_pops, _pops_strike, _big_pops])
	ok = ok and _big_pops <= MAX_BIG_POPS and _pops <= MAX_POPS
	print("몸 한 명 한 프레임 평균 %.0f µs (막기 %s)" % [float(_us) / maxf(_n, 1), "켬" if BodyRig.limits_on else "끔"])
	print("LIMITS => OK" if ok else "LIMITS => FAIL")
