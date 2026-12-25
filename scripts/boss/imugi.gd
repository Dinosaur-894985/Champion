class_name Imugi
extends Boss
## 묶인 이무기: 하늘을 나는 길이 약 25m 의 보스 (맵은 승천의 탑, SpireLayout).
##  - 땅을 걷는 거상과 달리 노리는 사람의 층 바깥을 헤엄치듯 날다가 파고든다
##  - 덮치기: 마지막에 비키면 머리가 바닥에 박힌다 → 목의 봉인
##  - 휘감기: 사람이 있는 층의 탑을 감고 충격을 터뜨린다. 다른 층으로 피하면 지쳐 늘어진다 → 등에 올라타기
##  - 단계가 오를 때마다 폭풍이 차올라 함께 위로 올라가며 싸운다 (SpireMotion)
## 단계: 1 목과 허리의 봉인 → 떨어짐 → 2 등의 봉인 둘 → 떨어짐 → 3 이마의 여의주가 늘 드러난다
## 움직임은 머리가 갈 길(_curve)만 정한다. 몸은 머리가 지나간 길을 따라온다 (ImugiRig).

const TUNE := {
	"easy": {"hp": 1600, "damage": 0.28, "wind": 1.25, "gap": 2.2, "down": 11.0},
	"normal": {"hp": 2300, "damage": 0.56, "wind": 1.0, "gap": 1.5, "down": 9.0},
	"hard": {"hp": 2800, "damage": 0.8, "wind": 0.84, "gap": 0.9, "down": 7.5},
}
const MOVES := ["", "bite", "ram", "coil", "bolts", "orbs", "breath", "shake"]
const SEAL_SHARE := 0.10
const SEALS := [
	{"id": "neck", "label": "목", "part": "seg1", "at": Vector3(0, 0.90, 0.0), "tilt": -90.0, "mult": 1.5, "radius": 0.8},
	{"id": "waist", "label": "허리", "part": "seg7", "at": Vector3(0, 1.0, 0.0), "tilt": -90.0, "mult": 1.5, "radius": 0.8},
	{"id": "back_a", "label": "앞등", "part": "seg3", "at": Vector3(0, 1.03, 0.0), "tilt": -90.0, "mult": 1.5, "radius": 0.8},
	{"id": "back_b", "label": "뒷등", "part": "seg8", "at": Vector3(0, 0.95, 0.0), "tilt": -90.0, "mult": 1.5, "radius": 0.8},
	{"id": "heart", "label": "여의주", "part": "head", "at": Vector3(0, 1.16, 0.72), "mult": 1.9, "radius": 0.85, "gem": "orb"},
]
const BITE_R := 2.7
const COIL_R := 13.0
const RING_R := 4.85             # 탑을 감을 때 몸이 지나는 반지름 (탑과 발코니 사이)
const LIE_R := 8.0               # 떨어져 누울 때 (숨는 기둥 안쪽)
const SKY := Color(0.55, 0.82, 1.0)

var spire: SpireMotion
var _curve := Curve3D.new()
var _s := 0.0
var _len := 0.0
var _speed := 9.0                # 지금 빠르기와 되고 싶은 빠르기
var _speed_to := 9.0
var _dir := Vector3.BACK         # 머리가 가는 쪽
var _gaze := Vector3.INF         # 바라볼 곳 (INF = 가는 쪽)
var _jaw := 4.0
var _calm := false               # 몸을 딛고 탈 수 있다 (박혔거나 지쳤거나 쓰러졌거나, 누가 타고 있다)
var _tier := 0
var _floor := Vector3.ZERO
var _turn := 1.0                 # 감는 방향
var _weave := 1.0
var _zaps := []                  # [남은 시간, 자리, 반지름]
var _zap_t := 0.0
var _count := 0


func _init() -> void:
	kind = "imugi"
	tune = TUNE
	moves = MOVES
	cools = {"coil": 13.0, "breath": 13.0, "bolts": 14.0, "orbs": 8.0, "ram": 6.0}
	who = "이무기"
	weak_say = "이무기가 휘청인다! 이마의 여의주를 노려라!"
	rig = ImugiRig.new()


