class_name Player
extends Fighter
## 1인칭 플레이어.
## 몸 움직임은 두 겹으로 나뉜다.
##   아래 몸(이동): 걷기, 달리기, 점프 — _physics_process 에서 늘 계산
##   위 몸(행동): 가만히/막기/공격/차지/대시/경직 — 상태 기계(StateMachine)가 하나씩 맡는다
## 행동이 이동 속도에 주는 영향은 _move_mult() 한 곳에서 정한다.
## 공격 동작의 수치와 칼 자세는 scripts/combat/move_set.gd 에 모여 있다.

signal stamina_changed(value: float, max_value: float)
signal hp_changed(value: int, max_value: int)
signal attack_started(kind: String)
signal charge_started
signal counter_window(open: bool)
signal took_damage(amount: int)
signal combat_event(text: String, color: Color)
signal died
signal attack_received(result: String)
signal feinted                  # 공격을 준비하다 멈췄다 (속임수)
signal guard_changed(dir: String)
signal gauge_changed(value: float, max_value: float)   # 필살기 게이지
signal ammo_changed(value: int, max_value: int)       # 수리검 수

# --- 이동 ---
const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.0
const GROUND_ACCEL := 14.0     # 출발할 때 붙는 빠르기 (순간이동처럼 끊기지 않게)
const GROUND_DECEL := 12.0     # 멈출 때 빠지는 빠르기 (살짝 미끄러지듯 선다)
const AIR_ACCEL := 4.0
const FLY_STEER := 1.5          # 바람 발판으로 날아갈 때 방향키로 트는 힘
const JUMP_VELOCITY := 5.4
const COYOTE_TIME := 0.12      # 발이 떨어진 직후에도 잠깐 점프 가능
const JUMP_BUFFER := 0.12      # 착지 직전에 누른 점프도 받아줌
const MOUSE_SENS := 0.0022
const WEAPON_REST := Vector3(0.24, -0.2, -0.35)   # 화면에서 칼이 놓이는 자리 (손과 무기가 잘 보이게 조금 높게)

# --- 방향 대시 (Shift + 방향키: 그쪽으로 튀어나감. 방향키 없으면 뒤로) ---
const DASH_SPEED := 15.0
const DASH_TIME := 0.17
const DASH_COST := 20.0
const DASH_COOLDOWN := 0.35
const DASH_IFRAMES := 0.2      # 대시 시작부터 이 시간 동안은 공격을 피한다
const DODGE_TAP_MS := 260       # 방향키를 이 시간(ms) 안에 두 번 누르면 피하기
const DASH_ATTACK_CANCEL := 0.6  # 대시가 이만큼 지나면 바로 베기로 이어갈 수 있다

# --- 회피 반격 ---
const PERFECT_DODGE := 0.35    # 대시하고 이 시간 안에 상대 공격을 흘리면 '아슬한 회피'
const COUNTER_WINDOW := 0.9    # 반격 기회가 열려 있는 시간

# --- 차지 베기 ---
const CHARGE_HOLD := 0.2       # 왼쪽 클릭을 이만큼 누르고 있으면 모으기 시작
const CHARGE_AUTO_RELEASE := 1.6

# --- 체력과 기력 ---
const MAX_HP := 100
const MAX_STAMINA := 100.0
const JUMP_COST := 8.0
const STAMINA_REGEN := 30.0    # 초당
const REGEN_DELAY := 0.7

# --- 막기 ---
const BLOCK_SPEED_MULT := 0.45
const PARRY_WINDOW := 0.2      # 막기를 누른 직후 이 시간 안에 맞으면 튕겨내기
const BLOCK_COST := {"flinch": 14.0, "stagger": 30.0}
## 막기 규칙 (2026-11 개편)
##   방향이 틀려도 막고 있으면 피해 절반 (경직 없이 버틴다)
##   방향까지 맞으면 완벽 막기: 피해 없음, 상대가 휘청한다
const HALF_BLOCK := 0.5
const FEINT_WINDOW := 0.5      # 공격 준비 시간 중 앞쪽 이만큼에서만 막기/잡기/피하기로 취소(속이기)
const RIPOSTE_WINDOW := 0.5    # 완벽 막기/튕겨내기 뒤 이 시간 안에 휘두르면
const RIPOSTE_WINDUP := 0.45   # 준비 동작이 이만큼으로 짧아진다 (바로 반격)
const RECOVER_BLOCK := 0.5     # 휘두른 뒤 회복 동작이 이만큼 지나면 막기로 끊을 수 있다

# --- 수싸움 ---
const BLOCK_LOOK_SENS := 0.35  # 막는 동안은 마우스가 화면보다 막기 방향을 바꾸는 데 쓰인다
const LOCK_TURN := 7.0         # 막는 동안 상대 쪽으로 저절로 돌아보는 빠르기
const LOCK_RANGE := 9.0

## 이 캐릭터가 쓸 수 있는 이동 기술 (MoveSet.TRAVERSAL). 빌드의 '벽타기' 스킬로 켜진다.
var traits := {"wall_climb": true, "wall_run": true}
## 필살기 게이지 (0 ~ Weapons.GAUGE_MAX). 다 차면 V 로 필살기.
var gauge := 0.0
var ammo := 0                     # 들고 있는 수리검 수 (던지는 무기만)
var _ammo_t := 0.0

var max_stamina := MAX_STAMINA
var stamina := MAX_STAMINA
## 높이 규칙 (밀려 떨어지기, 낭떠러지, 난간, 아이템) — scripts/combat/vertical_kit.gd
var vkit: VerticalKit
var arena: Arena
var controls_enabled := true
## 막는 동안 저절로 바라볼 상대 (대결에서 Game 이 정해 준다)
var opponent: Node3D

## 행동 상태(sm): free, block, attack, charge, dash, stagger, climb(벽 오르기), wallrun(벽 달리기)

var _regen_wait := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _jump_released := true
var _bob_t := 0.0
var _gravity := PartyRules.gravity()
var _sprinting := false

# 대시
var _dash_cd := 0.0
var _last_tap := ""           # 피하기 두 번 누르기: 마지막으로 누른 방향키와 시각
var _last_tap_ms := 0
var _dash_dir := Vector3.ZERO
var _dash_local := Vector2.ZERO
var _iframes := 0.0
var _since_dash := 99.0
var _counter_t := 0.0
var _riposte_t := 0.0          # 완벽 막기 뒤 바로 반격할 수 있는 남은 시간
var _windup_total := 0.0       # 이번 공격의 준비 시간 (속이기 판정)
var _counter_used := false

# 공격
var _move := ""                # 지금 쓰는 동작 이름 (MoveSet.MOVES)
var _attack_phase := ""        # "windup" / "active" / "recover" / ""
var _attack_timer := 0.0
var _queued := ""              # 미리 눌러 둔 다음 동작
var _already_hit := {}
var _press_t := -1.0           # 왼쪽 클릭을 누르고 있는 시간 (안 누르면 -1)
var _press_owner := ""         # 그 클릭으로 시작한 동작
var _charge_level := 0.0
var _charge_full := false
var _hit_info := {}
var _combo_step := 0           # 연속기 몇 번째 타인가
var _chain_landed := 0         # 망치: 이번 연속기에서 내려찍기 전에 맞힌 수 (Weapons.slam_bonus)
var _buffer_dir := "none"      # 예약된 공격 다음에 한 번 더 누른 클릭의 방향 ("none" = 없음)

# 달리기 / 앉기 / 슬라이딩
var _crouching := false
var _slide_dir := Vector3.ZERO
var _slide_speed := 0.0
var _carry_t := 0.0            # 슬라이딩/점프 뒤 남은 빠르기를 천천히 잃는 시간
var _flying := false           # 바람 발판에 날려 가는 중 (궤적을 거의 그대로 따른다)
var _fly_grace := 0.0          # 날아오른 직후 바닥 판정이 남아도 착지로 보지 않는 시간
var _since_walljump := 99.0    # 벽을 차고 뛴 뒤 지난 시간 (벽 차고 베기)
var _cap: CapsuleShape3D
var _col: CollisionShape3D
var _head_y := 1.62

# 벽 동작
var _wall_contact := false     # 지난 프레임에 벽에 닿았나
var _wall_n := Vector3.ZERO    # 닿은 벽이 바라보는 방향
var _wall_climbable := false
var _climb_used := false       # 한 번 뛸 때 벽 오르기는 한 번만 (땅에 닿으면 다시)
var _last_run_n := Vector3.ZERO
var _run_n := Vector3.ZERO
var _run_t := Vector3.ZERO
var _fall_speed := 0.0
var _ledge_y := -INF           # 벽 오르다 짚은 꼭대기 높이
var _ray := PhysicsRayQueryParameters3D.new()

# 특수 스킬
var _grap_point := Vector3.ZERO
var _grap_body: Node3D = null
var _rope: GrappleLine

# 수싸움
var _flick := AttackDir.Flick.new()
var _guard_t := 99.0           # 막기 방향을 정한 뒤 지난 시간 (튕겨내기 판정)
var _thrown_t := 0.0           # 던져진 뒤 남은 '벽꽝' 시간
var _pre_speed := 0.0

# 경직
var _stun_time := 0.0
var _stun_kind := ""

# 화면 흔들림
var _kick := Vector3.ZERO      # 맞았을 때 카메라가 젖혀지는 정도
var _roll := 0.0               # 옆으로 대시하거나 크게 벨 때 화면 기울기
var _shake := 0.0
var _sway := Vector2.ZERO      # 고개를 돌릴 때 손(무기)이 살짝 늦게 따라오는 정도
var _sway_off := Vector3.ZERO
var _bob_amp := 0.0            # 걷기 흔들림 크기 (빠르기에 맞춰 부드럽게 커지고 작아진다)
var _tilt := 0.0               # 옆으로 걸을 때 화면이 살짝 기우는 정도
var _land := 0.0               # 착지할 때 화면이 눌리는 깊이
var _land_v := 0.0
var _tremble := 0.0
# 애니풍 몸놀림 (무기마다 AnimStyle 표): 달리기/공중 자세로 섞이는 정도, 무기 돌리기
var _run_amt := 0.0
var _air_amt := 0.0
var _idle_t := 0.0
var _pump_off := Vector3.ZERO
var _flourish_t := -1.0        # 0~1 동안 무기 돌리기 (이중 점프, 바람 발판). 음수면 없음
var _flourish_len := 0.5       # 무기 돌리기 한 번 걸리는 시간 (가만히 있을 때 보여 주는 것은 천천히)
var _still_t := 0.0            # 가만히 서 있은 시간: 조금 지나면 무기를 한 번 돌려 보인다 (전투 대기 동작)
const STILL_SHOW_AFTER := 5.0
# 무기마다 다른 손맛 (FpFeel 표): 손 반동 용수철, 준비 때 화면 기울기
var _feel_rot := Vector3.ZERO      # 손(무기) 반동 회전 (라디안)
var _feel_rot_v := Vector3.ZERO
var _feel_pos := Vector3.ZERO      # 손(무기) 반동 위치
var _feel_pos_v := Vector3.ZERO
var _wind_lean := Vector2.ZERO     # 준비하는 동안 화면이 휘두를 반대쪽으로 기우는 정도 (x 끄덕임, y 기울기)
var _shot_n := 0                   # 쏜 횟수 (권총 좌우 흔들림을 난수 없이 번갈아)
var _wind_goal := Vector2.ZERO

var head: Node3D
var camera: Camera3D
var _weapon_root: Node3D       # 화면에 보이는 칼의 기준점
var _weapon_pivot: Node3D      # 휘두를 때 돌아가는 부분
var _blade_tip: Node3D
var _blade_mat: StandardMaterial3D
var _weapon_tween: Tween
var _trail: SwingTrail         # 휘두를 때 남는 빛 자취 (오른손 / 무기)
var _trail_l: SwingTrail       # 왼손 (쌍단검, 수리검, 맨몸)
var _trail_leg: SwingTrail     # 맨몸 발차기
var _step_dist := 0.0          # 발소리: 지난 발소리 뒤로 걸은 거리
var _hit_weapon := ""        # 나를 때린 상대의 무기 (맞는 소리를 고른다)
var _hit_query := PhysicsShapeQueryParameters3D.new()
var _hit_box: BoxShape3D
var _left_root: Node3D        # 쌍단검의 왼손 단검
var _left_pivot: Node3D


func _ready() -> void:
	if build == null:
		build = CharacterBuild.new()
	add_to_group("grabbable")
	max_hp = PartyRules.max_hp(build)
	hp = max_hp
	max_stamina = build.max_stamina()
	stamina = max_stamina
	traits = {"wall_climb": build.has("wall"), "wall_run": build.has("wall")}
	weapon = Weapons.valid(build.weapon)
	ammo_max = Weapons.ammo_max(weapon)
	ammo = ammo_max
	skills = SkillKit.new(self, build)
	vkit = VerticalKit.new(self)
	collision_layer = 1
	collision_mask = 1 | 2
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	_cap = cap
	_col = col

	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	camera = Camera3D.new()
	camera.fov = GameSettings.fov
	camera.near = 0.03
	camera.current = true
	head.add_child(camera)

	_build_sword()

	_hit_box = BoxShape3D.new()
	_hit_box.size = Vector3(1.9, 1.3, 2.4)
	_hit_query.shape = _hit_box
	_hit_query.collision_mask = 2 | Decoy.LAYER   # 상대 몸과 상대가 남긴 분신
	_hit_query.exclude = [get_rid()]

	# 행동 상태 등록 — 새 행동은 여기 한 줄과 함수 몇 개로 늘릴 수 있다
	sm.add("free") \
		.add("block", _block_enter, _block_update) \
		.add("attack", _attack_enter, _attack_update, _attack_exit) \
		.add("charge", _charge_enter, _charge_update, _charge_exit) \
		.add("dash", _dash_enter, _dash_update) \
		.add("stagger", _stagger_enter, _stagger_update) \
		.add("climb", _climb_enter, _climb_update, _climb_exit) \
		.add("wallrun", _wallrun_enter, _wallrun_update, _wallrun_exit) \
		.add("grapple", _grapple_enter, _grapple_update, _grapple_exit) \
		.add("iron", _iron_enter, _iron_update, _iron_exit) \
		.add("special", _special_enter, _special_update, _special_exit) \
		.add("plunge", _plunge_enter, _plunge_update, _plunge_exit) \
		.add("hang", _hang_enter, _hang_update, _hang_exit) \
		.add("zip", _zip_enter, _zip_update, _zip_exit) \
		.add("slide", _slide_enter, _slide_update, _slide_exit)
	sm.go("free")
	_ray.exclude = [get_rid()]
	_ray.collision_mask = 1
	_build_rope()
	_build_skill_fx()


## 효과음 (scripts/audio/audio.gd). 1인칭이라 내 소리는 귀 바로 앞에서 난다.
func _play(snd: String, pitch: float = 1.0, volume: float = 0.0) -> void:
	Audio.play(snd, null, volume, pitch)


func _wsnd(kind: String) -> String:
	return Audio.weapon_sound(kind, weapon)


func _build_sword() -> void:
	_weapon_root = Node3D.new()
	_weapon_root.position = WEAPON_REST
	_weapon_root.scale = Vector3.ONE * 0.72
	camera.add_child(_weapon_root)
	_weapon_pivot = Node3D.new()
	_weapon_root.add_child(_weapon_pivot)
	var rest0 := Weapons.fp_pose(weapon, "rest")
	_weapon_pivot.rotation = rest0[0] * (PI / 180.0)
	_weapon_pivot.position = rest0[1]
	# 1인칭 손: 옷차림에 맞는 장갑과 소매 (캐릭터 색)
	var hm := Weapons.fp_hand_mats(weapon, build)
	var opts := {"accent": build.accent(), "skin": build.skin_color(), "glove": hm.glove, "sleeve": hm.sleeve}
	# 고품질 몸이 있으면 3인칭 몸과 같은 모델의 팔이 무기를 쥔다 (FpArms). 도형 장갑은 그리지 않는다
	var skinned := FpArms.available()
	if skinned:
		opts.erase("glove")
		opts.erase("sleeve")
		_fp_arms = FpArms.new()
		camera.add_child(_fp_arms)
		_fp_arms.setup(build)
		_fp_arms.model.set_weapon_hands(weapon)   # 무기마다 손가락 쥐는 모양 (HandShapes)
		if weapon == "bow":   # 1인칭 활은 늘 왼손에 활, 오른손은 시위
			_fp_arms.model.set_hand_shape("r", HandShapes.BOW_DRAW[0])
			_fp_arms.model.set_hand_shape("l", HandShapes.BOW_DRAW[1])

	if weapon == "fists":
		# 맨몸: 두 주먹. 오른 주먹은 칼 자리(_weapon_pivot)를 따르고, 왼 주먹은 거울 자리에서 손에 따라 움직인다
		_fist_r = Node3D.new()
		_weapon_pivot.add_child(_fist_r)
		var base_r := Node3D.new()
		base_r.rotation_degrees = Vector3(6, 10, -12)
		_fist_r.add_child(base_r)
		var fr := Weapons.build_model(base_r, weapon, false, opts)
		_blade_mat = fr.mat
		_blade_tip = fr.tip
		_make_left_root()
		var base_l := Node3D.new()
		base_l.rotation_degrees = Vector3(6, -10, 12)
		_left_pivot.add_child(base_l)
		var fl := Weapons.build_model(base_l, weapon, true, opts)
		_left_glow = fl.mat
		if skinned:
			# 모델 손이 곧 주먹: 도형 주먹은 숨기고, 손목에 붕대를 감는다 (힘을 모으면 빛난다)
			for root in [fr.root, fl.root]:
				for m in (root as Node).find_children("*", "MeshInstance3D", true, false):
					(m as MeshInstance3D).visible = false
			var ring := LowPoly.mat(build.accent(), 0.8)
			for pair in [["r", fr.mat], ["l", fl.mat]]:
				var w: Node3D = _fp_arms.wrist[pair[0]]
				var v := FpArms.VIEW_SCALE
				if Weapons.model_mesh("fists") != null:
					# 블렌더 손목 보호대 (3인칭 몸과 같은 모델). 힘을 모으면 상아 덮개가 달아오른다
					var gm: StandardMaterial3D = pair[1]
					gm.albedo_color = Color(0.86, 0.8, 0.67)
					gm.roughness = 0.55
					Weapons.gauntlet(w, Vector3.ZERO, gm, build.accent(), pair[0] == "l", v)
					continue
				LowPoly.part(w, LowPoly.cyl(0.043 * v, 0.04 * v, 0.05 * v, 10), pair[1], Vector3.ZERO)
				LowPoly.part(w, LowPoly.cyl(0.047 * v, 0.047 * v, 0.03 * v, 10), ring, Vector3(0, 0.035 * v, 0))
			_fp_arms.set_target("r", base_r, "fist")
			_fp_arms.set_target("l", base_l, "fist")
		_build_kick_leg(hm)
		# 주먹 끝에 짧은 번쩍임: 주먹 위아래 두 점으로 얇은 띠를 남긴다
		_trail = SwingTrail.attach(camera, self, _fist_point(fr.tip, 0.045), _fist_point(fr.tip, -0.045), weapon, build.paint.trail)
		_trail_l = SwingTrail.attach(camera, self, _fist_point(fl.tip, 0.045), _fist_point(fl.tip, -0.045), weapon, build.paint.trail)
		var foot_tip := Node3D.new()
		foot_tip.position = Vector3(0, 0.02, -0.2)
		_kick_leg.add_child(foot_tip)
		var foot_base := Node3D.new()
		foot_base.position = Vector3(0, -0.1, 0.05)
		_kick_leg.add_child(foot_base)
		_trail_leg = SwingTrail.attach(camera, self, foot_tip, foot_base, weapon, build.paint.trail)
		return

	# 무기는 손잡이가 기준점, 날은 +Y 방향으로 뻗는다. 모양은 Weapons.build_model.
	var sword := Node3D.new()
	sword.rotation_degrees = Vector3(-62, 8, -8)
	_weapon_pivot.add_child(sword)
	var model := Weapons.build_model(sword, weapon, false, opts)
	_lens_node = sword
	_blade_mat = model.mat
	_blade_tip = model.tip
	if weapon == "spear":
		# 창은 자루가 길어 손을 조금 더 뒤로, 날이 화면 가운데로
		sword.position = Vector3(0, -0.24, 0.06)   # 뒷손(오른손)도 화면 아래에 보이게
	elif weapon == "bow":
		# 활: 화면 가운데 조금 왼쪽에 세워 들고, 시위를 당기는 오른손이 화살 끝(오늬)을 잡는다
		# 활 면이 화면 쪽으로 조금 돌아 보이게 비스듬히, 위쪽은 오른쪽으로 기울인다 (화살은 늘 화면 가운데를 겨눈다)
		# 활은 화면 왼쪽에 세워 들고 (위쪽이 오른쪽으로 살짝 기울게), 시위 쪽이 화면 가운데를 향하게 돌린다
		sword.rotation_degrees = Vector3(0, 30, -22)
		sword.position = Vector3(-0.8, 0.26, -0.02)
		sword.scale = Vector3.ONE * 0.74
		_bow_model = model
		_bow_node = sword
		_bow_rest_xf = sword.transform
		model.bow.string_w = 0.45
		var nock: Node3D = model.bow.nock
		var g: StandardMaterial3D = hm.glove
		if skinned:
			# 왼손은 활 손잡이를, 오른손은 당길 때만 올라와 시위(오늬)를 잡는다
			var bow_grip := Node3D.new()
			bow_grip.position = Vector3(0, 0, -0.075)
			sword.add_child(bow_grip)
			_bow_hand = Node3D.new()
			nock.add_child(_bow_hand)
			_fp_arms.set_target("l", bow_grip)
			_fp_arms.set_target("r", _bow_hand, "grip", 1.0)   # 시위 쥔 손은 아래팔과 한 줄 (손목 곧게)
		else:
			_build_bow_hand_simple(sword, nock, hm, g)
	elif weapon == "kusarigama":
		# 사슬낫: 오른손 낫, 왼손 쇠뭉치 (사슬을 던지는 동작은 왼손에서 사슬이 뻗어 나간다)
		sword.rotation_degrees = Vector3(-70, 10, -6)
		_make_left_root()
		# 왼손: 다른 무기처럼 주먹을 쥐고(사슬을 감아 쥔다), 쇠뭉치가 주먹 위로 나와 있다
		var lw := Node3D.new()
		lw.rotation_degrees = Vector3(-38, -8, 8)   # 주먹을 덜 눕혀 손목이 곧게
		_left_pivot.add_child(lw)
		if skinned:
			_fp_arms.set_target("l", lw)
		else:
			Weapons._grip_hand(lw, 0.0, hm.glove, hm.sleeve)
		var wt := Node3D.new()
		wt.position = Vector3(0.0, 0.1, 0.0)
		wt.rotation_degrees = Vector3(0, 0, 180)
		lw.add_child(wt)
		_chain_hand = Weapons.build_weight(wt, build.accent())
		_chain_hand.position = Vector3(0, -0.04, 0)
	elif weapon == "pistol":
		# 권총: 손잡이를 세워 쥐고 총구는 화면 가운데(앞)로
		# 작은 총이라 화면에서는 조금 크게 그린다
		sword.rotation_degrees = Vector3(3, 4, 0)
		sword.position = Vector3(-0.02, 0.02, 0.0)
		sword.scale = Vector3.ONE * 1.45
	elif weapon == "magic":
		# 지팡이: 거의 곧게 세워 들어 수정이 화면 오른쪽 위에서 빛난다
		sword.rotation_degrees = Vector3(-28, 6, -8)
		sword.position = Vector3(0.02, -0.06, 0.02)
	elif weapon == "staff":
		# 봉은 가운데를 쥔다: 위쪽 끝이 화면 가운데로, 아래쪽 끝은 화면 밖으로
		sword.position = Vector3(-0.04, 0.02, 0.0)
	elif weapon == "shield":
		# 왼손에 방패: 칼과 따로 움직인다 (_shield_hand)
		_make_left_root()
		var sh := Node3D.new()
		_left_pivot.add_child(sh)
		Weapons.build_model(sh, weapon, true, opts)
		_left_pivot.transform = _shield_pose("rest")
		_shield_node = sh
		if skinned:
			_fp_arms.set_target("l", sh)
	elif weapon in ["daggers", "shuriken", "fan"]:
		# 왼손에도 하나: 오른손 움직임을 거울처럼 따라한다
		_make_left_root()
		var lsword := Node3D.new()
		lsword.rotation_degrees = Vector3(-62, -8, 8)
		_left_pivot.add_child(lsword)
		var lmodel := Weapons.build_model(lsword, weapon, true, opts)
		if skinned:
			_fp_arms.set_target("l", lsword)
		_trail_l = SwingTrail.attach(camera, self, lmodel.tip, SwingTrail.make_base(lmodel.tip, weapon), weapon, build.paint.trail)
	if weapon == "shuriken":
		_held_star = model.root.get_child(0)

	if skinned and weapon != "bow":
		_fp_arms.set_target("r", sword)
		if weapon in ["spear", "greatsword", "hammer", "scythe"]:
			# 창: 1인칭에선 왼손을 덜 앞으로 (너무 멀면 어깨가 화면으로 밀려 나와 잘린 팔 끝이 보인다)
			# 대검·망치: 왼손이 오른손 바로 아래를 잡아 두 손이 다 화면에 보이게
			var g2 := Node3D.new()
			g2.position = Vector3(0, {"spear": 0.3, "greatsword": -0.1, "hammer": -0.2, "scythe": 0.3}[weapon], 0)
			model.root.add_child(g2)
			_fp_arms.set_target("l", g2)
		elif model.grip2 != null:
			_fp_arms.set_target("l", model.grip2)   # 두 손 무기: 왼손이 자루 아래를 잡는다
		elif weapon not in ["kusarigama", "daggers", "shuriken", "shield", "fan"]:
			_fp_arms.set_target("l", null)

	# 휘두를 때 남는 빛 자취 (검기): 날 끝과 손잡이 쪽 점이 지나간 길 (scripts/combat/swing_trail.gd)
	_trail = SwingTrail.attach(camera, self, _blade_tip, SwingTrail.make_base(_blade_tip, weapon), weapon, build.paint.trail)


## 도형 손 (고품질 몸이 없을 때): 시위를 당기는 오른손. 손가락 세 개가 시위에 걸리고, 팔뚝은 화면 오른쪽 아래(나)로 빠진다.
## 당기지 않을 때는 보이지 않는다
func _build_bow_hand_simple(sword: Node3D, nock: Node3D, hm: Dictionary, g: StandardMaterial3D) -> void:
	_bow_hand = Node3D.new()
	nock.add_child(_bow_hand)
	LowPoly.part(_bow_hand, LowPoly.box(Vector3(0.055, 0.07, 0.065)), g, Vector3(0.03, -0.01, 0.035))
	for i in 3:
		LowPoly.part(_bow_hand, LowPoly.box(Vector3(0.022, 0.019, 0.042)), g, Vector3(0.01, 0.026 - i * 0.022, 0.0))
	# 팔뚝은 오른쪽 뒤로 빠르게 화면 밖으로 빠진다 (눈 가까이 오므로 가늘게)
	var fa := (sword.basis.orthonormalized().inverse() * Vector3(1.0, -0.3, 0.32)).normalized()
	var arm := LowPoly.part(_bow_hand, LowPoly.cyl(0.022, 0.02, 0.3, 7), hm.sleeve, Vector3(0.035, -0.02, 0.04) + fa * 0.16)
	arm.basis = Basis(Quaternion(Vector3.UP, fa))


## 주먹 끝 근처에 점 하나 (위아래로 조금 떨어뜨려 띠에 폭을 준다)
func _fist_point(tip: Node3D, dy: float) -> Node3D:
	var n := Node3D.new()
	n.position = tip.position + Vector3(0, dy, 0.03)
	tip.get_parent().add_child(n)
	return n


func _make_left_root() -> void:
	_left_root = Node3D.new()
	_left_root.position = Vector3(-WEAPON_REST.x, WEAPON_REST.y, WEAPON_REST.z)
	_left_root.scale = Vector3.ONE * 0.72
	camera.add_child(_left_root)
	_left_pivot = Node3D.new()
	_left_root.add_child(_left_pivot)


# ---------------- 1인칭 맨몸: 주먹 두 개와 차는 다리 ----------------

var _fp_arms: FpArms           # 1인칭 팔 (고품질 몸 모델). 없으면 도형 손
var _fist_r: Node3D            # 오른 주먹 (왼손 동작 동안은 제자리에 둔다)
var _left_glow: StandardMaterial3D
var _held_star: Node3D         # 수리검: 손에 쥔 한 장 (던지면 잠깐 사라졌다 다시 나온다)
var _bow_model := {}           # 활: 시위와 건 화살 (Weapons.set_bow_draw)
var _bow_draw := 0.0           # 시위를 당긴 정도 (화면에 그리는 값)
var _bow_hand: Node3D          # 시위를 당기는 오른손
var _bow_node: Node3D          # 활 (손잡이가 기준점)
var _bow_rest_xf := Transform3D()  # 들고만 있을 때 활 자리 (화면 왼쪽 아래)
var _bow_aim := 0.0            # 0 = 들고만 있다, 1 = 겨눈 자세
var _bow_nock_t := 0.0         # 쏜 뒤 새 화살을 거는 데 남은 시간
var _chain_hand: Node3D        # 사슬낫: 왼손 쇠뭉치 (사슬이 여기서 나간다)
var _chain_fx: ChainFx
var _kick_leg: Node3D
var _leg_amt := 0.0
var _leg_target := 0.0
var _leg_style := "kick"
const LEG_HIDDEN := Vector3(0.18, -1.25, 0.15)


func _build_kick_leg(hm: Dictionary) -> void:
	_kick_leg = Node3D.new()
	_kick_leg.position = LEG_HIDDEN
	_kick_leg.visible = false
	camera.add_child(_kick_leg)
	if SkinModel.available():
		# 고품질 몸의 오른다리를 잘라 쓴다 (신발·바지도 3인칭과 같다). 발이 기준점, 정강이·허벅지는 뒤 아래로
		var leg := SkinModel.new()
		_kick_leg.add_child(leg)
		leg.setup_kick_leg(build)
		var pts := leg.leg_points()
		var shin := Vector3(0.5, -0.5, 0.7).normalized()       # 발목 → 무릎 (오른쪽 아래 뒤로: 오른다리로 찬다)
		var toe := Vector3(-0.6, 0.75, 0.2)                    # 발끝 (펴기 전): 위 안쪽 — 발 옆모습이 보여 차는 발로 읽힌다
		toe = (toe - shin * toe.dot(shin)).normalized()
		var b := Basis(shin.cross(toe), shin, toe).scaled(Vector3.ONE * SkinModel.MODEL_SCALE)
		leg.transform = Transform3D(b, Vector3(0, 0.0, 0.05) - b * (pts[0] as Vector3))
		return
	# 발끝이 앞(-Z), 정강이가 뒤 아래로 이어진다
	LowPoly.part(_kick_leg, LowPoly.box(Vector3(0.13, 0.1, 0.26)), hm.boot, Vector3(0, 0, -0.04))
	LowPoly.part(_kick_leg, LowPoly.box(Vector3(0.11, 0.05, 0.08)), hm.boot, Vector3(0, 0.0, -0.18), Vector3(-15, 0, 0))
	LowPoly.part(_kick_leg, LowPoly.cyl(0.085, 0.07, 0.5, 7), hm.pants, Vector3(0, -0.12, 0.3), Vector3(-70, 0, 0))
	LowPoly.part(_kick_leg, LowPoly.cyl(0.075, 0.075, 0.05, 7), hm.wrap, Vector3(0, -0.02, 0.1), Vector3(-70, 0, 0))


## 지금 동작을 어느 손으로 하나 ("l", "r", "both")
func _cur_hand() -> String:
	if sm.state == "attack" and _move != "":
		return str(_mv(_move).get("hand", "both"))
	if sm.state == "special" and not _sp.is_empty():
		return str(_sp.get("hand", "both"))
	return "both"


func _update_hands(delta: float) -> void:
	if _left_pivot == null:
		return
	var rp := _weapon_pivot.rotation
	var pp := _weapon_pivot.position
	var mirror := Transform3D(Basis.from_euler(Vector3(rp.x, -rp.y, -rp.z)), Vector3(-pp.x, pp.y, pp.z))
	var wr := _weapon_root.position - _sway_off - _pump_off
	var alt := bool(AnimStyle.val(weapon, "alt", false))
	# 늦게 따라오는 쪽은 두 손이 같다. 달릴 때 손 흔들기는 두 손이 번갈아 (쌍단검, 맨몸)
	_left_root.position = Vector3(-wr.x, wr.y, wr.z) + _sway_off + (_pump_off * -1.0 if alt else _pump_off)
	_left_root.rotation = _weapon_root.rotation
	if weapon == "shield":
		_shield_hand(delta)
		return
	if weapon != "fists":
		_left_pivot.transform = mirror
		return
	var hand := _cur_hand()
	var k := clampf(delta * 22.0, 0.0, 1.0)
	# 왼손 동작이면 오른 주먹은 지키는 자리에, 오른손 동작이면 왼 주먹이 지키는 자리에 남는다
	var r_t := Transform3D.IDENTITY if hand != "l" else _weapon_pivot.transform.affine_inverse()
	var l_t := mirror if hand != "r" else Transform3D(Basis.from_euler(Vector3(deg_to_rad(8), 0, 0)), Vector3(0.02, 0.08, 0.06))
	_fist_r.transform = _fist_r.transform.interpolate_with(r_t, k) if hand != "l" else r_t
	_left_pivot.transform = _left_pivot.transform.interpolate_with(l_t, k)
	_left_glow.emission_energy_multiplier = _blade_mat.emission_energy_multiplier
	_left_glow.emission = _blade_mat.emission
	# 발차기: 화면 아래에서 다리가 올라와 앞으로 뻗는다
	var limb := ""
	if sm.state == "attack" and _move != "":
		limb = str(_mv(_move).get("limb", ""))
	_leg_target = 0.0
	if limb.begins_with("kick"):
		_leg_style = limb
		_leg_target = {"windup": 0.35, "active": 1.0, "recover": 0.6 if _attack_timer > _mv(_move).recover * 0.5 else 0.0}.get(_attack_phase, 0.0)
	_leg_amt = move_toward(_leg_amt, _leg_target, delta * (9.0 if _leg_target > _leg_amt else 5.0))
	_kick_leg.visible = _leg_amt > 0.02
	if _kick_leg.visible:
		var ext := Vector3(0.05, -0.5, -0.78)
		var yaw := 0.0
		match _leg_style:
			"kick_round":
				# 돌려차기: 오른쪽 바깥에서 안쪽으로 휘감아 들어온다
				ext = Vector3(lerpf(0.75, -0.05, clampf(_leg_amt * 1.4 - 0.3, 0, 1)), -0.42, -0.7)
				yaw = lerpf(-60.0, 15.0, _leg_amt)
			"kick_low":
				ext = Vector3(0.1, -0.85, -0.75)
		var e := _leg_amt * _leg_amt * (3.0 - 2.0 * _leg_amt)
		_kick_leg.position = LEG_HIDDEN.lerp(ext, e)
		_kick_leg.rotation_degrees = Vector3(lerpf(-35.0, 8.0, e), yaw, 0)


