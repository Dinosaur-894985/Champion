class_name Colossus
extends Node3D
## 묶인 거상: 키 약 8m 의 보스. 사람 상대 AI(Duelist)와 싸우는 법이 아예 다르다.
##  - 막기 방향을 읽는 대신, 바닥 표시를 보고 뛰고 숙이고 숨고 끌어들인다
##  - 갑옷은 거의 안 다친다. 빛나는 결속 봉인(BossSeal)을 노려야 한다
##  - 내리친 주먹은 땅에 박힌다: 그 팔을 타고 올라갈 수 있다. 오래 타고 있으면 몸을 흔들어 떨친다
##  - 기물(AltarProp)을 부수며 싸운다. 돌진을 탑으로 끌어들이면 탑에 깔려 기절한다
## 단계: 1 발목 봉인 둘 → 무릎 꿇음 → 2 손목 봉인 둘 + 목덜미 → 쓰러짐 → 3 심장이 드러난 채 날뛰고 바깥 바닥이 무너진다
## 움직임은 전부 '목표 자세'로 정하고 부드럽게 따라간다 (ColossusRig).

signal hp_changed(hp: int, max_hp: int)
signal phase_changed(phase: int)
signal announce(text: String, color: Color, big: bool)
signal downed(seconds: float)
signal seal_broken(seal: BossSeal)
signal died
signal dealt(amount: int)       # 이 컴퓨터의 사람이 거상에게 준 피해
signal aimed(who: Node3D)        # 노리는 사람이 바뀌었다 (함께 하는 보스전)

const NAME := "묶인 거상"
const ORANGE := Color(1.0, 0.62, 0.25)
const TUNE := {
	"easy": {"hp": 2000, "damage": 0.38, "wind": 1.25, "gap": 1.7, "down": 11.0},
	"normal": {"hp": 2700, "damage": 0.56, "wind": 1.0, "gap": 1.1, "down": 9.0},
	"hard": {"hp": 3200, "damage": 0.8, "wind": 0.84, "gap": 0.65, "down": 7.5},
}
## 함께 싸우는 사람 수에 맞춘 값. hp: 체력, damage: 아픈 정도, poise: 휘청임이 쌓이는 빠르기, gap: 공격 사이 쉬는 시간.
## 거상은 한 번에 한 사람을 노리므로 사람이 많을수록 저마다 편해진다 → 체력만이 아니라 더 바쁘고 아프게.
## 몇 명이든 걸리는 시간과 한 사람이 쓰러지는 횟수가 비슷하도록 봇으로 재서 맞췄다 (tests/boss_sim.gd people=)
const PARTY := {
	1: {"hp": 1.0, "damage": 1.0, "poise": 1.0, "gap": 1.0},
	2: {"hp": 1.8, "damage": 1.05, "poise": 0.7, "gap": 0.85},
	3: {"hp": 2.6, "damage": 1.1, "poise": 0.55, "gap": 0.74},
	4: {"hp": 3.6, "damage": 1.2, "poise": 0.45, "gap": 0.65},
}
const NET_STATES := ["bound", "idle", "attack", "flinch", "down", "rise", "dead"]
const NET_ATTACKS := ["", "slam", "sweep_low", "sweep_high", "stomp", "throw", "beam", "charge", "quake", "shake"]
const POSE_KEYS := ["hip", "hr", "cr", "hd", "l", "r", "fl", "fr"]
const SEAL_SHARE := 0.13         # 봉인 하나의 체력 (전체의 몇 배)
const GATES := {1: 0.70, 2: 0.36, 3: 0.0}   # 이 단계에서 체력이 여기까지 깎이면 다음 단계로
const ARMOR := 0.16              # 갑옷에 맞았을 때 피해 배율
const ULT_BONUS := 1.8           # 필살기는 약점에 더 깊이 박힌다 (한 사람용 피해라 거상에겐 약하다)
const POISE := 100.0
const SLAM_R := 2.5
const LIMIT := 16.5              # 가운데에서 이만큼 안에서만 돌아다닌다
const SEALS := [
	{"id": "ankle_l", "label": "왼쪽 발목", "part": "shin_l", "at": Vector3(0.50, -1.12, 0.40), "yaw": 50.0, "mult": 1.0},
	{"id": "ankle_r", "label": "오른쪽 발목", "part": "shin_r", "at": Vector3(-0.50, -1.12, 0.40), "yaw": -50.0, "mult": 1.0},
	{"id": "wrist_l", "label": "왼쪽 손목", "part": "fore_l", "at": Vector3(0.66, -1.62, 0.1), "yaw": 90.0, "mult": 1.0},
	{"id": "wrist_r", "label": "오른쪽 손목", "part": "fore_r", "at": Vector3(-0.66, -1.62, 0.1), "yaw": -90.0, "mult": 1.0},
	{"id": "nape", "label": "목덜미", "part": "torso", "at": Vector3(0, 2.42, -0.86), "yaw": 180.0, "tilt": -35.0, "mult": 1.7},
	{"id": "heart", "label": "심장", "part": "torso", "at": Vector3(0, 1.72, 0.86), "mult": 1.4, "radius": 0.85},
]

# 큰 동작들의 자세 (오른손 기준, 왼손은 뒤집는다)
const P_SLAM_UP := {"hip": Vector3(0, 0.35, -0.4), "hr": Vector3(-4, 6, 0), "cr": Vector3(-24, 16, 0), "hd": Vector3(14, 0, 0), "r": Vector3(-1.7, 9.0, -0.7), "l": Vector3(2.7, 3.2, 1.9)}
const P_SLAM := {"hip": Vector3(0, -1.75, 0.7), "hr": Vector3(12, 0, 0), "cr": Vector3(56, 6, 0), "hd": Vector3(-44, 0, 0), "l": Vector3(2.7, 1.9, -0.6)}
const P_BOTH_UP := {"hip": Vector3(0, 0.5, -0.5), "hr": Vector3(-4, 0, 0), "cr": Vector3(-26, 0, 0), "hd": Vector3(8, 0, 0), "r": Vector3(-1.2, 9.2, -0.4), "l": Vector3(1.2, 9.2, -0.4)}
const P_BOTH := {"hip": Vector3(0, -1.4, 0.7), "hr": Vector3(12, 0, 0), "cr": Vector3(46, 0, 0), "hd": Vector3(-34, 0, 0), "r": Vector3(-1.3, 1.0, 3.6), "l": Vector3(1.3, 1.0, 3.6)}
const P_STOMP_UP := {"hip": Vector3(0.45, 0.5, -0.2), "hr": Vector3(-6, 0, -5), "cr": Vector3(-8, -10, 0), "hd": Vector3(16, 0, 0), "r": Vector3(-3.0, 4.0, 0.2), "l": Vector3(3.1, 3.4, 0.9)}
const P_STOMP := {"hip": Vector3(-0.2, -0.75, 0.35), "hr": Vector3(8, 0, 3), "cr": Vector3(20, 6, 0), "hd": Vector3(-14, 0, 0), "r": Vector3(-3.1, 2.2, -0.4), "l": Vector3(3.0, 2.2, 0.6)}
const P_GRAB := {"hip": Vector3(-0.2, -1.4, 0.2), "hr": Vector3(8, -14, 0), "cr": Vector3(40, -22, 0), "hd": Vector3(-26, 20, 0), "r": Vector3(-2.7, 1.25, 1.7), "l": Vector3(2.5, 2.6, 0.2)}
const P_THROW_UP := {"hip": Vector3(-0.2, 0.35, -0.5), "hr": Vector3(-4, -12, 0), "cr": Vector3(-20, -26, 0), "hd": Vector3(12, 26, 0), "r": Vector3(-2.2, 8.4, -1.4), "l": Vector3(2.4, 4.6, 2.4)}
const P_THROW := {"hip": Vector3(0.1, -0.5, 0.7), "hr": Vector3(6, 12, 0), "cr": Vector3(30, 26, 0), "hd": Vector3(-18, -20, 0), "r": Vector3(-0.7, 4.4, 4.4), "l": Vector3(2.6, 2.2, -1.0)}
const P_BEAM := {"hip": Vector3(0, -0.7, 0.2), "hr": Vector3(4, 0, 0), "cr": Vector3(20, 0, 0), "hd": Vector3(0, 0, 0), "r": Vector3(-2.9, 1.7, 1.6), "l": Vector3(2.9, 1.7, 1.6)}
const P_CHARGE_UP := {"hip": Vector3(0, -0.9, -0.7), "hr": Vector3(12, 0, 0), "cr": Vector3(24, 0, 0), "hd": Vector3(-24, 0, 0), "r": Vector3(-2.9, 1.9, -0.9), "l": Vector3(2.9, 1.9, -0.9)}
const P_CHARGE := {"hip": Vector3(0, -0.8, 0.6), "hr": Vector3(18, 0, 0), "cr": Vector3(34, 0, 0), "hd": Vector3(-34, 0, 0), "r": Vector3(-2.2, 3.0, 2.7), "l": Vector3(2.2, 3.0, 2.7)}
const P_ROAR := {"hip": Vector3(0, 0.4, 0.1), "hr": Vector3(-4, 0, 0), "cr": Vector3(-20, 0, 0), "hd": Vector3(-26, 0, 0), "r": Vector3(-3.9, 4.2, 0.9), "l": Vector3(3.9, 4.2, 0.9)}
const P_KNEEL := {"hip": Vector3(0, -2.35, -0.2), "hr": Vector3(10, 0, 0), "cr": Vector3(46, 0, 0), "hd": Vector3(6, 0, 0), "r": Vector3(-2.1, 0.95, 2.7), "l": Vector3(2.1, 0.95, 2.7),
	"fl": Vector3(1.05, 0.6, -1.5), "fr": Vector3(-1.05, 0.6, -1.5)}