func _ready() -> void:
	_rng.randomize()
	spire = arena.spire
	add_child(rig)
	rig.setup(self)
	# 탑을 감은 채 묶여 있다
	var pts := PackedVector3Array()
	for k in 60:
		pts.append(SpireLayout.at(82.0 - k * 9.0, RING_R - 0.4, 9.6 - k * 0.17))
	rig.lay(pts)
	_dir = (pts[0] - pts[1]).normalized()
	rig.head = Transform3D(ImugiRig.facing(Vector3(0.1, -0.12, 1.0), pts[0]), pts[0])
	rig.place(0.0)
	global_position = pts[0]
	for d in SEALS:
		var s := BossSeal.new()
		add_child(s)
		s.setup(self, rig, d)
		s.top_level = true
		if d.id != "heart":
			s.restore(int(max_hp * SEAL_SHARE))
		seals[d.id] = s
	_make_beam()
	_beam_mat.albedo_color = Color(0.86, 0.97, 1.0)
	_beam_mat.emission = Color(0.45, 0.80, 1.0)
	for h in _beam.get_children():
		((h as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(0.20, 0.58, 1.0, 0.45)
	if spire:
		phase_changed.connect(spire.set_phase)
		spire.announce.connect(func(text: String, color: Color): announce.emit(text, color, false))


## 사슬을 끊고 날아오른다 (싸움 시작)
func awaken() -> void:
	if puppet:
		return
	_announce("이무기가 사슬을 끊는다!", ORANGE, false)
	_sound("boss_roar", global_position, 5.0, 1.15)
	shake(0.8, global_position, 60.0)
	var pts := []
	for k in 8:
		pts.append(SpireLayout.at(82.0 + (k + 1) * 45.0, RING_R - 0.2, 10.5 + k * 2.6))
	pts.append(SpireLayout.at(82.0 + 9 * 45.0, 10.0, 33.0))
	pts.append(SpireLayout.at(90.0, 21.0, 26.0))
	pts.append(SpireLayout.at(125.0, 23.0, 11.0))
	_route(pts, 21.0)
	_go("rise")
	_step = 2


# ---------------- 날기 ----------------

## 지금 머리 자리에서 pts 를 차례로 지나는 매끄러운 길을 정한다
func _route(pts: Array, speed: float, end_dir := Vector3.ZERO) -> void:
	_curve = Curve3D.new()
	_curve.bake_interval = 0.35
	var all := [global_position] + pts
	for i in all.size():
		var p: Vector3 = all[i]
		var tan := Vector3.ZERO
		if i == 0:
			tan = _dir
		elif i == all.size() - 1:
			tan = end_dir if end_dir != Vector3.ZERO else (p - all[i - 1]).normalized()
		else:
			tan = (all[i + 1] - all[i - 1]).normalized()
		var before: float = p.distance_to(all[i - 1]) if i > 0 else 0.0
		var after: float = p.distance_to(all[i + 1]) if i < all.size() - 1 else 0.0
		_curve.add_point(p, -tan * before * 0.34, tan * after * 0.34)
	_len = _curve.get_baked_length()
	_s = 0.0
	_speed_to = speed


func _arrived() -> bool:
	return _s >= _len - 0.02


func _travel(delta: float) -> void:
	_speed = move_toward(_speed, _speed_to, delta * 45.0)
	var to := global_position
	if _len > 0.0 and _s < _len:
		_s = minf(_s + _speed * delta, _len)
		to = _curve.sample_baked(_s, true)
	var d := to - global_position
	if d.length() > 0.0005:
		_dir = _dir.slerp(d.normalized(), clampf(delta * 22.0, 0.0, 1.0)).normalized() if _dir.dot(d.normalized()) > -0.99 else d.normalized()
	elif _speed_to <= 0.0:
		_speed = 0.0
	global_position = to
	var face := _dir if _gaze == Vector3.INF else (_gaze - to).normalized()
	var want := ImugiRig.facing(face, to)
	var b: Basis = rig.head.basis.slerp(want, 1.0 - exp(-delta * 11.0)).orthonormalized()
	rig.jaw = move_toward(rig.jaw, _jaw, delta * 160.0)
	rig.wave = move_toward(rig.wave, 0.0 if _calm or attack == "coil" else 0.42, delta * 1.2)
	rig.advance(Transform3D(b, to), delta)


## 노리는 사람 바깥쪽 하늘을 좌우로 누비며 다음 틈을 본다
func _weave_on(speed := 10.0) -> void:
	if _len - _s > 5.0:
		_speed_to = speed
		return
	_weave = -_weave
	var at := target.global_position if is_instance_valid(target) else Vector3(0, 0, 14)
	var deg := SpireLayout.deg_of(at) + _weave * _rng.randf_range(28.0, 60.0)
	_route([SpireLayout.at(deg - _weave * 22.0, _rng.randf_range(23.0, 26.0), _sky_y(at.y + _rng.randf_range(3.0, 6.0))),
			SpireLayout.at(deg, _rng.randf_range(18.5, 22.0), _sky_y(at.y + _rng.randf_range(3.5, 8.0)))], speed)


## 폭풍보다는 늘 위로
func _sky_y(y: float) -> float:
	return maxf(y, (spire.level if spire else 0.0) + 4.0)


# ---------------- 매 틀 ----------------

func _physics_process(delta: float) -> void:
	if puppet:
		_follow_net(delta)
		return
	var slow := 1.0
	for s in seals.values():
		if s.open:
			slow = minf(slow, s.skills.time_mult())
	if net:
		slow = minf(slow, net.slow())
	delta *= lerpf(1.0, slow, 0.5)
	_t += delta
	for k in _cd:
		_cd[k] = maxf(_cd[k] - delta, 0.0)
	match state:
		"bound":
			_calm = false
			return
		"idle":
			_idle()
		"attack":
			call("_a_" + attack, delta)
		"flinch":
			_jaw = 34.0
			_weave_on(6.0)
			if _t > 1.0:
				_rest(0.3)
		"down":
			_down()
		"rise":
			_rise()
		"dead":
			_crumble(delta)
			return
	if state in ["idle", "attack"]:
		_watch_riders(delta)
	_tick_zaps(delta)
	_carry_before()
	_travel(delta)
	_carry_after()
	_solid_parts()
	_open_right_seals()
	for s in seals.values():
		s.follow()


func _follow_net(delta: float) -> void:
	if dead:
		_t += delta
		_crumble(delta)
		return
	var was := global_position
	_carry_before()
	net.advance()
	_carry_after()
	if state == "attack":
		match attack:
			"ram":
				if _step == 2:
					_ram_hit(was)
			"breath":
				_breath_glow()
				if _beam.visible:
					_beam_burn(delta)
			"shake":
				if _step == 0:
					_throw_list = riders()
				else:
					_shake_off()
	_beam_sound()
	_tick_zaps(delta)
	_solid_parts()
	_open_right_seals()
	for s in seals.values():
		s.follow()


## 가만히 있을 때는 몸을 딛을 수 있고, 날 때는 사람을 밀지 않고 지나간다.
## 단단해질 때 몸속에 사람이 끼지 않게, 가까이 있는 조각은 비켜난 뒤에 단단해진다.
func _solid_parts() -> void:
	var folk := BossDebris.targets(arena)
	var on := riders(true) if _calm else []
	for u in spire.updrafts:
		u.skip = on   # 등에 탄 사람을 바람 기둥이 떼어 내지 않게
	for n in rig.parts:
		var p: BossRig.Part = rig.parts[n]
		if not _calm or (state == "idle" and n in ["head", "jaw"]):
			p.set_solid(false)
		elif p.collision_layer == BossRig.GHOST:
			var free := true
			for f in folk:
				if (f.global_position + Vector3.UP * 0.9).distance_to(p.global_position) < 1.75:
					free = false
			if free:
				p.set_solid(true)


func _open_right_seals() -> void:
	var fighting := state in ["idle", "attack", "flinch", "down"]
	var lying := state == "down" and _step >= 1
	for k in ["neck", "waist"]:
		seals[k].set_open(fighting and phase == 1 and not _changing)
	for k in ["back_a", "back_b"]:
		seals[k].set_open(fighting and phase == 2 and not _changing)
	seals.heart.set_open(lying or (fighting and phase == 3))


# ---------------- 쉬기, 고르기 ----------------

func _rest(gap := -1.0) -> void:
	_stop_attack()
	_calm = not riders(true).is_empty()   # 탄 사람이 있으면 그대로 태우고 난다
	_gap = gap if gap >= 0.0 else float(TUNE[level].gap) * float(PARTY[party].gap) * (0.75 if phase == 3 else 1.0) * _rng.randf_range(0.8, 1.25)
	_pick_target()
	_len = 0.0
	_s = 0.0
	if Vector2(global_position.x, global_position.z).length() < 12.5:
		_slip_out()
	else:
		_weave_on()
	_go("idle")


## 탑 가까이에서 날아오를 때: 가던 쪽으로 돌며 층과 층 사이로 빠져나간다 (제 몸을 뚫고 되돌아가지 않게)
func _slip_out() -> void:
	var deg := SpireLayout.deg_of(global_position)
	var way := 1.0 if _dir.dot(SpireLayout.at(deg + 90.0, 1.0)) >= 0.0 else -1.0
	var y := global_position.y
	_weave = way
	_route([SpireLayout.at(deg + way * 30.0, maxf(Vector2(global_position.x, global_position.z).length(), 8.0), y + 1.6), SpireLayout.at(deg + way * 62.0, 14.0, y + 3.6),
			SpireLayout.at(deg + way * 95.0, 21.0, y + 7.0)], 11.0)


func _stop_attack() -> void:
	attack = ""
	_gaze = Vector3.INF
	_jaw = 4.0
	_calm = false
	_count = 0
	_beam.visible = false
	rig.glow.emission_energy_multiplier = 2.2
	if is_instance_valid(_beam_snd):
		_beam_snd.queue_free()
	if is_instance_valid(_mark):
		_mark.cancel()
		tell("calm")


func _idle() -> void:
	if active and (not is_instance_valid(target) or target.dead):
		_pick_target()
	var ridden := not riders(true).is_empty()
	_calm = ridden
	_weave_on(6.5 if ridden else 11.0)
	if not active or not is_instance_valid(target) or target.dead or ridden:
		return
	if _t > _gap:
		_choose()


func _choose() -> void:
	var p := target.global_position
	var r := Vector2(p.x, p.z).length()
	var w := {"bite": 4.0, "ram": 1.8, "bolts": 1.2, "orbs": 1.5}
	if r < COIL_R - 0.5:
		w["coil"] = 2.6 if phase < 3 else 2.0
	if phase == 2:
		w["coil"] = float(w.get("coil", 0.0)) * 1.4   # 등에 올라탈 기회를 자주 준다
	if phase >= 2:
		w["breath"] = 2.0
	var total := 0.0
	for k in w.keys():
		if k == _last:
			w[k] = float(w[k]) * 0.2
		elif float(_cd.get(k, 0.0)) > 0.0:
			w[k] = 0.0
		total += w[k]
	var pick := "bite"
	var roll := _rng.randf() * total
	for k in w:
		roll -= w[k]
		if roll <= 0.0 and w[k] > 0.0:
			pick = k
			break
	start(pick)


# ---------------- 공격 ----------------

func _lock_floor(lead := 0.0) -> void:
	var v: Vector3 = target.velocity
	_floor = spire.floor_under(target.global_position + Vector3(v.x, 0, v.z) * lead)
	_tier = spire.tier_of(_floor + Vector3.UP * 0.2)


## 덮치기: 바깥 하늘에서 몸을 움츠렸다가 바닥 원으로 내리꽂는다. 비키면 머리가 박힌다
func _a_bite(_delta: float) -> void:
	var wind := _wind(1.0) * (0.7 if _count > 0 else 1.0)
	match _step:
		0:
			var at := target.global_position
			var deg := SpireLayout.deg_of(at) + _rng.randf_range(-22.0, 22.0)
			_route([SpireLayout.at(deg, 20.5, _sky_y(at.y + 7.5))], 24.0, SpireLayout.at(deg + 180.0, 0.9, -0.3).normalized())
			_step = 1
			_t = 0.0
		1:
			_gaze = target.global_position + Vector3.UP
			if _arrived() or _t > 1.8:
				_lock_floor(0.25)
				_put_mark("disc", [_floor, BITE_R, wind * 0.75 + 0.6])
				_sound("warn_heavy", rig.eye_at(), 2.0, 0.7)
				_sound("boss_roar", rig.eye_at(), -4.0, 1.4)
				_next()
		2:
			_gaze = _floor
			_jaw = 40.0
			if _t > wind * 0.75:
				_gaze = Vector3.INF
				_skim()
				_speed = _len / 0.6
				_speed_to = _speed
				_sound("swing_greatsword_heavy", global_position, 5.0, 0.5)
				_next()
		3:
			if _arrived() or _t > 0.7:
				_impact(_floor, BITE_R, 28, true)
				BossDebris.wave(arena, self, _floor, 7.0, 8.0, 9)
				_speed_to = 0.0
				_speed = 0.0
				_jaw = 12.0
				if phase == 3 and _count == 0:
					_count = 1
					_hit = {}
					_step = 5
					_t = 0.0
				else:
					_next()
		4:
			# 머리가 박혔다: 목과 이마를 칠 때
			_calm = true
			var stuck := 4.0 if phase < 3 else 3.4
			if _t > stuck - 0.5:
				_jaw = 12.0 + sin(_t * 50.0) * 8.0
			if _t > stuck:
				_rest()
		5:
			if _t > 0.45:
				_step = 0


## 덮치는 길: 바닥을 스치며 미끄러져 들어온다. 박힌 뒤 긴 몸이 바닥에 누워 목과 허리에 손이 닿게
func _skim() -> void:
	var deg := SpireLayout.deg_of(_floor)
	var r := Vector2(_floor.x, _floor.z).length()
	var y := _floor.y
	if r > SpireLayout.R_OUT and y > 1.0:   # 떠 있는 바위: 바깥 하늘에서 곧장
		var out := SpireLayout.at(deg, 1.0)
		var nose := (-out * 0.86 + Vector3.DOWN * 0.5).normalized()
		var tip := _floor - nose * 2.5 + Vector3.UP * 0.15
		_route([tip + out * 6.0 + Vector3.UP * 1.9, tip], 1.0, nose)
		return
	var way := _lie_side(_tier, deg, 1.0 if (global_position - _floor).dot(SpireLayout.at(deg - 90.0, 1.0)) >= 0.0 else -1.0)
	var pts := []
	for k in [6, 5, 4, 3, 2, 1]:
		var far: float = 2.3 + (k - 1) * 3.3
		var rr := lerpf(r, clampf(r, 7.6, 16.5), minf(k / 3.0, 1.0))
		pts.append(SpireLayout.at(deg - way * rad_to_deg(far / rr), rr + (2.5 if k == 6 else 0.0), y + [0.0, 1.05, 1.15, 1.2, 1.25, 1.5, 3.6][k]))
	_route(pts, 1.0, (pts[5].direction_to(_floor) * Vector3(1, 0, 1)).normalized() + Vector3.DOWN * 0.28)


## 몸이 놓일 발코니가 더 길게 이어지는 쪽 (1 = 각도가 커지는 쪽으로 머리를 둔다)
func _lie_side(t: int, deg: float, first: float) -> float:
	var best := first
	var most := -1
	for way in [first, -first]:
		var n := 0
		for k in 12:
			if SpireLayout.has_deck(t, deg - way * k * 13.0):
				n += 1
		if n > most:
			most = n
			best = way
	return best


## 몸통 돌진: 사람이 선 높이로 띠를 긋고 꿰뚫고 지나간다
func _a_ram(_delta: float) -> void:
	var wind := _wind(0.95)
	match _step:
		0:
			_lock_floor()
			_aim_lane()
			_route([_aim - _vel * 25.0 + Vector3.UP * 1.3], 26.0, _vel)
			_announce("꿰뚫고 지나간다! 옆이나 위로 비켜라!", Color(1.0, 0.75, 0.4), false)
			_next()
		1:
			_gaze = _aim + Vector3.UP * 1.3
			if _count == 0 and (_arrived() or _t > 1.7):
				_count = 1
				_t = 0.0
				_put_mark("line", [_aim - _vel * 21.0, atan2(_vel.x, _vel.z), 42.0, 3.8, wind + 0.5])
				_sound("boss_charge", global_position, 0.0, 1.3)
			if _count == 1:
				_jaw = 30.0
				if _t > wind:
					_gaze = Vector3.INF
					_dir = _vel   # 띠를 따라 곧게
					_route([_aim + Vector3.UP * 1.3, _aim + _vel * 24.0 + Vector3.UP * 1.6], 30.0, _vel)
					_speed = 30.0
					_sound("swing_greatsword_heavy", global_position, 5.0, 0.45)
					_next()
		2:
			_ram_hit(_last_at)
			if _arrived():
				_rest()
	_last_at = global_position


var _last_at := Vector3.ZERO


## 노리는 사람 자리에서 탑을 비껴 가는 곧은 띠: _aim 가운데(바닥 높이), _vel 방향
func _aim_lane() -> void:
	var deg := SpireLayout.deg_of(_floor)
	var r := maxf(Vector2(_floor.x, _floor.z).length(), 6.8)
	_aim = SpireLayout.at(deg, r, _floor.y)
	_vel = SpireLayout.at(deg + 90.0, 1.0)
	# 지금 있는 쪽에서 가까운 끝에서 들어온다
	if (global_position - _aim).dot(_vel) > 0.0:
		_vel = -_vel


func _ram_hit(was: Vector3) -> void:
	var tip := rig.eye_at()
	for f in BossDebris.targets(arena):
		if _hit.has(f):
			continue
		var c: Vector3 = f.global_position + Vector3.UP * 0.9
		if Geometry3D.get_closest_point_to_segment(c, was, tip).distance_to(c) < 1.75:
			_hit[f] = true
			_parry_check(BossDebris.hurt(f, self, 26, was, {"guard": "break", "knockdown": true, "push": 11.0, "lift": 6.0}))


## 휘감기: 사람이 있는 층에서 탑을 감고 조여 충격을 터뜨린다. 다른 층이나 바위로 피한다. 끝나면 지쳐 늘어진다
func _a_coil(_delta: float) -> void:
	var charge := _wind(1.35)
	match _step:
		0:
			_lock_floor()
			var y := _floor.y if _tier == 0 or Vector2(_floor.x, _floor.z).length() < SpireLayout.R_OUT else float(SpireLayout.TIERS[_tier])
			_floor = Vector3(0, y, 0)
			var end_deg := SpireLayout.deg_of(target.global_position)
			_turn = _weave
			var pts := []
			var a0 := end_deg - _turn * 330.0
			# 발코니 위를 넘어 탑과 발코니 사이로 들어간다
			pts.append(SpireLayout.at(a0 - _turn * 35.0, 15.5, y + 5.6))
			for k in 9:
				pts.append(SpireLayout.at(a0 + _turn * k * 41.25, RING_R, y + lerpf(4.6, 0.95, minf(k / 7.0, 1.0))))
			_route(pts, 24.0)
			var sec := _len / 24.0 + charge
			_announce("탑을 휘감는다! 다른 층으로 피해라!", Color(1.0, 0.75, 0.4), true)
			_put_mark("disc", [_floor, COIL_R, sec])
			_sound("warn_heavy", global_position, 3.0, 0.5)
			_next()
		1:
			if _arrived():
				_speed_to = 0.0
				_sound("boss_charge", global_position, 4.0, 0.9)
				_next()
		2:
			_jaw = 26.0
			rig.glow.emission_energy_multiplier = 2.2 + 5.0 * _t / charge
			if _t > charge:
				rig.glow.emission_energy_multiplier = 2.2
				_burst(_floor)
				_announce("지쳤다! 올라타서 봉인을 쳐라!", Color(0.6, 0.9, 1.0), false)
				_next()
		3:
			_calm = true
			_jaw = 16.0 + sin(_t * 5.0) * 7.0
			if _t > (4.2 if phase == 2 else 3.6):
				_rest()


func _burst(at: Vector3) -> void:
	tell("burst", [at])
	for f in BossDebris.targets(arena):
		var d: Vector3 = f.global_position - at
		if Vector2(d.x, d.z).length() < COIL_R and d.y > -2.0 and d.y < 5.2:
			BossDebris.hurt(f, self, 32, at + Vector3.UP, {"guard": "unblockable", "knockdown": true, "push": 9.0, "lift": 6.0})
	shake(1.0, at, 34.0)
	UltFx.use(null)
	for k in 2:
		UltFx.ring_wave(get_parent(), at + Vector3.UP * (0.1 + k * 1.4), SKY if k else ORANGE, 3.4, COIL_R, 2.4, 0.5 + k * 0.12)
	for k in 6:
		var a := SpireLayout.at(k * 60.0 + 20.0, 3.4, at.y + 1.5)
		UltFx.beam(get_parent(), a, SpireLayout.at(k * 60.0 + 20.0 + _rng.randf_range(-14, 14), COIL_R - 0.5, at.y + 0.3), SKY, 0.7, 0.35, true)
	Vfx.shock(get_parent(), at + Vector3.UP * 1.5, 13.0, 0.55, 0.04)
	Audio.play("bolt_strike", at + Vector3.UP, 5.0, 0.7)
	Audio.play("slam", at, 4.0, 0.7)


## 낙뢰: 날면서 사람 발밑에 번개를 잇달아 떨어뜨린다
func _a_bolts(delta: float) -> void:
	var n: int = [0, 5, 6, 8][phase]
	if _step == 0:
		_announce("번개가 떨어진다! 멈추지 마라!", Color(0.7, 0.88, 1.0), false)
		_sound("boss_roar", global_position, -2.0, 1.3)
		_zap_t = 0.3
		_next()
	_weave_on(9.0)
	_jaw = 26.0
	_zap_t -= delta
	if _zap_t <= 0.0 and _count < n:
		_count += 1
		_zap_t = 0.42 * float(tune[level].wind)
		for f in BossDebris.everyone(arena):
			var v: Vector3 = f.velocity
			var lead := Vector3(v.x, 0, v.z) * (0.35 if _count % 2 else 0.0)
			_zap(spire.floor_under(f.global_position + lead), 1.9, _wind(0.95))
	if _count >= n and _t > 0.3 + n * 0.45 + 0.8:
		_rest()


func _zap(at: Vector3, r: float, sec: float) -> void:
	tell("zap", [at, r, sec])
	BossMark.disc(get_parent(), at, r, sec, Color(0.35, 0.68, 1.0))
	_zaps.append([sec, at, r])


## 떨어질 번개들 (손님도 자기 화면에서 센다)
func _tick_zaps(delta: float) -> void:
	for z in _zaps.duplicate():
		z[0] -= delta
		if z[0] > 0.0:
			continue
		_zaps.erase(z)
		var at: Vector3 = z[1]
		UltFx.use(null)
		UltFx.beam(get_parent(), at + Vector3(Vfx.rand(-2, 2), 26.0, Vfx.rand(-2, 2)), at, SKY, 1.1, 0.3, true)
		UltFx.ring_wave(get_parent(), at, SKY, 0.4, z[2] * 1.2, 1.1, 0.3)
		SkillFx.flash_light(get_parent(), at + Vector3.UP, SKY, 4.0, 8.0, 0.25)
		Audio.play("bolt_strike", at + Vector3.UP, -2.0, Vfx.rand(0.95, 1.15))
		for f in BossDebris.targets(arena):
			var d: Vector3 = f.global_position - at
			if Vector2(d.x, d.z).length() < z[2] + 0.2 and d.y > -0.6 and d.y < 5.0:
				BossDebris.hurt(f, self, 14, at, {"react": "flinch", "guard": "unblockable", "push": 2.0})
				f._iframes = maxf(f._iframes, 1.1)   # 비틀거리는 동안 잇달아 맞지 않게


## 번개 구슬: 막는 순간을 맞추면 되돌아간다
func _a_orbs(_delta: float) -> void:
	var n: int = [0, 3, 4, 5][phase]
	match _step:
		0:
			var at := target.global_position
			_route([SpireLayout.at(SpireLayout.deg_of(at) + _weave * 24.0, 19.5, _sky_y(at.y + 4.5))], 17.0)
			_next()
		1:
			_gaze = target.global_position + Vector3.UP
			_jaw = 20.0
			if (_arrived() or _t > 1.7) and _t > _wind(0.8):
				_sound("boss_charge", rig.eye_at(), 0.0, 1.5)
				_next()
		2:
			_gaze = target.global_position + Vector3.UP
			_jaw = 36.0
			if _count < n and _t > 0.35 + _count * 0.42:
				_count += 1
				var way := (target.global_position + Vector3.UP - rig.eye_at()).normalized()
				BossSpark.launch(arena, self, rig.eye_at(), way.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)) + Vector3.UP * 0.15)
				_sound("orb_cast", rig.eye_at(), 3.0, 0.7)
			if _count >= n and _t > 0.35 + n * 0.42 + 0.7:
				_rest()