var _shield_node: Node3D       # 1인칭 왼손 방패
## 방패 자리 [회전(도), 위치] (왼손 기준점에서): 쉬기, 막기 셋, 당기기, 내밀기, 빈손
const SHIELD_FP := {
	"rest": [Vector3(6, 24, 14), Vector3(-0.1, -0.16, 0.0)],
	"swing": [Vector3(4, 34, 20), Vector3(-0.16, -0.2, 0.06)],
	"block": [Vector3(0, 4, 4), Vector3(0.18, -0.02, -0.1)],
	"block_high": [Vector3(24, 0, 0), Vector3(0.2, 0.14, -0.08)],
	"block_mid": [Vector3(-10, 0, 0), Vector3(0.2, -0.08, -0.12)],
	"wind": [Vector3(4, 22, 10), Vector3(0.02, -0.06, 0.12)],
	"bash": [Vector3(2, -4, 0), Vector3(0.22, 0.0, -0.36)],
	"empty": [Vector3(-10, 10, 10), Vector3(-0.04, -0.1, -0.04)],
}


func _shield_pose(n: String) -> Transform3D:
	var p: Array = SHIELD_FP[n]
	return Transform3D(Basis.from_euler((p[0] as Vector3) * (PI / 180.0)), p[1])


## 1인칭 방패: 막을 때 앞으로 들고, 돌진·던지기는 당겼다 내민다. 던져서 없는 동안은 빈손
func _shield_hand(delta: float) -> void:
	var away := shield_away()
	if _shield_node.visible == away:
		_shield_node.visible = not away
		if not away:
			_play("clash_shield", 1.3, -8.0)   # 착: 손에 돌아왔다
			_feel_push(Vector3(3, 0, 0), Vector3(0, 0, 0.03))
	var want := "rest"
	var k := 14.0
	if sm.state == "block":
		want = MoveSet.block_pose(guard_dir)
		k = 26.0
	elif sm.state == "charge" or (sm.state in ["attack", "special"] and _cur_hand() == "l"):
		var hitting := _attack_phase == "active" or (sm.state == "special" and _sp_phase == "active")
		want = "bash" if hitting else "wind"
		k = 34.0 if hitting else 16.0
	elif sm.state == "attack":
		want = "swing"
	if away:
		want = "bash" if want == "bash" else "empty"
	_left_pivot.transform = _left_pivot.transform.interpolate_with(_shield_pose(want), clampf(delta * k, 0.0, 1.0))


## 1인칭 팔: 무기가 다 움직인 뒤 손잡이를 따라간다. 어깨도 무기 흔들림을 조금 따라간다
func _update_arms(delta: float) -> void:
	if _fp_arms == null:
		return
	_fp_arms.visible = _weapon_root.visible
	if not _fp_arms.visible:
		return
	var off := (_weapon_root.position - WEAPON_REST) * 0.5
	_fp_arms.shoulder_shift.r = off
	if _left_root != null:
		var lo := _left_root.position - Vector3(-WEAPON_REST.x, WEAPON_REST.y, WEAPON_REST.z)
		_fp_arms.shoulder_shift.l = lo * 0.5
	else:
		_fp_arms.shoulder_shift.l = Vector3(-off.x, off.y, off.z)
	# 무기를 화면 안쪽으로 민 만큼(_keep_off_lens) 어깨도 거의 같이 민다 (팔이 늘어나 잘린 어깨 끝이 보이지 않게)
	_fp_arms.shoulder_shift.r.z -= _lens_push * 0.3
	_fp_arms.shoulder_shift.l.z -= _lens_push * 0.3
	_fp_arms.update_arms(delta)


## 수리검이 어디에 닿았는지 (Projectile 이 알려 준다)
func on_projectile_result(result: String, info: Dictionary, _body: Node3D) -> void:
	match result:
		"hit", "guard_broken", "wrong_guard":
			if info.get("move", "") != "special":
				add_gauge(float(info.damage) * Weapons.GAUGE.dealt)
			_shake = maxf(_shake, 0.15)
		"blocked", "parried":
			combat_event.emit("방패가 막혔다" if weapon == "shield" else "%s이 막혔다" % Weapons.ammo_name(weapon), Color(0.85, 0.85, 0.85))
		"reflected":
			combat_event.emit("반사됐다! 피해!", Color(1.0, 0.55, 0.4))
		"decoy":
			combat_event.emit("분신이었다", Color(0.75, 0.9, 1.0))


## 수리검을 던진다 (화면 가운데로). 앞쪽 가까이에 상대가 있으면 살짝 따라 휜다
func _throw_shuriken(count: int, spread_deg: float, speed: float, homing: float, info: Dictionary, only := -1) -> void:
	var fwd := -camera.global_transform.basis.z
	var right := camera.global_transform.basis.x
	var from := camera.global_position + fwd * 0.45 + right * 0.12 - camera.global_transform.basis.y * 0.08
	var aim: Node3D = null
	var shot := Weapons.shot(weapon, str(info.get("move", "")))
	if shot == "shield":
		from -= right * 0.4
	# 마력 구슬은 조금 빗겨 쏴도 상대를 잡아 따라간다 (방패는 22도, 다른 던지기는 16도 안)
	var cone := 30.0 if shot == "orb" else (22.0 if shot == "shield" else 16.0)
	var reach := 38.0 if shot == "orb" else 32.0
	if opponent and is_instance_valid(opponent) and not opponent.get("dead"):
		var to := opponent.global_position + Vector3.UP * 1.15 - camera.global_position
		if to.length() < reach and fwd.dot(to.normalized()) > cos(deg_to_rad(cone)):
			aim = opponent
	if shot != "":
		info = info.duplicate()
		info.shot = shot
		info.accent = build.accent()
		_bow_nock_t = 0.22   # 새 화살을 거는 시간
	if shot == "bullet":
		# 총구 불꽃 (반동은 _shot_feel)
		Fx.sparks(get_parent(), _blade_tip.global_position, fwd, 10, Color(1.0, 0.8, 0.35))
	elif shot == "orb":
		Fx.sparks(get_parent(), _blade_tip.global_position, fwd, 12, build.accent().lightened(0.3))
	_shot_feel(shot)
	if shot in ["bullet", "orb"]:
		from = _blade_tip.global_position.lerp(from, 0.5)
	for i in count:
		if only >= 0 and i != only:
			continue
		var a := 0.0
		if count > 1:
			a = lerpf(-spread_deg * 0.5, spread_deg * 0.5, float(i) / float(count - 1))
		var dir := fwd.rotated(Vector3.UP, deg_to_rad(-a))
		var flying := Projectile.launch(get_parent(), from, dir, speed, info, self, aim if (count == 1 or absf(a) < 1.0 or homing > 3.0) else null, homing)
		if shot == "shield":
			shield_fly = flying
	if _held_star:
		_held_star.visible = false
		get_tree().create_timer(0.16).timeout.connect(func():
			if is_instance_valid(_held_star):
				_held_star.visible = true)


## 감정 표현 메뉴와 손동작 (C 꾹)
var emotes := EmoteKit.new(self)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or dead:
		return
	if event is InputEventMouseMotion:
		# 브라우저에서 마우스를 잠근 직전/직후 한 번 크게 튀는 값이 들어올 수 있어 무시한다
		if event.relative.length() > 300.0:
			return
		if emotes.motion(event.relative):
			return   # 감정 표현 메뉴가 열려 있으면 마우스는 고르는 데 쓴다
		_flick.add(event.relative)
		var base := MOUSE_SENS * GameSettings.mouse_sens   # 설정의 마우스 감도
		var sens := base * (0.6 if sm.state == "charge" else 1.0)
		if blocking:
			sens = base * BLOCK_LOOK_SENS
			var d := _flick.dir()
			if d != "" and d != guard_dir:
				set_guard(d)
				_flick.clear()
		_sway += event.relative * 0.0011
		_sway = _sway.limit_length(0.09)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-event.relative.y * sens * (-1.0 if GameSettings.invert_y else 1.0))
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-88), deg_to_rad(88))
	elif event.is_action_pressed("emote") and not event.is_echo():
		emotes.press()
	elif event.is_action_released("emote"):
		emotes.release()
	elif not controls_enabled:
		return
	elif event.is_action_pressed("attack"):
		attack_pressed(_flick.dir(), _flick.side_sign())
	elif event.is_action_released("attack"):
		attack_released()
	elif event.is_action_pressed("heavy_attack"):
		_request_attack("heavy")
	elif event.is_action_pressed("move_left"):
		_tap_dodge("move_left", Vector2(-1, 0))
	elif event.is_action_pressed("move_right"):
		_tap_dodge("move_right", Vector2(1, 0))
	elif event.is_action_pressed("move_back"):
		_tap_dodge("move_back", Vector2(0, 1))
	elif event.is_action_pressed("crouch"):
		crouch_pressed()
	elif event.is_action_pressed("grab"):
		if not try_zip_end():
			try_grab()
	elif event.is_action_pressed("block"):
		block_pressed(_flick.dir())
	elif event.is_action_pressed("skill1"):
		use_skill_slot(0)
	elif event.is_action_pressed("skill2"):
		use_skill_slot(1)
	elif event.is_action_pressed("special"):
		try_special()


func _physics_process(delta: float) -> void:
	emotes.tick(delta)
	if rewind_run != null:
		_rewind_step(delta)
		return
	var on_floor := is_on_floor()
	_fly_grace = maxf(_fly_grace - delta, 0.0)
	if _flying and on_floor and _fly_grace <= 0.0:
		_flying = false
	var on_wall_move := sm.is_in(["climb", "wallrun", "grapple", "hang", "zip"])
	if not on_floor and not on_wall_move:
		velocity.y -= _gravity * delta
		_coyote -= delta
		_glide(delta)
	else:
		_coyote = COYOTE_TIME
		_gust_hopped = false

	_iframes = maxf(_iframes - delta, 0.0)
	skills.tick(delta)
	_skill_fx_tick(delta)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_since_dash += delta
	_since_walljump += delta
	_carry_t = maxf(_carry_t - delta, 0.0)
	if _press_t >= 0.0:
		_press_t += delta
	_riposte_t = maxf(_riposte_t - delta, 0.0)
	if _counter_t > 0.0:
		_counter_t -= delta
		if _counter_t <= 0.0:
			counter_window.emit(false)

	# ---- 위 몸: 지금 행동 ----
	if sm.state == "free" and _can_act() and Input.is_action_pressed("block"):
		sm.go("block")
	_guard_t += delta
	_ammo_tick(delta)
	_hook_cd = maxf(_hook_cd - delta, 0.0)
	_thrown_t = maxf(_thrown_t - delta, 0.0)
	sm.tick(delta)
	if blocking:
		_soft_lock(delta)

	# ---- 아래 몸: 이동 ----
	_jump_buffer -= delta
	# 이중 점프는 점프 키를 한 번 뗐다가 다시 눌러야 나간다 (같은 누름으로 두 번 뛰지 않게)
	if not Input.is_action_pressed("jump"):
		_jump_released = true
	if _can_act() and not sm.is_in(["dash", "climb", "wallrun", "grapple", "plunge", "hang", "zip", "slide"]) and Input.is_action_just_pressed("jump") \
			and _super_jump_frame != Engine.get_physics_frames():
		_jump_buffer = JUMP_BUFFER
		# 이중 점프: 공중에서 한 번 더
		if _coyote <= 0.0 and _jump_released and skills.try_double_jump(JUMP_VELOCITY * 0.95):
			_jump_buffer = 0.0
			_play("double_jump")
			Fx.sparks(get_parent(), global_position, Vector3.DOWN, 10, Color(0.85, 0.9, 1.0))
			SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.05, Color(0.85, 0.9, 1.0), 1.3, 0.35)
			_flourish_t = 0.0
	if _jump_buffer > 0.0 and _coyote > 0.0 and stamina >= JUMP_COST * 0.5:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
		_jump_released = false
		_use_stamina(JUMP_COST)
		_play("jump")

	var input := Vector2.ZERO
	if controls_enabled and not dead:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	# 달리기: 따로 누르는 키 없이, 앞(대각선 앞 포함)으로 가면 걷던 빠르기에서 점점 빨라진다.
	# 옆이나 뒤로는 걷는다 (맞붙어 맴돌 때 너무 빠르지 않게). 기력은 쓰지 않는다.
	_update_crouch(delta, on_floor)
	_sprinting = _can_act() and sm.state == "free" and input.y < -0.3 and not _crouching
	var run_speed := SPRINT_SPEED if input.y < -0.3 else lerpf(WALK_SPEED, SPRINT_SPEED, float(MoveSet.RUN.side_run))
	var speed := (run_speed if _sprinting else WALK_SPEED) * _move_mult() * build.speed_mult() * skills.speed_mult() \
			* Weapons.stat(weapon, "speed")
	if _crouching:
		speed *= float(MoveSet.RUN.crouch_mult)

	if not sm.is_in(["dash", "climb", "wallrun", "grapple", "plunge", "hang", "zip", "slide"]) and not _ult_drive:
		var target := dir * speed
		var hv := Vector2(velocity.x, velocity.z)
		var accel := AIR_ACCEL
		if on_floor:
			accel = GROUND_ACCEL if Vector2(target.x, target.z).length() >= hv.length() - 0.1 else GROUND_DECEL
		if _sprinting and on_floor and hv.length() < speed:
			accel = float(MoveSet.RUN.sprint_accel)   # 걷기에서 달리기로 부드럽게 빨라진다
		elif on_floor and _carry_t > 0.0 and hv.length() > speed and dir.dot(Vector3(hv.x, 0, hv.y).normalized()) > 0.3:
			accel = float(MoveSet.RUN.carry_accel)    # 슬라이딩/점프의 빠르기를 바로 잃지 않는다
		if sm.state == "attack" and bool(_mv(_move).get("keep_speed", false)):
			accel = 1.2 if on_floor else 0.6         # 달리며 쓰는 기술: 달리던 힘을 그대로 싣는다
		elif sm.state == "attack" and on_floor:
			accel = 7.0                               # 휘두르면서도 조금은 미끄러지며 움직인다
		if _thrown_t > 0.0:
			accel = 1.5   # 던져지는 중에는 거의 멈추지 못하고 날아간다
		if on_floor and arena:
			accel *= arena.grip(global_position)   # 얼음 위에서는 잘 멈추지도, 잘 출발하지도 못한다
		if _flying:
			# 바람 발판: 궤적을 그대로 따르고, 방향키로는 아주 조금만 튼다 (정해진 곳에 내려앉게)
			velocity += dir * FLY_STEER * delta
		else:
			velocity.x = lerpf(velocity.x, target.x, clampf(accel * delta, 0, 1))
			velocity.z = lerpf(velocity.z, target.z, clampf(accel * delta, 0, 1))
	_pull_tick(delta)
	_fall_speed = velocity.y
	_pre_speed = Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	_slip_off(delta)
	_after_move(on_floor, input)
	_vertical_tick(delta)

	# 기력
	if _regen_wait > 0.0:
		_regen_wait -= delta
	elif stamina < max_stamina:
		var regen := STAMINA_REGEN * build.regen_mult() * skills.regen_mult() \
				* (0.5 if sm.state in ["block", "charge"] else 1.0)
		stamina = minf(stamina + regen * delta, max_stamina)
		stamina_changed.emit(stamina, max_stamina)

	if controls_enabled and not dead:
		add_gauge(Weapons.GAUGE.regen * delta)
	_update_hands(delta)
	_update_bow(delta)
	_update_trails()
	_update_camera(delta, on_floor, _sprinting)
	emotes.apply_view(delta)
	_update_rope()
	_update_arms(delta)


# ---------------- 벽 동작 ----------------

## 움직인 뒤: 벽에 닿았는지 보고, 조건이 맞으면 벽 오르기/벽 달리기를 시작한다.
func _after_move(was_on_floor: bool, input: Vector2) -> void:
	_wall_contact = false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) > 0.35:
			continue
		n.y = 0
		_wall_contact = true
		_wall_n = n.normalized()
		var col := c.get_collider()
		_wall_climbable = col != null and not (col as Object).has_meta("no_climb")
	if _wall_contact and _thrown_t > 0.0 and _pre_speed >= float(MoveSet.THROW.wall_slam_speed):
		_wall_slam()
	var on_floor := is_on_floor()
	_footsteps(on_floor, was_on_floor)
	if on_floor:
		if not was_on_floor and _fall_speed < -7.0:
			# 높은 곳에서 떨어지면 착지할 때 화면이 살짝 눌린다
			_kick.x -= deg_to_rad(clampf(-_fall_speed * 0.5, 0.0, 6.0))
		if not was_on_floor and _fall_speed < -2.5:
			# 착지: 무릎을 굽히듯 화면이 내려갔다 올라온다 (낮은 점프도 살짝)
			_land_v -= clampf(-_fall_speed * 0.22, 0.4, 3.2)
		_climb_used = false
		_last_run_n = Vector3.ZERO
		skills.landed()
		if not was_on_floor:
			# 빠르게 착지하면 빠르기가 잠깐 남는다. 앉기 키를 누르고 있으면 그대로 슬라이딩
			if _pre_speed > WALK_SPEED + 0.5:
				_carry_t = 0.35
			if sm.state == "free" and _can_act() and (Input.is_action_pressed("crouch") or emotes.slide_want > 0.0):
				if emotes.slide_want > 0.0:
					tap_slide()
				else:
					try_slide()
		return
	if _try_hang_or_zip(input):
		return
	if sm.state != "free" or not _can_act():
		return
	var fwd := -transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var pushing_forward := input.y < -0.3
	if not pushing_forward:
		return
	# 벽 오르기: 벽을 마주 보고 있을 때
	var climb: Dictionary = MoveSet.TRAVERSAL.wall_climb
	if traits.get("wall_climb", false) and _wall_contact and _wall_climbable and not _climb_used \
			and fwd.dot(-_wall_n) > 0.6 and velocity.y > -5.0 and stamina > 5.0:
		sm.go("climb")
		return
	# 벽 달리기: 벽이 옆에 있고 빠르게 달리고 있을 때
	var run: Dictionary = MoveSet.TRAVERSAL.wall_run
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if traits.get("wall_run", false) and hspeed >= run.min_speed and stamina >= run.cost * 0.5:
		var n := _wall_n if _wall_contact else _side_wall()
		if n != Vector3.ZERO and absf(fwd.dot(n)) < 0.5 and n.dot(_last_run_n) < 0.9:
			sm.go("wallrun", {"n": n})


## 발소리와 착지 소리. 빨리 달릴수록 발소리 간격이 짧아진다. 벽 달리기 중에는 벽을 밟는다.
func _footsteps(on_floor: bool, was_on_floor: bool) -> void:
	if on_floor and not was_on_floor:
		if _fall_speed < -11.0:
			_play("land_hard")
		elif _fall_speed < -3.0:
			_play("land", 1.0, -2.0 if _fall_speed > -6.0 else 0.0)
		_step_dist = 0.0
		return
	var walking := on_floor and sm.state in ["free", "block", "attack", "charge"]
	if not walking and sm.state != "wallrun":
		return
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if hspeed < 1.0:
		_step_dist = minf(_step_dist, 1.2)
		return
	_step_dist += hspeed * get_physics_process_delta_time()
	var stride := 2.1 if hspeed > 6.5 else 1.6
	if _step_dist >= stride:
		_step_dist = 0.0
		Audio.step(null, -3.0 if hspeed < 4.0 else 0.0)


## 몸 양옆 가까이에 벽이 있으면 그 벽의 방향, 없으면 ZERO
func _side_wall() -> Vector3:
	var right := transform.basis.x
	right.y = 0
	right = right.normalized()
	for s in [-1.0, 1.0]:
		var hit := _cast(global_position + Vector3.UP * 1.0, right * s * 0.95)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.35:
			var n: Vector3 = hit.normal
			n.y = 0
			return n.normalized()
	return Vector3.ZERO


func _cast(from: Vector3, dir: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = from + dir
	return get_world_3d().direct_space_state.intersect_ray(_ray)


func _climb_enter(_d: Dictionary) -> void:
	_climb_used = true
	_ledge_y = -INF
	_pose_to(Weapons.fp_pose(weapon, "climb"), 0.12)
	_play("climb")


var _puff_t := 0.0


## 벽타기·벽 달리기: 벽을 차는 자리에 부스러기 (상대 화면에서도 보이게 몸 쪽에서)
func _wall_puffs(delta: float, n: Vector3) -> void:
	_puff_t -= delta
	if _puff_t <= 0.0:
		_puff_t = 0.09
		SkillFx.wall_puff(get_parent(), global_position + Vector3.UP * SkillFx.rng.randf_range(0.2, 1.4) - n * 0.35, n)


func _climb_update(delta: float) -> void:
	_wall_puffs(delta, _wall_n)
	var t: Dictionary = MoveSet.TRAVERSAL.wall_climb
	velocity = -_wall_n * 1.5 + Vector3.UP * float(t.speed)
	if _ledge_y > -INF:
		# 꼭대기를 짚었다: 발이 꼭대기 위로 올라오면 앞으로 올라선다
		velocity = -_wall_n * 0.5 + Vector3.UP * float(t.mantle_up)
		if global_position.y >= _ledge_y + 0.05:
			velocity = -_wall_n * float(t.mantle_fwd) + Vector3.UP * 1.2
			_kick.x += deg_to_rad(4.0)
			var follow := _mantle_attack
			sm.go("free")
			if follow != "":
				_start_attack(follow)
		return
	_use_stamina(float(t.cost) * delta)
	# 허리 높이 앞이 비었으면 꼭대기에 닿은 것 → 꼭대기 높이를 재고 짚는다
	if _cast(global_position + Vector3.UP * 0.9, -_wall_n * 0.9).is_empty():
		var down := _cast(global_position + Vector3.UP * 2.2 - _wall_n * 0.6, Vector3.DOWN * 2.4)
		if not down.is_empty():
			_ledge_y = (down.position as Vector3).y
			return
		sm.go("free")
		return
	if _can_act() and Input.is_action_just_pressed("jump"):
		# 벽 차고 뒤로 뛰기
		velocity = _wall_n * float(t.kick_out) + Vector3.UP * float(t.kick_up)
		_play("wall_kick")
		_since_walljump = 0.0
		sm.go("free")
		return
	var holding := _can_act() and Input.is_action_pressed("move_forward")
	if not holding or stamina <= 0.0 or sm.time > float(t.max_time) or (not _wall_contact and sm.time > 0.1):
		velocity.y = minf(velocity.y, 1.5)
		sm.go("free")


func _climb_exit() -> void:
	_mantle_attack = ""
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.18)


func _wallrun_enter(d: Dictionary) -> void:
	var t: Dictionary = MoveSet.TRAVERSAL.wall_run
	_run_n = d.n
	_last_run_n = _run_n
	_run_t = _run_n.cross(Vector3.UP).normalized()
	var fwd := -transform.basis.z
	if _run_t.dot(Vector3(velocity.x, 0, velocity.z) + fwd) < 0.0:
		_run_t = -_run_t
	velocity.y = maxf(velocity.y, float(t.lift))
	_use_stamina(float(t.cost))
	_pose_to(Weapons.fp_pose(weapon, "wallrun"), 0.12)
	_play("wall_kick", 1.1, -3.0)
	_step_dist = 0.0


func _wallrun_update(delta: float) -> void:
	_wall_puffs(delta, _run_n)
	var t: Dictionary = MoveSet.TRAVERSAL.wall_run
	var spd: float = t.speed
	velocity.x = _run_t.x * spd - _run_n.x * 1.5
	velocity.z = _run_t.z * spd - _run_n.z * 1.5
	velocity.y -= _gravity * float(t.gravity) * delta
	if _can_act() and Input.is_action_just_pressed("jump"):
		# 벽 차고 뛰기: 다른 벽으로 이어 달릴 수 있다
		velocity = _run_n * float(t.jump_out) + _run_t * spd * 0.75 + Vector3.UP * float(t.jump_up)
		_play("wall_kick")
		_since_walljump = 0.0
		_carry_t = 0.6
		sm.go("free")
		return
	var holding := _can_act() and Input.is_action_pressed("move_forward")
	var near_wall := _wall_contact or not _cast(global_position + Vector3.UP * 1.0, -_run_n * 0.9).is_empty()
	if is_on_floor() or not holding or sm.time > float(t.max_time) or not near_wall:
		sm.go("free")


func _wallrun_exit() -> void:
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.18)


func is_on_wall_move() -> bool:
	return sm.is_in(["climb", "wallrun", "grapple", "hang", "zip"])


## 행동마다 이동 속도가 얼마나 느려지는지
func _move_mult() -> float:
	match sm.state:
		"block":
			return BLOCK_SPEED_MULT
		"attack":
			return 0.6
		"charge":
			return 0.5
		"iron":
			return 0.55
		"stagger":
			return 0.35 if _stun_kind != "flinch" else 0.6
		"special":
			return float(_sp.get("move_mult", 1.0)) if _sp_phase in ["windup", "active"] else 1.0
	return 1.0


func _can_act() -> bool:
	return controls_enabled and not dead


## 화면에서 무기가 놓이는 자리 (무기마다 조금씩 다르다)
func _rest_pos() -> Vector3:
	match weapon:
		"greatsword":
			return WEAPON_REST + Vector3(0.0, 0.0, 0.02)
		"spear":
			return WEAPON_REST + Vector3(-0.02, 0.04, 0.06)
		"staff":
			return WEAPON_REST + Vector3(-0.02, -0.04, 0.04)
		"fists":
			return WEAPON_REST + Vector3(-0.07, 0.11, 0.06)
		"bow":
			return WEAPON_REST + Vector3(0.02, -0.02, 0.02)
		"hammer":
			return WEAPON_REST + Vector3(0.06, 0.03, -0.02)   # 자루를 쥔 두 손이 화면 아래에 보이게
		"pistol":
			return WEAPON_REST + Vector3(-0.06, 0.04, -0.02)
		"magic":
			return WEAPON_REST + Vector3(0.0, 0.02, -0.08)   # 긴 지팡이를 휘두를 때 화면을 덮지 않게 조금 멀리
	return WEAPON_REST


## 내 무기에 맞춘 동작 값 (Weapons.move)
func _mv(move_name: String) -> Dictionary:
	return Weapons.move(weapon, move_name)


## 스킬 같은 바깥 코드가 기력을 쓸 때
func spend_stamina(amount: float) -> void:
	_use_stamina(amount)


func _use_stamina(amount: float) -> void:
	stamina = maxf(stamina - PartyRules.stamina(amount), 0.0)
	_regen_wait = REGEN_DELAY
	stamina_changed.emit(stamina, max_stamina)


## 시작 전에 잔상과 칼 빛 효과를 한 번 그려 둔다 (첫 공격 때 멈칫하지 않도록).
func warmup() -> void:
	_blade_mat.emission_energy_multiplier = 0.01


func is_attacking() -> bool:
	return _attack_phase != "" or sm.state in ["charge", "special"]


# ---------------- 칼 자세 ----------------

func _kill_weapon_tween() -> void:
	if _weapon_tween and _weapon_tween.is_valid():
		_weapon_tween.kill()


## 칼을 [회전(도), 위치] 자세로 옮긴다.
func _pose_to(pose: Array, time: float, trans := Tween.TRANS_SINE, ease_type := Tween.EASE_OUT) -> void:
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	_tween_pose(_weapon_tween, pose, time, trans, ease_type)


func _tween_pose(tw: Tween, pose: Array, time: float, trans := Tween.TRANS_SINE, ease_type := Tween.EASE_OUT) -> void:
	var rot: Vector3 = pose[0]
	tw.tween_property(_weapon_pivot, "rotation", rot * (PI / 180.0), time).set_trans(trans).set_ease(ease_type)
	tw.parallel().tween_property(_weapon_pivot, "position", pose[1], time).set_trans(trans).set_ease(ease_type)


# ---------------- 막기 ----------------

func _block_enter(_d: Dictionary) -> void:
	_guard_t = 0.0
	# 막기는 탁 걸리듯 살짝 지나쳤다 돌아온다 (끝 자세는 방향마다 그대로)
	_pose_to(Weapons.fp_pose(weapon, MoveSet.block_pose(guard_dir)), 0.09 * skills.guard_mult(), Tween.TRANS_BACK, Tween.EASE_OUT)


## 오른쪽 클릭을 눌렀을 때: 마우스를 움직이던 쪽으로 막는다.
## 공격을 준비하던 중이면 그 공격을 멈춘다 (속임수: 휘두르는 척하다 막기).
func block_pressed(dir: String = "") -> void:
	if not _can_act():
		return
	if dir != "":
		set_guard(dir)
	if _can_block_cancel() or _try_feint():
		sm.go("block")


## 휘두른 뒤 회복 동작 후반이면 막기로 바로 넘어갈 수 있다
func _can_block_cancel() -> bool:
	if sm.state != "attack" or _attack_phase != "recover" or _move == "":
		return false
	var total: float = float(_mv(_move).recover) * _atk_mult()
	return _attack_timer <= total * (1.0 - RECOVER_BLOCK * skills.guard_mult())


## 막기 방향을 바꾼다. 막는 중이면 칼 자세도 바로 바뀌고, 튕겨내기 시간이 다시 시작된다.
func set_guard(dir: String) -> void:
	if not dir in AttackDir.ALL:
		return
	var changed_dir := dir != guard_dir
	guard_dir = dir
	if blocking:
		_guard_t = 0.0
		_pose_to(Weapons.fp_pose(weapon, MoveSet.block_pose(guard_dir)), 0.07 * skills.guard_mult(), Tween.TRANS_BACK, Tween.EASE_OUT)
		if changed_dir:
			_play("guard_shift")
	if changed_dir:
		guard_changed.emit(dir)


## 막는 동안 상대 쪽으로 저절로 돌아본다 (마우스는 막기 방향을 바꾸는 데 쓰라고)
func _soft_lock(delta: float) -> void:
	if opponent == null or not is_instance_valid(opponent):
		return
	if opponent.get("skills") != null and opponent.skills.cloaked():
		return   # 분신으로 숨은 상대는 저절로 돌아보지 않는다
	var to := opponent.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() > LOCK_RANGE or flat.length() < 0.3:
		return
	var yaw := atan2(-flat.x, -flat.z)
	rotation.y = rotate_toward(rotation.y, yaw, LOCK_TURN * delta)
	var pitch := atan2(to.y + 1.2 - head.position.y, flat.length())
	head.rotation.x = rotate_toward(head.rotation.x, clampf(pitch, -0.8, 0.8), LOCK_TURN * 0.5 * delta)


## 지금 공격을 취소(속이기)할 수 있나: 준비 동작의 앞쪽 짧은 순간만 된다.
func can_feint() -> bool:
	if sm.state == "charge":
		return true
	if sm.state != "attack" or _attack_phase != "windup" or _move in ["counter", "grab"]:
		return false
	return _windup_total - _attack_timer <= _windup_total * FEINT_WINDOW


## 공격 준비(휘두르기 전)나 힘 모으기를 멈춘다. 멈췄으면 true. 기력이 조금 든다.
func _try_feint() -> bool:
	var winding := sm.state == "attack" and _attack_phase == "windup" and _move not in ["counter", "grab"]
	if not winding and sm.state != "charge":
		return sm.state in ["free", "block"]
	if winding and not can_feint():
		return false   # 이미 휘두르기 직전이다: 끝까지 휘두른다
	_use_stamina(float(MoveSet.THROW.feint_cost))
	_queued = ""
	_press_owner = ""
	sm.go("free")
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.08)
	combat_event.emit("속임수", Color(0.85, 0.75, 1.0))
	feinted.emit()
	return true


func _block_update(_delta: float) -> void:
	if not Input.is_action_pressed("block") or not _can_act():
		sm.go("free")
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.08)   # 막기를 내리면 바로 움직일 수 있다


# ---------------- 달리기 / 피하기 ----------------