const P_BOUND := {"hip": Vector3(0, -2.2, -0.2), "hr": Vector3(12, 0, 0), "cr": Vector3(40, 0, 0), "hd": Vector3(26, 0, 0), "r": Vector3(-2.4, 0.95, 2.4), "l": Vector3(2.4, 0.95, 2.4),
	"fl": Vector3(1.05, 0.6, -1.5), "fr": Vector3(-1.05, 0.6, -1.5)}

var arena: Arena
var target: Node3D
var level := "normal"
var weapon := "hammer"           # 맞았을 때 나는 소리가 묵직하게
var damage_mult := 1.0
var max_hp := 2800
var hp := 2800
var phase := 1
var active := false
var dead := false
var poise := 0.0                 # 다 차면 휘청이며 무릎 꿇는다
var state := "bound"             # bound, idle, attack, down, rise, dead
var attack := ""
var rig := ColossusRig.new()
var seals := {}
var party := 1                   # 함께 싸우는 사람 수
var net: BossNet                 # 함께 하는 보스전이면 화면을 맞추는 것 (혼자면 null)
var puppet := false              # 방장이 보낸 대로만 움직인다 (손님 화면)
var replaying := false           # 방장이 한 일을 그대로 옮기는 중
var stats := {"seals": 0, "topples": 0, "lured": 0}

var _t := 0.0                    # 지금 상태에 머문 시간
var _step := 0                   # 공격의 몇 번째 마디
var _side := "r"
var _gap := 1.2
var _last := ""
var _cd := {}
var _want := {}
var _rate := 6.0
var _aim := Vector3.ZERO
var _vel := Vector3.ZERO
var _feet := [{}, {}]
var _hit := {}                   # 이번 휘두르기에 이미 맞은 사람
var _mark: BossMark
var _down_len := 9.0
var _after := Callable()
var _ride := 0.0
var _regrow_t := 20.0
var _hit_frame := {}
var _quake_t := 0.0
var _ankle_back := -1.0
var _boulder: MeshInstance3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _beam_end := Vector3.ZERO
var _beam_tick := 0.0
var _beam_heat := {}
var _beam_snd: AudioStreamPlayer3D
var _sweep_a := 0.0
var _breath := 0.0
var _rng := RandomNumberGenerator.new()
var _dead_parts := []
var _solid := {}


func setup(a: Arena, who: Node3D, difficulty: String, people := 1) -> void:
	arena = a
	target = who
	level = difficulty if TUNE.has(difficulty) else "normal"
	party = clampi(people, 1, 4)
	max_hp = int(TUNE[level].hp * float(PARTY[party].hp))
	hp = max_hp
	damage_mult = float(TUNE[level].damage) * float(PARTY[party].damage)


func _ready() -> void:
	_rng.randomize()
	add_child(rig)
	rig.setup(self)
	for d in SEALS:
		var s := BossSeal.new()
		add_child(s)
		s.setup(self, rig, d)
		s.top_level = true
		if d.id != "nape" and d.id != "heart":
			s.restore(int(max_hp * SEAL_SHARE))
		seals[d.id] = s
	for i in 2:
		_feet[i] = {"at": Vector3.ZERO, "from": Vector3.ZERO, "to": Vector3.ZERO, "k": 1.0, "len": 0.5}
	_plant_feet()
	_want = P_BOUND
	rig.apply(ColossusRig.mix(rig.pose, P_BOUND, 1.0))
	_boulder = ColossusLayout.put(self, "boulder", arena._mats, Transform3D.IDENTITY, false)
	_boulder.visible = false
	_boulder.top_level = true
	_make_beam()


func _make_beam() -> void:
	_beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.11
	c.bottom_radius = 0.17
	c.height = 1.0
	c.radial_segments = 10
	c.rings = 1
	_beam.mesh = c
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = Color(1.0, 0.93, 0.74)
	_beam_mat.emission_enabled = true
	_beam_mat.emission = Color(1.0, 0.80, 0.45)
	_beam_mat.emission_energy_multiplier = 1.6
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 하얀 심지 둘레의 뜨거운 빛 (겹쳐 더하는 색, 두 겹)
	for l in [[2.0, 0.75], [3.4, 0.35]]:
		var halo := MeshInstance3D.new()
		halo.mesh = c
		halo.scale = Vector3(l[0], 1.0, l[0])
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.albedo_color = Color(1.0, 0.36, 0.08, l[1])
		halo.material_override = hm
		_beam.add_child(halo)
	_beam.visible = false
	_beam.top_level = true
	add_child(_beam)


# ---------------- 바깥에서 부르는 것 ----------------

## 사슬을 끊고 일어난다 (싸움 시작)
func awaken() -> void:
	if puppet:
		return
	_announce("거상이 사슬을 끊는다!", ORANGE, false)
	_go("rise")


## 지금 때릴 수 있는 약점들
func open_seals() -> Array:
	return seals.values().filter(func(s): return s.open)


## p 에서 노리기 좋은 약점 (화면 가운데에 가까운 쪽)
func best_seal(eye: Vector3, look: Vector3) -> BossSeal:
	var best: BossSeal = null
	var best_s := -INF
	for s in open_seals():
		var to: Vector3 = s.center() - eye
		var v := look.dot(to.normalized()) * 4.0 - to.length() * 0.12
		if v > best_s:
			best_s = v
			best = s
	return best


# ---------------- 함께 하는 보스전 ----------------

## 방장: 거상이 한 일을 손님들에게 알린다. 손님은 play_net 으로 같은 때에 똑같이 한다
func tell(what: String, args := []) -> void:
	if net and not puppet and not dead:
		net.tell(what, args)


func _announce(text: String, color: Color, big: bool) -> void:
	announce.emit(text, color, big)
	tell("say", [text, color, big])


func _sound(snd: String, at: Vector3, vol := 0.0, pitch := 1.0) -> void:
	Audio.play(snd, at, vol, pitch)
	tell("snd", [snd, at, vol, pitch])


## 바닥 표시. kind: disc(자리, 반지름, 초) / sector(자리, 방향, 반지름, 반각, 초, 색, 안쪽) / line(자리, 방향, 길이, 폭, 초)
func _put_mark(kind: String, a: Array) -> void:
	_mark = _make_mark(kind, a)
	tell("mark", [kind, a])


func _make_mark(kind: String, a: Array) -> BossMark:
	match kind:
		"disc":
			return BossMark.disc(get_parent(), a[0], a[1], a[2])
		"sector":
			return BossMark.sector(get_parent(), a[0], a[1], a[2], a[3], a[4], a[5], a[6])
	return BossMark.line(get_parent(), a[0], a[1], a[2], a[3], a[4])


## 손님: 방장의 거상이 한 일 하나를 옮긴다 (BossNet 이 자세와 같은 때에 부른다)
func play_net(what: String, a: Array) -> void:
	if dead:
		return
	replaying = true
	match what:
		"say":
			announce.emit(a[0], a[1], a[2])
		"snd":
			Audio.play(a[0], a[1], a[2], a[3])
		"start":
			_hit = {}
			_beam_heat = {}
		"mark":
			_mark = _make_mark(a[0], a[1])
		"calm":
			if is_instance_valid(_mark):
				_mark.cancel()
		"impact":
			_impact(a[0], a[1], a[2], a[3])
		"foot":
			_foot_down(a[0], a[1])
		"smash":
			arena.props[a[0]].smash(a[1], self)
			shake(0.5, arena.props[a[0]].global_position)
		"regrow":
			arena.props[a[0]].regrow()
		"fling":
			arena.props[a[0]].fling_rubble(self, Vector3.ZERO)
		"toss":
			BossDebris.toss(arena, self, a[0], a[1], a[2], a[3], a[4], a[5], a[6])
		"wave":
			BossDebris.wave(arena, self, a[0], a[1], a[2], a[3])
		"rock":
			BossBoulder.launch(arena, self, a[0], a[1], a[2], a[3])
		"roar":
			_roar()
		"seal":
			_seal_gone(seals[a[0]])
		"crack":
			seals[a[0]].shatter()
		"down":
			downed.emit(a[0])
			Audio.play("boss_roar", global_position + Vector3.UP * 5.0, -2.0, 1.25)
		"phase":
			phase = a[0]
			phase_changed.emit(phase)
		"party":
			set_party(a[0])
		"pick":
			net.pickup.emit(a[0], a[1])
		"die":
			_die()
	replaying = false


