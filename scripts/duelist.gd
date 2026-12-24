class_name Duelist
extends Fighter
## AI 상대 (결투사). 다가와서 베고(연속 베기, 내려찍기, 차지 베기), 막고, 옆으로 피하고,
## 피한 직후 반격하고, 맞으면 움찔하거나 크게 휘청인다.
## 공격하기 전에는 칼이 빛나고 경고음이 나서 보고 막거나 피할 수 있다.
##
## 구조
##   생각(판단)  : _think, on_target_attack, on_target_charge — 무엇을 할지 고른다
##   행동 상태   : StateMachine — 고른 행동을 한 단계씩 실행
##   몸 움직임   : BodyRig — 아래 몸/위 몸/흔들림 세 겹으로 자세를 만든다
##   동작 수치   : MoveSet — 플레이어와 같은 표를 쓴다

signal ammo_changed(value: int, max_value: int)
signal hp_changed(value: int, max_value: int)
signal combat_event(text: String, color: Color)
signal died
signal stamina_changed(value: float, max_value: float)
signal attack_began(move: String, wind: float)   # 공격 준비를 시작했다 / 도중에 방향을 바꿨다 (wind: 남은 준비 시간)
signal ult_event(kind: String)                   # 필살기 도중의 일: "orbit_fire" 돌던 수리검을 날렸다

const MAX_HP := 100
const MOVE_SPEED := 3.9
const STRAFE_SPEED := 2.6
const TURN_SPEED := 7.0         # 평소에 몸을 돌리는 빠르기
const WINDUP_TURN_SPEED := 2.0  # 공격 준비 중에는 느리게 돈다 → 옆으로 대시하면 피할 수 있다
const HIT_ANGLE := 0.55         # 칼이 닿는 앞쪽 범위 (cos 값)
const DASH_TIME := 0.24
const DASH_IFRAMES := 0.22
const DASH_COST := 16.0
const STAMINA_REGEN := 30.0
const REGEN_DELAY := 0.8
const BLOCK_COST := {"flinch": 12.0, "stagger": 26.0}
const HALF_BLOCK := 0.5        # 방향이 틀린 막기: 피해 절반 (플레이어와 같은 규칙)
const RUN_SPEED := 7.2          # 달려들 때 (플레이어 달리기와 비슷하게)
const SLIDE_SPEED := 8.5        # 미끄러져 들어올 때

# 성격 (나중에 난이도나 '거울' 모드에서 바꿀 수 있다)
var aggression := 0.55
var block_chance := 0.45
var parry_chance := 0.3
var dodge_chance := 0.16        # 내 공격을 옆으로 피하려는 확률
var reaction_time := 0.1
var counter_chance := 0.65      # 막아낸 뒤 바로 반격
var combo_chance := 0.55        # 연속 베기를 이어갈 확률
var charge_chance := 0.18       # 거리가 벌어졌을 때 차지 베기
var read_skill := 0.55          # 상대 공격 방향을 보고 맞게 막을 확률 (나머지는 버릇으로 짐작)
var feint_chance := 0.3         # 공격 준비 중 방향을 바꾸거나 잡기로 바꾸는 속임수
var grab_chance := 0.35         # 막고 있는 상대에게 다가가 잡기
## 난이도: Game.ai_difficulty() 가 정한다. 위 기본값에 난이도 표를 덮어쓴다.
## 쉬움은 굼뜨고 덜 막고 덜 아프게, 어려움은 빨리 읽고 잘 막고 속임수도 자주.
## read: 공격 방향 읽기 더하기, windup: 휘두르는 준비·회복 시간 배율, damage: 주는 피해 배율,
## special: 필살기가 차면 쓰는 확률
## 어려움 전용: late_read 늦게 방향 틀기, stun 휘청 시간 배율, taken 받는 피해 배율, kite 원거리 무기 거리 벌리기.
## ult_sense: 상대 필살기를 알아보고 제때 피하는 확률 (_answer_ult).
## 목표 (점검 봇 bot=good react=12 ult=1, 필살기까지 쓰는 사람 흉내): 보통 약 50%, 어려움 약 20%만 봇이 이긴다.
## 2026-12-14 보통을 올림: 예전 보통은 필살기 쓰는 봇에게 거의 다 졌다 (쉬움은 그대로).
const DIFFICULTY := {
	"easy": {"aggression": 0.48, "block_chance": 0.28, "parry_chance": 0.14, "dodge_chance": 0.08,
		"reaction_time": 0.2, "counter_chance": 0.35, "combo_chance": 0.35, "charge_chance": 0.12,
		"feint_chance": 0.1, "grab_chance": 0.18, "read": -0.15, "windup": 1.2, "damage": 0.85, "special": 0.3},
	"normal": {"aggression": 0.6, "block_chance": 0.53, "parry_chance": 0.37, "dodge_chance": 0.2,
		"reaction_time": 0.07, "counter_chance": 0.78, "combo_chance": 0.62, "read": 0.08, "feint_chance": 0.36,
		"grab_chance": 0.4, "windup": 0.92, "damage": 1.08, "special": 0.7, "late_read": 0.35, "stun": 0.75,
		"taken": 0.88, "ult_sense": 0.6},
	"hard": {"aggression": 0.62, "block_chance": 0.58, "parry_chance": 0.42, "dodge_chance": 0.24,
		"reaction_time": 0.05, "counter_chance": 0.85, "combo_chance": 0.68, "charge_chance": 0.2,
		"feint_chance": 0.42, "grab_chance": 0.45, "read": 0.15, "windup": 0.84, "damage": 1.15, "special": 0.8,
		"late_read": 0.75, "stun": 0.5, "taken": 0.7, "kite": 2.4, "ult_sense": 0.9},
}
const DIFFICULTY_NAMES := {"easy": "쉬움", "normal": "보통", "hard": "어려움"}
var difficulty := "normal"
var _windup_scale := 1.0
## AI 공격 준비 동작의 최소 길이(초). 사람 반응(약 0.2초) + 막기 누를 틈
const MIN_WINDUP := 0.25
var _damage_scale := 1.0
var _special_chance := 0.55
## 어려움 전용 (보통·쉬움은 0/1 그대로라 아무 변화 없음)
var late_read := 0.0            # 내 공격에 맞춰 일찍 막으면, 휘두르기 직전에 방향을 틀거나 잡기로 바꾸는 확률
var _stun_scale := 1.0          # 휘청·튕겨남에서 정신 차리는 시간 배율
var _taken_scale := 1.0         # 받는 피해 배율 (몸이 단단하다)
var _late_checked := false
var _kite_scale := 1.0          # 활·지팡이·총·수리검: 붙으면 뒤로 빠져 거리를 벌리는 정도
## 상대 필살기 알아보기: 어떤 필살기가 언제 오는지 알고 제때 옆으로 피할 확률 (쉬움 0 = 예전처럼 대충 막거나 피함)
var ult_sense := 0.0
var _hold_fire := 0.0           # 한손검 받아치기 자세 앞에서는 이 시간 동안 치지 않는다
## 튜토리얼 연습 상대: 혼자 판단하지 않고, 다가와 서서 천천히 한 방씩만 휘두른다.
## 막거나 피하지 않고, 속임수도 안 쓰고, 쓰러지지도 않는다 (scripts/tutorial.gd 가 조종).
var tutor := false
var tutor_attacks := false      # 지금 공격할 차례인가 (튜토리얼 단계가 정함)
var tutor_dirs: Array = AttackDir.ALL   # 고를 공격 방향
var tutor_gap := 1.5            # 한 번 휘두른 뒤 다음까지 쉬는 시간
const TUTOR_SLOW := 1.7         # 준비 동작을 이만큼 느리게 (보고 반응할 시간)
var _tutor_cd := 1.0
## 연습장 대련 상대: 정해진 마당(spar_home 둘레 spar_radius) 안에서 이리저리 움직이며 막고 피하기만 한다.
## spar_attacks 를 켜면 플레이어가 마당 안에 들어왔을 때만 덤빈다 (마당 밖까지 쫓아가지 않는다)
var spar := false
var spar_home := Vector3.ZERO
var spar_radius := 7.0
var spar_attacks := false
var _spar_goal := Vector3.ZERO
## 상대 버릇 기억
var mind := MindReader.new()
var stats := {}   # 점검용 기록: 받은 공격 결과, 한 행동 횟수
## 쓸 수 있는 이동 기술 (플레이어와 같은 이름). 빌드의 '벽타기' 스킬로 켜진다.
## 벽을 못 타면 계단과 경사로로만 올라간다.
var traits := {"wall_climb": true}
var arena: Arena                # 길찾기 (없으면 곧장 다가간다)
var squad: SquadDirector = null # 1대2·1대3: 협공을 맞춰 주는 곳 (없으면 혼자 싸운다)
var _press_t := 0.0             # 협공: 동료가 틈을 만들어 몰아치는 중 (남은 시간)
## 필살기 게이지. 다 차면 좋은 때를 골라 필살기를 쓴다.
var gauge := 0.0
var ammo := 0                     # 들고 있는 수리검 수 (던지는 무기만)
var _ammo_t := 0.0
signal gauge_changed(value: float, max_value: float)

var max_stamina := 100.0
var stamina := 100.0
var _regen_wait := 0.0
var active := false
var target: Fighter             # 지금 노리는 상대 (사람, 2대2 에서는 다른 AI 나 온라인 상대일 수도)

var team_brain: TeamBrain       # 2대2 방장 컴퓨터의 AI: 누구를 노릴지 정해 주는 곳
var last_hit_by: Node3D        # 마지막으로 나를 때린 쪽 (2대2: 누가 준 피해인지 셀 때)

var state: String:
	get: return sm.state
var _state_t: float:
	get: return sm.time
	set(v): sm.time = v

var _think_t := 0.0
var _strafe_dir := 1.0
var _attack := ""
var _combo_left := 0
var _hit_done := false
var _alert := 0.0               # 맞은 직후 경계 상태 (더 잘 막음)
var _push := Vector3.ZERO       # 밀려남, 대시
var _gravity := PartyRules.gravity()
var _hits_in_row := 0
var _hits_reset := 0.0
var _iframes := 0.0
var _counter_ready := false     # 방금 상대 공격을 피했다 → 대시가 끝나면 반격
var _stagger_time := 0.4
var _dist := 99.0
var _dodged_by_target := 0      # 플레이어에게 몇 번 피해졌나 → 많을수록 휘두르는 타이밍을 흔든다
var _windup_len := 0.5
var _dir := Vector3.FORWARD
var _dy := 0.0                  # 상대가 나보다 얼마나 높이 있나
var _feint_checked := false     # 이번 공격 준비에서 속임수를 쓸지 이미 정했나
var _thrown_t := 0.0            # 던져진 뒤 남은 '벽꽝' 시간
var _grab_wait := 0.0           # 잡으려고 다가가는 시간

# 길찾기
var _direct := true             # 상대에게 곧장 갈 수 있나 (같은 층이고 막힌 게 없음)
var _direct_t := 0.0
var _path: Array = []
var _path_i := 0
var _repath_t := 0.0
var _face := Vector3.ZERO       # 길을 따라갈 때 바라볼 방향 (ZERO 면 상대를 본다)
var _climb_top := 0.0
var _climb_dir := Vector3.ZERO
var _stuck_t := 0.0
var _stuck_n := 0                # 같은 자리에서 연달아 걸린 횟수
var _flying := false           # 바람 발판에 날려 가는 중 (궤적을 그대로 따른다)
var _fly_grace := 0.0
var _stuck_pos := Vector3.ZERO
var _ray := PhysicsRayQueryParameters3D.new()
var _dj_pending := false        # 점프 꼭대기에서 이중 점프
var _grap_point := Vector3.ZERO
var _grap_on_target := false
var _rope: GrappleLine

var rig: BodyRig
var _step_dist := 0.0
var _was_on_floor := true
var _fall_v := 0.0


func _ready() -> void:
	if build == null:
		build = CharacterBuild.preset("검객")
	add_to_group("grabbable")
	max_hp = PartyRules.max_hp(build)
	hp = max_hp
	max_stamina = build.max_stamina()
	stamina = max_stamina
	traits = {"wall_climb": build.has("wall")}
	weapon = Weapons.valid(build.weapon)
	ammo_max = Weapons.ammo_max(weapon)
	ammo = ammo_max
	skills = SkillKit.new(self, build)
	vkit = VerticalKit.new(self)
	rides = RideBrain.new(self)
	# 기술 능력치가 높을수록 상대 공격 방향을 잘 읽는다
	read_skill = clampf(0.45 + 0.05 * (float(build.stats.tec) - 5.0), 0.25, 0.8)
	_apply_difficulty()
	collision_layer = 2
	collision_mask = 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.85
	col.shape = cap
	col.position.y = 0.925
	add_child(col)
	rig = BodyRig.new()
	rig.weapon = weapon
	rig.build = build
	add_child(rig)
	# 휘두를 때 남는 빛 자취 (검기): 경기장에 남는다 (scripts/combat/swing_trail.gd)
	_trail = SwingTrail.attach(null, self, rig.blade_tip, _trail_base(rig.blade_tip), weapon, build.paint.trail)
	if rig.blade_tip_l != null:
		_trail_l = SwingTrail.attach(null, self, rig.blade_tip_l, _trail_base(rig.blade_tip_l), weapon, build.paint.trail)
	if weapon == "fists" and rig.foot_tip != null:
		_trail_leg = SwingTrail.attach(null, self, rig.foot_tip, rig.foot_base, weapon, build.paint.trail)
	for n in ["idle", "approach", "circle"]:
		sm.add(n, Callable(), _neutral_update)
	sm.add("windup", _windup_enter, _windup_update, _windup_exit) \
		.add("strike", _strike_enter, _strike_update) \
		.add("recover", _recover_enter, _recover_update) \
		.add("block", _block_enter, _block_update) \
		.add("dash", _dash_enter, _dash_update) \
		.add("stagger", _stagger_enter, _stagger_update) \
		.add("climb", _climb_enter, _climb_update) \
		.add("grapple", _grapple_enter, _grapple_update, _grapple_exit) \
		.add("iron", _iron_enter, _iron_update, _iron_exit) \
		.add("plunge", _plunge_enter, _plunge_update) \
		.add("hang", _hang_enter, _hang_update) \
		.add("zip", _zip_enter, _zip_update) \
		.add("dead")
	_ray.collision_mask = 1
	_build_rope()
	_build_skill_fx()
	sm.changed.connect(func(_a, b): stats[b] = stats.get(b, 0) + 1)
	skills.used.connect(func(s): if s == "steal": _steal_fx())
	sm.go("idle")


## 효과음: 상대가 있는 자리에서 난다 (왼쪽에 있으면 왼쪽에서 들림)
func _play(snd: String, volume: float = 0.0) -> void:
	Audio.play(snd, global_position + Vector3.UP * 1.2, volume)


func _wsnd(kind: String, w: String = "") -> String:
	return Audio.weapon_sound(kind, w if w != "" else weapon)


## 발소리와 착지 소리
func _footsteps(delta: float) -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		if _fall_v < -11.0:
			_play("land_hard")
		elif _fall_v < -3.0:
			_play("land")
		_step_dist = 0.0
	_was_on_floor = on_floor
	if not on_floor or state in ["dash", "stagger", "dead"]:
		return
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if hspeed < 1.0:
		return
	_step_dist += hspeed * delta
	if _step_dist >= (2.1 if hspeed > 6.5 else 1.6):
		_step_dist = 0.0
		Audio.step(global_position, 2.0)


# ---------------- 매 프레임 ----------------

var _move := Vector3.ZERO
var _turn_speed := TURN_SPEED


func _physics_process(delta: float) -> void:
	if _rw != null:
		_rewind_step(delta)
		return
	if not is_on_floor() and state not in ["climb", "grapple", "hang", "zip"]:
		velocity.y -= _gravity * delta
	if is_on_floor():
		skills.landed()
	elif _dj_pending and velocity.y < 1.0:
		_dj_pending = false
		if skills.try_double_jump(5.6):
			_play("double_jump")
			rig.flip()
			SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, Color(0.85, 0.9, 1.0), 1.3, 0.35)
	skills.tick(delta)
	_regen(delta)
	_ammo_tick(delta)
	_hook_cd = maxf(_hook_cd - delta, 0.0)
	if active and not dead:
		add_gauge(Weapons.GAUGE.regen * delta)
	_alert = maxf(_alert - delta, 0.0)
	_press_t = maxf(_press_t - delta, 0.0)
	_hold_fire = maxf(_hold_fire - delta, 0.0)
	_move_cd -= delta
	if state == "idle":
		_tutor_cd -= delta
	_iframes = maxf(_iframes - delta, 0.0)
	_thrown_t = maxf(_thrown_t - delta, 0.0)
	_hits_reset -= delta
	if _hits_reset <= 0.0:
		_hits_in_row = 0
	_move = Vector3.ZERO
	_face = Vector3.ZERO
	_turn_speed = TURN_SPEED

	if active and not dead and target and (not target.dead or _duty() != ""):
		# 상대가 분신을 남기고 숨었으면 분신을 진짜로 알고 덤빈다
		var tpos := _decoy_pos() if _fooled() else target.global_position
		var to_t := tpos - global_position
		to_t.y = 0
		_dist = to_t.length()
		_dir = to_t / maxf(_dist, 0.001)
		_dy = tpos.y - global_position.y
		mind.tick(delta, target.blocking)
		_direct_t -= delta
		if _direct_t <= 0.0:
			_direct_t = 0.2
			_direct = _check_direct()
		sm.tick(delta)
		# 몸을 상대 쪽으로 돌린다 (길을 따라갈 때는 가는 쪽으로)
		var look := _face if _face != Vector3.ZERO else _dir
		var desired := atan2(-look.x, -look.z)
		rotation.y = rotate_toward(rotation.y, desired, _turn_speed * delta)

	# 던져지는 중에는 밀린 힘이 천천히 줄어든다 (멀리 날아간다)
	_push = _push.lerp(Vector3.ZERO, clampf(delta * (1.6 if _thrown_t > 0.0 else 6.0), 0, 1))
	_fly_grace = maxf(_fly_grace - delta, 0.0)
	if _flying and is_on_floor() and _fly_grace <= 0.0:
		_flying = false
	if _pull_t > 0.0:
		_pull_tick(delta)
	var mv := _move + _push
	_ult_tick()
	if not _flying and not _ult_drive:
		var acc := 12.0 * (arena.grip(global_position) if arena and is_on_floor() else 1.0)   # 얼음 위는 미끄럽다
		velocity.x = lerpf(velocity.x, mv.x, clampf(delta * acc, 0, 1))
		velocity.z = lerpf(velocity.z, mv.z, clampf(delta * acc, 0, 1))
	var pre_speed := Vector2(velocity.x, velocity.z).length()
	_fall_v = velocity.y
	move_and_slide()
	if get("net_puppet") != true:
		_slip_off(delta)
	_footsteps(delta)
	_vertical_tick(delta)
	if _thrown_t > 0.0 and is_on_wall() and pre_speed >= float(MoveSet.THROW.wall_slam_speed):
		_wall_slam()


func _regen(delta: float) -> void:
	if _regen_wait > 0.0:
		_regen_wait -= delta
	elif stamina < max_stamina:
		var r := STAMINA_REGEN * build.regen_mult() * skills.regen_mult() * (0.5 if state in ["block", "iron"] else 1.0)
		stamina = minf(stamina + r * delta, max_stamina)
		stamina_changed.emit(stamina, max_stamina)


func spend_stamina(amount: float) -> void:
	stamina = maxf(stamina - PartyRules.stamina(amount), 0.0)
	_regen_wait = REGEN_DELAY
	stamina_changed.emit(stamina, max_stamina)


## 능력치와 질풍을 반영한 걷는 빠르기
func _speed() -> float:
	return MOVE_SPEED * build.speed_mult() * skills.speed_mult() * Weapons.stat(weapon, "speed")


## 내 무기에 맞춘 동작 값 (Weapons.move)
func _mv(move_name: String) -> Dictionary:
	return Weapons.move(weapon, move_name)


## 무기 버릇 (Weapons.WEAPONS[무기].ai)
func _style(key: String) -> float:
	return Weapons.ai(weapon, key)


func _atk_mult() -> float:
	return build.attack_time_mult() * skills.attack_mult() * _windup_scale * _weapon_tempo()


## 무기 표 ai 칸의 AI 전용 빠르기 배율 windup (플레이어 손맛은 그대로)
func _weapon_tempo() -> float:
	return 1.0 if tutor else _style("windup")


## 난이도 표(DIFFICULTY)대로 성격 수치를 바꾼다
func _apply_difficulty() -> void:
	if tutor or not DIFFICULTY.has(difficulty):
		return
	var d: Dictionary = DIFFICULTY[difficulty]
	for k in d:
		match k:
			"read":
				read_skill = clampf(read_skill + float(d.read), 0.15, 0.9)
			"windup":
				_windup_scale = float(d.windup)
			"damage":
				_damage_scale = float(d.damage)
			"special":
				_special_chance = float(d.special)
			"stun":
				_stun_scale = float(d.stun)
			"taken":
				_taken_scale = float(d.taken)
			"kite":
				_kite_scale = float(d.kite)
			"ult_sense":
				ult_sense = float(d.ult_sense)
			_:
				set(k, d[k])
	# 무기 표 ai 칸의 어려움 전용 보정 (빠른 무기는 어려움 특성과 겹쳐 유난히 세짐)
	if difficulty in ["normal", "hard"]:
		late_read *= _style("hard_late_read")
		_damage_scale *= _style("hard_damage")
		_taken_scale *= _style("hard_taken")
		combo_chance *= _style("hard_combo")


## 머리 위로 지나가는 것(낮은 신호판, 터널 천장)을 피해 잠깐 몸을 낮춘다 (RailMotion 이 부른다)
var _duck_t := 0.0


func duck(time: float) -> void:
	_duck_t = maxf(_duck_t, time)


func ducking() -> bool:
	return _duck_t > 0.0


func _process(delta: float) -> void:
	if _duck_t > 0.0:
		_duck_t -= delta
		rig.low = 1.0 if _duck_t > 0.0 else 0.0
	rig.airborne = not is_on_floor() and state not in ["climb", "grapple", "hang", "zip", "wallrun"]
	rig.vy = velocity.y
	rig.animate(delta * skills.time_mult(), global_transform.basis.inverse() * Vector3(velocity.x, 0, velocity.z))
	_update_rope()
	_update_trails()
	_skill_visuals(delta)


var _trail: SwingTrail
var _trail_l: SwingTrail
var _trail_leg: SwingTrail


## 빛 자취의 손잡이 쪽 점. 맨몸은 주먹 위아래로 폭을 준다.
func _trail_base(tip: Node3D) -> Node3D:
	if weapon != "fists":
		return SwingTrail.make_base(tip, weapon)
	var b := Node3D.new()
	b.position = tip.position + Vector3(0, 0.09, 0)
	tip.get_parent().add_child(b)
	return b


## 휘두르는 동안(맞히는 구간)만 자취를 남긴다. 던지기와 잡기는 자취 없이.
func _update_trails() -> void:
	var swinging := false
	var hand := ""
	var limb := ""
	if sm.state == "strike" and _attack != "grab":
		var data := _mv(_attack)
		swinging = not data.has("projectile")
		hand = str(data.get("hand", ""))
		limb = str(data.get("limb", ""))
	elif sm.state == "plunge":
		swinging = true
	var kicking := swinging and limb.begins_with("kick")
	var arms := swinging and not kicking
	_trail.emitting = arms and (weapon not in ["fists", "shield"] or hand != "l")
	if weapon == "shield":
		rig.set_left_shown(not shield_away())
	_trail.boost = _attack == "special"
	if _trail_l != null:
		_trail_l.emitting = arms and (weapon != "fists" or hand != "r")
		_trail_l.boost = _trail.boost
	if _trail_leg != null:
		_trail_leg.emitting = kicking


# ---------------- 판단 ----------------

