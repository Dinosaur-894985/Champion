class_name BodyRig
extends Node3D
## 3인칭 결투사 몸 (로우폴리)과 몸 움직임.
##
## 겉모습: 빌드(CharacterBuild)를 보고 만든다.
##   무기 → 옷차림 (한손검 기사, 대검 중갑, 쌍단검 두건, 창 비늘 갑옷, 봉 도복, 수리검 복면, 맨몸 격투복)
##   색/피부/머리 → 빌드의 color, skin, hair
##   몸집 → 힘과 체력이 높으면 어깨가 넓고 팔다리가 굵다, 민첩이 높으면 날렵하다
##
## 움직임은 세 겹(레이어)으로 나눠서 각자 계산한 뒤 합친다.
##   1) 아래 몸: 걷기, 옆걸음, 뒷걸음, 대시, 발차기 — 움직이는 방향과 빠르기, 지금 동작이 정한다
##   2) 위 몸: 팔과 무기 자세, 허리 비틀기, 숙이기 — 지금 하는 행동(공격/막기)이 정한다
##      두 손 무기(대검, 창, 봉)는 왼손이 자루를 따라 잡는다 (두 마디 팔 IK)
##   3) 덧붙이는 흔들림: 맞았을 때 젖혀짐, 힘 모을 때 떨림, 숨쉬기, 천자락 흔들림
## 그래서 "걸으면서 베기", "옆으로 대시하며 막기", "공격하다 움찔" 같은 조합이 따로 만들지 않아도 된다.

const WALK_REF_SPEED := 3.9
const UPPER := 0.3        # 위팔 길이
const FORE := 0.3         # 아래팔 길이 (손목까지)
# 실제 팔다리 길이 (고품질 몸이면 모델 비율을 따른다)
var _upper := UPPER
var _fore := FORE
var _thigh := 0.44
var _shin := 0.47
## 고품질 몸 (Quaternius 모델). 없으면 예전 도형 몸
var _skin: SkinModel
## 믹사모 몸 동작 (고품질 몸일 때만). null 이면 예전 코드 움직임
var _mo: MocapLayer
var _ankle_l: Node3D
var _ankle_r: Node3D
var _mo_nodes: Array = []

var blade_tip: Node3D
var blade_tip_l: Node3D        # 왼손 끝 (쌍단검/수리검/맨몸의 왼 주먹, 사슬낫 쇠뭉치). 없으면 null
var bow_model := {}            # 활: 시위 (Weapons.set_bow_draw)
## 활 시위 당기기 자세 (0~1, Duelist 가 넣는다). 0 보다 크면 국궁처럼: 활을 왼손으로 옮겨 앞팔을 쭉 뻗어 세워 들고,
## 오른손이 시위를 잡아 얼굴 옆을 지나 귀 뒤까지 당긴다 (팔꿈치는 어깨 높이로 뒤에)
var bow_draw := 0.0
var _bow_amt := 0.0
var _bow_pull := 0.0
var _bow_holder: Node3D
var _bow_in_left := false
## 몸통 기준 자리: 앞팔 손(활 손잡이), 시위를 잡는 처음 자리(활 앞), 끝까지 당긴 자리(귀 뒤)
const BOW_L_HAND := Vector3(-0.16, 0.44, -0.6)
const BOW_R_START := Vector3(-0.1, 0.45, -0.42)
const BOW_R_ANCHOR := Vector3(0.05, 0.56, 0.1)
const BOW_SIDE_TURN := -0.7     # 옆으로 서는 몸통 돌림 (라디안, 왼어깨가 앞으로)
var foot_tip: Node3D           # 오른발 끝과 발목 (발차기 빛 자취)
var foot_base: Node3D
var blade_mat: StandardMaterial3D
## 들고 있는 무기 (Weapons.WEAPONS). 씬에 넣기 전에 정한다.
var weapon := "sword"
## 겉모습을 정하는 빌드. 없으면 기본 모습.
var build: CharacterBuild

# 부품
var _hips: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _arm_r: Node3D
var _elbow_r: Node3D
var _wrist: Node3D
var _arm_l: Node3D
var _elbow_l: Node3D
var _wrist_l: Node3D
var _torso: Node3D
var _head: Node3D
var _grip2: Node3D            # 두 손 무기: 왼손이 잡을 자리
## 손에 든 것을 붙이는 자리 (손목 노드의 자식). 고품질 몸이면 매 프레임 모델의 진짜 손뼈 자리로 옮긴다:
## 허리·어깨가 돌면 모델 손이 관절 노드보다 몇 cm 어긋나서, 무기가 손에서 떨어져 보이던 것을 고친다
var _hand_r: Node3D
var _hand_l: Node3D
var _hand_base: Array = []     # 손 자리의 원래 transform (손목 기준) [오른, 왼]
var _hand_cal: Array = []      # 쉬는 자세에서 (손목 노드 → 손뼈) 의 역 [오른, 왼]
var _hand_bone: Array = []
var _lgrip_err := Vector3.ZERO # 왼손: 모델 손이 관절 노드에서 어긋난 만큼 (몸통 기준). 자루 잡을 때 빼 준다
## 쥔 주먹 속 자루 자리 (손뼈 줄기에서 손가락 쪽으로, 오른손 기준. 왼손은 x 를 뒤집는다).
## 모델 손가락 마디 가운데를 재서 정했다 — 예전엔 자루가 주먹 옆으로 비껴 지나가 손과 무기가 떨어져 보였다
const FIST_IN := Vector3(-0.019, -0.022, 0.0)
var _lgrip_sgn := 1.0          # 두 손 무기 왼손 쥐는 방향 (프레임마다 뒤집히지 않게 기억)
var _flaps: Array[Node3D] = [] # 천자락 (움직임에 따라 흔들린다)
var _flash_mat: StandardMaterial3D
var _body_meshes: Array[MeshInstance3D] = []

# 2) 위 몸 목표 자세
var _shoulder_target := Vector3(55, -15, 0)
var _wrist_target := Vector3.ZERO
var _elbow_target := 0.15
var _twist_target := 0.0
var _lean_target := 0.0
var _pose_speed := 12.0
var _hand := ""                # 맨몸: 이번 동작을 어느 손으로 ("l", "r", "both")
var _l_shoulder := Vector3(20, 0, -12)
var _l_elbow := 0.4
var _hold_cache := {}            # hold_pose 계산 결과 (무기마다 한 번)

# 3) 덧붙이는 흔들림
var _kick := Vector3.ZERO        # 맞아서 젖혀진 각도 (라디안)
var _kick_vel := Vector3.ZERO
var tremble := 0.0               # 0~1, 힘 모을 때 떨림
var reach := 0.0                 # 0~1, 잡으려고 손을 앞으로 뻗기
var cast := 0.0                  # 0~1, 스킬을 쓰며 왼손을 앞으로 내민다 (시간 감속, 표식, 반사 방벽, 분신)
var _flash := 0.0
var tint := Color(0, 0, 0, 0)    # 스킬 빛 (a 가 0 이면 없음): 시간 감속에 걸리면 푸르게, 질주 모드면 금빛
var xray := false                # 표식: 붉게 빛나고
var xray_hidden := false         # 벽에 가려 있으면 붉은 그림자가 벽 너머로 보인다
var _tint_mat: StandardMaterial3D
var _xray_mat: StandardMaterial3D
var _overlay_now: Material = null
var _xray_ghost: MeshInstance3D

var _walk_phase := 0.0
var _dash_amt := 0.0
var _dash_local := Vector3.ZERO
var _reach_amt := 0.0
var _cast_amt := 0.0
var low := 0.0                   # 0~1, 낮게 미끄러지기 (다리 베기)
var _low_amt := 0.0
## 발차기: 0 = 없음, 0.5 = 무릎을 접어 올림, 1 = 뻗음. 종류는 kick_style ("kick", "kick_round", "kick_low")
var leg_kick := 0.0
var kick_style := "kick"
var _leg_kick_amt := 0.0
var frozen := false              # 쓰러진 뒤에는 움직임을 멈춘다
## 애니풍 몸놀림 (AnimStyle 표). 공중에 떠 있는지와 위아래 빠르기는 몸 주인(Duelist)이 알려 준다
var airborne := false
var vy := 0.0
var _neutral := true             # 지금 서 있는 자세(공격/막기 아님)인가
var _air_amt := 0.0
var _run_amt := 0.0
# 공격 몸놀림: 준비(움츠리기)와 휘두르기(앞발 내딛기, 허리가 먼저 돌고 팔이 따라오며 끝에서 조금 더 지나가기)
var _coil := 0.0                 # 0~1 준비 자세로 움츠린 정도
var _coil_target := 0.0
var _strike_amt := 0.0           # 휘두르는 순간 1 → 0.4초 동안 줄어든다
var _strike_over := Vector3.ZERO # 휘두른 끝에서 더 지나가는 어깨 각도
var _twist_cur := 0.0
# 무기마다 다른 휘두르기 무게 (FpFeel.BODY)
var _swf := {}                    # 지금 무기의 값
var _wind_t := -1.0               # 준비 자세를 시작한 뒤 지난 시간 (음수면 준비 중 아님)
var _wind_len := 0.0              # 준비 시간 (지시한 빠르기에서 거꾸로 셈)
var _strike_decay := 2.5
var _was_attack := false
var _lean_cur := 0.0
var _roll_cur := 0.0
# 착지: 무릎으로 받아 내려앉았다 일어선다
var _land := 0.0
var _land_power := 0.0
var _was_air := false
var _air_time := 0.0
var _stance_amt := 1.0
var _flip_t := -1.0              # 0~1 동안 공중제비. 음수면 없음
var _flip_turns := 1.0
var _t := 0.0
var _flap_sway := Vector3.ZERO
## 가만히 서 있으면 조금 뒤 무기마다 전투 대기 동작을 한 번 보여 준다 (AnimStyle "show")
const SHOW_AFTER := 3.5
const SHOW_LEN := 2.2
var _still := 0.0
var _show_t := -1.0              # 0~SHOW_LEN 동안 보여 주는 중. 음수면 없음
var _show_kind := ""
var _wrist_eul := Vector3.ZERO   # 오른손목 자세 (덧붙이는 돌리기를 빼고)
var _show_spin := 0.0            # 이번 프레임 손목 돌리기 (라디안, 아래팔 축)
var _show_spin_l := 0.0
var _show_free_left := false
var _twist_target_add := 0.0
var _show_jab := false
var _wrist_l_eul := Vector3.ZERO     # 두 손 무기를 한 손으로 돌리는 동안 왼손을 뗀다
## 관절 범위와 몸·무기 관통 막기 (BodyLimits)
var _limits: BodyLimits
var _holder_r: Node3D            # 오른손 무기 (손 노드의 자식)
var _holder_l: Node3D            # 왼손 무기 (쌍단검·수리검)
var _holder_base := [Transform3D(), Transform3D()]
var _seg := [[], []]             # 무기 길이 방향 선분 (손 노드 기준) [오른, 왼]
# 지난 프레임에 보여 준 (몸 밖) 어깨·손목 자세 (오른·왼). 다음 프레임은 여기서 동작 쪽으로 옮겨 간다
var _corr := [Basis(), Basis(), Basis(), Basis()]   # 지난 프레임에 밀어낸 만큼 (어깨, 손목 × 오른·왼)
var _anim_a := [Basis(), Basis()]   # 이번 프레임 밀기 전 어깨·손목 (다시 고칠 때 기준)
var _anim_w := [Basis(), Basis()]
var _fix_dt := 1.0 / 60.0
var _hand_sm := [Transform3D(), Transform3D()]   # 무기 든 손 자리 (모델 손을 천천히 따라간 값)
var _hand_sm_ok := [false, false]
const HAND_FOLLOW := 0.2
# 아래로 내리치며 허리를 숙이는 공격 자세: 숙인 만큼 팔을 몸 기준으로 들고(LOW_RAISE), 팔은 몸 기준 LOW_MIN_X 도 아래로는 안 내린다.
# 휘두른 끝을 지나가는 것도 LOW_OVER_MIN 도까지만 (그보다 아래면 팔·무기가 몸을 가로질러 막기가 반대편으로 휙 넘어갔다)
## 한 손 무기 옆 휘두르기 준비 자세: 팔을 드는 만큼(도), 옆으로 벌린 정도 비율, 팔꿈치 굽힘
const WIND_RAISE := -12.0
const WIND_YAW := 0.85
const WIND_ELBOW := 0.85
## 두 손 무기 공격: 팔을 옆으로 벌리는 정도 (나머지는 허리 비틀기로), 허리로 옮기는 비율, 팔꿈치 최소 굽힘
const TWO_HAND_YAW := 0.4
const TWO_HAND_TWIST := 0.35
const TWO_HAND_ELBOW := 0.55
const LOW_RAISE := 1.0
const LOW_OVER_MIN := 55.0
const LOW_MIN_X := 45.0
const CORR_EASE := 8.0             # 밀어낸 것을 푸는 빠르기 (1초에)
var _push := [Vector3.ZERO, Vector3.ZERO]   # 이번 프레임 처음 밀어낸 방향 (무기가 몸을 가로지를 때 좌우로 왔다 갔다 하지 않게)
var _arm_r_eul := Vector3(55, -15, 0)   # 오른팔 움직임 상태 (어깨 오일러, 도) — 관통 막기로 고친 값은 여기 안 들어간다
var _elbow_r_ang := 0.15
var _grip_last := []             # 왼손 자루 쥐기 지난 답 [자루 자리, 자루 방향, [어깨, 팔꿈치, 손목]]
var _gripping := false           # 이번 프레임 왼손이 두 손 무기 자루를 잡았나
var _spin_kind := ""             # 손 안에서 무기를 돌리는 중 ("twirl", "spin")
var _spin_env := 0.0
var audit_note := ""
## 점검용: 끄면 관절 범위·관통 막기를 하지 않는다 (전후 비교, 실행 인자 limits=off)
static var limits_on := not OS.get_cmdline_user_args().has("limits=off")
## 서 있기: 믹사모 복싱 대기 동작(통통 튀는 것) 대신 코드로 만든 차분한 자세 (0~1 섞는 정도)
const CALM_STANCE := 1.0

# 몸집 (빌드에서)
var _w := 1.0      # 몸통 굵기
var _sw := 1.0     # 어깨 너비
var _limb := 1.0   # 팔다리 굵기


func _ready() -> void:
	if build == null:
		build = CharacterBuild.new()
		build.weapon = weapon
	# 몸은 상자 모서리를 크게 둥글려 매끈한 인형처럼 (scripts/lowpoly.gd)
	var old_round := LowPoly.round_scale
	LowPoly.round_scale = 0.42
	_build()
	LowPoly.round_scale = old_round
	# 표식용 붉은 그림자 (몸 조각 목록에 들지 않게 다 만든 뒤에 붙인다)
	_xray_ghost = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.8
	cap.radial_segments = 12
	cap.rings = 4
	_xray_ghost.mesh = cap
	_xray_ghost.position.y = 0.92
	_xray_ghost.material_override = _xray_mat
	_xray_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_xray_ghost.visible = false
	add_child(_xray_ghost)


# ---------------- 자세 지시 ----------------

## pose = [어깨 회전(도), 손목 회전(도), 허리 비틀기, 숙이기, (팔꿈치 굽힘, 라디안)]
## hand: 맨몸 격투에서 어느 손으로 하는 동작인가 ("l", "r", "both"). 무기 동작이면 비워 둔다.
var _shield_mode := "cover"   # 방패 든 왼팔이 지금 할 일 (AnimStyle shield 표의 이름)