## 방장: 지금 모습 한 장. 자세까지 그대로 보내므로 손님 화면의 거상은 방장 것과 똑같이 움직인다
func net_state() -> Array:
	var pose := PackedFloat32Array()
	for k in POSE_KEYS:
		var v: Vector3 = rig.pose[k]
		pose.append_array([v.x, v.y, v.z])
	var flags := 0
	var bits := [_beam.visible, _boulder.visible, _changing, _solid.get("arm_l", false), _solid.get("arm_r", false), _solid.get("leg_l", true), _solid.get("leg_r", true), _side == "l"]
	for i in bits.size():
		if bits[i]:
			flags |= 1 << i
	var life := PackedInt32Array()
	for k in seals:
		life.append(-1 if seals[k].broken else seals[k].hp)
	return [global_position, rotation.y, NET_STATES.find(state), NET_ATTACKS.find(attack), _step, _t, flags, hp, poise,
			_beam_end, _sweep_a, target.seat if target is Fighter else -1, life, pose]


## 손님: 두 장 사이 k 만큼의 모습으로 (a, b 는 net_state)
func _take_net(a: Array, b: Array, k: float) -> void:
	global_position = (a[0] as Vector3).lerp(b[0], k)
	rotation.y = lerp_angle(a[1], b[1], k)
	var was_state := state
	state = NET_STATES[clampi(a[2], 0, NET_STATES.size() - 1)]
	attack = NET_ATTACKS[clampi(a[3], 0, NET_ATTACKS.size() - 1)]
	if state == "dead":
		state = was_state   # 무너지는 것은 "die" 를 받고 스스로 한다
	_step = a[4]
	_t = lerpf(a[5], b[5], k) if a[4] == b[4] and b[5] >= a[5] else float(a[5])
	var f: int = a[6]
	_beam.visible = f & 1 != 0
	_boulder.visible = f & 2 != 0
	_changing = f & 4 != 0
	for i in 4:
		_limb(["arm_l", "arm_r", "leg_l", "leg_r"][i], f & (8 << i) != 0)
	_side = "l" if f & 128 else "r"
	if hp != a[7]:
		hp = a[7]
		hp_changed.emit(hp, max_hp)
	poise = a[8]
	_beam_end = (a[9] as Vector3).lerp(b[9], k)
	_sweep_a = lerpf(a[10], b[10], k) if a[4] == b[4] and a[3] == b[3] else float(a[10])
	if net:
		var who := net.link.body_at(a[11])
		if who and who != target:
			target = who
			aimed.emit(who)
	var i := 0
	for key in seals:
		var s: BossSeal = seals[key]
		var left: int = a[12][i]
		i += 1
		if left >= 0 and s.broken:
			s.restore(int(max_hp * SEAL_SHARE * 0.6))
		if left >= 0:
			s.hp = left
	var pa: PackedFloat32Array = a[13]
	var pb: PackedFloat32Array = b[13]
	var pose := {}
	for n in POSE_KEYS.size():
		var o := n * 3
		pose[POSE_KEYS[n]] = Vector3(pa[o], pa[o + 1], pa[o + 2]).lerp(Vector3(pb[o], pb[o + 1], pb[o + 2]), k)
	rig.apply(pose)


## 손님 화면의 한 틀: 받은 모습을 그리고, 휘두르는 것이 내 몸에 닿았는지는 내 화면에서 본다
func _follow_net(delta: float) -> void:
	if dead:
		_t += delta
		_crumble(delta)
		return
	var was_a := _sweep_a
	var was_step := _step
	_carry_before()
	net.advance()
	_carry_after()
	if state == "attack":
		match attack:
			"sweep_low", "sweep_high":
				var from := was_a if was_step == 1 else 118.0
				if (_step == 1 or was_step == 1) and from > _sweep_a:
					_sweep_hit(-1.0 if _side == "r" else 1.0, from, _sweep_a, attack == "sweep_low")
			"charge":
				if _step == 1:
					_charge_hit()
			"beam":
				_beam_glow()
				if _beam.visible:
					_beam_burn(delta)
			"throw":
				_hold_boulder()
			"shake":
				if _step == 1 and _t > 0.14:
					_shake_off()
	if _beam.visible != is_instance_valid(_beam_snd):
		if _beam.visible:
			_beam_snd = Audio.loop_on(self, "boss_beam", 2.0, 0.05)
		else:
			_beam_snd.queue_free()
			_beam_snd = null
			rig.glow.emission_energy_multiplier = 2.2
	_open_right_seals()
	for s in seals.values():
		s.follow()


## 방장: 손님이 약점이나 갑옷을 때렸다. 피해는 때린 쪽이 셈한 값
func net_hit(id: String, amount: int, heavy: bool) -> void:
	if dead or state == "bound":
		return
	if id == "":
		_lose(amount)
		return
	var s: BossSeal = seals.get(id)
	if s and s.open:
		s.flash()
		_wound(s, amount, heavy)


## 사람이 나갔다: 남은 사람 수에 맞게 체력을 같은 비율로 줄인다
func set_party(n: int) -> void:
	n = clampi(n, 1, 4)
	tell("party", [n])
	var k := float(PARTY[n].hp) / float(PARTY[party].hp)
	party = n
	max_hp = int(TUNE[level].hp * float(PARTY[n].hp))
	damage_mult = float(TUNE[level].damage) * float(PARTY[n].damage)
	hp = clampi(roundi(hp * k), 1, max_hp)
	for s in seals.values():
		s.max_hp = roundi(s.max_hp * k)
		s.hp = roundi(s.hp * k)
	hp_changed.emit(hp, max_hp)


## 노릴 사람을 고른다: 가까울수록, 한동안 안 노린 사람일수록. 혼자면 늘 그 사람
func _pick_target() -> void:
	if puppet or arena.fighters.size() <= 1:
		return
	var folk := BossDebris.everyone(arena)
	if folk.is_empty():
		return
	var w := []
	var total := 0.0
	for f in folk:
		var v := 1.0 / (6.0 + _flat_to(f.global_position).length())
		if f == target:
			v *= 0.35
		w.append(v)
		total += v
	var r := _rng.randf() * total
	for i in folk.size():
		r -= w[i]
		if r <= 0.0 or i == folk.size() - 1:
			if folk[i] != target:
				target = folk[i]
				aimed.emit(target)
			return


# ---------------- 맞기 ----------------

func seal_hit(s: BossSeal, info: Dictionary, dir: Vector3, attacker: Node3D) -> String:
	if dead or state == "bound" or _twice(info, attacker):
		return "none"
	if attacker and attacker.get("net_puppet") == true:
		return "hit"   # 친구의 공격은 친구 컴퓨터가 셈해서 보낸다
	var dmg := float(info.get("damage", 5)) * s.mult
	if s.skills.is_marked():
		dmg *= s.skills.consume_mark()
		SkillVfx.mark_burst(get_parent(), s.center())
		Audio.play("mark_burst", s.center())
	if info.has("knockdown"):
		dmg *= ULT_BONUS
	var heavy: bool = info.get("react", "") == "stagger"
	s.flash()
	var out := s.face()
	Fx.sparks(get_parent(), s.center() + out * 0.3, out, 26 if heavy else 16, Color(1.0, 0.72, 0.35))
	Fx.impact(get_parent(), s.center() + out * 0.3, out + Vector3.UP * 0.4, Color(1.0, 0.60, 0.25), 16 if heavy else 9)
	Audio.play("hit_hammer" if heavy else "pillar_crack", s.center(), 0.0, 1.25)
	var amount := maxi(1, roundi(dmg))
	DamageNumber.spawn(s, s.center() + out * 0.5 + Vector3.UP * 0.4, amount, heavy)
	dealt.emit(amount)
	if puppet:
		net.send_hit(s.id, amount, heavy)
	else:
		_wound(s, amount, heavy)
	return "hit"


func _wound(s: BossSeal, amount: int, _heavy: bool) -> void:
	_lose(amount)
	if s.max_hp > 0 and not dead and not s.broken:
		s.hp = maxi(s.hp - amount, 0)
		if s.hp <= 0 and state != "rise":
			_break_seal(s)