func _think() -> void:
	_think_t = randf_range(0.18, 0.35)
	if tutor:
		_tutor_think()
		return
	if spar and not _spar_engaged():
		_spar_think()
		return
	if build.has("steal"):
		skills.loan = target.skills.stealable()   # 훔칠 수 있는 스킬도 내 스킬처럼 때를 봐서 쓴다
	if _think_zone():
		return
	if _fooled():
		# 분신을 진짜로 안다: 다가가서 벤다
		if _dist < float(_mv("slash1").reach) + 0.1:
			_combo_left = 0
			_start_attack("slash1")
		else:
			sm.go("approach")
			_think_t = 0.1
		return
	if _think_swap() or _think_wall():
		return
	if rides.busy() and rides.think():
		return
	if _think_vertical():
		return
	if rides.consider():
		sm.go("approach")
		return
	if not _direct:
		# 상대가 다른 층(지붕, 기둥 위)에 있으면: 갈고리가 있으면 줄을 걸어 날아가고, 아니면 길을 찾아 올라간다
		if _dy > 1.5 and _try_grapple_to_target():
			return
		sm.go("approach")
		return
	if _grab_wait > 0.0:
		_think_t = 0.1   # 잡으러 다가가는 중
		return
	if _hold_fire > 0.0:
		# 상대가 받아치기 자세다: 치면 당한다. 거리를 두고 돌며 검기를 피할 준비
		sm.go("circle")
		_think_t = minf(_hold_fire, 0.2)
		return
	if _think_skills():
		return
	if target.sm.state == "iron":
		# 상대가 철벽 중이면 때려 봐야 소용없다: 거리를 두고 돈다
		sm.go("circle")
		_strafe_dir = -1.0 if randf() < 0.5 else 1.0
		_think_t = 0.4
		return
	if stamina < 22.0:
		# 기력이 바닥났다: 물러나서 숨을 고른다
		sm.go("circle")
		_strafe_dir = -1.0 if randf() < 0.5 else 1.0
		_think_t = randf_range(0.5, 0.9)
		return
	# 상대가 막고 서 있으면: 다가가서 잡는다 (잡기는 막기를 이긴다)
	if _try_special():
		return
	if target.blocking and _dist < 3.4 and randf() < (grab_chance + mind.grab_urge() * 0.6) * minf(_style("grab"), 1.6):
		if _dist < float(_mv("grab").reach) + 0.2:
			_start_attack("grab")
		else:
			_grab_wait = 0.7
			sm.go("approach")
			_think_t = 0.12
		return
	# 상대가 잡기를 자주 쓰고 가까우면: 먼저 빠르게 찔러 끊는다 (공격은 잡기를 이긴다)
	if _dist < 2.4 and randf() < mind.grab_rate * 1.5 and not target.attack_threat():
		_combo_left = 0
		_start_attack("thrust")
		return
	var wai: Dictionary = Weapons.get_weapon(weapon).ai
	# 활: 가까이 붙으면 뒤로 빠져 거리를 벌린다 (붙으면 약하다)
	var kite := float(wai.get("kite", 0.6 if wai.has("throw") and _kite_scale > 1.0 else 0.0)) * _kite_scale
	if kite > 0.0 and _dist < 4.2 and stamina > 45.0 and is_on_floor() and randf() < 0.3 * kite:
		_dash_dir(-1.0, 0.45)
		return
	# 방패: 떨어져 있으면 방패를 던진다
	if wai.has("shield_throw") and not shield_away() and _dist > 3.8 and _dist < 13.0 and absf(_dy) < 2.0 \
			and randf() < 0.3 * float(wai.shield_throw) and _clear_line_to_target():
		_combo_left = 0
		_start_attack("charge")
		return
	# 쌍부채: 붙어서 몰아치는 상대나 공중에 뜬 상대는 돌풍으로 밀어낸다
	if wai.has("gust") and _dist < 4.0 and randf() < (0.3 if target.attack_threat() or not target.is_on_floor() else 0.07) * float(wai.gust):
		_combo_left = 0
		_start_attack("heavy")
		return
	# 사슬낫·대낫: 중간 거리면 걸어서 끌어온다
	if wai.has("chain") and _dist > (2.6 if weapon == "scythe" else 3.2) and _dist < float(_mv("heavy").reach) - 0.4 and absf(_dy) < 1.5 \
			and randf() < 0.3 * float(wai.chain) and _clear_line_to_target():
		_combo_left = 0
		_start_attack("heavy")
		return
	# 수리검·활: 멀리 있으면 던진다/쏜다 (들고 있는 만큼). 수리검은 가끔 세 장 부채꼴, 활은 자주 시위를 끝까지
	var archer := Weapons.get_weapon(weapon).has("shot")
	if wai.has("throw") and (ammo > 0 or ammo_max <= 0) and _dist > 3.2 and _dist < (30.0 if archer else 16.0) \
			and absf(_dy) < (6.0 if archer else 2.5) and randf() < 0.55 * _style("throw") and _clear_line_to_target():
		_combo_left = 0
		_start_attack("heavy" if randf() < (0.45 if archer else 0.75) else "charge")
		return
	if _think_movement():
		return
	if _chase_ranged():
		return
	var r := randf()
	if squad and squad.together() and (_press_t > 0.0 or not squad.is_faced(self)):
		r *= 0.5   # 협공: 몰아치는 중이거나 상대가 동료를 보고 있으면 망설이지 않는다
	# 거리가 좀 벌어졌으면 가끔 차지 베기로 돌진
	if _dist > 2.6 and _dist < 4.6 and randf() < charge_chance * (1.0 if r < aggression else 0.3):
		_start_attack("charge")
		return
	if _dist > 3.2 * _style("range"):
		sm.go("approach")
		return
	if r < aggression:
		if randf() < 0.15 * _style("heavy"):
			_start_attack("heavy")
			_combo_left = 0
		else:
			# 방향은 상대가 덜 막는 쪽, 지금 막고 있는 쪽은 피해서
			var dir := mind.choose_dir(target.guard_dir if target.blocking else "")
			# 무기 버릇: 창은 찌르기, 대검은 내려베기를 즐겨 쓴다 (막는 방향은 피해서)
			var guard_now := target.guard_dir if target.blocking else ""
			if guard_now != AttackDir.MID and randf() < (_style("thrust") - 1.0) * 0.3:
				dir = AttackDir.MID
			elif guard_now != AttackDir.HIGH and randf() < (_style("overhead") - 1.0) * 0.3:
				dir = AttackDir.HIGH
			_combo_left = 0
			if randf() < combo_chance * (1.0 if dir == AttackDir.SIDE else 0.7):
				# 연속기: 몇 번 이어 갈지 미리 정한다 (1~3번 더). 갈래는 이을 때마다 고른다
				var rr := randf()
				_combo_left = 1 if rr < 0.5 else (2 if rr < 0.85 else 3)
			_start_attack(_move_for_dir(dir))
	elif r < aggression + 0.25:
		sm.go("circle")
		_strafe_dir = -1.0 if randf() < 0.5 else 1.0
		_think_t = randf_range(0.5, 1.1)
	elif r < aggression + 0.33:
		_dash_dir(-0.8, 0.6)
	else:
		guard_dir = mind.guess_dir()
		_enter_block()


## 튜토리얼 상대: 적당한 거리로 다가와 서 있다가, 차례가 되면 한 방 휘두른다
func _tutor_think() -> void:
	_think_t = 0.15
	if _dist > 2.6 or not _direct:
		sm.go("approach")
		return
	sm.go("idle")
	if tutor_attacks and _tutor_cd <= 0.0 and target.sm.state not in ["special", "stagger"]:
		_combo_left = 0
		_start_attack(_move_for_dir_any(tutor_dirs.pick_random()))


## 대련 상대가 지금 덤비나: 반격이 켜져 있고 플레이어가 마당 안(같은 높이)에 있을 때
func _spar_engaged() -> bool:
	if not spar_attacks or target == null:
		return false
	var d := target.global_position - spar_home
	d.y = 0
	return d.length() < spar_radius + 1.0 and absf(_dy) < 1.6


## 대련 상대 판단: 플레이어가 가까우면 빙빙 돌거나 옆으로 피하고, 멀면 마당 안 아무 데로 걸어간다
func _spar_think() -> void:
	_think_t = randf_range(0.5, 1.3)
	var near := _dist < 6.0 and absf(_dy) < 1.6
	var r := randf()
	if near:
		if r < 0.15 and stamina > 45.0 and is_on_floor():
			_dash_dir(randf_range(-0.6, 0.2), 1.0)   # 갑자기 옆으로 피한다 (움직이는 표적)
			return
		sm.go("circle")
		if r < 0.6:
			_strafe_dir = -_strafe_dir
		_spar_goal = Vector3.ZERO
		return
	if _spar_goal == Vector3.ZERO or r < 0.35:
		var a := randf() * TAU
		_spar_goal = spar_home + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, spar_radius - 1.0)
	sm.go("approach")


## 대련 상대 움직임: 마당 밖으로 나가면 가운데로 돌아온다
func _spar_move() -> Vector3:
	_path.clear()
	var from_home := global_position - spar_home
	from_home.y = 0
	var mv := Vector3.ZERO
	if from_home.length() > spar_radius:
		mv = -from_home.normalized() * _speed()
		_face = mv.normalized()
	elif state == "circle":
		var side := Vector3(-_dir.z, 0, _dir.x)
		var keep := (_dist - 3.0) * 1.2
		mv = side * _strafe_dir * STRAFE_SPEED * build.speed_mult() + _dir * keep
		# 빙빙 돌다 마당 끝에 닿으면 반대로 돈다
		if (global_position + mv * 0.5 - spar_home).length() > spar_radius - 0.5:
			_strafe_dir = -_strafe_dir
	elif _spar_goal != Vector3.ZERO:
		var to := _spar_goal - global_position
		to.y = 0
		if to.length() < 0.8:
			_spar_goal = Vector3.ZERO
		else:
			mv = to.normalized() * _speed() * 0.85
			if _dist > 6.0:
				_face = mv.normalized()   # 멀면 가는 쪽을 본다
	return _edge_guard(mv)


## 상대가 수리검을 들고 멀리 있다: 달려가 붙고, 가끔 앞으로 대시해 거리를 확 좁힌다
func _chase_ranged() -> bool:
	if target.ammo_max <= 0 or _dist < 5.0:
		return false
	if stamina > 45.0 and is_on_floor() and randf() < 0.3:
		_dash_dir(1.0, 0.35)
		return true
	sm.go("approach")
	_think_t = 0.15
	return true


func _can_react() -> bool:
	return active and not dead and state in ["idle", "approach", "circle", "recover"]


## 상대 공격 방향 읽기: 실력(read_skill)만큼은 보고 맞히고, 나머지는 버릇으로 짐작한다
func _read_dir(actual: String) -> String:
	if actual == "":
		return guard_dir
	if randf() < read_skill:
		return actual
	return mind.guess_dir()


func _set_guard(dir: String) -> void:
	guard_dir = dir
	if state == "block":
		rig.set_pose(Weapons.body_pose(weapon, MoveSet.block_pose(guard_dir)), 22.0)


## 플레이어가 공격을 시작했을 때 (Main 이 연결해 준다)
func on_target_attack(kind: String) -> void:
	if not active or dead or tutor or _blind():
		return
	var dir: String = Weapons.move(target.weapon, kind).get("dir", "") if (MoveSet.MOVES.has(kind) or kind == "special") else ""
	if kind == "grab":
		mind.saw_grab()
	else:
		mind.saw_attack(dir)
	if kind == "special" and _answer_ult():
		return
	if kind != "grab" and Weapons.move(target.weapon, kind).has("projectile") and skills.can_use("reflect") \
			and (_can_react() or state == "block") and randf() < 0.6:
		# 던지거나 쏘려 한다: 반사 방벽을 세워 되돌려 보낸다
		await get_tree().create_timer(reaction_time * 0.6, false).timeout
		if (_can_react() or state == "block") and skills.can_use("reflect"):
			_use_reflect()
		return
	if global_position.distance_to(target.global_position) > _notice_range(kind) or _cover_mate():
		return
	# 힘을 모으던 중에 상대가 먼저 휘두르면: 모으기를 끊고 옆으로 빠진다 (차지 끊고 대시)
	if state == "windup" and _attack == "charge" and kind != "grab" and randf() < 0.55:
		combat_event.emit("상대가 차지를 끊었다!", Color(1.0, 0.7, 0.4))
		stats["charge_cancel"] = stats.get("charge_cancel", 0) + 1
		_counter_ready = true
		_dash_dir(-0.1, 1.0)
		return
	if state == "block":
		# 막는 중: 방향을 다시 읽고 맞춘다 (질주 모드면 더 빨리)
		await get_tree().create_timer(reaction_time * skills.guard_mult(), false).timeout
		if state != "block":
			return
		if skills.can_use("decoy") and kind != "grab" and randf() < 0.25:
			_use_decoy()   # 막는 척하다 분신을 남기고 빠진다
			return
		if kind == "grab":
			# 잡기다! 막고 있으면 잡힌다 → 빠져나간다
			if randf() < 0.25 + read_skill * 0.5:
				_dash_dir(-1.0, 0.4)
			return
		_set_guard(_read_dir(dir))
		return
	if not _can_react():
		return
	await get_tree().create_timer(reaction_time * skills.guard_mult(), false).timeout
	if not _can_react():
		return
	if kind == "grab":
		# 잡기는 막으면 안 된다: 뒤로 빠지거나, 가까우면 먼저 찔러 끊는다
		if randf() < 0.3 + read_skill * 0.4:
			_dash_dir(-1.0, 0.3)
		return
	guard_dir = _read_dir(dir)
	# 막기를 깨는 공격, 필살기, 잔매에 끊기지 않는 대검은 막기보다 피하는 편이 낫다
	var big := kind in ["heavy", "charge", "special"] or (Weapons.has_armor(target.weapon) and kind != "grab")
	# 상대가 자주 속이면 서둘러 막지 않는다
	var block := (block_chance + (0.25 if _alert > 0.0 else 0.0)) * (1.0 - mind.feint_rate * 0.6)
	var dodge := dodge_chance
	if skills.sprint_on:
		# 질주 모드 중엔 맞으면 크게 손해: 막거나 피하는 쪽을 더 고른다
		dodge += 0.25
		block += 0.15
	if big:
		# 막기를 깨는 공격은 막기보다 피하는 편이 낫다
		dodge += block * 0.6
		block *= 0.4
	var r := randf()
	# 특수 스킬로 받아치기: 큰 공격엔 철벽이나 점멸
	if big and skills.can_use("iron_guard") and randf() < 0.65:
		_use_iron()
		return
	if skills.can_use("blink") and randf() < (0.6 if big else 0.18):
		_blink_dodge()
		return
	if big and skills.can_use("swap") and randf() < 0.45 and _use_swap():
		return   # 큰 공격을 자리 바꾸기로 끊는다
	if skills.can_use("decoy") and randf() < (0.55 if big else 0.3):
		_use_decoy()
		return
	if skills.can_use("rewind") and big and hp < max_hp * 0.35 and randf() < 0.5:
		_use_rewind()
		return
	if skills.can_use("reflect") and randf() < (0.25 if not big else 0.12):
		_use_reflect()   # 앞에서 오는 칼을 한 번 막는다
		return
	if r < block:
		_enter_block()
	elif r < block + dodge:
		_dash_dir(-0.2, 1.0)   # 옆으로 피하기
	elif r < block + dodge + 0.1:
		_dash_dir(-1.0, 0.4)


## 이 거리 안에서 휘두르면 나를 노린 것으로 보고 막거나 피한다. 창 찌르기나 낚아채기처럼 멀리 닿는 공격은
## 그만큼 멀리서도 알아챈다 (안 그러면 긴 무기는 AI 가 못 본 채로 계속 찌를 수 있다). 날아오는 것은 on_incoming_object 가 본다
func _notice_range(kind: String) -> float:
	if kind == "special" or not MoveSet.MOVES.has(kind):
		return 3.6
	var data := Weapons.move(target.weapon, kind)
	return 3.6 if data.has("projectile") else maxf(3.6, float(data.reach) + 0.4)


## 상대 필살기를 알아보고 맞춰 피한다 (난이도 ult_sense 만큼). 대처했으면 true.
## 필살기마다 위험이 오는 때가 달라서, 그때에 맞춰 무적 대시(옆으로)를 쓴다.
func _answer_ult() -> bool:
	if ult_sense <= 0.0 or not (_can_react() or state in ["block", "windup"]) or randf() > ult_sense:
		return false
	var data: Dictionary = Weapons.move(target.weapon, "special")
	var eff := str(data.get("effect", ""))
	var wu := float(data.get("windup", 0.1))
	var act := float(data.get("active", 0.3))
	if state == "windup" and _attack != "special":
		_back_to_neutral()   # 휘두르려던 걸 거둔다 (받아치기·돌진에 맞부딪치지 않게)
	match eff:
		"vow":
			# 받아치기 자세: 치지 말고 기다렸다가, 자세가 끝나며 날아오는 검기를 옆으로 피한다
			_hold_fire = wu + act + 0.15
			_ult_dodge_later(wu + act - 0.1)
		"colossus", "snipe":
			# 모으는 필살기: 놓는 순간(on_target_ult_event)에 피한다. 그동안은 옆으로 돈다
			_hold_fire = 0.6
			sm.go("circle")
		"leap":
			_ult_dodge_later(wu + act * 0.75)
		"javelin", "bolt", "meteor":
			_ult_dodge_later(wu)
		"bulwark", "reap", "tempest":
			_ult_dodge_later(wu, 0.0)   # 곧게 오거나 크게 휩쓴다: 때맞춰 옆으로
		"dance":
			return false   # 순간이동 베기는 피할 수 없다: 예전처럼 막거나 버틴다
		_:
			# 오래 가는 필살기(회전 방벽, 끌어당김, 총 난사, 칼날 궤도): 바로 물러나며 피한다
			_ult_dodge_later(wu, -0.7)
	return true


## t초 뒤(반응 시간 빼고) 무적 대시로 피한다. back: 뒤로 빠지는 정도 (0 = 순수 옆)
func _ult_dodge_later(t: float, back := -0.25) -> void:
	await get_tree().create_timer(maxf(t - 0.06, 0.0), false).timeout
	if dead or not active or not (_can_react() or state in ["block", "dash"]):
		return
	if skills.can_use("blink") and randf() < 0.5:
		_blink_dodge()
		return
	_dash_dir(back, 1.0)


## 모으는 필살기(대검·활)를 놓았다: 반응 시간 뒤 옆으로 피한다
func on_target_ult_event(kind: String) -> void:
	if kind != "release" or ult_sense <= 0.0 or tutor or dead or not active or _blind():
		return
	_hold_fire = 0.0
	if randf() > ult_sense:
		return
	_ult_dodge_later(reaction_time + 0.02, 0.0)


# ---------------- 감정 표현 ----------------

var _emote_ms := -10000          # 마지막으로 보여 준 때 (온라인: 너무 자주 오는 것은 거른다)
var _reply_ms := -10000

## 감정 표현을 보여 준다 (AI 자신, 온라인 상대). "" 이면 멈춘다
func show_emote(id: String) -> void:
	if id == "":
		rig.stop_emote()
		var b := rig.get_node_or_null("EmoteBubble")
		if b and Time.get_ticks_msec() - _emote_ms < 1200:
			b.queue_free()
		return
	if dead or not Emote.has(id) or Time.get_ticks_msec() - _emote_ms < 300:
		return
	_emote_ms = Time.get_ticks_msec()
	rig.play_emote(id)
	Emote.bubble(rig, id)
	Emote.sound(id, self)


## 상대가 감정 표현을 했다: 떨어져 있고 한가하면 조금 뒤 받아 준다. 움직임과 판단은 그대로다
## (전역 난수는 쓰지 않는다: AI 판단의 난수 순서가 바뀌지 않게)
func on_target_emote(id: String) -> void:
	if not Emote.has(id) or tutor or dead or Time.get_ticks_msec() - _reply_ms < 5000:
		return
	_reply_ms = Time.get_ticks_msec()
	await get_tree().create_timer(0.8, false).timeout
	if dead or not is_instance_valid(target) or not _calm_for_emote():
		return
	var reply: String = Emote.REPLY[id]
	show_emote(reply)
	emoted.emit(reply)


func _calm_for_emote() -> bool:
	return state in ["idle", "approach", "circle"] and not target.attack_threat() \
			and global_position.distance_to(target.global_position) > 4.0 and not skills.cloaked()


## 플레이어가 공격을 멈췄을 때 (속임수). 자주 속이면 다음엔 덜 서둘러 막는다.
func on_target_feint() -> void:
	if tutor:
		return
	mind.saw_feint()
	stats["saw_feint"] = stats.get("saw_feint", 0) + 1
	# 속임수에 막기만 하고 서 있으면 잡힌다: 가끔 바로 막기를 풀고 반격
	if state == "block" and _dist < 2.6 and randf() < 0.4 + mind.feint_rate:
		_combo_left = 0
		_start_attack("thrust")


## 플레이어가 힘을 모으기 시작했을 때: 파고들어 끊거나, 물러난다
func on_target_charge() -> void:
	if tutor or not _can_react() or state == "recover" or _blind():
		return
	await get_tree().create_timer(reaction_time + 0.1, false).timeout
	if not _can_react():
		return
	var dist := global_position.distance_to(target.global_position)
	if dist < 3.6 and skills.can_use("iron_guard") and randf() < 0.5:
		_use_iron()
		return
	if dist < 3.6 and skills.can_use("blink") and randf() < 0.5:
		_blink_dodge()
		return
	if dist < 3.4 and randf() < aggression:
		_combo_left = 0
		_start_attack("slash1")
		combat_event.emit("끊으러 온다!", Color(1.0, 0.7, 0.4))
	elif randf() < 0.6:
		_dash_dir(-1.0, 0.5)


func _back_to_neutral() -> void:
	if tutor:
		_tutor_cd = tutor_gap
	sm.go("circle" if randf() < 0.5 else "approach")
	_strafe_dir = -1.0 if randf() < 0.5 else 1.0
	_think_t = randf_range(0.05, 0.25)
	rig.set_pose(MoveSet.BODY_POSES.guard, 10.0)
	rig.glow(rig.blade_mat.emission, 0.0)
	rig.tremble = 0.0
	rig.reach = 0.0
	rig.leg_kick = 0.0
	# 경직이 풀렸는데 상대가 이미 휘두르고 있으면: 바로 방향을 읽고 막는다 (연타에 갇히지 않게)
	if active and not tutor and target and target.attack_threat() and _dist < 3.2 \
			and randf() < block_chance + (0.3 if _alert > 0.0 else 0.1):
		guard_dir = _read_dir(target.attack_dir())
		_enter_block()


# ---------------- 행동 상태 ----------------

func _neutral_update(delta: float) -> void:
	_think_t -= delta
	if _think_t <= 0.0:
		_think()
		if state not in ["approach", "circle"]:
			return
	if spar and not _spar_engaged():
		_move = _spar_move()
		return
	if is_instance_valid(_wall_goal) and not _wall_goal.broken:
		_move = _to_wall()
		return
	if rides.busy():
		_move = rides.step(delta)
		return
	if _needs_nav():
		_move = _wall_steer(_nav_move(delta))
		return
	_path.clear()
	if _duty() == "guard":
		_move = _edge_guard(_guard_move())
		return
	if tutor and state == "idle":
		# 튜토리얼 상대: 제자리에서 거리만 맞춘다 (빙빙 돌지 않는다)
		_move = _dir * clampf((_dist - 2.2) * 1.5, -1.5, 1.5)
		_move = _edge_guard(_move)
		return
	var side := Vector3(-_dir.z, 0, _dir.x)
	if _grab_wait > 0.0:
		# 잡으려고 바짝 붙는다
		_grab_wait -= delta
		_move = _dir * _speed() * 1.2
		if _dist < float(_mv("grab").reach) and target.blocking:
			_grab_wait = 0.0
			_start_attack("grab")
		return
	if squad and squad.together() and (state == "circle" or _dist > 3.4 * _style("range")):
		_move = _edge_guard(_wall_steer(_squad_move()))
		return
	if state == "approach":
		# 멀면 달려간다 (도망치는 상대를 걸어서는 못 따라잡는다)
		var spd := _speed() if _dist < 5.5 else maxf(_speed(), RUN_SPEED * build.speed_mult() * skills.run_mult())
		_move = _dir * spd if _dist > 2.0 * _style("range") else Vector3.ZERO
	else:
		var keep := (_dist - 2.6 * _style("range")) * 1.5
		if stamina < 22.0:
			keep = (_dist - 4.0) * 1.5   # 숨 고르는 중엔 멀찍이
		_move = side * _strafe_dir * STRAFE_SPEED * build.speed_mult() * skills.speed_mult() + _dir * keep
	if squad:
		_move += squad.separation(self)
	elif team_brain:
		_move += team_brain.separation(self)
	_move = _edge_guard(_wall_steer(_move))


## 협공 움직임: 상대를 둘러싸는 내 자리로 돌아 들어간다. 도착하면 살짝 좌우로 흔들며 노려본다
func _squad_move() -> Vector3:
	var keep := 2.6 * _style("range")
	if stamina < 22.0:
		keep = maxf(keep, 4.5)   # 숨 고르는 중엔 동료에게 맡기고 멀찍이
	var to := squad.slot_move(self, keep)
	var l := to.length()
	var mv := Vector3.ZERO
	if l > 0.5:
		# 멀거나 옆뒤 자리까지 많이 돌아야 하면 달린다 (상대가 돌아서기 전에 에워싼다)
		var spd := _speed() if _dist < 5.5 and l < 1.3 else maxf(_speed(), RUN_SPEED * build.speed_mult() * skills.run_mult())
		mv = to / l * minf(spd, l * 3.0)
	else:
		mv = Vector3(-_dir.z, 0, _dir.x) * _strafe_dir * STRAFE_SPEED * 0.4 * build.speed_mult()
	return mv + squad.separation(self)


## 동료가 틈을 만들었다: 잠깐 몰아친다
func press() -> void:
	_press_t = 1.2
	if state in ["approach", "circle"]:
		_think_t = minf(_think_t, randf_range(0.0, 0.12))


## 협공: 상대가 나 말고 동료를 노리고 휘두른다. 막지 않고 빈틈을 친다. 그렇게 했으면 true
func _cover_mate() -> bool:
	if squad == null or not squad.together() or squad.is_faced(self):
		return false
	if randf() < squad.cover_chance():
		stats["cover"] = stats.get("cover", 0) + 1
		press()
	return true


## 준비 동작 길이 (칼이 닿기까지) 어림
func _windup_guess(kind: String) -> float:
	return maxf(float(_mv(kind).ai_windup) * _atk_mult(), MIN_WINDUP)


func _start_attack(kind: String) -> void:
	if spar and not _spar_engaged():
		_back_to_neutral()   # 대련 상대는 (반격을 켜지 않으면) 때리지 않는다
		return
	if _mv(kind).has("projectile") and ammo_max > 0 and ammo <= 0:
		kind = "slash1"   # 수리검이 떨어졌다: 손에 쥔 칼날로 벤다
	if needs_shield(_mv(kind)):
		kind = "slash1"   # 방패가 아직 날아가 있다
	if stamina < float(_mv(kind).cost) * 0.5:
		_back_to_neutral()
		return
	if squad:
		# 협공: 동료의 칼과 같은 순간에 닿지 않게 엇박자로 들어간다. 지금 안 되면 자리를 잡고 곧 다시 노린다
		var w := _windup_guess(kind)
		if not squad.may_start(self, kind, w):
			_combo_left = 0
			_back_to_neutral()
			return
		squad.started(self, kind, w)
	_attack = kind
	if kind == "slash1":
		_chain_landed = 0
	_grab_wait = 0.0
	_feint_checked = false
	_late_checked = false
	stats["move_" + kind] = stats.get("move_" + kind, 0) + 1
	sm.go("windup")


## 방향에 맞는 공격 동작
func _move_for_dir(dir: String) -> String:
	if Weapons.fixed_combo(weapon):
		return "slash1"   # 망치: 늘 첫 타부터
	return _move_for_dir_any(dir)


static func _move_for_dir_any(dir: String) -> String:
	match dir:
		AttackDir.HIGH:
			return "overhead"
		AttackDir.MID:
			return "thrust"
	return "slash1"


## 지금 준비 중인 공격의 방향 (화면 표시와 점검용). 잡기는 "grab".
func attack_dir() -> String:
	if state not in ["windup", "strike"]:
		return ""
	if _attack == "grab":
		return "grab"
	return _mv(_attack).get("dir", "")


## 공격 준비가 얼마나 됐나 (0~1, 휘두르는 중이면 1)
func windup_progress() -> float:
	if state == "strike":
		return 1.0
	if state != "windup":
		return 0.0
	return clampf(_state_t / maxf(_windup_len, 0.01), 0.0, 1.0)