## Shift 를 눌렀을 때: 달리기는 누르고 있는 동안 _physics_process 가 알아서 빨라지게 한다 (소리도, 순간 돌진도 없다).
## 여기서는 공격을 준비하는 중일 때의 속임수(공격 멈추기)만 처리한다.
## 피하기: 같은 방향키(A, D, S)를 빠르게 두 번 누르면 그쪽으로 짧게 피한다.
func _tap_dodge(action: String, local: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if _last_tap == action and now - _last_tap_ms <= DODGE_TAP_MS:
		_last_tap = ""
		try_dash(local)
		return
	_last_tap = action
	_last_tap_ms = now


# ---------------- 방향 대시 ----------------

## dir: 피할 방향 (화면 기준, x 오른쪽 / y 뒤). 없으면 지금 누르고 있는 방향키, 그것도 없으면 뒤로.
func try_dash(dir := Vector2.ZERO) -> void:
	if dead or not controls_enabled or _dash_cd > 0.0:
		return
	if not sm.is_in(["free", "block", "attack", "charge", "slide"]):
		return
	# 공격은 준비 중(속임수)이거나 회복 동작 중일 때만 대시로 끊을 수 있다. 휘두르는 순간은 안 된다.
	if sm.state == "attack" and _attack_phase == "active":
		return
	if sm.state == "attack" and _attack_phase == "windup" and (_move in ["counter", "grab"] or not can_feint()):
		return   # 휘두르기 직전에는 피하기로 끊을 수 없다
	if stamina < DASH_COST * build.dash_cost_mult() * 0.5:
		return
	var input := dir if dir != Vector2.ZERO else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input == Vector2.ZERO:
		input = Vector2(0, 1)   # 방향 없이 부르면 뒤로 물러난다
	if (sm.state == "attack" and _attack_phase == "windup") or sm.state == "charge":
		_try_feint()   # 휘두르는 척하다 / 힘 모으다 대시로 빠지기
	sm.go("dash", {"input": input.normalized()})


func _dash_enter(d: Dictionary) -> void:
	_dash_local = d.input
	_dash_dir = (transform.basis * Vector3(_dash_local.x, 0, _dash_local.y)).normalized()
	_dash_cd = DASH_COOLDOWN
	_iframes = DASH_IFRAMES
	_since_dash = 0.0
	_counter_used = false
	_use_stamina(DASH_COST * build.dash_cost_mult())
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.12)
	camera.fov += 8.0
	_play("dash", 1.0 + _dash_local.x * 0.04)


func _dash_update(_delta: float) -> void:
	var k := clampf(1.0 - sm.time / DASH_TIME, 0.0, 1.0)
	var dv := _dash_dir * lerpf(WALK_SPEED, DASH_SPEED * build.dash_mult(), k)
	velocity.x = dv.x
	velocity.z = dv.z
	if sm.time >= DASH_TIME:
		sm.go("free")
		if _queued != "":
			var q := _queued
			_queued = ""
			_start_attack(q)


# ---------------- 회피 반격 ----------------

## 상대 공격이 빗나갔을 때 상대가 알려 준다. 막 대시한 참이면 '아슬한 회피'.
func notify_whiff(_attacker: Node3D) -> bool:
	if dead or _since_dash > PERFECT_DODGE:
		return false
	_open_counter()
	return true


func _open_counter() -> void:
	if _counter_used:
		return
	_counter_used = true
	add_gauge(Weapons.GAUGE.dodge)
	_counter_t = COUNTER_WINDOW
	counter_window.emit(true)
	combat_event.emit("아슬한 회피! 지금 반격!", Color(0.5, 0.9, 1.0))
	_play("perfect_dodge")
	_slow_motion(0.3, 0.22)


func counter_ready() -> bool:
	return _counter_t > 0.0


# ---------------- 공격 입력 ----------------

## 왼쪽 클릭을 눌렀을 때: 반격 기회면 반격, 아니면 연속 베기 (누르고 있으면 차지)
## dir: 마우스를 움직이던 방향 — "high" 위에서 내려베기, "mid" 찌르기, "side"/"" 옆 베기(연속 베기)
## side: 옆으로 움직였다면 어느 쪽인지 (-1 왼쪽에서, +1 오른쪽에서)
func attack_pressed(dir: String = "", side: float = 0.0) -> void:
	_press_t = 0.0
	_aim_dir = dir
	_aim_side = side
	if _counter_t > 0.0 and sm.is_in(["free", "block", "dash", "attack"]) and _move != "counter":
		_press_owner = ""
		_counter_t = 0.0
		counter_window.emit(false)
		sm.go("attack", {"move": "counter"})
		return
	_request_attack("combo")


var _aim_dir := ""
var _aim_side := 0.0


## 클릭 방향에 맞는 동작. prev: 지금 쓰고 있는 동작 (연속 베기를 이어간다)
## 연속기: 이어서 클릭할 때 마우스를 위/옆/아래로 움직이면 갈래가 바뀐다 (MoveSet.combo_next)
##   옆 → 옆 → 옆 → 옆 : 베기, 되베기, 휩쓸기, 회전 베기
##   두세 번째에 위 : 올려베기 → 쪼개기 (막기를 깨뜨림)
##   두세 번째에 아래 : 두 번 찌르기 → 꿰뚫기 (멀리 밀어냄)
func _combo_move(prev: String) -> String:
	if Weapons.fixed_combo(weapon):
		# 망치: 마우스 방향과 상관없이 늘 1→2→3, 끊기면 1부터
		var nx := str(_mv(prev).get("next", "")) if prev != "" else ""
		return nx if nx != "" else "slash1"
	if prev != "":
		var nxt := MoveSet.combo_next(_mv(prev), _aim_dir)
		if nxt != "":
			return nxt
	return MoveSet.combo_start(_aim_dir, _aim_side)


## 창을 벗어나면 버튼을 뗀 신호가 오지 않는다: 누르고 있던 공격을 잊는다
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_press_t = -1.0
		emotes.cancel_wheel()


func attack_released() -> void:
	_press_t = -1.0
	if sm.state == "charge":
		_release_charge()


## kind: "combo"(연속 베기 다음 단계), "heavy", 또는 동작 이름
func _request_attack(kind: String) -> void:
	if dead or not controls_enabled:
		return
	if _vertical_attack(kind):
		return
	if kind == "heavy" and Weapons.get_weapon(weapon).has("hook") and sm.is_in(["free", "block"]) \
			and head.rotation.x > deg_to_rad(26.0) and try_chain_hook():
		return   # 사슬낫: 위를 보고 Q 를 누르면 높은 곳에 사슬을 건다
	var light := kind in ["combo", "light"]
	match sm.state:
		"slide":
			# 슬라이딩 중 클릭: 낮게 휩쓸어 다리 베기
			if light:
				_start_attack("sweep")
		"free", "block":
			var hspeed := Vector2(velocity.x, velocity.z).length()
			if light and sm.state == "free" and is_on_floor() and hspeed >= float(MoveSet.RUN.run_attack_speed) \
					and (_sprinting or _carry_t > 0.0):
				_start_attack("run_thrust")   # 달리던 힘을 실어 찌르기
				return
			_start_attack(_combo_move("") if light else kind)
		"dash":
			var q := _combo_move("") if kind in ["combo", "light"] else kind
			if sm.time >= DASH_TIME * DASH_ATTACK_CANCEL:
				_start_attack(q)
			else:
				_queued = q
		"attack":
			if _move == "charge":
				return
			if _queued != "":
				# 이미 다음 공격이 예약돼 있으면 그다음 것으로 한 번 더 기억해 둔다 (빠른 연타)
				if light and _buffer_dir == "none":
					_buffer_dir = _aim_dir
				return
			if light:
				_queued = _combo_move(_move)
			else:
				_queued = kind


var _gust_hopped := false      # 공중 돌풍으로 이미 한 번 솟았다 (땅에 닿으면 다시 된다)


## 쌍부채: 공중에서 점프를 누르고 있으면 부채로 바람을 타고 천천히 내려온다
func _glide(delta: float) -> void:
	var limit := float(Weapons.get_weapon(weapon).get("glide", 0.0))
	if limit > 0.0 and velocity.y < -limit and _can_act() and Input.is_action_pressed("jump") \
			and sm.is_in(["free", "attack", "block", "charge", "dash"]):
		velocity.y = move_toward(velocity.y, -limit, 45.0 * delta)


func _start_attack(move_name: String) -> void:
	var data: Dictionary = _mv(move_name)
	if needs_shield(data):
		combat_event.emit("방패가 아직 돌아오지 않았다!", Color(1.0, 0.7, 0.4))
		return
	if stamina < data.cost * 0.5:
		return
	if data.has("projectile") and ammo_max > 0 and ammo <= 0:
		combat_event.emit(_no_ammo_text(), Color(1.0, 0.7, 0.4))
		return
	if move_name in ["slash1", "slash2", "slash3", "spin"] and _press_t >= 0.0:
		_press_owner = move_name
	else:
		_press_owner = ""
	_combo_step = _combo_step + 1 if sm.state == "attack" else 1
	sm.go("attack", {"move": move_name})


# ---------------- 공격 상태 ----------------

func _attack_enter(d: Dictionary) -> void:
	_move = d.move
	var data: Dictionary = _mv(_move)
	_use_stamina(data.cost)
	_attack_phase = "windup"
	_attack_timer = data.windup * _atk_mult()
	if _riposte_t > 0.0 and _move not in ["grab", "charge"]:
		# 완벽 막기 직후: 기다림 없이 바로 반격한다
		_attack_timer *= RIPOSTE_WINDUP
		_riposte_t = 0.0
		combat_event.emit("바로 반격!", Color(0.6, 0.95, 1.0))
	_windup_total = _attack_timer
	_queued = ""
	if _buffer_dir != "none":
		_aim_dir = _buffer_dir
		_buffer_dir = "none"
		_queued = _combo_move(_move)
	_already_hit.clear()
	_hit_info = {"move": _move, "react": data.react, "guard": data.guard, "damage": data.damage,
			"pressure": build.guard_pressure() * Weapons.stat(weapon, "pressure"), "dir": data.get("dir", ""),
			"push_add": data.get("push_add", 0.0)}
	if float(data.get("pull", 0.0)) > 0.0:
		_hit_info.pull = float(data.pull)
	if float(data.get("push", 0.0)) != 0.0:
		_hit_info.push = float(data.push)
		_hit_info.lift = float(data.get("lift", 2.0))
	if _move == "charge":
		_hit_info.damage = Weapons.charge_damage(weapon, _charge_level)
		if not _charge_full:
			_hit_info.guard = "normal"
	if data.get("knockdown", false):
		_hit_info.knockdown = true
	if _move == "slash1":
		_chain_landed = 0
	var slam := Weapons.slam_bonus(weapon, _move, _chain_landed)
	if not slam.is_empty():
		_hit_info.damage = int(round(float(_hit_info.damage) * float(slam.damage_mult)))
		if slam.has("guard"):
			_hit_info.guard = slam.guard
			_hit_info.knockdown = true
	if float(data.get("hop", 0.0)) > 0.0 and is_on_floor():
		velocity.y = float(data.hop)   # 쪼개기: 살짝 뛰어올라 내리찍는다
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	# 애니풍: 준비 자세를 무기마다 조금 더 크게 당긴다 (시간은 그대로)
	var rest := Weapons.fp_pose(weapon, "rest")
	var wind := AnimStyle.anticipate(weapon, data.fp.windup, rest)
	# 손맛: 무기마다 당기는 빠르기가 다르다. 가벼운 무기는 거의 다 당긴 채 바로, 무거운 무기는
	# 먼저 크게 당긴 뒤 남은 시간 동안 조금 더 끌어당기며 힘을 모은다 (전체 준비 시간은 그대로)
	var load_k := clampf(float(FpFeel.val(weapon, "load", 1.0)), 0.3, 1.0)
	var creep := float(FpFeel.val(weapon, "creep", 0.0))
	var first_trans := Tween.TRANS_BACK if _move in ["heavy", "cleave", "spin"] else Tween.TRANS_SINE
	if load_k < 0.99 and creep > 0.0:
		var coil: Array = [(wind[0] + (wind[0] - rest[0]) * creep).clamp(Vector3.ONE * -178.0, Vector3.ONE * 178.0),
				wind[1] + (wind[1] - rest[1]) * creep * 0.6]
		_tween_pose(_weapon_tween, wind, _windup_total * load_k, first_trans if first_trans == Tween.TRANS_BACK else Tween.TRANS_CUBIC)
		_tween_pose(_weapon_tween, coil, _windup_total * (1.0 - load_k), Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	else:
		_tween_pose(_weapon_tween, wind, _windup_total, first_trans)
	_set_wind_lean(data)
	attack_started.emit(_move)


func _attack_exit() -> void:
	_attack_phase = ""
	_move = ""


func _attack_update(delta: float) -> void:
	var data: Dictionary = _mv(_move)
	_attack_timer -= delta
	match _attack_phase:
		"windup":
			if _attack_timer > 0.0:
				return
			# 같은 클릭을 아직 누르고 있으면: 조금 더 기다렸다가 차지 베기로 바꾼다
			if _press_owner == _move and _press_t >= 0.0 and not needs_shield(_mv("charge")):
				if _press_t >= CHARGE_HOLD:
					sm.go("charge")
				return
			_enter_active(data)
		"active":
			if data.has("rush") and _already_hit.is_empty():
				var rush := -transform.basis.z * float(data.rush)
				velocity.x = rush.x
				velocity.z = rush.z
			if data.get("gust", false):
				var n := WeaponKit.deflect(self, camera.global_position, -camera.global_transform.basis.z, float(data.reach) + 1.0)
				if n > 0:
					combat_event.emit("바람에 되돌려 보냈다!", UltKit.C_TEMPEST)
			if _move == "grab":
				_check_grab(data)
			elif not data.has("projectile"):
				_check_hits(data)
			if sm.state == "attack" and _attack_timer <= 0.0:
				_attack_phase = "recover"
				_attack_timer = data.recover * _atk_mult()
				_tween_back(data.recover * _atk_mult(), data)
		"recover":
			if _queued == "" and _can_act() and Input.is_action_pressed("block") and _can_block_cancel():
				sm.go("block")   # 막기를 누르고 있으면 회복 동작 후반을 끊고 막는다
				return
			# 다음 공격이 예약돼 있으면 회복 동작 중간에 이어서 휘두른다.
			if _queued != "" and _attack_timer <= data.recover * _atk_mult() * 0.55:
				var nxt := _queued
				_queued = ""
				_start_attack(nxt)
				if sm.state == "attack" and _move == nxt:
					return
			if _attack_timer <= 0.0:
				_buffer_dir = "none"
				sm.go("free")


## 기술 능력치와 질풍에 따른 공격 동작 시간 배율
func _atk_mult() -> float:
	return build.attack_time_mult() * skills.attack_mult()


func _enter_active(data: Dictionary) -> void:
	_attack_phase = "active"
	_attack_timer = data.active
	if _move == "grab":
		_play("grab_whoosh")
	elif data.has("projectile"):
		_play(_shot_sound(), randf_range(0.95, 1.08))
		var pr: Dictionary = data.projectile
		var info := _hit_info.duplicate()
		info.damage = int(round(float(info.damage) * build.damage_mult() * vkit.damage_mult()))
		info.power = vkit.powered()
		var n := use_ammo(int(pr.count))
		if n <= 0:
			combat_event.emit(_no_ammo_text(), Color(1.0, 0.7, 0.4))
		if ammo_max > 0:
			info.ammo = true
			if not Weapons.can_pick_up(weapon):
				info.no_pick = true
			info.falloff_w = weapon
		var spd := float(pr.speed)
		if _move == "charge" and pr.has("speed_max"):
			spd = lerpf(spd, float(pr.speed_max), _charge_level)   # 활: 오래 당길수록 빠르다
		_throw_shuriken(n, float(pr.spread) * float(n) / float(maxi(int(pr.count), 1)), spd, float(pr.get("homing", 0.0)), info)
	else:
		_play(_wsnd("swing_heavy" if _move in ["heavy", "charge", "slash3", "plunge"] or str(data.get("limb", "")).begins_with("kick") else "swing"))
	if data.get("gust", false):
		var look := -camera.global_transform.basis.z
		WeaponKit.gust_fx(get_parent(), camera.global_position + look * 0.7 + Vector3.DOWN * 0.25, look, float(data.reach), _move == "charge", build.paint.trail)
		var hop := float(Weapons.get_weapon(weapon).get("gust_hop", 0.0))
		if _move == "heavy" and hop > 0.0 and not is_on_floor() and not _gust_hopped:
			_gust_hopped = true
			velocity.y = maxf(velocity.y, hop)
			SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.05, UltKit.C_TEMPEST, 1.5, 0.35)
	if data.has("hook_away"):
		var ahead := -camera.global_transform.basis.z
		WeaponKit.hook_fx(get_parent(), camera.global_position + Vector3.DOWN * 0.35, ahead, float(data.reach), float(data.active) * 1.4, build.paint.trail)
	if data.get("chain", false):
		_throw_chain(float(data.reach), data.active, float(data.recover) * _atk_mult() * 0.6)
	var fwd := -transform.basis.z
	velocity += fwd * float(data.lunge)
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	var ease_type := Tween.EASE_IN if _move in ["heavy", "cleave"] else Tween.EASE_OUT
	# 빠른 무기는 휙 하고 끝까지 단숨에 (EXPO), 무거운 무기는 묵직하게 (CUBIC)
	var snap := Tween.TRANS_EXPO if AnimStyle.val(weapon, "snap", "cubic") == "expo" else Tween.TRANS_CUBIC
	if data.fp.has("mid"):
		# 칼이 곧게 가지 않고 몸 앞을 크게 돌아 지나간다 (곡선)
		_tween_pose(_weapon_tween, data.fp.mid, data.active * 0.42, Tween.TRANS_SINE, Tween.EASE_IN)
		_tween_pose(_weapon_tween, data.fp.strike, data.active * 0.58, snap, Tween.EASE_OUT)
	else:
		_tween_pose(_weapon_tween, data.fp.strike, data.active, snap if ease_type == Tween.EASE_OUT else Tween.TRANS_CUBIC, ease_type)
	_swing_feel(data)
	_strike_whip(data)
	if data.get("slam", false):
		_slam_fx(1.0 + 0.5 * float(mini(_chain_landed, 2)))
		if _chain_landed >= 2:
			combat_event.emit("3연속 · 지진 내려찍기!", Color(1.0, 0.75, 0.3))
		elif _chain_landed == 1:
			combat_event.emit("2연속 · 내려찍기!", Color(1.0, 0.85, 0.45))
	elif data.has("finisher") and _combo_step >= 3:
		combat_event.emit("%d연속 · %s!" % [_combo_step, data.finisher], Color(1.0, 0.85, 0.45))


## 망치로 땅을 내려찍을 때: 앞쪽 땅에서 돌가루가 둥글게 튄다
func _slam_fx(power: float) -> void:
	var fwd := -transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var ground := global_position + fwd * 1.8 + Vector3.UP * 0.1
	_shake = maxf(_shake, 0.35 * power)
	for i in 8:
		var a := TAU * float(i) / 8.0
		Fx.sparks(get_parent(), ground + Vector3(cos(a), 0, sin(a)) * 0.6 * power, Vector3(cos(a), 0.7, sin(a)), int(4 * power), Color(1.0, 0.78, 0.4))


## 휘두를 때 화면도 같이 움직인다: 옆 베기는 기울고, 내려베기는 숙이고, 찌르기는 앞으로 당겨진다
## 무기마다 크기가 다르다 (FpFeel cam: 대검·망치는 크게, 단검·총은 작게). 화면 흔들림 끄기면 작게만
func _swing_feel(data: Dictionary) -> void:
	var big := str(data.get("warn", "")) == "heavy" or data.has("finisher")
	var cam: Dictionary = FpFeel.val(weapon, "cam", {})
	var m := _cam_amt()
	match str(data.get("dir", "")):
		AttackDir.SIDE:
			var side := signf(float(data.fp.strike[0].y))
			_roll = deg_to_rad(6.5 if big else 3.5) * side * float(cam.get("roll", 1.0)) * m
			_kick.y += deg_to_rad(-1.6 if big else -0.8) * side * float(cam.get("roll", 1.0)) * m
		AttackDir.HIGH:
			_kick.x += deg_to_rad(-4.0 if big else -2.2) * float(cam.get("pitch", 1.0)) * m
		AttackDir.MID:
			_kick.x += deg_to_rad(-0.8) * m
			camera.fov -= (5.0 if big else 3.0) * float(cam.get("fov", 1.0)) * m
	if _move == "sweep":
		_roll = deg_to_rad(-8.0) * m
	elif _move == "spin":
		_roll = deg_to_rad(10.0) * signf(float(data.fp.strike[0].y)) * m
	_wind_lean = Vector2.ZERO


## 화면이 움직이는 크기: 설정에서 화면 흔들림을 끄면 1/3 만
func _cam_amt() -> float:
	return 1.0 if GameSettings.view_motion else 0.35


## 준비하는 동안 화면이 휘두를 반대쪽으로 살짝 기운다 (옆 베기는 반대로 기울고, 내려베기는 살짝 올려다본다)
func _set_wind_lean(data: Dictionary) -> void:
	var lean := deg_to_rad(float(FpFeel.val(weapon, "cam", {}).get("lean", 1.0))) * _cam_amt()
	if data.has("projectile"):
		lean *= 0.4
	var goal := Vector2.ZERO
	match str(data.get("dir", "")):
		AttackDir.SIDE:
			goal.y = -signf(float(data.fp.strike[0].y)) * lean
		AttackDir.HIGH:
			goal.x = lean * 0.6
		_:
			goal.x = lean * 0.2
	_wind_goal = goal


## 손 반동 용수철을 툭 친다. rot 은 도, pos 는 m 단위의 '가장 크게 밀리는 양'
func _feel_push(rot_deg: Vector3, pos: Vector3) -> void:
	var w := float(FpFeel.val(weapon, "spring", [20.0, 0.5])[0])
	_feel_rot_v += rot_deg * (PI / 180.0) * w
	_feel_pos_v += pos * w


## 휘두르는 순간: 가벼운 무기는 끝이 채찍처럼 더 나가고(+), 무거운 무기는 늦게 따라온다(-)
func _strike_whip(data: Dictionary) -> void:
	if data.has("projectile") or not data.has("fp"):
		return
	var whip := float(FpFeel.val(weapon, "whip", 0.0))
	var d := FpFeel.swing_dir(data.fp)
	if absf(whip) > 0.0 and d != Vector3.ZERO:
		_feel_push(d * whip, Vector3.ZERO)
	if str(data.get("dir", "")) == AttackDir.MID:
		_feel_push(Vector3.ZERO, Vector3(0, 0, -0.04 if weapon == "spear" else -0.02))   # 찌르기는 손이 앞으로 쭉


func _tween_back(time: float, data := {}) -> void:
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	var rest := Weapons.fp_pose(weapon, "rest")
	# 손맛: 다 휘두른 뒤 잠깐 멈추는 시간과 돌아오는 모양이 무기마다 다르다 (회복 시간 전체는 그대로)
	var hang := clampf(float(FpFeel.val(weapon, "hang", 0.0)), 0.0, 0.3) if data.has("fp") else 0.0
	var back := FpFeel.back_trans(weapon)
	if data.has("fp") and not data.has("projectile") and not str(data.get("limb", "")).begins_with("kick"):
		# 애니풍: 휘두른 뒤 그 방향으로 조금 더 흘러갔다가 자세를 되찾는다
		var fp: Dictionary = data.fp
		var follow := clampf(float(FpFeel.val(weapon, "follow", 0.26)), 0.1, 0.4)
		if hang > 0.0:
			_weapon_tween.tween_interval(time * hang)
		_tween_pose(_weapon_tween, AnimStyle.follow_through(weapon, fp.windup, fp.strike), time * follow, Tween.TRANS_SINE, Tween.EASE_OUT)
		_tween_pose(_weapon_tween, rest, time * (1.0 - follow - hang), back[0], back[1])
		return
	if data.has("projectile") and hang > 0.0:
		# 쏜 뒤 겨눈 채 잠깐 버텼다가 내린다 (권총·활·마법)
		_weapon_tween.tween_interval(time * hang)
		_tween_pose(_weapon_tween, rest, time * (1.0 - hang), back[0], back[1])
		return
	_tween_pose(_weapon_tween, rest, time, Tween.TRANS_SINE, Tween.EASE_IN_OUT)


# ---------------- 잡기 (F) ----------------
# 가위바위보: 공격 > 잡기 > 막기 > 공격.
# 막고 있는 상대는 잡아서 던진다. 휘두르는 상대를 잡으려 하면 끊긴다. 빗나가면 빈틈이 크다.

func try_grab() -> void:
	if not _can_act():
		return
	if sm.state == "attack" and _move == "grab":
		return
	var winding := (sm.state == "attack" and _attack_phase == "windup") or sm.state == "charge"
	if winding:
		if not _try_feint():   # 휘두르는 척하다 잡기 (준비 앞쪽에서만)
			return
	elif not sm.is_in(["free", "block"]):
		return
	if stamina < float(_mv("grab").cost) * 0.5:
		return
	_press_owner = ""
	sm.go("attack", {"move": "grab"})


func is_grabbing() -> bool:
	return sm.state == "attack" and _move == "grab"


## 잡기를 끊을 수 있는 공격 중인가 (준비하거나 휘두르는 중, 힘 모으는 중)
func attack_threat() -> bool:
	if sm.state == "special":
		return _sp_phase in ["windup", "active"]
	if sm.state == "charge":
		return true
	return sm.state == "attack" and _move != "grab" and _attack_phase in ["windup", "active"]


## 지금 하고 있는 공격의 방향 ("" = 공격 중 아님)
func attack_dir() -> String:
	if sm.state == "special":
		return _sp.get("dir", "")
	if sm.state == "charge":
		return _mv("charge").dir
	if sm.state == "attack" and _move != "":
		return _mv(_move).get("dir", "")
	return ""


## 던질 방향: 보는 쪽. A/D 를 누르고 있으면 그쪽으로 비스듬히.
func _throw_dir() -> Vector3:
	var fwd := -transform.basis.z
	fwd.y = 0
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if _can_act() else Vector2.ZERO
	var right := transform.basis.x
	right.y = 0
	return (fwd.normalized() + right.normalized() * input.x * 0.9).normalized()


func _check_grab(data: Dictionary) -> void:
	if _already_hit.has("grab"):
		return
	var fwd := -transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var best: Node3D = null
	var best_d := float(data.reach) + 0.4
	for n in get_tree().get_nodes_in_group("grabbable"):
		var b := n as Node3D
		if b == null or b == self or is_ally(b) or (team != 0 and b.get("dead") == true):
			continue
		var to := b.global_position - global_position
		if absf(to.y) > 1.2:
			continue
		to.y = 0
		var d := to.length()
		if d < best_d and (d < 0.5 or fwd.dot(to / d) > 0.5):
			best = b
			best_d = d
	if best == null:
		return
	_already_hit["grab"] = true
	var info := {"damage": int(round(float(data.damage) * build.damage_mult())), "react": "thrown",
			"throw": _throw_dir() * float(data.throw_speed) + Vector3.UP * float(data.throw_up)}
	if SkillWall.between(self, best) != null:
		return   # 세워 둔 벽 너머는 잡지 못한다
	var result: String = best.take_grab(info, self)
	_grab_result(result, best)


## 잡기 결과에 따라 내 몸이 어떻게 되는지
func _grab_result(result: String, target: Node3D) -> void:
	var to := target.global_position - global_position
	to.y = 0
	match result:
		"thrown":
			_play("grab")
			_play("throw")
			combat_event.emit("잡아 던지기!", Color(0.95, 0.6, 1.0))
			_shake = 0.6
			_kick.x += deg_to_rad(4.0)
			_on_hit_landed(true)
		"beaten":
			# 상대가 휘두르는 중이었다: 잡기가 끊긴다
			combat_event.emit("잡기가 끊겼다!", Color(1.0, 0.45, 0.35))
			_react("grab_fail", to)
		"clash":
			# 서로 잡으려다 맞잡았다: 둘 다 튕겨 난다
			combat_event.emit("맞잡기!", Color(0.9, 0.9, 0.9))
			_play("grab_clash")
			_react("recoil", to)
		"blocked":
			combat_event.emit("잡히지 않는다", Color(0.85, 0.85, 0.85))
			_react("grab_fail", to)
		"dodged":
			combat_event.emit("피했다!", Color(1.0, 0.7, 0.4))


## 상대가 나를 잡았을 때. 결과: "thrown" 던져짐, "beaten" 내 공격이 잡기를 끊음, "clash" 맞잡기,
## "dodged" 피함, "blocked" (철벽)
func take_grab(info: Dictionary, attacker: Node3D) -> String:
	if passes(attacker):
		return "none"
	var before := hp
	var r := _take_grab(info, attacker)
	party_hit(before - hp, attacker, info)
	attack_received.emit("grabbed" if r == "thrown" else "grab_" + r)
	return r


func _take_grab(info: Dictionary, attacker: Node3D) -> String:
	if dead:
		return "none"
	var to_attacker := attacker.global_position - global_position
	to_attacker.y = 0
	if _iframes > 0.0:
		combat_event.emit("잡기 회피!", Color(0.6, 0.9, 1.0))
		return "dodged"
	if sm.state == "iron":
		return "blocked"
	if is_grabbing() and _attack_phase == "windup":
		_react("recoil", to_attacker)
		combat_event.emit("맞잡기!", Color(0.9, 0.9, 0.9))
		return "clash"
	if attack_threat():
		combat_event.emit("잡기를 끊었다!", Color(0.6, 1.0, 0.6))
		return "beaten"
	_take_damage(int(info.damage), to_attacker)
	combat_event.emit("잡혔다!", Color(1.0, 0.45, 0.8))
	_play("grab")
	_react("thrown", Vector3.ZERO)
	_kick = Vector3(deg_to_rad(-10.0), 0, deg_to_rad(8.0))
	apply_throw(info.throw)
	return "thrown"


## 바람 발판에 날려 간다 (LaunchPad 가 부른다)
func launch(vel: Vector3) -> void:
	if sm.is_in(["climb", "wallrun", "hang", "zip", "slide", "dash", "block"]):
		sm.go("free")
	velocity = vel
	_flying = true
	_fly_grace = 0.2
	_carry_t = 0.0
	vkit.reset_fall()
	_kick.x += deg_to_rad(4.0)
	_shake = maxf(_shake, 0.2)
	_flourish_t = 0.0
	combat_event.emit("바람을 타고 날아오른다!", Color(0.6, 1.0, 0.95))


## 던져진다: 날아가는 동안 벽에 세게 부딪히면 '벽꽝'
func apply_throw(vec: Vector3) -> void:
	_thrown_t = float(MoveSet.THROW.slam_time)
	if has_method("apply_knockback"):
		call("apply_knockback", vec)
	else:
		velocity = vec


func _wall_slam() -> void:
	_thrown_t = 0.0
	var dmg := int(MoveSet.THROW.wall_slam_damage)
	_take_damage(dmg, -_wall_n)
	combat_event.emit("벽꽝! -%d" % dmg, Color(1.0, 0.5, 0.3))
	_play("wall_slam")
	_shake = 0.9
	_kick += Vector3(deg_to_rad(8.0), 0, 0)
	Fx.impact(get_parent(), global_position + Vector3.UP * 1.2 - _wall_n * 0.3, _wall_n, Color(0.9, 0.85, 0.75), 18)
	_react("wall_slam", Vector3.ZERO)


# ---------------- 차지 베기 ----------------

func _charge_enter(_d: Dictionary) -> void:
	_charge_level = 0.0
	_charge_full = false
	_attack_phase = ""
	_pose_to(_mv("charge").fp.windup, 0.25)
	charge_started.emit()


func _charge_update(_delta: float) -> void:
	var full_time: float = _mv("charge").windup
	_charge_level = clampf(sm.time / full_time, 0.0, 1.0)
	_tremble = _charge_level
	_blade_mat.emission_energy_multiplier = _charge_level * _charge_level * 2.5
	if _charge_level >= 1.0 and not _charge_full:
		_charge_full = true
		_play("charge_ready")
		combat_event.emit("힘 최대!", Color(1.0, 0.8, 0.35))
		_shake = 0.25
	if sm.time >= CHARGE_AUTO_RELEASE or (_press_t < 0.0 and not Input.is_action_pressed("attack")):
		_release_charge()


func _release_charge() -> void:
	if sm.state != "charge":
		return
	var level := _charge_level
	var full := _charge_full
	sm.go("attack", {"move": "charge"})
	_charge_level = level
	_charge_full = full
	# 모으는 동안 이미 준비했으니 바로 휘두른다
	_hit_info.damage = Weapons.charge_damage(weapon, level)
	_hit_info.guard = "break" if full else "normal"
	var cd := _mv("charge")
	if full and cd.has("react_full"):
		_hit_info.react = cd.react_full
	_attack_timer = 0.0
	_attack_update(0.0)


func _charge_exit() -> void:
	_tremble = 0.0
	_blade_mat.emission_energy_multiplier = 0.0


# ---------------- 경직 ----------------

func _stagger_enter(d: Dictionary) -> void:
	_stun_kind = d.kind
	var r: Dictionary = MoveSet.REACTIONS[_stun_kind]
	_stun_time = r.time * (build.stun_mult() if _stun_kind in ["flinch", "stagger", "guard_break"] else 1.0)
	var from_dir: Vector3 = d.get("from", Vector3.ZERO)
	if from_dir != Vector3.ZERO:
		velocity += -from_dir.normalized() * float(r.push)
		var local := global_transform.basis.inverse() * from_dir.normalized()
		var side := signf(local.x) if absf(local.x) > 0.1 else 1.0
		_kick = Vector3(deg_to_rad(5.0), 0, deg_to_rad(-6.0) * side) * float(r.kick)
	_queued = ""
	_buffer_dir = "none"
	if _stun_kind == "flinch":
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.15)
	else:
		_pose_to(Weapons.fp_pose(weapon, "stagger"), 0.12)


func _stagger_update(_delta: float) -> void:
	if sm.time >= _stun_time:
		sm.go("free")
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.22)


func _react(kind: String, from_dir: Vector3) -> void:
	if dead:
		return
	if sm.state == "special" and _sp_phase in ["windup", "active"] and kind in ["flinch", "stagger"]:
		return   # 필살기를 쓰는 동안은 맞아도 멈추지 않는다 (피해는 받는다)
	if kind == "flinch" and Weapons.has_armor(weapon) and sm.state in ["attack", "charge"] \
			and _attack_phase != "recover" and _move != "grab":
		_shake = maxf(_shake, 0.3)
		return   # 대검: 휘두르는 중엔 잔매에 끊기지 않는다
	sm.go("stagger", {"kind": kind, "from": from_dir})


func hit_by(info: Dictionary, attacker: Node3D) -> String:
	return receive_attack(info, attacker)