func _breath_glow() -> void:
	if _step <= 2:
		rig.glow.emission_energy_multiplier = 2.2 + 4.0 * clampf(_t / _wind(1.1), 0.0, 1.0)


## 번개 숨결: 바닥을 훑으며 쫓아온다. 기둥 뒤에 숨는다
func _a_breath(delta: float) -> void:
	match _step:
		0:
			_announce("숨을 들이마신다! 기둥 뒤에 숨어라!", Color(1.0, 0.75, 0.4), false)
			var at := target.global_position
			_route([SpireLayout.at(SpireLayout.deg_of(at) + _weave * 32.0, 18.0, _sky_y(at.y + 5.0))], 19.0)
			_next()
		1:
			_gaze = target.global_position
			if _arrived() or _t > 1.7:
				_lock_floor()
				var side := SpireLayout.at(SpireLayout.deg_of(_floor) + 90.0, 5.5) * (1.0 if _rng.randf() < 0.5 else -1.0)
				_beam_end = _floor + side
				_sound("boss_charge", rig.eye_at(), 2.0)
				_next()
		2:
			_gaze = _beam_end
			_jaw = 30.0
			_breath_glow()
			if _t > _wind(1.1):
				_beam.visible = true
				_beam_snd = Audio.loop_on(self, "boss_beam", 2.0, 0.05)
				_next()
		3:
			var aim := spire.floor_under(target.global_position)
			_beam_end = _beam_end.move_toward(aim, delta * (6.0 if phase == 2 else 7.0))
			_gaze = _beam_end
			_jaw = 42.0
			_beam_burn(delta)
			if _t > (2.8 if phase == 2 else 3.4):
				_rest()