## 잡기를 끊을 수 있는 공격 중인가
func attack_threat() -> bool:
	return state in ["windup", "strike"] and _attack != "grab"


func _windup_enter(_d: Dictionary) -> void:
	_hit_done = false
	skills.break_cloak()   # 휘두르면 투명이 풀린다
	var data: Dictionary = _mv(_attack)
	if _attack == "special" and data.effect == "quake" and is_on_floor():
		velocity.y = 5.0   # 뛰어올랐다 내리찍는다
	spend_stamina(float(data.cost))
	# 자꾸 피하면 일부러 한 박자 늦게 휘두르기도 한다
	_windup_len = data.ai_windup * _atk_mult() + randf() * 0.12 * mini(_dodged_by_target, 3)
	# 사람이 보고 막을 수 있게 준비 동작은 최소 MIN_WINDUP 초 (빠른 무기 + 어려움 + 빨라지는 스킬이 겹쳐도)
	# (반격처럼 원래 아주 빠르게 만든 동작은 빼고)
	if float(MoveSet.MOVES.get(_attack, {}).get("ai_windup", 1.0)) >= MIN_WINDUP:
		_windup_len = maxf(_windup_len, MIN_WINDUP)
	if tutor:
		_windup_len = data.ai_windup * _atk_mult() * TUTOR_SLOW
	rig.set_pose(data.body.windup, 2.5 / (data.ai_windup * _atk_mult()), str(data.get("hand", "")))
	_kick_pose(data, 0.5)
	var col := Color(1.0, 0.55, 0.1)
	if data.warn == "heavy":
		col = Color(1.0, 0.15, 0.1)
	if _attack == "special":
		col = Color(1.0, 0.8, 0.15)   # 금빛 = 필살기: 막기보다 피하라
		combat_event.emit("상대 필살기: %s!" % data.name, Color(1.0, 0.8, 0.3))
	if _attack == "counter":
		col = Color(0.4, 0.8, 1.0)
	if _attack == "grab":
		col = Color(0.8, 0.35, 1.0)   # 보랏빛 = 잡기: 막지 말고 때리거나 피하라
		rig.reach = 1.0
	rig.glow(col, 0.0)
	if _is_ult(data):
		_ult_windup_enter(data)
	if _attack == "special":
		_play("warn_special")
	elif _attack == "grab":
		_play("warn_grab")
	else:
		_play("warn_heavy" if data.warn == "heavy" else "warn_light")
	attack_began.emit(_attack, _windup_len)


## 준비가 끊기면 (맞거나 피하거나) 활 시위를 놓는다
func _windup_exit() -> void:
	if not rig.bow_model.is_empty() and sm.state != "strike":
		Weapons.set_bow_draw(rig.bow_model, 0.0)
	rig.bow_draw = 0.0


func _windup_update(_delta: float) -> void:
	var data: Dictionary = _mv(_attack)
	_turn_speed = WINDUP_TURN_SPEED
	if _is_ult(data):
		_ult_windup_update(data, _delta)
	var k := clampf(_state_t / (_windup_len if tutor else data.ai_windup * _atk_mult()), 0.0, 1.0)
	rig.glow(rig.blade_mat.emission, k * k * 3.5)
	if not rig.bow_model.is_empty():
		# 활: 시위를 당긴다
		var dk := k * (1.0 if _attack == "charge" else 0.6) if data.has("projectile") or _attack == "special" else 0.0
		rig.bow_draw = dk
		Weapons.set_bow_draw(rig.bow_model, dk)
	if _attack == "charge":
		# 힘을 모으며 천천히 다가온다
		rig.tremble = k
		_move = _dir * 1.4 if _dist > 2.2 else Vector3.ZERO
	elif _attack in ["run_thrust", "sweep"] and is_on_floor():
		# 달려들며 찌르기 / 미끄러져 들어오며 다리 베기
		_move = _dir * (RUN_SPEED if _attack == "run_thrust" else SLIDE_SPEED) if _dist > 1.6 else _dir * 2.0
		rig.low = 1.0 if _attack == "sweep" else 0.0
	elif _attack == "air_slash" and not is_on_floor():
		_move = _dir * 5.0 if _dist > 1.4 else Vector3.ZERO
	else:
		_move = _dir * 0.6 if _dist > 1.6 else Vector3.ZERO
	# 속임수: 준비가 반쯤 됐을 때 한 번 정한다
	if not _feint_checked and not tutor and _state_t >= _windup_len * 0.45:
		_feint_checked = true
		if _try_feint():
			return
	if late_read > 0.0 and not _late_checked and not tutor and _state_t >= _windup_len * 0.55 and _try_late_read():
		return
	if _state_t >= _windup_len:
		sm.go("strike")


## 상대가 내 공격 방향에 맞춰 막고 있으면: 방향을 바꾸거나, 잡기로 바꾸거나, 멈춘다.
## 잘 막는 상대일수록 자주 쓴다. 바꾼 뒤에도 보고 막을 시간은 남겨 둔다.
func _try_feint() -> bool:
	if _attack in ["counter", "grab", "special"] or float(_mv(_attack).get("pull", 0.0)) > 0.0:
		return false   # 사슬 끌어오기는 속이지 않는다 (던지면 끝)
	var chance := feint_chance * (0.4 + mind.feint_urge())
	var reading := target.blocking and AttackDir.blocks(target.guard_dir, attack_dir())
	if reading:
		chance += 0.25
	if randf() >= chance:
		return false
	stats["feint"] = stats.get("feint", 0) + 1
	var r := randf()
	if target.blocking and _dist < float(_mv("grab").reach) + 0.6 and r < 0.5:
		# 휘두르는 척하다 잡기
		stats["feint_grab"] = stats.get("feint_grab", 0) + 1
		_start_attack("grab")
		_feint_checked = true
		return true
	if r < 0.85 and _attack != "charge":
		# 방향 바꾸기: 다른 방향으로 다시 준비한다 (조금 짧게)
		var old := attack_dir()
		var dir := old
		for i in 4:
			dir = mind.choose_dir(target.guard_dir if target.blocking else old)
			if dir != old:
				break
		if dir == old:
			return false
		stats["feint_switch"] = stats.get("feint_switch", 0) + 1
		_combo_left = 0
		_attack = _move_for_dir_any(dir)
		_feint_checked = true
		var data: Dictionary = _mv(_attack)
		_windup_len = maxf(data.ai_windup * _atk_mult() * 0.75, 0.32)
		sm.time = 0.0
		rig.set_pose(data.body.windup, 3.0 / _windup_len, str(data.get("hand", "")))
		_kick_pose(data, 0.5)
		_play("feint")
		_play("warn_light", -2.0)
		attack_began.emit(_attack, _windup_len)
		return true
	# 멈추고 물러난다 (헛막기를 유도)
	stats["feint_stop"] = stats.get("feint_stop", 0) + 1
	if _attack == "charge":
		# 차지를 끊고 옆으로 대시
		_counter_ready = false
		_dash_dir(0.3, 1.0)
	else:
		_back_to_neutral()
	return true


## 어려움: 상대가 내 공격을 보고 미리 막기를 올리면(튕겨내기를 노리면), 휘두르기 직전에
## 막는 쪽을 피해 방향을 틀거나, 붙어 있으면 잡기로 바꾼다. 바꾼 뒤엔 짧게 다시 준비한다.
## 그래서 '보자마자 막기'만으로는 못 이기고, 끝까지 보고 막거나 피해야 한다.
func _try_late_read() -> bool:
	if not target.blocking or _attack in ["counter", "grab", "special"] or float(_mv(_attack).get("pull", 0.0)) > 0.0 \
			or _mv(_attack).has("projectile"):
		return false
	_late_checked = true
	if randf() >= late_read:
		return false
	stats["late_read"] = stats.get("late_read", 0) + 1
	if _dist < float(_mv("grab").reach) + 0.3 and randf() < 0.25:
		stats["late_grab"] = stats.get("late_grab", 0) + 1
		_start_attack("grab")
		_late_checked = true
		_feint_checked = true
		_windup_len = 0.26
		attack_began.emit(_attack, _windup_len)
		return true
	var dir := AttackDir.SIDE
	for i in 4:
		dir = mind.choose_dir(target.guard_dir)
		if not AttackDir.blocks(target.guard_dir, dir):
			break
	if AttackDir.blocks(target.guard_dir, dir):
		return false
	stats["late_switch"] = stats.get("late_switch", 0) + 1
	_combo_left = 0
	_attack = _move_for_dir_any(dir)
	var data: Dictionary = _mv(_attack)
	_windup_len = maxf(data.ai_windup * _atk_mult() * 0.5, 0.24)
	sm.time = 0.0
	rig.set_pose(data.body.windup, 3.0 / _windup_len, str(data.get("hand", "")))
	_kick_pose(data, 0.5)
	_play("feint")
	attack_began.emit(_attack, _windup_len)
	return true


func _strike_enter(_d: Dictionary) -> void:
	var data: Dictionary = _mv(_attack)
	if float(data.get("hop", 0.0)) > 0.0 and is_on_floor():
		velocity.y = float(data.hop) * 0.8
	_strike_i = 0
	_strike_extra = {}
	_yank_hit = false
	_yank_miss = false
	_yank_done = false
	if data.get("chain", false) or (_attack == "special" and str(data.effect) == "yank"):
		_throw_chain_fx(float(data.reach), float(data.active), float(data.ai_recover) * 0.5)
	if _attack == "special":
		_special_strike(data)
	rig.set_pose(data.body.strike, 30.0, str(data.get("hand", "")))
	if _is_ult(data):
		_ult_strike(data)
	if data.get("gust", false):
		WeaponKit.gust_fx(get_parent(), global_position + Vector3.UP * 1.25 - global_transform.basis.z * 0.7, -global_transform.basis.z,
				float(data.reach), _attack == "charge", build.paint.trail)
	if data.has("hook_away"):
		WeaponKit.hook_fx(get_parent(), global_position + Vector3.UP * 1.1, -global_transform.basis.z, float(data.reach), float(data.active) * 1.4, build.paint.trail)
	_kick_pose(data, 1.0)
	if not rig.bow_model.is_empty():
		Weapons.set_bow_draw(rig.bow_model, 0.0)
		rig.bow_draw = 0.0
	rig.tremble = 0.0
	if _attack == "special":
		_play("sp_" + str(data.effect))
	elif _attack == "grab":
		_play("grab_whoosh")
	elif data.has("projectile"):
		_play(_shot_sound())
	else:
		_play(_wsnd("swing_heavy" if _attack in ["heavy", "charge", "slash3", "spin", "cleave", "pierce"] else "swing"))
	if data.has("projectile"):
		# 수리검 던지기: 휘두르지 않고 날려 보낸다
		_hit_done = true
		var pr: Dictionary = data.projectile
		var n := use_ammo(int(pr.count))
		var lv := _shot_level()
		var spd := lerpf(float(pr.speed), float(pr.get("speed_max", pr.speed)), lv if lv >= 0.0 else 0.7)   # AI 는 70% 쯤 당겨 쏜다
		_throw_projectiles(data, n, float(pr.spread) * float(n) / float(maxi(int(pr.count), 1)), spd, float(pr.get("homing", 0.0)), -1, ammo_max > 0)


func _strike_update(_delta: float) -> void:
	var data: Dictionary = _mv(_attack)
	_turn_speed = 0.5
	_move = -global_transform.basis.z * float(data.lunge) if _dist > 1.3 else Vector3.ZERO
	if data.has("rush") and not _hit_done and _dist > 1.2:
		_move = -global_transform.basis.z * float(data.rush)
	if data.get("gust", false) and _ult_live():
		stats["deflect"] = stats.get("deflect", 0) + WeaponKit.deflect(self, global_position + Vector3.UP * 1.3, -global_transform.basis.z, float(data.reach) + 1.0)
	if _attack in ["run_thrust", "sweep"] and _dist > 1.3:
		_move = -global_transform.basis.z * (RUN_SPEED if _attack == "run_thrust" else SLIDE_SPEED) * 0.7
	if _attack == "special" and data.effect in ["rush", "takedown"] and not _hit_done:
		_move = -global_transform.basis.z * float(data.rush_speed)
		_turn_speed = 1.5
	if _attack == "special" and data.effect in ["flurry", "storm", "volley"]:
		_special_multi(data)
	if _attack == "special" and data.effect == "yank":
		_yank_update(data)
	if _is_ult(data):
		_ult_strike_update(data, _delta)
	if not _hit_done:
		if _attack == "grab":
			_try_grab(data)
		else:
			_try_hit(data)
	if _state_t >= data.active and not _ult_hold:
		if not _hit_done:
			# 빗나갔다 — 막 대시로 피한 거라면 플레이어에게 반격 기회
			if target.notify_whiff(self):
				_dodged_by_target += 1
		sm.go("recover")


func _recover_enter(_d: Dictionary) -> void:
	rig.low = 0.0
	rig.leg_kick = 0.0


func _recover_update(delta: float) -> void:
	var data: Dictionary = _mv(_attack)
	_turn_speed = 3.0
	rig.glow(rig.blade_mat.emission, move_toward(rig.glow_energy(), 0.0, delta * 10.0))
	var nxt := ""
	if _combo_left > 0:
		# 연속기 갈래: 상대가 막고 있는 방향은 피해서 고른다 (MoveSet.combo_next)
		var guard_now := target.guard_dir if target.blocking else ""
		nxt = MoveSet.combo_next(data, mind.choose_dir(guard_now))
	var rec: float = data.ai_recover * _atk_mult()
	if _attack == "special" and _yank_miss:
		rec = float(data.get("ai_miss_recover", rec))
	if _attack == "special" and str(_ult.get("stage", "")) == "miss":
		rec = float(data.get("ai_miss_recover", rec))   # 백열 연권 빗나감: 빈틈   # 사슬이 빗나갔다: 감아 들이는 동안 빈틈
	if _combo_left > 0 and nxt != "" and _state_t >= rec * 0.35 and _dist < float(data.reach) + 0.9:
		_combo_left -= 1
		_start_attack(nxt)
	elif _state_t >= rec:
		_combo_left = 0
		_back_to_neutral()


func _enter_block() -> void:
	sm.go("block")


func _block_enter(_d: Dictionary) -> void:
	rig.set_pose(Weapons.body_pose(weapon, MoveSet.block_pose(guard_dir)), 22.0 / skills.guard_mult())
	rig.glow(rig.blade_mat.emission, 0.0)


func _block_update(_delta: float) -> void:
	_move = -_dir * 0.8 if _dist < 2.2 else Vector3.ZERO
	if _state_t >= 0.75 and not target.is_attacking():
		_back_to_neutral()


## back: 앞(+)/뒤(-) 비율, side: 옆 비율
func _dash_dir(back: float, side_amt: float) -> void:
	if stamina < DASH_COST * build.dash_cost_mult() * 0.5:
		# 기력이 없어 대시를 못 한다: 대신 막는다
		_enter_block()
		return
	var side := Vector3(-_dir.z, 0, _dir.x) * (1.0 if randf() < 0.5 else -1.0)
	sm.go("dash", {"vec": (_dir * back + side * side_amt).normalized()})


func _dash_enter(d: Dictionary) -> void:
	var v: Vector3 = d.vec
	_push = v * 11.0 * build.dash_mult()
	_iframes = DASH_IFRAMES
	if v.length() > 0.5:
		spend_stamina(DASH_COST * build.dash_cost_mult())
	_counter_ready = false
	rig.set_pose(MoveSet.BODY_POSES.guard, 12.0)
	rig.dash_pulse(global_transform.basis.inverse() * v)
	rig.glow(rig.blade_mat.emission, 0.0)
	rig.tremble = 0.0
	_play("dash")


func _dash_update(_delta: float) -> void:
	if _state_t >= DASH_TIME:
		if _counter_ready and _dist < 3.4:
			# 피한 직후 반격
			_counter_ready = false
			_combo_left = 0
			_start_attack("counter")
		else:
			_back_to_neutral()


func _stagger_enter(d: Dictionary) -> void:
	_stagger_time = d.time
	rides.stop()
	rig.low = 0.0
	_combo_left = 0
	_grab_wait = 0.0
	rig.reach = 0.0
	rig.leg_kick = 0.0
	rig.tremble = 0.0
	rig.glow(rig.blade_mat.emission, 0.0)
	if d.get("big", true):
		rig.set_pose(MoveSet.BODY_POSES.stagger, 14.0)


func _stagger_update(_delta: float) -> void:
	_turn_speed = 0.0
	if _state_t >= _stagger_time:
		_back_to_neutral()


func _stagger(t: float, big: bool = true) -> void:
	if squad:
		squad.call_press(self)   # 내가 휘청이면 동료가 대신 몰아쳐 구해 준다
	sm.go("stagger", {"time": t * build.stun_mult() * _stun_scale, "big": big})


# ---------------- 길찾기와 벽 오르기 ----------------

## 상대에게 곧장 걸어갈 수 있나: 같은 층(높이 차 작음)이고, 같은 구역이고, 사이에 벽이 없으면.
func _check_direct() -> bool:
	if arena == null:
		return true
	if target.is_hanging() and _dist < 3.5 and _dy > -2.4:
		return true
	if absf(_dy) > 1.0:
		return false
	# 바로 옆이고 사이에 디딜 바닥이 있으면 구역이 달라도(비탈길, 이음 다리) 곧장 싸운다. 안 그러면 두 AI 가
	# 서로의 자리로 길을 찾아가며 비탈길에서 스쳐 지나가기만 되풀이한다
	var beside := _dist < 2.4 and vkit.ground_near((global_position + target.global_position) * 0.5, 0.9)
	if not beside:
		if arena.area_of(global_position) != arena.area_of(target.global_position):
			return false
		if not arena.walk_clear(global_position, target.global_position):
			return false   # 사이에 바닥이 끊겨 있다 (열차 칸 사이): 이음 통로로 돌아간다
	_ray.from = global_position + Vector3.UP * 0.6
	_ray.to = target.global_position + Vector3.UP * 0.6
	var skip: Array[RID] = [get_rid(), target.get_rid()]
	for w in SkillWall.all(self):
		skip.append(w.get_rid())   # 세워 둔 벽은 길찾기가 아니라 _think_wall 이 다룬다
	_ray.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## 길목 점을 따라 움직일 방향. 벽 오르기/점프가 필요한 곳에서는 그 동작을 시작한다.
func _nav_move(delta: float) -> Vector3:
	_repath_t -= delta
	if _riding_lift() and _path_i < _path.size() and _path[_path_i].kind == "lift":
		_repath_t = maxf(_repath_t, 0.3)   # 발판을 타고 있는 동안에는 길을 다시 찾지 않는다
	if _flying:
		_repath_t = maxf(_repath_t, 0.3)   # 바람 발판으로 날아가는 중에도
		_stuck_t = 0.0
	if _path_i < _path.size() and _path[_path_i].kind == "hop" and not is_on_floor():
		_repath_t = maxf(_repath_t, 0.2)   # 틈을 건너뛰는 중에도
	if _repath_t <= 0.0 or _path_i >= _path.size():
		_repath_t = 0.6
		_path = arena.find_path(global_position, _nav_goal(), traits.get("wall_climb", false))
		# 길이 너무 멀면 갈고리로 지름길
		if _path.size() > 6 and _try_grapple_to_target():
			return Vector3.ZERO
		_path_i = 1 if _path.size() > 1 else 0
	if _path.is_empty():
		# 갈 길이 없다 (벽을 못 타는데 상대가 기둥 위에 있다 등): 아래에서 기다리며 맴돈다
		return Vector3(-_dir.z, 0, _dir.x) * _strafe_dir * STRAFE_SPEED * 0.5
	var wp: Dictionary = _path[mini(_path_i, _path.size() - 1)]
	var p: Vector3 = wp.pos
	var to := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	var hd := to.length()
	var dy := p.y - global_position.y
	# 도착하면 다음 점으로
	if hd < 0.8 and dy < 0.6 and dy > -1.2:
		_path_i += 1
		if _path_i >= _path.size():
			_repath_t = 0.0
			return _dir * MOVE_SPEED
		wp = _path[_path_i]
		p = wp.pos
		to = Vector3(p.x - global_position.x, 0, p.z - global_position.z)
		hd = to.length()
		dy = p.y - global_position.y
	var dir := to / maxf(hd, 0.001)
	_face = dir
	_check_stuck(delta)
	var special = _nav_special(wp, dir, hd)
	if special != null:
		return special
	match wp.kind:
		"climb":
			if dy > 0.6 and hd < 1.9 and is_on_floor():
				sm.go("climb", {"top": p.y, "dir": dir})
				return Vector3.ZERO
		"jump":
			if dy > 0.4 and hd < 2.2 and is_on_floor():
				velocity.y = 6.3
				_dj_pending = skills.has("double_jump") and dy > 1.4
		"hop":
			# 틈 건너뛰기 (열차 지붕 ↔ 옆 화물차): 가장자리에서 뛰어 건너편까지 곧장 간다
			if hd > 1.4 and is_on_floor():
				velocity.y = 6.3
			return dir * maxf(_speed(), 5.0)
	return dir * _speed() * (1.15 if not _direct else 1.0)


## 오래 제자리면 (모서리에 걸림) 한 번 뛰고 길을 다시 찾는다
func _check_stuck(delta: float) -> void:
	_stuck_t += delta
	if _stuck_t < 1.2:
		return
	if global_position.distance_to(_stuck_pos) < 0.4 and is_on_floor():
		velocity.y = 5.5
		_repath_t = 0.0
		stats["unstuck"] = stats.get("unstuck", 0) + 1
		_stuck_n += 1
		if _stuck_n >= 2:
			# 뛰어도 그대로면 (낮은 천장 밑 모서리 등에 끼임): 뒤로 비스듬히 물러났다가 다시 간다. 좌우는 번갈아.
			var side := Vector3(-_face.z, 0, _face.x) * (1.0 if _stuck_n % 2 == 0 else -1.0)
			_push = (-_face + side).normalized() * 6.0
		if _stuck_n >= 3:
			# 그래도 꼼짝 않으면 몸이 바닥 이음매에 박힌 것: 살짝 들어 올려 빼낸다
			global_position += Vector3.UP * 0.15 + (-_face) * 0.2
	else:
		_stuck_n = 0
	_stuck_t = 0.0
	_stuck_pos = global_position


func _climb_enter(d: Dictionary) -> void:
	_climb_top = d.top
	_climb_dir = d.dir
	rig.set_pose(MoveSet.BODY_POSES.climb, 10.0)
	rig.glow(rig.blade_mat.emission, 0.0)
	rig.tremble = 0.0
	_play("climb")


func _climb_update(_delta: float) -> void:
	var t: Dictionary = MoveSet.TRAVERSAL.wall_climb
	_face = _climb_dir
	_turn_speed = 12.0
	_move = _climb_dir * 2.0
	velocity.y = float(t.speed) * 0.9
	if global_position.y >= _climb_top + 0.05:
		# 꼭대기: 짚고 올라선다
		velocity.y = 3.0
		_push = _climb_dir * 4.0
		_path_i += 1
		_back_to_neutral()
		if _after_climb_attack != "":
			# 난간에서 뛰어오르며 벤다
			var follow := _after_climb_attack
			_after_climb_attack = ""
			_combo_left = 0
			_start_attack(follow)
			return
		sm.go("approach")
		return
	# 벽에 안 붙었거나 너무 오래 걸리면 포기 (떨어진다)
	var near_top := global_position.y > _climb_top - 0.7
	if (_state_t > 0.35 and not is_on_wall() and not near_top) or _state_t > 3.0:
		velocity.y = 0.0
		_repath_t = 0.0
		_back_to_neutral()


# ---------------- 공격 맞히기 ----------------

func _try_hit(data: Dictionary) -> void:
	if _try_smash(data) or _hit_wall(data):
		return
	if _fooled():
		# 분신을 벴다: 분신이 깨지고 나는 빈틈을 보인다 (Decoy.take_hit → decoy_trapped)
		if _dist <= float(data.reach) + 0.3:
			_hit_done = true
			target.decoy.take_hit({"damage": 0}, _dir, self)
		return
	var reach_dy := 2.4 if target.is_hanging() else 1.4
	if _dist > float(data.reach) + 0.15 or absf(_dy) > reach_dy:
		return
	var facing := -global_transform.basis.z
	facing.y = 0
	if facing.normalized().dot(_dir) < (0.25 if data.has("wide") else HIT_ANGLE if data.get("effect", "") != "whirl" else -1.0) and not data.has("sweep_dot"):
		return
	if data.get("ground_only", false) and not target.is_on_floor():
		return   # 땅을 타고 퍼지는 충격파: 뛰어오르면 피한다
	_hit_done = true
	var info := {
		"move": _attack, "damage": int(round(float(data.damage) * float(data.get("hits", 1)) * build.damage_mult() * vkit.damage_mult() * _damage_scale)) + randi_range(-2, 2),
		"power": vkit.powered(),
		"react": data.react, "guard": data.get("ai_guard", data.guard),
		"pressure": build.guard_pressure() * Weapons.stat(weapon, "pressure"),
		"push_add": data.get("push_add", 0.0), "push": data.get("push", 0.0), "lift": data.get("lift", 2.0),
		"dir": data.get("dir", ""), "knockdown": data.get("knockdown", false),
	}
	if float(data.get("pull", 0.0)) > 0.0:
		info.pull = float(data.pull)
	WeaponKit.hook_bonus(data, target, _dir, info)
	var slam := Weapons.slam_bonus(weapon, _attack, _chain_landed)
	if not slam.is_empty():
		info.damage = int(round(float(info.damage) * float(slam.damage_mult)))
		if slam.has("guard"):
			info.guard = slam.guard
			info.knockdown = true
	info.merge(_strike_extra, true)
	var result := target.hit_by(info, self)
	_attack_answer(result, info)