func set_pose(pose: Array, speed: float = 12.0, hand: String = "") -> void:
	_hand = hand
	_pose_speed = speed
	var p := pose
	var st := AnimStyle.get_style(weapon)
	var prev_shoulder := _shoulder_target
	_neutral = pose == MoveSet.BODY_POSES.guard
	var is_attack := not _neutral and not MoveSet.BODY_POSES.values().has(pose)
	_swf = FpFeel.body(weapon)
	_coil_target = 0.0
	_wind_t = -1.0
	if is_attack and speed >= 25.0:
		# 휘두르기: 앞발을 내딛고 허리부터 돈다. 팔은 끝 자세를 조금 지나갔다가 돌아온다
		_strike_amt = 1.0
		_strike_decay = float(_swf.settle)
		_pose_speed = speed * float(_swf.snap)   # 단검은 휙, 망치는 묵직하게
	elif is_attack:
		_coil_target = 1.0   # 준비: 무릎을 굽혀 움츠린다
		_wind_t = 0.0
		_wind_len = 2.5 / maxf(speed, 0.1)
		_pose_speed = speed * float(_swf.wind)
	elif _was_attack and _neutral:
		_pose_speed = speed * float(_swf.back)   # 기본 자세로 돌아가는 빠르기도 무게에 따라
	_was_attack = is_attack
	if weapon == "shield":
		_shield_mode = "cover"
		for g in ["block", "block_high", "block_mid"]:
			if pose == Weapons.body_pose(weapon, g):
				_shield_mode = g
		if hand == "l":
			_shield_mode = "bash" if speed >= 25.0 else "wind"
	if _neutral and st.has("hold"):
		p = hold_pose(st.hold)   # 손 위치와 무기 방향으로 정한 자세 (오른팔 IK)
	elif _neutral and not (st.guard as Array).is_empty():
		p = st.guard   # 무기마다 다른 애니풍 기본 자세
	elif not _neutral and not MoveSet.BODY_POSES.values().has(pose):
		# 공격 자세: 허리 비틀기와 숙이기를 더 크게 (팔 방향은 그대로라 공격 방향은 똑같이 읽힌다)
		p = pose.duplicate()
		var amp := float(st.amp)
		p[2] = float(p[2]) * amp
		if _wind_t >= 0.0:
			p[2] = float(p[2]) * (1.0 + float(_swf.raise))   # 준비: 허리를 더 비틀어 힘을 모은다
		p[3] = float(p[3]) * lerpf(1.0, amp, 0.6)
	if weapon == "fists" and p.size() < 5:
		p = _fist_stance(p)
		if hand == "":
			_hand = "both"
	if is_attack and _wind_t >= 0.0 and _grip2 == null and weapon != "fists" and p.size() < 5 \
			and absf((p[0] as Vector3).y) > 50.0 and (p[0] as Vector3).x < 130.0:
		# 한 손 무기 옆 휘두르기 준비: 팔을 옆으로 쭉 편 T 자세 대신, 팔꿈치를 굽히고 무기를 조금 들어
		# 어깨 뒤로 감아 둔다 (휘두를 때 팔을 쭉 펴며 뻗는다). 공격 방향은 그대로
		p = p.duplicate()
		var sh: Vector3 = p[0]
		sh.x += WIND_RAISE
		sh.y *= WIND_YAW
		p[0] = sh
		p.append(WIND_ELBOW)
	_shoulder_target = p[0]
	if _grip2 != null and is_attack and p.size() < 6:
		# 두 손 무기 공격: 칼처럼 팔을 옆으로 쭉 펴면 왼손이 자루에 못 닿는다.
		# 팔은 몸 앞쪽에 두고 (옆으로 벌린 만큼의 일부만), 나머지는 허리를 더 비틀어 같은 쪽으로 휘두른다.
		# 팔꿈치를 조금 굽혀 두 손이 가슴 앞에 모이게
		p = p.duplicate()
		var sh: Vector3 = p[0]
		var keep_y := sh.y * TWO_HAND_YAW
		p[2] = float(p[2]) + deg_to_rad(sh.y - keep_y) * TWO_HAND_TWIST
		sh.y = keep_y
		p[0] = sh
		while p.size() < 5:
			p.append(0.12)
		p[4] = maxf(float(p[4]), TWO_HAND_ELBOW)
		_shoulder_target = sh
	if _grip2 != null and _shoulder_target.x < 150.0 and p.size() < 6:
		# 두 손 무기: 오른손을 몸 가운데로 당겨 왼손이 자루에 닿게 한다
		_shoulder_target += Vector3(0, 0, -22)
	var low_end := is_attack and weapon != "fists" and _shoulder_target.x < 70.0 and float(p[3]) > 0.15
	if low_end:
		# 아래로 내리치며 허리를 크게 숙이는 끝 자세: 숙인 만큼 팔을 몸 기준으로 들어
		# (세상 기준 무기 방향은 비슷하게) 가슴·배·허벅지가 팔과 무기를 덮치지 않게
		_shoulder_target.x = maxf(_shoulder_target.x + rad_to_deg(float(p[3])) * LOW_RAISE, LOW_MIN_X)
	_strike_over = Vector3.ZERO
	if is_attack and speed >= 25.0:
		var sweep := _shoulder_target - prev_shoulder
		_strike_over = sweep.limit_length(120.0) * float(st.get("follow", 0.2)) * 0.6 * float(_swf.over)
		if low_end:
			# 지나가는 만큼도 몸 쪽(아래)으로는 조금만
			_strike_over.x = maxf(_strike_over.x, LOW_OVER_MIN - _shoulder_target.x)
	_wrist_target = p[1]
	_twist_target = p[2]
	_lean_target = p[3]
	_elbow_target = float(p[4]) if p.size() > 4 else (0.12 if weapon != "fists" else 1.9)


## 맨몸: 무기용 자세(막기, 기본)를 두 주먹을 든 자세로 바꾼다. 팔을 높이 드는 자세(매달리기 등)는 그대로.
func _fist_stance(p: Array) -> Array:
	var sh: Vector3 = p[0]
	if sh.x > 120.0 or sh.x < 30.0:
		return [sh, Vector3.ZERO, p[2], p[3], 0.35]
	var high := sh.x > 75.0   # 막기
	return [Vector3(60.0 if high else 42.0, 0, -22.0 if high else -14.0), Vector3.ZERO, p[2] * 0.5, p[3], 2.15 if high else 1.95]


## 맞았을 때 젖혀지기. local_dir: 몸 기준으로 맞은 힘의 방향, strength: 1 = 움찔, 2.4 = 크게 휘청
func hit_kick(local_dir: Vector3, strength: float) -> void:
	stop_emote()
	# 동작이 있으면 젖혀짐은 조금만 (맞는 동작이 몸을 크게 움직인다)
	var amt := 0.45 if _mo != null else 1.0
	_kick_vel += Vector3(-local_dir.z * 0.9 - 0.4, 0.0, local_dir.x * 0.8) * strength * 7.0 * amt
	_flash = 1.0
	if _mo != null:
		_mo.hit(strength)


func dash_pulse(local_dir: Vector3) -> void:
	_dash_amt = 1.0
	_dash_local = local_dir


func glow(color: Color, energy: float) -> void:
	blade_mat.emission = color
	blade_mat.emission_energy_multiplier = energy


func glow_energy() -> float:
	return blade_mat.emission_energy_multiplier


func flash(amount: float = 1.0) -> void:
	_flash = amount


# ---------------- 매 프레임 합치기 ----------------

## local_vel: 몸 기준 이동 속도 (x 오른쪽, z 뒤쪽)
func animate(delta: float, local_vel: Vector3) -> void:
	_emote_tick(delta, local_vel)
	if _mo != null and _mo.full_active():
		_animate_full(delta)
		return
	if frozen:
		return
	_t += delta
	var k := clampf(delta * _pose_speed, 0, 1)

	# 1) 아래 몸: 앞뒤로는 다리를 흔들고 무릎을 굽히며, 옆으로는 다리를 벌리며 게걸음
	var speed := Vector2(local_vel.x, local_vel.z).length()
	_walk_phase += delta * speed * 3.2
	var amt := clampf(speed / WALK_REF_SPEED, 0.0, 1.0)
	var fwd_part := 0.0
	var side_part := 0.0
	if speed > 0.05:
		fwd_part = -local_vel.z / speed
		side_part = local_vel.x / speed
	var st := AnimStyle.get_style(weapon)
	_run_amt = lerpf(_run_amt, clampf((speed - 4.6) / 2.0, 0.0, 1.0), clampf(delta * 6.0, 0, 1))
	_air_amt = lerpf(_air_amt, 1.0 if airborne else 0.0, clampf(delta * (10.0 if airborne else 16.0), 0, 1))
	# 달리면 다리를 더 크게 휘두르고 무릎을 높이 든다
	var swing := sin(_walk_phase) * amt * lerpf(0.6, 0.95, _run_amt)
	_dash_amt = maxf(_dash_amt - delta * 4.0, 0.0)
	var d := _dash_amt * _dash_amt
	var fa := absf(fwd_part)
	_leg_l.rotation.x = swing * fa - _dash_local.z * d * 0.6
	_leg_r.rotation.x = -swing * fa + _dash_local.z * d * 0.3
	var step := sin(_walk_phase) * amt * side_part * 0.3
	_leg_l.rotation.z = -step - d * 0.35
	_leg_r.rotation.z = step + d * 0.35
	# 발을 들 때 무릎이 굽는다
	var knee_amp := lerpf(0.9, 1.7, _run_amt)
	_knee_l.rotation.x = -maxf(0.0, sin(_walk_phase + 0.9)) * amt * knee_amp - 0.06
	_knee_r.rotation.x = -maxf(0.0, -sin(_walk_phase + 0.9)) * amt * knee_amp - 0.06
	# 착지: 공중에 잠깐이라도 있다가 내려오면 떨어진 빠르기만큼 무릎으로 받는다
	if airborne:
		_air_time += delta
		_land_power = clampf(-vy / 9.0, 0.3, 1.0)
	var landed := 0.0
	if not airborne and _was_air and _air_time > 0.12:
		_land = _land_power
		landed = _land_power
		_air_time = 0.0
	if not airborne:
		_air_time = 0.0
	_was_air = airborne
	_land = maxf(_land - delta * 3.0, 0.0)
	var land_k := _land * _land * (3.0 - 2.0 * _land)
	# 공격: 준비 때 움츠리고, 휘두를 때 앞발을 내딛으며 낮아진다
	_coil = lerpf(_coil, _coil_target, clampf(delta * 8.0, 0, 1))
	_strike_amt = maxf(_strike_amt - delta * _strike_decay, 0.0)
	var stk := _strike_amt * _strike_amt * float(_swf.get("stomp", 1.0))
	if _wind_t >= 0.0:
		_wind_t += delta
	# 서 있을 때: 다리를 벌리고 앞뒤로 엇갈려 무릎을 굽힌 자세 (걸을수록 걷기 동작으로 바뀐다)
	_stance_amt = lerpf(_stance_amt, 1.0 - amt, clampf(delta * 8.0, 0, 1))
	var sta: Dictionary = st.stance
	var drop := (float(sta.crouch) + 0.05 * _coil + 0.07 * stk) * _stance_amt + 0.17 * land_k
	var w_ik := maxf(_stance_amt, land_k)
	if _mo != null:
		w_ik = 0.0
	if w_ik > 0.01:
		var stag := float(sta.stagger) + 0.1 * _coil * _stance_amt
		_leg_ik(_leg_l, _knee_l, -stag * 0.5 - 0.2 * stk * _stance_amt, drop, w_ik)
		_leg_ik(_leg_r, _knee_r, stag * 0.5 + 0.05 * stk * _stance_amt, drop, w_ik)
		# 다리를 어깨너비보다 조금 넓게 벌리고 무릎은 바깥쪽을 향하게 (안짱다리로 보이지 않게)
		var spread := float(sta.spread) + 0.07
		_leg_l.rotation.z -= spread * w_ik
		_leg_r.rotation.z += spread * w_ik
		_leg_l.rotation.y = 0.25 * w_ik
		_leg_r.rotation.y = -0.25 * w_ik
	elif _mo == null:
		_leg_l.rotation.y = 0.0
		_leg_r.rotation.y = 0.0
	if _mo != null:
		# 믹사모 동작: 서 있기, 걷기/달리기, 점프, 착지, 맞기가 다리와 엉덩이를 정한다
		_mo.update(delta, local_vel, airborne, vy, landed, low)
		_mo.apply_lower(_mo_nodes)
		_calm_lower(_calm_w(), sta, drop)
		# 휘두를 때 앞발 내딛기는 그 위에 살짝 얹는다
		var sw := 0.6 * stk * _stance_amt * (1.0 - _air_amt) * (1.0 - _mo.busy())
		if sw > 0.01:
			var dr := 0.07 * stk
			_leg_ik(_leg_l, _knee_l, -float(sta.stagger) * 0.5 - 0.2 * stk, dr, sw)
			_leg_ik(_leg_r, _knee_r, float(sta.stagger) * 0.5 + 0.05 * stk, dr, sw)
	# 공중: 앞 무릎을 끌어올리고 뒷다리는 접는다. 떨어질 때는 착지하려고 다리를 내린다
	if _air_amt > 0.01 and _mo == null:
		var fall := clampf(-vy / 6.0, 0.0, 1.0)
		var tuck := lerpf(1.0, 0.45, fall)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 1.25 * tuck, _air_amt)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -1.9 * tuck, _air_amt)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.35 + 0.4 * (1.0 - tuck), _air_amt)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -1.3 * tuck - 0.1, _air_amt)
		_leg_l.rotation.z = lerpf(_leg_l.rotation.z, -0.12, _air_amt)
		_leg_r.rotation.z = lerpf(_leg_r.rotation.z, 0.12, _air_amt)
	# 발차기: 무릎을 접어 올렸다가(0.5) 뻗는다(1)
	_leg_kick_amt = lerpf(_leg_kick_amt, leg_kick, clampf(delta * 20.0, 0, 1))
	if _leg_kick_amt > 0.01:
		var chamber := clampf(_leg_kick_amt * 2.0, 0.0, 1.0)
		var extend := clampf(_leg_kick_amt * 2.0 - 1.0, 0.0, 1.0)
		var hip_x := 1.45
		var hip_z := 0.0
		match kick_style:
			"kick_round":
				hip_x = 1.25
				hip_z = 0.85
			"kick_low":
				hip_x = 0.9
				hip_z = 0.55
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, hip_x, chamber)
		_leg_r.rotation.z = lerpf(_leg_r.rotation.z, hip_z, chamber)
		_knee_r.rotation.x = lerpf(-2.1, -0.05, extend) * chamber + _knee_r.rotation.x * (1.0 - chamber)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -0.15, chamber)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.25, chamber)

	# 2) 위 몸: 팔과 허리를 목표 자세로
	var sh_t := _shoulder_target
	var wr_t := _wrist_target
	var el_t := _elbow_target
	var run_arm := _run_amt * (1.0 if _neutral else 0.0) * (1.0 - _air_amt)
	if run_arm > 0.01:
		# 달리기 팔: 무기마다 다르게 (뒤로 젖히기 / 어깨에 메기 / 낮게 겨누기)
		var rp: Array = RUN_ARMS.get(str(st.run), RUN_ARMS.back)
		if st.has("run_hold"):
			var hp := hold_pose(st.run_hold)
			rp = [hp[0], hp[1], hp[4]]
		# 두 팔을 걸음에 맞춰 앞뒤로 힘차게 흔든다 (오른팔은 왼다리와 함께 앞으로)
		var pump := Vector3(sin(_walk_phase) * 38.0, 0, 0) if str(st.run) == "back" and not st.has("run_hold") else Vector3(sin(_walk_phase) * 6.0, 0, 0)
		sh_t = sh_t.lerp(rp[0] + pump, run_arm)
		wr_t = wr_t.lerp(_wrist_ok(rp[1]), run_arm)
		el_t = lerpf(el_t, float(rp[2]), run_arm)
	elif _neutral:
		# 걸을 때 무기 든 팔도 조금 흔든다
		sh_t.x += sin(_walk_phase) * 9.0 * amt * (1.0 - _air_amt)
	var show := _idle_show(delta, speed)
	if show.size() > 0:
		var sk: float = show[0]
		sh_t = sh_t.lerp(show[1], sk) if show[1] != null else sh_t + (show[2] as Vector3) * sk
		el_t = lerpf(el_t, float(show[3]), sk) if show[3] != null else el_t
		_twist_target_add = float(show[4]) * sk
	else:
		_twist_target_add = 0.0
	if _strike_amt > 0.0:
		# 휘두른 끝을 조금 지나갔다가 돌아온다
		sh_t += _strike_over * sin((1.0 - _strike_amt) * PI)
	# 움직임 상태는 따로 둔다 (관통 막기로 고친 자세가 다음 프레임 움직임에 섞여 들어가 흔들리지 않게)
	_arm_r_eul = _arm_r_eul.lerp(sh_t, k)
	_arm_r.rotation_degrees = _arm_r_eul
	_wrist_eul = _wrist_eul.lerp(wr_t, k)
	_wrist.transform.basis = Basis.from_euler(_wrist_eul * (PI / 180.0)) * Basis(Vector3.UP, _show_spin if _spin_kind == "" else 0.0)
	_spin_holders()
	_elbow_r_ang = lerpf(_elbow_r_ang, el_t, k)
	_elbow_r.transform.basis = Basis(Vector3.RIGHT, _elbow_r_ang)
	var tk := clampf(delta * 10.0, 0, 1)
	var lean := -_lean_target - d * (-_dash_local.z) * 0.25 - float(st.lean) * _run_amt * (1.0 - _air_amt) \
			- 0.18 * _air_amt - 0.14 * stk - 0.22 * land_k + 0.04 * _coil \
			- 0.07 * _stance_amt * (1.0 - _air_amt)   # 싸울 자세: 살짝 앞으로 숙인다
	# 서 있으면 무게를 좌우로 천천히 옮기고, 걸으면 디딘 발 쪽으로 기운다
	var roll := -d * _dash_local.x * 0.3 + sin(_t * 1.3) * 0.025 * _stance_amt \
			+ sin(_walk_phase) * 0.045 * amt * (1.0 - _air_amt)
	if _mo != null:
		# 서 있기·달리기·공중·착지의 몸 기울기는 동작이 이미 갖고 있다. 공격과 대시 기울기만 얹는다
		lean = -_lean_target - d * (-_dash_local.z) * 0.25 - 0.14 * stk + 0.04 * _coil
		roll = -d * _dash_local.x * 0.3
		# 차분한 서 있기: 살짝 앞으로 숙이고, 무게를 아주 천천히 옮긴다
		var calm_k := _calm_w()
		lean -= 0.06 * calm_k
		roll += sin(_t * 0.9) * 0.012 * calm_k
	if _leg_kick_amt > 0.01:
		lean += _leg_kick_amt * 0.25          # 발을 뻗으면 몸을 뒤로 젖혀 균형을 잡는다
		roll -= _leg_kick_amt * (0.3 if kick_style == "kick_round" else 0.1)

	# 3) 덧붙이는 흔들림: 스프링처럼 젖혀졌다 돌아온다
	_kick_vel += (-_kick * 140.0 - _kick_vel * 14.0) * delta
	_kick += _kick_vel * delta
	var shake := Vector3.ZERO
	var trem := tremble
	if _wind_t >= 0.0 and _wind_len > 0.0:
		# 무거운 무기: 힘을 모으는 끝 무렵 몸이 부르르 떨린다
		trem = maxf(trem, float(_swf.get("tremble", 0.0)) * smoothstep(0.5, 1.0, _wind_t / _wind_len))
	if trem > 0.0:
		var tt := Time.get_ticks_msec() * 0.07
		shake = Vector3(sin(tt * 1.3), sin(tt * 1.7), sin(tt * 2.1)) * trem * 0.035
	var breathe := sin(_t * 2.2) * 0.012 * (1.0 - amt)

	_lean_cur = lerpf(_lean_cur, lean, tk)
	_roll_cur = lerpf(_roll_cur, roll, tk)
	# 휘두를 때는 허리가 팔보다 먼저 돈다 (몸통이 이끌고 팔과 칼이 따라온다)
	_twist_cur = lerpf(_twist_cur, _twist_target + _twist_target_add, clampf(delta * (12.0 + 34.0 * _strike_amt), 0, 1))
	# 걸으면 골반과 어깨가 반대로 비틀린다
	var hip_yaw := -sin(_walk_phase) * lerpf(0.12, 0.2, _run_amt) * amt * fa * (1.0 - _air_amt)
	if _mo != null:
		var tq := _mo.torso_q.slerp(Quaternion.IDENTITY, _calm_w())
		_torso.quaternion = tq * Quaternion.from_euler(Vector3(_lean_cur + _kick.x * 0.4 + breathe, _twist_cur, _roll_cur + _kick.z * 0.4))
	else:
		_hips.rotation.y = hip_yaw
		_torso.rotation.x = _lean_cur + _kick.x * 0.4 + breathe
		_torso.rotation.y = _twist_cur - hip_yaw * 1.7
		_torso.rotation.z = _roll_cur + _kick.z * 0.4
	_head.rotation = Vector3(_kick.x * 0.6 - breathe * 0.5 - _lean_cur * 0.35, -(_torso.rotation.y + hip_yaw) * 0.4, _kick.z * 0.6 - _roll_cur * 0.6)
	_arm_r.rotation += shake
	_emote_body()
	_left_arm(delta)
	_emote_arms()
	if _bow_holder != null:
		_bow_arms(delta)
	# 미끄러질 때: 몸을 낮추고 뒤로 젖히며 한쪽 다리를 앞으로 뻗는다
	_low_amt = lerpf(_low_amt, low, clampf(delta * 12.0, 0, 1))
	var code_low := _low_amt if _mo == null or not _mo.has_slide() else 0.0   # 동작이 있으면 다리·높이는 동작이 정한다
	if code_low > 0.01:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -1.35, _low_amt)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.6, _low_amt)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -1.2, _low_amt)
	# 팔다리를 다 잡은 뒤: 관절 범위 + 몸을 뚫지 않게 (오른팔이 움직였으면 두 손 무기 왼손은 다시 자루를 쥔다)
	if _limits != null and limits_on:
		_limits.update_caps()
	_fix_dt = delta
	_arm_fix(true)
	if _gripping:
		_grip_fix()
	else:
		_arm_fix(false)
	# 가볍게 들썩이며 서는 무기 (맨몸, 수리검)
	var bounce := absf(sin(_t * 5.0)) * float(sta.bounce) * _stance_amt * (1.0 - _air_amt)
	# 걸음마다 몸이 위아래로 들썩인다 (두 발이 엇갈릴 때 가장 높다)
	var bob := (0.5 - absf(sin(_walk_phase))) * lerpf(0.04, 0.08, _run_amt) * amt * (1.0 - _air_amt)
	position = Vector3(0, -code_low * 0.55 + bounce + bob - drop * (1.0 - _air_amt), _kick.x * -0.08)
	if _mo != null:
		# 엉덩이 높낮이는 동작이 정한다 (공격 준비·휘두르기로 낮아지는 것만 얹는다)
		var r := _mo.root
		var calm := _calm_w()
		r = r.lerp(Vector3(0, -drop * 0.6 + breathe * 0.4, 0), calm)
		position = Vector3(r.x, -code_low * 0.55 + r.y - (0.05 * _coil + 0.07 * stk) * 0.6 * (1.0 - calm), r.z + _kick.x * -0.08)
	# 공중제비: 몸 가운데(허리 높이)를 축으로 앞으로 돈다
	var flip := 0.0
	if _flip_t >= 0.0:
		_flip_t += delta / 0.55
		var ft := clampf(_flip_t, 0.0, 1.0)
		flip = -TAU * _flip_turns * (ft * ft * (3.0 - 2.0 * ft))
		if _flip_t >= 1.0 or (not airborne and _flip_t > 0.3):
			_flip_t = -1.0
			flip = 0.0
	rotation.x = code_low * 0.35 + flip
	if flip != 0.0:
		var c := Vector3(0, 0.95, 0)
		position += c - c.rotated(Vector3.RIGHT, flip)

	# 천자락: 움직이는 반대쪽으로 날린다
	_flap_sway = _flap_sway.lerp(Vector3(clampf(-local_vel.z, -8, 8) * 0.09 + amt * 0.12, 0, clampf(local_vel.x, -8, 8) * 0.06), clampf(delta * 6.0, 0, 1))
	var flutter := sin(_t * 9.0) * 0.05 * amt
	for f in _flaps:
		var base: Vector3 = f.get_meta("base")
		var dirn: float = f.get_meta("dir")
		f.rotation = base + Vector3((_flap_sway.x + flutter) * dirn, 0, _flap_sway.z)

	_emote_settle(delta)
	_overlay_and_skin(delta)