## 몸을 뒤틀어 탄 사람을 떨친다
func _a_shake(_delta: float) -> void:
	_calm = _step == 0
	_weave_on(9.0)
	match _step:
		0:
			_jaw = 30.0
			if _t > _wind(1.0):
				_sound("boss_roar", global_position, 0.0, 1.4)
				_throw_list = riders()
				_calm = false
				_shake_off()
				_next()
		1:
			_shake_off()
			if _t > 0.6:
				_ride = 0.0
				_rest(0.8)


func _shake_off() -> void:
	for f in _throw_list:
		if not is_instance_valid(f) or _hit.has(f) or f.dead:
			continue
		_hit[f] = true
		var to := spire.perch(f.global_position)
		var out: Vector3 = to - f.global_position
		out.y = 0
		BossDebris.hurt(f, self, 12, global_position, {"react": "flinch", "guard": "unblockable"})
		if not f.dead:
			f.apply_throw(out.limit_length(9.0) + Vector3.UP * 8.0)


# ---------------- 올라탄 사람 ----------------

var _throw_list := []


func _near_body(p: Vector3) -> bool:
	for n in rig.parts:
		if (rig.parts[n] as Node3D).global_position.distance_to(p) < 2.6:
			return true
	return false


func _watch_riders(delta: float) -> void:
	var all := riders(true)
	if all.is_empty():
		_ride = maxf(_ride - delta * 1.5, 0.0)
		return
	if state == "idle":
		_ride += delta   # 함께 나는 동안만 센다
	if state == "idle" and _ride > (5.5 if phase == 2 else 4.5):
		_announce("이무기가 몸을 뒤튼다! 뛰어내려라!", Color(1.0, 0.7, 0.4), false)
		start("shake")