func part_hit(p: ColossusRig.Part, info: Dictionary, dir: Vector3, attacker: Node3D) -> String:
	if dead or state == "bound":
		return "none"
	if attacker and attacker.get("net_puppet") == true:
		return "hit"
	# 봉인 바로 옆 갑옷을 때렸으면 봉인에 맞은 것으로 친다 (작은 약점에 너무 깐깐하지 않게)
	# 화살·총알·구슬은 날아온 줄이 봉인을 스치면 맞은 것으로 친다
	if attacker:
		var near: BossSeal = null
		var shot: bool = info.get("projectile", false)
		var best := 1.0 if shot else 3.3
		var eye := attacker.global_position + Vector3.UP * 1.4
		var way: Vector3 = -attacker.camera.global_basis.z if shot and attacker is Player else dir
		for s in open_seals():
			var d: float = UltKit.seg_dist(s.center(), eye, eye + way.normalized() * 60.0) if shot else s.center().distance_to(eye)
			if d < best:
				best = d
				near = s
		if near:
			return seal_hit(near, info, dir, attacker)
	if _twice(info, attacker):
		return "none"
	var amount := maxi(1, roundi(float(info.get("damage", 5)) * ARMOR))
	var at := p.global_position
	if attacker:
		at = attacker.global_position + Vector3.UP * 1.4 + dir * 1.4
	Fx.sparks(get_parent(), at, -dir, 8, Color(0.9, 0.9, 1.0))
	Audio.play("clash_hammer", at, -6.0, 0.8)
	DamageNumber.spawn(self, at + Vector3.UP * 0.4, amount, false)
	dealt.emit(amount)
	if puppet:
		net.send_hit("", amount, false)
	else:
		_lose(amount)
	return "hit"


## 한 번 휘두르기가 조각 여럿에 닿아도 한 번만 친다
func _twice(info: Dictionary, attacker: Node3D) -> bool:
	var key := "%d/%s" % [attacker.get_instance_id() if attacker else 0, info.get("projectile", false)]
	var now := Engine.get_physics_frames()
	if int(_hit_frame.get(key, -10)) == now:
		return true
	_hit_frame[key] = now
	return false


func _lose(amount: int) -> void:
	var gate := int(max_hp * float(GATES[phase]))
	hp = maxi(hp - amount, gate)
	hp_changed.emit(hp, max_hp)
	if hp <= gate and state not in ["rise", "dead"] and not _changing:
		if phase == 3:
			_die()
		else:
			_next_phase()


## 휘청임이 쌓인다. 다 차면 무릎 꿇는다
func add_poise(v: float) -> void:
	if dead or state in ["down", "rise", "bound"]:
		return
	if puppet:
		net.send_poise(v)
		return
	poise = minf(poise + v * float(PARTY[party].poise), POISE)
	if poise >= POISE:
		stats.topples += 1
		_fall_down(float(TUNE[level].down) * 0.65, "거상이 휘청인다! 심장을 노려라!")


var _changing := false

func _seal_gone(s: BossSeal) -> void:
	s.shatter()
	stats.seals += 1
	seal_broken.emit(s)
	shake(0.9, s.center())
	Fx.hitstop(self, 0.09)


## 되돌려 보낸 바위에 맞았다
func rock_back() -> void:
	announce.emit("바위를 되돌려 맞혔다!", Color(0.6, 0.9, 1.0), true)
	var amount := roundi(max_hp * 0.025)
	dealt.emit(amount)
	if puppet:
		net.send_hit("", amount, true)
	else:
		_lose(amount)
	add_poise(60.0)


func _break_seal(s: BossSeal) -> void:
	tell("seal", [s.id])
	_seal_gone(s)
	if phase == 3:
		_ankle_back = 13.0
		_fall_down(float(TUNE[level].down) * 0.6, "발목이 부서졌다! 심장을 노려라!")
		return
	var pair := "ankle" if phase == 1 else "wrist"
	var left: bool = not seals[pair + "_l"].broken or not seals[pair + "_r"].broken
	if left:
		_announce("%s 봉인 파괴! 하나 남았다" % s.label, ORANGE, true)
		add_poise(45.0)
		if state != "down":
			_go("flinch")
	else:
		_next_phase()


func _next_phase() -> void:
	if _changing or phase >= 3:
		return
	_changing = true
	var pair := "ankle" if phase == 1 else "wrist"
	for k in ["_l", "_r"]:
		if not seals[pair + k].broken:
			seals[pair + k].shatter()
			tell("crack", [pair + k])
	_fall_down(float(TUNE[level].down), "거상이 무릎 꿇었다! 심장을 쳐라!" if phase == 1 else "거상이 쓰러졌다! 심장과 목덜미를 쳐라!")
	_after = _rise_next


func _rise_next() -> void:
	phase += 1
	_changing = false
	tell("phase", [phase])
	phase_changed.emit(phase)
	_go("rise")
	for p in arena.props:
		_regrow(p)


func _fall_down(sec: float, say: String) -> void:
	_stop_attack()
	poise = 0.0
	_down_len = sec
	_announce(say, ORANGE, true)
	tell("down", [sec])
	downed.emit(sec)
	Audio.play("boss_roar", global_position + Vector3.UP * 5.0, -2.0, 1.25)
	_go("down")


func _die() -> void:
	tell("die")
	dead = true
	hp = 0
	_stop_attack()
	for s in seals.values():
		s.set_open(false)
	_go("dead")
	Audio.play("boss_roar", global_position + Vector3.UP * 5.0, 4.0, 0.8)
	died.emit()


# ---------------- 매 틀 ----------------

func _go(s: String) -> void:
	state = s
	_t = 0.0
	_step = 0


func _physics_process(delta: float) -> void:
	if puppet:
		_follow_net(delta)
		return
	# 시간 감속·표식 스킬: 봉인에 걸리면 거상도 느려진다 (덩치가 커서 반만)
	var slow := 1.0
	for s in seals.values():
		if s.open:
			slow = minf(slow, s.skills.time_mult())
	if net:
		slow = minf(slow, net.slow())
	delta *= lerpf(1.0, slow, 0.5)
	_t += delta
	_breath += delta
	for k in _cd:
		_cd[k] = maxf(_cd[k] - delta, 0.0)
	match state:
		"idle":
			_idle(delta)
		"attack":
			call("_a_" + attack, delta)
		"flinch":
			_want = {"hip": Vector3(0, -0.6, -0.3), "cr": Vector3(-10, 12, 8), "hd": Vector3(20, 0, 10), "l": Vector3(3.2, 3.6, 0.6), "r": Vector3(-3.0, 3.0, 1.2)}
			_rate = 9.0
			if _t > 1.3:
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
		_regrow_some(delta)
		if _ankle_back > 0.0:
			_ankle_back -= delta
			if _ankle_back <= 0.0:
				for k in ["ankle_l", "ankle_r"]:
					if seals[k].broken:
						seals[k].restore(int(max_hp * SEAL_SHARE * 0.6))
				_announce("발목 봉인이 다시 이어졌다", ORANGE, false)
	global_position += _vel * delta
	global_position.x = clampf(global_position.x, -LIMIT, LIMIT)
	global_position.z = clampf(global_position.z, -LIMIT, LIMIT)
	_walk_feet(delta)
	_carry_before()
	_apply_pose(delta)
	_carry_after()
	_open_right_seals()
	for s in seals.values():
		s.follow()


func _open_right_seals() -> void:
	var fighting := state in ["idle", "attack", "flinch", "down"]
	var lying := state == "down" and _t > 0.6
	for k in ["ankle_l", "ankle_r"]:
		seals[k].set_open(fighting and phase in [1, 3] and not _changing)
	for k in ["wrist_l", "wrist_r"]:
		seals[k].set_open(fighting and phase == 2 and not _changing)
	seals.nape.set_open(fighting and (phase >= 2 or lying))
	seals.heart.set_open(lying or (fighting and phase == 3))


## 자세를 부드럽게 따라가고, 발은 디딘 자리에 둔다
func _apply_pose(delta: float) -> void:
	var goal := ColossusRig.REST.duplicate()
	goal.merge(_want, true)
	if not _want.has("hip"):
		goal.hip.y -= minf(_vel.length() * 0.12, 0.3)   # 걸을 때는 발이 앞뒤로 닿게 무릎을 조금 굽힌다
	var b := sin(_breath * 1.7)
	goal.hip += Vector3(0, b * 0.05, 0)
	goal.cr += Vector3(b * 1.2, 0, 0)
	goal.l += Vector3(0, b * 0.05, 0)
	goal.r += Vector3(0, b * 0.05, 0)
	for i in 2:
		var key := "fl" if i == 0 else "fr"
		if not _want.has(key):
			goal[key] = to_local(_feet[i].at) + Vector3.UP * ColossusRig.ANKLE
	var k := 1.0 - exp(-delta * _rate)
	var p := ColossusRig.mix(rig.pose, goal, k)
	for key in ["fl", "fr"]:
		if not _want.has(key):
			p[key] = (rig.pose[key] as Vector3).lerp(goal[key], 1.0 - exp(-delta * 30.0))
	rig.apply(p)


## 팔이나 다리를 딛을 수 있게 / 지나갈 수 있게 (바뀔 때만)
func _limb(limb: String, on: bool) -> void:
	if _solid.get(limb) != on:
		_solid[limb] = on
		rig.set_limb_solid(limb, on)


# ---------------- 걷기 ----------------