## 상대의 공격이 나에게 닿았을 때 불린다.
## info: {"damage", "react", "guard"} — 결과: "hit", "blocked", "parried", "dodged", "guard_broken"
func receive_attack(info: Dictionary, attacker: Node3D) -> String:
	if passes(attacker):
		return "none"   # 우리 편 공격은 그냥 지나간다
	var before := hp
	if sm.state == "hang" and not dead:
		var hung := _hit_while_hanging(info, attacker)
		party_hit(before - hp, attacker, info)
		attack_received.emit(hung)
		return hung
	var result := _resolve_attack(info, attacker)
	_hit_weapon = ""
	_after_skill_hit(result)
	_after_received(result, info, attacker)
	party_hit(before - hp, attacker, info)
	attack_received.emit(result)
	return result


func _resolve_attack(info: Dictionary, attacker: Node3D) -> String:
	if dead:
		return "none"
	_hit_weapon = str(attacker.get("weapon")) if attacker.get("weapon") != null else "sword"
	var to_attacker: Vector3 = info.get("from", attacker.global_position) - global_position   # from: 던진 사람 쪽이 아닌 곳에서 날아온 것 (돌아오는 방패)
	to_attacker.y = 0
	var ug := _ult_guard(info, attacker)
	if ug != "":
		return ug
	if sm.state == "attack" and _attack_phase in ["windup", "active"] and _iframes <= 0.0 \
			and WeaponKit.bash_blocks(_mv(_move), info, -global_transform.basis.z, to_attacker):
		# 방패 돌진: 막으면서 그대로 밀고 들어간다
		_play("clash_shield")
		Fx.sparks(get_parent(), global_position + Vector3.UP * 1.2 - global_transform.basis.z * 0.7, to_attacker.normalized(), 20)
		combat_event.emit("방패로 받아냈다!", Color(1.0, 0.85, 0.5))
		_shake = maxf(_shake, 0.3)
		_use_stamina(5.0)
		add_gauge(Weapons.GAUGE.block)
		return "blocked"
	if _iframes > 0.0:
		combat_event.emit("회피!", Color(0.6, 0.9, 1.0))
		if _since_dash <= PERFECT_DODGE:
			_open_counter()
		return "dodged"
	var facing := -global_transform.basis.z
	facing.y = 0
	var in_front := facing.normalized().dot(to_attacker.normalized()) > 0.25
	# 표식이 붙었거나 질주 모드를 켠 채면 더 아프다 (맞는 쪽에서 정해서 온라인에서도 같다)
	var damage: int = int(round(float(info.damage) * skills.damage_taken_mult() * (float(CharacterBuild.SKILLS.mark.bonus) if skills.is_marked() else 1.0)))
	if skills.barrier_up() and facing.normalized().dot(to_attacker.normalized()) > 0.1 and info.guard != "grab":
		_barrier_flash = 1.0
		_shake = maxf(_shake, 0.25)
		if info.get("projectile", false):
			# 반사 방벽: 날아온 것을 던진 사람에게 되돌려 보낸다
			combat_event.emit("반사!", Color(0.55, 0.9, 1.0))
			_play("parry", 1.2)
			return "reflected"
		# 칼은 한 번 막고 방벽이 깨진다
		skills.break_barrier()
		combat_event.emit("방벽으로 막음!", Color(0.55, 0.9, 1.0))
		_play(_wsnd("clash"), 1.1)
		Fx.sparks(get_parent(), global_position + Vector3.UP * 1.3 + facing.normalized() * 0.7, to_attacker.normalized(), 30, Color(0.55, 0.9, 1.0))
		return "blocked"
	if sm.state == "iron":
		# 철벽: 어느 방향이든, 어떤 공격이든 막는다. 기력도 줄지 않는다.
		_play(_wsnd("clash"), 0.85)
		Fx.sparks(get_parent(), _blade_tip.global_position, to_attacker.normalized(), 24, Color(1.0, 0.85, 0.4))
		combat_event.emit("철벽!", Color(1.0, 0.85, 0.4))
		_shake = 0.3
		_iron_flash = 1.0
		return "blocked"
	if blocking and in_front and info.guard != "unblockable" and not AttackDir.blocks(guard_dir, info.get("dir", "")):
		# 막기 방향이 틀렸다: 반만 막는다 (피해 절반, 큰 공격이면 살짝 움찔)
		_use_stamina(BLOCK_COST.get(info.react, 14.0) * float(info.get("pressure", 1.0)) * block_cost_mult())
		if info.guard == "break" or stamina <= 0.0:
			_use_stamina(0.0)
			combat_event.emit("가드 깨짐!", Color(1.0, 0.5, 0.3))
			_play("guard_break")
			_take_damage(damage / 2, to_attacker)
			_react("guard_break", to_attacker)
			return "guard_broken"
		_play(_wsnd("clash"), 0.85, -4.0)
		Fx.sparks(get_parent(), _blade_tip.global_position, to_attacker.normalized(), 10)
		combat_event.emit("반만 막음 · %s 공격이었다" % AttackDir.NAMES.get(info.get("dir", ""), ""), Color(1.0, 0.7, 0.4))
		_take_damage(int(ceilf(damage * HALF_BLOCK)), to_attacker)
		if info.react == "stagger":
			_react("flinch", to_attacker)
		return "wrong_guard"
	if blocking and in_front and info.guard != "unblockable":
		var contact := _blade_tip.global_position
		if _guard_t <= build.parry_window() * Weapons.stat(weapon, "parry") / skills.guard_mult():
			_play("parry")
			Fx.sparks(get_parent(), contact, to_attacker.normalized(), 40, Color(0.7, 0.9, 1.0))
			combat_event.emit("튕겨내기!", Color(0.55, 0.85, 1.0))
			_shake = 0.5
			_slow_motion(0.25, 0.3)
			add_gauge(Weapons.GAUGE.parry)
			_riposte_t = RIPOSTE_WINDOW + 0.3
			return "parried"
		_play(_wsnd("clash"))
		Fx.sparks(get_parent(), contact, to_attacker.normalized())
		_shake = 0.35
		if info.guard == "break":
			stamina = 0.0
		else:
			_use_stamina(BLOCK_COST.get(info.react, 14.0) * float(info.get("pressure", 1.0)) * block_cost_mult())
			add_gauge(Weapons.GAUGE.block)
		if stamina <= 0.0:
			# 기력이 바닥나거나 막기를 깨는 공격이면 막기가 깨진다
			_use_stamina(0.0)
			combat_event.emit("가드 깨짐!", Color(1.0, 0.5, 0.3))
			_play("guard_break")
			_take_damage(damage / 2, to_attacker)
			_react("guard_break", to_attacker)
			return "guard_broken"
		# 완벽 막기: 상대는 휘청하고, 나는 바로 반격할 수 있다
		combat_event.emit("완벽 막기!", Color(0.75, 0.9, 1.0))
		_riposte_t = RIPOSTE_WINDOW
		return "blocked"
	_take_damage(damage, to_attacker)
	# 차지 중에 맞으면 모은 힘이 날아간다
	_react(info.react, to_attacker)
	return "hit"


## 맞은 뒤 스킬 정리: 표식은 한 번 쓰이면 지워지고, 질주 모드를 켠 채 맞으면 꺼지며 크게 느려진다
func _after_skill_hit(result: String) -> void:
	if not (result in ["hit", "wrong_guard", "guard_broken"]):
		return
	if skills.is_marked():
		skills.consume_mark()
		combat_event.emit("표식 폭발!", SkillFx.C_MARK)
		SkillFx.ring(get_parent(), global_position + Vector3.UP * 1.2, SkillFx.C_MARK, 2.0, 0.4)
		_play("mark_burst")
		_shake = maxf(_shake, 0.35)
	if skills.sprint_on:
		skills.sprint_hit()
		combat_event.emit("질주 중 맞음! 크게 느려졌다", Color(1.0, 0.5, 0.35))
		_shake = maxf(_shake, 0.6)
	if skills.cloaked():
		skills.break_cloak()


## 마지막으로 맞은 쪽 (월드 방향, 나 → 때린 쪽). HUD 가 조준점 둘레에 방향 표시를 그린다
var last_hit_dir := Vector3.ZERO


func _take_damage(amount: int, from_dir: Vector3) -> void:
	last_hit_dir = from_dir
	emotes.stop()
	hp = max(hp - amount, 0)
	add_gauge(amount * Weapons.GAUGE.taken)
	hp_changed.emit(hp, max_hp)
	took_damage.emit(amount)
	_play("hurt")
	if amount > 0 and _hit_weapon != "":
		_play(_wsnd_of("hit", _hit_weapon), 1.0, -3.0)
	_hit_weapon = ""
	_shake = 0.7
	if hp <= 0:
		_die()


func _wsnd_of(kind: String, w: String) -> String:
	return Audio.weapon_sound(kind, w)


func _die() -> void:
	Audio.loop_stop("zip_player")
	emotes.cancel_wheel()
	emotes.stop_now()
	skills.reset_toggles()
	dead = true
	sm.go("free")
	_kill_weapon_tween()
	died.emit()
	var tw := create_tween().set_parallel(true)
	_die_tween = tw
	tw.tween_property(head, "position:y", 0.35, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(head, "rotation:z", deg_to_rad(28), 0.8)
	tw.tween_property(_weapon_root, "position:y", -1.2, 0.5)


var _die_tween: Tween


## 점령전: 쓰러졌다가 at 에서 다시 나온다 (체력·기력·던질 것은 가득, 필살기 게이지는 그대로)
func revive(at: Vector3, yaw: float) -> void:
	if _die_tween:
		_die_tween.kill()
	dead = false
	collision_layer = 1
	global_position = at
	velocity = Vector3.ZERO
	rotation.y = yaw
	head.rotation = Vector3.ZERO
	head.position.y = 1.62
	_head_y = 1.62
	_flying = false
	_thrown_t = 0.0
	_pull_t = 0.0
	_ult_cleanup()
	sm.go("free")
	skills.refresh()
	vkit.reset_fall()
	vkit.power_left = 0.0
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.2)
	hp = max_hp
	hp_changed.emit(hp, max_hp)
	stamina = max_stamina
	stamina_changed.emit(stamina, max_stamina)
	ammo = ammo_max
	ammo_changed.emit(ammo, ammo_max)


func _slow_motion(ts: float, real_seconds: float) -> void:
	if Net.online:
		return   # 온라인 대결: 내 화면만 느려지면 상대와 시간이 어긋난다
	Engine.time_scale = ts
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	Engine.time_scale = 1.0


# ---------------- 맞히기 ----------------

## 쏘는 순간의 반동: 권총은 총구가 확 튀고, 활은 활대가 앞으로 튀며 떨리고, 마법은 앞으로 밀어낸다
func _shot_feel(shot: String) -> void:
	var f := FpFeel.shot(weapon)
	var m := _cam_amt()
	_shot_n += 1
	var yaw := float(f.get("yaw", 0.0)) * (1.0 if _shot_n % 2 == 0 else -0.6)
	_kick.x += deg_to_rad(float(f.kick)) * m
	_kick.y += deg_to_rad(yaw) * m
	_roll += deg_to_rad(float(f.get("roll", 0.0))) * m
	camera.fov += float(f.get("fov", 0.0)) * m
	_shake = maxf(_shake, float(f.get("shake", 0.0)))
	_feel_push(f.rot, f.pos)
	if f.get("flash", false) and _blade_tip != null:
		var c := Color(1.0, 0.75, 0.35) if shot == "bullet" else build.accent().lightened(0.3)
		SkillFx.flash_light(get_parent(), _blade_tip.global_position, c, 2.2 if shot == "bullet" else 1.6, 4.0, 0.09 if shot == "bullet" else 0.2)


## 맞힌 순간의 손맛: 무기마다 화면 반응, 손이 튕겨 나오는 정도, 맞은 자리 연출이 다르다
func _hit_feel(body: Node3D, hit_dir: Vector3, big: bool) -> void:
	var h: Dictionary = FpFeel.val(weapon, "hit", {})
	var m := _cam_amt()
	var k := 1.3 if big else 1.0
	_shake = maxf(_shake, float(h.get("shake", 0.3)) * k)
	_kick.x += deg_to_rad(float(h.get("kick", 0.0))) * k * m
	camera.fov += float(h.get("fov", 0.0)) * k * m
	var data := _mv(_move) if _move != "" else {}
	var d := FpFeel.swing_dir(data.get("fp", {}))
	# 손은 휘두른 반대쪽으로 튕기고 몸 쪽으로 밀린다
	_feel_push(-d * float(h.get("rot", 5.0)) * k + Vector3(float(h.get("rot", 5.0)) * 0.3 * k, 0, 0), Vector3(0, 0, float(h.get("pos", 0.03)) * k))
	if body == null or not is_instance_valid(body):
		return
	# 휘두른 방향을 세상 방향으로: 옆 베기는 좌우, 내려베기는 위아래, 찌르기는 앞으로
	var cb := camera.global_transform.basis
	var axis := Vector3.ZERO
	match str(data.get("dir", "")):
		AttackDir.SIDE:
			axis = cb.x * signf(float(data.fp.strike[0].y)) * -1.0 + cb.y * 0.15
		AttackDir.HIGH:
			axis = -cb.y + cb.x * 0.2
		_:
			axis = cb.x
	var pos := body.global_position + Vector3.UP * 1.25 - hit_dir * 0.35
	FpFeel.impact(get_parent(), pos, hit_dir, axis, weapon, big, build.accent(), build.paint.trail)


func _check_hits(data: Dictionary) -> void:
	var fwd := -camera.global_transform.basis.z
	# 판정 상자 길이 = 닿는 거리 (무기마다 다르다)
	_hit_box.size = Vector3(float(data.get("wide", 1.9)), 1.3, float(data.reach) + 0.1)
	var center: Vector3 = camera.global_position + fwd * float(data.reach) * 0.5
	if not is_on_floor() or _move == "sweep":
		# 공중에서 휘두르면 아래쪽까지, 다리 베기는 낮은 곳까지 닿는다
		_hit_box.size.y = 2.4
		center += Vector3.DOWN * (0.7 if _move != "sweep" else 0.2)
	_hit_query.transform = Transform3D(camera.global_transform.basis, center)
	var results := get_world_3d().direct_space_state.intersect_shape(_hit_query, 8)
	for r in results:
		var body: Object = r.collider
		if body == null or _already_hit.has(body.get_instance_id()) or is_ally(body):
			continue
		if not body.has_method("take_hit"):
			continue
		if not body is SkillWall and SkillWall.between(self, body as Node3D) != null:
			continue   # 벽 뒤에 있다: 벽만 맞는다
		_already_hit[body.get_instance_id()] = true
		var to_target: Vector3 = (body.global_position - global_position)
		to_target.y = 0
		var hit_dir := to_target.normalized() if to_target.length() > 0.01 else fwd
		var info := _hit_info.duplicate()
		info.damage = int(round(float(info.damage) * build.damage_mult() * vkit.damage_mult())) + randi_range(-2, 2)
		info.power = vkit.powered()
		if WeaponKit.hook_bonus(data, body as Node3D, hit_dir, info):
			combat_event.emit("물러나는 상대를 낚아챘다!", UltKit.C_REAP)
		var result = body.take_hit(info, hit_dir, self)
		if str(result) not in ["blocked", "parried", "dodged", "none", "decoy", "reflected", "pending"]:
			_hit_feel(body as Node3D, hit_dir, info.react == "stagger")
		if _hit_result(str(result), info, hit_dir, _blade_tip.global_position):
			return


## 휘두른 공격이 닿은 결과에 따라 내 쪽 반응 (튕겨 나옴, 게이지, 맞는 순간 멈춤).
## 막혀서 휘두르기가 끊기면 true. 온라인 대결에서는 상대 컴퓨터가 보낸 결과로도 부른다 (scripts/net).
func _hit_result(result: String, info: Dictionary, hit_dir: Vector3, contact: Vector3) -> bool:
	if result in ["blocked", "parried"] and MoveSet.MOVES.has(str(info.get("move", ""))) and _mv(str(info.move)).get("gust", false):
		combat_event.emit("막힘", Color(0.85, 0.85, 0.85))
		return false   # 바람은 막혀도 부채가 튕기지 않는다
	match result:
		"blocked":
			# 상대가 막았다: 칼이 튕겨 나오고 잠깐 굳는다 (부딪히는 소리는 막은 쪽이 낸다)
			Fx.sparks(get_parent(), contact, -hit_dir)
			combat_event.emit("막힘", Color(0.85, 0.85, 0.85))
			_shake = 0.3
			_react("recoil", Vector3.ZERO)
			return true
		"parried":
			Fx.sparks(get_parent(), contact, -hit_dir, 40, Color(1.0, 0.55, 0.3))
			combat_event.emit("튕겨냄 당함!", Color(1.0, 0.45, 0.35))
			_shake = 0.5
			_react("parried", Vector3.ZERO)
			return true
		"dodged":
			combat_event.emit("피했다!", Color(1.0, 0.7, 0.4))
		"wrong_guard":
			# 방향을 못 맞춘 막기: 반만 들어갔다
			add_gauge(info.damage * HALF_BLOCK * Weapons.GAUGE.dealt)
			combat_event.emit("반만 막혔다", Color(1.0, 0.85, 0.5))
			_on_hit_landed(false)
			_count_chain_hit()
		"none":
			_shake = maxf(_shake, 0.25)
		"decoy":
			return true   # 분신이었다: 휘두르기가 끊기고 휘청인다 (decoy_trapped)
		"reflected":
			_react("recoil", Vector3.ZERO)
			return true
		"pending":
			pass   # 온라인 상대: 맞았는지는 상대 컴퓨터가 정해서 곧 알려 준다 (scripts/net)
		_:
			add_gauge(info.damage * Weapons.GAUGE.dealt)
			_on_hit_landed(info.react == "stagger")
			_count_chain_hit()
	return false


## 망치: 내려찍기 앞 두 번을 맞힌 수를 센다
func _count_chain_hit() -> void:
	if sm.state == "attack" and _move in ["slash1", "slash2"] and Weapons.fixed_combo(weapon):
		_chain_landed += 1


## 온라인: 결과를 기다리지 않고 이미 맞는 순간 멈춤을 냈다 (scripts/net/net_match.gd 의 예측). 한 번만 건너뛴다
var hitstop_done := false


func _on_hit_landed(big: bool) -> void:
	_shake = 0.6 if big else 0.3
	if hitstop_done:
		hitstop_done = false
		return
	# 타격감: 맞는 순간 아주 잠깐 멈춘다 (히트스톱). 무거운 무기일수록 길다
	Fx.hitstop(self, Weapons.hitstop_time(weapon, big))


## 빛 자취를 켜고 끈다: 휘두르는 동안(맞히는 구간)만 남긴다. 던지기와 잡기는 자취 없이.
func _update_trails() -> void:
	var swinging := false
	var hand := "both"
	var limb := ""
	var sp := false
	if sm.state == "attack" and _attack_phase == "active" and _move != "grab":
		var data := _mv(_move)
		swinging = not data.has("projectile")
		hand = str(data.get("hand", "both"))
		limb = str(data.get("limb", ""))
	elif sm.state == "special" and _sp_phase == "active":
		swinging = true
		sp = true
		hand = str(_sp.get("hand", "both"))
	elif sm.state == "plunge":
		swinging = true
	var kicking := swinging and limb.begins_with("kick")
	var right := swinging and not kicking and hand != "l"
	var left := swinging and not kicking and hand != "r"
	if weapon not in ["fists"]:
		# 무기는 두 손이 함께 움직인다 (쌍단검/수리검은 왼손도 같이 자취를 남긴다)
		right = swinging and not kicking
		left = right
		if weapon == "shield" and hand == "l":
			right = false   # 방패로 치는 동작: 칼 자취는 남기지 않는다
	_trail.emitting = right
	_trail.boost = sp
	if _trail_l != null:
		_trail_l.emitting = left
		_trail_l.boost = sp
	if _trail_leg != null:
		_trail_leg.emitting = kicking


# ---------------- 카메라 ----------------

func _update_camera(delta: float, on_floor: bool, sprinting: bool) -> void:
	var horiz := Vector2(velocity.x, velocity.z).length()
	# 걸을 때 화면이 살짝 흔들림
	if on_floor and horiz > 0.5 and not sm.is_in(["dash", "slide"]):
		_bob_t += delta * horiz * 1.9
	else:
		_bob_t = lerpf(_bob_t, roundf(_bob_t / PI) * PI, clampf(delta * 6.0, 0, 1))
	var motion := 1.0 if GameSettings.view_motion else 0.0   # 설정: 화면 흔들림 끄기 (멀미)
	var moving := on_floor and horiz > 0.5 and not sm.is_in(["dash", "slide"])
	var bob_goal := ((0.045 if sprinting else 0.03) * clampf(horiz / WALK_SPEED, 0.0, 1.0) if moving else 0.0) * motion
	_bob_amp = lerpf(_bob_amp, bob_goal, clampf(delta * 6.0, 0, 1))
	var bob := Vector3(cos(_bob_t * 0.5) * _bob_amp * 0.6, absf(sin(_bob_t)) * _bob_amp, 0)
	# 착지 눌림: 용수철처럼 내려갔다 돌아온다
	_land_v += (-_land * 160.0 - _land_v * 18.0) * delta
	_land = clampf(_land + _land_v * delta, -0.16, 0.05)
	bob.y += _land * motion
	# 손(무기)이 고개 돌림을 살짝 늦게 따라온다
	_sway = _sway.lerp(Vector2.ZERO, clampf(delta * 9.0, 0, 1))
	# 옆으로 걸으면 그쪽으로 아주 살짝 기운다
	var side_v := (global_transform.basis.inverse() * velocity).x if on_floor else 0.0
	_tilt = lerpf(_tilt, -clampf(side_v / SPRINT_SPEED, -1.0, 1.0) * deg_to_rad(1.4) * motion, clampf(delta * 8.0, 0, 1))
	# 맞혔을 때 / 맞았을 때 화면 흔들림
	_shake = maxf(_shake - delta * 3.5, 0.0)
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * _shake * 0.05 * lerpf(0.4, 1.0, motion)
	camera.position = camera.position.lerp(bob, clampf(delta * 12.0, 0, 1)) + shake
	_kick = _kick.lerp(Vector3.ZERO, clampf(delta * 7.0, 0, 1))
	# 옆으로 대시하면 그쪽으로 화면이 기운다
	var roll_target := 0.0
	if sm.state == "dash":
		roll_target = -_dash_local.x * deg_to_rad(7.0)
	elif sm.state == "wallrun":
		# 벽 반대쪽으로 화면이 기운다
		var ln := global_transform.basis.inverse() * _run_n
		roll_target = ln.x * deg_to_rad(12.0)
	elif sm.state == "slide":
		roll_target = deg_to_rad(-4.0)
	elif sm.state == "grapple" and _swing:
		roll_target = _swing_roll
	_roll = lerpf(_roll, roll_target, clampf(delta * 10.0, 0, 1))
	var winding := sm.state == "attack" and _attack_phase == "windup"
	_wind_lean = _wind_lean.lerp(_wind_goal if winding else Vector2.ZERO, clampf(delta * (5.0 if winding else 12.0), 0, 1))
	camera.rotation = _kick + Vector3(_wind_lean.x, 0, _roll + _tilt + _wind_lean.y)
	# 달리거나 대시할 때 시야가 넓어짐
	var target_fov := 78.0
	if sm.state == "special" and float(_ult.get("zoom", 0.0)) > 0.0:
		target_fov = lerpf(70.0, 32.0, float(_ult.zoom))   # 활 '별빛 저격': 조준하며 확대
	elif sm.state == "dash":
		target_fov = 90.0
	elif sm.state == "wallrun":
		target_fov = 92.0
	elif sm.state == "slide":
		target_fov = 92.0
	elif sm.state == "climb":
		target_fov = 82.0
	elif sm.state == "grapple":
		target_fov = 94.0
	elif sm.state == "plunge":
		target_fov = 96.0
	elif sm.state == "zip" or _flying:
		target_fov = 90.0
	elif sm.state == "charge":
		target_fov = 78.0 - _charge_level * 6.0
	elif sprinting and horiz > WALK_SPEED:
		target_fov = 78.0 + 6.0 * clampf((horiz - WALK_SPEED) / (SPRINT_SPEED - WALK_SPEED), 0.0, 1.0)
	if skills.haste_active():
		target_fov += 4.0
	if skills.sprint_on:
		target_fov += 5.0
	target_fov += GameSettings.fov - GameSettings.FOV_DEFAULT   # 설정의 시야 넓이
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 8.0, 0, 1))
	# 칼도 걸음에 맞춰 살짝 흔들림
	var tr := Vector3.ZERO
	var trem := _tremble
	if winding and _windup_total > 0.0:
		# 무거운 무기: 힘을 모으는 끝 무렵 손이 부르르 떨린다
		var k := 1.0 - clampf(_attack_timer / _windup_total, 0.0, 1.0)
		trem = maxf(trem, float(FpFeel.val(weapon, "tremble", 0.0)) * smoothstep(0.45, 1.0, k))
	if trem > 0.0:
		var t := Time.get_ticks_msec() * 0.06
		tr = Vector3(sin(t * 1.3), sin(t * 1.9), 0) * trem * 0.006
	_feel_step(delta)
	var sw := _sway * motion
	var st := AnimStyle.get_style(weapon)
	_sway_off = Vector3(-sw.x * 0.35, sw.y * 0.3, 0) + Vector3(0, _land * motion * 0.35 * float(st.land), 0)
	var style := _style_layer(delta, on_floor, sprinting, horiz, st)
	_weapon_root.position = _rest_pos() + Vector3(bob.x * 0.5, -bob.y * 0.6, 0) + tr + _sway_off + style[1] + _feel_pos
	_weapon_root.rotation = Vector3(sw.y * 0.8, sw.x * 1.0, -_tilt * 1.5) + style[0] + _feel_rot
	_keep_off_lens(delta)


## 큰 무기(망치·대검·창 등)를 휘두를 때 머리·날이 카메라 바로 앞을 스치면 화면 앞면(near)에 잘려
## 무기 속이 비어 보이고 팔 안쪽이 튀어나와 보였다. 그런 순간에만 무기 전체를 화면 안쪽으로 살짝 밀어 둔다.
## 보이는 자리만 옮긴다 (공격 판정·방향 읽기는 _weapon_pivot 그대로).
const LENS_KEEP := 0.3        # 카메라에서 이만큼(m)은 떨어져 있게
const LENS_SIDE := 0.3        # 카메라 바로 앞에서 이 범위 안의 점만 본다 (옆으로 빠진 건 안 보여서 괜찮다)
const LENS_MAX_PUSH := 0.45
var _lens_push := 0.0
var _lens_node: Node3D        # 손에 든 무기 모양 (손잡이 기준, 날 +Y)
var _lens_pts := PackedVector3Array()   # 무기 앞쪽(날·머리)의 겉 상자 모서리들 (_lens_node 공간)


## 무기 모양의 겉 상자에서 손잡이에서 먼 쪽(날·망치 머리) 모서리들을 한 번 모아 둔다
func _make_lens_pts() -> void:
	var box := AABB()
	var first := true
	var inv := _lens_node.global_transform.affine_inverse()
	for mi in _lens_node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b: AABB = (inv * m.global_transform) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.end.y <= 0.05:
		return
	for f in [0.45, 0.75, 1.0]:
		var y: float = box.end.y * f
		for x in [box.position.x, box.end.x]:
			for z in [box.position.z, box.end.z]:
				_lens_pts.append(Vector3(x, y, z))


func _keep_off_lens(delta: float) -> void:
	var want := 0.0
	if _lens_node != null and weapon not in ["fists", "bow"] and _weapon_root.visible:
		if _lens_pts.is_empty():
			_make_lens_pts()
		var xf := camera.global_transform.affine_inverse() * _lens_node.global_transform
		for pt in _lens_pts:
			var q: Vector3 = xf * pt
			# 카메라 뒤로 한참 넘어간 점은 안 보인다. 앞쪽은 화면 가운데 가까울수록 (멀면 시야 안 넓이만큼) 본다
			if q.z > 0.15:
				continue
			var ahead := maxf(-q.z, 0.0)
			if absf(q.x) < LENS_SIDE + ahead and absf(q.y) < LENS_SIDE * 0.8 + ahead * 0.8:
				want = maxf(want, LENS_KEEP + q.z)   # q.z 는 앞이 음수
	want = clampf(want, 0.0, LENS_MAX_PUSH)
	# 밀 때는 바로, 돌아올 때는 부드럽게
	_lens_push = want if want > _lens_push else move_toward(_lens_push, want, delta * 2.5)
	if _lens_push > 0.0:
		_weapon_root.position.z -= _lens_push


## 손 반동 용수철을 한 걸음 움직인다 (무기마다 빠르기·멈춤이 다르다: 망치는 묵직하게 출렁, 봉·사슬낫은 오래 떨림)
func _feel_step(delta: float) -> void:
	var sp: Array = FpFeel.val(weapon, "spring", [20.0, 0.5])
	var w := float(sp[0])
	var z := float(sp[1])
	var dt := minf(delta, 1.0 / 30.0)
	_feel_rot_v += (-_feel_rot * w * w - _feel_rot_v * 2.0 * z * w) * dt
	_feel_rot += _feel_rot_v * dt
	_feel_pos_v += (-_feel_pos * w * w - _feel_pos_v * 2.0 * z * w) * dt
	_feel_pos += _feel_pos_v * dt
	_feel_rot = _feel_rot.clamp(Vector3.ONE * -0.6, Vector3.ONE * 0.6)
	_feel_pos = _feel_pos.clamp(Vector3.ONE * -0.15, Vector3.ONE * 0.15)


## 애니풍 몸놀림 (무기마다 AnimStyle 표): 서 있을 때 숨쉬기, 달릴 때 무기를 젖히고 손 흔들기,
## 공중에서 무기 들기, 이중 점프 때 무기 돌리기. 무기 기준점에 더할 [회전(라디안), 위치] 를 돌려준다.
## 공격/막기 자세(_weapon_pivot)는 건드리지 않아서 판정과 방향 읽기는 그대로다.
func _style_layer(delta: float, on_floor: bool, sprinting: bool, horiz: float, st: Dictionary) -> Array:
	var free := sm.state == "free" and not blocking
	var run_goal := 1.0 if (free and on_floor and sprinting and horiz > WALK_SPEED * 0.9) else 0.0
	var air_goal := 1.0 if (free and not on_floor and not _flying) or (_flying and free) else 0.0
	_run_amt = lerpf(_run_amt, run_goal, clampf(delta * (7.0 if run_goal > _run_amt else 11.0), 0, 1))
	_air_amt = lerpf(_air_amt, air_goal, clampf(delta * (6.0 if air_goal > _air_amt else 12.0), 0, 1))
	var still := 1.0 - clampf(horiz / WALK_SPEED, 0.0, 1.0)
	_idle_t += delta
	var idle: Array = st.idle
	var ia := float(idle[0]) * (still if free else 0.0)
	var f := float(idle[1])
	var rot := Vector3.ZERO
	var pos := Vector3(sin(_idle_t * f * 0.5) * ia * 0.6, sin(_idle_t * f) * ia, 0)
	var run: Array = st.fp_run
	var air: Array = st.fp_air
	# 달릴 때 무기가 화면 밖으로 빠지지 않게 아래로 내리는 양은 줄인다 (달려도 무기가 보여야 속도감이 산다)
	var run_rot: Vector3 = run[0]
	var run_pos: Vector3 = run[1]
	rot += Vector3(run_rot.x * 0.6, run_rot.y, run_rot.z) * (PI / 180.0) * _run_amt + air[0] * (PI / 180.0) * _air_amt
	pos += Vector3(run_pos.x, run_pos.y * 0.35, run_pos.z * 0.6) * _run_amt + air[1] * _air_amt
	# 걸음마다 손목이 좌우로 까딱이고, 달리면 발을 디딜 때마다 무기가 툭 내려앉는다
	var moving := (1.0 - still) * (1.0 - _air_amt) * (1.0 if free else 0.0)
	var step := sin(_bob_t * 0.5)
	rot.z += step * lerpf(0.025, 0.07, _run_amt) * moving
	rot.y += step * 0.03 * _run_amt * moving
	rot.x -= absf(cos(_bob_t * 0.5)) * 0.06 * _run_amt * moving
	# 달릴 때 손이 걸음에 맞춰 앞뒤로 (두 손 쓰는 무기는 같이, 쌍단검/맨몸은 번갈아)
	_pump_off = Vector3(0, absf(cos(_bob_t * 0.5)) * 0.4, sin(_bob_t * 0.5)) * float(st.pump) * _run_amt
	pos += _pump_off
	# 가만히 서 있으면 조금 뒤 무기를 한 번 돌려 보인다 (다시 서 있으면 몇 초 뒤 또)
	if free and on_floor and still > 0.97 and _flourish_t < 0.0 and weapon != "bow":
		_still_t += delta
		if _still_t > STILL_SHOW_AFTER:
			_still_t = -(3.0 + fposmod(_idle_t * 7.31, 3.0))   # 전역 난수는 쓰지 않는다 (AI 난수 순서 그대로)
			_flourish_t = 0.0
			_flourish_len = 1.1
	elif _flourish_t < 0.0:
		_still_t = minf(_still_t, 0.0) if _still_t < 0.0 else 0.0
	if _flourish_t >= 0.0:
		_flourish_t += delta / _flourish_len
		var t := clampf(_flourish_t, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - t, 3.0)
		var lift := sin(t * PI)
		match str(st.flourish):
			"twirl":
				rot.z += -TAU * e        # 화면 안에서 한 바퀴 빙글
				pos.y += lift * 0.05
			"flip":
				rot.x += TAU * e         # 손목을 돌려 칼을 앞으로 한 바퀴
				pos.y += lift * 0.06
			"heave":
				rot.x -= lift * 0.7      # 큰 칼을 번쩍 들어올렸다 내린다
				pos.y += lift * 0.1
			_:
				pos.y += lift * 0.07
		if _flourish_t >= 1.0 or not free:
			_flourish_t = -1.0
			_flourish_len = 0.5
	return [rot, pos]


# ---------------- 특수 스킬 ----------------
# 스킬 수치(쿨타임, 기력, 거리)는 scripts/character/character_build.gd 의 SKILLS 표에 있다.
# 쿨타임과 기력 계산은 SkillKit 이 하고, 여기서는 몸을 움직인다.