func start(what: String) -> void:
	super.start(what)
	_len = 0.0
	_s = 0.0


# ---------------- 맞기, 단계 ----------------

func _pair() -> Array:
	return ["neck", "waist"] if phase == 1 else ["back_a", "back_b"]


func _break_seal(s: BossSeal) -> void:
	tell("seal", [s.id])
	_seal_gone(s)
	if _pair().any(func(k): return not seals[k].broken):
		_announce("%s 봉인 파괴! 하나 남았다" % s.label, ORANGE, true)
		add_poise(45.0)
		if state != "down":
			_stop_attack()
			_len = 0.0
			_go("flinch")
	else:
		_next_phase()


func _next_phase() -> void:
	if _changing or phase >= 3:
		return
	_changing = true
	for k in _pair():
		if not seals[k].broken:
			seals[k].shatter()
			tell("crack", [k])
	_fall_down(float(TUNE[level].down), "이무기가 떨어졌다! 이마의 여의주를 쳐라!")
	_after = _rise_next


func _rise_next() -> void:
	phase += 1
	_changing = false
	tell("phase", [phase])
	phase_changed.emit(phase)
	_go("rise")


# ---------------- 떨어짐, 날아오름, 죽음 ----------------

## 가까운 층에 길게 떨어져 눕는다
func _down() -> void:
	if _step == 0:
		if _len == 0.0 or _count == 0:
			_count = 1
			_lie_route()
		_jaw = 30.0
		if _arrived() or _t > 3.2:
			_step = 1
			_t = 0.0
			_speed = 0.0
			_speed_to = 0.0
			_impact(rig.at("head", Vector3(0, -0.6, 1.0)), 0.1, 0, true)
		return
	_calm = true
	_jaw = 14.0 + sin(_t * 3.0) * 6.0
	if _t > _down_len - 0.7:
		_jaw = 14.0 + sin(_t * 45.0) * 10.0
	if _t > _down_len:
		_calm = false
		var f := _after
		_after = Callable()
		if f.is_valid():
			f.call()
		else:
			_go("rise")