## 맞으면 번쩍, 스킬 빛, 그리고 뼈에 옮겨 담기 (매 프레임 마지막)
func _overlay_and_skin(delta: float) -> void:
	# 맞으면 번쩍. 번쩍임이 없을 때는 스킬 빛(표식: 벽 너머로도 보이는 붉은 빛, 느려짐: 푸른 빛)을 덮는다
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 7.0, 0.0)
		_flash_mat.albedo_color.a = _flash * 0.8
	var want: Material = null
	if _flash > 0.0:
		want = _flash_mat
	elif xray:
		_tint_mat.albedo_color = Color(1.0, 0.3, 0.25, 0.1 + 0.05 * sin(_t * 6.0))
		want = _tint_mat
	elif tint.a > 0.0:
		_tint_mat.albedo_color = tint
		want = _tint_mat
	_xray_ghost.visible = xray and xray_hidden and visible
	if xray:
		_xray_mat.albedo_color.a = 0.42 + 0.1 * sin(_t * 6.0)
	if want != _overlay_now:
		_overlay_now = want
		for m in _body_meshes:
			if is_instance_valid(m):
				m.material_overlay = want
	if _skin != null:
		_skin.apply()
		var hand_was: Array = [_hand_r.transform, _hand_l.transform]
		_fix_hands()
		if _hand_moved(hand_was) and _recheck():
			# 모델 손 자리로 옮기니 무기가 몇 cm 움직여 몸에 닿았다: 한 번 더 밀어내고 다시 옮겨 담는다
			_skin.apply()
			_fix_hands()


## 온몸 동작 (쓰러지기, 승리): 팔까지 동작대로. 무기는 손목에 붙어 있어 같이 움직인다
func _animate_full(delta: float) -> void:
	_t += delta
	var r := _mo.apply_full(delta, _mo_nodes)
	position = r
	rotation.x = 0.0
	_overlay_and_skin(delta)


## 승리 동작 (믹사모 동작이 없으면 아무것도 안 한다)
func celebrate() -> void:
	if _mo != null:
		_mo.celebrate()


# ---------------- 감정 표현 (Emote) ----------------

var _emo := ""                   # 하고 있는 표현 ("" = 없음)
var _emo_id := ""                # 마지막 표현 (끝나며 풀리는 동안에도 모양을 안다)
var _emo_t := 0.0
var _emo_w := 0.0                # 0~1 나와 있는 정도
var _emo_shape := ""
var _settle: Array = []          # 온몸 동작이 끝난 순간의 관절 자세: 평소 자세로 부드럽게 넘어간다
var _settle_pos := Vector3.ZERO
var _settle_w := 0.0


## 감정 표현을 한다. 다리는 하던 대로 움직이고(full 인 것만 온몸) 팔·허리·고개만 얹는다
func play_emote(id: String) -> void:
	if frozen or not Emote.has(id) or (Emote.is_full(id) and _mo == null):
		return
	stop_emote()
	_emo = id
	_emo_id = id
	_emo_t = 0.0
	if Emote.is_full(id):
		_emo_w = 0.0
		_mo.play_full(str(Emote.LIST[id].full), 1.0, "victory_idle")


func stop_emote() -> void:
	if _emo == "":
		return
	if Emote.is_full(_emo):
		_mo.stop_full()
		_settle = []
		for n in _mo_nodes:
			_settle.append((n as Node3D).quaternion if n != null else Quaternion.IDENTITY)
		_settle_pos = position
		_settle_w = 1.0
	_emo = ""


func _emote_tick(delta: float, local_vel: Vector3) -> void:
	if _emo != "":
		_emo_t += delta
		var full := Emote.is_full(_emo)
		if _emo_t >= Emote.length(_emo) or not _neutral or cast > 0.0 or reach > 0.0 or low > 0.5 and full \
				or full and (airborne or Vector2(local_vel.x, local_vel.z).length() > 1.0):
			stop_emote()
	if _emo != "" and not Emote.is_full(_emo):
		_emo_w = maxf(Emote.env(_emo, _emo_t), _emo_w - delta * 8.0)
	elif _emo_w > 0.0:
		_emo_t += delta if _emo == "" else 0.0
		_emo_w = maxf(_emo_w - delta * 8.0, 0.0)
	# 손 모양 (왼손에 무기를 쥐고 있으면 그대로)
	if _skin != null and _holder_l == null:
		var want := Emote.shape(_emo_id, _emo_t) if _emo_w > 0.3 else ""
		if want != _emo_shape:
			_emo_shape = want
			_skin.set_hand_shape("l", want if want != "" else HandShapes.for_weapon(weapon, "l"))


## 허리와 고개 (팔보다 먼저: 팔은 몸통을 따라간다)
func _emote_body() -> void:
	if _emo_w <= 0.001:
		return
	var b := Emote.body(_emo_id, _emo_t)
	_torso.quaternion = _torso.quaternion * Quaternion.from_euler(Vector3(-float(b.lean) * (1.0 - 0.55 * _run_amt), float(b.twist), 0) * _emo_w)
	_head.rotation += Vector3(-float(b.nod), -float(b.twist) * 0.8, float(b.tilt)) * _emo_w


func _emote_arms() -> void:
	if _emo_w <= 0.001:
		return
	var e := _emo_w * _emo_w * (3.0 - 2.0 * _emo_w)
	var left := Emote.arm(_emo_id, _emo_t)
	if _emo_id not in ["bow", "laugh"]:
		# 달리며 몸을 숙인 만큼 팔을 되돌려, 흔드는 손과 가리키는 손이 땅으로 처지지 않게 (배에 손을 대는 표현은 그대로)
		var f := transform.basis * _hips.transform.basis * -_torso.transform.basis.z
		var down := clampf(asin(clampf(-f.normalized().y, -1.0, 1.0)), 0.0, 0.9) * 0.85
		var s := _arm_l.position
		left.hand = s + ((left.hand as Vector3) - s).rotated(Vector3.RIGHT, down)
		left.dir = (left.dir as Vector3).rotated(Vector3.RIGHT, down)
		left.side = (left.side as Vector3).rotated(Vector3.RIGHT, down)
	_emote_arm(_arm_l, _elbow_l, _wrist_l, left, e)
	var r := Emote.arm_right(_emo_id, _emo_t)
	if not r.is_empty():
		_emote_arm(_arm_r, _elbow_r, _wrist, r, e)


func _emote_arm(arm: Node3D, elbow: Node3D, wrist: Node3D, hold: Dictionary, e: float) -> void:
	var s := _solve_arm(arm, elbow, wrist, hold, Vector3.DOWN, 48.0, 9, false)
	arm.transform.basis = Basis(Quaternion(arm.transform.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(s[0] * (PI / 180.0))), e))
	elbow.transform.basis = Basis(Vector3.RIGHT, lerpf(elbow.rotation.x, float(s[2]), e))
	wrist.transform.basis = Basis(Quaternion(wrist.transform.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(s[1] * (PI / 180.0))), e))


## 온몸 표현이 끝난 뒤 평소 자세로 부드럽게
func _emote_settle(delta: float) -> void:
	if _settle_w <= 0.0:
		return
	_settle_w = maxf(_settle_w - delta * 5.0, 0.0)
	var e := _settle_w * _settle_w * (3.0 - 2.0 * _settle_w)
	for i in _mo_nodes.size():
		var n: Node3D = _mo_nodes[i]
		if n != null:
			n.quaternion = n.quaternion.slerp(_settle[i], e)
	position = position.lerp(_settle_pos, e)


## 차분한 서 있기를 섞는 정도: 서 있을수록 크고, 넘어지기·막기 깨짐·미끄러지기 동작 중에는 뺀다
func _calm_w() -> float:
	return _stance_amt * (1.0 - _air_amt) * CALM_STANCE * (1.0 - _mo.busy())


## 넘어졌다 일어나기("knockdown"), 막기 깨져 휘청("guard_break"). 동작이 없으면 아무것도 안 한다
func react(kind: String) -> void:
	if _mo != null:
		_mo.react(kind)


## 서 있기를 차분하게: 믹사모 대기 동작 대신 다리를 어깨너비로 벌리고 앞뒤로 엇갈려 무릎을 살짝 굽힌 자세.
## w: 섞는 정도 (서 있을수록 1, 걷거나 뛰면 0 → 걷기·달리기는 믹사모 동작 그대로)
func _calm_lower(w: float, sta: Dictionary, drop: float) -> void:
	if w <= 0.01:
		return
	var nodes := [_hips, _leg_l, _knee_l, _ankle_l, _leg_r, _knee_r, _ankle_r]
	var keep: Array = []
	for n in nodes:
		keep.append((n as Node3D).quaternion)
	_hips.quaternion = Quaternion.IDENTITY
	for n in [_leg_l, _knee_l, _leg_r, _knee_r]:
		(n as Node3D).rotation = Vector3.ZERO
	# 무기 표의 서 있기보다 조금 더 곧게 (무릎을 덜 굽히고 다리를 덜 벌린다: 어깨너비)
	var stag := float(sta.stagger) * 0.85
	var dr := drop * 0.6
	_leg_ik(_leg_l, _knee_l, -stag * 0.5, dr, 1.0)
	_leg_ik(_leg_r, _knee_r, stag * 0.5, dr, 1.0)
	var spread := float(sta.spread) * 0.45 + 0.04
	_leg_l.rotation = Vector3(_leg_l.rotation.x, 0.12, -spread)
	_leg_r.rotation = Vector3(_leg_r.rotation.x, -0.12, spread)
	# 발바닥은 땅에 평평하게
	for pr in [[_leg_l, _knee_l, _ankle_l], [_leg_r, _knee_r, _ankle_r]]:
		var leg: Node3D = pr[0]
		var knee: Node3D = pr[1]
		var ank: Node3D = pr[2]
		var up_b := (leg.basis * knee.basis).orthonormalized()
		ank.basis = up_b.inverse() * Basis(Vector3.UP, leg.rotation.y * 0.6)
	for i in nodes.size():
		var n: Node3D = nodes[i]
		n.quaternion = (keep[i] as Quaternion).slerp(n.quaternion, w)
	_mo._pivot_hips(_hips)


