extends SceneTree
## 두 손 무기(대검·창·봉·망치·대낫): 모든 공격 준비·휘두르기 자세에서 왼손이 자루를 잡고 있는지 센다.
## 실행: godot --headless --fixed-fps 60 -s res://tests/two_hand_grip_test.gd [-- only=spear]
## "TWOHAND => OK" : 자세 끝(잡힌 뒤)에서 왼손을 놓는 자세가 MAX_FREE 개 이하

const DT := 1.0 / 60.0
const WEAPONS := ["greatsword", "spear", "staff", "hammer", "scythe"]
const MAX_FREE := 0

var _rigs := {}
var _list: Array = []
var _step := -1
var _f := 0
var _free := []
var _total := 0


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	var i := 0
	for w in WEAPONS:
		if only != "" and not only.split(",").has(w):
			continue
		var b := CharacterBuild.new()
		b.weapon = w
		var r := BodyRig.new()
		r.build = b
		r.weapon = w
		r.position = Vector3(i * 3.0, 0, 0)
		root.add_child(r)
		_rigs[w] = r
		i += 1
	for w in _rigs:
		for mv in MoveSet.MOVES:
			var m := Weapons.move(w, mv)
			if not m.has("body") or str(m.get("limb", "")) != "" or str(m.get("hand", "")) == "l":
				continue
			for ph in ["windup", "strike"]:
				if (m.body as Dictionary).has(ph):
					_list.append([w, mv, ph, m.body[ph]])
		for bp in ["block", "block_high", "block_mid"]:
			_list.append([w, bp, "", Weapons.body_pose(w, bp)])


func _process(_d: float) -> bool:
	_f += 1
	if _step < 0 or _f > 40:
		_step += 1
		_f = 0
		if _step >= _list.size():
			for x in _free:
				print("  FREE ", x)
			var ok: bool = _free.size() <= MAX_FREE
			print("TWOHAND free=%d / %d  => %s" % [_free.size(), _total, "OK" if ok else "FAIL"])
			quit(0 if ok else 1)
			return false
		var s: Array = _list[_step]
		var r: BodyRig = _rigs[s[0]]
		r.set_pose(s[3], 30.0 if s[2] == "strike" else 12.0)
	var s2: Array = _list[_step]
	for w in _rigs:
		(_rigs[w] as BodyRig).animate(DT, Vector3.ZERO)
	if _f == 40:
		_total += 1
		var rr: BodyRig = _rigs[s2[0]]
		if not rr._gripping:
			var gap: float = rr._torso.to_local(rr._grip2.global_position).distance_to(rr._arm_l.position) - (rr._upper + rr._fore)
			_free.append("%s %s %s  (닿기까지 %+.2fm)" % [s2[0], s2[1], s2[2], gap])
	return false