## E 는 첫 번째 스킬, R 은 두 번째 스킬. 늘 켜져 있는 스킬(벽타기, 이중 점프)이면 아무 일도 없다.
## 스킬 키: 키로 쓰는 스킬을 고른 순서대로 스킬 1·2 키에 놓는다 (자동 스킬은 건너뛴다)
func use_skill_slot(slot: int) -> void:
	var act := build.active_skills()
	if slot < act.size():
		use_skill(act[slot])


func use_skill(skill: String) -> bool:
	if not _can_act() or not CharacterBuild.SKILLS[skill].active:
		return false
	if skill == "grapple" and sm.state == "grapple" and _orbit:
		_orbit_release(true)   # 기둥을 도는 중에 한 번 더 누르면 지금 가는 쪽으로 놓고 날아간다
		return true
	if skill == "grapple" and sm.state == "grapple" and _swing:
		_swing_release(true)   # 그네 타는 중에 한 번 더 누르면 줄을 놓고 날아간다
		return true
	if sm.is_in(["stagger", "grapple", "iron"]):
		return false
	if skill == "sprint" and skills.sprint_on:
		# 질주 모드 끄기: 잠깐 느려진다
		skills.sprint_off_manual()
		combat_event.emit("질주 모드 끔", Color(1.0, 0.8, 0.55))
		_play("sprint_off")
		return true
	if not skills.can_use(skill):
		if skill == "rewind" and skills.cooldown_left(skill) <= 0.0:
			return false
		if skills.cooldown_left(skill) > 0.0:
			combat_event.emit("%s 준비 중 (%.0f초)" % [CharacterBuild.SKILLS[skill].name,
					ceilf(skills.cooldown_left(skill))], Color(0.8, 0.8, 0.8))
		else:
			combat_event.emit("기력 부족", Color(0.9, 0.75, 0.5))
		return false
	match skill:
		"blink":
			skills.use(skill)
			_do_blink()
		"grapple":
			var aim := _grapple_aim()
			if aim.is_empty():
				combat_event.emit("닿는 곳이 없다", Color(0.8, 0.8, 0.8))
				return false
			grapple_aim_point = aim.point   # 온라인 상대 화면에 줄을 그린다 (스킬을 쓰는 순간 보낸다)
			skills.use(skill)
			_cancel_action()
			sm.go("grapple", aim)
		"haste":
			skills.use(skill)
			combat_event.emit("질풍!", Color(0.55, 1.0, 0.7))
			_play("haste")
			camera.fov += 6.0
			_scr_pulse = 0.6
		"iron_guard":
			skills.use(skill)
			_cancel_action()
			sm.go("iron")
		"decoy":
			skills.use(skill)
			_do_decoy()
		"time_slow":
			if _skill_foes(float(CharacterBuild.SKILLS.time_slow.range)).is_empty():
				combat_event.emit("주변에 상대가 없다", Color(0.8, 0.8, 0.8))
				return false
			skills.use(skill)
			_do_time_slow()
		"reflect":
			skills.use(skill)
			_barrier_flash = 1.0
			combat_event.emit("반사 방벽!", Color(0.55, 0.9, 1.0))
			_play("reflect")
			_fp_cast(0.35)
		"rewind":
			_do_rewind()
		"mark":
			var foe := _mark_target()
			if foe == null:
				combat_event.emit("표식을 붙일 상대가 안 보인다", Color(0.8, 0.8, 0.8))
				return false
			skills.use(skill)
			(foe.get("skills") as SkillKit).set_mark(float(CharacterBuild.SKILLS.mark.duration))
			combat_event.emit("표식!", SkillFx.C_MARK)
			var head := foe.global_position + Vector3.UP * 2.1 * _body_scale(foe)
			Fx.sparks(get_parent(), head, Vector3.UP, 18, SkillFx.C_MARK)
			SkillFx.beam(get_parent(), _rope_hand(), head, SkillFx.C_MARK, 0.06, 0.3)
			_play("mark")
			_fp_cast(0.35)
		"swap":
			return _do_swap()
		"barricade":
			var at := SkillWall.spot(self, -transform.basis.z, head.rotation.x)
			if at.is_empty():
				combat_event.emit("벽을 세울 자리가 없다", Color(0.8, 0.8, 0.8))
				return false
			_cancel_action()
			SkillWall.raise(self, at)   # 먼저 세우고 쓴다 (쓰는 순간 온라인 상대에게 자리를 알린다)
			skills.use(skill)
			combat_event.emit("벽 세우기!", SkillWall.COLOR)
			_shake = maxf(_shake, 0.25)
			_fp_cast(0.35)
		"steal":
			return _do_steal()
		"sprint":
			skills.use(skill)
			combat_event.emit("질주 모드!", SkillFx.C_SPRINT)
			_play("sprint_on")
			camera.fov += 7.0
			_shake = maxf(_shake, 0.2)
	return true


# --- 새 스킬: 분신, 시간 감속, 반사 방벽, 되감기, 표식, 질주 모드 (효과 모양은 scripts/combat/skill_fx.gd) ---

var _barrier: MeshInstance3D       # 반사 방벽 (화면 앞)
var _barrier_flash := 0.0
var _iron_shield: MeshInstance3D   # 철벽: 눈앞의 금빛 육각 방패
var _iron_flash := 0.0
var _sprint_fx := 0.0
var rewind_run: RewindRun = null   # 되감는 중
var _rw_weapon: LooseWeapon = null # 되감는 동안 손에서 떨어져 끌려오는 무기
var _rw_spin := 0.0
var _screen: ColorRect             # 1인칭 화면 효과 (skill_screen.gdshader)
var _scr := {"rewind": 0.0, "slow": 0.0, "mark": 0.0, "cloak": 0.0, "sprint": 0.0, "blink": 0.0, "haste": 0.0, "iron": 0.0}
var _scr_pulse := 0.0              # 질풍: 잠깐 가장자리가 번진다
var _slow_cast_pulse := 0.0        # 시간 감속을 걸었다: 잠깐 푸르게
var _was_barrier := false
var _cast_node: Node3D             # 1인칭 스킬 손동작: 왼손이 쥘 자리
var _cast_t := 0.0
var _cast_len := 0.0
var _cast_home: Node3D             # 손동작 전에 왼손이 쥐던 곳 (두 손 무기 자루)
var _cast_kind := ""


func _build_skill_fx() -> void:
	_barrier = SkillFx.make_barrier(camera, Vector3(0, -0.12, -0.95), 1.25)
	_iron_shield = SkillFx.make_barrier(camera, Vector3(0, -0.1, -1.1), 1.05)
	(_iron_shield.material_override as ShaderMaterial).set_shader_parameter("tint", SkillFx.C_IRON)
	_screen = SkillFx.make_screen(self)
	_cast_node = Node3D.new()
	_cast_node.top_level = true
	camera.add_child(_cast_node)
	# 공격하면 분신의 투명이 풀린다
	attack_started.connect(func(_k): skills.break_cloak())
	charge_started.connect(func(): skills.break_cloak())


func _skill_fx_tick(delta: float) -> void:
	_barrier_flash = maxf(_barrier_flash - delta * 4.0, 0.0)
	var bt := float(CharacterBuild.SKILLS.reflect.duration)
	var bar := skills.barrier_up() and not dead
	if bar and not _was_barrier:
		_barrier.scale = Vector3(0.25, 0.25, 1)
		_barrier.create_tween().tween_property(_barrier, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif _was_barrier and not bar:
		Fx.sparks(get_parent(), _barrier.global_position, -camera.global_transform.basis.z, 22, Color(0.55, 0.9, 1.0))
	_was_barrier = bar
	SkillFx.set_barrier(_barrier, bar, skills.barrier_t / bt, _barrier_flash)
	_iron_flash = maxf(_iron_flash - delta * 5.0, 0.0)
	var iron := sm.state == "iron" and not dead
	# 화면 테두리(금빛)가 이미 감싸므로 눈앞 육각 방패는 펼쳐질 때와 막는 순간에만 번쩍인다 (밝은 경기장에서 화면을 덮지 않게)
	var shield := iron and _iron_flash > 0.03
	SkillFx.set_barrier(_iron_shield, shield, 0.0, _iron_flash)
	if shield:
		(_iron_shield.material_override as ShaderMaterial).set_shader_parameter("strength", _iron_flash * 0.5)
	_screen_tick(delta)
	# 질주 모드: 무기가 금빛으로 달아오른다
	var want := 1.0 if skills.sprint_on else 0.0
	if want != _sprint_fx:
		_sprint_fx = move_toward(_sprint_fx, want, delta * 4.0)
		if sm.state != "iron":
			_blade_mat.emission = SkillFx.C_SPRINT
			_blade_mat.emission_energy_multiplier = _sprint_fx * 0.9


## 상대가 이 거리 안에 있나
func _opponent_near(dist: float) -> bool:
	return opponent != null and is_instance_valid(opponent) and opponent.get("dead") != true \
			and opponent.global_position.distance_to(global_position) <= dist


## 스킬이 걸 수 있는 둘레 상대들 (결투사·대련 상대·허수아비: 스킬 상태(SkillKit)가 있는 몸), 가까운 순
func _skill_foes(max_range: float) -> Array:
	var out := []
	for b in UltKit.foes(self, max_range):
		if b.get("skills") is SkillKit:
			out.append(b)
	return out


## 표식을 붙일 상대: 화면 가운데에 가장 가까운 상대 (벽 뒤라도 된다). 조준점에서 MARK_CONE 안이면 되고,
## 가까운 상대는 조금 더 넓게 봐 준다. 없으면 null. (2026-12-07: 예전엔 대결 상대 한 명만 봐서
## 연습장 허수아비·대련 상대, 1대2·1대3 의 다른 상대에겐 걸리지 않았다)
const MARK_CONE := 0.78

func _mark_target() -> Node3D:
	var look := -camera.global_transform.basis.z
	var best: Node3D = null
	var best_s := -INF
	for b in _skill_foes(float(CharacterBuild.SKILLS.mark.range)):
		var to: Vector3 = (b as Node3D).global_position + Vector3.UP * 1.1 * _body_scale(b) - camera.global_position
		var d := look.dot(to.normalized())
		var cone := MARK_CONE - clampf((6.0 - to.length()) * 0.04, 0.0, 0.18)
		if d < cone:
			continue
		var sc := d * 4.0 - to.length() * 0.02
		if sc > best_s:
			best_s = sc
			best = b
	return best


func _can_mark() -> bool:
	return _mark_target() != null


static func _body_scale(b: Node) -> float:
	var v = b.get("size")
	return float(v) if v is float else 1.0


# --- 자리 바꾸기, 스킬 훔치기 ---

var swap_target: Fighter         # 온라인: 바꾸자고 물어본 상대


func _do_swap() -> bool:
	var reach := float(CharacterBuild.SKILLS.swap.range)
	var foe := _mark_target()
	if foe == null or not foe.has_method("swap_to") or foe.global_position.distance_to(global_position) > reach:
		combat_event.emit("바꿀 상대가 안 보인다", Color(0.8, 0.8, 0.8))
		return false
	if not SkillSwap.sees(self, foe):
		combat_event.emit("사이가 막혀 있다", Color(0.8, 0.8, 0.8))
		return false
	swap_target = foe as Fighter
	skills.use("swap")
	_fp_cast(0.3)
	if foe is NetDuelist:
		return true   # 상대 컴퓨터의 답을 기다린다 (NetMatch / TeamMatch → swap_done)
	swap_done(SkillSwap.swap(self, foe))
	return true


## 자리 바꾸기 결과
func swap_done(ok: bool) -> void:
	if ok:
		combat_event.emit("자리 바꾸기!", SkillSwap.COLOR)
	else:
		combat_event.emit("상대가 버텼다!", Color(1.0, 0.7, 0.4))


func can_be_swapped() -> bool:
	return not dead and safe_t <= 0.0 and _iframes <= 0.0 and rewind_run == null and sm.state not in ["special", "iron"]


func swap_to(pos: Vector3, other: Node3D) -> void:
	camera.fov += 16.0
	_scr.blink = 1.0
	_shake = maxf(_shake, 0.3)
	super.swap_to(pos, other)


func _swap_reset() -> void:
	_queued = ""
	_press_owner = ""
	if sm.state not in ["free", "stagger", "block"]:
		sm.go("free")
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.1)
	_flying = false
	_pull_t = 0.0
	vkit.reset_fall()


## 스킬 훔치기로 지금 쓸 수 있는 스킬 (바라본 상대, 없으면 가장 가까운 상대가 마지막에 쓴 것). 없으면 ""
func steal_preview() -> String:
	var foe := _mark_target()
	if foe == null:
		var near := _skill_foes(float(CharacterBuild.SKILLS.steal.range))
		if near.is_empty():
			return ""
		foe = near[0]
	return (foe.get("skills") as SkillKit).stealable()


func _do_steal() -> bool:
	var s := steal_preview()
	if s == "":
		combat_event.emit("상대가 아직 스킬을 안 썼다", Color(0.8, 0.8, 0.8))
		return false
	if s == "sprint" and skills.sprint_on:
		combat_event.emit("이미 질주 중이다", Color(0.8, 0.8, 0.8))
		return false
	skills.loan = s
	skills.loan_first = true
	var ok := use_skill(s)
	skills.loan = ""
	skills.loan_first = false
	if ok:
		combat_event.emit("훔친 스킬: %s!" % CharacterBuild.SKILLS[s].name, SkillFx.C_STEAL)
		_play("steal")
		SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, SkillFx.C_STEAL, 1.4, 0.35)
	return ok


## 분신: 제자리에 가짜 몸을 남기고 투명해진 채 누르는 방향으로 살짝 빠진다
func _do_decoy() -> void:
	_cancel_action()
	if is_instance_valid(decoy):
		decoy._vanish(false)
	decoy = Decoy.spawn(get_parent(), self, global_position, rotation.y, build, weapon)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input == Vector2.ZERO:
		input = Vector2(1.0 if randf() < 0.5 else -1.0, 0.3)
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var hop := float(CharacterBuild.SKILLS.decoy.hop)
	velocity.x = dir.x * hop * 3.0
	velocity.z = dir.z * hop * 3.0
	_iframes = maxf(_iframes, 0.2)
	combat_event.emit("분신!", SkillFx.C_DECOY)
	_play("decoy")
	_fp_cast(0.25)
	camera.fov += 8.0


## 분신을 베었다: 크게 휘청인다 (빈틈)
func decoy_trapped(_t: float) -> void:
	combat_event.emit("분신이었다! 빈틈!", Color(1.0, 0.5, 0.35))
	_shake = maxf(_shake, 0.45)
	_react("parried", Vector3.ZERO)


## 시간 감속: 둘레(range) 의 모든 상대를 느리게 하고, 이 자리에 감속 구역(area)을 남긴다 (TimeField)
func _do_time_slow() -> void:
	var d: Dictionary = CharacterBuild.SKILLS.time_slow
	var n := TimeField.cast(get_parent(), self, global_position, float(d.range), float(d.get("area", 7.0)),
			float(d.duration), float(d.slow), true)
	combat_event.emit("시간 감속!" + ("  %d명" % n if n > 1 else ""), SkillFx.C_SLOW)
	_slow_cast_pulse = 1.0
	Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 30, SkillFx.C_SLOW)
	_play("time_slow")
	_fp_cast(0.45)
	camera.fov -= 6.0


## 되감기: 3초 전 자리로 지나온 길을 거꾸로 1.8초 만에 감아 돌아가고, 그동안 잃은 체력의 절반을 되찾는다.
## 감는 동안(travel 초)은 맞지 않고 조종할 수 없다. 체력도 감는 동안 조금씩 차오른다.
func _do_rewind() -> void:
	var pt := skills.rewind_point()
	if pt.is_empty():
		return
	var d: Dictionary = CharacterBuild.SKILLS.rewind
	_cancel_action()
	if sm.state not in ["free"]:
		sm.go("free")
	# 먼저 감을 길을 정해 두고 스킬을 쓴다 (쓰는 순간 온라인 상대에게 도착 자리를 알린다)
	rewind_run = RewindRun.start(pt, global_position, rotation.y, hp, float(d.heal), float(d.get("travel", 0.7)))
	skills.use("rewind")
	velocity = Vector3.ZERO
	_iframes = maxf(_iframes, rewind_run.time + 0.2)
	_rw_spin = 0.0
	var heal := rewind_run.heal_amount()
	combat_event.emit("되감기!" + ("  체력 +%d" % heal if heal > 0 else ""), SkillFx.C_REWIND)
	_play("rewind")
	camera.fov -= 8.0
	# 무기가 손에서 떨어져 그 자리에 남았다가, 감기는 시간에 끌려 손으로 돌아온다
	_rw_weapon = LooseWeapon.drop(get_parent(), _fp_weapon_nodes(), rewind_run.time,
			-camera.global_basis.z * 0.6)


func _rewind_step(delta: float) -> void:
	_iframes = maxf(_iframes - delta, 0.12)
	skills.tick(delta)
	var done := rewind_run.advance(delta)
	global_position = rewind_run.pos()
	velocity = Vector3.ZERO
	var h := rewind_run.hp()
	if h != hp and not dead:
		hp = mini(h, max_hp)
		hp_changed.emit(hp, max_hp)
	var spd := rewind_run.speed()
	_rw_spin += delta * (4.0 + spd * 10.0)
	# 화면이 살짝 기우뚱하며 흔들린다
	if GameSettings.view_motion:
		_roll = sin(rewind_run.progress() * TAU * 1.5) * deg_to_rad(3.5) * spd / 1.5
	_skill_fx_tick(delta)
	_update_camera(delta, false, false)
	_update_arms(delta)
	if done or dead:
		rewind_run = null
		if is_instance_valid(_rw_weapon):
			_rw_weapon.finish()
		_rw_weapon = null
		skills.clear_history()
		_iframes = maxf(_iframes, 0.2)
		_roll = 0.0
		camera.fov += 14.0
		_scr.blink = 0.7
		Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 26, SkillFx.C_REWIND)
		SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.05, SkillFx.C_REWIND2, 1.8, 0.4)
		_play("rewind_end")


## 1인칭 화면에 보이는 손에 든 무기 노드들 (맨몸은 없음)
func _fp_weapon_nodes() -> Array:
	var out: Array = []
	if weapon == "fists" or _weapon_pivot == null or _blade_tip == null:
		return out
	var n: Node = _blade_tip
	while n != null and n.get_parent() != _weapon_pivot:
		n = n.get_parent()
	if n is Node3D:
		out.append(n)
	if weapon in ["daggers", "shuriken", "fan", "shield"] and _left_pivot != null and _left_pivot.get_child_count() > 0:
		out.append(_left_pivot.get_child(0))
	return out


## 1인칭 화면 효과 값을 부드럽게 바꾼다
func _screen_tick(delta: float) -> void:
	var goal := {
		"rewind": 1.0 if rewind_run != null else 0.0,
		"slow": 1.0 if skills.slowed() and skills.slow_kind == "time" and not dead else 0.0,
		"mark": 1.0 if skills.is_marked() and not dead else 0.0,
		"cloak": 1.0 if skills.cloaked() and not dead else 0.0,
		"sprint": (1.0 if skills.sprint_on and not dead else 0.0) * (0.45 + 0.55 * clampf(Vector2(velocity.x, velocity.z).length() / 8.0, 0.0, 1.0)),
		"haste": (1.0 if skills.haste_active() and not dead else 0.0) * (0.4 + 0.6 * clampf(Vector2(velocity.x, velocity.z).length() / 8.0, 0.0, 1.0)),
		"iron": 1.0 if sm.state == "iron" else 0.0,
	}
	if rewind_run != null:
		var k := rewind_run.progress()
		goal.rewind = minf(k * 6.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, k) * 0.6)
	for k in goal:
		var rate := 9.0 if k in ["rewind", "iron"] else 4.0
		_scr[k] = move_toward(float(_scr[k]), float(goal[k]), delta * rate)
	_scr_pulse = maxf(_scr_pulse - delta * 2.5, 0.0)
	_scr.blink = maxf(float(_scr.blink) - delta * 3.5, 0.0)
	var vals := _scr.duplicate()
	vals.haste = maxf(float(vals.haste), _scr_pulse)
	# 시간 감속을 건 쪽: 잠깐 화면이 푸르게 가라앉았다가 돌아온다 (구역이 펼쳐지는 느낌)
	_slow_cast_pulse = maxf(_slow_cast_pulse - delta * 1.6, 0.0)
	vals.slow = maxf(float(vals.slow), _slow_cast_pulse * 0.55)
	vals.spin = _rw_spin
	SkillFx.set_screen(_screen, vals)
	_cast_tick(delta)


## 1인칭 손동작: 왼손을 앞으로 내밀었다가 돌아온다 (시간 감속, 표식, 반사 방벽, 분신).
## 왼손이 빈 무기와 두 손 무기만 (왼손에 무기를 든 쌍단검·사슬낫·활·맨몸·방패·부채는 손을 놓을 수 없다)
func _fp_cast(t: float) -> void:
	if _fp_arms == null or weapon in ["daggers", "shuriken", "kusarigama", "bow", "fists", "shield", "fan"]:
		return
	emotes.stop_now()
	if _cast_t <= 0.0:
		_cast_home = _fp_arms._targets.l
		_cast_kind = _fp_arms._kinds.l
	_cast_t = t + 0.25
	_cast_len = _cast_t


func _cast_tick(delta: float) -> void:
	if _cast_t <= 0.0 or _fp_arms == null:
		return
	_cast_t -= delta
	var k := 1.0 - _cast_t / _cast_len
	# 0→0.25 내밀기, 끝 0.3 돌아오기
	var e := smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.7, 1.0, k))
	var fwd := camera.global_transform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(80), deg_to_rad(-15), deg_to_rad(20))),
			Vector3(-0.13, -0.13, -0.5))
	if _cast_home != null and is_instance_valid(_cast_home):
		_cast_node.global_transform = _cast_home.global_transform.interpolate_with(fwd, e)
		_fp_arms.set_target("l", _cast_node, "fist" if e > 0.5 else _cast_kind)
	else:
		_cast_node.global_transform = fwd
		_fp_arms.set_target("l", _cast_node if e > 0.15 else null, "fist")
	if _cast_t <= 0.0:
		_fp_arms.set_target("l", _cast_home if is_instance_valid(_cast_home) else null, _cast_kind)


## 하던 공격/모으기를 멈춘다 (스킬로 끊을 때)
func _cancel_action() -> void:
	if sm.is_in(["attack", "charge", "block", "climb", "wallrun"]):
		_queued = ""
		sm.go("free")
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.1)


# --- 점멸 ---

func _do_blink() -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input == Vector2.ZERO:
		input = Vector2(0, -1)   # 방향키가 없으면 앞으로
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	blink_toward(dir)


## dir 방향(수평)으로 순간이동. 벽이 있으면 벽 앞에서 멈춘다.
func blink_toward(dir: Vector3) -> void:
	_cancel_action()
	var dist: float = CharacterBuild.SKILLS.blink.range
	for h in [0.4, 1.0, 1.6]:
		var hit := _cast(global_position + Vector3.UP * h, dir * dist)
		if not hit.is_empty():
			var hp_flat: Vector3 = hit.position - global_position
			hp_flat.y = 0
			dist = minf(dist, hp_flat.length() - 0.55)
	dist = maxf(dist, 0.0)
	var start := global_position + Vector3.UP * 1.0
	global_position += dir * dist
	velocity.x = dir.x * 7.0
	velocity.z = dir.z * 7.0
	velocity.y = maxf(velocity.y, 0.5)
	# 순간이동하는 순간은 맞지 않는다. 아슬하게 피하면 반격 기회도 열린다.
	_iframes = 0.3
	_since_dash = 0.0
	_counter_used = false
	var c := Color(0.6, 0.75, 1.0)
	Fx.sparks(get_parent(), start, -dir, 18, c)
	Fx.sparks(get_parent(), global_position + Vector3.UP * 1.0, dir, 18, c)
	camera.fov += 14.0
	_roll = -signf(input_side(dir)) * deg_to_rad(6.0)
	_scr.blink = 1.0
	SkillFx.beam(get_parent(), start, global_position + Vector3.UP * 1.0, SkillFx.C_BLINK, 0.09, 0.25)
	_play("blink")


## dir 가 내 오른쪽이면 +, 왼쪽이면 -
func input_side(dir: Vector3) -> float:
	return transform.basis.x.dot(dir)


# --- 갈고리 ---

func _build_rope() -> void:
	_rope = GrappleLine.new()
	_rope.name = "GrappleLine"
	add_child(_rope)


## 조준점에 줄을 걸 수 있으면 {"point", "body"}, 아니면 {}
func _grapple_aim(max_range := -1.0) -> Dictionary:
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * (float(CharacterBuild.SKILLS.grapple.range) if max_range <= 0.0 else max_range)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	# 작은 기둥·조형물처럼 가는 것은 조준이 살짝 빗나가도 잡아 준다 (조준선 둘레를 굵게 한 번 더 훑는다)
	var near := _grapple_assist(from, to, hit)
	if not near.is_empty():
		hit = near
	if hit.is_empty():
		return {}
	if hit.collider is Object and (hit.collider as Object).has_meta("no_grapple"):
		return {}   # 떠다니는 돌판처럼 움직이는 곳 (줄이 허공에 남는다)
	var body: Node3D = hit.collider if hit.collider is Duelist else null
	if (hit.position as Vector3).distance_to(from) < 2.5:
		return {}
	return {"point": hit.position, "body": body, "normal": hit.normal, "rid": hit.rid}


## 조준선을 반지름 GRAPPLE_ASSIST 의 공으로 훑어, 조준선이 맞은 곳보다 앞에 있는 가는 물건을 찾는다
const GRAPPLE_ASSIST := 0.45
func _grapple_assist(from: Vector3, to: Vector3, hit: Dictionary) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var end := to if hit.is_empty() else (hit.position as Vector3)
	var sh := SphereShape3D.new()
	sh.radius = GRAPPLE_ASSIST
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = sh
	sq.collision_mask = 1
	sq.exclude = [get_rid()]
	var dir := (end - from).normalized()
	var start := from + dir * 2.0
	sq.transform = Transform3D(Basis.IDENTITY, start)
	sq.motion = end - start
	var frac := space.cast_motion(sq)
	if frac.size() < 2 or frac[1] >= 0.999:
		return {}
	sq.transform = Transform3D(Basis.IDENTITY, start + sq.motion * frac[1])
	sq.motion = Vector3.ZERO
	var info := space.get_rest_info(sq)
	if info.is_empty():
		return {}
	var pt: Vector3 = info.point
	# 바닥이나 넓은 벽을 스친 것은 빼고, 조준선 쪽으로 튀어나온 것만 (조준선이 맞은 곳보다 확실히 앞)
	if not hit.is_empty() and pt.distance_to(from) > (hit.position as Vector3).distance_to(from) - 1.0:
		return {}
	var n: Vector3 = info.normal
	if n.y > 0.7 and hit.is_empty():
		return {}
	return {"position": pt, "normal": n, "rid": info.rid, "collider": instance_from_id(info.collider_id)}


func _grapple_target() -> Vector3:
	if _grap_body and is_instance_valid(_grap_body):
		return _grap_body.global_position + Vector3.UP * 1.0
	return _grap_point


## 갈고리 그네: 머리 위 높은 곳(밑면, 또는 공중에서 벽)에 줄을 걸면 끌려가지 않고 진자처럼 휙 날아간다.
## 2026-12-07 개편(웹스윙): 줄은 진짜 밧줄처럼 '길이만 지킨다' — 중력이 흔들고, 팽팽하면 바깥으로만 못 나가고,
## 느슨하면(걸린 곳 쪽으로 날아갈 때) 그냥 포물선. 줄이 짧아지면 각운동량을 지켜 빨라진다 (스케이트 선수가 팔을 모으듯).
## 줄은 아주 천천히만 저절로 감기고, 점프 키를 누르고 있으면 빨리 감아 올라가고, 앉기 키를 누르고 있으면 줄을 풀어 내려간다.
## 방향키: 앞뒤 = 흔드는 방향으로 힘 보태기(펌프), 옆 = 옆으로 휘기. 스킬 키를 한 번 더 누르면 줄을 놓고 그 빠르기로 날아간다.
const SWING_MIN_UP := 2.2        # 걸린 곳이 이만큼 높아야 그네 (낮으면 예전처럼 끌려간다)
const SWING_STEER := 9.0         # 방향키로 미는 힘 (줄에 수직인 방향으로만)
const SWING_TUG := 0.08          # 걸리는 순간 줄이 이만큼(비율) 확 당겨져 몸이 떠오르며 흔들림이 시작된다
const SWING_TUG_T := 0.3
const SWING_CLEAR := 1.9         # 땅에서 걸 때: 걸린 곳 아래 이만큼(몸 1m + 여유) 띄워 흔들린다
const SWING_REEL := 0.5          # 저절로 감기는 빠르기 (초당 m) — 예전 3+5.5t 에서 크게 줄임
const SWING_REEL_ACCEL := 0.35   # 1초마다 이만큼 더 (오래 매달릴수록 조금씩 걸린 곳으로)
const SWING_REEL_MAX := 1.8
const SWING_REEL_HOLD := 6.5     # 점프 키를 누르고 있으면 감는 빠르기
const SWING_PAY_OUT := 5.0       # 앉기 키를 누르고 있으면 풀리는 빠르기
const SWING_MIN_LEN := 2.2       # 이만큼 짧아지면 걸린 곳 위로 올라서며 놓는다
const SWING_SPIN_MAX := 1.35     # 줄이 짧아질 때 한 번에 빨라지는 한계 (튀지 않게)
const SWING_GRAVITY := 1.7       # 그네 타는 동안 중력을 이만큼 세게 (진짜 진자는 너무 느긋해서 휙 떨어지는 맛이 없다)
const SWING_DRAG := 0.04         # 공기 저항 (초당 비율) — 무한히 흔들리지 않게
const SWING_MAX := 6.5           # 가장 오래 매달려 있는 시간
const SWING_TOP_SPEED := 26.0
var _swing := false
var _swing_len := 0.0
var _swing_len0 := 0.0         # 걸린 순간의 줄 길이
var _swing_tug := 0.0          # 처음 SWING_TUG_T 동안 확 감을 길이
var _swing_slack := 0.0        # 줄이 느슨한 정도 0~1 (줄 그림이 늘어진다)
var _swing_roll := 0.0         # 그네 타는 동안 화면 기울기
## 기둥 돌기: 달리다(빠르기 ORBIT_MIN_SPEED 넘게) 옆에 있는 기둥·벽 옆면에 걸면 끌려가지 않고
## 빠르기를 지킨 채 기둥을 중심으로 휘어 돈다. 반 바퀴쯤(ORBIT_MAX_TURN) 돌면 그 방향으로 놓고 날아간다.
const ORBIT_MIN_SPEED := 5.0
const ORBIT_MIN_SIDE := deg_to_rad(28.0)   # 가는 방향과 줄 방향이 이만큼 벌어져야 (정면이면 예전처럼 끌려간다)
const ORBIT_MAX_TURN := deg_to_rad(240.0)
const ORBIT_MAX_T := 2.5
const ORBIT_GAIN := 4.0                     # 도는 동안 조금씩 빨라진다 (초당)
const ORBIT_TOP := 20.0
const ORBIT_REEL := 1.1                     # 기둥 돌기: 줄이 걸린 순간부터 감긴다 (초당 m)
const ORBIT_REEL_ACCEL := 2.5               # 점점 빨리 감겨 기둥 쪽으로 휘감겨 든다
## 땅·낮은 곳에 걸기: 낮은 곳(허리 아래, 위를 보는 면)에 걸면 달리던 중엔 그 점을 축으로 휘어 돌고,
## 멈춰 있거나 정면이면 땅을 미끄러지듯 끌려가 그 빠르기로 앞으로 튕겨 나간다
const GROUND_MAX_UP := 1.2                  # 걸린 곳이 발보다 이만큼 아래·위 사이면 '낮은 곳'
const GROUND_PULL := 20.0
## 끌려가기: 줄을 감는 빠르기는 처음 GRAPPLE_EASE_FROM 배에서 시작해 초당 GRAPPLE_EASE_RATE 만큼 올라간다.
## 걸린 채로 가장 오래 버티는 시간 GRAPPLE_MAX_T
const GRAPPLE_EASE_FROM := 0.55
const GRAPPLE_EASE_RATE := 1.6
const GRAPPLE_MAX_T := 1.9
const GROUND_FLING := 0.7                   # 끝에 닿을 때 빠르기를 이만큼 남겨 튕겨 나간다
var _ground := false
var _orbit := false
var _orbit_c := Vector3.ZERO     # 기둥 가운데 (걸린 높이)
var _orbit_pr := 0.0             # 기둥 반지름 (어림)
var _orbit_r := 0.0              # 도는 반지름
var _orbit_spd := 0.0
var _orbit_dir := 1.0            # 위에서 봐서 시계 반대(+1) / 시계(-1)
var _orbit_turn := 0.0
var grapple_aim_point := Vector3.ZERO