## 가만히 서 있으면 조금 뒤 무기마다 전투 대기 동작을 한 번 (끝나면 몇 초 뒤 또).
## 돌려주는 값: [] 이면 없음, 아니면 [섞는 정도, 어깨 목표(또는 null), 어깨에 더할 것, 팔꿈치(또는 null), 허리 비틀기]
func _idle_show(delta: float, speed: float) -> Array:
	_show_spin = 0.0
	_show_spin_l = 0.0
	_spin_kind = ""
	_spin_env = 0.0
	_show_free_left = false
	_show_jab = false
	var calm := _emo == "" and _neutral and speed < 0.3 and not airborne and _bow_amt <= 0.001 and _cast_amt < 0.05 \
			and _reach_amt < 0.05 and not frozen
	if not calm:
		_still = minf(_still, 0.0)
		if _show_t >= 0.0:
			_show_t = -1.0
		return []
	if _show_t < 0.0:
		_still += delta
		if _still < SHOW_AFTER:
			return []
		_show_t = 0.0
		_show_kind = str(AnimStyle.val(weapon, "show", "twirl"))
	_show_t += delta
	if _show_t >= SHOW_LEN:
		_show_t = -1.0
		# 다음은 조금 더 기다렸다가 (전역 난수는 쓰지 않는다: AI 판단 난수 순서가 바뀌지 않게)
		_still = -(3.0 + fposmod(_t * 7.31, 3.0))
		return []
	var t := _show_t / SHOW_LEN
	var env := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.78, 1.0, t))
	var e := clampf((t - 0.2) / 0.5, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	match _show_kind:
		"twirl":
			# 손목을 돌려 무기를 손 안에서 한 바퀴 빙글 (쌍단검은 왼손이 조금 늦게 따라 한다)
			# 손목은 그대로 두고 무기만 손가락 사이에서 몸 바깥쪽으로 세워 한 바퀴 (손목을 한 바퀴 비틀 수는 없다)
			_spin_kind = "twirl"
			_spin_env = env
			_show_spin = TAU * e
			var el := clampf((t - 0.32) / 0.5, 0.0, 1.0)
			_show_spin_l = -TAU * el * el * (3.0 - 2.0 * el)
			return [env, null, Vector3(18, 0, -6), null, -0.15]
		"spin":
			# 긴 자루를 한 손으로 몸 앞에서 한 바퀴 돌리고 다시 두 손으로 잡는다
			# 자루 가운데를 쥐고 몸 옆에서 세로로 돌린다 (돌리는 동안 손이 자루 가운데로 미끄러진다)
			_show_free_left = env > 0.3
			_spin_kind = "spin"
			_spin_env = env
			_show_spin = TAU * e
			return [env, null, Vector3(30, 0, 10), null, -0.2]
		"heave":
			# 큰 무기를 어깨에 척 걸쳤다가 다시 겨눈다
			var up := sin(clampf(t * 1.25, 0.0, 1.0) * PI)
			_show_free_left = up > 0.35
			return [up, Vector3(150, -20, 30), Vector3.ZERO, 1.9, 0.25]
		"jab":
			# 가볍게 잽 두 번 (다른 손은 얼굴을 지킨다)
			_show_jab = true
			var j := maxf(sin(clampf((t - 0.2) / 0.24, 0.0, 1.0) * PI), sin(clampf((t - 0.5) / 0.24, 0.0, 1.0) * PI))
			return [maxf(j, 0.0), Vector3(84, 0, -10), Vector3.ZERO, 0.25, -0.25 * j]
		"inspect":
			# 무기를 들어 살펴본다
			_show_spin = sin(e * PI) * 0.8
			return [env, null, Vector3(28, 0, 0), null, 0.0]
	return []


## 두 손 무기 왼손이 자루 위에서 미끄러질 수 있는 범위 (무기 길이 방향, 오른손 기준). 봉은 오른손 위·아래 어느 쪽이든
const GRIP_SLIDE := {"greatsword": [-0.14, -0.1], "hammer": [-0.36, -0.12], "spear": [0.26, 0.76], "staff": [0.28, 0.56],
		"scythe": [0.26, 0.6]}


## 왼손 잡을 자리를 자루 위에서 왼어깨에 가장 가까운 곳으로 옮긴다 (사람처럼 손을 미끄러뜨려 고쳐 쥔다).
## 칼처럼 크게 휘둘러도 왼손이 자루를 놓지 않게
func _slide_grip(delta: float) -> void:
	if _grip2 == null or not GRIP_SLIDE.has(weapon):
		return
	var r: Array = GRIP_SLIDE[weapon]
	var shaft := _grip2.get_parent() as Node3D
	var y := shaft.to_local(_arm_l.global_position).y
	var want: float
	if weapon == "staff":
		# 쥔 쪽(위/아래)은 반대쪽이 확실히 가까울 때만 바꾼다 (경계에서 왔다 갔다 하면 팔이 떨린다)
		var sg := signf(_grip2.position.y) if _grip2.position.y != 0.0 else 1.0
		if y * sg < -0.15:
			sg = -sg
		want = clampf(y * sg, float(r[0]), float(r[1])) * sg
	else:
		want = clampf(y, float(r[0]), float(r[1]))
	var cur := _grip2.position.y
	if weapon == "staff" and signf(want) != signf(cur):
		cur = want   # 봉: 반대쪽으로 바꿔 쥘 때는 바로
	_grip2.position.y = cur if delta <= 0.0 else lerpf(cur, want, clampf(delta * 14.0, 0.0, 1.0))


## 두 손 무기: 왼손이 자루에 못 닿을 만큼 오른팔이 벌어져 있으면, 오른팔을 어깨를 축으로 왼쪽으로 조금 당긴다
## (매 프레임 지금 자세에서 새로 계산하니 쌓이지 않는다). 사람이 두 손으로 휘두를 때 두 손이 가까이 모이는 것처럼
const GRIP_PULL_MAX := 0.32   # 한 프레임에 당기는 거리 한도 (m)
func _pull_for_grip() -> void:
	if _grip2 == null or _reach_amt >= 0.5 or _cast_amt >= 0.35 or _show_free_left or _emo_w >= 0.2 or frozen:
		return
	var reach_len := _upper + _fore + (0.3 if weapon == "greatsword" else 0.14) - 0.04
	for _i in 3:
		var g_l := _torso.to_local(_grip2.global_position)
		var gap := g_l.distance_to(_arm_l.position) - reach_len
		if gap <= 0.0:
			return
		var g := _grip2.global_position
		var n := (_arm_l.global_position - g).normalized()
		_turn(_arm_r, _arm_r.global_position, g, n, minf(gap, GRIP_PULL_MAX))


## 왼팔: 두 손 무기는 자루를 잡고, 쌍단검은 오른팔을 거울처럼 따라 하고, 맨몸은 손에 따라 주먹을 낸다
func _left_arm(delta: float) -> void:
	var k := clampf(delta * _pose_speed, 0, 1)
	_reach_amt = lerpf(_reach_amt, reach, clampf(delta * 14.0, 0, 1))
	_cast_amt = lerpf(_cast_amt, cast, clampf(delta * (18.0 if cast > _cast_amt else 9.0), 0, 1))
	_gripping = false
	_slide_grip(delta)
	_pull_for_grip()
	if _grip2 != null and _reach_amt < 0.5 and _cast_amt < 0.35 and not _show_free_left and _emo_w < 0.2 \
			and _torso.to_local(_grip2.global_position).distance_to(_arm_l.position) < _upper + _fore + (0.3 if weapon == "greatsword" else 0.14):
		_gripping = true
		if _limits == null or not limits_on or frozen:
			_grip_left(_grip2)
		# (관통 막기가 켜져 있으면 오른팔을 다 고친 뒤 _grip_fix 가 쥔다)
		return
	var target := Vector3(20, 0, -12)
	var elbow := 0.45
	var st := AnimStyle.get_style(weapon)
	var left: Array = st.left
	var wrist_t := Vector3.ZERO
	if _neutral and st.has("lhold"):
		var lp := _lhold_pose(st.lhold)
		target = lp[0]
		wrist_t = lp[1]
		elbow = lp[2]
		left = [target, elbow]
	elif _neutral and not left.is_empty():
		target = left[0]
		elbow = float(left[1])
	if _run_amt > 0.05 or _air_amt > 0.05 or not _neutral:
		wrist_t = wrist_t.lerp(Vector3.ZERO, maxf(_run_amt, _air_amt) if _neutral else 1.0)
	_wrist_l_eul = _wrist_l_eul.lerp(wrist_t, k)
	_wrist_l.transform.basis = Basis.from_euler(_wrist_l_eul * (PI / 180.0))
	if _run_amt > 0.05 and _neutral and _grip2 == null:
		# 달리기: 왼팔은 오른팔과 엇갈려 팔꿈치를 굽히고 앞뒤로 흔든다
		target = target.lerp(Vector3(22.0 - sin(_walk_phase) * 40.0, 0, -12), _run_amt * (1.0 - _air_amt))
		elbow = lerpf(elbow, 1.45, _run_amt)
	if _air_amt > 0.05 and _neutral and _grip2 == null:
		target = target.lerp(Vector3(35, 0, -70), _air_amt)   # 공중: 팔을 펼쳐 균형
	var mirror := Vector3(_shoulder_target.x, -_shoulder_target.y, -_shoulder_target.z)
	if weapon in ["daggers", "fan"] and not (_neutral and not left.is_empty() and _run_amt < 0.05):
		target = mirror
		elbow = _elbow_target
	elif weapon == "fists":
		if _hand in ["l", "both"] and not _show_jab:
			target = mirror
			elbow = _elbow_target
		else:
			target = Vector3(45, 0, 16)     # 다른 손은 얼굴 앞을 지킨다
			elbow = 2.0
		if _reach_amt > 0.01:
			_arm_r.rotation_degrees = _arm_r.rotation_degrees.lerp(Vector3(82, 0, -8), _reach_amt)
			_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.15, _reach_amt)
		if _hand == "l":
			# 왼손 동작: 오른손은 지키는 자세로 돌려 둔다 (이미 오른팔 목표가 동작 자세라 여기서 바꾼다)
			_arm_r_eul = _arm_r_eul.lerp(Vector3(45, 0, -16), k)
			_elbow_r_ang = lerpf(_elbow_r_ang, 2.0, k)
			_arm_r.rotation_degrees = _arm_r_eul
			_elbow_r.transform.basis = Basis(Vector3.RIGHT, _elbow_r_ang)
	elif weapon == "shield":
		var sp := _shield_arm()
		if not sp.is_empty():
			target = sp[0]
			elbow = sp[2]
			_wrist_l_eul = _wrist_l_eul.lerp(sp[1], k)
			_wrist_l.transform.basis = Basis.from_euler(_wrist_l_eul * (PI / 180.0))
	else:
		# 한 손 무기: 걸을 때 팔을 흔든다
		target.x -= sin(_walk_phase) * 25.0 * clampf(_dash_amt + 0.5, 0, 1) * (1.0 - _run_amt)
	target = target.lerp(Vector3(82, 0, 8), _reach_amt)
	elbow = lerpf(elbow, 0.15, _reach_amt)
	if _cast_amt > 0.01:
		# 스킬 쓰는 손: 왼팔을 어깨 높이보다 조금 위로 곧게 내민다
		target = target.lerp(Vector3(96, 0, -14), _cast_amt)
		elbow = lerpf(elbow, 0.12, _cast_amt)
	_l_shoulder = _l_shoulder.lerp(target, k)
	_l_elbow = lerpf(_l_elbow, elbow, k)
	_arm_l.transform.basis = Basis.from_euler(_l_shoulder * (PI / 180.0))
	_elbow_l.transform.basis = Basis(Vector3.RIGHT, _l_elbow)


## 방패 든 왼팔: 막을 때는 앞에 세우고, 돌진·던지기는 당겼다가 앞으로 내민다. 칼을 휘두를 때는 가슴 앞을 가린다.
## 서 있거나 달릴 때는 lhold 그대로 (빈 배열)
func _shield_arm() -> Array:
	var tab: Dictionary = AnimStyle.val(weapon, "shield", {})
	if _neutral and _run_amt < 0.05 and _air_amt < 0.05:
		return []
	return _lhold_pose(tab[_shield_mode if not _neutral else "cover"])


## 방패를 던져 손에 없는 동안 손의 방패를 감춘다 (Duelist 가 부른다)
func set_left_shown(on: bool) -> void:
	if _holder_l != null and _holder_l.visible != on:
		_holder_l.visible = on


## 두 손 무기: 왼손이 자루(grip2)를 감아쥔다. 손바닥이 자루에 닿게 손목 자리를 잡고,
## 손목은 자루 방향으로 돌린다 (자루를 축으로는 어느 쪽으로 쥐어도 되니 손목이 가장 편한 쪽).
## 엄지가 날 쪽을 보게 쥐는 것과 반대로 쥐는 것 중 덜 꺾이는 쪽을 고른다.
func _grip_left(grip: Node3D) -> void:
	var inv := _torso.global_transform.affine_inverse()
	# 모델 손은 관절 노드에서 조금 어긋나 있다: 그만큼 빼서 보이는 손이 자루에 닿게
	var tgt := inv * grip.global_position - _lgrip_err
	var axis := (inv.basis * grip.global_transform.basis.y).normalized()
	# 자루가 지난번과 거의 같은 자리면 지난 답을 그대로 (서 있을 때 매 프레임 다시 풀지 않게)
	if not _grip_last.is_empty() and tgt.distance_to(_grip_last[0]) < 0.002 and axis.dot(_grip_last[1]) > 0.9995:
		var lb: Array = _grip_last[2]
		_arm_l.transform.basis = lb[0]
		_elbow_l.transform.basis = lb[1]
		_wrist_l.transform.basis = lb[2]
		return
	var g := 0.04 + (SkinModel.PALM if _skin != null else 0.0)
	# 자루가 주먹 가운데(손가락 속)를 지나게: 오른손 holder 와 같은 FIST_IN (왼손이라 좌우 뒤집음)
	var fist_l := FIST_IN * Vector3(-1, 1, 1) if _skin != null else Vector3.ZERO
	var best: Array = []
	# 자루가 조금만 움직였으면 지난번 쥔 방향과 팔꿈치 자리 근처만 찾는다 (빠르게)
	var near := not _grip_last.is_empty() and tgt.distance_to(_grip_last[0]) < 0.05 and axis.dot(_grip_last[1]) > 0.97
	var pole := Vector3(-0.6, -1.0, 0.35)
	if near:
		pole = ((_grip_last[2] as Array)[0] as Basis) * Vector3(0, -1, 0)
	for sgn in ([_lgrip_sgn] if near else [1.0, -1.0]):
		var hand := tgt
		var sol: Array = []
		for it in 2:
			sol = _solve_arm(_arm_l, _elbow_l, _wrist_l, {"hand": hand, "dir": axis * sgn, "free_side": true, "pole": pole} if near else {"hand": hand, "dir": axis * sgn, "free_side": true}, pole, 24.0 if near else 72.0, 5 if near else 9)
			var wb := Basis.from_euler(sol[0] * (PI / 180.0)) * Basis(Vector3.RIGHT, sol[2]) * Basis.from_euler(sol[1] * (PI / 180.0))
			hand = tgt + wb.y.normalized() * g - wb.orthonormalized() * fist_l
		# 지난 프레임에 쥔 방향을 웬만하면 그대로 (손이 프레임마다 뒤집혀 비틀려 보이지 않게)
		var c := float(sol[3]) + (0.0 if sgn == _lgrip_sgn else 12.0)
		if best.is_empty() or c < float(best[3]):
			best = sol.duplicate()
			best[3] = c
			best.append(sgn)
	_lgrip_sgn = best[4]
	_l_shoulder = best[0]
	_l_elbow = best[2]
	_arm_l.transform.basis = Basis.from_euler(_l_shoulder * (PI / 180.0))
	_elbow_l.transform.basis = Basis(Vector3.RIGHT, _l_elbow)
	_wrist_l.transform.basis = Basis.from_euler(best[1] * (PI / 180.0))
	_grip_last = [tgt, axis, [_arm_l.transform.basis, _elbow_l.transform.basis, _wrist_l.transform.basis]]


## 손 위치와 무기 방향으로 오른팔 자세를 만든다 (두 마디 팔 IK, 몸통 기준).
## hold = {"hand": 손목 자리, "dir": 무기 끝이 향하는 쪽, "side": 무기 납작한 면(날)이 향하는 쪽,
##         "pole": 팔꿈치가 향하는 쪽, "twist": 허리 비틀기, "lean": 숙이기}
## 돌려주는 값은 set_pose 의 자세 [어깨(도), 손목(도), 허리 비틀기, 숙이기, 팔꿈치, true(IK 자세 표시)]
func hold_pose(hold: Dictionary) -> Array:
	var key := "r" + str(hold.hash())
	if not _hold_cache.has(key):
		var sol := _solve_arm(_arm_r, _elbow_r, _wrist, hold, Vector3(0.6, -1.0, 0.35))
		_hold_cache[key] = [sol[0], sol[1], float(hold.get("twist", 0.0)), float(hold.get("lean", 0.0)), sol[2], true]
	return _hold_cache[key]


## 왼손도 같은 방법으로 [어깨(도), 손목(도), 팔꿈치]
func _lhold_pose(hold: Dictionary) -> Array:
	var key := "l" + str(hold.hash())
	if not _hold_cache.has(key):
		_hold_cache[key] = _solve_arm(_arm_l, _elbow_l, _wrist_l, hold, Vector3(-0.6, -1.0, 0.35))
	return _hold_cache[key]


## 두 마디 팔 IK (몸통 기준): 손목이 hold.hand 에 오고, 손에 든 것의 축(손목 -Z)이 hold.dir 를 향하게.
## 팔꿈치는 X 축 경첩 (굽히면 아래팔이 -Z 로 간다). 돌려주는 값 [어깨 오일러(도), 손목 오일러(도), 팔꿈치 굽힘]
## 팔꿈치가 어깨-손목 선을 축으로 도는 각도는 정해져 있지 않으니, 손목이 가장 덜 꺾이는 쪽을 고른다
## (pole 쪽에서 너무 멀리 가지 않게, 팔꿈치가 어깨 위로 올라가지 않게). 그래도 꺾이면 손목을 범위 안으로 되돌린다.
## hold.free_side = true 면 든 것을 축으로 손을 돌려도 되는 것 (둥근 자루) — side 를 무시하고 손목을 가장 편하게
## span/steps: 팔꿈치를 훑는 범위(도)와 횟수, guard: 팔꿈치가 어깨 위로·몸 반대편으로 가는 것을 막을지
func _solve_arm(arm: Node3D, elbow: Node3D, wrist: Node3D, hold: Dictionary, pole_default: Vector3,
		span := 72.0, steps := 25, guard := true) -> Array:
	var s: Vector3 = arm.position
	var t: Vector3 = hold.hand
	var u_len := elbow.position.length()
	var f_len := wrist.position.length()
	var d := clampf((t - s).length(), absf(u_len - f_len) + 0.01, u_len + f_len - 0.002)
	var e := acos(clampf((d * d - u_len * u_len - f_len * f_len) / (2.0 * u_len * f_len), -1.0, 1.0))
	var v0 := Vector3(0, -u_len - f_len * cos(e), -f_len * sin(e))
	var a1 := v0.normalized()
	var a2 := (Vector3.BACK - a1 * a1.dot(Vector3.BACK)).normalized()
	var a_basis := Basis(a1, a2, a1.cross(a2)).transposed()
	var b1 := (t - s).normalized()
	var pole0: Vector3 = hold.get("pole", pole_default)
	pole0 = (pole0 - b1 * b1.dot(pole0)).normalized()
	# 손목: 손에 든 것의 축(-Z)을 dir 로, 옆(X)을 side 쪽으로
	var dz: Vector3 = -(hold.dir as Vector3).normalized()
	var sd: Vector3 = hold.get("side", Vector3.RIGHT)
	var free := bool(hold.get("free_side", false))
	var dx := (sd - dz * dz.dot(sd)).normalized()
	var wt := Basis(dx, dz.cross(dx), dz)
	var best := INF
	var best_ba := Basis.IDENTITY
	var best_w := Basis.IDENTITY
	var best_sw := 0.0
	var side_x := 1.0 if s.x > 0.0 else -1.0
	for i in steps:
		var sw := deg_to_rad(-span + i * (2.0 * span / float(steps - 1)))
		var b2 := pole0.rotated(b1, sw)
		var ba := (Basis(b1, b2, b1.cross(b2)) * a_basis).orthonormalized()
		var fore_b := ba * Basis(Vector3.RIGHT, e)
		var w := (fore_b.inverse() * wt).orthonormalized()
		if free:
			# 둥근 자루: 자루를 축으로 손을 돌려 손목 꺾임(flex)을 없앤다
			var p := BodyLimits.wrist_parts(w)
			p.z = 0.0
			w = BodyLimits.wrist_from(p)
		var cost := BodyLimits.wrist_cost(w, side_x) + absf(rad_to_deg(sw)) * 0.12
		if not guard:
			if cost < best:
				best = cost
				best_ba = ba
				best_w = w
				best_sw = sw
			continue
		var elbow_pos := s + ba * Vector3(0, -u_len, 0)
		cost += maxf(elbow_pos.y - s.y + 0.02, 0.0) * 300.0          # 팔꿈치가 어깨 위로
		cost += maxf(-(elbow_pos.x * side_x) + 0.06, 0.0) * 300.0     # 팔꿈치가 몸 가운데를 넘어 반대편으로
		cost += _arm_in_trunk(elbow_pos, t) * 3000.0                   # 팔꿈치·아래팔이 몸통 속으로
		if cost < best:
			best = cost
			best_ba = ba
			best_w = w
			best_sw = sw
	# 훑은 간격 사이도 한 번씩 더 본다 (적게 훑어도 정확하게)
	if steps < 25:
		var half := span / float(steps - 1)
		var base_sw := best_sw
		for k in [-1.0, 1.0]:
			var sw := base_sw + deg_to_rad(half * k)
			var b2 := pole0.rotated(b1, sw)
			var ba := (Basis(b1, b2, b1.cross(b2)) * a_basis).orthonormalized()
			var w := ((ba * Basis(Vector3.RIGHT, e)).inverse() * wt).orthonormalized()
			if free:
				var p := BodyLimits.wrist_parts(w)
				p.z = 0.0
				w = BodyLimits.wrist_from(p)
			var cost := BodyLimits.wrist_cost(w, side_x) + absf(rad_to_deg(sw)) * 0.12
			if guard:
				var elbow_pos := s + ba * Vector3(0, -u_len, 0)
				cost += maxf(elbow_pos.y - s.y + 0.02, 0.0) * 300.0
				cost += maxf(-(elbow_pos.x * side_x) + 0.06, 0.0) * 300.0
				cost += _arm_in_trunk(elbow_pos, t) * 3000.0
			if cost < best:
				best = cost
				best_ba = ba
				best_w = w
				best_sw = sw
	var wc := BodyLimits.wrist_clamp(best_w, side_x)
	return [best_ba.get_euler() * (180.0 / PI), wc.get_euler() * (180.0 / PI), e, best]