## 휘두른 칼의 결과에 따라 내 쪽 반응 (튕겨 나옴, 게이지). 온라인 상대("pending")는 결과가 온 뒤 net_result 가 부른다
func _attack_answer(result: String, info: Dictionary) -> void:
	if result == "pending":
		return
	if result in ["blocked", "parried"] and _mv(_attack).get("gust", false):
		mind.my_attack_result(info.dir, result)
		return   # 바람은 막혀도 부채가 튕기지 않는다
	if result in ["hit", "wrong_guard"] and _attack in ["slash1", "slash2"] and Weapons.fixed_combo(weapon):
		_chain_landed += 1
	if result in ["hit", "guard_broken", "wrong_guard"] and _attack != "special":
		add_gauge(info.damage * Weapons.GAUGE.dealt)
	mind.my_attack_result(info.dir, result)
	stats["res_" + result] = stats.get("res_" + result, 0) + 1
	if squad and result in ["hit", "guard_broken"]:
		squad.call_press(self)   # 틈이 생겼다: 동료가 바로 이어 들어온다
	match result:
		"parried":
			# 맨몸 격투(호신술)에 튕겨나면 더 오래 굳는다
			_stagger(0.75 * Weapons.stat_or(target.weapon, "parry_stun", 1.0))
			combat_event.emit("반격 기회!", Color(0.55, 0.85, 1.0))
		"blocked":
			# 완벽 막기를 당했다: 칼이 튕겨 잠깐 휘청한다
			_push = -_dir * float(MoveSet.REACTIONS.recoil.push) * 2.0
			_combo_left = 0
			if _attack != "special":
				_stagger(MoveSet.REACTIONS.recoil.time, false)
		"dodged":
			_dodged_by_target += 1
		"guard_broken", "hit", "wrong_guard":
			Fx.impact(get_parent(), target.global_position + Vector3(0, 1.3, 0), _dir + Vector3.UP * 0.3,
					Color(0.75, 0.1, 0.08), 14)
			# 맞는 순간 멈춤: 맞는 쪽도 '쿵' 느끼게 (때릴 때보다 조금 짧게)
			_hitstop(str(info.react) == "stagger" or _attack == "special")


## 맞는 순간 멈춤은 화면 전체가 멈추는 것이라, 이 컴퓨터의 사람이 맞았을 때만 (AI 끼리 싸울 땐 멈추지 않는다)
func _hitstop(big: bool) -> void:
	if target is Player:
		Fx.hitstop(self, Weapons.hitstop_time(weapon, big) * 0.8)


## 온라인 2대2: 내 공격이 다른 컴퓨터의 상대에게 어떻게 됐나 (TeamMatch 가 부른다)
func net_result(kind: String, result: String, info: Dictionary, body: Node3D) -> void:
	if dead or result == "none":
		return
	if kind == "grab":
		_grab_answer(result)
		return
	match str(info.get("move", "")):
		"special":
			if str(_mv("special").effect) == "yank" and _attack == "special" and not _yank_done:
				_yank_answer(result)
			else:
				_ult_landed(result, body, info)
		"plunge":
			if result == "dodged":
				_dodged_by_target += 1
		_:
			_attack_answer(result, info)


# ---------------- 잡기 ----------------

func _try_grab(data: Dictionary) -> void:
	if _dist > float(data.reach) + 0.2 or absf(_dy) > 1.2:
		return
	var facing := -global_transform.basis.z
	facing.y = 0
	if facing.normalized().dot(_dir) < 0.4 or SkillWall.between(self, target) != null:
		return
	_hit_done = true
	rig.reach = 0.0
	var info := {"damage": int(round(float(data.damage) * build.damage_mult() * _damage_scale)), "react": "thrown",
			"throw": _throw_dir() * float(data.throw_speed) + Vector3.UP * float(data.throw_up)}
	var result := target.take_grab(info, self)
	_grab_answer(result)


func _grab_answer(result: String) -> void:
	stats["grab_" + result] = stats.get("grab_" + result, 0) + 1
	match result:
		"thrown":
			_play("throw")
			combat_event.emit("상대가 잡아 던졌다!", Color(1.0, 0.45, 0.8))
		"beaten", "blocked":
			_stagger(MoveSet.REACTIONS.grab_fail.time)
			_push = -_dir * float(MoveSet.REACTIONS.grab_fail.push)
		"clash":
			_play("grab_clash")
			_stagger(MoveSet.REACTIONS.recoil.time, false)
			_push = -_dir * 3.0


## 던질 방향: 상대 뒤쪽 가운데 + 양옆으로 비스듬히 중에서, 벽에 부딪히거나 낭떠러지로 떨어지는 쪽
func _throw_dir() -> Vector3:
	var best := _dir
	var best_score := 0.0
	var space := get_world_3d().direct_space_state
	var from := target.global_position + Vector3.UP * 1.0
	_ray.exclude = [get_rid(), target.get_rid()]
	for deg in [0.0, -40.0, 40.0, -75.0, 75.0]:
		var c := _dir.rotated(Vector3.UP, deg_to_rad(deg))
		var score := 0.0
		_ray.from = from
		_ray.to = from + c * 3.2
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.4:
			score = 2.0 + (3.2 - from.distance_to(hit.position))   # 벽꽝
		else:
			# 2.5m 앞에 발 디딜 곳이 없으면 낭떠러지
			_ray.from = from + c * 2.5
			_ray.to = _ray.from + Vector3.DOWN * 3.0
			if space.intersect_ray(_ray).is_empty():
				score = 4.0
		score -= absf(deg) / 150.0
		if score > best_score:
			best_score = score
			best = c
	return best


## 상대가 나를 잡았을 때. 결과: "thrown", "beaten", "clash", "dodged", "blocked"
func take_grab(info: Dictionary, attacker: Node3D) -> String:
	if passes(attacker):
		return "none"
	last_hit_by = attacker
	var before := hp
	var r := _take_grab(info, attacker)
	party_hit(before - hp, attacker, info)
	stats["got_grab_" + r] = stats.get("got_grab_" + r, 0) + 1
	return r


func _take_grab(info: Dictionary, attacker: Node3D) -> String:
	if dead:
		return "none"
	if _iframes > 0.0:
		_counter_ready = true
		combat_event.emit("상대가 잡기를 피했다!", Color(1.0, 0.7, 0.4))
		return "dodged"
	if state == "iron":
		combat_event.emit("철벽은 잡히지 않는다", Color(1.0, 0.85, 0.4))
		return "blocked"
	if state == "windup" and _attack == "grab":
		_stagger(MoveSet.REACTIONS.recoil.time, false)
		_push = (global_position - attacker.global_position).normalized() * 3.0
		return "clash"
	if attack_threat():
		combat_event.emit("상대가 휘둘러 잡기를 끊었다!", Color(1.0, 0.55, 0.35))
		return "beaten"
	var dir := global_position - attacker.global_position
	dir.y = 0
	dir = dir.normalized()
	_apply_damage(int(info.damage), dir, true, "grab")
	if not dead:
		_stagger(MoveSet.REACTIONS.thrown.time)
		apply_throw(info.throw)
	return "thrown"


## 던져진다: 날아가는 동안 벽에 세게 부딪히면 '벽꽝'
func apply_throw(vec: Vector3) -> void:
	_thrown_t = float(MoveSet.THROW.slam_time)
	if has_method("apply_knockback"):
		call("apply_knockback", vec)
	else:
		_push = Vector3(vec.x, 0, vec.z)
		velocity = vec


func _wall_slam() -> void:
	_thrown_t = 0.0
	_push = Vector3.ZERO
	var dmg := int(MoveSet.THROW.wall_slam_damage)
	combat_event.emit("벽꽝!", Color(1.0, 0.6, 0.3))
	stats["wall_slam"] = stats.get("wall_slam", 0) + 1
	var n := get_wall_normal()
	_apply_damage(dmg, -n, true, "wall_slam")
	if not dead:
		_stagger(MoveSet.REACTIONS.stagger.time)


# ---------------- 맞을 때 ----------------

func _in_special() -> bool:
	return _attack == "special" and state in ["windup", "strike"]


func hit_by(info: Dictionary, attacker: Node3D) -> String:
	var dir := global_position - attacker.global_position
	dir.y = 0
	return take_hit(info, dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD, attacker)


## 플레이어의 칼에 닿았을 때 불린다. info: {"damage", "react", "guard"}
## 결과: "hit", "blocked", "parried", "dodged"
func take_hit(info: Dictionary, dir: Vector3, _attacker: Node3D = null) -> String:
	if passes(_attacker):
		return "none"   # 우리 편 공격은 그냥 지나간다
	last_hit_by = _attacker
	var before := hp
	var r := ""
	if state == "hang" and not dead:
		r = _hit_while_hanging(info, dir)
	else:
		r = _take_hit(info, dir)
		_after_skill_hit(r)
		_after_hit(r, info, dir)
	stats["got_" + r] = stats.get("got_" + r, 0) + 1
	if float(info.get("pull", 0.0)) > 0.0 and r == "hit" and not dead and _attacker != null:
		start_pull(_attacker, float(info.pull))   # 사슬에 감겼다
	party_hit(before - hp, _attacker, info)
	return r


func _take_hit(info: Dictionary, dir: Vector3) -> String:
	if dead:
		return "none"
	var ug := _ult_guard_ai(info, dir)
	if ug != "":
		return ug
	if state in ["windup", "strike"] and _iframes <= 0.0 and (state == "strike" or _state_t > _windup_len * 0.35) \
			and WeaponKit.bash_blocks(_mv(_attack), info, -global_transform.basis.z, -dir):
		# 방패 돌진: 막으면서 그대로 밀고 들어온다
		_play("clash_shield")
		Fx.sparks(get_parent(), global_position + Vector3.UP * 1.2 - global_transform.basis.z * 0.7, -dir, 20)
		combat_event.emit("상대가 방패로 밀고 들어온다!", Color(1.0, 0.85, 0.5))
		spend_stamina(5.0)
		return "blocked"
	# 표식이 붙었거나 질주 모드를 켠 채면 더 아프다
	var damage: int = int(round(float(info.damage) * _taken_scale * skills.damage_taken_mult() * (float(CharacterBuild.SKILLS.mark.bonus) if skills.is_marked() else 1.0)))
	var big: bool = info.react == "stagger"
	if _iframes > 0.0:
		# 옆으로 피했다 → 대시가 끝나면 반격 (필살기의 무적은 피하기가 아니라 반격 없음)
		_counter_ready = not (_attack == "special" and state in ["windup", "strike"])
		combat_event.emit("상대가 피했다!", Color(1.0, 0.7, 0.4))
		return "dodged"
	if skills.barrier_up() and (-global_transform.basis.z).dot(-dir) > 0.1 and info.guard != "grab":
		_barrier_flash = 1.0
		if info.get("projectile", false):
			combat_event.emit("상대가 반사했다!", Color(0.55, 0.9, 1.0))
			_play("parry")
			return "reflected"
		skills.break_barrier()
		combat_event.emit("상대 방벽에 막혔다", Color(0.55, 0.9, 1.0))
		_play(_wsnd("clash"))
		_push = dir * 1.5
		return "blocked"
	if state == "iron":
		# 철벽: 어떤 공격이든 막는다. 기력도 줄지 않는다.
		_play(_wsnd("clash"))
		combat_event.emit("상대 철벽!", Color(1.0, 0.85, 0.4))
		_push = dir * 1.5
		_iron_flash = 1.0
		Fx.sparks(get_parent(), global_position + Vector3.UP * 1.2 - dir * 0.9, -dir, 22, SkillFx.C_IRON)
		return "blocked"
	var facing := -global_transform.basis.z
	facing.y = 0
	var facing_attacker := facing.normalized().dot(-dir) > 0.2
	if state == "block" and facing_attacker and info.guard != "unblockable" \
			and not AttackDir.blocks(guard_dir, info.get("dir", "")):
		# 막는 방향이 틀렸다: 반만 막는다 (피해 절반, 큰 공격이면 살짝 움찔)
		stats["wrong_guard"] = stats.get("wrong_guard", 0) + 1
		spend_stamina(float(BLOCK_COST.get(info.react, 12.0)) * float(info.get("pressure", 1.0)) * block_cost_mult())
		if info.guard == "break" or stamina <= 0.0:
			_play("guard_break")
			combat_event.emit("가드 깨기!", Color(1.0, 0.75, 0.3))
			_apply_damage(damage / 2, dir, true)
			if not dead:
				_stagger(MoveSet.REACTIONS.guard_break.time)
				rig.react("guard_break")
			return "hit"
		_play(_wsnd("clash"), -4.0)
		_push = dir * (3.0 if big else 1.5)
		_apply_damage(int(ceilf(damage * HALF_BLOCK)), dir, false)
		if not dead and big:
			_stagger(MoveSet.REACTIONS.flinch.time, false)
		elif not dead:
			sm.time = 0.0   # 계속 막고 있는다
		return "wrong_guard"
	if state == "block" and facing_attacker and info.guard != "unblockable":
		var parry := parry_chance * (1.0 + 0.12 * (float(build.stats.tec) - 5.0)) * Weapons.stat(weapon, "parry") / skills.guard_mult()
		if _state_t < 0.3 / skills.guard_mult() and randf() < parry:
			_play("parry")
			add_gauge(Weapons.GAUGE.parry)
			if info.get("projectile", false):
				return "parried"   # 날아온 수리검: 쳐내기만 한다
			# 튕겨낸 뒤 바로 반격
			_combo_left = 0
			_start_attack("slash1")
			sm.time = _mv("slash1").ai_windup * 0.45
			return "parried"
		if info.guard == "break":
			# 막기를 깨는 공격
			_play("guard_break")
			combat_event.emit("가드 깨기!", Color(1.0, 0.75, 0.3))
			_apply_damage(damage / 2, dir, true)
			if not dead:
				_stagger(MoveSet.REACTIONS.guard_break.time)
				rig.react("guard_break")
			return "hit"
		_play(_wsnd("clash"))
		_push = dir * (4.0 if big else 2.0)
		spend_stamina(float(BLOCK_COST.get(info.react, 12.0)) * float(info.get("pressure", 1.0)) * block_cost_mult())
		add_gauge(Weapons.GAUGE.block)
		if stamina <= 0.0:
			# 기력이 바닥나 막기가 깨졌다
			combat_event.emit("가드 깨기!", Color(1.0, 0.75, 0.3))
			_apply_damage(damage / 2, dir, true)
			if not dead:
				_stagger(MoveSet.REACTIONS.guard_break.time)
				rig.react("guard_break")
			return "hit"
		if randf() < counter_chance and not info.get("projectile", false):
			# 막아낸 뒤 상대가 튕겨난 틈에 바로 반격
			_combo_left = 0
			_start_attack("slash1")
			sm.time = _mv("slash1").ai_windup * 0.35
		else:
			sm.time = 0.0   # 계속 막고 있는다
		return "blocked"

	if _attack == "special" and state in ["windup", "strike"]:
		# 필살기를 쓰는 동안은 맞아도 멈추지 않는다 (피해는 받는다)
		_apply_damage(damage, dir, false)
		return "hit"
	_apply_damage(damage, dir, big)
	_hits_in_row += 1
	_hits_reset = 1.2
	if not dead:
		if _hits_in_row >= 3 and not big and str(info.get("move", "")) != "special":
			# 연속으로 세 번 맞으면 뒤로 빠져서 연타에 갇히지 않는다
			_hits_in_row = 0
			_dash_dir(-1.0, 0.5)
		elif big:
			_stagger(MoveSet.REACTIONS.stagger.time)
		elif state in ["windup", "strike"] and Weapons.has_armor(weapon) and _attack != "grab":
			pass   # 대검: 휘두르는 중엔 잔매에 끊기지 않는다
		elif state == "windup" and _attack in ["heavy", "charge", "slash3"]:
			pass   # 큰 공격을 준비 중이면 가벼운 공격엔 버티고 그대로 휘두른다 (맞교환)
		elif state == "windup" and randf() < 0.5:
			pass
		else:
			_stagger(MoveSet.REACTIONS.flinch.time, false)
	return "hit"


func _apply_damage(damage: int, dir: Vector3, big: bool, sound := "") -> void:
	hp = max(hp - damage, 1 if tutor else 0)   # 튜토리얼 상대는 쓰러지지 않는다
	add_gauge(damage * Weapons.GAUGE.taken)
	hp_changed.emit(hp, max_hp)
	_alert = 2.0
	var r: Dictionary = MoveSet.REACTIONS["stagger" if big else "flinch"]
	_push = dir * float(r.push)
	rig.hit_kick(global_transform.basis.inverse() * dir, float(r.kick))
	if sound == "":
		_play(_wsnd("hit", str(target.weapon) if target else ""))
		if big:
			_play("hit_big", -4.0)
	elif sound != "none":
		_play(sound)
	Fx.impact(get_parent(), global_position + Vector3(0, 1.3, 0) - dir * 0.3, -dir + Vector3.UP * 0.4,
			Color(0.75, 0.1, 0.08), 22 if big else 12)
	_spawn_number(damage, big)
	if hp <= 0:
		_die(dir)


func _die(dir: Vector3) -> void:
	rides.stop()
	Audio.loop_stop("zip_ai_%d" % get_instance_id())
	skills.reset_toggles()
	dead = true
	sm.go("dead")
	active = false
	collision_layer = 0
	died.emit()
	rig.fall(global_transform.basis.inverse() * dir)


## 점령전: 쓰러졌다가 at 에서 다시 나온다 (체력·기력·던질 것은 가득, 필살기 게이지는 그대로)
func revive(at: Vector3, yaw: float) -> void:
	dead = false
	collision_layer = 2
	global_position = at
	velocity = Vector3.ZERO
	rotation.y = yaw
	rides.stop(0.0)   # 타던 장치는 잊는다
	_push = Vector3.ZERO
	_flying = false
	_thrown_t = 0.0
	_pull_t = 0.0
	_combo_left = 0
	_grab_wait = 0.0
	_hold_fire = 0.0
	_wall_goal = null
	_path.clear()
	_repath_t = 0.0
	rig.rise()
	sm.go("idle")
	_back_to_neutral()
	skills.refresh()
	vkit.reset_fall()
	vkit.power_left = 0.0
	hp = max_hp
	hp_changed.emit(hp, max_hp)
	stamina = max_stamina
	stamina_changed.emit(stamina, max_stamina)
	ammo = ammo_max
	ammo_changed.emit(ammo, ammo_max)
	active = true


func _spawn_number(damage: int, heavy: bool) -> void:
	var label := Label3D.new()
	label.text = str(damage)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96 if heavy else 72
	label.outline_size = 18
	label.pixel_size = 0.003
	label.modulate = Color(1.0, 0.85, 0.3) if heavy else Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.05, 0.0)
	get_parent().add_child(label)
	label.global_position = global_position + Vector3(randf_range(-0.3, 0.3), 2.1, 0)
	var tw := label.create_tween().set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y + 0.7, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(label.queue_free)


## 시작 전에 맞았을 때 효과(번쩍임, 피해 숫자)를 한 번 그려 둔다.
func warmup(pos: Vector3) -> void:
	rig.flash(0.05)
	# 숫자 글자도 크기별로 미리 그려 둔다 (글자를 처음 만들 때도 멈칫한다)
	for size in [72, 96]:
		var label := Label3D.new()
		label.text = "0123456789"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = size
		label.outline_size = 18
		label.pixel_size = 0.0005
		get_parent().add_child(label)
		label.global_position = pos
		get_tree().create_timer(0.3, false).timeout.connect(label.queue_free)


# ---------------- 특수 스킬 (플레이어와 같은 규칙, 같은 쿨타임) ----------------

func _announce(skill: String) -> void:
	combat_event.emit("상대 %s!" % CharacterBuild.SKILLS[skill].name, Color(1.0, 0.6, 0.45))
	stats["skill_" + skill] = stats.get("skill_" + skill, 0) + 1


## 평소 판단할 때 쓸 만한 스킬이 있으면 쓰고 true
func _think_skills() -> bool:
	# 질풍: 멀리서 다가갈 때, 또는 상대가 약해졌을 때 몰아치기
	if skills.can_use("haste") and (_dist > 6.0 or (target.hp < target.max_hp * 0.45 and _dist < 4.0)) \
			and randf() < 0.6:
		skills.use("haste")
		_announce("haste")
		_haste_fx()
	# 점멸: 멀리 있으면 순간이동으로 붙어서 바로 벤다
	if skills.can_use("blink") and _dist > 6.0 and _dist < 11.0 and randf() < 0.5:
		var reach := _dist - 2.2
		_blink(_dir, reach)
		_combo_left = 1 if randf() < combo_chance else 0
		_start_attack("slash1")
		return true
	# 갈고리: 멀리 있으면 줄을 걸어 날아간다
	if _dist > 8.0 and _try_grapple_to_target():
		return true
	# 체력이 낮은데 상대가 몰아치면 철벽
	if skills.can_use("iron_guard") and hp < max_hp * 0.4 and target.is_attacking() and _dist < 3.0:
		_use_iron()
		return true
	return _think_new_skills()


# --- 점멸 ---

## dir 방향으로 최대 dist 만큼 순간이동 (벽 앞에서 멈춤)
func _blink(dir: Vector3, dist: float) -> void:
	if not skills.use("blink"):
		return
	dist = minf(dist, float(CharacterBuild.SKILLS.blink.range))
	_ray.exclude = [get_rid(), target.get_rid()]
	for h in [0.4, 1.0, 1.6]:
		_ray.from = global_position + Vector3.UP * h
		_ray.to = _ray.from + dir * dist
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			var flat: Vector3 = hit.position - global_position
			flat.y = 0
			dist = minf(dist, flat.length() - 0.6)
	dist = maxf(dist, 0.0)
	var c := Color(1.0, 0.55, 0.4)
	var start := global_position
	Fx.sparks(get_parent(), global_position + Vector3.UP, -dir, 18, c)
	global_position += dir * dist
	Fx.sparks(get_parent(), global_position + Vector3.UP, dir, 18, c)
	SkillFx.blink_smear(get_parent(), rig, start, global_position)
	_iframes = 0.3
	_play("blink")
	_announce("blink")


## 상대 공격을 점멸로 옆이나 뒤로 피하고, 바로 반격한다
func _blink_dodge() -> void:
	var side := Vector3(-_dir.z, 0, _dir.x) * (1.0 if randf() < 0.5 else -1.0)
	var dir := (side + _dir * (0.6 if randf() < 0.5 else -0.4)).normalized()
	_blink(dir, 4.0)
	# 짧은 대시 상태로 넘어가서, 끝나면 반격
	sm.go("dash", {"vec": dir * 0.2})
	_counter_ready = true


# --- 갈고리 ---

func _build_rope() -> void:
	_rope = GrappleLine.new()
	_rope.name = "GrappleLine"
	add_child(_rope)


## 상대가 보이고 줄이 닿으면 상대 쪽으로 날아간다
func _try_grapple_to_target() -> bool:
	var hook: Dictionary = Weapons.get_weapon(weapon).get("hook", {})
	var use_hook := not hook.is_empty() and _hook_cd <= 0.0 and stamina > float(hook.get("cost", 0.0))
	if not skills.can_use("grapple") and not use_hook:
		return false
	use_hook = use_hook and not skills.can_use("grapple")
	var rng := float(hook.range) if use_hook else float(CharacterBuild.SKILLS.grapple.range)
	var from := global_position + Vector3.UP * 1.5
	var to := target.global_position + Vector3.UP * 0.4
	if from.distance_to(to) > rng or from.distance_to(to) < 4.0:
		return false
	_ray.from = from
	_ray.to = to
	_ray.exclude = [get_rid(), target.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	var point := to
	if not hit.is_empty():
		# 상대가 지붕 위에 있으면 지붕 모서리에 걸린다. 모서리가 상대 가까이일 때만 쓴다.
		point = hit.position
		if point.distance_to(to) > 3.5:
			return false
	if use_hook:
		# 사슬낫: 사슬을 걸어 날아간다 (스킬 없이, 따로 다시 쓰는 시간)
		_hook_cd = float(hook.cooldown)
		spend_stamina(float(hook.cost))
		stats["hook"] = stats.get("hook", 0) + 1
	else:
		skills.use("grapple")
		_announce("grapple")
	sm.go("grapple", {"point": point, "on_target": hit.is_empty(), "hook": use_hook})
	return true


func _grapple_enter(d: Dictionary) -> void:
	_grap_point = d.point
	_grap_on_target = d.on_target
	_hooking = bool(d.get("hook", false))
	if _hooking:
		_kill_chain()
		_chain_fx = ChainFx.shoot(get_parent(), _chain_from(), target if _grap_on_target else _grap_point, 0.1, 3.0, 0.15)
	rig.set_pose(MoveSet.BODY_POSES.climb, 12.0)
	rig.glow(rig.blade_mat.emission, 0.0)
	_play("grapple")
	if not _hooking:
		_web_shot_fx(_grapple_target())


## 줄이 붙는 순간: 붙은 자리에 하얀 고리가 퍼지고, 왼손을 내민다
func _web_shot_fx(at: Vector3) -> void:
	_cast_hand(0.5)
	_rope.fire(_rope_hand(), at, Vector3.ZERO)
	SkillFx.ring(get_parent(), at, SkillFx.C_WEB, 0.8, 0.3, (global_position + Vector3.UP - at).normalized())
	Fx.sparks(get_parent(), at, (global_position - at).normalized(), 10, SkillFx.C_WEB)


func _grapple_target() -> Vector3:
	return target.global_position + Vector3.UP * 0.8 if _grap_on_target else _grap_point


func _grapple_update(_delta: float) -> void:
	var tgt := _grapple_target()
	var to := tgt - (global_position + Vector3.UP * 1.0)
	var d := to.length()
	_face = Vector3(to.x, 0, to.z).normalized()
	var stalled := _state_t > 0.3 and get_real_velocity().length() < 2.0
	if d < (2.3 if _grap_on_target else 1.1) or _state_t > 1.9 or stalled:
		var flat := Vector3(to.x, 0, to.z).normalized()
		velocity = flat * 3.0 + Vector3.UP * (2.0 if _grap_on_target else 5.5)
		_push = flat * 3.0
		_repath_t = 0.0
		_direct_t = 0.0
		_back_to_neutral()
		sm.go("approach")
		return
	var v := to / d * (float(Weapons.get_weapon(weapon).hook.speed) if _hooking else float(CharacterBuild.SKILLS.grapple.speed)) * 0.85
	_move = Vector3(v.x, 0, v.z)
	velocity = v


func _grapple_exit() -> void:
	_rope.release()
	if _hooking and is_instance_valid(_chain_fx):
		_chain_fx.release()
	_hooking = false


func _update_rope() -> void:
	if _rope.is_active():
		_rope.tick(_rope_hand(), _grapple_target())


## 줄이 나가는 손 자리 (왼손을 내밀어 쏜다)
func _rope_hand() -> Vector3:
	return global_position + Vector3.UP * 1.45 + global_basis * Vector3(-0.2, 0, -0.35)


# --- 철벽 ---

func _use_iron() -> void:
	if not skills.use("iron_guard"):
		return
	_announce("iron_guard")
	sm.go("iron")


func _iron_enter(_d: Dictionary) -> void:
	rig.set_pose(MoveSet.BODY_POSES.block, 22.0)
	rig.glow(Color(1.0, 0.85, 0.35), 2.5)
	SkillFx.body_ghost(get_parent(), rig, SkillFx.C_IRON, 0.45, 1.2, 0.0, 1.0, 0.0, 0.12)
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, SkillFx.C_IRON, 1.6, 0.4)
	SkillFx.sigil(get_parent(), global_position, SkillFx.C_IRON, 1.5,
			float(CharacterBuild.SKILLS.iron_guard.duration) + 0.2, 1, self)
	SkillFx.flash_light(get_parent(), global_position + Vector3.UP * 1.2, SkillFx.C_IRON, 2.0, 4.0, 0.3)
	_iron_flash = 1.0