func _lie_route() -> void:
	var near := target.global_position if is_instance_valid(target) else global_position
	var t := spire.tier_of(near)
	var y: float = SpireLayout.TIERS[t]
	var deg := SpireLayout.deg_of(near)
	var best := _lie_side(t, deg, 1.0)
	var end := SpireLayout.near_deck(t, deg - best * 22.0, 14.0)
	var pts := [SpireLayout.at(end - best * 185.0, 14.5, y + 5.5)]
	for k in 8:
		pts.append(SpireLayout.at(end - best * (7 - k) * 23.0, LIE_R, y + (0.98 if k > 0 else 1.9)))
	_route(pts, 25.0)


func _rise() -> void:
	match _step:
		0:
			_slip_out()
			_speed_to = 15.0
			_step = 1
		1:
			if _arrived() or _t > 2.6:
				_step = 2
				_len = 0.0
				tell("roar")
				_roar()
		2:
			if _len <= 0.0 or _arrived():
				_weave_on(9.0)
			if _t > 3.6:
				_rest(0.5)


func _roar() -> void:
	Audio.play("boss_roar", global_position, 5.0, 1.1)
	shake(0.8, global_position, 60.0)
	UltFx.use(null)
	Vfx.shock(get_parent(), global_position, 9.0, 0.6, 0.03)
	for k in 3:
		UltFx.beam(get_parent(), global_position + Vector3(Vfx.rand(-9, 9), 30.0, Vfx.rand(-9, 9)), global_position, SKY, 0.9, 0.4, true)