## 손목 자세(오일러, 도)를 사람 범위 안으로 (표에 적힌 자세가 손목을 너무 꺾을 때)
static func _wrist_ok(eul: Vector3) -> Vector3:
	var b := Basis.from_euler(eul * (PI / 180.0))
	if BodyLimits.wrist_over(b, 1.0) <= 0.5:
		return eul
	return BodyLimits.wrist_clamp(b, 1.0).get_euler() * (180.0 / PI)


## 팔꿈치와 아래팔 가운데가 몸통 캡슐에 파고든 깊이 (몸통 기준 좌표)
static func _arm_in_trunk(elbow_pos: Vector3, hand_pos: Vector3) -> float:
	return maxf(BodyLimits.trunk_depth(elbow_pos, BodyLimits.ELBOW_R),
			BodyLimits.trunk_depth((elbow_pos + hand_pos) * 0.5, BodyLimits.ELBOW_R))


## 달리기 팔 자세 [어깨, 손목, 팔꿈치] (AnimStyle 의 run 값)
const RUN_ARMS := {
	"back": [Vector3(22, 0, 12), Vector3(-70, 0, 0), 1.45],        # 팔꿈치를 굽혀 두 팔을 앞뒤로 흔들며 달린다 (칼끝은 뒤로)
	"shoulder": [Vector3(150, -20, 30), Vector3(0, 0, 0), 1.9],    # 큰 칼을 어깨에 메고 달린다
	"low": [Vector3(35, -10, 0), Vector3(-15, 0, 0), 0.3],         # 창끝을 낮게 앞으로 겨누고 달린다
}


## 다리 두 마디 IK (앞뒤 방향만): 엉덩이 기준으로 발이 z (앞이 -) 에, 엉덩이가 drop 만큼 내려가도 땅에 닿게
func _leg_ik(leg: Node3D, knee: Node3D, z: float, drop: float, w: float) -> void:
	var L1 := _thigh
	var L2 := _shin
	var dy := L1 + L2 - 0.01 - drop
	var dist := clampf(sqrt(z * z + dy * dy), 0.2, L1 + L2 - 0.005)
	var phi := atan2(-z, dy)
	var a := acos(clampf((L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist), -1.0, 1.0))
	var b := acos(clampf((L2 * L2 + dist * dist - L1 * L1) / (2.0 * L2 * dist), -1.0, 1.0))
	leg.rotation.x = lerpf(leg.rotation.x, phi + a, w)
	knee.rotation.x = lerpf(knee.rotation.x, -(a + b), w)


## 높이 뛸 때 공중제비 (무기마다 AnimStyle air_flip). 이중 점프, 바람 발판에서 부른다
func flip() -> void:
	var turns := float(AnimStyle.val(weapon, "air_flip", 0.0))
	if turns <= 0.0 or _flip_t >= 0.0:
		return
	_flip_turns = turns
	_flip_t = 0.0


## 쓰러지기
func fall(local_dir: Vector3) -> void:
	stop_emote()
	_emo_w = 0.0
	frozen = true
	glow(blade_mat.emission, 0.0)
	if _mo != null:
		_flip_t = -1.0
		_mo.die(local_dir)
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:x", -PI * 0.47 * signf(-local_dir.z if absf(local_dir.z) > 0.1 else 1.0), 0.7) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", 0.15, 0.7)
	_fall_tween = tw


var _fall_tween: Tween


## 쓰러졌다가 다시 선다 (점령전)
func rise() -> void:
	if _fall_tween:
		_fall_tween.kill()
	frozen = false
	position = Vector3.ZERO
	rotation.x = 0.0
	if _mo != null:
		_mo.stop_full()


# ---------------- 몸 만들기 ----------------

## 부위 모양마다 재질 (BodyRig.make_mats 의 이름): 허벅지, 정강이 / 신발 / 위팔, 아래팔, 손
## 다리는 legs, 신발은 feet, 팔은 arms 부위가 고른 모양을 따른다 (CharacterBuild.parts)
const LEG_LOOK := {
	"knight": ["cloth", "cloth"], "heavy": ["cloth_dark", "cloth_dark"], "rogue": ["leather", "leather"],
	"lancer": ["leather_dark", "leather_dark"], "monk": ["leather_dark", "leather_dark"], "shadow": ["suit", "suit"],
	"brawler": ["leather_dark", "leather_dark"],
}
const FEET_LOOK := {
	"knight": "leather", "heavy": "leather_dark", "rogue": "leather", "lancer": "leather",
	"monk": "cloth", "shadow": "suit", "brawler": "skin",
}
## [위팔, 아래팔, 손]. 1인칭 손(소매, 장갑)도 이 표를 따른다 (Weapons.fp_hand_mats)
const ARM_LOOK := {
	"knight": ["cloth", "cloth", "leather"], "heavy": ["armor_light", "cloth_dark", "leather_dark"],
	"rogue": ["leather", "leather", "leather_dark"], "lancer": ["cloth", "skin", "skin"], "monk": ["cream", "skin", "skin"],
	"shadow": ["suit", "suit", "leather_dark"], "brawler": ["skin", "skin", "skin"],
}

var _m := {}   # 재질 모음


## 몸에 쓰는 재질 모음 (1인칭 손/다리도 같은 것을 쓴다)
static func make_mats(b: CharacterBuild) -> Dictionary:
	var acc := b.accent()
	return {
		"skin": LowPoly.mat(b.skin_color(), 0.75),
		"hair": LowPoly.mat(b.hair_color(), 0.8),
		"cloth": LowPoly.mat(acc, 0.85),
		"cloth_dark": LowPoly.mat(acc.darkened(0.38), 0.9),
		"trim": LowPoly.mat(acc.lightened(0.35), 0.8),
		"armor": LowPoly.mat(Color(0.33, 0.35, 0.4), 0.45, 0.55),
		"armor_light": LowPoly.mat(Color(0.62, 0.65, 0.7), 0.35, 0.7),
		"leather": LowPoly.mat(Color(0.3, 0.19, 0.11), 0.9),
		"leather_dark": LowPoly.mat(Color(0.17, 0.11, 0.07), 0.9),
		"suit": LowPoly.mat(Color(0.13, 0.14, 0.17), 0.85),
		"cream": LowPoly.mat(Color(0.88, 0.84, 0.74), 0.9),
		"straw": LowPoly.mat(Color(0.72, 0.6, 0.36), 0.95),
		"brass": LowPoly.mat(Color(0.78, 0.6, 0.28), 0.4, 0.75),
		"eye": LowPoly.mat(Color(0.06, 0.05, 0.05), 0.4),
		"visor": LowPoly.mat(Color(0.04, 0.04, 0.05), 0.3),
	}