func _iron_update(_delta: float) -> void:
	_move = -_dir * 0.5 if _dist < 2.0 else Vector3.ZERO
	if _state_t >= float(CharacterBuild.SKILLS.iron_guard.duration):
		# 버틴 뒤 바로 반격
		if _dist < 3.0:
			_combo_left = 1
			_start_attack("slash1")
		else:
			_back_to_neutral()


func _iron_exit() -> void:
	rig.glow(rig.blade_mat.emission, 0.0)


# --- 새 스킬: 분신, 시간 감속, 반사 방벽, 되감기, 표식, 질주 모드 (효과 모양은 scripts/combat/skill_fx.gd) ---

## 상대 분신을 꿰뚫어 볼 확률 (난이도마다)
const SEE_THROUGH := {"easy": 0.0, "normal": 0.12, "hard": 0.3}

var _barrier: MeshInstance3D
var _barrier_flash := 0.0
var _mark_fx: MeshInstance3D
var _sprint_trail: SwingTrail
var _shimmer_t := 0.0
var _decoy_seen: Object = null     # 이번 상대 분신을 이미 보고 판단했나
var _decoy_wise := false           # 이번 분신은 꿰뚫어 봤다


var _rw: RewindRun = null          # 되감는 중 (AI 가 직접 몸을 옮긴다)
var _rw_vis_t := 0.0               # 되감기 모습이 남은 시간 (온라인 상대도 이것만 쓴다)
var _rw_dial: MeshInstance3D       # 도착 자리 시계 문양
var _rw_spin := 0.0
var _rw_weapon: LooseWeapon = null # 되감는 동안 손에서 떨어져 끌려오는 무기
var _ghost_t := 0.0                # 다음 잔상까지
var _cast_t := 0.0                 # 왼손을 내민 채로 남은 시간
var _was_cloak := false
var _was_barrier := false
var _was_marked := false
var _slow_dial: MeshInstance3D     # 시간 감속에 걸리면 발밑에 도는 시계
var _iron_dome: MeshInstance3D     # 철벽: 몸을 감싸는 금빛 육각 껍데기
var _iron_flash := 0.0


func _build_skill_fx() -> void:
	_barrier = SkillFx.make_barrier(self, Vector3(0, 1.15, -0.72), 1.55)
	_barrier.rotation.y = PI   # 막이 바깥(앞)을 보게
	_mark_fx = SkillFx.make_mark(self, 2.25)
	_slow_dial = SkillFx.make_slow_dial(self)
	_iron_dome = SkillFx.make_dome(self, SkillFx.C_IRON, 1.15, 1.0)
	_iron_dome.position = Vector3(0, 1.0, 0)
	_iron_dome.scale = Vector3(1.0, 1.05, 1.0)
	_sprint_trail = SkillFx.attach_sprint_trail(self)


func _skill_visuals(delta: float) -> void:
	var cloak := skills.cloaked()
	var world := get_parent()
	# 분신: 사라질 때 몸이 빛 조각으로 흩어지며 위로 녹아 없어지고, 나타날 때 번쩍
	if cloak and not _was_cloak:
		SkillFx.body_ghost(world, rig, SkillFx.C_DECOY, 0.55, 1.3, 1.0, 1.0, 0.5, 0.06)
	elif _was_cloak and not cloak and not dead:
		rig.visible = true
		SkillFx.body_ghost(world, rig, SkillFx.C_DECOY, 0.3, 1.4, 0.0, 1.0, 0.0, 0.1)
		Fx.sparks(world, global_position + Vector3.UP, Vector3.UP, 14, SkillFx.C_DECOY)
	_was_cloak = cloak
	rig.visible = not cloak
	if cloak:
		# 투명: 아주 가끔 희미하게 반짝인다 (완전히 사라지지는 않게)
		_shimmer_t -= delta
		if _shimmer_t <= 0.0:
			_shimmer_t = 0.35
			Fx.sparks(get_parent(), global_position + Vector3.UP * SkillFx.rng.randf_range(0.6, 1.6), Vector3.UP, 3, SkillFx.C_DECOY)
	var t_now := Time.get_ticks_msec() * 0.001
	SkillFx.set_slow_dial(_slow_dial, skills.slowed() and skills.slow_kind == "time" and not dead, t_now)
	_iron_flash = maxf(_iron_flash - delta * 5.0, 0.0)
	if _iron_dome != null:
		var iron_on := state == "iron" and not dead
		var f := float((_iron_dome.material_override as ShaderMaterial).get_shader_parameter("fade"))
		f = move_toward(f, 0.75 if iron_on else 0.0, delta * (8.0 if iron_on else 4.0))
		SkillFx.set_dome(_iron_dome, f + _iron_flash * 0.4, _iron_flash)
	if skills.slowed():
		rig.tint = Color(SkillFx.C_SLOW, 0.38 if skills.slow_kind == "time" else 0.2)
	elif skills.sprint_on:
		rig.tint = Color(SkillFx.C_SPRINT, 0.2 + 0.08 * sin(Time.get_ticks_msec() * 0.012))
	else:
		rig.tint = Color(0, 0, 0, 0)
	rig.xray = skills.is_marked() and not dead
	if rig.xray:
		# 보는 화면에서 벽에 가려 있으면 벽 너머로 붉은 그림자를 보여 준다
		var cam := get_viewport().get_camera_3d()
		if cam:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, global_position + Vector3.UP * 1.2, 1)
			rig.xray_hidden = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	SkillFx.animate_mark(_mark_fx, skills.is_marked() and not dead, Time.get_ticks_msec() * 0.001, 2.25)
	var marked := skills.is_marked() and not dead
	if marked and not _was_marked:
		# 표식이 붙는 순간: 붙인 쪽 눈에서 붉은 빛줄기가 날아와 머리 위에서 고리가 터진다
		var head := global_position + Vector3.UP * 2.25
		if target != null and is_instance_valid(target):
			var eye: Vector3 = target.global_position + Vector3.UP * 1.6
			SkillFx.beam(world, eye, head, SkillFx.C_MARK, 0.09, 0.35)
		SkillFx.ring(world, head, SkillFx.C_MARK, 0.9, 0.4, Vector3.UP)
		_mark_fx.scale = Vector3.ONE * 2.2
		_mark_fx.create_tween().tween_property(_mark_fx, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_was_marked = marked
	_barrier_flash = maxf(_barrier_flash - delta * 4.0, 0.0)
	var bar := skills.barrier_up() and not dead
	if bar and not _was_barrier:
		# 방벽이 튀어나오듯 펼쳐진다
		_barrier.scale = Vector3(0.2, 0.2, 1)
		_barrier.create_tween().tween_property(_barrier, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif _was_barrier and not bar:
		# 사라질 때 육각 조각이 흩어진다
		Fx.sparks(world, _barrier.global_position, -global_transform.basis.z, 22, Color(0.55, 0.9, 1.0))
	_was_barrier = bar
	SkillFx.set_barrier(_barrier, bar,
			skills.barrier_t / float(CharacterBuild.SKILLS.reflect.duration), _barrier_flash)
	_sprint_trail.emitting = skills.sprint_on and not cloak and not dead
	# 스킬 쓰는 손동작
	_cast_t = maxf(_cast_t - delta, 0.0)
	rig.cast = 1.0 if _cast_t > 0.0 and not dead else 0.0
	_ghosts(delta, cloak)
	_rewind_visuals(delta)


## 지금 몸 움직임 상태 (온라인 상대는 받은 상태)
func _move_state() -> String:
	return state


var _puff_t := 0.0
const C_WALLRUN := Color(0.9, 0.95, 1.0)


## 움직이는 동안 남는 몸 모양 잔상: 질주 모드(금빛), 질풍(초록), 시간 감속에 걸림(푸른 메아리), 벽 달리기(하얀)
func _ghosts(delta: float, cloak: bool) -> void:
	var ms := _move_state()
	if ms in ["climb", "wallrun"] and not cloak:
		_puff_t -= delta
		if _puff_t <= 0.0:
			_puff_t = 0.1
			var fwd := -global_transform.basis.z
			SkillFx.wall_puff(get_parent(), global_position + Vector3.UP * SkillFx.rng.randf_range(0.2, 1.4) + fwd * 0.35, -fwd)
	_ghost_t -= delta
	if _ghost_t > 0.0 or cloak or dead or _rw_vis_t > 0.0:
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	if skills.slowed() and skills.slow_kind == "time":
		_ghost_t = 0.14
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_SLOW, 0.6, 0.55, 1.0, -1.0)
	elif skills.sprint_on and hv > 3.0:
		_ghost_t = 0.11
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_SPRINT, 0.26, 0.6)
	elif skills.haste_active() and hv > 3.0:
		_ghost_t = 0.13
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_HASTE, 0.24, 0.5)
	elif ms == "wallrun":
		_ghost_t = 0.12
		SkillFx.body_ghost(get_parent(), rig, C_WALLRUN, 0.22, 0.4)
	elif ms == "grapple" and hv > 8.0:
		_ghost_t = 0.12
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_WEB, 0.2, 0.35)


func _haste_fx() -> void:
	rig.glow(Color(0.5, 1.0, 0.7), 1.2)
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, SkillFx.C_HASTE, 1.5, 0.35)
	Audio.play("haste", self)


## 스킬을 쓰며 왼손을 앞으로 내민다
func _cast_hand(t := 0.4) -> void:
	_cast_t = maxf(_cast_t, t)


# --- 되감기: 지나온 길을 거꾸로 감는다 ---

func _rewind_travel() -> float:
	return float(CharacterBuild.SKILLS.rewind.get("travel", 0.7))


## 되감기 모습 시작 (AI 와 온라인 상대 둘 다). dest = 도착할 자리
func _rewind_begin_fx(dest: Vector3) -> void:
	_rw_vis_t = _rewind_travel()
	_rw_spin = 0.0
	if is_instance_valid(_rw_dial):
		_rw_dial.queue_free()
	_rw_dial = SkillFx.make_dial(get_parent(), dest)
	SkillFx.body_ghost(get_parent(), rig, SkillFx.C_REWIND, 0.6, 1.3, 1.0, 1.0)
	Audio.play("rewind", self)
	# 무기가 손에서 떨어져 그 자리에 남았다가, 감기는 시간에 끌려 손으로 돌아온다
	if is_instance_valid(_rw_weapon):
		_rw_weapon.finish()
	_rw_weapon = LooseWeapon.drop(get_parent(), _rig_weapon_nodes(), _rw_vis_t)


func _rewind_visuals(delta: float) -> void:
	if _rw_vis_t <= 0.0:
		return
	_rw_vis_t -= delta
	var travel := _rewind_travel()
	var k := clampf(1.0 - _rw_vis_t / travel, 0.0, 1.0)
	var spd := 6.0 * k * (1.0 - k)
	_rw_spin -= delta * (5.0 + spd * 14.0)   # 바늘이 거꾸로, 가운데서 가장 빠르게
	SkillFx.set_dial(_rw_dial, _rw_spin, 0.35 + 0.65 * minf(k * 4.0, 1.0), k)
	rig.tint = Color(SkillFx.C_REWIND, 0.35 + 0.2 * sin(k * PI))
	_ghost_t -= delta
	if _ghost_t <= 0.0:
		_ghost_t = 0.05
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_REWIND if SkillFx.rng.randf() < 0.7 else SkillFx.C_REWIND2,
				0.45, 0.5 + 0.4 * spd / 1.5, 1.0, 1.0)
	if _rw_vis_t <= 0.0:
		_rw_vis_t = 0.0
		if is_instance_valid(_rw_weapon):
			_rw_weapon.finish()
		_rw_weapon = null
		SkillFx.fade_dial(_rw_dial, _rw_spin)
		_rw_dial = null
		SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, SkillFx.C_REWIND2, 1.8, 0.4)
		SkillFx.body_ghost(get_parent(), rig, SkillFx.C_REWIND2, 0.35, 1.5, 0.0, 1.0, 0.0, 0.1)
		Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 26, SkillFx.C_REWIND)
		Audio.play("rewind_end", self)


## 3인칭 몸이 손에 든 무기 노드들 (맨몸은 없음)
func _rig_weapon_nodes() -> Array:
	var out: Array = []
	if rig == null or weapon == "fists":
		return out
	for pair in [[rig.blade_tip, rig._wrist], [rig.blade_tip_l, rig._wrist_l]]:
		var n: Node = pair[0]
		while n != null and n.get_parent() != pair[1]:
			n = n.get_parent()
		if n is Node3D:
			out.append(n)
	return out


## AI 가 몸을 되감는다 (_physics_process 대신)
func _rewind_step(delta: float) -> void:
	skills.tick(delta)
	var done := _rw.advance(delta)
	var prev := global_position
	global_position = _rw.pos()
	rotation.y = _rw.yaw()
	velocity = (global_position - prev) / maxf(delta, 0.001)
	_push = Vector3.ZERO
	_iframes = maxf(_iframes, 0.12)
	var h := _rw.hp()
	if h != hp and not dead:
		hp = mini(h, max_hp)
		hp_changed.emit(hp, max_hp)
	if done or dead:
		_rw = null
		velocity = Vector3.ZERO
		skills.clear_history()
		_iframes = maxf(_iframes, 0.2)
		_back_to_neutral()


## 상대가 분신을 남기고 숨었고, 나는 분신을 진짜로 안다
func _fooled() -> bool:
	if target == null or not is_instance_valid(target) or target.get("decoy") == null:
		return false
	var d: Decoy = target.decoy
	if not is_instance_valid(d) or not d.alive() or not target.skills.cloaked():
		return false
	if _decoy_seen != d:
		_decoy_seen = d
		_decoy_wise = randf() < float(SEE_THROUGH.get(difficulty, 0.12))
		if _decoy_wise:
			stats["saw_through_decoy"] = stats.get("saw_through_decoy", 0) + 1
	return not _decoy_wise


func _decoy_pos() -> Vector3:
	return target.decoy.global_position


## 상대가 투명해서 상대의 움직임을 못 본다
func _blind() -> bool:
	return target != null and target.skills.cloaked() and _fooled()


## 맞은 뒤 스킬 정리 (플레이어와 같은 규칙)
func _after_skill_hit(r: String) -> void:
	if not (r in ["hit", "wrong_guard", "guard_broken"]) or dead:
		return
	if skills.is_marked():
		skills.consume_mark()
		combat_event.emit("표식 폭발!", SkillFx.C_MARK)
		_mark_burst()
	if skills.sprint_on:
		skills.sprint_hit()
		combat_event.emit("질주 중인 상대를 맞혔다! 크게 느려짐", Color(0.55, 1.0, 0.7))
	skills.break_cloak()


## 표식이 터졌다: 붉은 빛 구가 터지며 고리와 불꽃, 머리 위 문양이 조각나 흩어진다
func _mark_burst() -> void:
	var at := global_position + Vector3.UP * 1.3
	SkillFx.burst(get_parent(), at, SkillFx.C_MARK, 1.3)
	Fx.sparks(get_parent(), global_position + Vector3.UP * 2.25, Vector3.UP, 20, SkillFx.C_MARK)
	Audio.play("mark_burst", self)


## 분신을 벴다: 휘청이는 빈틈
func decoy_trapped(t: float) -> void:
	combat_event.emit("상대가 분신에 속았다!", Color(0.55, 1.0, 0.7))
	stats["decoy_trapped"] = stats.get("decoy_trapped", 0) + 1
	_combo_left = 0
	_stagger(t)


## 새 스킬들을 쓸 만하면 쓴다 (_think_skills 에서)
func _think_new_skills() -> bool:
	# 질주 모드: 멀면 켜서 달려가고, 붙어서 상대가 휘두르려 하면 가끔 끈다 (켠 채 맞으면 손해)
	if skills.has("sprint"):
		if skills.sprint_on:
			# 붙어 싸우기 전에 끈다 (상대가 약해졌으면 그대로 몰아친다). 상대가 휘두르려 하면 더 서둘러 끈다
			var finishing := target.hp < target.max_hp * 0.3
			if (_dist < 4.2 and not finishing and randf() < 0.6 + read_skill * 0.5) \
					or (target.attack_threat() and _dist < 3.4 and randf() < 0.3 + read_skill * 0.5) \
					or (hp < max_hp * 0.3 and randf() < 0.4):
				_toggle_sprint()
		elif skills.can_use("sprint") and hp > max_hp * 0.3 and (_dist > 5.5 or (target.hp < target.max_hp * 0.3 and randf() < aggression * 0.5)):
			_toggle_sprint()
	# 표식: 보이면 붙여 둔다
	if skills.can_use("mark") and not target.skills.is_marked() and _dist < float(CharacterBuild.SKILLS.mark.range) \
			and randf() < 0.5:
		_use_mark()
	# 되감기: 방금 크게 맞았으면 되돌린다
	if skills.can_use("rewind") and hp < max_hp * 0.6:
		var pt := skills.rewind_point()
		if not pt.is_empty() and int(pt.hp) - hp >= 16 * CharacterBuild.HP_SCALE:
			_use_rewind()
			return true
	# 시간 감속: 붙었을 때 걸고 몰아친다
	if skills.can_use("time_slow") and not target.skills.slowed() and _dist < 4.2 and randf() < 0.5:
		_use_time_slow()
		_combo_left = 2
		_start_attack("slash1")
		return true
	# 벽 세우기: 몰리면 벽을 세워 숨을 고르고, 멀리서 쏘는 상대 앞에선 가림막으로 쓴다
	if skills.can_use("barricade") and _dist > 2.7 and absf(_dy) < 1.5 and SkillWall.between(self, target) == null:
		var hurt := hp < max_hp * 0.4 or stamina < 30.0
		var shooter := target.ammo_max > 0 or Weapons.get_weapon(target.weapon).has("shot")
		if (hurt and _dist < 7.5 and randf() < 0.4) or (shooter and _dist > 6.0 and randf() < 0.15):
			if _use_barricade():
				return true
	# 분신: 다가가다가 분신을 남기고 몰래 옆으로 돈다
	if skills.can_use("decoy") and _dist > 4.5 and _dist < 9.0 and randf() < 0.15:
		_use_decoy()
		return true
	return false


func _toggle_sprint() -> void:
	if skills.sprint_on:
		skills.sprint_off_manual()
		stats["sprint_off"] = stats.get("sprint_off", 0) + 1
		Audio.play("sprint_off", self)
		return
	if skills.use("sprint"):
		_announce("sprint")
		_sprint_on_fx()


func _sprint_on_fx() -> void:
	Audio.play("sprint_on", self)
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, SkillFx.C_SPRINT, 1.5, 0.35)
	SkillFx.body_ghost(get_parent(), rig, SkillFx.C_SPRINT, 0.35, 1.2, 0.0, 1.0, 0.0, 0.1)


func _use_mark() -> void:
	if not skills.use("mark"):
		return
	_announce("mark")
	target.skills.set_mark(float(CharacterBuild.SKILLS.mark.duration))
	_mark_cast_fx()


## 표식을 붙였다: 눈에서 상대에게 붉은 빛줄기
func _mark_cast_fx() -> void:
	_cast_hand(0.4)
	if target != null and is_instance_valid(target):
		SkillFx.beam(get_parent(), global_position + Vector3.UP * 1.6, target.global_position + Vector3.UP * 1.3, SkillFx.C_MARK, 0.09, 0.4)
	Audio.play("mark", self)


func _use_time_slow() -> void:
	if not skills.use("time_slow"):
		return
	_announce("time_slow")
	_time_slow_fx(true)


## 시간 감속 모습 + 감속 구역 (TimeField). live 면 실제로 느리게 한다 (온라인 상대 화면은 보이기만)
func _time_slow_fx(live := false) -> void:
	var d: Dictionary = CharacterBuild.SKILLS.time_slow
	TimeField.cast(get_parent(), self, global_position, float(d.range), float(d.get("area", 7.0)),
			float(d.duration), float(d.slow), live)
	Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 30, SkillFx.C_SLOW)
	SkillFx.body_ghost(get_parent(), rig, SkillFx.C_SLOW, 0.5, 1.1, 1.0, -1.0, 0.0, 0.08)
	_cast_hand(0.5)
	Audio.play("time_slow", self)


func _use_reflect() -> void:
	if not skills.use("reflect"):
		return
	_announce("reflect")
	_barrier_flash = 1.0
	_cast_hand(0.35)
	Audio.play("reflect", self)
	if state not in ["block"]:
		guard_dir = _read_dir(AttackDir.MID)
		_enter_block()


# --- 자리 바꾸기, 벽 세우기, 스킬 훔치기 ---

var _wall_seen: SkillWall = null   # 이번 벽을 어떻게 할지 이미 정했나
var _wall_break := false           # 부수고 간다 (아니면 돌아간다)
var _wall_goal: SkillWall = null   # 부수러 가는 벽


## 자리 바꾸기를 쓸 만한 때: 내 자리가 위험하고 상대 자리는 안전할 때, 상대가 높은 곳을 차지했을 때, 가끔 거리를 뒤집을 때
func _think_swap() -> bool:
	if tutor or not skills.can_use("swap") or _dist > float(CharacterBuild.SKILLS.swap.range) - 1.0 or not vkit.ground_near(target.global_position, 1.5):
		return false
	var want := 0.0
	if arena != null and arena.is_doomed(global_position) and not arena.is_doomed(target.global_position):
		want = 0.9
	elif is_on_floor() and _dist < 6.0 and not vkit.ground_near(global_position - _dir * 1.8, 2.6):
		want = 0.6   # 등 뒤가 낭떠러지다
	elif _dy > 1.8:
		want = 0.4
	elif _dist > 5.0:
		want = 0.1
	return randf() < want and _use_swap()


func _use_swap() -> bool:
	if _fooled() or not SkillSwap.sees(self, target):
		return false
	if not skills.use("swap"):
		return false
	_announce("swap")
	_cast_hand(0.35)
	if target is NetDuelist:
		return true   # 답이 오면 TeamMatch 가 옮긴다
	var ok := SkillSwap.swap(self, target)
	swap_done(ok)
	if ok and _dist < float(_mv("slash1").reach) + 0.3:
		_start_attack("slash1")   # 끊긴 상대가 다시 자세를 잡기 전에 벤다
	return true


func swap_done(ok: bool) -> void:
	stats["swap_ok" if ok else "swap_miss"] = stats.get("swap_ok" if ok else "swap_miss", 0) + 1


func can_be_swapped() -> bool:
	return not dead and safe_t <= 0.0 and _iframes <= 0.0 and _rw == null and state != "iron" \
			and not (_attack == "special" and state in ["windup", "strike"])


func _swap_reset() -> void:
	if state == "zip":
		_zip_leave(Vector3.ZERO)
	if state in ["windup", "strike", "recover", "climb", "grapple", "hang", "zip", "plunge", "dash"]:
		_back_to_neutral()
	_push = Vector3.ZERO
	_move = Vector3.ZERO
	_pull_t = 0.0
	_flying = false
	_wall_goal = null
	_path.clear()
	_repath_t = 0.0
	_direct_t = 0.0
	vkit.reset_fall()


func _use_barricade() -> bool:
	var at := SkillWall.spot(self, _dir, 0.0)
	if at.is_empty() or not skills.can_use("barricade"):
		return false
	SkillWall.raise(self, at)
	skills.use("barricade")
	_announce("barricade")
	_cast_hand(0.4)
	return true


## 상대와 나 사이에 벽이 섰거나 상대가 벽 위에 올라섰을 때: 부수러 가거나 돌아간다
func _think_wall() -> bool:
	_wall_goal = null
	var w: SkillWall = null
	for x in SkillWall.all(self):
		if x.holds(target):
			w = x
	var above := w != null
	if w == null:
		w = SkillWall.between(self, target)
	if w == null:
		_wall_seen = null
		return false
	if _wall_seen != w:
		_wall_seen = w
		_wall_break = w.by != self and randf() < 0.5
	if not above and not _wall_break:
		# 돌아간다: 서 있지 말고 다가간다 (_wall_steer 가 모서리로 이끈다). 벽에 대고 쏘거나 휘두르지 않는다
		sm.go("approach")
		_think_t = 0.15
		return true
	if w.gap(global_position) < float(_mv("slash1").reach) - 0.5:
		_combo_left = 0
		_start_attack("heavy" if randf() < 0.35 and not _mv("heavy").has("projectile") else "slash1")
		return true
	_wall_goal = w
	sm.go("approach")
	_think_t = 0.12
	return true


func _to_wall() -> Vector3:
	var to := _wall_goal.global_position - global_position
	to.y = 0
	if _wall_goal.gap(global_position) < 0.7:
		return Vector3.ZERO
	return _edge_guard(to.normalized() * maxf(_speed(), RUN_SPEED * 0.8 * build.speed_mult() * skills.run_mult()))


## 가는 길에 세워진 벽이 있으면 가까운 모서리로 돌아간다
func _wall_steer(mv: Vector3) -> Vector3:
	if mv.length() < 0.3:
		return mv
	var from := global_position + Vector3.UP * 0.6
	for w in SkillWall.all(self):
		if w.crosses(from, from + mv.normalized() * 2.4, 0.4):
			var to: Vector3 = w.corner(global_position, target.global_position) - global_position
			to.y = 0
			if to.length() > 0.1:
				return to.normalized() * maxf(mv.length(), _speed())
	return mv