func _grapple_enter(d: Dictionary) -> void:
	_grap_point = d.point
	_grap_body = d.body
	_hooking = bool(d.get("hook", false))
	if not _hooking:
		_rope.fire(_rope_hand(), _grapple_target(), d.get("normal", Vector3.ZERO) if _grap_body == null else Vector3.ZERO)
	if _hooking:
		_kill_chain()
		_chain_fx = ChainFx.shoot(get_parent(), _chain_from(), _grap_body if _grap_body else _grap_point, 0.1, 3.0, 0.15)
	# 그네: 아래를 보는 면(다리·아치·들보 밑)에 걸었거나, 공중에서 높이 올려다보며(30도 넘게) 벽에 걸었을 때.
	# 땅에서 또는 앞을 보며 벽이나 지붕 위에 걸면 예전처럼 끌려 올라간다 (지붕 오르기)
	var n: Vector3 = d.get("normal", Vector3.UP)
	# 2026-12-07: 공중에선 25도(예전 30도)만 올려다봐도 벽에 걸면 그네, 땅에서도 높이(5m 넘게) 올려다보며(35도) 벽에 걸면 그네.
	# 땅에서 앞을 보며 벽이나 지붕 위에 걸면 예전처럼 끌려 올라간다 (지붕 오르기)
	var up_by := _grap_point.y - global_position.y
	var airborne := not is_on_floor() and _coyote <= 0.0
	_swing = not _hooking and _grap_body == null and up_by > SWING_MIN_UP \
			and (n.y < -0.3 or (n.y < 0.5 and ((airborne and head.rotation.x > deg_to_rad(25.0)) \
					or (up_by > 5.0 and head.rotation.x > deg_to_rad(35.0)))))
	_ground = not _hooking and _grap_body == null and not _swing and n.y > 0.6 \
			and _grap_point.y < global_position.y + GROUND_MAX_UP
	_orbit = not _swing and _orbit_start(d)
	if _swing:
		var to := _grap_point - (global_position + Vector3.UP * 1.0)
		_swing_len = clampf(to.length(), 3.0, float(CharacterBuild.SKILLS.grapple.range))
		_swing_len0 = _swing_len
		# 처음 당김: 땅에서 걸면 흔들리는 가장 낮은 곳이 땅에 끌리지 않을 만큼 줄을 확 감아 몸을 띄우고 (끌려 오르다 휙 흔들림),
		# 공중이면 조금만 (SWING_TUG)
		var tug := _swing_len * SWING_TUG
		if is_on_floor():
			tug = maxf(tug, _swing_len - maxf(_grap_point.y - global_position.y - SWING_CLEAR, SWING_MIN_LEN + 0.8))
		_swing_tug = maxf(tug, 0.0)
		# 줄이 붙는 순간 줄 쪽으로 몸이 쏠리며 발이 땅에서 떨어진다 (나머지는 줄과 중력이 그네를 만든다)
		var flat := Vector3(to.x, 0, to.z).normalized()
		velocity += flat * 4.0 + Vector3.UP * 3.5 if is_on_floor() else flat * 2.0
	if not _hooking:
		SkillFx.ring(get_parent(), _grap_point, SkillFx.C_WEB, 0.8, 0.3, d.get("normal", Vector3.UP))
		Fx.sparks(get_parent(), _grap_point, d.get("normal", Vector3.UP), 10, SkillFx.C_WEB)
	_pose_to(Weapons.fp_pose(weapon, "wallrun"), 0.1)
	_play("grapple")
	_update_rope()


## 기둥 돌기를 시작할 수 있으면 준비하고 true
func _orbit_start(d: Dictionary) -> bool:
	if _hooking or _grap_body != null:
		return false
	var n: Vector3 = d.get("normal", Vector3.UP)
	if absf(n.y) > 0.5 and not _ground:
		return false   # 높은 지붕 위·밑면은 기둥 옆면이 아니다 (낮은 땅은 그 점을 축으로 돈다)
	var v := Vector3(velocity.x, 0, velocity.z)
	var spd := v.length()
	var to := _grap_point - global_position
	to.y = 0.0
	if spd < ORBIT_MIN_SPEED or to.length() < 1.5 or v.angle_to(to) < ORBIT_MIN_SIDE:
		return false
	if _ground:
		# 땅에 박힌 말뚝처럼 걸린 점이 곧 축이다
		_orbit_c = _grap_point
		_orbit_pr = 0.0
		var rad0 := global_position - _orbit_c
		rad0.y = 0.0
		_orbit_r = maxf(rad0.length(), 1.2)
		_orbit_dir = signf(rad0.cross(v).y)
		if _orbit_dir == 0.0:
			_orbit_dir = 1.0
		_orbit_spd = maxf(spd, 8.0)
		_orbit_turn = 0.0
		return true
	# 기둥 가운데 어림: 걸린 면 반대편(4m 안)에서 되쏘아 뒷면을 찾는다. 못 찾으면 넓은 벽이라 걸린 곳을 축으로 돈다
	var nf := Vector3(n.x, 0, n.z).normalized()
	_orbit_c = _grap_point
	_orbit_pr = 0.0
	var back := PhysicsRayQueryParameters3D.create(_grap_point - nf * 4.0, _grap_point - nf * 0.05, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(back)
	if not hit.is_empty() and hit.rid == d.get("rid", hit.rid):
		_orbit_c = (_grap_point + (hit.position as Vector3)) * 0.5
		_orbit_c.y = _grap_point.y
		# 옆으로도 양쪽에서 쏘아 가운데를 맞춘다 (모서리 가까이 걸었을 때)
		var side := Vector3.UP.cross(nf)
		var space := get_world_3d().direct_space_state
		var h1 := space.intersect_ray(PhysicsRayQueryParameters3D.create(_orbit_c + side * 4.0, _orbit_c, 1, [get_rid()]))
		var h2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(_orbit_c - side * 4.0, _orbit_c, 1, [get_rid()]))
		if not h1.is_empty() and not h2.is_empty() and h1.rid == hit.rid and h2.rid == hit.rid:
			_orbit_c = ((h1.position as Vector3) + (h2.position as Vector3)) * 0.5
			_orbit_c.y = _grap_point.y
			_orbit_pr = maxf((h1.position as Vector3).distance_to(h2.position), _grap_point.distance_to(hit.position)) * 0.5
		else:
			_orbit_pr = _grap_point.distance_to(_orbit_c)
	var rad := global_position - _orbit_c
	rad.y = 0.0
	_orbit_r = maxf(rad.length(), _orbit_pr * 1.42 + 0.7)
	_orbit_dir = signf(rad.cross(v).y)
	if _orbit_dir == 0.0:
		_orbit_dir = 1.0
	_orbit_spd = maxf(spd, 8.0)
	_orbit_turn = 0.0
	return true


func _orbit_update(delta: float) -> void:
	var body := global_position
	var rad := body - _orbit_c
	rad.y = 0.0
	var r := rad.length()
	if r < 0.01:
		rad = -transform.basis.z
		r = 1.0
	var out := rad / r
	_orbit_spd = minf(_orbit_spd + ORBIT_GAIN * delta, ORBIT_TOP)
	# 줄은 저절로 감겨 늘 팽팽하다: 다가가는 동안은 가던 대로 가고, 가장 가까워진 뒤부터 줄이 몸을 붙잡아 휘어 돈다
	var reel := ORBIT_REEL + ORBIT_REEL_ACCEL * sm.time
	_orbit_r = maxf(minf(_orbit_r - reel * delta, r), _orbit_pr * 1.42 + (0.7 if not _ground else 1.2))   # 네모 기둥 모서리에 닿지 않게
	# 줄은 밧줄이라 느슨할 땐 가던 대로 곧장 가고, 팽팽해지면 바깥으로 나가는 빠르기만 없애 기둥을 휘어 돈다
	var old := Vector3(velocity.x, 0, velocity.z)
	var v := old.normalized() * _orbit_spd if old.length() > 0.1 else Vector3.UP.cross(out) * _orbit_dir * _orbit_spd
	if r >= _orbit_r - 0.05:
		var o := v.dot(out)
		if o > 0.0:
			v = (v - out * o).normalized() * _orbit_spd
		v -= out * minf((r - _orbit_r) * 8.0, 12.0)
	# 위아래: 걸린 높이 쪽으로 천천히 (땅에 끌리지 않게 살짝 떠 있는다)
	var want_y := clampf((_orbit_c.y - (body.y + 1.0)) * 1.5, -2.0, 3.0) + 0.6
	velocity = Vector3(v.x, move_toward(velocity.y, want_y, 30.0 * delta), v.z)
	# 몸(보는 방향)도 가는 방향이 꺾인 만큼 같이 돈다
	var step := old.signed_angle_to(Vector3(v.x, 0, v.z), Vector3.UP) if old.length() > 0.1 else 0.0
	_orbit_turn += absf(step)
	rotation.y += step
	# 줄은 기둥을 감아 몸 쪽 옆면에 걸린 것처럼 보인다
	_grap_point = _orbit_c + out * _orbit_pr
	if _ground and _can_act() and Input.is_action_just_pressed("jump"):
		_super_jump()   # 땅에 박은 줄: 점프 = 줄을 박차고 높이 튀어 오른다
	elif _orbit_turn > ORBIT_MAX_TURN or sm.time > ORBIT_MAX_T:
		_orbit_release(false)
	elif sm.time > 0.3 and get_real_velocity().length() < 2.0:
		_orbit = false
		sm.go("free")


func _orbit_release(boost: bool) -> void:
	var rad := global_position - _orbit_c
	rad.y = 0.0
	var tg := Vector3.UP.cross(rad.normalized()) * _orbit_dir
	velocity = Vector3(tg.x * _orbit_spd, velocity.y, tg.z * _orbit_spd)
	_orbit = false
	_swing_release(boost)


## 그네를 놓는다: 빠르기는 그대로 (바람 발판처럼 땅에 닿을 때까지 궤적을 따른다)
func _swing_release(boost: bool) -> void:
	if boost:
		# 놓는 순간 가던 방향으로 살짝 더 밀어 준다 (흔들림이 빠를수록 멀리)
		var flat := Vector3(velocity.x, 0, velocity.z)
		if flat.length() > 1.0:
			velocity += flat.normalized() * 2.0
		velocity.y = maxf(velocity.y, 0.0) + 4.5
		_play("jump")
	_flying = Vector2(velocity.x, velocity.z).length() > 6.0
	_fly_grace = 0.25
	_swing = false
	Audio.loop_stop("swing_wind")
	sm.go("free")


func _swing_update(delta: float) -> void:
	var anchor := _grap_point
	velocity.y -= _gravity * SWING_GRAVITY * delta
	velocity *= 1.0 - SWING_DRAG * delta
	var body := global_position + Vector3.UP * 1.0
	var rope := body - anchor
	var dist := maxf(rope.length(), 0.01)
	var n := rope / dist                         # 걸린 곳에서 몸 쪽 (줄 방향)
	# 방향키: 줄에 수직인 방향으로만 민다 (앞뒤 = 흔들기, 옆 = 휘기)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controls_enabled else Vector2.ZERO
	var push := transform.basis * Vector3(input.x, 0, input.y)
	push -= n * push.dot(n)
	velocity += push * SWING_STEER * delta
	# 줄 길이: 처음 잠깐 확 당기고(몸이 떠오르며 흔들림 시작), 그 뒤로는 아주 천천히 감긴다.
	# 점프 키 = 빨리 감아 올라가기, 앉기 키 = 줄 풀기
	var old_len := _swing_len
	var reel := minf(SWING_REEL + SWING_REEL_ACCEL * sm.time, SWING_REEL_MAX)
	if controls_enabled and Input.is_action_pressed("jump"):
		reel = SWING_REEL_HOLD
	elif controls_enabled and Input.is_action_pressed("crouch"):
		reel = -SWING_PAY_OUT
	if sm.time < SWING_TUG_T:
		reel += _swing_tug / SWING_TUG_T
	_swing_len = clampf(_swing_len - reel * delta, SWING_MIN_LEN, float(CharacterBuild.SKILLS.grapple.range))
	# 팽팽한 줄: 바깥으로 나가는 빠르기만 없앤다 (도는 빠르기는 그대로 = 진자)
	var taut := dist >= _swing_len - 0.05
	if taut:
		var out := velocity.dot(n)
		if out > 0.0:
			velocity -= n * out
		# 줄이 짧아지면 각운동량을 지켜 도는 빠르기가 붙는다 (감을수록 휙 빨라진다)
		if _swing_len < old_len:
			var tang := velocity - n * velocity.dot(n)
			velocity += tang * (minf(old_len / _swing_len, SWING_SPIN_MAX) - 1.0)
		# 줄보다 멀면 끌어당긴다: 늘어난 만큼만 안쪽으로 (이미 그보다 빨리 들어오고 있으면 그대로 — 쌓여서 튕겨 나가지 않게)
		if dist > _swing_len:
			var want := -minf((dist - _swing_len) * 20.0, 20.0)
			var vr := velocity.dot(n)
			if vr > want:
				velocity += n * (want - vr)
	_swing_slack = move_toward(_swing_slack, clampf((_swing_len - dist) / maxf(_swing_len * 0.25, 0.5), 0.0, 1.0), delta * 6.0)
	if _rope:
		_rope.slack = _swing_slack
	if velocity.length() > SWING_TOP_SPEED:
		velocity = velocity.normalized() * SWING_TOP_SPEED
	# 흔들릴 때 귀를 스치는 바람: 빠를수록 크게
	if not Audio.is_looping("swing_wind"):
		Audio.loop_start("swing_wind", "swing_wind", self, -30.0)
	Audio.loop_volume("swing_wind", lerpf(-24.0, 0.0, clampf(velocity.length() / SWING_TOP_SPEED, 0.0, 1.0)))
	# 화면은 흔들리는 옆 방향으로 기운다 (_update_camera 가 _swing_roll 을 쓴다)
	var side_v := (global_transform.basis.inverse() * velocity).x
	_swing_roll = -clampf(side_v / 14.0, -1.0, 1.0) * deg_to_rad(9.0)
	var above := body.y > anchor.y - 0.6 and velocity.y > 0.0
	var landed := is_on_floor() and sm.time > 0.35
	if _swing_len <= SWING_MIN_LEN + 0.01 and dist < SWING_MIN_LEN + 0.6:
		# 다 감겼다: 걸린 곳 쪽으로 살짝 튀어 올라 그 위(다리·들보 위)로 올라설 수 있게 놓는다
		var flat := Vector3(anchor.x - body.x, 0, anchor.z - body.z).normalized()
		velocity = Vector3(velocity.x, 0, velocity.z) * 0.6 + flat * 3.0 + Vector3.UP * 6.0
		_swing_release(false)
	elif above or sm.time > SWING_MAX:
		_swing_release(false)   # 걸린 곳 높이를 넘어 휙 올라가면 그대로 놓고 날아간다
	elif landed or (sm.time > 0.3 and get_real_velocity().length() < 1.0):
		_swing = false
		Audio.loop_stop("swing_wind")
		sm.go("free")


func _grapple_update(_delta: float) -> void:
	if _orbit:
		_orbit_update(_delta)
		return
	if _swing:
		_swing_update(_delta)
		return
	if _ground:
		_ground_update(_delta)
		return
	var target := _grapple_target()
	var to := target - (global_position + Vector3.UP * 1.0)
	var dist := to.length()
	var stop := 2.1 if _grap_body else 1.1
	var spd: float = CharacterBuild.SKILLS.grapple.speed
	if _hooking:
		spd = float(Weapons.get_weapon(weapon).hook.speed)
	var stalled := sm.time > 0.25 and get_real_velocity().length() < 2.0
	if dist < stop or sm.time > GRAPPLE_MAX_T or stalled:
		if _grap_body:
			velocity = to.normalized() * 4.0
		else:
			# 끝에 닿으면 살짝 튀어 올라 지붕 모서리 위로 올라설 수 있게
			var flat := Vector3(to.x, 0, to.z).normalized()
			velocity = flat * 4.0 + Vector3.UP * 5.5
		sm.go("free")
		return
	# 줄은 걸린 순간부터 천천히 감기기 시작해 점점 빨라진다
	velocity = to / dist * spd * minf(GRAPPLE_EASE_FROM + sm.time * GRAPPLE_EASE_RATE, 1.0)


## 땅에 건 줄: 땅을 미끄러지듯 걸린 곳으로 끌려가고 (줄이 점점 짧아진다), 닿으면 그 빠르기로 앞으로 튕겨 나간다
func _ground_update(delta: float) -> void:
	var to := _grap_point - global_position
	to.y = 0.0
	var dist := to.length()
	var spd := minf(GROUND_PULL * (0.45 + sm.time * 1.15), GROUND_PULL)   # 처음엔 살살, 점점 세게
	var flat := to / dist if dist > 0.01 else -transform.basis.z
	var passed := Vector3(velocity.x, 0, velocity.z).dot(flat) < -0.5 and sm.time > 0.1
	var stalled := sm.time > 0.3 and get_real_velocity().length() < 2.0
	if _can_act() and Input.is_action_just_pressed("jump"):
		_super_jump()   # 땅에 박은 줄: 점프 = 줄을 박차고 높이 튀어 오른다
		return
	if dist < 1.0 or passed or stalled or sm.time > GRAPPLE_MAX_T:
		var keep := Vector3(velocity.x, 0, velocity.z) * GROUND_FLING
		velocity = keep + Vector3.UP * 4.0
		_flying = keep.length() > 6.0
		_fly_grace = 0.25
		sm.go("free")
		return
	# 바닥을 따라 끌려간다 (턱이 있으면 살짝 뜬다)
	var vy := velocity.y - _gravity * delta
	if is_on_floor():
		vy = maxf(vy, -1.0)
	velocity = Vector3(flat.x * spd, vy, flat.z * spd)


## 갈고리 슈퍼 점프: 땅에 박은 줄을 박차고 높이 튀어 오른다 (달리던 빠르기는 조금 남긴다)
const GRAPPLE_SUPER_JUMP := 11.0
var _super_jump_frame := -1      # 같은 프레임의 보통 점프가 덮어쓰지 않게
func _super_jump() -> void:
	_super_jump_frame = Engine.get_physics_frames()
	var keep := Vector3(velocity.x, 0, velocity.z) * 0.8
	velocity = keep + Vector3.UP * GRAPPLE_SUPER_JUMP
	_flying = keep.length() > 6.0
	_fly_grace = 0.25
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.05, SkillFx.C_WEB, 1.3, 0.35)
	Fx.sparks(get_parent(), global_position + Vector3.UP * 0.1, Vector3.UP, 14, SkillFx.C_WEB)
	_play("jump")
	_orbit = false
	sm.go("free")


func _grapple_exit() -> void:
	_rope.slack = 0.0
	_rope.release()
	_swing = false
	Audio.loop_stop("swing_wind")
	_swing_slack = 0.0
	_orbit = false
	_ground = false
	if _hooking and is_instance_valid(_chain_fx):
		_chain_fx.release()
	_hooking = false
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.15)


func _update_rope() -> void:
	if _rope.is_active():
		_rope.tick(_rope_hand(), _grapple_target())


## 줄이 나가는 손 자리 (화면 오른쪽 아래)
func _rope_hand() -> Vector3:
	return camera.global_transform * Vector3(0.22, -0.22, -0.42)


# --- 철벽 ---

func _iron_enter(_d: Dictionary) -> void:
	_pose_to(Weapons.fp_pose(weapon, "block"), 0.06)
	_blade_mat.emission = Color(1.0, 0.85, 0.4)
	_blade_mat.emission_energy_multiplier = 1.6
	combat_event.emit("철벽!", Color(1.0, 0.85, 0.4))
	_play("iron")
	# 발밑 육각 고리 + 눈앞 금빛 육각 방패가 '쾅' 하고 펼쳐진다
	SkillFx.sigil(get_parent(), global_position, SkillFx.C_IRON, 1.5,
			float(CharacterBuild.SKILLS.iron_guard.duration) + 0.2, 1, self)
	SkillFx.flash_light(get_parent(), global_position + Vector3.UP * 1.2, SkillFx.C_IRON, 2.0, 4.0, 0.3)
	_iron_flash = 1.0
	_iron_shield.scale = Vector3(0.3, 0.3, 1)
	_iron_shield.create_tween().tween_property(_iron_shield, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake = maxf(_shake, 0.2)


func _iron_update(_delta: float) -> void:
	if sm.time >= float(CharacterBuild.SKILLS.iron_guard.duration):
		sm.go("free")


func _iron_exit() -> void:
	_blade_mat.emission = Color(1.0, 0.72, 0.3)
	_blade_mat.emission_energy_multiplier = 0.0
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.15)


# ---------------- 높이: 낙하 찍기, 공중 베기, 난간 매달리기, 짚라인, 밀려 떨어지기 ----------------
# 공통 규칙과 수치는 scripts/combat/vertical_kit.gd, 기술 수치는 MoveSet 의 plunge / air_slash / ledge_slash.

const PLUNGE_MIN_HEIGHT := 1.6   # 이만큼 떠 있어야 낙하 찍기
const PLUNGE_SPEED := 22.0

var _plunge_from := 0.0
var _plunge_landed := false
var _hang := {}
var _hang_cd := 0.0
var _mantle_attack := ""         # 난간에서 올라서자마자 쓸 기술
var _zip: Zipline
var _zip_t := 0.0
var _zip_s := 1                  # 짚라인 방향: +1 = a→b, -1 = b→a
var _zip_cd := 0.0
var _zip_stall := 0.0


## 공중, 난간, 짚라인에서 누른 공격. 처리했으면 true.
func _vertical_attack(kind: String) -> bool:
	if sm.state == "hang":
		_mantle_from_hang("ledge_slash")
		return true
	if sm.state == "zip":
		_zip_release(_zip.dir_s(_zip_s) * Zipline.SPEED * 0.6 if is_instance_valid(_zip) else Vector3.ZERO)
		# 줄에서 손을 놓으며 그대로 아래로 찍거나 벤다
	if is_on_floor() or not sm.is_in(["free", "dash", "wallrun", "climb"]):
		return false
	var h := vkit.height_above_ground(14.0)
	var looking_down := head.rotation.x < deg_to_rad(-18)
	# 벽 차고 베기: 벽을 달리는 중이거나 벽을 막 차고 뛰었을 때 (아래를 보고 높이 있으면 낙하 찍기)
	var off_wall := sm.state == "wallrun" or (_since_walljump < float(MoveSet.RUN.wall_slash_time) and sm.state == "free")
	# 던지는 무기(수리검): Q 는 공중에서도 늘 던진다 (아래에 있는 상대도 노릴 수 있게).
	# 낙하 찍기는 아래를 보고 왼클릭할 때만 나간다
	var thrower: bool = _mv("heavy").has("projectile") or _mv("heavy").get("gust", false)   # 쌍부채의 돌풍도 공중에서 늘 나간다
	if kind == "heavy" and Weapons.get_weapon(weapon).has("hook") and sm.is_in(["free", "dash", "wallrun", "climb"]):
		# 사슬낫: 공중에서 Q 는 조준한 곳에 사슬을 걸고 날아간다 (닿는 곳이 없으면 그냥 사슬 끌어오기)
		if try_chain_hook():
			return true
	if thrower and kind == "heavy":
		if sm.is_in(["free", "dash"]):
			_start_attack("heavy")
		return true
	if off_wall and kind in ["combo", "light"] and not (looking_down and h >= PLUNGE_MIN_HEIGHT):
		_wall_slash()
		return true
	if h >= PLUNGE_MIN_HEIGHT and (looking_down if thrower else (kind == "heavy" or looking_down or h >= 3.2)):
		if stamina < float(_mv("plunge").cost) * 0.5:
			return false
		sm.go("plunge")
		return true
	if kind in ["combo", "light"] and h > 0.6:
		_start_attack("air_slash")
		return sm.state == "attack"
	return false


# --- 낙하 찍기 ---

func _plunge_enter(_d: Dictionary) -> void:
	var data: Dictionary = _mv("plunge")
	_use_stamina(float(data.cost))
	_plunge_from = global_position.y
	_plunge_landed = false
	_queued = ""
	var fwd := -transform.basis.z
	fwd.y = 0
	velocity = fwd.normalized() * 2.5 + Vector3.UP * 2.0
	_pose_to(data.fp.windup, float(data.windup))
	_play("jump")
	attack_started.emit("plunge")


func _plunge_update(delta: float) -> void:
	var data: Dictionary = _mv("plunge")
	if _plunge_landed:
		if sm.time >= float(data.recover) * _atk_mult():
			sm.go("free")
		return
	if sm.time < float(data.windup):
		return
	if sm.time - delta < float(data.windup):
		_pose_to(data.fp.strike, 0.12, Tween.TRANS_CUBIC, Tween.EASE_IN)
		_play("plunge_dive")
	# 내리꽂으며 보는 쪽으로 조금 움직일 수 있다
	var fwd := -transform.basis.z
	fwd.y = 0
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if _can_act() else Vector2.ZERO
	var steer := (transform.basis * Vector3(input.x, 0, input.y)) * 4.5 + fwd.normalized() * 1.5
	velocity.x = lerpf(velocity.x, steer.x, clampf(delta * 6.0, 0, 1))
	velocity.z = lerpf(velocity.z, steer.z, clampf(delta * 6.0, 0, 1))
	velocity.y = -PLUNGE_SPEED
	if is_on_floor() or sm.time > 2.5:
		_plunge_impact()


func _plunge_impact() -> void:
	var data: Dictionary = _mv("plunge")
	var drop := maxf(_plunge_from - global_position.y, 0.0) + 1.0
	var k := clampf((drop - PLUNGE_MIN_HEIGHT) / 6.0, 0.0, 1.0)
	var dmg := int(lerpf(float(data.damage), float(data.damage_max), k))
	_plunge_landed = true
	sm.time = 0.0
	velocity = Vector3.ZERO
	_shake = 0.6 + k * 0.5
	_kick.x -= deg_to_rad(5.0 + k * 4.0)
	_play("plunge_impact")
	var feet := global_position + Vector3.UP * 0.1
	Fx.impact(get_parent(), feet, Vector3.UP, Color(0.82, 0.74, 0.6), 26)
	Fx.sparks(get_parent(), feet, Vector3.UP, 20, Color(1.0, 0.8, 0.45))
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = float(data.reach)
	q.shape = sph
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.7)
	q.collision_mask = 2
	q.exclude = [get_rid()]
	var landed := false
	for r in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var body: Object = r.collider
		if body == null or not body.has_method("take_hit") or is_ally(body):
			continue
		var to_t: Vector3 = (body as Node3D).global_position - global_position
		to_t.y = 0
		var dir := to_t.normalized() if to_t.length() > 0.05 else -transform.basis.z
		var info := {"move": "plunge", "react": data.react, "guard": data.guard, "dir": data.get("dir", "high"),
				"damage": int(round(dmg * build.damage_mult() * vkit.damage_mult())), "pressure": build.guard_pressure(),
				"power": vkit.powered(), "knockdown": true}
		var result = body.take_hit(info, dir, self)
		if result in ["hit", "guard_broken"] and body is Duelist:
			landed = true
	if landed:
		combat_event.emit("낙하 찍기!", Color(1.0, 0.75, 0.3))
		_on_hit_landed(true)
	vkit.reset_fall()


func _plunge_exit() -> void:
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.2)


# --- 난간 매달리기 ---

## 공중에서: 손이 닿는 짚라인을 잡거나, 눈앞 난간을 잡는다
func _try_hang_or_zip(input: Vector2) -> bool:
	if not _can_act():
		return false
	if _flying:
		return false   # 바람 발판으로 날아가는 중에는 줄이나 난간을 잡지 않는다
	if arena and _zip_cd <= 0.0 and sm.is_in(["free", "wallrun", "climb"]):
		# 중간: 손이 닿으면 저절로 잡고, 바라보는 방향으로 이어 간다
		var z := arena.zipline_near(global_position, -head.global_transform.basis.z)
		if not z.is_empty():
			sm.go("zip", {"z": z[0], "t": z[1], "s": z[2]})
			return true
	if _hang_cd > 0.0 or velocity.y > 0.5 or input.y > 0.3:
		return false
	if not (sm.state == "free" or (sm.state == "stagger" and sm.time > 0.25)):
		return false
	var ledge := vkit.find_ledge(-transform.basis.z)
	if ledge.is_empty():
		return false
	sm.go("hang", ledge)
	return true


func _hang_enter(d: Dictionary) -> void:
	_hang = d
	_mantle_attack = ""
	var n: Vector3 = d.n
	var p: Vector3 = d.point
	global_position = Vector3(p.x, float(d.y) - 1.55, p.z) + n * 0.42
	velocity = Vector3.ZERO
	vkit.reset_fall()
	_pose_to(Weapons.fp_pose(weapon, "hang"), 0.1)
	_play("hang")
	combat_event.emit("매달림  Space 올라서기 · 클릭 뛰어올라 베기", Color(0.95, 0.92, 0.75))


func _hang_update(delta: float) -> void:
	velocity = Vector3.ZERO
	_use_stamina(VerticalKit.HANG_COST * delta)
	if not _can_act():
		return
	if Input.is_action_just_pressed("jump"):
		_mantle_from_hang("")
		return
	if Input.is_action_pressed("move_back") or stamina <= 0.0 or sm.time > VerticalKit.HANG_MAX:
		_drop_from_hang()


func _hang_exit() -> void:
	if sm.state != "climb":
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.15)


func _drop_from_hang() -> void:
	_hang_cd = VerticalKit.HANG_COOLDOWN
	velocity = (_hang.n as Vector3) * 1.5
	sm.go("free")


## 난간을 짚고 올라선다. attack 을 주면 올라서자마자 그 기술을 쓴다 (난간 반격).
func _mantle_from_hang(attack: String) -> void:
	var ledge_y: float = _hang.y
	_wall_n = _hang.n
	sm.go("climb")
	_ledge_y = ledge_y
	_mantle_attack = attack
	if attack != "":
		_pose_to(_mv(attack).fp.windup, 0.15)
		combat_event.emit("난간 반격!", Color(1.0, 0.75, 0.35))


func is_hanging() -> bool:
	return sm.state == "hang"


## 매달려 있을 때 맞으면 막지 못하고 손을 놓친다
func _hit_while_hanging(info: Dictionary, attacker: Node3D) -> String:
	var to_a := attacker.global_position - global_position
	to_a.y = 0
	_take_damage(int(info.damage), to_a)
	combat_event.emit("난간에서 떨어졌다!", Color(1.0, 0.5, 0.35))
	_hang_cd = 1.0
	var out: Vector3 = _hang.n
	sm.go("free")
	velocity = out * 2.5 + Vector3.DOWN
	vkit.knock()
	if not dead:
		_react("flinch", Vector3.ZERO)
	return "hit"


# --- 짚라인 ---

## 짚라인 끝 아래에 서서 잡기 키(F): 줄에 매달려 반대쪽 끝으로 간다. 탔으면 true
func try_zip_end() -> bool:
	if arena == null or not _can_act() or _zip_cd > 0.0 or _flying:
		return false
	if not sm.is_in(["free", "dash", "climb", "wallrun"]):
		return false
	var z := zip_end_here()
	if z.is_empty():
		return false
	sm.go("zip", {"z": z[0], "t": z[1], "s": z[2]})
	return true


## 지금 선 자리가 짚라인 끝이면 [줄, 위치, 방향] (화면 안내에도 씀)
func zip_end_here() -> Array:
	if arena == null or sm.state == "zip":
		return []
	return arena.zipline_end(global_position)


func _zip_enter(d: Dictionary) -> void:
	_zip = d.z
	_zip_t = d.t
	_zip_s = d.get("s", 1)
	_zip_stall = 0.0
	_zip.rider_count += 1
	_pose_to(Weapons.fp_pose(weapon, "zip"), 0.12)
	_play("zip_attach")
	Audio.loop_start("zip_player", "zip_loop", self)


func _zip_update(delta: float) -> void:
	if not is_instance_valid(_zip) or not _zip.alive:
		_zip_release(Vector3.ZERO)
		return
	# 끝에서 F 로 막 잡았으면 먼저 줄 밑으로 붙는다 (한 번에 순간 이동하지 않게)
	var to_line := _zip.feet_at(_zip_t) - global_position
	if to_line.length() > 0.5 and sm.time < 0.4:
		velocity = to_line.limit_length(18.0)
		return
	_zip_t += _zip.step(_zip_s, delta)
	if _zip.at_end(_zip_t, _zip_s):
		_zip_release(_zip.dir_s(_zip_s) * 5.0 + Vector3.UP * 2.5)
		return
	var target := _zip.feet_at(_zip_t)
	velocity = (target - global_position) / maxf(delta, 0.001)
	# 무언가에 막히면 놓는다
	if sm.time > 0.3 and get_real_velocity().length() < 2.0:
		_zip_stall += delta
		if _zip_stall > 0.2:
			_zip_release(Vector3.ZERO)
			return
	if not _can_act():
		return
	if Input.is_action_just_pressed("jump"):
		_zip_release(_zip.dir_s(_zip_s) * Zipline.SPEED * 0.7 + Vector3.UP * 4.5)
	elif Input.is_action_pressed("move_back") and sm.time > 0.25:
		_zip_release(_zip.dir_s(_zip_s) * Zipline.SPEED * 0.5)


func _zip_release(v: Vector3) -> void:
	velocity = v
	_zip_cd = 0.6
	vkit.reset_fall()
	if sm.state == "zip":
		sm.go("free")


func _zip_exit() -> void:
	Audio.loop_stop("zip_player")
	_play("zip_release")
	if is_instance_valid(_zip):
		_zip.rider_count -= 1
	_pose_to(Weapons.fp_pose(weapon, "rest"), 0.15)


# --- 밀려 떨어지기, 낭떠러지 ---

## 강한 공격이나 던지기로 날려 보낸다
func apply_knockback(vec: Vector3) -> void:
	velocity.x = vec.x
	velocity.z = vec.z
	velocity.y = maxf(velocity.y, vec.y)
	vkit.knock()


## 맞은 결과에 따라 날려 보내기와 넘어짐을 붙인다 (_resolve_attack 은 그대로 두고 바깥에서)
func _after_received(result: String, info: Dictionary, attacker: Node3D) -> void:
	if dead or not (result in ["hit", "guard_broken"]):
		return
	if float(info.get("pull", 0.0)) > 0.0:
		start_pull(attacker, float(info.pull))
		return   # 끌려가는 동안은 밀려나지 않는다
	vkit.knock(VerticalKit.FLINCH_KNOCK_TIME)
	var l := VerticalKit.launch_for(info)
	if l != Vector2.ZERO:
		var away := global_position - attacker.global_position
		away.y = 0
		away = away.normalized() if away.length() > 0.05 else transform.basis.z
		apply_knockback(away * l.x + Vector3.UP * l.y)
	if info.get("knockdown", false):
		_react("knockdown", Vector3.ZERO)


func _vertical_tick(delta: float) -> void:
	_hang_cd = maxf(_hang_cd - delta, 0.0)
	_zip_cd = maxf(_zip_cd - delta, 0.0)
	var f := vkit.tick(delta, is_on_floor())
	if f == -1:
		_fall_into_void()