func _mat(key: String, c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	if not _m.has(key):
		_m[key] = LowPoly.mat(c, rough, metal)
	return _m[key]


func _p(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := LowPoly.part(parent, mesh, mat, pos, rot)
	if scl != Vector3.ONE:
		mi.scale = scl
	return mi


## 천자락 하나: pivot 에서 아래로 늘어진다. dir: 앞자락 1, 뒷자락 -1
func _flap(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, dir: float, tilt := Vector3.ZERO) -> Node3D:
	var f := Node3D.new()
	f.position = pos
	f.rotation_degrees = tilt
	f.set_meta("base", f.rotation)
	f.set_meta("dir", dir)
	parent.add_child(f)
	_p(f, LowPoly.box(size), mat, Vector3(0, -size.y * 0.5, 0))
	_flaps.append(f)
	return f


func _build() -> void:
	weapon = Weapons.valid(weapon)
	var s_head := build.part("head")
	# 우리만의 옷은 도형 몸에선 비슷한 예전 모양으로 (고품질 몸이 덮어쓴다)
	var s_torso: String = OutfitGear.SHAPE_FALLBACK.get(build.part("torso"), build.part("torso"))
	var s_arms: String = OutfitGear.SHAPE_FALLBACK.get(build.part("arms"), build.part("arms"))
	var s_legs: String = OutfitGear.SHAPE_FALLBACK.get(build.part("legs"), build.part("legs"))
	var s_feet: String = OutfitGear.SHAPE_FALLBACK.get(build.part("feet"), build.part("feet"))
	var st: Dictionary = build.stats
	var bulk := clampf((float(st.get("str", 5)) + float(st.get("vit", 5)) - 2.0) / 18.0, 0.0, 1.0)
	var agi := clampf(float(st.get("agi", 5)) / 10.0, 0.0, 1.0)
	_w = 0.9 + bulk * 0.22 - agi * 0.05
	_sw = 0.92 + bulk * 0.26 - agi * 0.04
	_limb = 0.9 + bulk * 0.3
	scale = Vector3.ONE * (0.97 + bulk * 0.06)

	var acc := build.accent()
	_m = make_mats(build)
	var skin: Material = _m.skin
	var hair: Material = _m.hair
	var cloth: Material = _m.cloth
	var cloth_dark: Material = _m.cloth_dark
	var armor: Material = _m.armor
	var armor_light: Material = _m.armor_light
	var leather: Material = _m.leather
	var leather_dark: Material = _m.leather_dark
	var suit: Material = _m.suit
	var cream: Material = _m.cream
	var eye: Material = _m.eye
	_flash_mat = LowPoly.mat(Color(1, 0.95, 0.9, 0.0))
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint_mat = _flash_mat.duplicate()
	# 표식: 벽에 가려도 보이는 붉은 그림자 (한 덩어리라 겹쳐 진해지지 않는다. 깊이 검사를 하지 않는다)
	_xray_mat = _flash_mat.duplicate()
	_xray_mat.albedo_color = Color(1.0, 0.25, 0.2, 0.2)
	_xray_mat.no_depth_test = true
	_xray_mat.render_priority = 10
	_xray_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	# 부위마다 고른 모양의 재질: 허벅지, 정강이, 신발, 위팔, 아래팔, 손
	var look: Array = []
	for k in LEG_LOOK.get(s_legs, LEG_LOOK.knight):
		look.append(_m[k])
	look.append(_m[FEET_LOOK.get(s_feet, "leather")])
	for k in ARM_LOOK.get(s_arms, ARM_LOOK.knight):
		look.append(_m[k])

	# ---- 엉덩이와 다리 ----
	_hips = Node3D.new()
	add_child(_hips)
	var thigh_r := 0.085 * _limb * (1.22 if s_legs in ["monk", "brawler"] else 1.0)   # 도복/격투복은 바지가 넉넉하다
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.11 * side * _w, 0.92, 0)
		_hips.add_child(leg)
		_p(leg, LowPoly.cyl(thigh_r, thigh_r * 1.15, 0.46, 7), look[0], Vector3(0, -0.22, 0))
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.44, 0)
		leg.add_child(knee)
		_p(knee, LowPoly.cyl(0.066 * _limb, 0.08 * _limb, 0.4, 7), look[1], Vector3(0, -0.2, 0))
		_p(knee, LowPoly.box(Vector3(0.12, 0.1, 0.24) * Vector3(_limb, 1, 1)), look[2], Vector3(0, -0.43, -0.04))
		_p(knee, LowPoly.box(Vector3(0.1, 0.05, 0.08)), look[2], Vector3(0, -0.4, -0.15), Vector3(-20, 0, 0))
		match s_legs:
			"knight", "lancer", "heavy":
				_p(knee, LowPoly.sphere(0.07 * _limb, 6, 4), armor_light, Vector3(0, 0.0, -0.04))   # 무릎 덮개
				_p(knee, LowPoly.box(Vector3(0.12, 0.26, 0.04) * Vector3(_limb, 1, 1)), armor_light, Vector3(0, -0.2, -0.07))
			"monk", "shadow":
				for i in 3:
					_p(knee, LowPoly.cyl(0.075 * _limb, 0.075 * _limb, 0.03, 7), cream if s_legs == "monk" else cloth, Vector3(0, -0.12 - i * 0.08, 0))
			"brawler":
				_p(knee, LowPoly.cyl(0.08 * _limb, 0.08 * _limb, 0.05, 7), cloth, Vector3(0, -0.34, 0))
			"rogue":
				_p(knee, LowPoly.cyl(0.085 * _limb, 0.078 * _limb, 0.16, 7), leather_dark, Vector3(0, -0.3, 0))
		_build_feet(knee, s_feet)
		if side > 0:
			foot_tip = Node3D.new()
			foot_tip.position = Vector3(0, -0.47, -0.16)
			knee.add_child(foot_tip)
			foot_base = Node3D.new()
			foot_base.position = Vector3(0, -0.3, -0.02)
			knee.add_child(foot_base)
		if side < 0:
			_leg_l = leg
			_knee_l = knee
		else:
			_leg_r = leg
			_knee_r = knee

	# ---- 몸통 ----
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.95, 0)
	_hips.add_child(_torso)
	var chest_mat: Material = {"knight": armor, "heavy": armor, "rogue": leather, "lancer": armor,
			"monk": cloth, "shadow": suit, "brawler": cream}[s_torso]
	var belly_mat: Material = {"knight": cloth_dark, "heavy": armor, "rogue": suit, "lancer": cloth_dark,
			"monk": cloth, "shadow": suit, "brawler": cream}[s_torso]
	_body_meshes.append(_p(_torso, LowPoly.cyl(0.17 * _w, 0.18 * _w, 0.2, 8), look[0], Vector3(0, -0.02, 0)))
	_p(_torso, LowPoly.cyl(0.165 * _w, 0.17 * _w, 0.2, 8), belly_mat, Vector3(0, 0.16, 0))
	_body_meshes.append(_p(_torso, LowPoly.cyl(0.24 * _sw, 0.17 * _w, 0.36, 8), chest_mat, Vector3(0, 0.43, 0), Vector3.ZERO, Vector3(1, 1, 0.82)))
	_p(_torso, LowPoly.cyl(0.2 * _sw, 0.24 * _sw, 0.07, 8), chest_mat, Vector3(0, 0.64, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	_p(_torso, LowPoly.cyl(0.055, 0.065, 0.1, 7), skin, Vector3(0, 0.71, 0))
	# 허리띠
	var belt_mat: Material = cloth if s_torso in ["monk", "brawler", "rogue", "shadow"] else leather
	_p(_torso, LowPoly.cyl(0.185 * _w, 0.185 * _w, 0.07 if s_torso != "monk" else 0.11, 8), belt_mat, Vector3(0, 0.07, 0))
	_build_outfit(s_torso)

	# ---- 머리 ----
	_head = Node3D.new()
	_head.position = Vector3(0, 0.845, 0)
	_torso.add_child(_head)
	_build_head(s_head, skin, hair, eye)

	# ---- 팔 ----
	var arm_t := _limb * (1.12 if s_arms == "brawler" else 1.0)
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(0.265 * side * _sw, 0.6, 0)
		_torso.add_child(sh)
		_p(sh, LowPoly.sphere(0.068 * arm_t, 7, 4), look[3], Vector3(0, -0.02, 0))
		_p(sh, LowPoly.cyl(0.058 * arm_t, 0.062 * arm_t, UPPER, 7), look[3], Vector3(0, -UPPER * 0.5, 0))
		var el := Node3D.new()
		el.position = Vector3(0, -UPPER, 0)
		sh.add_child(el)
		_p(el, LowPoly.sphere(0.05 * arm_t, 6, 4), look[4], Vector3.ZERO)
		_p(el, LowPoly.cyl(0.05 * arm_t, 0.056 * arm_t, FORE - 0.03, 7), look[4], Vector3(0, -FORE * 0.48, 0))
		match s_arms:
			"knight", "lancer", "heavy":
				_p(el, LowPoly.cyl(0.066 * arm_t, 0.058 * arm_t, 0.13, 7), armor_light, Vector3(0, -FORE + 0.08, 0))   # 손목 보호대
			"monk", "brawler":
				for i in 3:
					_p(el, LowPoly.cyl(0.054 * arm_t, 0.054 * arm_t, 0.025, 7), cream, Vector3(0, -FORE + 0.04 + i * 0.045, 0))
			"rogue", "shadow":
				_p(el, LowPoly.cyl(0.058 * arm_t, 0.054 * arm_t, 0.14, 7), cloth if s_arms == "shadow" else leather_dark, Vector3(0, -FORE + 0.09, 0))
		var wr := Node3D.new()
		wr.position = Vector3(0, -FORE, 0)
		el.add_child(wr)
		var hand := Node3D.new()
		hand.name = "Hand"
		wr.add_child(hand)
		_p(wr, LowPoly.box(Vector3(0.075, 0.085, 0.08) * arm_t), look[5], Vector3(0, -0.035, 0))
		_p(wr, LowPoly.box(Vector3(0.028, 0.045, 0.035) * arm_t), look[5], Vector3(-0.045 * side, -0.02, -0.03), Vector3(0, 0, 20 * side))
		if side < 0:
			_arm_l = sh
			_elbow_l = el
			_wrist_l = wr
			_hand_l = hand
		else:
			_arm_r = sh
			_elbow_r = el
			_wrist = wr
			_hand_r = hand
	_arm_r.rotation_degrees = _shoulder_target
	_arm_r_eul = _shoulder_target
	_build_outfit_arms(s_arms)

	# ---- 무기 ----
	# 무기는 손에서 앞(-Z)으로 뻗는다. 모양은 Weapons.build_model (+Y 로 뻗는 모양을 눕혀서 붙인다)
	var skinned := SkinModel.available()
	var body_parts := find_children("*", "MeshInstance3D", true, false)
	var opts := {"accent": acc, "skin": build.skin_color()}
	if weapon == "fists":
		# 맨몸: 손이 곧 무기. 붕대 감은 주먹이 빛난다
		var wrap := LowPoly.mat(Color(0.93, 0.9, 0.84), 0.9)
		wrap.emission_enabled = true
		wrap.emission = Color(1.0, 0.5, 0.1)
		wrap.emission_energy_multiplier = 0.0
		var guard_model := skinned and Weapons.model_mesh("fists") != null
		if guard_model:
			wrap.albedo_color = Color(0.86, 0.8, 0.67)   # 상아 보호대
			wrap.roughness = 0.55
		for wr in [_hand_r, _hand_l]:
			if guard_model:
				# 고품질 몸: 블렌더 손목 보호대 (힘을 모으면 상아 덮개가 달아오른다)
				Weapons.gauntlet(wr, Vector3(0, SkinModel.PALM, 0), wrap, acc, wr == _hand_l)
				continue
			if skinned:
				# 고품질 몸: 손목과 손등에 감은 붕대 (힘을 모으면 빛난다)
				_p(wr, LowPoly.cyl(0.043, 0.04, 0.05, 10), wrap, Vector3(0, SkinModel.PALM, 0))
				_p(wr, LowPoly.cyl(0.047, 0.047, 0.03, 10), cloth, Vector3(0, SkinModel.PALM + 0.035, 0))
				continue
			_p(wr, LowPoly.box(Vector3(0.085, 0.09, 0.088) * arm_t), wrap, Vector3(0, -0.04, 0))
			_p(wr, LowPoly.box(Vector3(0.088, 0.03, 0.03) * arm_t), cloth, Vector3(0, 0.0, 0))
		blade_mat = wrap
		blade_tip = Node3D.new()
		blade_tip.position = Vector3(0, -0.08, 0)
		_hand_r.add_child(blade_tip)
		blade_tip_l = Node3D.new()
		blade_tip_l.position = Vector3(0, -0.08, 0)
		_hand_l.add_child(blade_tip_l)
		set_pose(MoveSet.BODY_POSES.guard, 12.0)
	else:
		var holder := Node3D.new()
		holder.rotation_degrees = Vector3(-90, 0, 0)
		holder.position = Vector3(0, -0.04, 0)
		if weapon == "spear":
			holder.position = Vector3(0, -0.04, 0.2)   # 긴 자루는 뒤로도 나온다 (뒷손이 자루 끝 가까이)
		if skinned and weapon != "bow":
			holder.position += FIST_IN * Vector3(1, 1, 1)
		_hand_r.add_child(holder)
		_holder_r = holder
		if weapon == "bow":
			_bow_holder = holder
		var model := Weapons.build_model(holder, weapon, false, opts)
		blade_mat = model.mat
		blade_mat.emission = Color(1.0, 0.5, 0.1)
		blade_tip = model.tip
		_grip2 = model.grip2
		if weapon in ["daggers", "shuriken", "fan", "shield"]:
			# 왼손에도 하나 (방패와 한손검은 방패)
			var lh := Node3D.new()
			lh.position = Vector3(0, -0.04, 0) + (FIST_IN * Vector3(-1, 1, 1) if skinned else Vector3.ZERO)
			lh.rotation_degrees = Vector3(-90, 0, 0)
			_hand_l.add_child(lh)
			blade_tip_l = Weapons.build_model(lh, weapon, true, opts).tip
			_holder_l = lh
		elif weapon == "kusarigama":
			# 왼손 쇠뭉치: 사슬은 여기서 나간다
			var lw := Node3D.new()
			lw.position = Vector3(0, -0.12, 0)
			lw.rotation_degrees = Vector3(180, 0, 0)
			_hand_l.add_child(lw)
			blade_tip_l = Weapons.build_weight(lw, acc)
		elif weapon == "bow":
			# 활은 세워 든다 (활대가 손에서 위아래, 시위가 몸 쪽)
			bow_model = model

	if skinned:
		_use_skin(body_parts)
		_hold_cache.clear()   # 팔 길이가 모델에 맞게 바뀌었으니 자세를 다시 잡는다
		if _neutral:
			set_pose(MoveSet.BODY_POSES.guard, 12.0)
	# 얼굴 가리개 (모든 결투사는 얼굴을 가린다)
	FaceGear.build(_head, s_head, build)
	_setup_limits()
	for m in find_children("*", "MeshInstance3D", true, false):
		if not _body_meshes.has(m):
			_body_meshes.append(m)


## 도형 몸을 치우고 고품질 모델 몸을 입힌다 (관절과 무기는 그대로 쓴다)
func _use_skin(body_parts: Array) -> void:
	for m in body_parts:
		m.free()
	_body_meshes.clear()
	_flaps.clear()
	_skin = SkinModel.new()
	_ankle_l = Node3D.new()
	_knee_l.add_child(_ankle_l)
	_ankle_r = Node3D.new()
	_knee_r.add_child(_ankle_r)
	var lens := _skin.setup(self, build, {
		"ankle_l": _ankle_l, "ankle_r": _ankle_r,
		"hips": _hips, "torso": _torso, "head": _head,
		"leg_l": _leg_l, "leg_r": _leg_r, "knee_l": _knee_l, "knee_r": _knee_r,
		"arm_l": _arm_l, "arm_r": _arm_r, "elbow_l": _elbow_l, "elbow_r": _elbow_r,
		"wrist_l": _wrist_l, "wrist_r": _wrist,
	})
	_skin.set_weapon_hands(weapon)   # 무기마다 손가락 쥐는 모양 (HandShapes)
	if MocapLayer.available():
		_mo = MocapLayer.new(_skin.mocap_geometry())
		_mo_nodes = [_hips, _torso, _head, _leg_l, _knee_l, _ankle_l, _leg_r, _knee_r, _ankle_r,
				_arm_l, _elbow_l, _wrist_l, _arm_r, _elbow_r, _wrist]
	_upper = lens.upper
	_fore = lens.fore
	_thigh = lens.thigh
	_shin = lens.shin
	if foot_tip != null:
		foot_tip.position = Vector3(0, -_shin - 0.06, -0.16)
		foot_base.position = Vector3(0, -_shin * 0.6, -0.02)
	for m in _skin.meshes:
		_body_meshes.append(m)
	_calibrate_hands()
	_skin.apply()


## 쉬는 자세(허리·엉덩이 곧게)에서 손목 노드와 모델 손뼈 사이를 재 둔다 (_fix_hands 가 쓴다)
func _calibrate_hands() -> void:
	var sk := _skin.skeleton
	var keep := [_hips.transform, _torso.transform]
	_hips.transform = Transform3D(Basis(), _hips.position)
	_torso.transform = Transform3D(Basis(), _torso.position)
	_skin.apply()
	_hand_bone = [sk.find_bone("hand_r"), sk.find_bone("hand_l")]
	_hand_base = [_hand_r.transform, _hand_l.transform]
	_hand_cal = []
	for i in 2:
		var wr: Node3D = _wrist if i == 0 else _wrist_l
		var b := sk.global_transform * sk.get_bone_global_pose(_hand_bone[i])
		b.basis = b.basis.orthonormalized()   # 손을 키워도(영웅 비율) 무기는 원래 크기
		_hand_cal.append((wr.global_transform.affine_inverse() * b).affine_inverse())
	_hips.transform = keep[0]
	_torso.transform = keep[1]


# ---------------- 관절 범위와 관통 막기 ----------------

func _setup_limits() -> void:
	_limits = BodyLimits.new(self, {"torso": _torso, "hips": _hips, "head": _head,
			"leg_l": _leg_l, "leg_r": _leg_r, "knee_l": _knee_l, "knee_r": _knee_r})
	# 무기 선분은 손 노드 기준이라 자세와 상관없이 한 번만 잰다
	if _holder_r != null:
		_holder_base[0] = _holder_r.transform
		_seg[0] = BodyLimits.weapon_segment(_hand_r, _holder_r, blade_tip)
	if _holder_l != null:
		_holder_base[1] = _holder_l.transform
		_seg[1] = BodyLimits.weapon_segment(_hand_l, _holder_l, blade_tip_l)


## 손 안에서 무기 돌리기 (대기 동작): 손목은 그대로, 무기만 몸 바깥쪽으로 조금 내밀어 세로로 돈다.
## 봉·창처럼 긴 것은 돌리는 동안 자루 가운데를 쥔다
func _spin_holders() -> void:
	for i in 2:
		var h: Node3D = _holder_r if i == 0 else _holder_l
		if h == null:
			continue
		var base: Transform3D = _holder_base[i]
		if _spin_kind == "" or (i == 1 and _spin_kind != "twirl"):
			h.transform = base
			continue
		var side := 1.0 if i == 0 else -1.0
		var ang := _show_spin if i == 0 else _show_spin_l
		var seg: Array = _seg[i]
		var slide := Vector3.ZERO
		if _spin_kind == "spin" and seg.size() >= 2:
			var ax := ((seg[1] as Vector3) - (seg[0] as Vector3)).normalized()
			var mid := ((seg[0] as Vector3) + (seg[1] as Vector3)) * 0.5
			slide = -ax * (mid - base.origin).dot(ax) * _spin_env
		var p0 := base.origin
		var off := Vector3(0.08 * side * _spin_env, 0, 0)
		h.transform = Transform3D(Basis(Vector3.RIGHT, ang), p0 + off) * Transform3D(Basis(), slide - p0) * base


## 둥근 자루: 쥔 손을 자루를 축으로 돌려도 되는 무기
func _round_grip() -> bool:
	return weapon in ["spear", "staff", "hammer", "magic", "kusarigama", "scythe"]


## 팔 하나를 사람 관절 범위 안으로, 그리고 손·아래팔·무기가 몸에 파고들지 않게 (매 프레임, 팔 자세를 다 잡은 뒤)
func _arm_fix(right: bool, again := false) -> bool:
	var i := 0 if right else 1
	if _limits == null or frozen or not limits_on or (weapon == "bow" and _bow_amt > 0.2) or (not right and _gripping):
		# 활 당기기는 따로 잡은 자세, 두 손 무기 왼손은 자루를 쥔다
		if not again:
			_corr[i * 2] = Basis()
			_corr[i * 2 + 1] = Basis()
		return false
	var changed := false
	var side := 1.0 if right else -1.0
	var arm := _arm_r if right else _arm_l
	var elbow := _elbow_r if right else _elbow_l
	var wrist := _wrist if right else _wrist_l
	var hand := _hand_r if right else _hand_l
	# 1) 팔꿈치: 한 방향으로만, 145도까지
	var ea := elbow.rotation.x
	var ec := clampf(ea, -0.05, BodyLimits.ELBOW_MAX)
	if ec != ea:
		elbow.transform.basis = Basis(Vector3.RIGHT, ec)
		changed = true
	# 2) 손목: 범위를 넘으면 손 자리와 무기 방향은 그대로 두고 팔꿈치를 돌려 덜 꺾이는 쪽을 찾는다. 그래도 넘치면 범위 안으로
	if BodyLimits.wrist_over(wrist.transform.basis, side) > 1.0:
		var inv := _torso.global_transform.affine_inverse()
		var wg := wrist.global_transform
		var hold := {"hand": inv * wg.origin, "dir": (inv.basis * -wg.basis.z).normalized(),
				"side": (inv.basis * wg.basis.x).normalized(), "free_side": _round_grip(),
				"pole": inv * elbow.global_position - arm.position}
		var sol := _solve_arm(arm, elbow, wrist, hold, Vector3.DOWN, 48.0, 7, false)
		arm.transform.basis = Basis.from_euler((sol[0] as Vector3) * (PI / 180.0))
		elbow.transform.basis = Basis(Vector3.RIGHT, float(sol[2]))
		wrist.transform.basis = Basis.from_euler((sol[1] as Vector3) * (PI / 180.0))
		changed = true
	# 3) 몸 밖으로: 노드는 마지막에 한 번만 바꾸고 (자식 무기 모양까지 매번 옮겨지지 않게) 계산은 변환 행렬 사본으로
	var seg: Array = _seg[i] if _spin_kind == "" else []
	if right and _bow_in_left:
		seg = []
	var tp := _torso.global_transform
	var ta := arm.transform
	var te := elbow.transform
	var tw := wrist.transform
	var warm := false
	# 손 자리: 모델 손 자리를 천천히 따라간 값 (지난 프레임 값을 그대로 쓰면 고친 자세가 다음 답을 바꿔 왔다 갔다 한다)
	if not again:
		if not _hand_sm_ok[i]:
			_hand_sm[i] = _hand_base[i] if _hand_base.size() == 2 else hand.transform
			_hand_sm_ok[i] = true
		_hand_sm[i] = (_hand_sm[i] as Transform3D).interpolate_with(hand.transform, HAND_FOLLOW)
	var th: Transform3D = _hand_sm[i]
	if not again:
		_anim_a[i] = ta.basis
		_anim_w[i] = tw.basis
		# 지난 프레임에 밀어낸 만큼에서 시작한다 (조금씩 풀어 주며). 무기가 몸 가운데를 지나는 동작에서도
		# 늘 가까운 쪽으로 밀려 반대편으로 휙 넘어가지 않는다. 단 이번 자세에선 오히려 몸 속으로 넣으면 쓰지 않는다
		var qa := Quaternion((_corr[i * 2] as Basis))
		var qw := Quaternion((_corr[i * 2 + 1] as Basis))
		if qa.w < 0.99999 or qw.w < 0.99999:
			var k := exp(-_fix_dt * CORR_EASE)
			var ta2 := Transform3D(Basis(Quaternion.IDENTITY.slerp(qa, k)) * ta.basis, ta.origin)
			var tw2 := Transform3D(BodyLimits.wrist_clamp(Basis(Quaternion.IDENTITY.slerp(qw, k)) * tw.basis, side), tw.origin)
			var ge0 := tp * ta * te
			var ge2 := tp * ta2 * te
			var d0 := float(_deepest_xf(seg, ge0.origin, ge0 * tw, ge0 * tw * th)[0])
			var d2 := float(_deepest_xf(seg, ge2.origin, ge2 * tw2, ge2 * tw2 * th)[0])
			if d2 <= d0 + 0.005:
				ta = ta2
				tw = tw2
				warm = true
	var res := _push_out(i, side, seg, tp, ta, te, tw, th)
	res[2] = res[2] or warm
	if res[2]:
		arm.transform = res[0]
		wrist.transform = res[1]
		changed = true
	_corr[i * 2] = ((res[0] as Transform3D).basis * (_anim_a[i] as Basis).inverse()).orthonormalized()
	_corr[i * 2 + 1] = ((res[1] as Transform3D).basis * (_anim_w[i] as Basis).inverse()).orthonormalized()
	return changed


## 몸 밖으로 밀어내기 (변환 행렬 사본으로): [어깨, 손목, 바꿨나, 남은 깊이]
func _push_out(i: int, side: float, seg: Array, tp: Transform3D, ta: Transform3D, te: Transform3D, tw: Transform3D, th: Transform3D) -> Array:
	var moved := false
	var left := 0.0
	_push[i] = Vector3.ZERO   # 미는 방향은 이번 계산 안에서만 기억 (좌우로 왔다 갔다 하지 않게)
	for it in 12:
		var ga := tp * ta
		var ge := ga * te
		var gw := ge * tw
		var hit := _deepest_xf(seg, ge.origin, gw, gw * th)
		if float(hit[0]) > 0.002:
			hit = _steady(hit, i)
		var depth: float = hit[0]
		if depth <= 0.002:
			break
		moved = true
		if hit[3] and (hit[1] as Vector3).distance_to(gw.origin) > 0.15:
			# 무기 끝 쪽이 파고들었다: 먼저 손목을 (사람 범위 안에서) 돌려 본다
			var rot := _turn_basis(gw.origin, hit[1], hit[2], depth)
			var tw_was := tw
			tw.basis = BodyLimits.wrist_clamp(ge.basis.inverse() * rot * ge.basis * tw.basis, side)
			gw = ge * tw
			var h2 := _deepest_xf(seg, ge.origin, gw, gw * th)
			if float(h2[0]) <= 0.002:
				break
			if _side_depth(h2, i) > depth + 0.05:
				# 손목 범위 끝에서 돌리니 오히려 깊어졌다 (자루 반대쪽이 몸으로): 손목은 그대로 두고 어깨로
				tw = tw_was
				gw = ge * tw
			else:
				h2 = _steady(h2, i)
				if float(h2[0]) < depth * 0.6:
					continue
				hit = h2
				depth = h2[0]
		# 손·팔이 파고들었거나 손목으로 모자라면 어깨를 돌려 팔째 밀어낸다
		# 미는 쪽이 오히려 더 깊이 들어가면 (팔이 배·가슴으로) 반만 밀어 보고, 그래도 나빠지면 그만 (좁은 자세에서 팔이 크게 튀지 않게)
		var rot2 := _turn_basis(ga.origin, hit[1], hit[2], depth)
		var ok := false
		for tryk in 3:
			var nb := tp.basis.inverse() * rot2 * tp.basis * ta.basis
			var ga2 := tp * Transform3D(nb, ta.origin)
			var gw2 := ga2 * te * tw
			var hb := _deepest_xf(seg, (ga2 * te).origin, gw2, gw2 * th)
			var db := _side_depth(hb, i)
			if db < depth:
				ta.basis = nb
				ok = true
				break
			if tryk == 0:
				# 밀었더니 다른 곳이 더 깊이 닿았다 (팔이 배로, 무기가 다리로): 두 곳을 함께 피하는 쪽으로
				var nbv: Vector3 = hb[2]
				if _push[i] != Vector3.ZERO and nbv.dot(_push[i]) < -0.1:
					nbv = -nbv
				rot2 = _turn_basis(ga2.origin, hb[1], nbv, db) * rot2
			else:
				rot2 = Basis(_turn_basis(ga.origin, hit[1], hit[2], depth).get_rotation_quaternion().slerp(Quaternion.IDENTITY, 0.5))
		if not ok:
			break
	var gx := tp * ta * te
	left = float(_deepest_xf(seg, gx.origin, gx * tw, gx * tw * th)[0])
	return [ta, tw, moved, left]


## 모델 손 자리로 옮기며 손에 든 것이 지난 프레임보다 1cm 넘게 움직였나 (그만큼은 여유로 둔다)
func _hand_moved(was: Array) -> bool:
	for i in 2:
		var a: Transform3D = was[i]
		var b: Transform3D = (_hand_r if i == 0 else _hand_l).transform
		var reach := 1.4 if i == 0 or _holder_l != null else 0.2   # 무기 길이만큼 각도가 끝을 움직인다
		if a.origin.distance_to(b.origin) + a.basis.z.distance_to(b.basis.z) * reach > 0.01:
			return true
	return false


## 뼈에 옮겨 담은 뒤 다시 본다: 아직 파고든 팔이 있으면 그 팔만 한 번 더 밀어낸다. 고쳤으면 true
func _recheck() -> bool:
	if _limits == null or not limits_on or frozen or (_mo != null and _mo.full_active()):
		return false
	if weapon == "bow" and _bow_amt > 0.2:
		return false
	_limits.update_caps()
	var fixed := false
	for right in [true, false]:
		if not right and _gripping:
			continue
		var seg: Array = _seg[0 if right else 1] if _spin_kind == "" else []
		if right and _bow_in_left:
			seg = []
		var h := _deepest(seg, _elbow_r if right else _elbow_l, _wrist if right else _wrist_l, _hand_r if right else _hand_l)
		if float(h[0]) > 0.004:
			_arm_fix(right, true)
			if right and _gripping:
				_grip_fix(true)
			fixed = true
	return fixed


## 두 손 무기: 왼손은 자루에서 떼지 않는다. 왼팔이 몸에 파고들면 오른팔째 무기를 밀어내고 다시 쥔다
## (무기가 몸을 뚫지 않는 것이 먼저라 오른팔 막기를 마지막에 한 번 더)
func _grip_fix(again := false) -> void:
	_grip_left(_grip2)
	if _limits == null or not limits_on or frozen:
		return
	for it in 2:
		var h := _deepest([], _elbow_l, _wrist_l, _hand_l)
		if float(h[0]) <= 0.008:
			return   # 소매가 몸에 살짝 닿는 정도는 그대로
		_turn(_arm_r, _arm_r.global_position, _grip2.global_position, h[2], float(h[0]))
		_arm_fix(true, true)
		_grip_left(_grip2)
	# 그래도 왼팔이 몸을 뚫으면 (몸을 크게 감는 휘두르기) 사람처럼 왼손을 잠깐 놓고 몸 밖으로 뺀다
	if float(_deepest([], _elbow_l, _wrist_l, _hand_l)[0]) > 0.015:
		_gripping = false
		_arm_fix(false, again)


## 점검용: 지금 자세에서 [가장 깊이 파고든 깊이(m), 손목이 범위를 넘은 정도(도)]
func limits_audit() -> Vector2:
	if _limits == null or frozen or (_mo != null and _mo.full_active()):
		return Vector2.ZERO
	_limits.update_caps()
	var out := Vector2.ZERO
	for right in [true, false]:
		if weapon == "bow" and _bow_amt > 0.2:
			continue
		var side := 1.0 if right else -1.0
		var wrist := _wrist if right else _wrist_l
		var seg: Array = _seg[0 if right else 1] if _spin_kind == "" else []
		if right and _bow_in_left:
			seg = []
		if not right and _gripping:
			seg = []
		var h := _deepest(seg, _elbow_r if right else _elbow_l, wrist, _hand_r if right else _hand_l)
		if float(h[0]) > out.x:
			audit_note = ("R" if right else "L") + (" weapon" if h[3] else " arm") + (" grip" if _gripping else "")
		out.x = maxf(out.x, float(h[0]))
		out.y = maxf(out.y, BodyLimits.wrist_over(wrist.transform.basis, side))
	return out


## 가장 깊이 파고든 곳 [깊이, 점, 밀어낼 방향, 무기인가]: 무기 선분, 주먹, 아래팔(몸통과만)
func _deepest(seg: Array, elbow: Node3D, wrist: Node3D, hand: Node3D) -> Array:
	return _deepest_xf(seg, elbow.global_position, wrist.global_transform, hand.global_transform)


func _deepest_xf(seg: Array, elbow_pos: Vector3, wx: Transform3D, hx: Transform3D) -> Array:
	var best := [0.0, Vector3.ZERO, Vector3.UP, false, 0.0]
	if seg.size() >= 2:
		var h := _limits.seg_hit(hx * (seg[0] as Vector3), hx * (seg[1] as Vector3), BodyLimits.WEAPON_R)
		if float(h[0]) > float(best[0]):
			best = [h[0], h[1], h[2], true, h[3]]
	else:
		# 맨손 (무기가 있으면 무기 선분이 주먹을 지나간다)
		var fist := wx * Vector3(0, -0.075, 0)
		var h2 := _limits.seg_hit(fist, fist, BodyLimits.HAND_R)
		if float(h2[0]) > float(best[0]):
			best = [h2[0], h2[1], h2[2], false, h2[3]]
	var h3 := _limits.seg_hit(elbow_pos, wx.origin, BodyLimits.ELBOW_R, true)
	if float(h3[0]) > float(best[0]):
		best = [h3[0], h3[1], h3[2], false, h3[3]]
	return best


## 밀어낼 방향을 지난번과 같은 쪽으로 맞춘다 (반대쪽이면 몸을 건너 반대편으로 빼낸다)
func _steady(hit: Array, i: int) -> Array:
	var ref: Vector3 = _push[i]
	var n: Vector3 = hit[2]
	if ref != Vector3.ZERO and n.dot(ref) < -0.1:
		var rs: float = hit[4]
		hit = [2.0 * rs - float(hit[0]), hit[1], -n, hit[3], rs]
	else:
		_push[i] = n
	return hit


## _steady 와 같은 쪽 기준 깊이 (기억은 바꾸지 않는다)
func _side_depth(hit: Array, i: int) -> float:
	var ref: Vector3 = _push[i]
	if float(hit[0]) > 0.002 and ref != Vector3.ZERO and (hit[2] as Vector3).dot(ref) < -0.1:
		return 2.0 * float(hit[4]) - float(hit[0])
	return hit[0]


## pivot 을 축으로 돌려 점 q 가 n 쪽으로 depth 만큼 나오게 하는 (전역) 회전
static func _turn_basis(pivot: Vector3, q: Vector3, n: Vector3, depth: float) -> Basis:
	var r := q - pivot
	var axis := r.cross(n)
	if axis.length() < 1e-5:
		return Basis()
	axis = axis.normalized()
	var per := axis.cross(r).dot(n)   # 1 라디안 돌리면 q 가 n 쪽으로 가는 거리
	if per < 0.03:
		return Basis()   # 이 축으로는 거의 안 나온다 (조금 파고든 걸 빼려고 팔을 크게 휘두르지 않게)
	return Basis(axis, minf(depth / per * 1.05, 0.6))


## 관절 node 를 pivot 을 축으로 돌려 점 q 가 n 쪽으로 depth 만큼 나오게
static func _turn(node: Node3D, pivot: Vector3, q: Vector3, n: Vector3, depth: float) -> void:
	var r := q - pivot
	var axis := r.cross(n)
	if axis.length() < 1e-5:
		return
	axis = axis.normalized()
	var per := axis.cross(r).dot(n)   # 1 라디안 돌리면 q 가 n 쪽으로 가는 거리
	if per < 0.03:
		return
	var ang := minf(depth / per * 1.05, 0.6)
	var gt := node.global_transform
	node.global_transform = Transform3D(Basis(axis, ang) * gt.basis, gt.origin)


## 손에 든 것을 모델의 진짜 손 자리로 (뼈에 옮겨 담은 뒤 매 프레임)
func _fix_hands() -> void:
	if _hand_cal.is_empty():
		return
	var sk := _skin.skeleton
	for i in 2:
		var wr: Node3D = _wrist if i == 0 else _wrist_l
		var an: Node3D = _hand_r if i == 0 else _hand_l
		var b := sk.global_transform * sk.get_bone_global_pose(_hand_bone[i])
		b.basis = b.basis.orthonormalized()
		var base: Transform3D = _hand_base[i]
		an.transform = wr.global_transform.affine_inverse() * b * (_hand_cal[i] as Transform3D) * base
		if i == 1:
			var off := an.global_position - (wr.global_transform * base).origin
			_lgrip_err = _torso.global_basis.inverse() * off


## 옷차림: 가슴, 어깨, 허리 아래 천자락, 망토
func _build_outfit(style: String) -> void:
	var m := _m
	var t := _torso
	var sw := _sw
	match style:
		"knight":
			# 가슴판 + 둥근 어깨받이 + 포인트 색 앞자락
			_p(t, LowPoly.box(Vector3(0.34 * sw, 0.3, 0.07)), m.armor_light, Vector3(0, 0.46, -0.16), Vector3(-6, 0, 0))
			_p(t, LowPoly.box(Vector3(0.05, 0.26, 0.075)), m.cloth, Vector3(0, 0.46, -0.165), Vector3(-6, 0, 0))
			for s in [-1.0, 1.0]:
				_p(t, LowPoly.sphere(0.12, 7, 4), m.armor_light, Vector3(0.28 * s * sw, 0.63, 0), Vector3(0, 0, -22 * s), Vector3(1.15, 0.75, 1.1))
				_p(t, LowPoly.cyl(0.12, 0.13, 0.03, 7), m.cloth, Vector3(0.3 * s * sw, 0.575, 0), Vector3(0, 0, -22 * s))
			_p(t, LowPoly.cyl(0.08, 0.1, 0.07, 7), m.armor, Vector3(0, 0.71, 0))
			_p(t, LowPoly.box(Vector3(0.06, 0.05, 0.03)), m.brass, Vector3(0, 0.07, -0.19))
			_flap(t, Vector3(0, 0.04, -0.17), Vector3(0.2 * _w, 0.42, 0.025), m.cloth, 1.0)
			_flap(t, Vector3(0, 0.04, 0.17), Vector3(0.22 * _w, 0.38, 0.025), m.cloth_dark, -1.0)
		"heavy":
			# 겹친 큰 어깨받이, 목 가리개, 허리 갑옷 비늘, 포인트 색 망토
			_p(t, LowPoly.box(Vector3(0.38 * sw, 0.32, 0.08)), m.armor_light, Vector3(0, 0.46, -0.16), Vector3(-6, 0, 0))
			_p(t, LowPoly.box(Vector3(0.36 * sw, 0.26, 0.06)), m.armor_light, Vector3(0, 0.45, 0.16), Vector3(6, 0, 0))
			for s in [-1.0, 1.0]:
				_p(t, LowPoly.sphere(0.15, 7, 4), m.armor_light, Vector3(0.3 * s * sw, 0.64, 0), Vector3(0, 0, -25 * s), Vector3(1.2, 0.75, 1.15))
				_p(t, LowPoly.box(Vector3(0.2, 0.05, 0.26)), m.armor, Vector3(0.34 * s * sw, 0.54, 0), Vector3(0, 0, -38 * s))
				_p(t, LowPoly.box(Vector3(0.05, 0.04, 0.27)), m.cloth, Vector3(0.42 * s * sw, 0.5, 0), Vector3(0, 0, -38 * s))
			_p(t, LowPoly.cyl(0.11, 0.15, 0.1, 8), m.armor_light, Vector3(0, 0.72, 0))
			for i in 5:
				var a := -0.9 + i * 0.45
				_p(t, LowPoly.box(Vector3(0.14, 0.2, 0.03)), m.armor, Vector3(sin(a) * 0.19 * _w, -0.1, -cos(a) * 0.19 * _w), Vector3(-10, rad_to_deg(a), 0))
			_flap(t, Vector3(0, 0.66, 0.15), Vector3(0.46 * sw, 1.0, 0.025), m.cloth, -1.0, Vector3(6, 0, 0))
		"rogue":
			# 가죽 조끼, 엇갈린 끈, 주머니, 짧은 어깨 망토
			for s in [-1.0, 1.0]:
				_p(t, LowPoly.box(Vector3(0.04, 0.5, 0.02)), m.leather_dark, Vector3(0.0, 0.42, -0.165), Vector3(-4, 0, 32 * s))
			_p(t, LowPoly.box(Vector3(0.08, 0.06, 0.05)), m.leather_dark, Vector3(0.13, 0.03, -0.15))
			_p(t, LowPoly.box(Vector3(0.07, 0.07, 0.05)), m.leather_dark, Vector3(-0.15, 0.04, -0.12), Vector3(0, 30, 0))
			_p(t, LowPoly.box(Vector3(0.06, 0.24, 0.04)), m.leather_dark, Vector3(0.17, 0.0, 0.1), Vector3(0, 0, 10))   # 등 뒤 단검집
			_p(t, LowPoly.cyl(0.22 * sw, 0.3 * sw, 0.22, 8), m.cloth_dark, Vector3(0, 0.58, 0.02), Vector3.ZERO, Vector3(1, 1, 0.85))
			_flap(t, Vector3(0.08, 0.06, -0.16), Vector3(0.09, 0.3, 0.02), m.cloth, 1.0, Vector3(0, 0, 6))
			_flap(t, Vector3(0, 0.5, 0.14), Vector3(0.36 * sw, 0.42, 0.02), m.cloth_dark, -1.0, Vector3(8, 0, 0))
		"lancer":
			# 비늘 갑옷 줄, 왼쪽 큰 어깨받이, 앞뒤로 긴 천자락
			for row in 4:
				for col in 4:
					var x := (-0.135 + col * 0.09 + (0.045 if row % 2 == 1 else 0.0)) * sw
					if absf(x) > 0.17 * sw:
						continue
					_p(t, LowPoly.box(Vector3(0.085, 0.075, 0.02)), m.armor_light, Vector3(x, 0.56 - row * 0.07, -0.17 + row * 0.006), Vector3(-10, 0, 0))
			_p(t, LowPoly.sphere(0.14, 7, 4), m.armor_light, Vector3(-0.29 * sw, 0.63, 0), Vector3(0, 0, 25), Vector3(1.2, 0.8, 1.15))
			_p(t, LowPoly.box(Vector3(0.05, 0.04, 0.22)), m.cloth, Vector3(-0.37 * sw, 0.56, 0), Vector3(0, 0, 40))
			_p(t, LowPoly.sphere(0.1, 7, 4), m.cloth, Vector3(0.28 * sw, 0.62, 0), Vector3(0, 0, -20), Vector3(1.1, 0.7, 1.0))
			_p(t, LowPoly.cyl(0.08, 0.1, 0.07, 7), m.armor, Vector3(0, 0.71, 0))
			_flap(t, Vector3(0, 0.06, -0.17), Vector3(0.18 * _w, 0.55, 0.022), m.cloth, 1.0)
			_flap(t, Vector3(0, 0.06, 0.17), Vector3(0.2 * _w, 0.6, 0.022), m.cloth, -1.0)
			_p(t, LowPoly.box(Vector3(0.19 * _w, 0.03, 0.03)), m.trim, Vector3(0, 0.06, -0.18))
		"monk":
			# 여민 깃, 넓은 띠와 늘어진 띠 끝, 나무 염주
			for s in [-1.0, 1.0]:
				_p(t, LowPoly.box(Vector3(0.05, 0.36, 0.02)), m.trim, Vector3(0.05 * s, 0.5, -0.18), Vector3(-6, 0, -24 * s))
			_flap(t, Vector3(0.12, 0.04, -0.15), Vector3(0.06, 0.34, 0.02), m.cloth_dark, 1.0, Vector3(0, 0, 8))
			_flap(t, Vector3(0.05, 0.04, -0.17), Vector3(0.05, 0.28, 0.02), m.cloth_dark, 1.0, Vector3(0, 0, -4))
			_flap(t, Vector3(0, 0.0, -0.16), Vector3(0.3 * _w, 0.32, 0.02), m.cloth, 1.0)   # 도복 앞자락
			_flap(t, Vector3(0, 0.0, 0.16), Vector3(0.32 * _w, 0.32, 0.02), m.cloth, -1.0)
			var bead := _mat("bead", Color(0.36, 0.2, 0.1), 0.5)
			for i in 9:
				var a := PI * (0.15 + 0.7 * float(i) / 8.0)
				_p(t, LowPoly.sphere(0.022, 6, 3), bead, Vector3(cos(a) * 0.12, 0.7 - sin(a) * 0.1, -sin(a) * 0.1 - 0.06))
		"shadow":
			# 몸에 붙는 옷, 포인트 색 목도리와 긴 끝자락, 수리검 띠
			_p(t, LowPoly.cyl(0.1, 0.13, 0.1, 8), m.cloth, Vector3(0, 0.7, 0))
			_flap(t, Vector3(0.05, 0.7, 0.1), Vector3(0.07, 0.6, 0.02), m.cloth, -1.0, Vector3(30, 0, 8))
			_flap(t, Vector3(-0.04, 0.7, 0.1), Vector3(0.06, 0.48, 0.02), m.cloth, -1.0, Vector3(34, 0, -6))
			var strap := _p(t, LowPoly.box(Vector3(0.05, 0.56, 0.02)), m.leather, Vector3(0.0, 0.42, -0.17), Vector3(-4, 0, -38))
			strap.name = "strap"
			var steel := _mat("star", Color(0.75, 0.78, 0.83), 0.25, 0.85)
			for i in 3:
				var mi := MeshInstance3D.new()
				mi.mesh = Weapons.shuriken_mesh()
				mi.material_override = steel
				mi.position = Vector3(-0.09 + i * 0.08, 0.3 + i * 0.08, -0.185)
				mi.rotation_degrees = Vector3(90, 0, 20 * i)
				mi.scale = Vector3.ONE * 0.6
				t.add_child(mi)
			_flap(t, Vector3(0, 0.02, -0.16), Vector3(0.1, 0.24, 0.02), m.cloth_dark, 1.0)
		"brawler":
			# 민소매 웃옷, 매듭 띠, 넉넉한 바지 자락
			_p(t, LowPoly.cyl(0.22 * _sw, 0.18 * _w, 0.06, 8), m.cloth, Vector3(0, 0.26, 0), Vector3.ZERO, Vector3(1, 1, 0.82))
			_flap(t, Vector3(0.1, 0.06, -0.15), Vector3(0.05, 0.26, 0.02), m.cloth, 1.0, Vector3(0, 0, 10))
			_flap(t, Vector3(0.14, 0.06, -0.13), Vector3(0.05, 0.2, 0.02), m.cloth, 1.0, Vector3(0, 0, -6))


func _build_outfit_arms(style: String) -> void:
	match style:
		"heavy":
			for e in [_elbow_l, _elbow_r]:
				_p(e, LowPoly.sphere(0.065 * _limb, 6, 4), _m.armor, Vector3(0, 0, -0.02))
		"knight", "lancer":
			for e in [_elbow_l, _elbow_r]:
				_p(e, LowPoly.sphere(0.058 * _limb, 6, 4), _m.armor_light, Vector3(0, 0, -0.02))
		"monk":
			for a in [_arm_l, _arm_r]:
				_p(a, LowPoly.cyl(0.075 * _limb, 0.09 * _limb, 0.18, 7), _m.cloth, Vector3(0, -0.14, 0))   # 넓은 소매
		"brawler":
			for s in [-1.0, 1.0]:
				_p(_torso, LowPoly.sphere(0.085 * _limb * 1.12, 7, 4), _m.skin, Vector3(0.24 * s * _sw, 0.6, 0), Vector3.ZERO, Vector3(1.2, 1.0, 1.1))   # 드러난 어깨


## 신발 모양마다 덧붙이는 것 (knee 노드 기준, 발은 -0.43 높이)
func _build_feet(knee: Node3D, style: String) -> void:
	match style:
		"heavy":
			_p(knee, LowPoly.box(Vector3(0.13 * _limb, 0.05, 0.12)), _m.armor_light, Vector3(0, -0.36, -0.08), Vector3(-15, 0, 0))   # 쇠 발등
		"lancer":
			_p(knee, LowPoly.box(Vector3(0.11, 0.04, 0.06)), _m.armor_light, Vector3(0, -0.45, -0.15))   # 쇠 코
			_p(knee, LowPoly.cyl(0.075 * _limb, 0.075 * _limb, 0.03, 7), _m.brass, Vector3(0, -0.33, 0))
		"knight", "rogue":
			_p(knee, LowPoly.cyl(0.078 * _limb, 0.072 * _limb, 0.1, 7), _m[FEET_LOOK[style]], Vector3(0, -0.33, 0))   # 장화 목
		"monk":
			_p(knee, LowPoly.box(Vector3(0.125 * _limb, 0.02, 0.25)), _m.leather, Vector3(0, -0.475, -0.04))   # 짚신 바닥
			for i in 2:
				_p(knee, LowPoly.box(Vector3(0.13 * _limb, 0.015, 0.02)), _m.leather_dark, Vector3(0, -0.42, -0.1 + i * 0.08))
		"shadow":
			for i in 3:
				_p(knee, LowPoly.cyl(0.07 * _limb, 0.07 * _limb, 0.02, 7), _m.cloth_dark, Vector3(0, -0.3 - i * 0.035, 0))   # 감은 끈
		"brawler":
			_p(knee, LowPoly.cyl(0.07 * _limb, 0.068 * _limb, 0.07, 7), _m.cream, Vector3(0, -0.36, 0))   # 발목 붕대


## 머리: 얼굴(눈, 눈썹, 코, 귀) + 머리 모양 + 옷차림에 따른 투구/두건/머리띠
func _build_head(style: String, skin: Material, hair: Material, eye: Material) -> void:
	var h := _head
	var m := _m
	var face_hidden := style == "heavy"
	if not face_hidden:
		_body_meshes.append(_p(h, LowPoly.sphere(0.122, 8, 6), skin, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(0.92, 1.06, 1.0)))
		_p(h, LowPoly.cyl(0.1, 0.07, 0.1, 7), skin, Vector3(0, -0.05, -0.012))
		_p(h, LowPoly.prism(Vector3(0.034, 0.05, 0.05)), skin, Vector3(0, 0.0, -0.116), Vector3(-90, 0, 0))
		for s in [-1.0, 1.0]:
			_p(h, LowPoly.box(Vector3(0.032, 0.016, 0.01)), eye, Vector3(0.042 * s, 0.03, -0.112))
			_p(h, LowPoly.box(Vector3(0.046, 0.013, 0.014)), hair, Vector3(0.043 * s, 0.056, -0.114), Vector3(0, 0, -10 * s))
			_p(h, LowPoly.box(Vector3(0.022, 0.048, 0.032)), skin, Vector3(0.112 * s, 0.01, 0.005))
		_p(h, LowPoly.box(Vector3(0.042, 0.008, 0.008)), _mat("lip", build.skin_color().darkened(0.3), 0.7), Vector3(0, -0.058, -0.106))
	var hair_shown := style in ["knight", "lancer", "monk", "brawler"]
	if hair_shown:
		_build_hair(h, hair, style in ["knight", "lancer"])
	match style:
		"knight":
			# 얼굴이 트인 반투구 + 코 가리개
			_p(h, LowPoly.sphere(0.138, 8, 5), m.armor_light, Vector3(0, 0.06, 0.008), Vector3.ZERO, Vector3(1, 0.78, 1.04))
			_p(h, LowPoly.cyl(0.142, 0.142, 0.024, 8), m.armor, Vector3(0, 0.04, 0.008))
			_p(h, LowPoly.box(Vector3(0.024, 0.085, 0.02)), m.armor, Vector3(0, 0.02, -0.135))
			_p(h, LowPoly.box(Vector3(0.026, 0.05, 0.2)), m.cloth, Vector3(0, 0.16, 0.0))
		"heavy":
			# 얼굴을 다 가리는 투구, T 자 틈, 포인트 색 깃털 장식
			_body_meshes.append(_p(h, LowPoly.cyl(0.135, 0.145, 0.24, 8), m.armor_light, Vector3(0, 0.0, 0)))
			_p(h, LowPoly.sphere(0.136, 8, 4), m.armor_light, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
			_p(h, LowPoly.box(Vector3(0.2, 0.025, 0.03)), m.visor, Vector3(0, 0.035, -0.13))
			_p(h, LowPoly.box(Vector3(0.03, 0.1, 0.03)), m.visor, Vector3(0, -0.02, -0.13))
			_p(h, LowPoly.prism(Vector3(0.12, 0.06, 0.04)), m.armor, Vector3(0, -0.09, -0.13), Vector3(180, 0, 0))
			for i in 5:
				_p(h, LowPoly.box(Vector3(0.03, 0.07 - i * 0.008, 0.06)), m.cloth, Vector3(0, 0.2 - i * 0.012, -0.08 + i * 0.05), Vector3(20 + i * 10, 0, 0))
		"rogue":
			# 두건 + 입 가리개 (눈만 보인다)
			_body_meshes.append(_p(h, LowPoly.sphere(0.155, 8, 6), m.cloth_dark, Vector3(0, 0.04, 0.05), Vector3.ZERO, Vector3(1.0, 1.08, 1.12)))
			_p(h, LowPoly.prism(Vector3(0.14, 0.06, 0.1)), m.cloth_dark, Vector3(0, 0.15, -0.07), Vector3(-30, 0, 0))
			_p(h, LowPoly.box(Vector3(0.21, 0.075, 0.09)), m.suit, Vector3(0, -0.055, -0.07))
			_p(h, LowPoly.cyl(0.13, 0.15, 0.08, 8), m.cloth_dark, Vector3(0, -0.13, 0.02))
		"lancer":
			# 가벼운 투구 + 볼 가리개 + 포인트 색 볏
			_p(h, LowPoly.sphere(0.138, 8, 5), m.armor_light, Vector3(0, 0.06, 0.008), Vector3.ZERO, Vector3(1, 0.8, 1.04))
			for s in [-1.0, 1.0]:
				_p(h, LowPoly.box(Vector3(0.02, 0.1, 0.1)), m.armor_light, Vector3(0.125 * s, -0.02, -0.02), Vector3(0, 0, 6 * s))
			_p(h, LowPoly.box(Vector3(0.022, 0.09, 0.28)), m.cloth, Vector3(0, 0.19, 0.02), Vector3(-6, 0, 0))
			_p(h, LowPoly.box(Vector3(0.028, 0.03, 0.3)), m.armor, Vector3(0, 0.15, 0.02))
		"monk":
			# 포인트 색 머리띠 + 뒤로 날리는 끝
			_p(h, LowPoly.cyl(0.128, 0.128, 0.035, 8), m.cloth, Vector3(0, 0.07, 0.0), Vector3(-6, 0, 0))
			_flap(h, Vector3(0.02, 0.07, 0.12), Vector3(0.035, 0.22, 0.012), m.cloth, -1.0, Vector3(40, 0, 10))
			_flap(h, Vector3(-0.02, 0.07, 0.12), Vector3(0.03, 0.17, 0.012), m.cloth, -1.0, Vector3(46, 0, -8))
		"shadow":
			# 머리를 감싼 복면 (눈 둘레만 트임) + 긴 머리띠 끝
			_body_meshes.append(_p(h, LowPoly.sphere(0.132, 8, 6), m.suit, Vector3(0, 0.035, 0.006), Vector3.ZERO, Vector3(0.96, 1.05, 1.02)))
			_p(h, LowPoly.box(Vector3(0.2, 0.085, 0.09)), m.suit, Vector3(0, -0.05, -0.075))
			_p(h, LowPoly.box(Vector3(0.17, 0.02, 0.07)), m.suit, Vector3(0, 0.068, -0.1))
			_p(h, LowPoly.cyl(0.136, 0.136, 0.03, 8), m.cloth, Vector3(0, 0.09, 0.0), Vector3(-5, 0, 0))
			_flap(h, Vector3(0.0, 0.09, 0.13), Vector3(0.035, 0.3, 0.012), m.cloth, -1.0, Vector3(36, 0, 6))


func _build_hair(h: Node3D, hair: Material, under_helm: bool) -> void:
	var style := build.hair
	if style == 3:
		# 민머리: 살짝 짙은 살결만
		_p(h, LowPoly.sphere(0.126, 8, 5), _mat("stubble", build.skin_color().darkened(0.12), 0.8), Vector3(0, 0.045, 0.01), Vector3.ZERO, Vector3(0.95, 0.85, 1.02))
		return
	_p(h, LowPoly.sphere(0.131, 8, 5), hair, Vector3(0, 0.05, 0.014), Vector3.ZERO, Vector3(0.97, 0.86, 1.04))
	if under_helm:
		_p(h, LowPoly.box(Vector3(0.16, 0.06, 0.05)), hair, Vector3(0, -0.02, 0.1))
		return
	match style:
		0:
			# 짧은 머리: 앞머리를 옆으로 넘겼다
			_p(h, LowPoly.box(Vector3(0.2, 0.045, 0.06)), hair, Vector3(0.012, 0.1, -0.085), Vector3(25, 0, -6))
			for s in [-1.0, 1.0]:
				_p(h, LowPoly.box(Vector3(0.02, 0.06, 0.04)), hair, Vector3(0.113 * s, 0.03, -0.035))
		1:
			# 묶은 머리: 정수리 상투 + 뒤로 늘어진 꽁지
			_p(h, LowPoly.box(Vector3(0.19, 0.035, 0.05)), hair, Vector3(0, 0.105, -0.085), Vector3(30, 0, 0))
			_p(h, LowPoly.sphere(0.048, 7, 4), hair, Vector3(0, 0.165, 0.04))
			_p(h, LowPoly.cyl(0.03, 0.03, 0.03, 6), _m.cloth, Vector3(0, 0.13, 0.05))
			_flap(h, Vector3(0, 0.15, 0.07), Vector3(0.05, 0.2, 0.03), hair, -1.0, Vector3(55, 0, 0))
		2:
			# 뻗친 머리: 뒤로 솟은 가시 머리
			for i in 6:
				var a := -0.9 + i * 0.36
				_p(h, LowPoly.prism(Vector3(0.06, 0.12, 0.05)), hair,
						Vector3(sin(a) * 0.07, 0.13 - absf(a) * 0.02, 0.02 + cos(a) * 0.03), Vector3(-55 + absf(a) * 10, 0, -rad_to_deg(a) * 0.6))
			_p(h, LowPoly.prism(Vector3(0.14, 0.06, 0.05)), hair, Vector3(0, 0.11, -0.095), Vector3(-30, 0, 0))


## 활 시위 당기기 자세 (국궁): 활은 왼손으로 옮겨 앞으로 쭉 뻗어 세워 들고, 오른손은 시위를 잡아 귀 뒤까지 당긴다.
## 다른 동작(후려치기 등)은 예전처럼 오른손에 든 활로 한다
func _bow_arms(delta: float) -> void:
	var want := 1.0 if bow_draw > 0.001 else 0.0
	_bow_amt = move_toward(_bow_amt, want, delta * (9.0 if want > _bow_amt else 5.0))
	_bow_pull = lerpf(_bow_pull, bow_draw, clampf(delta * 14.0, 0.0, 1.0))
	# 활을 쥔 손 바꾸기 (자세가 반쯤 넘어갔을 때)
	var left := _bow_amt > 0.35
	if left != _bow_in_left:
		_bow_in_left = left
		var xf := _bow_holder.transform
		_bow_holder.get_parent().remove_child(_bow_holder)
		(_hand_l if left else _hand_r).add_child(_bow_holder)
		_bow_holder.transform = xf
		if _skin != null:   # 손가락: 당길 때는 오른손 시위 걸기 + 왼손 활 쥐기
			var hs: Array = HandShapes.BOW_DRAW if left else HandShapes.WEAPON.bow
			_skin.set_hand_shape("r", hs[0])
			_skin.set_hand_shape("l", hs[1])
	if _bow_amt <= 0.001:
		if not bow_model.is_empty():
			bow_model.bow.erase("pull_to")
		return
	var a := _bow_amt * _bow_amt * (3.0 - 2.0 * _bow_amt)
	# 옆으로 선다: 왼어깨가 과녁 쪽으로 오게 몸통을 돌리고, 얼굴은 과녁을 본다.
	# 팔 자리는 몸통 기준이라, 몸통이 돈 만큼 거꾸로 돌려 세상 기준 앞을 지킨다
	var yaw := BOW_SIDE_TURN * a
	_torso.quaternion = Quaternion(Vector3.UP, yaw) * _torso.quaternion
	_head.rotation.y -= yaw * 0.85
	var back := Basis(Vector3.UP, -yaw)
	var lh := back * BOW_L_HAND
	# 앞팔: 활대가 위아래로 서게 (위쪽이 살짝 바깥으로), 시위가 몸 쪽
	var sl := _solve_arm(_arm_l, _elbow_l, _wrist_l, {"hand": lh, "dir": back * Vector3(-0.08, 1.0, 0.0).normalized(),
			"side": back * Vector3(0, 0, -1)}, Vector3(-0.6, -1.0, 0.2))
	# 당기는 손: 활 앞에서 시위를 잡아 귀 뒤로 (처음엔 쭉, 끝에서 천천히)
	var e := 1.0 - (1.0 - _bow_pull) * (1.0 - _bow_pull)
	var rh := back * BOW_R_START.lerp(BOW_R_ANCHOR, e)
	var to_bow := (lh - rh).normalized()
	var sr := _solve_arm(_arm_r, _elbow_r, _wrist, {"hand": rh, "dir": to_bow, "side": Vector3(0, 1, 0), "free_side": true},
			Vector3(1.0, 0.1, 0.9))
	_arm_l.transform.basis = Basis(Quaternion(_arm_l.transform.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(sl[0] * (PI / 180.0))), a))
	_elbow_l.transform.basis = Basis(Vector3.RIGHT, lerpf(_l_elbow, float(sl[2]), a))
	_wrist_l.transform.basis = Basis(Quaternion(_wrist_l.transform.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(sl[1] * (PI / 180.0))), a))
	_arm_r.transform.basis = Basis(Quaternion(_arm_r.transform.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(sr[0] * (PI / 180.0))), a))
	_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, float(sr[2]), a)
	_wrist.transform.basis = Basis(Quaternion(_wrist.transform.basis.orthonormalized()).slerp(Quaternion(Basis.from_euler(sr[1] * (PI / 180.0))), a))
	# 시위(오늬)는 오른손에, 화살은 오늬에서 활 손잡이 위를 지나 앞으로
	if not bow_model.is_empty() and _bow_in_left:
		var bp: Dictionary = bow_model.bow
		var nock: Node3D = bp.nock
		var hand_w := _wrist.global_position
		bp.pull_to = (nock.get_parent() as Node3D).to_local(hand_w)
		var arrow: Node3D = bp.arrow
		var rest_w := _bow_holder.global_position + _bow_holder.global_basis.y.normalized() * 0.04
		var dir := rest_w - nock.global_position
		if dir.length() > 0.05:
			var sc := arrow.global_basis.get_scale()
			arrow.global_basis = Basis.looking_at(dir.normalized(), _torso.global_basis.y).scaled(sc)