func _foot_home(i: int) -> Vector3:
	var side := 1.0 if i == 0 else -1.0
	return global_position + global_basis * Vector3(0.95 * side, 0, 0.1 * side)


func _plant_feet() -> void:
	for i in 2:
		_feet[i].at = _foot_home(i)
		_feet[i].k = 1.0


func _walk_feet(delta: float) -> void:
	var speed := _vel.length()
	for i in 2:
		var f: Dictionary = _feet[i]
		if f.k < 1.0:
			f.k = minf(f.k + delta / f.len, 1.0)
			f.to = _foot_home(i) + _vel * 0.28
			f.at = (f.from as Vector3).lerp(f.to, smoothstep(0.0, 1.0, f.k))
			f.at.y = sin(f.k * PI) * (0.75 if speed < 6.0 else 1.1)
			if f.k >= 1.0:
				f.at.y = 0.0
				_foot_down(f.at, speed)
			continue
		var other: Dictionary = _feet[1 - i]
		var off := (f.at as Vector3).distance_to(_foot_home(i))
		if other.k >= 1.0 and off > (0.85 if speed > 0.5 else 0.45) and state in ["idle", "attack", "rise", "flinch"]:
			f.from = f.at
			f.k = 0.0
			f.len = clampf(1.5 / maxf(speed, 2.6), 0.17, 0.55)
	_limb("leg_l", _feet[0].k >= 1.0 or state == "down")
	_limb("leg_r", _feet[1].k >= 1.0 or state == "down")


func _foot_down(at: Vector3, speed: float) -> void:
	tell("foot", [at, speed])
	Audio.play("boss_step", at, 0.0 if speed > 5.0 else -4.0, Vfx.rand(0.92, 1.06))
	shake(0.22 if speed < 6.0 else 0.34, at, 16.0)
	UltFx.use(null)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, at, Color(0.82, 0.82, 0.76), 1.5, 4)
	s.play(get_parent(), 0.0, false, 1)
	if attack == "charge" and state == "attack":
		return
	for f in BossDebris.targets(arena):
		var d: Vector3 = f.global_position - at
		if Vector2(d.x, d.z).length() < 1.35 and d.y < 0.8:
			BossDebris.hurt(f, self, 9, at, {"react": "flinch", "guard": "normal", "push": 6.0, "lift": 2.5})


func _turn(delta: float, deg: float) -> float:
	if not is_instance_valid(target):
		return 0.0
	var to := target.global_position - global_position
	var yaw := atan2(to.x, to.z)
	var diff := wrapf(yaw - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -deg_to_rad(deg) * delta, deg_to_rad(deg) * delta)
	return absf(diff)