## 봉인이 모두 풀렸다: 몸은 마디마다 흩어져 떨어지고, 여의주만 빛이 되어 하늘로 오른다
func _crumble(delta: float) -> void:
	if _step == 0:
		_step = 1
		for n in rig.parts:
			var p: BossRig.Part = rig.parts[n]
			p.collision_layer = 0
			var out := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
			var under := spire.floor_under(p.global_position + Vector3.UP * 0.7)
			var y := under.y + 0.6 if Vector2(under.x - p.global_position.x, under.z - p.global_position.z).length() < 0.6 else spire.level - 6.0
			_dead_parts.append({"n": p, "v": out * 1.6 + Vector3.UP * _rng.randf_range(0.5, 3.0), "y": y,
					"w": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))})
		var at: Vector3 = seals.heart.center()
		UltFx.use(null)
		UltFx.ring_wave(get_parent(), at, Color(1.0, 0.86, 0.5), 0.8, 15.0, 3.0, 1.1)
		UltFx.beam(get_parent(), at, at + Vector3.UP * 60.0, Color(1.0, 0.84, 0.46), 2.2, 2.4)
		SkillFx.flash_light(get_parent(), at, Color(1.0, 0.8, 0.4), 7.0, 16.0, 1.4)
	for d in _dead_parts:
		var p: Node3D = d.n
		if p.global_position.y <= d.y and d.v.y <= 0.0:
			if d.v != Vector3.ZERO:
				d.v = Vector3.ZERO
				if _rng.randf() < 0.5:
					Audio.play("pillar_break", p.global_position, -6.0, Vfx.rand(0.8, 1.1))
			continue
		d.v.y -= 15.0 * delta
		p.global_position += d.v * delta
		p.rotate(Vector3.RIGHT, d.w.x * delta)
		p.rotate(Vector3.BACK, d.w.z * delta)
	rig.glow.emission_energy_multiplier = maxf(rig.glow.emission_energy_multiplier - delta * 1.2, 0.0)