## 휘두른 칼이 세워진 벽에 닿았나: 벽 뒤의 상대 대신 벽을 친다
func _hit_wall(data: Dictionary) -> bool:
	var w := SkillWall.between(self, target)
	if w == null:
		for x in SkillWall.all(self):
			if x.holds(target):
				w = x
	if w == null:
		return false
	if w.gap(global_position) > float(data.reach):
		return true   # 벽 너머로는 닿지 않는다
	_hit_done = true
	var dir := w.global_position - global_position
	dir.y = 0
	w.take_hit({"move": _attack, "damage": int(round(float(data.damage) * build.damage_mult()))}, dir.normalized(), self)
	stats["hit_wall"] = stats.get("hit_wall", 0) + 1
	return true


## 스킬 훔치기를 썼다: 이어서 훔친 스킬이 나간다
func _steal_fx() -> void:
	combat_event.emit("상대가 스킬을 훔쳤다!", SkillFx.C_STEAL)
	stats["skill_steal"] = stats.get("skill_steal", 0) + 1
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, SkillFx.C_STEAL, 1.4, 0.35)
	SkillFx.body_ghost(get_parent(), rig, SkillFx.C_STEAL, 0.4, 1.0, 0.0, 1.0, 0.0, 0.1)
	if target != null and is_instance_valid(target):
		SkillFx.beam(get_parent(), target.global_position + Vector3.UP * 1.3, global_position + Vector3.UP * 1.3, SkillFx.C_STEAL, 0.07, 0.35)
	_play("steal")


## 분신을 남기고 투명해진 채 옆으로 빠진다. 대시가 끝나면 반격.
func _use_decoy() -> void:
	if not skills.use("decoy"):
		return
	_announce("decoy")
	if is_instance_valid(decoy):
		decoy._vanish(false)
	decoy = Decoy.spawn(get_parent(), self, global_position, rotation.y, build, weapon)
	Audio.play("decoy", self)
	_dash_dir(-0.25 if randf() < 0.5 else 0.35, 1.0)
	_iframes = maxf(_iframes, 0.25)
	_counter_ready = true


func _use_rewind() -> void:
	var pt := skills.rewind_point()
	if pt.is_empty() or not skills.use("rewind"):
		return
	_announce("rewind")
	_back_to_neutral()
	_rw = RewindRun.start(pt, global_position, rotation.y, hp, float(CharacterBuild.SKILLS.rewind.heal), _rewind_travel())
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	_iframes = maxf(_iframes, _rewind_travel() + 0.2)
	_rewind_begin_fx(_rw.dest())


# ---------------- 높이: 높은 곳, 아이템, 낭떠러지, 낙하 찍기, 난간, 짚라인, 발판 ----------------
# 공통 규칙은 scripts/combat/vertical_kit.gd. 플레이어와 같은 규칙을 쓴다.

var vkit: VerticalKit
var rides: RideBrain                 # 맵 장치 타기 (scripts/combat/ride_brain.gd)
var _seek: ArenaPickup = null       # 노리는 아이템
var _plunge_landed := false
var _plunge_from := 0.0
var _hang := {}
var _hang_hold := 0.5
var _hang_cd := 0.0
var _after_climb_attack := ""
var _zip: Zipline
var _zip_t := 0.0
var _zip_s := 1                     # 짚라인 방향: +1 = a→b, -1 = b→a
var _zip_want := -1                 # 이 번호 짚라인을 잡으려고 뛰었다
var _zip_want_t := 0.0
var _zip_want_s := 1
var _smash: BreakablePillar = null  # 상대가 올라선 부서지는 기둥 (벽을 못 타면 부숴서 떨어뜨린다)


## 평소 판단 전에: 높이와 경기장을 이용할 기회가 있으면 쓰고 true
func _think_vertical() -> bool:
	if arena == null:
		return false
	_smash = null
	# 무너질 바닥에 서 있으면 먼저 빠져나간다
	if arena.is_doomed(global_position):
		_seek = null
		sm.go("approach")
		return true
	# 매달린 상대: 바로 베서 떨어뜨린다
	if target.is_hanging() and _dist < 2.6 and _dy > -2.4:
		_combo_left = 0
		_start_attack("slash1")
		stats["stomp"] = stats.get("stomp", 0) + 1
		return true
	# 높은 곳에서 아래 상대에게 낙하 찍기. 이미 내려가려고 길을 찾는 중(approach)이면 망설이지 않고 뛰어내린다
	# (빙 돌아 계단으로 내려가는 것보다 박진감 있고, 주사위가 몇 번 빗나가 그냥 걸어 내려가는 일이 없다)
	var plunge_cost: float = _mv("plunge").cost
	if _dy < -1.8 and _dy > -9.0 and _dist < 6.5 and is_on_floor() and stamina > plunge_cost \
			and (state == "approach" or randf() < 0.6) and _clear_line_to_target():
		_leap_plunge()
		return true
	# 아이템 다툼
	var pk := arena.director.best_pickup_for(self, target) if arena.director else null
	if pk and _want_pickup(pk):
		_seek = pk
		sm.go("approach")
		return true
	_seek = null
	# 상대가 낭떠러지나 높은 곳 끝에 서 있으면 날려 보내는 공격
	if _direct and _dist < 2.9 and stamina > 28.0 and randf() < 0.55 and _target_near_edge():
		_combo_left = 0
		_start_attack("heavy" if randf() < 0.6 else "charge")
		stats["edge_push"] = stats.get("edge_push", 0) + 1
		return true
	# 상대가 부서지는 기둥 위에 있는데 올라갈 수 없으면 기둥을 부순다
	if not _direct and not traits.get("wall_climb", false):
		var area := arena.area_of(target.global_position)
		if arena.breakables.has(area):
			var bp: BreakablePillar = arena.breakables[area]
			var to_b := bp.global_position - global_position
			to_b.y = 0
			if not bp.is_broken() and to_b.length() < 2.6:
				_smash = bp
				_combo_left = 2
				_start_attack("slash1")
				return true
	# 돌기둥 너머에 상대가 서 있으면: 기둥을 쳐서 상대 쪽으로 쓰러뜨린다 (금이 많이 갔을수록 자주)
	if _direct and stamina > 25.0:
		for v in arena.breakables.values():
			var bp := v as BreakablePillar
			if bp == null or bp.is_broken():
				continue
			var to_b := bp.global_position - global_position
			to_b.y = 0
			if to_b.length() > 2.6 or not bp.would_crush(global_position, target):
				continue
			if randf() < (0.75 if bp.hp <= 2 else 0.3):
				_smash = bp
				_face = to_b.normalized()
				_combo_left = 0
				_start_attack("heavy" if bp.hp <= 2 else "slash1")
				stats["pillar_drop"] = stats.get("pillar_drop", 0) + 1
				return true
	return false


func _want_pickup(pk: ArenaPickup) -> bool:
	var d_me := global_position.distance_to(pk.global_position)
	var d_t := target.global_position.distance_to(pk.global_position)
	if _dist < 2.4 and absf(_dy) < 1.0:
		return false   # 바로 앞에서 싸우는 중이면 싸움부터
	if arena and arena.find_path(global_position, pk.global_position, traits.get("wall_climb", false)).is_empty():
		return false   # 갈 수 없는 곳 (벽을 못 타는데 기둥 꼭대기 등): 쳐다보며 맴돌지 않는다
	if pk.kind == "heal" and hp < max_hp * 0.75 and d_me < 24.0:
		return true
	return d_me < d_t + 2.5 and d_me < 18.0


func _seeking() -> bool:
	return _seek != null and is_instance_valid(_seek) and not _seek.taken


## 길찾기 목표: 무너질 곳이면 안전한 곳, 아이템을 노리면 아이템, 아니면 상대
func _nav_goal() -> Vector3:
	if rides.walking():
		return rides.goal()
	if arena and arena.is_doomed(global_position):
		return arena.safe_spawn(self)
	if _duty() == "go":
		return team_brain.zone.guard_point(self)
	if _seeking():
		return _seek.global_position
	return target.global_position


func _needs_nav() -> bool:
	var duty := _duty()
	if duty != "":
		return duty == "go"
	return not _direct or _seeking() or (arena != null and arena.is_doomed(global_position))


# --- 점령전 (scripts/net/conquest.gd) ---

## 점령 자리에 대해 지금 할 일: "" 없음(싸운다), "go" 자리로 간다, "guard" 자리에서 기다린다
func _duty() -> String:
	return team_brain.zone.duty(self) if team_brain != null and team_brain.zone != null else ""


## 자리로 가거나 지키는 중이면 true. 지키는 동안에도 던지는 무기는 멀리 있는 상대를 쏜다
func _think_zone() -> bool:
	var duty := _duty()
	if duty == "":
		return false
	if rides.busy() and rides.phase not in ["air", "cap"]:
		rides.stop()   # 자리로 가는 게 먼저다: 타던 장치에서 내려 길을 찾는다
	sm.go("approach" if duty == "go" else "circle")
	_think_t = 0.2
	if duty == "guard" and not target.dead and Weapons.get_weapon(weapon).ai.has("throw") and (ammo > 0 or ammo_max <= 0) \
			and stamina > 30.0 and _dist > 3.2 and _dist < 24.0 and randf() < 0.3 and _clear_line_to_target():
		_combo_left = 0
		_start_attack("heavy")
	return true


## 지키는 자리로 돌아가고, 다 왔으면 좌우로 조금씩 움직인다
func _guard_move() -> Vector3:
	var to: Vector3 = team_brain.zone.guard_point(self) - global_position
	to.y = 0
	var mv := Vector3(-_dir.z, 0, _dir.x) * _strafe_dir * STRAFE_SPEED * 0.4
	if to.length() > 0.9:
		mv = to.normalized() * _speed() * 0.8
	return mv + team_brain.separation(self)


## 상대 뒤쪽이 낭떠러지거나 높은 곳 끝인가
func _target_near_edge() -> bool:
	var away := target.global_position - global_position
	away.y = 0
	if away.length() < 0.1:
		return false
	var p := target.global_position + away.normalized() * 2.2
	return not vkit.ground_near(p, 2.6)


## 뛰어내릴 앞쪽이 막혀 있지 않나 (벽이나 기둥이 없고, 상대가 선 곳에 바닥이 있다)
func _clear_line_to_target() -> bool:
	_ray.exclude = [get_rid(), target.get_rid()]
	_ray.from = global_position + Vector3.UP * 1.0
	_ray.to = _ray.from + _dir * minf(_dist, 2.5)
	if not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
		return false
	return vkit.ground_near(target.global_position, 1.0)


## 걸어가는 쪽이 낭떠러지(또는 곧 무너질 바닥)면 옆으로 비키거나 멈춘다
func _edge_guard(mv: Vector3) -> Vector3:
	if arena == null or mv.length() < 0.3 or not is_on_floor():
		return mv
	var ahead := global_position + Vector3(mv.x, 0, mv.z).normalized() * 1.3
	var doomed_ahead := arena.is_doomed(ahead) and not arena.is_doomed(global_position)
	if not doomed_ahead and vkit.ground_near(ahead, 2.2):
		return mv
	stats["edge_avoid"] = stats.get("edge_avoid", 0) + 1
	var side := Vector3(-mv.z, 0, mv.x).normalized()
	for s in [1.0, -1.0]:
		var q: Vector3 = global_position + side * s * 1.3
		if vkit.ground_near(q, 2.2) and not (arena.is_doomed(q) and not arena.is_doomed(global_position)):
			return side * s * mv.length() * 0.8
	return Vector3.ZERO


# --- 낙하 찍기 ---

var _leap_v := Vector3.ZERO


func _leap_plunge() -> void:
	var fall := maxf(-_dy, 0.5)
	var t := sqrt(2.0 * fall / _gravity) + 0.35
	_leap_v = _dir * clampf(_dist / t, 2.0, 8.0)
	velocity = _leap_v + Vector3.UP * 3.5
	_attack = "plunge"
	stats["move_plunge"] = stats.get("move_plunge", 0) + 1
	spend_stamina(float(_mv("plunge").cost))
	sm.go("plunge")


func _plunge_enter(_d: Dictionary) -> void:
	_plunge_landed = false
	_plunge_from = global_position.y
	_combo_left = 0
	rig.set_pose(_mv("plunge").body.windup, 10.0)
	rig.glow(Color(1.0, 0.15, 0.1), 3.0)
	_play("warn_heavy")
	_play("jump")
	combat_event.emit("위에서 내려온다!", Color(1.0, 0.45, 0.3))


func _plunge_update(_delta: float) -> void:
	var data: Dictionary = _mv("plunge")
	if _plunge_landed:
		_turn_speed = 2.0
		if _state_t >= float(data.ai_recover) * _atk_mult():
			_back_to_neutral()
		return
	_face = _dir
	# 상대 쪽으로 몸을 틀며 내려간다
	_move = _leap_v.lerp(_dir * clampf(_dist * 2.5, 0.0, 8.0), 0.5)
	if _state_t > 0.3 or velocity.y < 0.0:
		velocity.y = minf(velocity.y, -16.0)
		rig.set_pose(data.body.strike, 18.0)
	if is_on_floor() and _state_t > 0.1:
		_plunge_impact()
	elif _state_t > 3.0:
		_back_to_neutral()


func _plunge_impact() -> void:
	var data: Dictionary = _mv("plunge")
	_plunge_landed = true
	sm.time = 0.0
	velocity = Vector3.ZERO
	_move = Vector3.ZERO
	_leap_v = Vector3.ZERO
	_play("plunge_impact")
	Fx.impact(get_parent(), global_position + Vector3.UP * 0.1, Vector3.UP, Color(0.82, 0.74, 0.6), 26)
	rig.glow(rig.blade_mat.emission, 0.0)
	var drop := maxf(_plunge_from - global_position.y, 0.0) + 1.0
	var dmg := int(lerpf(float(data.damage), float(data.damage_max), clampf((drop - 1.6) / 6.0, 0.0, 1.0)))
	var to_t := target.global_position - global_position
	var dy := to_t.y
	to_t.y = 0
	if to_t.length() <= float(data.reach) and absf(dy) < 1.5:
		var info := {"move": "plunge", "damage": int(round(dmg * build.damage_mult() * vkit.damage_mult() * _damage_scale)),
				"react": data.react, "guard": data.guard, "dir": data.get("dir", "high"),
				"pressure": build.guard_pressure(), "power": vkit.powered(), "knockdown": true}
		var result := target.hit_by(info, self)
		if result in ["hit", "guard_broken"]:
			stats["plunge_hit"] = stats.get("plunge_hit", 0) + 1
			Fx.impact(get_parent(), target.global_position + Vector3(0, 1.3, 0), Vector3.UP, Color(0.75, 0.1, 0.08), 18)
		elif result == "dodged":
			_dodged_by_target += 1
	vkit.reset_fall()


# --- 난간 매달리기 ---

func _try_hang() -> bool:
	if _flying:
		return false
	if _hang_cd > 0.0 or velocity.y > -1.0 or is_on_floor():
		return false
	if not (state in ["idle", "approach", "circle", "recover"] or (state == "stagger" and _state_t > 0.2)):
		return false
	var ledge := vkit.find_ledge(-global_transform.basis.z)
	if ledge.is_empty():
		var back := Vector3(-_push.x, 0, -_push.z)
		if back.length() > 0.5:
			ledge = vkit.find_ledge(back)
	if ledge.is_empty():
		return false
	sm.go("hang", ledge)
	return true


func _hang_enter(d: Dictionary) -> void:
	_hang = d
	var n: Vector3 = d.n
	var p: Vector3 = d.point
	global_position = Vector3(p.x, float(d.y) - 1.35, p.z) + n * 0.45
	_play("hang")
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	rotation.y = atan2(n.x, n.z)
	_hang_hold = randf_range(0.35, 0.9)
	vkit.reset_fall()
	rig.set_pose(MoveSet.BODY_POSES.hang, 12.0)
	rig.glow(rig.blade_mat.emission, 0.0)
	stats["hang"] = stats.get("hang", 0) + 1
	combat_event.emit("상대가 난간에 매달렸다!", Color(1.0, 0.8, 0.5))


func _hang_update(delta: float) -> void:
	_move = Vector3.ZERO
	velocity = Vector3.ZERO
	_face = -(_hang.n as Vector3)
	_turn_speed = 20.0
	spend_stamina(VerticalKit.HANG_COST * delta)
	if _state_t < _hang_hold:
		return
	var ledge_y: float = _hang.y
	var lp: Vector3 = _hang.point
	var t_flat := Vector2(target.global_position.x - lp.x, target.global_position.z - lp.z).length()
	# 상대가 난간 위 바로 앞에 있으면 뛰어오르며 벤다
	if t_flat < 3.2 and absf(target.global_position.y - ledge_y) < 0.6 and stamina > 8.0:
		_after_climb_attack = "ledge_slash"
	sm.go("climb", {"top": ledge_y, "dir": -(_hang.n as Vector3)})


func _hit_while_hanging(info: Dictionary, dir: Vector3) -> String:
	_apply_damage(int(info.damage), dir, false)
	if dead:
		return "hit"
	_hang_cd = 1.0
	_push = (_hang.n as Vector3) * 2.5
	velocity = Vector3.DOWN
	vkit.knock()
	combat_event.emit("상대가 난간에서 떨어진다!", Color(1.0, 0.8, 0.4))
	_stagger(MoveSet.REACTIONS.flinch.time, false)
	return "hit"


# --- 짚라인 ---

func _zip_enter(d: Dictionary) -> void:
	_zip = d.z
	_zip_t = d.t
	_zip_s = d.get("s", 1)
	_zip.rider_count += 1
	rig.set_pose(MoveSet.BODY_POSES.climb, 12.0)
	stats["zip"] = stats.get("zip", 0) + 1
	_play("zip_attach")
	Audio.loop_start("zip_ai_%d" % get_instance_id(), "zip_loop", self, -3.0)


func _zip_update(delta: float) -> void:
	if not is_instance_valid(_zip) or not _zip.alive:
		_zip_leave(Vector3.ZERO)
		return
	# 끝에서 막 잡았으면 먼저 줄 밑으로 붙는다 (한 번에 순간 이동하지 않게)
	var to_line := _zip.feet_at(_zip_t) - global_position
	if to_line.length() > 0.5:
		velocity = to_line.limit_length(18.0)
		_move = Vector3(velocity.x, 0, velocity.z)
		return
	_zip_t += _zip.step(_zip_s, delta)
	var zdir := _zip.dir_s(_zip_s)
	_face = Vector3(zdir.x, 0, zdir.z).normalized()
	_turn_speed = 12.0
	# 지나가는 길 아래에 상대가 있으면 손을 놓고 내리꽂는다
	var below := global_position.y - target.global_position.y
	if below > 2.0 and _dist < 3.0 and stamina > float(_mv("plunge").cost) * 0.5:
		_zip_leave(Vector3.ZERO)
		_leap_v = _dir * 2.0
		_attack = "plunge"
		stats["move_plunge"] = stats.get("move_plunge", 0) + 1
		spend_stamina(float(_mv("plunge").cost))
		sm.go("plunge")
		return
	if _zip.at_end(_zip_t, _zip_s):
		_zip_leave(zdir * 5.0 + Vector3.UP * 2.0)
		_path_i += 1
		_back_to_neutral()
		sm.go("approach")
		return
	var v := (_zip.feet_at(clampf(_zip_t, 0.0, 1.0)) - global_position) / maxf(delta, 0.001)
	velocity = v
	_move = Vector3(v.x, 0, v.z)


func _zip_leave(v: Vector3) -> void:
	Audio.loop_stop("zip_ai_%d" % get_instance_id())
	_play("zip_release")
	if is_instance_valid(_zip):
		_zip.rider_count -= 1
	_zip = null
	velocity = v
	_push = Vector3(v.x, 0, v.z)
	vkit.reset_fall()


# --- 발판과 짚라인 길 ---

## 길이 '발판' 이나 '짚라인' 일 때 움직일 방향. 처리할 게 아니면 null 대신 ZERO 와 false.
func _nav_special(wp: Dictionary, dir: Vector3, hd: float) -> Variant:
	# 다음 길이 발판이면, 발판이 내 높이에 와서 멈춰 있을 때만 올라선다 (밑에 서 있으면 내려오지 못한다)
	if wp.kind != "lift" and _path_i + 1 < _path.size() and _path[_path_i + 1].kind == "lift":
		var nl: ArenaLift = arena.lifts[_path[_path_i + 1].ref]
		var nc := nl.center()
		var noff := Vector2(global_position.x - nc.x, global_position.z - nc.z)
		var riding := noff.length() < 1.0 and absf(global_position.y - nl.surface_y()) < 0.4
		if not riding and not nl.resting_at(global_position.y):
			_stuck_t = 0.0
			if noff.length() < 2.3:
				if noff.length() < 0.2:
					noff = Vector2(1, 0)
				return Vector3(noff.x, 0, noff.y).normalized() * 3.0
			return dir * _speed() if noff.length() > 3.2 else Vector3.ZERO
	match wp.kind:
		"launch":
			# 바람 발판: 발판 한가운데로 걸어 올라가면 발판이 날려 보낸다
			if _flying:
				return Vector3.ZERO
			var pad: LaunchPad = arena.pads[wp.ref]
			var to_pad := pad.global_position - global_position
			to_pad.y = 0
			_stuck_t = 0.0
			if to_pad.length() > 6.0:
				_repath_t = 0.0   # 발판에서 멀어졌다 (밀려났다 등): 길을 다시 찾는다
			_face = to_pad.normalized() if to_pad.length() > 0.1 else _face
			return to_pad.normalized() * _speed() if to_pad.length() > 0.1 else Vector3.ZERO
		"lift":
			var lift: ArenaLift = arena.lifts[wp.ref]
			var c := lift.center()
			var off := Vector2(global_position.x - c.x, global_position.z - c.z)
			_stuck_t = 0.0
			if off.length() < 1.0 and absf(global_position.y - lift.surface_y()) < 0.4:
				# 타고 있다: 가운데에 서서 기다린다
				return Vector3(c.x - global_position.x, 0, c.z - global_position.z) * 2.0
			if lift.resting_at(global_position.y):
				return dir * _speed()
			# 발판이 오기를 옆에서 기다린다 (밑에 서 있으면 내려오지 않는다)
			if off.length() < 2.1:
				if off.length() < 0.3:
					var prev: Vector3 = _path[maxi(_path_i - 1, 0)].pos if _path_i > 0 else global_position + Vector3.RIGHT
					off = Vector2(global_position.x - c.x, global_position.z - c.z) + Vector2(prev.x - c.x, prev.z - c.z).normalized() * 0.5
					if off.length() < 0.3:
						off = Vector2(1, 0)
				return Vector3(off.x, 0, off.y).normalized() * 3.0
			return Vector3.ZERO
		"zip":
			var z: Zipline = arena.ziplines[wp.ref]
			if not z.alive:
				_repath_t = 0.0
				return Vector3.ZERO
			# 양방향: 가려는 곳(wp.pos)에서 먼 쪽 끝이 타는 곳
			var s := 1 if (wp.pos as Vector3).distance_to(z.b) < (wp.pos as Vector3).distance_to(z.a) else -1
			var end_p: Vector3 = z.a if s > 0 else z.b
			var start := Vector2(end_p.x - global_position.x, end_p.z - global_position.z)
			if start.length() < 1.4 and is_on_floor():
				var e := z.end_near(global_position)
				if not e.is_empty() and e[1] == s:
					# 플레이어가 F 로 타는 것처럼 끝에서 바로 잡는다
					sm.go("zip", {"z": z, "t": e[0], "s": s})
					return Vector3.ZERO
				velocity.y = 5.6
				_zip_want = wp.ref
				_zip_want_s = s
				_zip_want_t = 0.0
				return Vector3.ZERO
			var to := Vector3(start.x, 0, start.y)
			_face = to.normalized()
			return to.normalized() * _speed()
	return null


# --- 매 프레임 (move_and_slide 다음) ---

func _vertical_tick(delta: float) -> void:
	_hang_cd = maxf(_hang_cd - delta, 0.0)
	rides.cooldown(delta)
	rides.air_tick(delta)
	if _zip_want >= 0:
		_zip_want_t += delta
		if not is_on_floor() and state != "zip" and arena:
			var z: Zipline = arena.ziplines[_zip_want]
			var t := z.grab_t(global_position, _zip_want_s)
			if t >= 0.0:
				_zip_want = -1
				sm.go("zip", {"z": z, "t": t, "s": _zip_want_s})
		elif _zip_want_t > 0.4 and is_on_floor():
			_zip_want = -1
			_repath_t = 0.0
	if active and not dead and arena and not rides.busy():
		_try_hang()
	var f := vkit.tick(delta, is_on_floor())
	if f == -1:
		_fall_into_void()


func _fall_into_void() -> void:
	stats["void"] = stats.get("void", 0) + 1
	if rides.busy():
		stats["ride_void"] = stats.get("ride_void", 0) + 1
		rides.stop()
	if state == "zip":
		_zip_leave(Vector3.ZERO)
	global_position = arena.safe_spawn(self) if arena else Vector3(0, 0.1, 0)
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	vkit.reset_fall()
	_iframes = 1.0
	_repath_t = 0.0
	if arena and arena.director.running and not dead:
		var dmg := int(ceilf(max_hp * VerticalKit.VOID_DAMAGE))
		combat_event.emit("상대가 낭떠러지로! -%d" % dmg, Color(1.0, 0.85, 0.35))
		_apply_damage(dmg, Vector3.ZERO, true, "fall_void")
		if not dead:
			_back_to_neutral()


## 맞은 결과에 따라 날려 보내기와 넘어짐을 붙인다 (_take_hit 은 그대로 두고 바깥에서)
func _after_hit(result: String, info: Dictionary, dir: Vector3) -> void:
	if dead or result != "hit" or float(info.get("pull", 0.0)) > 0.0:
		return
	vkit.knock(VerticalKit.FLINCH_KNOCK_TIME)
	var l := VerticalKit.launch_for(info)
	if l != Vector2.ZERO:
		apply_knockback(Vector3(dir.x, 0, dir.z).normalized() * l.x + Vector3.UP * l.y)
	if info.get("knockdown", false):
		_stagger(MoveSet.REACTIONS.knockdown.time)
		rig.react("knockdown")   # 넘어졌다 일어난다 (몸 동작)


## 강한 공격이나 던지기로 날려 보낸다
func apply_knockback(vec: Vector3) -> void:
	_push = Vector3(vec.x, 0, vec.z)
	velocity.x = vec.x
	velocity.z = vec.z
	velocity.y = maxf(velocity.y, vec.y)
	vkit.knock()


func is_hanging() -> bool:
	return state == "hang"