func _flat_to(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0
	return d


func _fwd() -> Vector3:
	return global_basis.z


func _wind(sec: float) -> float:
	return sec * float(TUNE[level].wind) * (0.88 if phase == 3 else 1.0)


# ---------------- 쉬기, 고르기 ----------------

func _rest(gap := -1.0) -> void:
	_stop_attack()
	_gap = gap if gap >= 0.0 else float(TUNE[level].gap) * float(PARTY[party].gap) * (0.7 if phase == 3 else 1.0) * _rng.randf_range(0.8, 1.25)
	_pick_target()
	_go("idle")


func _stop_attack() -> void:
	_vel = Vector3.ZERO
	attack = ""
	_boulder.visible = false
	_beam.visible = false
	if is_instance_valid(_beam_snd):
		_beam_snd.queue_free()
	if is_instance_valid(_mark):
		_mark.cancel()
		tell("calm")
	_limb("arm_l", false)
	_limb("arm_r", false)


func _idle(delta: float) -> void:
	_rate = 5.0
	_want = {}
	if active and (not is_instance_valid(target) or target.dead):
		_pick_target()
	if not active or not is_instance_valid(target) or target.dead:
		_vel = _vel.move_toward(Vector3.ZERO, delta * 8.0)
		return
	var off := _turn(delta, 80.0 if phase < 3 else 110.0)
	var d := _flat_to(target.global_position).length()
	var want := Vector3.ZERO
	if d > 6.0 and off < 0.9:
		want = _fwd() * (3.2 if phase < 3 else 4.2)
	_vel = _vel.move_toward(want, delta * 7.0)
	if _vel.length() > 0.5:
		_plow(1.6)
		var sway := sin(_breath * 4.0)
		_want = {"cr": Vector3(12, sway * 6.0, 0), "l": Vector3(2.45, 2.4, 0.8 + sway * 0.9), "r": Vector3(-2.45, 2.4, 0.8 - sway * 0.9)}
	if _t > _gap and (off < 0.7 or _t > _gap + 1.6):
		_choose(d)


func _choose(d: float) -> void:
	var w := {}
	var high := target.global_position.y > 2.0
	if d < 4.6:
		w = {"stomp": 3.0, "sweep_low": 2.0, "sweep_high": 1.5, "slam": 1.4}
	elif d < 9.0:
		w = {"slam": 3.6, "sweep_low": 1.8, "sweep_high": 1.8, "stomp": 1.0, "charge": 0.8, "throw": 0.6}
	else:
		w = {"throw": 2.4, "charge": 2.6, "slam": 0.8}
	if phase >= 2:
		w["quake"] = 1.8
		if d > 6.0:
			w["beam"] = 2.4
	if phase == 2:
		w["slam"] = float(w.get("slam", 0.0)) + 1.6   # 손목을 때릴 기회를 자주 준다
	if high:
		w.erase("stomp")
		w.erase("sweep_low")
		w["charge"] = float(w.get("charge", 0.0)) + 1.5
	var total := 0.0
	for k in w.keys():
		if k == _last or float(_cd.get(k, 0.0)) > 0.0:
			w[k] = float(w[k]) * (0.15 if k == _last else 0.0)
		total += w[k]
	var r := _rng.randf() * total
	var pick := "slam"
	for k in w:
		r -= w[k]
		if r <= 0.0 and w[k] > 0.0:
			pick = k
			break
	start(pick)


## 공격 하나를 시작한다 (점검에서도 부른다)
func start(kind: String) -> void:
	_stop_attack()
	attack = kind
	_last = kind
	_cd[kind] = {"quake": 17.0, "beam": 12.0, "charge": 8.0, "throw": 5.0}.get(kind, 0.0)
	_hit = {}
	var lx := to_local(target.global_position).x if is_instance_valid(target) else 0.0
	_side = "l" if lx > 0.4 else ("r" if lx < -0.4 else ["l", "r"][_rng.randi() % 2])
	tell("start", [kind])
	_go("attack")


func _pose_for(p: Dictionary) -> Dictionary:
	return p.duplicate() if _side == "r" else ColossusRig.mirror(p)


func _next() -> void:
	_step += 1
	_t = 0.0


# ---------------- 공격 ----------------

## 내리치기: 바닥 원을 보고 비킨다. 주먹이 땅에 박혀 팔을 타고 오를 수 있다
func _a_slam(delta: float) -> void:
	var wind := _wind(1.4)
	match _step:
		0:
			_want = _pose_for(P_SLAM_UP)
			_rate = 5.0
			_turn(delta, 90.0)
			var to := _flat_to(target.global_position)
			_vel = to.normalized() * clampf((to.length() - 6.2) * 1.6, 0.0, 5.5)
			_plow(1.6)
			if _t > wind * 0.45:
				_vel = Vector3.ZERO
				var d := clampf(to.length(), 4.2, 6.6)
				var dir := to.normalized() if to.length() > 0.5 else _fwd()
				_aim = global_position + dir * d
				_put_mark("disc", [_aim, SLAM_R, wind * 0.55 + 0.13])
				_sound("warn_heavy", rig.fist_at(_side), 2.0, 0.6)
				_next()
		1:
			_rate = 6.0
			_turn_to(_aim, delta, 120.0)
			if _t > wind * 0.55:
				_next()
		2:
			_want = _pose_for(P_SLAM)
			var loc := to_local(_aim)
			_want[_side] = Vector3(loc.x * 0.92, 1.02, loc.z - 0.45)
			_rate = 24.0
			if _t > 0.13:
				_impact(_aim, SLAM_R, 30, true)
				_smash_near(_aim, 2.9)
				BossDebris.wave(arena, self, _aim, 6.0, 8.0, 8)
				_limb("arm_" + _side, true)
				_next()
		3:
			# 박혔다
			_rate = 24.0
			var stuck := 2.9 if phase == 2 else 1.9
			if _t > stuck - 0.45:
				_rate = 14.0
				_want["cr"] = Vector3(40 + sin(_t * 50.0) * 3.0, 0, 0)
			if _t > stuck:
				_rest()


func _turn_to(p: Vector3, delta: float, deg: float) -> void:
	var to := _flat_to(p)
	if to.length() < 0.3:
		return
	var diff := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	rotation.y += clampf(diff, -deg_to_rad(deg) * delta, deg_to_rad(deg) * delta)


## 낮게 쓸기: 뛰어넘는다
func _a_sweep_low(delta: float) -> void:
	_sweep(delta, 0.95, 1.25, "낮게 쓴다! 뛰어라!")


## 높게 휘두르기: 숙이거나 미끄러진다
func _a_sweep_high(delta: float) -> void:
	_sweep(delta, 2.35, 2.55, "높게 휘두른다! 숙여라!")


func _sweep(delta: float, wrist: float, _y: float, say: String) -> void:
	var low := wrist < 1.5
	var s := -1.0 if _side == "r" else 1.0
	var wind := _wind(1.0)
	var a0 := 118.0
	match _step:
		0:
			if _t <= delta * 1.5:
				_announce(say, Color(1.0, 0.75, 0.4), false)
				_put_mark("sector", [global_position, rotation.y, 7.2, deg_to_rad(100), wind + 0.1, BossMark.DANGER if low else Color(0.95, 0.35, 0.85), 1.5])
				_sound("warn_heavy", rig.fist_at(_side), 0.0, 0.75 if low else 0.95)
			_sweep_pose(s, a0, wrist + (0.3 if low else 0.5), low)
			_rate = 6.0
			if _t > wind:
				_sweep_a = a0
				_sound("swing_greatsword_heavy", rig.fist_at(_side), 4.0, 0.55)
				_next()
		1:
			var was := _sweep_a
			_sweep_a = lerpf(a0, -108.0, smoothstep(0.0, 1.0, _t / 0.55))
			_sweep_pose(s, _sweep_a, wrist, low)
			_rate = 40.0
			_sweep_hit(s, was, _sweep_a, low)
			if _t > 0.55:
				_next()
		2:
			_rate = 5.0
			if _t > 0.6:
				_rest()


func _sweep_pose(s: float, deg: float, wrist: float, low: bool) -> void:
	var a := deg_to_rad(deg * s)
	var hand := Vector3(sin(a) * 3.7, wrist, cos(a) * 3.7 + 0.2)
	_want = {"hip": Vector3(0, -1.25 if low else -0.7, 0.1), "hr": Vector3(8, deg * s * 0.12, 0), "cr": Vector3(34 if low else 24, deg * s * 0.33, 0), "hd": Vector3(-22, -deg * s * 0.3, 0)}
	_want[_side] = hand
	_want["l" if _side == "r" else "r"] = Vector3(-s * 2.6, 2.6, -0.8)


func _sweep_hit(s: float, from: float, to: float, low: bool) -> void:
	for f in BossDebris.targets(arena):
		if _hit.has(f):
			continue
		var l: Vector3 = to_local(f.global_position)
		var r := Vector2(l.x, l.z).length()
		var a := rad_to_deg(atan2(l.x, l.z)) * s
		if r < 1.6 or r > 7.0 or a > from + 9.0 or a < to - 9.0:
			continue
		var head: float = l.y + (f._cap.height if f is Player else 1.8)
		var hit: bool = l.y < 0.7 if low else (head > 1.42 and l.y < 3.4)
		if hit:
			_hit[f] = true
			var r2 := BossDebris.hurt(f, self, 22, rig.fist_at(_side), {"push": 11.0, "lift": 5.0})
			_parry_check(r2)
	if puppet:
		return
	for p in arena.props:
		if p.broken:
			continue
		var l := to_local(p.global_position)
		var r := Vector2(l.x, l.z).length()
		var a := rad_to_deg(atan2(l.x, l.z)) * s
		if r < 6.2 + p.reach() and a < from + 12.0 and a > to - 12.0:
			var out := _flat_to(p.global_position).normalized()
			p.smash(out - global_basis.x * s * 0.8, self)
			shake(0.4, p.global_position)


## 발 구르기: 둘레 원 + 퍼지는 충격파를 뛰어넘는다
func _a_stomp(delta: float) -> void:
	var wind := _wind(1.1)
	var key := "fr" if _side == "r" else "fl"
	var s := -1.0 if _side == "r" else 1.0
	match _step:
		0:
			if _t <= delta * 1.5:
				_aim = global_position + global_basis * Vector3(0.95 * s, 0, 1.0)
				_put_mark("disc", [_aim, 3.0, wind + 0.1])
				_sound("warn_heavy", global_position + Vector3.UP * 2.0, 0.0, 0.7)
			_want = _pose_for(P_STOMP_UP)
			_want[key] = Vector3(0.95 * s, 3.1, 1.0)
			_rate = 5.5
			if _t > wind:
				_next()
		1:
			_want = _pose_for(P_STOMP)
			_want[key] = Vector3(0.95 * s, ColossusRig.ANKLE, 1.0)
			_rate = 26.0
			if _t > 0.12:
				_feet[1 if _side == "r" else 0].at = _aim
				_impact(_aim, 3.0, 26, false)
				_smash_near(_aim, 3.2)
				BossDebris.wave(arena, self, _aim, 16.0, 8.5, 14)
				if phase == 3:
					get_tree().create_timer(0.55, false).timeout.connect(func():
						if is_instance_valid(self) and not dead:
							BossDebris.wave(arena, self, _aim, 16.0, 8.5, 14))
				_next()
		2:
			if _t > 0.9:
				_rest()


## 바위 던지기: 막아 튕겨내면 거상에게 되돌아간다. 기물 뒤에 숨으면 기물이 대신 맞는다
func _a_throw(delta: float) -> void:
	var wind := _wind(0.75)
	match _step:
		0:
			_want = _pose_for(P_GRAB)
			_rate = 6.0
			_turn(delta, 70.0)
			if _t > wind:
				_boulder.visible = true
				_sound("pillar_break", rig.fist_at(_side), 0.0, 0.7)
				shake(0.4, global_position)
				_next()
		1:
			_want = _pose_for(P_THROW_UP)
			_rate = 5.0
			_turn(delta, 100.0)
			_hold_boulder()
			_boulder.rotation.x += delta
			if _t > _wind(0.85):
				_next()
		2:
			_want = _pose_for(P_THROW)
			_rate = 20.0
			_hold_boulder()
			if _t > 0.13:
				_boulder.visible = false
				BossBoulder.hurl(arena, self, _boulder.global_position, target)
				_sound("swing_hammer_heavy", _boulder.global_position, 4.0, 0.6)
				if phase == 3 and not _hit.has("again"):
					_hit["again"] = true
					_side = "l" if _side == "r" else "r"
					_step = 0
					_t = wind * 0.45
				else:
					_next()
		3:
			if _t > 0.7:
				_rest()


## 바위는 든 손을 따라간다
func _hold_boulder() -> void:
	_boulder.global_position = rig.fist_at(_side) + (Vector3.UP * 0.5 if _step < 2 else _fwd() * 0.6)


## 눈빛을 모으는 동안 눈이 점점 밝아진다
func _beam_glow() -> void:
	if _step == 0:
		rig.glow.emission_energy_multiplier = 2.2 + 4.0 * _t / _wind(1.15)


## 눈빛: 바닥을 태우며 쫓아온다. 기물 뒤에 숨으면 막아 주지만 곧 부서진다
func _a_beam(delta: float) -> void:
	var wind := _wind(1.15)
	match _step:
		0:
			if _t <= delta * 1.5:
				_announce("눈이 빛난다! 기물 뒤에 숨어라!", Color(1.0, 0.75, 0.4), false)
				_sound("boss_charge", rig.eye_at(), 2.0)
				var side := global_basis.x * (3.5 if _rng.randf() < 0.5 else -3.5)
				_beam_end = global_position + _fwd() * 4.0 + side
			_want = P_BEAM.duplicate()
			_look(_beam_end)
			_rate = 5.0
			_turn(delta, 60.0)
			_beam_glow()
			if _t > wind:
				_beam.visible = true
				_beam_heat = {}
				_beam_snd = Audio.loop_on(self, "boss_beam", 2.0, 0.05)
				_next()
		1:
			var aim := target.global_position
			aim.y = maxf(aim.y, 0.0)
			_beam_end = _beam_end.move_toward(aim, delta * (6.4 if phase == 2 else 7.4))
			_turn_to(_beam_end, delta, 90.0)
			_want = P_BEAM.duplicate()
			_look(_beam_end)
			_rate = 12.0
			_beam_burn(delta)
			if _t > (2.8 if phase == 2 else 3.6):
				_beam.visible = false
				if is_instance_valid(_beam_snd):
					_beam_snd.queue_free()
				rig.glow.emission_energy_multiplier = 2.2
				_next()
		2:
			rig.glow.emission_energy_multiplier = 2.2
			if _t > 0.8:
				_rest()


func _look(at: Vector3) -> void:
	var l := to_local(at) - Vector3(0, 6.6, 1.0)
	_want["hd"] = Vector3(clampf(rad_to_deg(atan2(-l.y, Vector2(l.x, l.z).length())) - 24.0, -30.0, 40.0), clampf(rad_to_deg(atan2(l.x, l.z)), -60.0, 60.0), 0)


func _beam_burn(delta: float) -> void:
	var eye := rig.eye_at()
	var dir := (_beam_end - eye).normalized()
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 60.0, 1)
	var ex: Array[RID] = []
	for p in rig.parts.values():
		ex.append((p as CollisionObject3D).get_rid())
	for f in arena.fighters:
		if is_instance_valid(f):
			ex.append((f as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else eye + dir * 60.0
	var mid := (eye + end) * 0.5
	var y := (eye - end).normalized()
	var x := y.cross(Vector3.UP).normalized() if absf(y.y) < 0.99 else Vector3.RIGHT
	var fl := 1.0 + 0.16 * sin(_t * 70.0)
	_beam.global_transform = Transform3D(Basis(x * fl, y * eye.distance_to(end), x.cross(y) * fl), mid)
	if not hit.is_empty() and hit.collider is AltarProp:
		var pr: AltarProp = hit.collider
		_beam_heat[pr] = float(_beam_heat.get(pr, 0.0)) + delta
		if _beam_heat[pr] > 0.75:
			pr.smash(Vector3(dir.x, 0, dir.z), self)
	_beam_tick -= delta
	if _beam_tick > 0.0:
		return
	_beam_tick = 0.06
	Fx.sparks(get_parent(), end, Vector3.UP, 7, Color(1.0, 0.7, 0.3))
	if int(_t / 0.06) % 3 == 0:
		UltFx.use(null)
		UltFx.crack(get_parent(), Vector3(end.x, 0, end.z), Color(1.0, 0.45, 0.12), 0.9, 1.4)
	for f in BossDebris.targets(arena):
		if float(_hit.get(f, -1.0)) > _t - 0.45 and _hit.has(f):
			continue
		if UltKit.body_line_dist(f, eye, end) < 0.75:
			_hit[f] = _t
			BossDebris.hurt(f, self, 11, eye, {"react": "flinch", "guard": "normal", "projectile": false, "push": 2.0, "lift": 1.0})


## 돌진: 앞의 모든 것을 부순다. 탑에 부딪히면 탑에 깔려 기절한다
func _a_charge(delta: float) -> void:
	var wind := _wind(1.25)
	match _step:
		0:
			_want = P_CHARGE_UP
			_rate = 6.0
			if _t < wind * 0.6:
				_turn(delta, 130.0)
			elif _mark == null or not is_instance_valid(_mark):
				_aim = _fwd()
				_put_mark("line", [global_position, rotation.y, 21.0, 4.6, wind * 0.4])
				_sound("boss_roar", global_position + Vector3.UP * 6.0, -3.0, 1.15)
			if _t > wind:
				_want = P_CHARGE
				_next()
		1:
			_want = P_CHARGE.duplicate()
			_want.cr = Vector3(34, sin(_t * 14.0) * 8.0, 0)
			_rate = 10.0
			_vel = _aim * minf(4.0 + _t * 26.0, 15.0)
			_charge_hit()
			for p in arena.props:
				if p.broken:
					continue
				var l := to_local(p.global_position)
				if absf(l.x) < 1.6 + p.reach() and l.z > -1.0 and l.z < 2.2 + p.reach():
					p.smash(_aim, self)
					shake(0.7, p.global_position)
					if p.kind == "tower":
						stats.lured += 1
						_vel = Vector3.ZERO
						_impact(p.global_position, 0.1, 0, false)
						_fall_down(float(TUNE[level].down) * 0.6, "탑에 부딪혔다! 지금이다!")
						return
			var edge := maxf(absf(global_position.x), absf(global_position.z)) >= LIMIT - 0.05
			if _t > 1.5 or (edge and _t > 0.25 and _aim.dot(global_position) > 0.0):
				_next()
		2:
			_vel = _vel.move_toward(Vector3.ZERO, delta * 34.0)
			_want = {"hip": Vector3(0, -0.8, -0.6), "cr": Vector3(-6, 0, 0), "l": Vector3(3.0, 3.0, 0.4), "r": Vector3(-3.0, 3.0, 0.4)}
			_rate = 7.0
			if _t > 1.1:
				_rest()


func _charge_hit() -> void:
	for f in BossDebris.targets(arena):
		var l: Vector3 = to_local(f.global_position)
		if not _hit.has(f) and absf(l.x) < 2.2 and l.z > -1.0 and l.z < 3.0 and l.y < 4.0:
			_hit[f] = true
			BossDebris.hurt(f, self, 28, global_position, {"guard": "unblockable", "knockdown": true, "push": 12.0, "lift": 6.0})


## 두 주먹으로 땅을 뒤흔든다: 충격파 + 돌무더기들이 떠올라 사람 머리 위로 떨어진다
func _a_quake(delta: float) -> void:
	var wind := _wind(1.35)
	match _step:
		0:
			if _t <= delta * 1.5:
				_aim = global_position + _fwd() * 4.2
				_put_mark("disc", [_aim, 4.2, wind + 0.12])
				_announce("땅이 뒤집힌다! 돌비를 피해라!", Color(1.0, 0.75, 0.4), false)
				_sound("boss_roar", global_position + Vector3.UP * 6.0, -4.0, 1.0)
			_want = P_BOTH_UP
			_rate = 4.0
			if _t > wind:
				_next()
		1:
			_want = P_BOTH
			_rate = 24.0
			if _t > 0.13:
				_impact(_aim, 4.2, 32, true)
				_smash_near(_aim, 5.0)
				BossDebris.wave(arena, self, _aim, 18.0, 9.0, 14)
				_limb("arm_l", true)
				_limb("arm_r", true)
				_quake_t = 0.35
				_next()
		2:
			# 돌비: 하나는 사람 발밑, 하나는 가는 쪽 앞, 나머지는 둘레
			_quake_t -= delta
			var waves := 3 if phase == 2 else 5
			if _quake_t <= 0.0 and _hit.get("rain", 0) < waves:
				_quake_t = 0.6
				_hit["rain"] = int(_hit.get("rain", 0)) + 1
				_rain()
			if _t > 0.35 + waves * 0.6 and _t > 2.6:
				_rest()


func _rain() -> void:
	var folk := BossDebris.everyone(arena)
	if folk.is_empty():
		return
	var f: Node3D = folk[_rng.randi() % folk.size()]
	var v: Vector3 = f.velocity
	var land := f.global_position + Vector3(v.x, 0, v.z) * 0.9
	var piles := arena.props.filter(func(p): return p.has_rubble())
	if not piles.is_empty():
		piles.sort_custom(func(a, b): return a.global_position.distance_squared_to(land) < b.global_position.distance_squared_to(land))
		piles[0].fling_rubble(self, land)
	else:
		BossDebris.toss(arena, self, "boulder", global_position + Vector3(0, 7, 0), land, 1.5, 2.1, 18)
	for i in 2:
		var a := _rng.randf() * TAU
		BossDebris.toss(arena, self, AltarProp.PIECES[i], global_position + Vector3(cos(a), 1.0, sin(a)) * 3.0, f.global_position + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.5, 6.0),
				_rng.randf_range(1.3, 1.7), 1.5, 13, 1.5)


## 몸을 흔들어 탄 사람을 떨친다
func _a_shake(_delta: float) -> void:
	match _step:
		0:
			_want = {"hip": Vector3(0, -0.8, 0), "cr": Vector3(18, 0, 0), "l": Vector3(2.6, 3.6, 1.6), "r": Vector3(-2.6, 3.6, 1.6)}
			_rate = 7.0
			if _t > _wind(1.0):
				_sound("boss_roar", global_position + Vector3.UP * 6.0, 0.0, 1.3)
				_next()
		1:
			var k := sin(_t * 26.0)
			_want = {"hip": Vector3(k * 0.4, -0.5, 0), "hr": Vector3(0, k * 14.0, 0), "cr": Vector3(4, k * 26.0, k * 7.0), "l": Vector3(3.8, 4.0, k * 1.5), "r": Vector3(-3.8, 4.0, -k * 1.5)}
			_rate = 30.0
			if _t > 0.14:
				_shake_off()
			if _t > 0.75:
				_ride = 0.0
				_rest(0.8)


func _shake_off() -> void:
	for f in riders():
		if _hit.has(f):
			continue
		_hit[f] = true
		var out: Vector3 = f.global_position - global_position
		out.y = 0
		out = out.normalized() if out.length() > 0.2 else -_fwd()
		BossDebris.hurt(f, self, 12, global_position, {"react": "flinch", "guard": "unblockable"})
		if not f.dead:
			f.apply_throw(out * 10.0 + Vector3.UP * 7.0)


# ---------------- 쓰러짐, 일어남, 죽음 ----------------

func _down() -> void:
	_vel = Vector3.ZERO
	_want = P_KNEEL
	_rate = 7.0
	if _step == 0 and _t > 0.45:
		_step = 1
		_impact(global_position + _fwd() * 2.0, 0.1, 0, true)
		for k in ["arm_l", "arm_r"]:
			_limb(k, true)
	if _t > _down_len - 0.7:
		_rate = 14.0
		_want = P_KNEEL.duplicate()
		_want.cr = Vector3(44 + sin(_t * 45.0) * 3.0, 0, 0)
	if _t > _down_len:
		var f := _after
		_after = Callable()
		if f.is_valid():
			f.call()
		else:
			_go("rise")


func _rise() -> void:
	_vel = Vector3.ZERO
	if _step == 0:
		_want = P_BOUND if _t < 0.3 else {"hip": Vector3(0, -0.6, 0), "cr": Vector3(30, 0, 0)}
		_rate = 4.0
		_limb("arm_l", false)
		_limb("arm_r", false)
		if _t > 0.9:
			_plant_feet()
			_step = 1
	elif _step == 1:
		_want = P_ROAR
		_rate = 7.0
		if _t > 1.35:
			_step = 2
			tell("roar")
			_roar()
	elif _t > 2.9:
		_rest(0.5)


func _roar() -> void:
	Audio.play("boss_roar", global_position + Vector3.UP * 6.0, 5.0)
	shake(1.0, global_position, 60.0)
	UltFx.use(null)
	UltFx.ring_wave(get_parent(), global_position, ORANGE, 1.0, 14.0, 2.4, 0.7)
	Vfx.shock(get_parent(), global_position + Vector3.UP * 5.0, 9.0, 0.6, 0.03)
	# 포효: 가까이 붙은 사람을 밀어낸다 (다치지는 않는다)
	for f in BossDebris.targets(arena):
		var d := _flat_to(f.global_position)
		if d.length() < 8.0:
			f.apply_knockback((d.normalized() if d.length() > 0.2 else _fwd()) * 11.0 + Vector3.UP * 4.5)


## 봉인이 모두 풀려 돌덩이로 무너진다
func _crumble(delta: float) -> void:
	if _step == 0:
		_want = P_KNEEL
		_rate = 5.0
		_apply_pose(delta)
		if _t > 1.3:
			_step = 1
			for n in rig.parts:
				var p: ColossusRig.Part = rig.parts[n]
				p.collision_layer = 0
				var out := p.global_position - global_position - _fwd() * 1.0
				out.y = 0.0
				_dead_parts.append({"n": p, "v": out.normalized() * _rng.randf_range(0.6, 2.8) + Vector3.UP * _rng.randf_range(0.5, 4.0),
						"w": Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(-1, 1), _rng.randf_range(-1.6, 1.6)), "y": 0.45})
			_impact(global_position + _fwd(), 0.1, 0, true)
			UltFx.use(null)
			UltFx.ring_wave(get_parent(), global_position, Color(0.4, 0.95, 0.9), 1.0, 16.0, 3.0, 1.1)
		return
	for d in _dead_parts:
		var p: Node3D = d.n
		if p.global_position.y <= d.y and d.v.y <= 0.0:
			if d.v != Vector3.ZERO:
				d.v = Vector3.ZERO
				if _rng.randf() < 0.5:
					Audio.play("pillar_break", p.global_position, -4.0, Vfx.rand(0.7, 1.0))
			continue
		d.v.y -= 16.0 * delta
		p.global_position += d.v * delta
		p.rotate(Vector3.RIGHT, d.w.x * delta)
		p.rotate(Vector3.UP, d.w.y * delta)
		p.rotate(Vector3.BACK, d.w.z * delta)
	rig.glow.emission_energy_multiplier = maxf(rig.glow.emission_energy_multiplier - delta * 1.4, 0.0)