func _fall_into_void() -> void:
	if sm.state != "free":
		sm.go("free")
	global_position = arena.safe_spawn(self) if arena else Vector3(0, 0.1, 0)
	velocity = Vector3.ZERO
	vkit.reset_fall()
	_iframes = 1.0
	_shake = 0.6
	_play("fall_void")
	# 연습장에서는 다시 서기만 한다. 대결 중이면 큰 피해.
	if arena and arena.director.running and not dead:
		var dmg := int(ceilf(max_hp * VerticalKit.VOID_DAMAGE))
		combat_event.emit("낭떠러지! -%d" % dmg, Color(1.0, 0.35, 0.3))
		_take_damage(dmg, Vector3.ZERO)
	else:
		combat_event.emit("낭떠러지!", Color(1.0, 0.35, 0.3))


func on_pickup(kind: String) -> void:
	_play("pickup_get")
	if kind == "power":
		_blade_mat.emission = Color(1.0, 0.55, 0.2)


# ---------------- 필살기 (기본 R) ----------------
# 무기마다 하나. 게이지(gauge)가 다 차야 쓸 수 있다. 수치는 scripts/combat/weapons.gd 의 special.
# 게이지는 때리고, 맞고, 막고, 튕겨내고, 아슬하게 피할 때 찬다.
#   무기마다 효과(effect)가 다르다 → 아래 '무기별 필살기 (2026-12 개편)' 와 UltKit.
#   whirl/quake/shadow/rush/flurry/storm/yank/volley 는 옛 필살기 (지금 무기 표에서는 안 쓰지만 효과로 남겨 둠)

var _sp := {}
var _sp_phase := ""
var _sp_hits := 0
var _sp_query := PhysicsShapeQueryParameters3D.new()


func add_gauge(amount: float) -> void:
	if amount <= 0.0 or dead or sm.state == "special":
		return
	var before := gauge
	gauge = minf(gauge + PartyRules.gauge(amount), Weapons.GAUGE_MAX)
	if gauge != before:
		gauge_changed.emit(gauge, Weapons.GAUGE_MAX)
		if before < Weapons.GAUGE_MAX and gauge >= Weapons.GAUGE_MAX:
			_play("special_ready")


func special_ready() -> bool:
	return gauge >= Weapons.GAUGE_MAX


func try_special() -> void:
	if _can_act() and is_instance_valid(_ult_orbit) and not _ult_orbit.fired:
		_orbit_fire()   # 수리검 '칼날 궤도': 다시 누르면 날린다
		return
	if not _can_act() or sm.state == "special":
		return
	if not special_ready():
		combat_event.emit("필살기 게이지가 아직 덜 찼다", Color(0.8, 0.8, 0.8))
		return
	if not sm.is_in(["free", "block", "dash", "attack", "charge"]):
		return
	gauge = 0.0
	gauge_changed.emit(gauge, Weapons.GAUGE_MAX)
	_press_owner = ""
	_queued = ""
	sm.go("special")


func is_special() -> bool:
	return sm.state == "special"


func _special_enter(_d: Dictionary) -> void:
	_sp = _mv("special")
	_move = "special"
	_sp_phase = "windup"
	_attack_timer = float(_sp.windup)
	_sp_hits = 0
	_already_hit.clear()
	_blade_mat.emission = Color(1.0, 0.82, 0.25)
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	_tween_pose(_weapon_tween, _sp.fp.windup, float(_sp.windup), Tween.TRANS_BACK)
	_play("special_windup")
	combat_event.emit(str(_sp.name) + "!", Color(1.0, 0.82, 0.3))
	_shake = 0.25
	if _sp.effect == "quake":
		velocity.y = 5.5    # 뛰어오른다
		velocity.x *= 0.3
		velocity.z *= 0.3
	_ult_enter()
	attack_started.emit("special")


func _special_exit() -> void:
	_ult_cleanup()
	_sp_phase = ""
	_move = ""
	_blade_mat.emission = Color(1.0, 0.72, 0.3)
	_blade_mat.emission_energy_multiplier = 0.0


func _special_update(delta: float) -> void:
	_attack_timer -= delta
	var fwd := -transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	match _sp_phase:
		"windup":
			var k := 1.0 - clampf(_attack_timer / maxf(float(_sp.windup), 0.01), 0.0, 1.0)
			_blade_mat.emission_energy_multiplier = 0.6 + k * 3.0
			_tremble = k * 0.6
			if str(_sp.effect) in HOLD_ULTS:
				_ult_hold_update(delta)
			elif _attack_timer <= 0.0:
				_special_active(fwd)
		"active":
			match _sp.effect:
				"whirl":
					_special_sweep(float(_sp.reach), -1.0)
					_roll = deg_to_rad(9.0)
				"flurry", "storm":
					_special_multi()
				"rush", "takedown":
					velocity.x = fwd.x * float(_sp.rush_speed)
					velocity.z = fwd.z * float(_sp.rush_speed)
					if _special_sweep(float(_sp.reach), 0.35) > 0:
						velocity.x *= 0.2
						velocity.z *= 0.2
						_attack_timer = 0.0
				"volley":
					_special_multi()
				"yank":
					_yank_update(delta)
				"vow", "colossus", "dance", "javelin", "spinwall", "orbit", "meteor", "vortex", "snipe", "leap", "gundance", "bulwark", "reap", "tempest":
					_ult_update(delta, fwd)
				"shadow":
					# 두 번째 찌르기
					if _sp_hits == 1 and _attack_timer <= float(_sp.active) * 0.45:
						_sp_hits = 2
						_already_hit.clear()
						_special_sweep(float(_sp.reach) + 0.6, 0.0)
						_play(_wsnd("swing"), 1.2)
			if _attack_timer <= 0.0:
				_sp_phase = "recover"
				_attack_timer = float(_sp.recover)
				if _sp.effect == "yank" and _yank_body == null:
					# 사슬이 빗나갔다: 감아 들이는 동안 한참 빈틈
					_attack_timer = float(_sp.miss_recover)
					combat_event.emit("사슬을 감아 들인다… 빈틈!", Color(1.0, 0.55, 0.4))
				if _sp.effect == "meteor" and str(_ult.get("stage", "")) == "miss":
					_attack_timer = float(_sp.miss_recover)
				_tremble = 0.0
				_tween_back(float(_sp.recover))
		"recover":
			_blade_mat.emission_energy_multiplier = move_toward(_blade_mat.emission_energy_multiplier, 0.0, delta * 8.0)
			if _attack_timer <= 0.0:
				sm.go("free")


func _special_active(fwd: Vector3) -> void:
	_sp_phase = "active"
	_attack_timer = float(_sp.active)
	_tremble = 0.0
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	_tween_pose(_weapon_tween, _sp.fp.strike, float(_sp.active) * 0.8, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	_play("sp_" + str(_sp.effect))
	match _sp.effect:
		"whirl":
			velocity += fwd * float(_sp.lunge)
			_special_sweep(float(_sp.reach), -1.0)
			Fx.sparks(get_parent(), global_position + Vector3.UP * 1.0, fwd, 30, Color(1.0, 0.85, 0.4))
		"quake":
			velocity.y = minf(velocity.y, -10.0)   # 내리꽂는다
			velocity += fwd * float(_sp.lunge)
			_shake = 1.1
			var ground := global_position + fwd * 1.6
			for i in 10:
				var a := TAU * float(i) / 10.0
				Fx.sparks(get_parent(), ground + Vector3(cos(a), 0.1, sin(a)) * 1.4, Vector3(cos(a), 0.6, sin(a)), 8, Color(1.0, 0.75, 0.35))
			_special_sweep(float(_sp.reach), 0.0)
		"shadow":
			var t := _special_target(float(_sp.jump))
			Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 18, Color(0.5, 0.35, 0.9))
			if t != null:
				_teleport_behind(t)
			else:
				blink_toward(fwd)
			_iframes = maxf(_iframes, 0.25)
			Fx.sparks(get_parent(), global_position + Vector3.UP, Vector3.UP, 18, Color(0.5, 0.35, 0.9))
			_sp_hits = 1
			_special_sweep(float(_sp.reach) + 0.6, 0.0)
		"rush", "takedown":
			camera.fov += 8.0
		"flurry":
			velocity += fwd * float(_sp.lunge)
			_sp_hits = 0
			_special_multi()
		"storm", "volley":
			_sp_hits = 0
			_special_multi()
		"yank":
			_yank_start()
		"bolt":
			_cast_bolt(fwd)
		"vow", "colossus", "dance", "javelin", "spinwall", "orbit", "meteor", "vortex", "snipe", "leap", "gundance", "bulwark", "reap", "tempest":
			_ult_begin(fwd)


## 마법 지팡이 필살기: 가까운 상대 발밑에 낙뢰 고리 (없으면 앞쪽 땅에)
func _cast_bolt(fwd: Vector3) -> void:
	var t := _special_target(float(_sp.reach))
	var spot := global_position + fwd * 6.0
	if t != null:
		spot = t.global_position
	MagicFx.bolt(get_parent(), self, spot, t, _sp_info(float(_sp.damage), {"knockdown": bool(_sp.get("knockdown", false))}),
			float(_sp.delay), float(_sp.radius), float(_sp.get("track", 0.3)))
	Fx.sparks(get_parent(), _blade_tip.global_position, Vector3.UP, 24, build.accent().lightened(0.4))
	_shake = maxf(_shake, 0.3)


# ---------------- 무기별 필살기 (2026-12 개편) ----------------
# vow 맹세의 반격(한손검) · colossus 거인의 칼(대검) · dance 그림자 연무(쌍단검) · javelin 비상 투창(창)
# spinwall 회전 방벽(봉) · orbit 칼날 궤도(수리검) · meteor 백열 연권(맨몸) · vortex 사슬 소용돌이(사슬낫)
# snipe 별빛 저격(활) · leap 천둥 낙하(망치) · gundance 총잡이의 춤(권총)
# bulwark 성벽 돌격(방패와 한손검) · reap 영혼 수확(대낫) · tempest 폭풍의 눈(쌍부채): WeaponKit. 공용 효과는 UltKit.

const HOLD_ULTS := ["colossus", "snipe"]   # 누르고 있는 동안 모으는 필살기

## 온라인: 누르던 필살기를 놓았다, 수리검을 날렸다 (NetMatch 가 상대에게 보낸다)
signal ult_event(kind: String)

var _ult := {}
var _ult_drive := false          # 필살기가 몸 움직임을 직접 정한다 (걷기 힘을 섞지 않는다)
var _ult_orbit: UltKit.Orbit
var _ult_blade: GiantFx.Blade    # 거인의 칼 빛 칼날
var _ult_disc: UltFx.Wheel    # 회전 방벽 원판
var _ult_wall: UltFx.Wall          # 성벽 돌격 빛 방패
var _ult_charge: UltFx.Charge    # 활에 모이는 빛


func _ult_info(dmg: float, extra := {}) -> Dictionary:
	var info := _sp_info(dmg, extra)
	info.knockdown = bool(extra.get("knockdown", _sp.get("knockdown", false)))
	return info


## UltKit 이 때린 뒤 부른다: 맞은 느낌
func _ult_landed(r: String, body: Node3D, info: Dictionary) -> void:
	if UltKit.landed(r) and is_instance_valid(body):
		UltKit.impact_fx(self, body, info, str(_sp.get("effect", "")))
		if str(info.get("react", "")) == "stagger":
			_on_hit_landed(true)
		else:
			_shake = maxf(_shake, 0.2)


func _ult_fwd() -> Vector3:
	var f := -transform.basis.z
	f.y = 0
	return f.normalized()


## 조준점 가까이 있는 상대 (화면 가운데에서 cone 안)
func _ult_aimed(max_range: float, cone := 0.8) -> Node3D:
	var look := -camera.global_transform.basis.z
	var best: Node3D = null
	var best_dot := cone
	for b in UltKit.foes(self, max_range):
		var to: Vector3 = (b as Node3D).global_position + Vector3.UP * 1.1 - camera.global_position
		var d := look.dot(to.normalized())
		if d > best_dot:
			best = b
			best_dot = d
	return best


## 준비 시작 (_special_enter 끝에서)
func _ult_enter() -> void:
	_ult = {}
	_ult_drive = false
	UltKit.cast_fx(self, str(_sp.effect))
	camera.fov += 5.0
	match str(_sp.effect):
		"colossus":
			UltFx.use(self)
			_ult_blade = GiantFx.blade(_blade_tip, self)
		"snipe":
			_ult.zoom = 0.0
			UltFx.use(self)
			_ult_charge = UltFx.charge(_blade_tip, "snipe", float(_sp.hold_max))
	if str(_sp.effect) in HOLD_ULTS:
		_attack_timer = 99.0   # 상대 화면은 놓을 때까지 기다린다 (ult_event "release")


## 모으는 필살기의 준비: 놓거나 다 모으면 쏜다
func _ult_hold_update(delta: float) -> void:
	var t := sm.time
	var hold_max := float(_sp.hold_max)
	var k := clampf((t - float(_sp.windup)) / maxf(hold_max - float(_sp.windup), 0.01), 0.0, 1.0)
	_ult.k = k
	var held := _can_act() and Input.is_action_pressed("special")
	match str(_sp.effect):
		"colossus":
			var lv := int(floor(k * 3.0 + 0.001))
			if lv > int(_ult.get("lv", 0)):
				_ult.lv = lv
				_play("charge_ready" if lv >= 3 else _wsnd("swing"), 1.0 + lv * 0.1, -2.0)
				_shake = maxf(_shake, 0.15 * lv)
			if is_instance_valid(_ult_blade):
				var len := 0.6 + 2.2 * k
				_ult_blade.scale = _ult_blade.scale.lerp(Vector3(1.0 + k, len, 1.0), clampf(delta * 14.0, 0.0, 1.0))
			_blade_mat.emission_energy_multiplier = 1.0 + k * 4.0
			_tremble = 0.2 + k * 0.6
		"snipe":
			_ult.zoom = k
			_tremble = 0.0
	if t >= float(_sp.windup) and (not held or t >= hold_max):
		ult_event.emit("release")
		_special_active(_ult_fwd())


## 휘두르는 순간 (_special_active 에서)
func _ult_begin(fwd: Vector3) -> void:
	match str(_sp.effect):
		"vow":
			_ult.stance = true
			UltFx.use(self)
			_blade_mat.emission = UltKit.color_of("vow")
			_blade_mat.emission_energy_multiplier = 3.0
			UltFx.vow_stance(get_parent(), global_position)
			combat_event.emit("받아칠 준비…", UltKit.C_VOW)
		"colossus":
			var k := float(_ult.get("k", 0.0))
			var length := lerpf(float(_sp.len_min), float(_sp.len_max), k)
			var big := k >= 0.66
			var info := _ult_info(lerpf(float(_sp.damage), float(_sp.damage_max), k),
					{"guard": "unblockable" if big else "break", "knockdown": big, "push": 6.0 + 6.0 * k})
			for b in UltKit.in_band(self, global_position, fwd, length, 1.3 + 0.5 * k):
				UltKit.strike(self, b, info)
			UltFx.use(self)
			GiantFx.release(self, global_position + fwd * 0.6, fwd, length, k)
			velocity += fwd * float(_sp.lunge)
			_shake = 0.6 + k * 0.7
			_kick.x += deg_to_rad(-5.0 - 4.0 * k)
			_play("slam", 0.9 - k * 0.1)
			if is_instance_valid(_ult_blade):
				_ult_blade.release()
		"dance":
			_ult.i = 0
			_ult.next = 0.0
			_ult.targets = UltKit.foes(self, float(_sp.jump))
			_iframes = maxf(_iframes, float(_sp.active) + 0.15)
			_ult_drive = true
			if (_ult.targets as Array).is_empty():
				blink_toward(fwd)
				_special_sweep(2.4, 0.2)
				_attack_timer = 0.0
		"javelin":
			var dir := -camera.global_transform.basis.z
			var from := camera.global_position + dir * 0.6 + transform.basis.x * 0.2
			UltKit.javelin(self, from, dir, _ult_info(float(_sp.damage)), true, float(_sp.throw_dist))
			_weapon_root.visible = false
			_play(_wsnd("swing_heavy"), 0.8)
			_kick.x += deg_to_rad(-3.0)
			_ult.flying = false
		"spinwall":
			_ult.tick = 0.0
			_ult_drive = true
			UltFx.use(self)
			_ult_disc = UltFx.wheel(camera, 0.55, true)
			_ult_disc.position = Vector3(0, -0.12, -0.75)
			_kill_weapon_tween()
		"orbit":
			if is_instance_valid(_ult_orbit):
				_ult_orbit.queue_free()
			_ult_orbit = UltKit.orbit(self, _ult_info(float(_sp.tick_damage), {"guard": "normal", "react": "flinch", "push": 1.0, "lift": 1.0}),
					_ult_info(float(_sp.shot_damage), {"projectile": false}), true, float(_sp.life))
			combat_event.emit("다시 누르면 날린다", UltKit.C_BLADE)
		"meteor":
			_ult.stage = "rush"
			_ult_drive = true
			UltFx.use(self)
			UltFx.meteor_rush(get_parent(), global_position, fwd, float(_sp.rush_speed), float(_sp.rush_time))
			camera.fov += 8.0
		"vortex":
			var tick := _ult_info(float(_sp.tick_damage), {"guard": "unblockable", "react": "flinch", "push": -float(_sp.pull_speed), "lift": 1.2, "knockdown": false})
			var final := _ult_info(float(_sp.damage))
			UltKit.vortex(self, tick, final, true, float(_sp.life))
		"snipe":
			var k := float(_ult.get("k", 0.0))
			var dir := -camera.global_transform.basis.z
			var from := camera.global_position + dir * 0.5
			var to := from + dir * float(_sp.range)
			var info := _ult_info(lerpf(float(_sp.damage), float(_sp.damage_max), k), {"knockdown": k >= 0.8, "push": 4.0 + 6.0 * k})
			for b in UltKit.foes(self, float(_sp.range)):
				if UltKit.body_line_dist(b, from, to) < 0.55:
					UltKit.strike(self, b, info, dir)
			var wall := UltKit.wall_hit(self, from, to)
			var beam_from := _blade_tip.global_position
			UltFx.use(self)
			UltFx.snipe(self, beam_from, to, wall, k)
			_bow_nock_t = 0.12
			_kick.x += deg_to_rad(-3.0 - 4.0 * k)
			_shake = 0.3 + 0.4 * k
			_play("arrow_release", 0.8)
			_play("bolt_strike", 1.4, -6.0)
		"leap":
			var spot := global_position + fwd * 8.0
			var t := _ult_aimed(float(_sp.leap_range), 0.85)
			if t != null:
				spot = t.global_position
			else:
				var look := -camera.global_transform.basis.z
				var hit := UltKit.wall_hit(self, camera.global_position, camera.global_position + look * float(_sp.leap_range))
				if not hit.is_empty():
					spot = hit.position + hit.normal * 0.6
				else:
					spot = camera.global_position + look * float(_sp.leap_range)
				var down := UltKit.wall_hit(self, spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 12.0)
				if not down.is_empty():
					spot = down.position
			var flat := Vector3(spot.x - global_position.x, 0, spot.z - global_position.z)
			var tt := clampf(flat.length() / 14.0, 0.5, 0.85)
			var dy := spot.y - global_position.y
			velocity = flat / tt + Vector3.UP * ((dy + 0.5 * _gravity * tt * tt) / tt)
			_ult_drive = true
			_ult.t = 0.0
			_ult.air = tt
			_play("jump", 0.8)
			UltFx.use(self)
			UltFx.leap_jump(get_parent(), global_position)
			combat_event.emit(str(_sp.name) + "!", UltKit.C_LEAP)
		"gundance":
			_ult.i = -1
			_ult_drive = true
		"bulwark":
			_ult.tick = 0.0
			_ult_drive = true
			UltFx.use(self)
			_ult_wall = UltFx.bulwark(self, 1.2, true)
			_ult_wall.position = Vector3(0, 1.15, -1.25)
			camera.fov += 6.0
		"reap":
			UltFx.use(self)
			UltFx.reap(get_parent(), global_position, fwd, float(_sp.radius))
			var pull := _ult_info(float(_sp.sweep_damage), {"guard": "unblockable", "react": "flinch", "push": 0.0, "lift": 0.0, "pull": float(_sp.gather)})
			for b in UltKit.in_radius(self, global_position, float(_sp.radius), fwd, 0.15, 2.0, true):
				UltKit.strike(self, b, pull)
			_roll = deg_to_rad(10.0)
			_shake = 0.4
		"tempest":
			UltFx.use(self)
			UltFx.gust(get_parent(), camera.global_position + fwd * 0.7, fwd, 5.0)
			var carry := _ult_info(float(_sp.tick_damage), {"guard": "normal", "react": "flinch", "push": float(_sp.speed) * 0.5, "lift": 4.0, "knockdown": false})
			WeaponKit.tempest(self, fwd, carry, _ult_info(float(_sp.damage)), _sp)
			_kick.x += deg_to_rad(-3.0)


func _ult_update(delta: float, fwd: Vector3) -> void:
	match str(_sp.effect):
		"vow":
			if _ult.has("counter"):
				_ult.counter_t = float(_ult.counter_t) - delta
				if float(_ult.counter_t) <= 0.0 and not _ult.get("struck", false):
					_ult.struck = true
					_vow_counter(_ult.counter)
			elif _attack_timer <= 0.0:
				# 아무도 안 쳤다: 초승달 검기
				var dir := -camera.global_transform.basis.z
				dir.y = clampf(dir.y, -0.25, 0.25)
				UltKit.crescent(get_parent(), self, camera.global_position + dir * 0.8 + Vector3.DOWN * 0.3, dir.normalized(),
						_ult_info(float(_sp.damage)), true, float(_sp.wave_speed), float(_sp.wave_life))
				_play(_wsnd("swing_heavy"), 1.1)
				_play("sp_whirl", 1.2, -4.0)
				_kill_weapon_tween()
				_weapon_tween = create_tween()
				_tween_pose(_weapon_tween, Weapons.fp_pose(weapon, "rest") if not _sp.has("fp") else _sp.fp.strike, 0.1, Tween.TRANS_EXPO, Tween.EASE_OUT)
				_roll = deg_to_rad(8.0)
		"dance":
			velocity = Vector3.ZERO
			var n := int(_sp.strikes)
			var gap := float(_sp.active) / float(n)
			var elapsed := float(_sp.active) - _attack_timer
			while int(_ult.i) < n and elapsed >= gap * float(_ult.i):
				var i := int(_ult.i)
				_ult.i = i + 1
				var list: Array = (_ult.targets as Array).filter(func(b): return is_instance_valid(b) and b.get("dead") != true)
				if list.is_empty():
					_attack_timer = 0.0
					break
				var t: Node3D = list[i % list.size()]
				var start := global_position
				var ang := UltKit.yaw_to(t.global_position, global_position) + PI + float(i) * 2.51
				var spot := UltKit.spot_around(self, t, ang, 1.35)
				global_position = spot
				rotation.y = UltKit.yaw_to(spot, t.global_position)
				head.rotation.x = deg_to_rad(-6.0)
				var last := i == n - 1
				UltFx.use(self)
				UltFx.dance_cut(get_parent(), start + Vector3.UP * 1.1, spot + Vector3.UP * 1.1, t.global_position + Vector3.UP * 1.1, i, last)
				var extra := {"react": "stagger", "push": 5.0, "lift": 3.0} if last else {}
				UltKit.strike(self, t, _ult_info(float(_sp.last_damage) if last else float(_sp.damage), extra))
				_kill_weapon_tween()
				_weapon_tween = create_tween()
				_tween_pose(_weapon_tween, _sp.fp.strike if i % 2 == 0 else _sp.fp.windup, gap * 0.8, Tween.TRANS_EXPO, Tween.EASE_OUT)
				_roll = deg_to_rad(7.0) * (1.0 if i % 2 == 0 else -1.0)
				_play(_wsnd("swing"), 1.1 + i * 0.05, -1.0)
				_shake = maxf(_shake, 0.25)
		"javelin":
			if _ult.get("flying", false):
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
					var info := _ult_info(float(_sp.slam_damage), {"knockdown": false, "push": 5.0, "lift": 3.0})
					for b in UltKit.in_radius(self, global_position, float(_sp.slam_radius)):
						UltKit.strike(self, b, info)
					UltFx.use(self)
					UltFx.spear_slam(get_parent(), global_position, float(_sp.slam_radius))
					_shake = maxf(_shake, 0.5)
					_play("slam", 1.1)
					_weapon_root.visible = true
					_attack_timer = 0.0
				else:
					velocity = to.normalized() * 28.0
			elif _attack_timer < 0.1 and not _ult.has("dest"):
				_attack_timer = 0.1   # 창이 아직 날아가는 중
		"spinwall":
			var walk := fwd * float(_sp.walk)
			velocity.x = walk.x
			velocity.z = walk.z
			_weapon_pivot.rotation = Vector3(deg_to_rad(-10.0), 0, sm.time * 24.0)
			_weapon_pivot.position = Vector3(-0.15, 0.05, -0.15)
			_ult.tick = float(_ult.tick) - delta
			if float(_ult.tick) <= 0.0:
				_ult.tick = float(_sp.tick)
				var info := _ult_info(float(_sp.tick_damage), {"guard": "normal", "react": "flinch", "push": 3.0, "lift": 1.0, "knockdown": false})
				for b in UltKit.in_radius(self, global_position, 2.5, fwd, 0.3):
					UltKit.strike(self, b, info)
				_play(_wsnd("swing"), 1.3, -6.0)
			if _attack_timer <= 0.0:
				# 끝: 쳐올리기
				for b in UltKit.in_radius(self, global_position, float(_sp.reach), fwd, 0.2):
					UltKit.strike(self, b, _ult_info(float(_sp.damage)))
				_play(_wsnd("swing_heavy"), 0.9)
				_kick.x += deg_to_rad(6.0)
				UltFx.use(self)
				UltFx.staff_end(get_parent(), global_position + fwd * 1.5, fwd)
		"meteor":
			_meteor_update(delta, fwd)
		"leap":
			_ult.t = float(_ult.t) + delta
			if (is_on_floor() and float(_ult.t) > 0.15) or float(_ult.t) > float(_ult.air) + 0.6:
				_ult_drive = false
				velocity.x *= 0.1
				velocity.z *= 0.1
				var info := _ult_info(float(_sp.damage))
				for b in UltKit.in_radius(self, global_position, float(_sp.radius), Vector3.ZERO, -1.0, 2.2, true):
					UltKit.strike(self, b, info)
				UltFx.use(self)
				UltFx.leap_land(self, global_position, float(_sp.radius))
				_play("sp_quake")
				_shake = 1.2
				_kick.x += deg_to_rad(-6.0)
				_attack_timer = 0.0
			else:
				_attack_timer = maxf(_attack_timer, 0.05)
		"gundance":
			var rt := float(_sp.roll_time)
			var elapsed := float(_sp.active) - _attack_timer
			var i := mini(int(elapsed / rt), int(_sp.rolls) - 1)
			if i != int(_ult.i):
				_ult.i = i
				_ult.shot = false
				var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if _can_act() else Vector2.ZERO
				var side := transform.basis.x
				side.y = 0
				var d := (transform.basis * Vector3(input.x, 0, input.y)) if input.length() > 0.2 else side * (1.0 if i % 2 == 0 else -1.0)
				d.y = 0
				_ult.dir = d.normalized()
				UltFx.use(self)
				UltFx.roll_puff(get_parent(), global_position, _ult.dir)
				_iframes = maxf(_iframes, 0.18)
				_roll = deg_to_rad(12.0) * (1.0 if side.dot(d) > 0.0 else -1.0)
				_play("dash", 1.1, -3.0)
			var rd: Vector3 = _ult.dir
			var k := fmod(elapsed, rt) / rt
			var sp := float(_sp.roll_speed) * (1.0 - k * 0.6)
			velocity.x = rd.x * sp
			velocity.z = rd.z * sp
			if not _ult.shot and k >= 0.55:
				_ult.shot = true
				_gundance_shots()
		"bulwark":
			_bulwark_update(delta, fwd)
		"reap":
			var gone := float(_sp.active) - _attack_timer
			var over: Dictionary = _mv("overhead").fp
			if not _ult.get("raised", false) and gone >= float(_sp.cut_at) - 0.22:
				_ult.raised = true
				_kill_weapon_tween()
				_weapon_tween = create_tween()
				_tween_pose(_weapon_tween, over.windup, 0.18, Tween.TRANS_CUBIC, Tween.EASE_OUT)
			if not _ult.get("cut", false) and gone >= float(_sp.cut_at):
				_ult.cut = true
				_kill_weapon_tween()
				_weapon_tween = create_tween()
				_tween_pose(_weapon_tween, over.strike, 0.1, Tween.TRANS_EXPO, Tween.EASE_OUT)
				UltFx.use(self)
				UltFx.reap_cut(get_parent(), global_position + fwd * 1.8, fwd)
				for b in UltKit.in_radius(self, global_position, float(_sp.cut_radius), fwd, 0.0):
					UltKit.strike(self, b, _ult_info(WeaponKit.reap_damage(_sp, b)))
				_play(_wsnd("swing_heavy"), 0.85)
				_play("slam", 1.1, -3.0)
				_kick.x += deg_to_rad(-6.0)
				_shake = 0.8


## 방패와 한손검: 빛의 방패를 앞세우고 달리며 앞의 상대를 밀고 간다. 벽까지 밀면 더 아프다
func _bulwark_update(delta: float, fwd: Vector3) -> void:
	velocity.x = fwd.x * float(_sp.rush_speed)
	velocity.z = fwd.z * float(_sp.rush_speed)
	var caught := UltKit.in_band(self, global_position, fwd, 2.2, float(_sp.width) * 0.5)
	_ult.tick = float(_ult.tick) - delta
	if float(_ult.tick) <= 0.0 and not caught.is_empty():
		_ult.tick = float(_sp.tick)
		var info := _ult_info(float(_sp.tick_damage), {"guard": "unblockable", "react": "flinch", "push": float(_sp.rush_speed) * 1.2, "lift": 0.8, "knockdown": false})
		for b in caught:
			UltKit.strike(self, b, info)
		_play("clash_shield", 0.9, -4.0)
		if is_instance_valid(_ult_wall):
			_ult_wall.flash()
	var chest := global_position + Vector3.UP * 1.1
	var wall := not UltKit.wall_hit(self, chest, chest + fwd * (2.6 if not caught.is_empty() else 1.0)).is_empty()
	if wall:
		_attack_timer = 0.0
	if _attack_timer > 0.0:
		return
	_ult_drive = false
	velocity.x *= 0.2
	velocity.z *= 0.2
	var slam := wall and not caught.is_empty()
	var dmg := float(_sp.damage) + (float(_sp.wall_damage) if slam else 0.0)
	if is_instance_valid(_ult_wall):
		_ult_wall.queue_free()
	for b in UltKit.in_radius(self, global_position, float(_sp.reach), fwd, 0.2):
		UltKit.strike(self, b, _ult_info(dmg, {"knockdown": slam}))
	UltFx.use(self)
	UltFx.bulwark_end(get_parent(), global_position + fwd * 1.6, fwd, slam)
	_play("slam", 1.0 if slam else 1.2)
	_shake = 1.0 if slam else 0.6
	_kick.x += deg_to_rad(-4.0)
	if slam:
		combat_event.emit("벽에 밀어붙였다!", UltKit.C_BULWARK)


## 한손검: 받아친 상대 등 뒤로 넘어가 X 자로 벤다
func _vow_counter(attacker: Node3D) -> void:
	if not is_instance_valid(attacker) or attacker.global_position.distance_to(global_position) > 14.0:
		_attack_timer = 0.0
		return
	var start := global_position
	_teleport_behind(attacker)
	UltFx.use(self)
	UltFx.dash_trail(get_parent(), "vow", start + Vector3.UP * 1.1, global_position + Vector3.UP * 1.1)
	var info := _ult_info(float(_sp.counter_damage), {"guard": "unblockable", "react": "stagger", "knockdown": true, "push": 6.0, "lift": 3.0})
	UltKit.strike(self, attacker, info)
	UltFx.use(self)
	UltFx.cross(get_parent(), "vow", attacker.global_position + Vector3.UP * 1.1, attacker.global_position - global_position)
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	_tween_pose(_weapon_tween, _sp.fp.strike, 0.08, Tween.TRANS_EXPO, Tween.EASE_OUT)
	_tween_pose(_weapon_tween, _sp.fp.windup, 0.1, Tween.TRANS_EXPO, Tween.EASE_OUT)
	_play(_wsnd("swing_heavy"), 1.2)
	_play("sp_shadow", 1.1, -3.0)
	combat_event.emit("맹세의 반격!", UltKit.C_VOW)
	_attack_timer = 0.0