func on_pickup(kind: String) -> void:
	_seek = null
	_play("pickup_get", -3.0)
	if kind == "power":
		rig.glow(Color(1.0, 0.55, 0.2), 1.5)


## 부서지는 기둥을 노리고 휘두를 때: 기둥에 닿으면 true
func _try_smash(data: Dictionary) -> bool:
	if _smash == null or not is_instance_valid(_smash) or _smash.is_broken():
		return false
	var to_b := _smash.global_position - global_position
	to_b.y = 0
	if to_b.length() > float(data.reach) + 1.0:
		return false
	_hit_done = true
	var info := {"move": _attack, "damage": int(data.damage), "react": data.react, "guard": data.guard}
	_smash.take_hit(info, to_b.normalized(), self)
	stats["smash"] = stats.get("smash", 0) + 1
	return true


## 지금 올라타 있는 발판이 있나
func _riding_lift() -> bool:
	if arena == null:
		return false
	for l in arena.lifts:
		var c := l.center()
		if absf(global_position.x - c.x) < 1.15 and absf(global_position.z - c.z) < 1.15 \
				and absf(global_position.y - l.surface_y()) < 0.4:
			return true
	return false


# ---------------- 필살기 ----------------
# 게이지가 다 차면, 그 무기 필살기가 잘 맞을 거리에서 쓴다. 수치는 Weapons.WEAPONS[무기].special.
# 준비 동작은 금빛으로 빛난다 → 플레이어는 막지 말고 대시로 피해야 한다.

func add_gauge(amount: float) -> void:
	if amount <= 0.0 or dead or (_attack == "special" and state in ["windup", "strike"]):
		return
	var before := gauge
	gauge = minf(gauge + PartyRules.gauge(amount), Weapons.GAUGE_MAX)
	if gauge != before:
		gauge_changed.emit(gauge, Weapons.GAUGE_MAX)


func _try_special() -> bool:
	if squad and not squad.may_ult():
		return false
	if gauge < Weapons.GAUGE_MAX or target.sm.state == "iron" or randf() > _special_chance:
		return false
	var sp := _mv("special")
	var ok := false
	match str(sp.effect):
		"whirl":
			ok = _dist < float(sp.reach) - 0.4
		"quake":
			ok = _dist < float(sp.reach) - 0.8
		"shadow":
			ok = _dist > 1.8 and _dist < float(sp.jump)
		"rush":
			ok = _dist > 2.5 and _dist < float(sp.rush_speed) * float(sp.active) + 1.5
		"takedown":
			ok = _dist > 1.4 and _dist < float(sp.rush_speed) * float(sp.active) + 1.0
		"flurry":
			ok = _dist < float(sp.reach) - 0.3
		"storm":
			ok = _dist > 2.0 and _dist < float(sp.reach) and _clear_line_to_target()
		"yank":
			ok = _dist > 2.6 and _dist < float(sp.reach) - 1.5 and _clear_line_to_target()
		"volley":
			ok = _dist > 4.0 and _dist < 30.0
		"bolt":
			ok = _dist > 2.5 and _dist < float(sp.reach) and _clear_line_to_target()
		"vow":
			# 상대가 휘두르려 할 때 받아치거나, 떨어져 있으면 검기
			ok = (_dist < 4.0 and target.attack_threat()) or (_dist > 3.0 and _dist < 12.0 and _clear_line_to_target())
		"colossus":
			ok = _dist < float(sp.len_min) + 2.0 and _clear_line_to_target()
		"dance":
			ok = _dist > 2.2 and _dist < float(sp.jump)   # 떨어져 있을 때 번개처럼 파고든다
		"javelin":
			ok = _dist > 3.5 and _dist < float(sp.throw_dist) - 2.0 and _clear_line_to_target()
		"spinwall":
			ok = _dist < 4.5 or (target.attack_threat() and _dist < 7.0)
		"orbit":
			ok = _dist < 8.0 and not is_instance_valid(_ult_orbit)
		"meteor":
			ok = _dist > 1.2 and _dist < float(sp.rush_speed) * float(sp.rush_time) + 1.0
		"vortex":
			ok = _dist < float(sp.pull_radius) - 1.0
		"snipe":
			ok = _dist > 4.0 and _dist < 40.0 and _clear_line_to_target()
		"leap":
			ok = _dist > 2.0 and _dist < float(sp.leap_range) - 1.0
		"gundance":
			ok = _dist > 2.0 and _dist < 20.0 and _clear_line_to_target()
		"bulwark":
			ok = _dist > 1.2 and _dist < float(sp.rush_speed) * float(sp.active) - 2.0 and _clear_line_to_target()
		"reap":
			ok = _dist < float(sp.radius) - 1.2 and target.is_on_floor() and _clear_line_to_target()
		"tempest":
			ok = _dist > 1.8 and _dist < 12.0 and _clear_line_to_target()
	if not ok or absf(_dy) > 1.2:
		return false
	gauge = 0.0
	gauge_changed.emit(gauge, Weapons.GAUGE_MAX)
	stats["special"] = stats.get("special", 0) + 1
	_combo_left = 0
	_start_attack("special")
	return true


func _special_strike(data: Dictionary) -> void:
	match str(data.effect):
		"storm", "volley":
			_hit_done = true
		"bolt":
			_hit_done = true
			var binfo := {"move": "special", "react": data.react, "guard": data.guard, "dir": data.dir,
					"damage": int(round(float(data.damage) * build.damage_mult() * vkit.damage_mult() * _damage_scale)),
					"pressure": build.guard_pressure() * 2.0, "power": vkit.powered(), "knockdown": bool(data.get("knockdown", false)),
					"push": float(data.get("push", 0.0)), "lift": float(data.get("lift", 2.0))}
			MagicFx.bolt(get_parent(), self, target.global_position, target, binfo,
					float(data.delay) * (1.15 if tutor else 1.0), float(data.radius), float(data.get("track", 0.3)))
			if rig.blade_tip != null:
				Fx.sparks(get_parent(), rig.blade_tip.global_position, Vector3.UP, 24, build.accent().lightened(0.4))
		"yank":
			_hit_done = true
			_yank_throw(data)
		"takedown":
			rig.reach = 1.0
		"shadow":
			# 상대 등 뒤로 순간이동
			Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 18, Color(0.5, 0.35, 0.9))
			var back := target.global_transform.basis.z
			back.y = 0
			back = back.normalized()
			var spot := target.global_position + back * 1.3
			for side in [back, back.rotated(Vector3.UP, 1.2), back.rotated(Vector3.UP, -1.2)]:
				_ray.from = target.global_position + Vector3.UP
				_ray.to = _ray.from + side * 1.6
				_ray.exclude = [get_rid(), target.get_rid()]
				if get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
					spot = target.global_position + side * 1.3
					break
			global_position = Vector3(spot.x, target.global_position.y + 0.05, spot.z)
			var look := target.global_position - global_position
			look.y = 0
			rotation.y = atan2(-look.x, -look.z)
			_dir = look.normalized()
			_dist = look.length()
			_iframes = 0.2
			Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 18, Color(0.5, 0.35, 0.9))
		"quake":
			velocity.y = minf(velocity.y, -10.0)
			for i in 10:
				var a := TAU * float(i) / 10.0
				Fx.sparks(get_parent(), global_position - global_transform.basis.z * 1.6 + Vector3(cos(a), 0.1, sin(a)) * 1.4,
						Vector3(cos(a), 0.6, sin(a)), 8, Color(1.0, 0.75, 0.35))



# ---------------- 무기별 필살기 (2026-12 개편, 플레이어와 같은 것) ----------------
# 공용 효과·판정은 UltKit. 온라인 상대 몸(NetDuelist)은 _ult_live() 가 false: 보이기만 하고 맞히거나 몸을 옮기지 않는다.

const ULT_EFFECTS := ["vow", "colossus", "dance", "javelin", "spinwall", "orbit", "meteor", "vortex", "snipe", "leap", "gundance",
		"bulwark", "reap", "tempest"]

var _ult := {}
var _ult_drive := false          # 필살기가 몸 움직임을 직접 정한다
var _ult_hold := false           # 휘두르기가 정해진 시간으로 끝나지 않는다 (날아가는 중 등)
var _ult_orbit: UltKit.Orbit
var _ult_blade: GiantFx.Blade
var _ult_disc: UltFx.Wheel
var _ult_wall: UltFx.Wall          # 성벽 돌격 빛 방패
var _ult_charge: UltFx.Charge     # 활에 모이는 빛
var _ult_laser: UltKit.Laser


func _ult_live() -> bool:
	return true


func _is_ult(data: Dictionary) -> bool:
	return _attack == "special" and str(data.get("effect", "")) in ULT_EFFECTS


func _ult_ai_info(data: Dictionary, dmg: float, extra := {}) -> Dictionary:
	var info := {"move": "special", "react": data.react, "guard": data.guard, "dir": data.dir,
			"damage": int(round(dmg * build.damage_mult() * vkit.damage_mult() * _damage_scale)),
			"pressure": build.guard_pressure() * 2.0, "power": vkit.powered(),
			"push": float(data.get("push", 0.0)), "lift": float(data.get("lift", 2.0)),
			"knockdown": bool(data.get("knockdown", false))}
	info.merge(extra, true)
	return info


func _ult_landed(r: String, body: Node3D, info: Dictionary) -> void:
	stats["res_" + r] = stats.get("res_" + r, 0) + 1
	if UltKit.landed(r) and is_instance_valid(body):
		UltKit.impact_fx(self, body, info, str(_ult_effect))
		if str(info.get("react", "")) == "stagger":
			_hitstop(true)


var _ult_effect := ""   # 지금 쓰는 필살기 (맞았을 때 색)


## 준비 시작 (_windup_enter 끝)
func _ult_windup_enter(data: Dictionary) -> void:
	_ult = {}
	_ult_drive = false
	_ult_hold = false
	_ult_effect = str(data.effect)
	UltKit.cast_fx(self, _ult_effect, rig)
	match str(data.effect):
		"colossus":
			# 얼마나 모을지 판마다 다르다 → 언제 놓을지 보고 피해야 한다
			_windup_len *= randf_range(0.75, 1.35)
			if rig.blade_tip != null:
				UltFx.use(self)
				_ult_blade = GiantFx.blade(rig.blade_tip, self)
		"snipe":
			_ult.aim = target.global_position + Vector3.UP * 1.1 if target else global_position
			_ult_laser = UltKit.laser(self)
			if rig.blade_tip != null:
				UltFx.use(self)
				_ult_charge = UltFx.charge(rig.blade_tip, "snipe", _windup_len)


func _ult_windup_update(data: Dictionary, delta: float) -> void:
	match str(data.effect):
		"colossus":
			var k := clampf(_state_t / maxf(float(data.hold_max), 0.1), 0.0, 1.0)
			if is_instance_valid(_ult_blade):
				_ult_blade.scale = _ult_blade.scale.lerp(Vector3(1.0 + k, 0.6 + 2.2 * k, 1.0), clampf(delta * 14.0, 0.0, 1.0))
			rig.tremble = 0.3 + k * 0.6
		"snipe":
			# 조준점이 상대를 조금 늦게 따라간다 → 마지막에 옆으로 비켜서면 빗나간다
			if target:
				var want := target.global_position + Vector3.UP * 1.1
				_ult.aim = (_ult.aim as Vector3).lerp(want, clampf(delta * 3.2, 0.0, 1.0))
			if is_instance_valid(_ult_laser):
				var eye := global_position + Vector3.UP * 1.45
				var dir: Vector3 = ((_ult.aim as Vector3) - eye).normalized()
				var k := clampf(_state_t / maxf(_windup_len, 0.1), 0.0, 1.0)
				_ult_laser.set_line(eye + dir * 0.6, eye + dir * 40.0, 0.05 + 0.06 * k, 0.45 + 0.5 * k)
			_face = (_ult.aim as Vector3) - global_position


## 휘두르는 순간 (_strike_enter)
func _ult_strike(data: Dictionary) -> void:
	_hit_done = true   # 보통 휘두르기 판정은 쓰지 않는다
	var live := _ult_live()
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	match str(data.effect):
		"vow":
			_ult.stance = true
			UltFx.use(self)
			rig.glow(UltKit.color_of("vow"), 3.0)
			UltFx.vow_stance(get_parent(), global_position)
		"colossus":
			var k := clampf(_windup_len / maxf(float(data.hold_max), 0.1), 0.0, 1.0)   # 오래 모았을수록
			var length := lerpf(float(data.len_min), float(data.len_max), k)
			var big := k >= 0.66
			if live:
				var info := _ult_ai_info(data, lerpf(float(data.damage), float(data.damage_max), k),
						{"guard": "unblockable" if big else "break", "knockdown": big, "push": 6.0 + 6.0 * k})
				for b in UltKit.in_band(self, global_position, fwd, length, 1.3 + 0.5 * k):
					UltKit.strike(self, b, info)
				_push = fwd * float(data.lunge)
			UltFx.use(self)
			GiantFx.release(self, global_position + fwd * 0.6, fwd, length, k)
			_play("slam")
			if is_instance_valid(_ult_blade):
				_ult_blade.release()
		"dance":
			_ult.i = 0
			_ult_drive = live
		"javelin":
			var from := global_position + Vector3.UP * 1.5 + fwd * 0.5
			var aim := target.global_position + Vector3.UP * 1.1 if target else from + fwd * 10.0
			if target:
				var tt := from.distance_to(aim) / 46.0
				aim += Vector3(target.velocity.x, 0, target.velocity.z) * tt * 0.5
			UltKit.javelin(self, from, (aim - from).normalized(), _ult_ai_info(data, float(data.damage)), live, float(data.throw_dist))
			_ult_hold = true
			_ult.flying = false
			_play(_wsnd("swing_heavy"))
		"spinwall":
			_ult.tick = 0.0
			UltFx.use(self)
			_ult_disc = UltFx.wheel(self, 1.05)
			_ult_disc.position = Vector3(0, 1.2, -0.75)
		"orbit":
			if is_instance_valid(_ult_orbit):
				_ult_orbit.queue_free()
			_ult_orbit = UltKit.orbit(self, _ult_ai_info(data, float(data.tick_damage), {"guard": "normal", "react": "flinch", "push": 1.0, "lift": 1.0}),
					_ult_ai_info(data, float(data.shot_damage)), live, float(data.life))
		"meteor":
			_ult.stage = "rush"
			UltFx.use(self)
			UltFx.meteor_rush(get_parent(), global_position, fwd, float(data.rush_speed), float(data.rush_time))
			_ult_drive = live
			_ult_hold = true
		"vortex":
			var tick := _ult_ai_info(data, float(data.tick_damage), {"guard": "unblockable", "react": "flinch", "push": -float(data.pull_speed), "lift": 1.2, "knockdown": false})
			UltKit.vortex(self, tick, _ult_ai_info(data, float(data.damage)), live, float(data.life))
			_ult_hold = true
		"snipe":
			var eye := global_position + Vector3.UP * 1.45
			var aim: Vector3 = _ult.get("aim", eye + fwd * 10.0)
			var dir := (aim - eye).normalized()
			var to := eye + dir * float(data.range)
			var k := clampf(_windup_len / maxf(float(data.hold_max), 0.1), 0.0, 1.0)
			if live:
				var info := _ult_ai_info(data, lerpf(float(data.damage), float(data.damage_max), k), {"knockdown": k >= 0.8, "push": 4.0 + 6.0 * k})
				for b in UltKit.foes(self, float(data.range)):
					if UltKit.body_line_dist(b, eye, to) < 0.55:
						UltKit.strike(self, b, info, dir)
			UltFx.use(self)
			UltFx.snipe(self, rig.blade_tip.global_position if rig.blade_tip else eye, to, UltKit.wall_hit(self, eye, to), k)
			_play("arrow_release")
			_play("bolt_strike", -6.0)
		"leap":
			if live:
				var spot := target.global_position + Vector3(target.velocity.x, 0, target.velocity.z) * 0.3 if target else global_position + fwd * 6.0
				var flat := Vector3(spot.x - global_position.x, 0, spot.z - global_position.z)
				var tt := clampf(flat.length() / 14.0, 0.5, 0.85)
				var dy := spot.y - global_position.y
				velocity = flat / tt + Vector3.UP * ((dy + 0.5 * _gravity * tt * tt) / tt)
				_ult.air = tt
				_ult_drive = true
			_ult.t = 0.0
			_ult_hold = true
			_play("jump")
			UltFx.use(self)
			UltFx.leap_jump(get_parent(), global_position)
		"gundance":
			_ult.i = -1
			_ult_drive = live
		"bulwark":
			_ult.tick = 0.0
			UltFx.use(self)
			_ult_wall = UltFx.bulwark(self, 1.25)
			_ult_wall.position = Vector3(0, 1.15, -1.1)
		"reap":
			UltFx.use(self)
			UltFx.reap(get_parent(), global_position, fwd, float(data.radius))
			if live:
				var pull := _ult_ai_info(data, float(data.sweep_damage), {"guard": "unblockable", "react": "flinch", "push": 0.0, "lift": 0.0, "pull": float(data.gather)})
				for b in UltKit.in_radius(self, global_position, float(data.radius), fwd, 0.15, 2.0, true):
					UltKit.strike(self, b, pull)
		"tempest":
			UltFx.use(self)
			UltFx.gust(get_parent(), global_position + Vector3.UP * 1.3 + fwd * 0.6, fwd, 5.0)
			var carry := _ult_ai_info(data, float(data.tick_damage), {"guard": "normal", "react": "flinch", "push": float(data.speed) * 0.5, "lift": 4.0, "knockdown": false})
			WeaponKit.tempest(self, fwd, carry, _ult_ai_info(data, float(data.damage)), data, live)


func _ult_strike_update(data: Dictionary, delta: float) -> void:
	var live := _ult_live()
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	match str(data.effect):
		"vow":
			_turn_speed = 6.0
			if _ult.has("counter"):
				_ult.counter_t = float(_ult.counter_t) - delta
				if float(_ult.counter_t) <= 0.0 and not _ult.get("struck", false):
					_ult.struck = true
					_vow_counter_ai(data)
			elif _state_t >= float(data.active) - delta * 0.5 and not _ult.get("waved", false):
				_ult.waved = true
				var from := global_position + Vector3.UP * 1.2 + fwd * 0.6
				var aim := target.global_position + Vector3.UP * 0.9 if target else from + fwd
				var dir := (aim - from).normalized()
				dir.y = clampf(dir.y, -0.25, 0.25)
				UltKit.crescent(get_parent(), self, from, dir.normalized(), _ult_ai_info(data, float(data.damage)), live,
						float(data.wave_speed), float(data.wave_life))
				rig.set_pose(data.body.strike, 40.0)
				_play(_wsnd("swing_heavy"))
		"dance":
			var n := int(data.strikes)
			var gap := float(data.active) / float(n)
			while int(_ult.i) < n and _state_t >= gap * float(_ult.i):
				var i := int(_ult.i)
				_ult.i = i + 1
				if target == null:
					break
				var start := global_position
				var last := i == n - 1
				_iframes = maxf(_iframes, 0.12)   # AI 는 옮겨 가는 순간만 무적 (사람 반격 틈을 남긴다)
				if live:
					var ang := UltKit.yaw_to(target.global_position, global_position) + PI + float(i) * 2.51
					global_position = UltKit.spot_around(self, target, ang, 1.35)
					velocity = Vector3.ZERO
					rotation.y = UltKit.yaw_to(global_position, target.global_position)
					UltKit.strike(self, target, _ult_ai_info(data, float(data.last_damage) if last else float(data.damage),
							{"react": "stagger", "push": 5.0, "lift": 3.0} if last else {}))
				UltFx.use(self)
				SkillFx.body_ghost(get_parent(), rig, UltKit.color_of("dance"), 0.3, 0.9)
				UltFx.dance_cut(get_parent(), start + Vector3.UP * 1.1, global_position + Vector3.UP * 1.1, target.global_position + Vector3.UP * 1.1, i, last)
				rig.set_pose(data.body.strike if i % 2 == 0 else data.body.windup, 40.0)
				_play(_wsnd("swing"), -1.0)
			if live:
				velocity = Vector3.ZERO
		"javelin":
			_turn_speed = 0.0
			if _ult.get("flying", false) and live:
				var dest: Vector3 = _ult.dest
				var tb = _ult.get("body")
				if tb is Node3D and is_instance_valid(tb):
					# 꽂힌 상대가 밀려나도 따라간다
					var away := global_position - (tb as Node3D).global_position
					away.y = 0
					dest = (tb as Node3D).global_position + away.normalized() * 1.2 + Vector3.UP * 0.2
				var to := dest - global_position
				_ult.ft = float(_ult.ft) + delta
				if to.length() < 1.0 or float(_ult.ft) > 0.7 or (is_on_wall() and float(_ult.ft) > 0.1):
					_ult.flying = false
					_ult_drive = false
					velocity = Vector3(velocity.x * 0.15, minf(velocity.y, -4.0), velocity.z * 0.15)
					var info := _ult_ai_info(data, float(data.slam_damage), {"knockdown": false, "push": 5.0, "lift": 3.0})
					for b in UltKit.in_radius(self, global_position, float(data.slam_radius)):
						UltKit.strike(self, b, info)
					UltFx.use(self)
					UltFx.spear_slam(get_parent(), global_position, float(data.slam_radius))
					_play("slam")
					_ult_hold = false
					_state_t = maxf(_state_t, float(data.active))
				else:
					velocity = to.normalized() * 28.0
			elif _state_t > 2.0:
				_ult_hold = false
		"spinwall":
			_turn_speed = 2.5
			if live:
				_move = fwd * float(data.walk)
			_ult.tick = float(_ult.tick) - delta
			if float(_ult.tick) <= 0.0:
				_ult.tick = float(data.tick)
				if live:
					var info := _ult_ai_info(data, float(data.tick_damage), {"guard": "normal", "react": "flinch", "push": 3.0, "lift": 1.0})
					for b in UltKit.in_radius(self, global_position, 2.5, fwd, 0.3):
						UltKit.strike(self, b, info)
				_play(_wsnd("swing"), -6.0)
			if _state_t >= float(data.active) - delta * 0.5 and not _ult.get("ended", false):
				_ult.ended = true
				if live:
					for b in UltKit.in_radius(self, global_position, float(data.reach), fwd, 0.2):
						UltKit.strike(self, b, _ult_ai_info(data, float(data.damage)))
				_play(_wsnd("swing_heavy"))
				UltFx.use(self)
				UltFx.staff_end(get_parent(), global_position + fwd * 1.5, fwd)
		"meteor":
			_meteor_ai(data, delta, fwd)
		"bulwark":
			_bulwark_ai(data, delta, fwd)
		"reap":
			_reap_ai(data, fwd)
		"vortex":
			if live and target:
				_move = _dir * 4.2 if _dist > 1.8 else Vector3.ZERO
		"leap":
			_ult.t = float(_ult.t) + delta
			_turn_speed = 0.0
			if (is_on_floor() and float(_ult.t) > 0.15) or float(_ult.t) > float(_ult.get("air", 0.7)) + 0.6:
				_ult_drive = false
				_ult_hold = false
				if live:
					velocity.x *= 0.1
					velocity.z *= 0.1
					var info := _ult_ai_info(data, float(data.damage))
					for b in UltKit.in_radius(self, global_position, float(data.radius), Vector3.ZERO, -1.0, 2.2, true):
						UltKit.strike(self, b, info)
				UltFx.use(self)
				UltFx.leap_land(self, global_position, float(data.radius))
				_play("sp_quake")
				_state_t = maxf(_state_t, float(data.active))
		"gundance":
			var rt := float(data.roll_time)
			var i := mini(int(_state_t / rt), int(data.rolls) - 1)
			if i != int(_ult.i):
				_ult.i = i
				_ult.shot = false
				var side := global_transform.basis.x
				side.y = 0
				_ult.dir = side.normalized() * (1.0 if i % 2 == 0 else -1.0)
				_iframes = maxf(_iframes, 0.18)
				UltFx.use(self)
				UltFx.roll_puff(get_parent(), global_position, _ult.dir)
				rig.flip()
				_play("dash", -3.0)
			var k := fmod(_state_t, rt) / rt
			if live:
				var rd: Vector3 = _ult.dir
				var sp := float(data.roll_speed) * (1.0 - k * 0.6)
				velocity.x = rd.x * sp
				velocity.z = rd.z * sp
			if not _ult.shot and k >= 0.55:
				_ult.shot = true
				_play("gun_shot")
				var muzzle := rig.blade_tip.global_position if rig.blade_tip else global_position + Vector3.UP * 1.3
				if target and UltKit.clear(self, global_position + Vector3.UP * 1.4, target.global_position + Vector3.UP * 1.1):
					for s in 2:
						UltFx.use(self)
						UltFx.gun_shot(get_parent(), muzzle, target.global_position + Vector3.UP * (1.0 + 0.3 * s))
						if live:
							UltKit.strike(self, target, _ult_ai_info(data, float(data.damage), {"guard": "break"} if i >= int(data.rolls) - 1 else {}))


func _bulwark_ai(data: Dictionary, delta: float, fwd: Vector3) -> void:
	if _ult.get("ended", false):
		return
	var live := _ult_live()
	_turn_speed = 1.6
	var caught := UltKit.in_band(self, global_position, fwd, 2.2, float(data.width) * 0.5)
	if live:
		_move = fwd * float(data.rush_speed)
		_ult.tick = float(_ult.tick) - delta
		if float(_ult.tick) <= 0.0 and not caught.is_empty():
			_ult.tick = float(data.tick)
			var info := _ult_ai_info(data, float(data.tick_damage), {"guard": "unblockable", "react": "flinch", "push": float(data.rush_speed) * 1.2, "lift": 0.8, "knockdown": false})
			for b in caught:
				UltKit.strike(self, b, info)
			_play("clash_shield", -4.0)
			if is_instance_valid(_ult_wall):
				_ult_wall.flash()
	var chest := global_position + Vector3.UP * 1.1
	var wall := not UltKit.wall_hit(self, chest, chest + fwd * (2.6 if not caught.is_empty() else 1.0)).is_empty()
	if not wall and _state_t < float(data.active) - delta * 0.5:
		return
	_ult.ended = true
	if is_instance_valid(_ult_wall):
		_ult_wall.queue_free()
	_move = Vector3.ZERO
	var slam := wall and not caught.is_empty()
	if live:
		var dmg := float(data.damage) + (float(data.wall_damage) if slam else 0.0)
		for b in UltKit.in_radius(self, global_position, float(data.reach), fwd, 0.2):
			UltKit.strike(self, b, _ult_ai_info(data, dmg, {"knockdown": slam}))
	UltFx.use(self)
	UltFx.bulwark_end(get_parent(), global_position + fwd * 1.6, fwd, slam)
	_play("slam")
	if live:
		_state_t = maxf(_state_t, float(data.active))