# ---------------- 부수기, 다치게 하기 ----------------

func _impact(at: Vector3, r: float, dmg: int, big: bool) -> void:
	tell("impact", [at, r, dmg, big])
	at.y = 0.0
	if dmg > 0:
		for f in BossDebris.targets(arena):
			if _hit.has(f):
				continue
			var d: Vector3 = f.global_position - at
			if Vector2(d.x, d.z).length() < r + 0.25 and d.y < 2.4:
				_hit[f] = true
				_parry_check(BossDebris.hurt(f, self, dmg, at, {"push": 8.0, "lift": 6.0, "knockdown": big}))
	shake(1.0 if big else 0.75, at, 30.0)
	UltFx.use(null)
	UltFx.crack(get_parent(), at, Color(1.0, 0.5, 0.16), 4.2 if big else 3.2, 3.0)
	UltFx.ring_wave(get_parent(), at, ORANGE, 0.6, 5.0 if big else 4.0, 1.6, 0.4)
	UltFx._throw_rocks(get_parent(), at, 22 if big else 14, 9.0, 0.4)
	var s := Vfx.Sprites.new()
	UltFx._dust_ring(s, at, Color(0.80, 0.78, 0.70), 5.5 if big else 4.2, 12)
	s.play(get_parent(), 0.0, false, 1)
	Vfx.shock(get_parent(), at + Vector3.UP * 0.6, 5.0, 0.4, 0.035)
	Audio.play("slam", at, 5.0, 0.62)
	Audio.play("ult_fissure", at, 0.0 if big else -5.0, 0.8)