## 바닥을 들이받았다
func _impact(at: Vector3, r: float, dmg: int, big: bool) -> void:
	tell("impact", [at, r, dmg, big])
	if dmg > 0:
		for f in BossDebris.targets(arena):
			if _hit.has(f):
				continue
			var d: Vector3 = f.global_position - at
			if Vector2(d.x, d.z).length() < r + 0.25 and d.y < 2.6 and d.y > -1.0:
				_hit[f] = true
				_parry_check(BossDebris.hurt(f, self, dmg, at, {"push": 8.0, "lift": 6.0, "knockdown": big}))
	shake(0.9, at, 30.0)
	UltFx.use(null)
	UltFx.crack(get_parent(), at, Color(1.0, 0.5, 0.16), 3.6, 3.0)
	UltFx.ring_wave(get_parent(), at, ORANGE, 0.6, 4.4, 1.5, 0.4)
	UltFx._throw_rocks(get_parent(), at, 16, 8.0, 0.3)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, at, Color(0.84, 0.80, 0.80), 4.4, 10)
	s.play(get_parent(), at.y, false, 1)
	Vfx.shock(get_parent(), at + Vector3.UP * 0.6, 5.0, 0.4, 0.035)
	Audio.play("slam", at, 4.0, 0.7)


# ---------------- 함께 하는 보스전 ----------------

func _play_own(what: String, a: Array) -> void:
	match what:
		"impact":
			_impact(a[0], a[1], a[2], a[3])
		"burst":
			_burst(a[0])
		"zap":
			_zap(a[0], a[1], a[2])
		"spark":
			BossSpark.launch(arena, self, a[0], a[1])
		"roar":
			_roar()


func _flags() -> int:
	return int(_beam.visible) | int(_calm) << 1 | int(_changing) << 2


func _take_flags(f: int) -> void:
	_beam.visible = f & 1 != 0
	_calm = f & 2 != 0
	_changing = f & 4 != 0