## 대낫: 끌어모은 뒤 머리 위로 치켜들었다가 거둔다
func _reap_ai(data: Dictionary, fwd: Vector3) -> void:
	_turn_speed = 5.0
	var over: Dictionary = _mv("overhead").body
	if not _ult.get("raised", false) and _state_t >= float(data.cut_at) - 0.22:
		_ult.raised = true
		rig.set_pose(over.windup, 20.0)
	if _ult.get("cut", false) or _state_t < float(data.cut_at):
		return
	_ult.cut = true
	rig.set_pose(over.strike, 40.0)
	UltFx.use(self)
	UltFx.reap_cut(get_parent(), global_position + fwd * 1.8, fwd)
	if _ult_live():
		for b in UltKit.in_radius(self, global_position, float(data.cut_radius), fwd, 0.0):
			UltKit.strike(self, b, _ult_ai_info(data, WeaponKit.reap_damage(data, b)))
	_play(_wsnd("swing_heavy"))
	_play("slam", -3.0)


## 한손검: 받아친 뒤 상대 등 뒤로 넘어가 X 자로 벤다
func _vow_counter_ai(data: Dictionary) -> void:
	if target == null or not _ult_live():
		return
	var start := global_position
	var ang := UltKit.yaw_to(target.global_position, target.global_position + target.global_transform.basis.z)
	var spot := UltKit.spot_around(self, target, ang + PI, 1.3)
	global_position = spot
	rotation.y = UltKit.yaw_to(spot, target.global_position)
	SkillFx.blink_smear(get_parent(), rig, start, global_position)
	UltKit.strike(self, target, _ult_ai_info(data, float(data.counter_damage), {"guard": "unblockable", "react": "stagger", "knockdown": true, "push": 6.0, "lift": 3.0}))
	UltFx.use(self)
	UltFx.cross(get_parent(), "vow", target.global_position + Vector3.UP * 1.1, target.global_position - global_position)
	rig.set_pose(data.body.strike, 40.0)
	_play(_wsnd("swing_heavy"))
	_state_t = maxf(_state_t, float(data.active))


func _meteor_ai(data: Dictionary, delta: float, fwd: Vector3) -> void:
	var live := _ult_live()
	match str(_ult.stage):
		"rush":
			if live:
				velocity.x = fwd.x * float(data.rush_speed)
				velocity.z = fwd.z * float(data.rush_speed)
			_turn_speed = 1.5
			if live and target and _dist < float(data.reach) + 0.2 and absf(_dy) < 1.4:
				_ult.stage = "air"
				_ult.i = 0
				_ult.next = float(data.gap)
				UltKit.strike(self, target, _ult_ai_info(data, float(data.open_damage), {"react": "stagger", "push": 0.5, "lift": 7.5}))
				velocity = Vector3(0, 7.5, 0)
				_play("sp_takedown", -2.0)
			elif _state_t >= float(data.rush_time):
				_ult.stage = "miss" if live else "done"
				_ult_drive = false
				_ult_hold = false
		"air":
			if target == null:
				_ult_hold = false
				return
			var away := global_position - target.global_position
			away.y = 0
			away = away.normalized() if away.length() > 0.01 else -fwd
			var to := target.global_position + away * 1.1 - global_position
			velocity = Vector3(to.x * 12.0, to.y * 10.0 + 1.0, to.z * 12.0)
			_ult.next = float(_ult.next) - delta
			if float(_ult.next) <= 0.0:
				var i := int(_ult.i)
				_ult.i = i + 1
				_ult.next = float(data.gap)
				var last := i >= int(data.strikes)
				if target.global_position.distance_to(global_position) < 3.2:
					UltKit.strike(self, target, _ult_ai_info(data, float(data.last_damage) if last else float(data.damage),
							{"react": "stagger", "push": 8.0, "lift": 2.5} if last else {}))
				if not last:
					UltFx.use(self)
					UltFx.meteor_punch(get_parent(), target.global_position + Vector3.UP * 1.1, -away, i)
				rig.set_pose(data.body.strike if i % 2 == 0 else data.body.windup, 45.0)
				_play(_wsnd("hit"), -3.0)
				if last:
					UltFx.use(self)
					UltFx.meteor_slam(self, target.global_position)
					_ult_drive = false
					_ult_hold = false
					velocity = Vector3(0, -6.0, 0)
					_state_t = maxf(_state_t, float(data.active))


## 맞으려는 순간 필살기가 대신 받는다 (한손검 받아치기, 봉 회전 방벽). 아니면 ""
func _ult_guard_ai(info: Dictionary, dir: Vector3) -> String:
	if _attack != "special" or state != "strike" or str(info.get("guard", "")) == "grab":
		return ""
	var data: Dictionary = _mv("special")
	match str(data.effect):
		"vow":
			if _ult.get("stance", false) and not _ult.has("counter") and _state_t < float(data.active):
				_ult.counter = true
				_ult.counter_t = 0.1
				_state_t = minf(_state_t, float(data.active) - 0.3)
				_play("parry")
				combat_event.emit("상대가 받아쳤다!", UltKit.C_VOW)
				if rig.blade_tip:
					UltFx.use(self)
					UltFx.parry(get_parent(), rig.blade_tip.global_position)
				return "parried"
			if _ult.has("counter"):
				return "dodged"
		"bulwark":
			if (-global_transform.basis.z).dot(-dir) > 0.1:
				_play("clash_shield")
				UltFx.use(self)
				UltFx.block(get_parent(), "bulwark", global_position + Vector3.UP * 1.2 - global_transform.basis.z * 1.1, -dir)
				if is_instance_valid(_ult_wall):
					_ult_wall.flash()
				return "blocked"
		"spinwall":
			if (-global_transform.basis.z).dot(-dir) > 0.0:
				_play(_wsnd("clash"))
				UltFx.use(self)
				UltFx.block(get_parent(), "spinwall", global_position + Vector3.UP * 1.2 - global_transform.basis.z * 0.8, -dir)
				if is_instance_valid(_ult_disc):
					_ult_disc.flash()
				return "reflected" if info.get("projectile", false) else "blocked"
	return ""


## 창이 꽂혔다: 그 자리로 날아간다
func _ult_javelin_landed(at: Vector3, body: Node3D) -> void:
	if _attack != "special" or state != "strike" or str(_mv("special").effect) != "javelin" or not _ult_live():
		_ult_hold = false
		return
	var dest := at
	if body != null and is_instance_valid(body):
		var away := global_position - body.global_position
		away.y = 0
		dest = body.global_position + away.normalized() * 1.3 + Vector3.UP * 0.2
	else:
		dest = at - (at - global_position).normalized() * 0.8
	_ult.dest = dest
	_ult.body = body if body != null and is_instance_valid(body) else null
	_ult.flying = true
	_ult.ft = 0.0
	_ult_drive = true
	_play("dash")


func _ult_vortex_done() -> void:
	if _attack == "special" and state == "strike":
		_ult_hold = false
		_state_t = maxf(_state_t, float(_mv("special").active))


## 필살기가 끝났거나 끊겼으면 남은 효과를 치운다. 돌고 있는 수리검은 AI 가 알맞을 때 날린다.
func _ult_tick() -> void:
	var on := _attack == "special" and state in ["windup", "strike"]
	if not on:
		if _ult_drive or _ult_hold:
			_ult_drive = false
			_ult_hold = false
		if is_instance_valid(_ult_blade):
			_ult_blade.queue_free()
		if is_instance_valid(_ult_disc):
			_ult_disc.queue_free()
		if is_instance_valid(_ult_wall):
			_ult_wall.queue_free()
		if is_instance_valid(_ult_laser):
			_ult_laser.queue_free()
		if is_instance_valid(_ult_charge):
			_ult_charge.queue_free()
	elif state == "strike":
		if is_instance_valid(_ult_laser):
			_ult_laser.queue_free()
		if is_instance_valid(_ult_charge):
			_ult_charge.queue_free()
	if is_instance_valid(_ult_orbit) and not _ult_orbit.fired and _ult_live() and target and active:
		if _ult_orbit.age > 1.2 and _dist > 2.5 and _dist < 14.0 and _clear_line_to_target():
			_ult_orbit.fire(target.global_position + Vector3.UP * 1.1)
			ult_event.emit("orbit_fire")


# ---------------- 자유로운 움직임: 달려들기, 미끄러지기, 뛰어 베기, 기둥 쓰러뜨리기 ----------------
# 플레이어와 같은 동작 표(MoveSet: run_thrust, sweep, air_slash)를 쓴다.

var _move_cd := 0.0


## 거리와 주변을 보고 움직이며 쓰는 기술을 고른다. 골랐으면 true
func _think_movement() -> bool:
	if not is_on_floor() or _move_cd > 0.0:
		return false
	if stamina < 35.0 or target.sm.state == "iron":
		return false
	var r := randf() * (1.2 - aggression * 0.4)
	# 좀 떨어져 있으면: 달려들며 찌르기, 또는 미끄러져 다리 베기
	if _dist > 3.3 and _dist < 6.5:
		if r < 0.16:
			_move_cd = 2.5
			_combo_left = 0
			_start_attack("run_thrust")
			return true
		if r < 0.26 and not target.is_sliding():
			_move_cd = 3.0
			_combo_left = 0
			_start_attack("sweep")
			return true
	# 조금 더 가까우면 뛰어올라 공중 베기
	if _dist > 2.8 and _dist < 4.4 and r < 0.1 and absf(_dy) < 0.6:
		_move_cd = 3.0
		_combo_left = 0
		velocity.y = 5.4
		_push = _dir * 5.0
		_play("jump")
		_start_attack("air_slash")
		return true
	return false


## 바람 발판에 날려 간다 (LaunchPad 가 부른다)
func launch(vel: Vector3) -> void:
	if state in ["climb", "hang", "zip", "dash", "block"]:
		_back_to_neutral()
	velocity = vel
	_push = Vector3.ZERO
	_flying = true
	_fly_grace = 0.2
	vkit.reset_fall()
	rig.flip()
	stats["launch"] = stats.get("launch", 0) + 1


## 수리검이 날아온다 (Projectile 이 알려 준다): 막거나 옆으로 피한다
func on_incoming_object(obj: Node3D) -> void:
	if not active or dead:
		return
	await get_tree().create_timer(reaction_time, false).timeout
	if not active or dead or not is_instance_valid(obj):
		return
	if not (_can_react() or state == "block"):
		return
	var r := randf()
	if obj is Projectile and _dist > 5.0 and skills.can_use("barricade") and r < 0.6 and _use_barricade():
		return   # 날아오는 것을 벽으로 막는다
	if obj is Projectile and _mv("heavy").get("gust", false) and r < 0.6 and stamina > 25.0:
		# 쌍부채: 재빨리 부채질해 되돌려 보낸다
		_face = Vector3.ZERO
		_combo_left = 0
		_start_attack("heavy")
		_windup_len = 0.16
		return
	if obj is Projectile and skills.can_use("reflect") and r < 0.75:
		# 날아오는 것을 반사 방벽으로 되돌려 보낸다
		_face = Vector3.ZERO
		_use_reflect()
		return
	if obj is Projectile:
		# 수리검: 찌르기 막기(가운데)로 막거나 옆으로 피한다. 가끔은 못 본다
		if r < 0.2:
			return
		# 멀리서 날아오면: 앞쪽 비스듬히 대시해 피하면서 거리를 좁힌다
		if _dist > 5.5 and stamina > DASH_COST * 1.5 and r < 0.7:
			_dash_dir(0.6, 0.8)
			return
		guard_dir = _read_dir(AttackDir.MID)
	if r < block_chance + 0.15:
		_face = Vector3.ZERO
		_enter_block()
	elif r < block_chance + 0.15 + dodge_chance + 0.25:
		_dash_dir(0.0, 1.0)


## 기둥이 내 쪽으로 쓰러진다: 옆으로 피한다 (늘 피하지는 못한다)
func on_falling_hazard(axis: Vector3, from: Vector3) -> void:
	if not active or dead:
		return
	await get_tree().create_timer(reaction_time + 0.1, false).timeout
	if not active or dead or state in ["stagger", "hang", "zip", "grapple"]:
		return
	if randf() > 0.35 + read_skill * 0.6:
		return
	var side := signf((global_position - from).dot(axis))
	if side == 0.0:
		side = 1.0
	stats["dodge_pillar"] = stats.get("dodge_pillar", 0) + 1
	sm.go("dash", {"vec": axis * side})


# ---------------- 새 무기: 발차기 자세, 수리검 던지기, 여러 번 치는 필살기 ----------------

var _strike_i := 0          # 여러 번 치는 필살기: 지금까지 낸 수
var _strike_extra := {}     # 이번 한 방에만 덧붙는 판정 (마지막 한 방 등)
var _chain_landed := 0      # 망치: 이번 연속기에서 내려찍기 전에 맞힌 수


## 맨몸 발차기면 다리를 든다 (amt 0.5 = 무릎 접기, 1 = 뻗기)
func _kick_pose(data: Dictionary, amt: float) -> void:
	var limb := str(data.get("limb", ""))
	if limb.begins_with("kick"):
		rig.kick_style = limb
		rig.leg_kick = amt
	else:
		rig.leg_kick = 0.0


## 수리검을 던진다. 상대가 움직이는 쪽을 조금 앞서 노린다 (다 앞서지는 않아서 옆으로 피할 수 있다)
func _throw_projectiles(data: Dictionary, count: int, spread_deg: float, speed: float, homing: float, only := -1, uses_ammo := false) -> void:
	if target == null:
		return
	var fwd := -global_transform.basis.z
	var from := global_position + Vector3.UP * 1.45 + fwd * 0.45 + global_transform.basis.x * 0.18
	var aim := target.global_position + Vector3.UP * 1.15
	var tt := from.distance_to(aim) / maxf(speed, 1.0)
	aim += Vector3(target.velocity.x, 0, target.velocity.z) * tt * 0.55
	var base_dir := (aim - from).normalized()
	var dmg := float(data.get("ai_damage", data.damage))
	var lv := _shot_level()
	if lv >= 0.0 and data.has("damage_max"):
		dmg = lerpf(float(data.damage), float(data.damage_max), lv)   # 온라인: 상대가 실제로 당긴 만큼
	var info := {"move": _attack, "damage": 0, "react": data.react, "guard": data.get("ai_guard", data.guard),
			"pressure": build.guard_pressure() * Weapons.stat(weapon, "pressure"), "dir": data.get("dir", AttackDir.MID),
			"push": float(data.get("push", 0.0)), "lift": float(data.get("lift", 2.0)), "power": vkit.powered()}
	if uses_ammo:
		info.ammo = true
		info.falloff_w = weapon
	var shot := Weapons.shot(weapon, _attack)
	if shot != "":
		info.shot = shot
		info.accent = build.accent()
	if uses_ammo and not Weapons.can_pick_up(weapon):
		info.no_pick = true
	if shot in ["bullet", "orb"] and rig.blade_tip != null:
		Fx.sparks(get_parent(), rig.blade_tip.global_position, base_dir, 10,
				Color(1.0, 0.8, 0.35) if shot == "bullet" else build.accent().lightened(0.3))
	if lv >= 0.999 and data.has("damage_max"):
		info.guard = "break"
		info.react = data.get("react_full", info.react)
	for i in count:
		if only >= 0 and i != only:
			continue
		var a := 0.0
		if count > 1:
			a = lerpf(-spread_deg * 0.5, spread_deg * 0.5, float(i) / float(count - 1))
		var dir := base_dir.rotated(Vector3.UP, deg_to_rad(a))
		info.damage = int(round(dmg * build.damage_mult() * vkit.damage_mult() * (squad.damage_scale() if squad else 1.0))) + randi_range(-1, 1)
		var flying := Projectile.launch(get_parent(), from, dir, speed, info, self, target, homing)
		if shot == "shield":
			shield_fly = flying


## 수리검이 어디에 닿았는지 (Projectile 이 알려 준다)
func on_projectile_result(result: String, info: Dictionary, _body: Node3D) -> void:
	stats["res_" + result] = stats.get("res_" + result, 0) + 1
	if result in ["hit", "guard_broken", "wrong_guard"]:
		if info.get("move", "") != "special":
			add_gauge(float(info.damage) * Weapons.GAUGE.dealt)
	if result in ["hit", "guard_broken", "wrong_guard", "blocked", "parried", "dodged"]:
		mind.my_attack_result(str(info.get("dir", "")), result)


## 폭풍 난타(봉) / 칼날 폭풍(수리검): 휘두르는 시간 동안 나눠서 여러 번 친다
func _special_multi(data: Dictionary) -> void:
	var count := int(data.get("strikes", data.get("count", 1)))
	var gap := float(data.active) / float(count)
	while _strike_i < count and _state_t >= gap * _strike_i:
		var i := _strike_i
		_strike_i += 1
		var last := i == count - 1
		if data.effect == "volley":
			_fire_volley(data, i, count)
		elif data.effect == "storm":
			# 부채꼴 안에서 왼쪽 오른쪽을 오가며 한 장씩
			var order := (i * 3) % count
			_throw_projectiles(data, count, float(data.spread), float(data.speed), float(data.get("homing", 0.0)), order)
			_play(_shot_sound(), -3.0)
		else:
			_hit_done = false
			_strike_extra = {}
			if last:
				_strike_extra = {"damage": int(round(float(data.last_damage) * build.damage_mult() * _damage_scale)), "guard": "break",
						"react": "stagger", "knockdown": true, "push": 9.0, "lift": 3.0}
			rig.set_pose(data.body.strike if i % 2 == 0 else data.body.windup, 45.0)
			_play(_wsnd("swing_heavy" if last else "swing"), -2.0)
			if data.get("quake_fx", false):
				_slam_fx(1.6 if last else 1.0)
				_play("slam")


# ---------------- 던지는 무기의 수 (수리검) ----------------

## 던질 수 있는 만큼 쓴다. 0 장이면 못 던진다. 돌려준 값만큼 던진다.
## 차지(활 시위)를 얼마나 모았나. AI 는 정해 두지 않는다 (-1). 온라인 상대 몸은 받은 값 (NetDuelist)
func _shot_level() -> float:
	return -1.0


## 쏠 때 소리
func _shot_sound() -> String:
	match Weapons.shot(weapon, _attack):
		"shield":
			return "swing_shield_heavy"
		"bullet":
			return "gun_shot"
		"orb":
			return "orb_cast"
		"arrow":
			return "arrow_release"
	return "shuriken_throw"


## 망치로 땅을 찍을 때 앞쪽에서 돌가루가 둥글게 튄다
func _slam_fx(power: float) -> void:
	var ground := global_position - global_transform.basis.z * 1.8 + Vector3.UP * 0.1
	for i in 8:
		var a := TAU * float(i) / 8.0
		Fx.sparks(get_parent(), ground + Vector3(cos(a), 0, sin(a)) * 0.6 * power, Vector3(cos(a), 0.7, sin(a)), int(4 * power), Color(1.0, 0.78, 0.4))


func use_ammo(want: int) -> int:
	if ammo_max <= 0:
		return want
	var n := mini(want, ammo)
	ammo -= n
	_ammo_t = 0.0
	ammo_changed.emit(ammo, ammo_max)
	return n


## 떨어진 수리검을 주웠다 (Projectile 이 부른다). 가득 차 있으면 줍지 않는다.
func pick_up_star() -> bool:
	if dead or ammo_max <= 0 or ammo >= ammo_max:
		return false
	ammo += 1
	ammo_changed.emit(ammo, ammo_max)
	_play("shuriken_stick")
	return true


func _ammo_tick(delta: float) -> void:
	if ammo_max <= 0 or ammo >= ammo_max:
		return
	_ammo_t += delta
	var rl := Weapons.reload_time(weapon)
	if ammo <= 0 and rl > 0.0:
		if _ammo_t >= rl:   # 권총: 다 쓰면 한꺼번에 장전
			_ammo_t = 0.0
			ammo = ammo_max
			ammo_changed.emit(ammo, ammo_max)
			_play("reload")
		return
	if _ammo_t >= Weapons.stat_or(weapon, "ammo_regen", 4.0):
		_ammo_t = 0.0
		ammo += 1
		ammo_changed.emit(ammo, ammo_max)


# ---------------- 사슬낫: 사슬 던지기, 끌려가기, 낚아채기 / 활: 유도 화살 ----------------

var _hook_cd := 0.0
var _hooking := false
var _chain_fx: ChainFx
var _pull_by: Node3D = null
var _pull_t := 0.0
var _pull_stop := 1.6
var _yank_hit := false
var _yank_miss := false
var _yank_done := false
var _yank_t := 0.0
const PULL_SPEED := 17.0
const PULL_TIME := 0.45


func _chain_from() -> Node3D:
	return rig.blade_tip_l if rig.blade_tip_l != null else rig.blade_tip


func _kill_chain() -> void:
	if is_instance_valid(_chain_fx):
		_chain_fx.queue_free()
	_chain_fx = null


## 사슬을 상대 쪽으로 던지는 모습 (닿는 거리 안이면 상대에게, 아니면 앞으로)
func _throw_chain_fx(reach: float, out_time: float, back_time: float) -> void:
	if target == null:
		return
	var to: Variant = target if _dist <= reach + 0.3 else global_position + Vector3.UP * 1.3 - global_transform.basis.z * reach
	_kill_chain()
	_chain_fx = ChainFx.shoot(get_parent(), _chain_from(), to, minf(out_time, 0.14), out_time * 0.5, maxf(back_time, 0.12))


## 사슬에 감겼다: 상대 앞까지 끌려간다
func start_pull(by: Node3D, stop: float) -> void:
	if by == null or not is_instance_valid(by):
		return
	_pull_by = by
	_pull_stop = stop
	_pull_t = PULL_TIME
	if state in ["grapple", "zip", "hang", "climb"]:
		_back_to_neutral()
	_stagger(maxf(PULL_TIME, 0.5))


func _pull_tick(delta: float) -> void:
	_pull_t -= delta
	if not is_instance_valid(_pull_by) or dead:
		_pull_t = 0.0
		return
	var to := _pull_by.global_position - global_position
	to.y = 0
	if to.length() <= _pull_stop:
		_pull_t = 0.0
		_push = Vector3.ZERO
		velocity.x *= 0.2
		velocity.z *= 0.2
		return
	var v := to.normalized() * minf(PULL_SPEED, (to.length() - _pull_stop) / maxf(delta, 0.001))
	_push = v
	_move = Vector3.ZERO
	velocity.x = v.x
	velocity.z = v.z


func is_pulled() -> bool:
	return _pull_t > 0.0


## 낚아채기: 사슬이 닿았는지 본다 (상대가 피하면 빗나간다)
func _yank_throw(data: Dictionary) -> void:
	var facing := -global_transform.basis.z
	facing.y = 0
	if _dist > float(data.reach) or absf(_dy) > 2.0 or facing.normalized().dot(_dir) < 0.8 or not _clear_line_to_target():
		_yank_miss = true
		return
	var info := {"move": "special", "damage": int(round(float(data.damage) * build.damage_mult() * _damage_scale)),
			"react": "stagger", "guard": "unblockable", "dir": data.dir, "pull": float(data.pull),
			"pressure": build.guard_pressure() * 2.0, "power": vkit.powered()}
	var r := target.hit_by(info, self)
	_yank_answer(r)


func _yank_answer(r: String) -> void:
	stats["res_" + r] = stats.get("res_" + r, 0) + 1
	if r == "pending":
		return   # 온라인 상대: 사슬에 걸렸는지 곧 알려 준다 (net_result)
	if r in ["hit", "guard_broken", "wrong_guard"]:
		_yank_hit = true
		_yank_t = 0.0
		combat_event.emit("사슬에 걸렸다!", Color(1.0, 0.6, 0.35))
	else:
		_yank_miss = true


## 끌어온 뒤 바로 벤다
func _yank_update(data: Dictionary) -> void:
	if not _yank_hit or _yank_done:
		return
	_yank_t += get_physics_process_delta_time()
	if _yank_t < float(data.slash_at):
		return
	_yank_done = true
	rig.set_pose(MoveSet.MOVES.slash3.body.strike, 40.0)
	_play(_wsnd("swing_heavy"))
	var info := {"move": "special", "damage": int(round(float(data.slash_damage) * build.damage_mult() * vkit.damage_mult() * _damage_scale)),
			"react": "stagger", "guard": "unblockable", "dir": "side", "push": float(data.push), "lift": float(data.lift),
			"pressure": build.guard_pressure() * 2.0, "power": vkit.powered()}
	var r := target.hit_by(info, self)
	stats["res_" + r] = stats.get("res_" + r, 0) + 1
	if r in ["hit", "guard_broken", "wrong_guard"]:
		stats["yank"] = stats.get("yank", 0) + 1
		Fx.impact(get_parent(), target.global_position + Vector3(0, 1.3, 0), _dir + Vector3.UP * 0.3, Color(0.75, 0.1, 0.08), 18)
		_hitstop(true)


## 유도 화살 한 발: 하늘로 비스듬히 쏘아 올린다 (상대를 쫓아 휜다)
func _fire_volley(data: Dictionary, i: int, count: int) -> void:
	if target == null:
		return
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var near := Weapons.volley_near(global_position.distance_to(target.global_position))
	var a := lerpf(-float(data.spread) * 0.5, float(data.spread) * 0.5, float(i) / float(maxi(count - 1, 1))) * near
	var dir := (fwd.rotated(Vector3.UP, deg_to_rad(a)) + Vector3.UP * float(data.rise) * near).normalized()
	var from := global_position + Vector3.UP * 1.5 + fwd * 0.4
	var info := {"move": "special", "damage": int(round(float(data.damage) * build.damage_mult() * vkit.damage_mult() * _damage_scale)),
			"react": data.react, "guard": data.guard, "dir": data.dir, "shot": "arrow",
			"pressure": build.guard_pressure() * 2.0, "push": float(data.get("push", 0.0)), "lift": float(data.get("lift", 2.0)),
			"power": vkit.powered()}
	Projectile.launch(get_parent(), from, dir, float(data.speed), info, self, target, float(data.homing) / near)
	_play("arrow_release", -3.0)