## 완벽 막기·튕겨내기로 받아 내면 거상이 휘청인다
func _parry_check(r: String) -> void:
	if r == "parried":
		announce.emit("거상의 일격을 튕겨냈다!", Color(0.6, 0.9, 1.0), false)
		add_poise(38.0)
	elif r == "blocked":
		add_poise(12.0)


func _smash_near(at: Vector3, r: float) -> void:
	for p in arena.props:
		if p.broken:
			continue
		var d: Vector3 = p.global_position - at
		d.y = 0
		if d.length() < r + p.reach() * 0.7:
			p.smash(d if d.length() > 0.3 else _fwd(), self)


## 걸으면서 몸에 닿는 기물을 밀어 부순다
func _plow(r: float) -> void:
	for p in arena.props:
		if p.broken:
			continue
		var d := _flat_to(p.global_position)
		if d.length() < r + p.reach() and d.dot(_vel) > 0.0:
			p.smash(_vel, self)
			shake(0.5, p.global_position)


## 부서진 기물 몇이 이따금 다시 솟는다 (숨을 곳과 오를 곳이 다 없어지지 않게)
func _regrow_some(delta: float) -> void:
	_regrow_t -= delta
	if _regrow_t > 0.0:
		return
	_regrow_t = 15.0
	var gone := arena.props.filter(func(p): return p.broken and p.ring <= arena.alive_ring and _flat_to(p.global_position).length() > 9.0)
	gone.shuffle()
	for p in gone.slice(0, 3):
		_regrow(p)
	if not gone.is_empty():
		_announce("봉인의 힘으로 기물이 다시 솟는다", Color(0.55, 0.95, 0.9), false)


func _regrow(p: AltarProp) -> void:
	tell("regrow", [arena.props.find(p)])
	p.regrow()


func shake(power: float, at: Vector3, reach := 26.0) -> void:
	for f in arena.fighters:
		if f is Player and is_instance_valid(f):
			var k := clampf(1.0 - f.global_position.distance_to(at) / reach, 0.0, 1.0)
			f._shake = maxf(f._shake, power * k)


# ---------------- 올라탄 사람 ----------------

## 거상 몸에 올라 있거나 매달린 사람들
func riders(all := false) -> Array:
	var out := []
	for f in (BossDebris.everyone(arena) if all else BossDebris.targets(arena)):
		if _part_under(f) != null:
			out.append(f)
	return out


func _part_under(f: Node3D) -> ColossusRig.Part:
	var p: Vector3 = f.global_position
	if p.y < 1.0 or _flat_to(p).length() > 7.0:
		return null
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.DOWN * 0.5, 1)
	q.exclude = [(f as CollisionObject3D).get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty() and h.collider is ColossusRig.Part:
		return h.collider
	if (f._move_state() if f is NetDuelist else f.sm.state) in ["climb", "hang", "wallrun"]:
		q.from = p + Vector3.UP * 1.0
		q.to = q.from - f.global_basis.z * 1.3
		h = get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty() and h.collider is ColossusRig.Part:
			return h.collider
	return null


var _held := []

## 매달리거나 기어오르는 몸은 물리 엔진이 실어 주지 않으니 조각을 따라 옮긴다
func _carry_before() -> void:
	_held.clear()
	for f in BossDebris.targets(arena):
		if f.sm.is_in(["climb", "hang"]):
			var p := _part_under(f)
			if p:
				_held.append([f, p, p.global_transform.affine_inverse() * f.global_position])


func _carry_after() -> void:
	for h in _held:
		h[0].global_position = h[1].global_transform * (h[2] as Vector3)


func _watch_riders(delta: float) -> void:
	if riders(true).is_empty():
		_ride = maxf(_ride - delta * 1.5, 0.0)
		return
	_ride += delta
	if _ride > (4.6 if phase == 2 else 3.6) and (state == "idle" or (attack == "slam" and _step >= 3)):
		_announce("거상이 몸을 흔든다! 뛰어내려라!", Color(1.0, 0.7, 0.4), false)
		start("shake")