## 맨몸: 파고들기 → 띄우기 → 공중 연타 → 내리꽂기
func _meteor_update(delta: float, fwd: Vector3) -> void:
	match str(_ult.stage):
		"rush":
			velocity.x = fwd.x * float(_sp.rush_speed)
			velocity.z = fwd.z * float(_sp.rush_speed)
			var hit := UltKit.in_radius(self, global_position, float(_sp.reach), fwd, 0.35)
			if not hit.is_empty():
				var t: Node3D = hit[0]
				_ult.t = t
				_ult.stage = "air"
				_ult.i = 0
				_ult.next = float(_sp.gap)
				UltKit.strike(self, t, _ult_info(float(_sp.open_damage), {"react": "stagger", "push": 0.5, "lift": 7.5}))
				velocity = Vector3(0, 7.5, 0)
				_play("sp_takedown", 1.2, -2.0)
				_attack_timer = float(_sp.gap) * (int(_sp.strikes) + 2) + 0.2
				_shake = 0.5
			elif _attack_timer <= 0.0:
				_ult.stage = "miss"
				_ult_drive = false
				_attack_timer = 0.0
				combat_event.emit("빗나감… 빈틈!", Color(1.0, 0.55, 0.4))
		"air":
			var t: Node3D = _ult.t
			if not is_instance_valid(t):
				_attack_timer = 0.0
				return
			# 상대를 따라 공중에 머문다
			var want: Vector3 = t.global_position - _ult_fwd_to(t) * 1.1
			var to := want - global_position
			velocity = Vector3(to.x * 12.0, to.y * 10.0 + 1.0, to.z * 12.0)
			rotation.y = UltKit.yaw_to(global_position, t.global_position)
			_ult.next = float(_ult.next) - delta
			if float(_ult.next) <= 0.0:
				var i := int(_ult.i)
				_ult.i = i + 1
				_ult.next = float(_sp.gap)
				var last := i >= int(_sp.strikes)
				var info := _ult_info(float(_sp.last_damage) if last else float(_sp.damage),
						{"react": "stagger", "push": 8.0, "lift": 2.5} if last else {})
				if t.global_position.distance_to(global_position) < 3.2:
					UltKit.strike(self, t, info)
				if not last:
					UltFx.use(self)
					UltFx.meteor_punch(get_parent(), t.global_position + Vector3.UP * 1.1, _ult_fwd_to(t), i)
				_kill_weapon_tween()
				_weapon_tween = create_tween()
				var pose: Array = MoveSet.MOVES.slash1.fp.strike if i % 2 == 0 else MoveSet.MOVES.slash2.fp.strike
				_tween_pose(_weapon_tween, Weapons.fp_pose(weapon, "rest") if last else pose, float(_sp.gap) * 0.8, Tween.TRANS_EXPO, Tween.EASE_OUT)
				_play(_wsnd("hit") if not last else "slam", 1.0 + i * 0.06, -3.0)
				_roll = deg_to_rad(5.0) * (1.0 if i % 2 == 0 else -1.0)
				if last:
					UltFx.use(self)
					UltFx.meteor_slam(self, t.global_position)
					_shake = 0.8
					_ult_drive = false
					velocity = Vector3(0, -6.0, 0)
					_attack_timer = 0.0


func _ult_fwd_to(t: Node3D) -> Vector3:
	var d := t.global_position - global_position
	d.y = 0
	return d.normalized() if d.length() > 0.01 else _ult_fwd()


## 권총: 구를 때마다 가장 가까운(벽에 안 가린) 상대에게 두 발
func _gundance_shots() -> void:
	var muzzle := _blade_tip.global_position
	var target: Node3D = null
	for b in UltKit.foes(self, float(_sp.reach)):
		if UltKit.clear(self, camera.global_position, (b as Node3D).global_position + Vector3.UP * 1.1):
			target = b
			break
	_play("gun_shot", 1.05)
	_kick.x += deg_to_rad(-1.2)
	if target == null:
		var look := -camera.global_transform.basis.z
		UltFx.use(self)
		UltFx.gun_shot(get_parent(), muzzle, muzzle + look * 20.0)
		return
	# 마지막 구르기의 두 발은 막기를 깬다
	var info := _ult_info(float(_sp.damage), {"guard": "break"} if int(_ult.get("i", 0)) >= int(_sp.rolls) - 1 else {})
	for s in 2:
		var aim := target.global_position + Vector3.UP * (1.0 + 0.3 * s)
		UltFx.use(self)
		UltFx.gun_shot(get_parent(), muzzle, aim)
		UltKit.strike(self, target, info)


## 수리검: 돌고 있는 날을 조준한 곳으로 날린다
func _orbit_fire() -> void:
	if not is_instance_valid(_ult_orbit) or _ult_orbit.fired:
		return
	var t := _ult_aimed(30.0, 0.9)
	var look := -camera.global_transform.basis.z
	var aim := camera.global_position + look * 25.0
	if t != null:
		aim = t.global_position + Vector3.UP * 1.1
	_ult_orbit.fire(aim)
	ult_event.emit("orbit_fire")
	_kick.x += deg_to_rad(-1.5)


## 창이 꽂혔다 (UltKit.Javelin): 그 자리로 날아간다
func _ult_javelin_landed(at: Vector3, body: Node3D) -> void:
	if sm.state != "special" or str(_sp.get("effect", "")) != "javelin":
		return
	var dest := at
	if body != null and is_instance_valid(body):
		dest = body.global_position - _ult_fwd_to(body) * 1.3 + Vector3.UP * 0.2
	else:
		var d := (at - global_position)
		dest = at - d.normalized() * 0.8
	_ult.dest = dest
	_ult.body = body if body != null and is_instance_valid(body) else null
	_ult.flying = true
	_ult.ft = 0.0
	_ult_drive = true
	_attack_timer = 1.0
	_play("dash", 0.8)
	camera.fov += 10.0


## 맞으려는 순간 필살기가 대신 받는다: 한손검 받아치기, 봉 회전 방벽. 아니면 "" (보통대로)
func _ult_guard(info: Dictionary, attacker: Node3D) -> String:
	if sm.state != "special" or _sp_phase != "active" or str(info.get("guard", "")) == "grab":
		return ""
	match str(_sp.effect):
		"vow":
			if _ult.get("stance", false) and not _ult.has("counter") and _attack_timer > 0.0:
				_ult.counter = attacker
				_ult.counter_t = 0.1
				_attack_timer = maxf(_attack_timer, 0.3)
				_play("parry", 1.2)
				_slow_motion(0.2, 0.3)
				UltFx.use(self)
				UltFx.parry(get_parent(), _blade_tip.global_position)
				return "parried"
			if _ult.has("counter"):
				return "dodged"
		"bulwark":
			var from_dir := attacker.global_position - global_position
			from_dir.y = 0
			if _ult_fwd().dot(from_dir.normalized()) > 0.1:
				UltFx.use(self)
				UltFx.block(get_parent(), "bulwark", global_position + Vector3.UP * 1.2 + _ult_fwd() * 1.2, from_dir.normalized())
				if is_instance_valid(_ult_wall):
					_ult_wall.flash()
				_play("clash_shield", 0.9)
				return "blocked"
		"spinwall":
			var to := attacker.global_position - global_position
			to.y = 0
			if _ult_fwd().dot(to.normalized()) > 0.0:
				UltFx.use(self)
				UltFx.block(get_parent(), "spinwall", global_position + Vector3.UP * 1.2 + _ult_fwd() * 0.8, to.normalized())
				if is_instance_valid(_ult_disc):
					_ult_disc.flash()
				_play(_wsnd("clash"), 1.2)
				if info.get("projectile", false):
					return "reflected"
				return "blocked"
	return ""


func _ult_cleanup() -> void:
	_ult_drive = false
	_weapon_root.visible = true
	if is_instance_valid(_ult_blade):
		_ult_blade.queue_free()
	_ult_blade = null
	if is_instance_valid(_ult_wall):
		_ult_wall.queue_free()
	_ult_wall = null
	if is_instance_valid(_ult_disc):
		_ult_disc.queue_free()
	_ult_disc = null
	if is_instance_valid(_ult_charge):
		_ult_charge.queue_free()
	_ult_charge = null
	_ult.erase("zoom")


## 사슬 소용돌이가 끝났다
func _ult_vortex_done() -> void:
	if sm.state == "special" and str(_sp.get("effect", "")) == "vortex":
		_attack_timer = 0.0


## 필살기가 닿는 상대들. min_dot: 앞쪽 몇 도까지 (-1 = 사방, 0 = 앞쪽 반원). 맞힌 수를 돌려준다.
func _special_sweep(radius: float, min_dot: float, extra := {}) -> int:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	_sp_query.shape = sphere
	_sp_query.collision_mask = 2
	_sp_query.exclude = [get_rid()]
	_sp_query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 1.0)
	var fwd := -transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var count := 0
	for r in get_world_3d().direct_space_state.intersect_shape(_sp_query, 8):
		var body: Object = r.collider
		if body == null or not body.has_method("take_hit") or _already_hit.has(body.get_instance_id()) or is_ally(body):
			continue
		var to: Vector3 = (body as Node3D).global_position - global_position
		if absf(to.y) > 1.9:
			continue
		if _sp.get("ground_only", false) and body.has_method("is_on_floor") and not body.is_on_floor():
			continue   # 땅을 타고 퍼지는 충격파: 뛰어오르면 피한다
		to.y = 0
		if to.length() > 0.4 and fwd.dot(to.normalized()) < min_dot:
			continue
		_already_hit[body.get_instance_id()] = true
		var hit_dir := to.normalized() if to.length() > 0.01 else fwd
		var info := {"move": "special", "react": _sp.react, "guard": _sp.guard, "dir": _sp.dir,
				"damage": int(round(float(_sp.damage) * build.damage_mult() * vkit.damage_mult())) + randi_range(-1, 1),
				"pressure": build.guard_pressure() * 2.0, "power": vkit.powered(),
				"push": float(_sp.get("push", 0.0)), "lift": float(_sp.get("lift", 2.0)),
				"knockdown": bool(_sp.get("knockdown", false))}
		info.merge(extra, true)
		var result = body.take_hit(info, hit_dir, self)
		if result in ["hit", "guard_broken", "wrong_guard"]:
			count += 1
			Fx.impact(get_parent(), (body as Node3D).global_position + Vector3(0, 1.3, 0), hit_dir + Vector3.UP * 0.3,
					Color(0.75, 0.1, 0.08), 18)
			_on_hit_landed(true)
		elif result == "blocked":
			pass   # 부딪히는 소리는 막은 쪽이 낸다
			Fx.sparks(get_parent(), _blade_tip.global_position, -hit_dir)
	return count


## 폭풍 난타(봉) / 칼날 폭풍(수리검): 휘두르는 시간 동안 나눠서 여러 번 친다
func _special_multi() -> void:
	var count := int(_sp.get("strikes", _sp.get("count", 1)))
	var gap := float(_sp.active) / float(count)
	var elapsed := float(_sp.active) - _attack_timer
	while _sp_hits < count and elapsed >= gap * _sp_hits - 0.001:
		var i := _sp_hits
		_sp_hits += 1
		var last := i == count - 1
		if _sp.effect == "volley":
			_fire_volley(i, count)
		elif _sp.effect == "storm":
			var info := {"move": "special", "react": _sp.react, "guard": _sp.guard, "dir": _sp.dir,
					"damage": int(round(float(_sp.damage) * build.damage_mult() * vkit.damage_mult())),
					"pressure": build.guard_pressure() * 2.0, "power": vkit.powered(),
					"push": float(_sp.get("push", 0.0)), "lift": float(_sp.get("lift", 2.0))}
			_throw_shuriken(count, float(_sp.spread), float(_sp.speed), float(_sp.homing), info, (i * 3) % count)
			_play(_shot_sound(), 1.0 + i * 0.03, -3.0)
			_kick.x += deg_to_rad(-0.6)
		else:
			_already_hit.clear()
			var extra := {}
			if last:
				extra = {"damage": int(round(float(_sp.last_damage) * build.damage_mult())), "guard": "break",
						"react": "stagger", "knockdown": true, "push": 9.0, "lift": 3.0}
			_kill_weapon_tween()
			_weapon_tween = create_tween()
			_tween_pose(_weapon_tween, _sp.fp.strike if i % 2 == 0 else _sp.fp.windup, gap * 0.9, Tween.TRANS_CUBIC, Tween.EASE_OUT)
			_roll = deg_to_rad(5.0) * (1.0 if i % 2 == 0 else -1.0)
			_play(_wsnd("swing_heavy" if last else "swing"), 1.0 + i * 0.04, -2.0)
			if _sp.get("quake_fx", false):
				_slam_fx(1.6 if last else 1.0)
				_play("slam", 1.0 - i * 0.05)
			_special_sweep(float(_sp.reach), float(_sp.get("sweep_dot", 0.2)), extra)


## 가장 가까운 상대 (range 안, 같은 높이쯤)
func _special_target(max_range: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_range
	if opponent and is_instance_valid(opponent) and not opponent.get("dead"):
		var d := opponent.global_position.distance_to(global_position)
		if d <= best_d:
			return opponent
	for n in get_tree().get_nodes_in_group("grabbable"):
		var b := n as Node3D
		if b == null or b == self or b.get("down") == true or is_ally(b) or (team != 0 and b.get("dead") == true):
			continue
		var d := b.global_position.distance_to(global_position)
		if d < best_d:
			best = b
			best_d = d
	return best


## 상대 등 뒤로 순간이동해서 상대를 바라본다
func _teleport_behind(t: Node3D) -> void:
	var back := t.global_transform.basis.z
	back.y = 0
	back = back.normalized()
	var spot := t.global_position + back * 1.3
	# 등 뒤가 벽이면 옆으로
	for side in [back, back.rotated(Vector3.UP, 1.2), back.rotated(Vector3.UP, -1.2), -back]:
		var hit := _cast(t.global_position + Vector3.UP * 1.0, side * 1.6)
		if hit.is_empty():
			spot = t.global_position + side * 1.3
			break
	global_position = Vector3(spot.x, t.global_position.y + 0.05, spot.z)
	var look := t.global_position - global_position
	look.y = 0
	rotation.y = atan2(-look.x, -look.z)
	head.rotation.x = deg_to_rad(-8.0)
	velocity = Vector3.ZERO
	_shake = 0.4


# ---------------- 앉기와 슬라이딩 (V, Ctrl. C 를 톡 쳐도 슬라이딩) ----------------
# 달리다가(빠르게 움직이다가) 앉기 키를 누르면 미끄러진다. 슬라이딩 중 Space 는 빠르기를 유지한 채 뛰어오르고,
# 클릭은 다리 베기. 그 밖에는 앉기 키를 누르고 있는 동안 앉아서 걷는다.

func crouch_pressed() -> void:
	if not _can_act():
		return
	if sm.state == "free" and is_on_floor():
		try_slide()


## 감정 표현 키(C)를 톡 쳤다: 키를 떼도 끝까지 미끄러진다
func tap_slide() -> void:
	emotes.slide_want = 0.0
	crouch_pressed()
	_slide_tap = sm.state == "slide"


var _slide_tap := false


## 이동 키를 누르고 있나
func wants_move() -> bool:
	return _can_act() and (Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2
			or Input.is_action_pressed("jump") or Input.is_action_pressed("crouch"))


## 1인칭 손의 평소 손가락 모양 (활은 늘 시위 거는 손)
func fp_hand_shape(side: String) -> String:
	if weapon == "bow":
		return HandShapes.BOW_DRAW[0 if side == "r" else 1]
	return HandShapes.for_weapon(weapon, side)


func try_slide() -> bool:
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() < float(MoveSet.RUN.slide_min_speed) or stamina < float(MoveSet.RUN.slide_cost) * 0.5:
		return false
	sm.go("slide")
	return true


func _slide_enter(_d: Dictionary) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	_slide_dir = hv.normalized()
	_slide_speed = maxf(hv.length(), SPRINT_SPEED * 0.9) * float(MoveSet.RUN.slide_boost)
	_use_stamina(float(MoveSet.RUN.slide_cost))
	_set_low(true)
	_pose_to(Weapons.fp_pose(weapon, "slide"), 0.12)
	_play("dash", 0.8, -4.0)
	Fx.sparks(get_parent(), global_position + Vector3.UP * 0.1, Vector3.UP, 8, Color(0.85, 0.78, 0.65))


func _slide_update(delta: float) -> void:
	var r: Dictionary = MoveSet.RUN
	_slide_speed = maxf(_slide_speed - float(r.slide_friction) * delta, 0.0)
	# 보는 쪽으로 살짝 꺾을 수 있다
	var fwd := -transform.basis.z
	fwd.y = 0
	_slide_dir = _slide_dir.slerp(fwd.normalized(), clampf(delta * 1.5, 0, 1)).normalized()
	velocity.x = _slide_dir.x * _slide_speed
	velocity.z = _slide_dir.z * _slide_speed
	if _can_act() and Input.is_action_just_pressed("jump"):
		# 슬라이딩 점프: 미끄러지던 빠르기를 그대로 들고 뛴다 → 벽 달리기, 공중 베기로 이어진다
		velocity.y = float(r.slide_jump)
		_carry_t = 0.5
		_play("jump")
		sm.go("free")
		return
	if not is_on_floor() and sm.time > 0.15:
		_carry_t = 0.4
		sm.go("free")
		return
	var held := _can_act() and (Input.is_action_pressed("crouch") or _slide_tap)
	if _slide_speed <= float(r.slide_end_speed) or sm.time > float(r.slide_max_time) or (not held and sm.time > 0.25):
		_carry_t = 0.3
		sm.go("free")


func _slide_exit() -> void:
	_slide_tap = false
	if sm.state not in ["attack"]:
		_pose_to(Weapons.fp_pose(weapon, "rest"), 0.15)


func is_sliding() -> bool:
	return sm.state == "slide"


## 앉기: 앉기 키를 누르고 있고 땅 위에서 할 수 있는 상태면 앉는다. 일어설 자리가 없으면 계속 앉아 있는다.
func _update_crouch(delta: float, on_floor: bool) -> void:
	var want := _can_act() and Input.is_action_pressed("crouch") and on_floor \
			and sm.is_in(["free", "block", "attack", "charge"])
	var low := sm.state == "slide" or (sm.state == "attack" and _move == "sweep")
	if not want and not low and _cap.height < 1.5 and _blocked_above():
		want = true   # 머리 위가 막혀 있으면 일어서지 못한다
	_crouching = want and not low
	_set_low(want or low)
	var target_y := 1.62
	if low:
		target_y = 0.85
	elif _crouching:
		target_y = 1.05
	_head_y = lerpf(_head_y, target_y, clampf(delta * 14.0, 0, 1))
	head.position.y = _head_y


func _set_low(low: bool) -> void:
	var h := 1.1 if low else 1.8
	if is_equal_approx(_cap.height, h):
		return
	_cap.height = h
	_col.position.y = h * 0.5


func _blocked_above() -> bool:
	return not _cast(global_position + Vector3.UP * 0.9, Vector3.UP * 1.0).is_empty()


# ---------------- 벽 차고 베기 ----------------

func _wall_slash() -> void:
	var r: Dictionary = MoveSet.RUN
	var look := -camera.global_transform.basis.z
	look.y = 0
	look = look.normalized()
	var away := _run_n if sm.state == "wallrun" else Vector3.ZERO
	if sm.state == "wallrun":
		_since_walljump = 0.0
		_play("wall_kick")
	sm.go("free")
	velocity = look * float(r.wall_slash_speed) + away * 2.5 + Vector3.UP * 1.8
	_carry_t = 0.5
	_start_attack("wall_slash")


## 기둥이 내 쪽으로 쓰러진다 (BreakablePillar 가 알려 준다)
func on_falling_hazard(_axis: Vector3, _from: Vector3) -> void:
	combat_event.emit("기둥이 쓰러진다! 피해!", Color(1.0, 0.55, 0.3))
	_shake = maxf(_shake, 0.4)


# ---------------- 던지는 무기의 수 (수리검) ----------------

## 던질 수 있는 만큼 쓴다. 0 장이면 못 던진다. 돌려준 값만큼 던진다.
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
		# 권총: 다 쓰면 한꺼번에 장전한다
		if _ammo_t >= rl:
			_ammo_t = 0.0
			ammo = ammo_max
			ammo_changed.emit(ammo, ammo_max)
			combat_event.emit("장전 완료", Color(0.8, 0.95, 1.0))
			_play("reload")
		return
	if _ammo_t >= Weapons.stat_or(weapon, "ammo_regen", 4.0):
		_ammo_t = 0.0
		ammo += 1
		ammo_changed.emit(ammo, ammo_max)


## 쏠 때 소리: 총알 '탕', 마력 구슬 '슈웅', 그 밖엔 던지는 소리
func _shot_sound() -> String:
	match Weapons.shot(weapon, _move):
		"shield":
			return "swing_shield_heavy"
		"bullet":
			return "gun_shot"
		"orb":
			return "orb_cast"
	return "shuriken_throw"


func _no_ammo_text() -> String:
	if Weapons.reload_time(weapon) > 0.0:
		return "장전 중!"
	if not Weapons.can_pick_up(weapon):
		return "%s이 없다! 잠깐 기다려라" % Weapons.ammo_name(weapon)
	return "%s이 없다! 떨어진 것을 주워라" % Weapons.ammo_name(weapon)



# ---------------- 사슬낫: 사슬 던지기, 끌어오기, 사슬 걸기 ----------------

var _hook_cd := 0.0            # 사슬 걸기를 다시 쓸 때까지
var _hooking := false          # 지금 날아가는 줄이 사슬낫 사슬인가
var _pull_by: Node3D = null    # 나를 사슬로 끌어당기는 상대
var _pull_t := 0.0
var _pull_stop := 1.6
const PULL_SPEED := 17.0       # 끌려가는 빠르기 (m/s)
const PULL_TIME := 0.45        # 이 시간 넘게는 끌려가지 않는다


## 사슬이 나가는 곳 (왼손 쇠뭉치, 없으면 칼끝)
func _chain_from() -> Node3D:
	return _chain_hand if is_instance_valid(_chain_hand) else _blade_tip


func _kill_chain() -> void:
	if is_instance_valid(_chain_fx):
		_chain_fx.queue_free()
	_chain_fx = null


## 사슬을 앞으로 던진다 (보이기만 한다). 상대가 그 길 위에 있으면 상대에게 감긴다
func _throw_chain(reach: float, out_time: float, back_time: float) -> void:
	var fwd := -camera.global_transform.basis.z
	var end := camera.global_position + fwd * reach
	var to: Variant = end
	if opponent and is_instance_valid(opponent):
		var c: Vector3 = opponent.global_position + Vector3.UP * 1.15
		var cl := Geometry3D.get_closest_point_to_segment(c, camera.global_position, end)
		if cl.distance_to(c) < 1.0:
			to = opponent
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, end, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not (to is Node3D) and not hit.is_empty():
		to = hit.position
	_kill_chain()
	_chain_fx = ChainFx.shoot(get_parent(), _chain_from(), to, out_time * 0.8, out_time * 0.4, maxf(back_time, 0.12))


## 공중에서 Q: 조준한 곳에 사슬을 걸고 날아간다. 걸었으면 true
func try_chain_hook() -> bool:
	var hk: Dictionary = Weapons.get_weapon(weapon).hook
	if _hook_cd > 0.0 or stamina < float(hk.cost) * 0.5:
		return false
	var aim := _grapple_aim(float(hk.range))
	if aim.is_empty():
		return false
	_hook_cd = float(hk.cooldown)
	_use_stamina(float(hk.cost))
	_cancel_action()
	aim.hook = true
	sm.go("grapple", aim)
	combat_event.emit("사슬 걸기!", Color(0.85, 0.85, 0.95))
	return true


## 사슬에 감겼다: 상대 앞(stop m)까지 끌려간다
func start_pull(by: Node3D, stop: float) -> void:
	if by == null or not is_instance_valid(by):
		return
	_pull_by = by
	_pull_stop = stop
	_pull_t = PULL_TIME
	if sm.is_in(["climb", "wallrun", "grapple", "hang", "zip"]):
		sm.go("free")
	combat_event.emit("끌려간다!", Color(1.0, 0.6, 0.4))


func _pull_tick(delta: float) -> void:
	if _pull_t <= 0.0:
		return
	_pull_t -= delta
	if not is_instance_valid(_pull_by):
		_pull_t = 0.0
		return
	var to := _pull_by.global_position - global_position
	to.y = 0
	if to.length() <= _pull_stop or dead:
		_pull_t = 0.0
		velocity.x *= 0.2
		velocity.z *= 0.2
		return
	var v := to.normalized() * minf(PULL_SPEED, (to.length() - _pull_stop) / maxf(delta, 0.001))
	velocity.x = v.x
	velocity.z = v.z
	velocity.y = maxf(velocity.y, 0.5 if is_on_floor() else velocity.y)


func is_pulled() -> bool:
	return _pull_t > 0.0


# ---------------- 활: 시위 당기기 ----------------

## 겨눌 때 활 손잡이 자리와 기울기 (카메라 기준). 국궁 자세처럼 활을 거의 곧게 세우고(위쪽만 살짝 오른쪽으로)
## 앞팔을 쭉 뻗어 조준점 조금 왼쪽 아래에 든다
const BOW_AIM_POS := Vector3(-0.085, -0.09, -0.4)
const BOW_AIM_ROT := Vector3(0, 12, -6)
## 끝까지 당겼을 때 오늬(시위 쥔 손)가 오는 자리 (카메라 기준): 얼굴 옆을 지나 오른쪽 귀 뒤까지 (화면 밖)
const BOW_ANCHOR := Vector3(0.13, -0.06, 0.05)
## 끝까지 당겼을 때 화살 꼬리가 보이는 자리 (뺨 아래). 화살은 여기서 활 손잡이 위(화살 받침)를 지나 앞을 향한다
const ARROW_TAIL := Vector3(0.025, -0.085, -0.02)
## 활 기준 화살 받침 자리 (손잡이 바로 위, 활대 옆)
const ARROW_REST := Vector3(0.025, 0.05, 0.0)

func _update_bow(delta: float) -> void:
	if _bow_model.is_empty():
		return
	var want := 0.0
	if sm.state == "charge":
		want = _charge_level
	elif sm.state == "attack" and _move in ["heavy", "charge"] and _attack_phase == "windup":
		want = 0.55
	elif sm.state == "special" and _sp_phase == "windup":
		want = 0.8
	_bow_nock_t = maxf(_bow_nock_t - delta, 0.0)
	var released := _bow_nock_t > 0.0
	# 놓을 때는 단번에 튕기고, 당길 때는 부드럽게
	_bow_draw = 0.0 if released else move_toward(_bow_draw, want, delta * (4.5 if want > _bow_draw else 12.0))
	# 당기면 활을 들어 겨눈다 (들 때는 빠르게, 내릴 때는 천천히)
	_bow_aim = move_toward(_bow_aim, 1.0 if want > 0.0 else 0.0, delta * (7.0 if want > 0.0 else 2.5))
	if _bow_aim > 0.001:
		var k := _bow_aim * _bow_aim * (3.0 - 2.0 * _bow_aim)
		var sc := _bow_rest_xf.basis.get_scale()
		var cb := camera.global_basis * Basis.from_euler(BOW_AIM_ROT * (PI / 180.0))
		var parent := _bow_node.get_parent() as Node3D
		var pg := parent.global_transform
		var aim := pg.affine_inverse() * Transform3D(cb.scaled(sc * pg.basis.get_scale()), camera.global_transform * BOW_AIM_POS)
		aim.basis = aim.basis.orthonormalized().scaled(sc)
		_bow_node.transform = _bow_rest_xf.interpolate_with(aim, k)
	else:
		_bow_node.transform = _bow_rest_xf
	# 시위는 얼굴 옆을 지나 귀 뒤(BOW_ANCHOR)까지 당긴다: 당기는 손은 화면 밖으로 빠진다.
	# 처음엔 쭉 당겨지다 끝(귀)에 가까울수록 천천히 (활이 무거워지는 느낌)
	var nock: Node3D = _bow_model.bow.nock
	_bow_model.bow.pull_to = (nock.get_parent() as Node3D).to_local(camera.global_transform * BOW_ANCHOR)
	var e := 1.0 - (1.0 - _bow_draw) * (1.0 - _bow_draw)
	Weapons.set_bow_draw(_bow_model, e, not released and (ammo > 0 or ammo_max <= 0))
	# 화살: 들고만 있을 땐 화면 앞을 향하고, 당기면 꼬리가 뺨 아래로 오고 화살 받침(활 손잡이 위)에 얹혀 앞을 향한다
	var arrow: Node3D = _bow_model.bow.arrow
	var asc := arrow.global_basis.get_scale()
	var plain := Transform3D(camera.global_basis.scaled(asc), nock.global_position)
	if _bow_aim > 0.001:
		var rest_w := _bow_node.global_transform * ARROW_REST
		var tail := nock.global_position.lerp(camera.global_transform * ARROW_TAIL, e)
		var dir := rest_w - tail
		if dir.length() > 0.05:
			var aimed := Transform3D(Basis.looking_at(dir.normalized(), camera.global_basis.y).scaled(asc), tail)
			var ka := _bow_aim * _bow_aim * (3.0 - 2.0 * _bow_aim)
			arrow.global_transform = plain.interpolate_with(aimed, ka)
		else:
			arrow.global_transform = plain
	else:
		arrow.global_transform = plain
	_bow_hand.visible = _bow_draw > 0.04


# ---------------- 새 필살기: 낚아채기(사슬낫), 유도 화살(활) ----------------

var _yank_body: Node3D = null   # 사슬에 걸린 상대
var _yank_t := 0.0              # 걸린 뒤 지난 시간
var _yank_done := false         # 끌어와 베었나
var _yank_missed := false


## 사슬 끝에 걸릴 상대: 앞쪽 좁은 각도 안, 닿는 거리 안, 가리는 것이 없는 가장 가운데 것
func _yank_target() -> Node3D:
	var fwd := -camera.global_transform.basis.z
	var best: Node3D = null
	var best_dot := float(_sp.get("cone", 0.94))
	var cands: Array = []
	if opponent and is_instance_valid(opponent) and not opponent.get("dead"):
		cands.append(opponent)
	for n in get_tree().get_nodes_in_group("grabbable"):
		if n != self and n is Node3D and n.get("down") != true and not is_ally(n):
			cands.append(n)
	for c in cands:
		var b := c as Node3D
		var to := b.global_position + Vector3.UP * 1.1 - camera.global_position
		if to.length() > float(_sp.reach) or to.length() < 0.5:
			continue
		var d := fwd.dot(to.normalized())
		if d <= best_dot:
			continue
		var q := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + to, 1, [get_rid()])
		if b is CollisionObject3D:
			q.exclude = q.exclude + [(b as CollisionObject3D).get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		best = b
		best_dot = d
	return best


func _sp_info(dmg: float, extra := {}) -> Dictionary:
	var info := {"move": "special", "react": _sp.react, "guard": _sp.guard, "dir": _sp.dir,
			"damage": int(round(dmg * build.damage_mult() * vkit.damage_mult())),
			"pressure": build.guard_pressure() * 2.0, "power": vkit.powered(),
			"push": float(_sp.get("push", 0.0)), "lift": float(_sp.get("lift", 2.0))}
	info.merge(extra, true)
	return info


func _yank_start() -> void:
	_yank_body = null
	_yank_t = 0.0
	_yank_done = false
	_yank_missed = false
	var t := _yank_target()
	var fwd := -camera.global_transform.basis.z
	_kill_chain()
	_chain_fx = ChainFx.shoot(get_parent(), _chain_from(), t if t else camera.global_position + fwd * float(_sp.reach),
			0.12, 0.3, 0.2)
	if t == null:
		_yank_missed = true
		return
	var to := t.global_position - global_position
	to.y = 0
	var r = t.take_hit(_sp_info(float(_sp.damage), {"pull": float(_sp.pull), "push": 0.0, "lift": 0.0, "react": "stagger"}),
			to.normalized() if to.length() > 0.01 else fwd, self)
	_yank_result(str(r), t)


## 사슬이 걸렸는지 (온라인은 상대 컴퓨터가 정해서 나중에 알려 준다: on_special_result)
func _yank_result(r: String, t: Node3D) -> void:
	match r:
		"hit", "guard_broken", "wrong_guard":
			_yank_body = t
			_yank_t = 0.0
			_attack_timer = maxf(_attack_timer, float(_sp.slash_at) + 0.1)
			combat_event.emit("걸렸다!", Color(1.0, 0.8, 0.4))
			_shake = 0.4
		"pending":
			pass
		_:
			_yank_missed = true
			combat_event.emit("빗나감!", Color(1.0, 0.6, 0.4))


func _yank_update(delta: float) -> void:
	if _yank_body == null or _yank_done:
		return
	_yank_t += delta
	if _yank_t < float(_sp.slash_at) or not is_instance_valid(_yank_body):
		return
	_yank_done = true
	_already_hit.clear()
	_kill_weapon_tween()
	_weapon_tween = create_tween()
	_tween_pose(_weapon_tween, MoveSet.MOVES.slash3.fp.strike, 0.12, Tween.TRANS_EXPO, Tween.EASE_OUT)
	_play(_wsnd("swing_heavy"))
	_roll = deg_to_rad(8.0)
	var to := _yank_body.global_position - global_position
	to.y = 0
	var dir := to.normalized() if to.length() > 0.01 else -transform.basis.z
	var r = _yank_body.take_hit(_sp_info(float(_sp.slash_damage) + randi_range(-1, 1)), dir, self)
	if str(r) in ["hit", "guard_broken", "wrong_guard"]:
		Fx.impact(get_parent(), _yank_body.global_position + Vector3(0, 1.3, 0), dir + Vector3.UP * 0.3, Color(0.75, 0.1, 0.08), 22)
		_on_hit_landed(true)
		combat_event.emit("낚아채기!", Color(1.0, 0.85, 0.45))


## 온라인: 필살기가 상대 컴퓨터에서 어떻게 됐나 (NetMatch 가 부른다)
func on_special_result(r: String, body: Node3D) -> void:
	if sm.state != "special" or _sp.get("effect", "") != "yank" or _yank_body != null or _yank_missed:
		return
	_yank_result(r, body)


## 유도 화살 한 발: 비스듬히 하늘로 쏘아 올리면 상대를 쫓아 휜다
func _fire_volley(i: int, count: int) -> void:
	var t := _special_target(60.0)
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var near := Weapons.volley_near(global_position.distance_to(t.global_position) if t else 99.0)
	var a := lerpf(-float(_sp.spread) * 0.5, float(_sp.spread) * 0.5, float(i) / float(maxi(count - 1, 1))) * near
	var dir := (fwd.rotated(Vector3.UP, deg_to_rad(a)) + Vector3.UP * float(_sp.rise) * near).normalized()
	var from := camera.global_position + fwd * 0.5 + Vector3.UP * 0.1
	var info := _sp_info(float(_sp.damage), {"shot": "arrow"})
	Projectile.launch(get_parent(), from, dir, float(_sp.speed), info, self, t, float(_sp.homing) / near)
	_bow_nock_t = 0.08
	_play("arrow_release", 1.0 + i * 0.04, -3.0)
	_kick.x += deg_to_rad(-0.8)
