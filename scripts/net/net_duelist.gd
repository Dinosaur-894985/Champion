class_name NetDuelist
extends Duelist
## 온라인 상대: AI 결투사(Duelist)의 몸과 동작을 그대로 쓰되, 스스로 판단하지 않고
## 상대 컴퓨터가 보낸 대로 움직이고 휘두른다 (scripts/net/net_match.gd 가 메시지를 넣어 준다).
##
##  - 위치, 바라보는 방향, 막기 방향, 경직 같은 상태: 빠른 메시지(초당 60번)를 따라간다.
##    위치는 들쭉날쭉 와도 부드럽게 이어 그린다 (scripts/net/net_interp.gd).
##  - 공격: "공격 시작" 메시지를 받으면 상대가 고른 동작을 상대의 준비 시간 그대로 휘두른다.
##    휘두른 칼이 내 캐릭터에 닿았는지, 막았는지는 내 컴퓨터가 정한다 (맞는 쪽 화면 기준).
##  - 내가 이 캐릭터를 때린 결과는 상대 컴퓨터가 정해서 보내 준다. 그래서 여기서 맞는 처리는 하지 않는다.
##
## 몸 모양과 애니메이션 코드는 Duelist(scripts/duelist.gd), BodyRig 를 그대로 쓴다.

## Player 가 이 몸을 때릴 때 직접 처리하지 않게 하는 표시
var net_puppet := true

## 메시지를 주고받는 대결 (1대1 NetMatch, 2대2 TeamMatch). send_hit·send_projectile_result·acts·judges·affected 를 가진다
var link: Node

## 받은 상태
var _snap_pos := Vector3.ZERO
var _snap_vel := Vector3.ZERO
var _snap_yaw := 0.0
var _snap_floor := true
var _snap_state := "free"
var _snap_at := 0.0           # 받은 때 (초)
var _has_snap := false
var _interp := NetInterp.new()

## 지금 휘두르는 공격 (상대가 보낸 것)
var _net_info := {}
var _net_wind := 0.5

const SNAP_LIMIT := 3.0        # 이만큼 넘게 어긋나면 바로 옮긴다 (점멸, 되감기)
const SMOOTH := 22.0           # 그릴 자리가 갑자기 바뀌면 이 빠르기로 따라간다 (튀지 않게)


func _ready() -> void:
	difficulty = "normal"
	super._ready()
	active = false


## 받은 위치·상태 (NetMatch 가 넣는다)
func apply_snapshot(pos: Vector3, vel: Vector3, yaw: float, on_floor: bool, st: String, guard: String,
		new_hp: int, new_stamina: float, new_gauge: float, sent_ms := -1.0) -> void:
	_snap_pos = pos
	_snap_vel = vel
	_snap_yaw = yaw
	_snap_floor = on_floor
	_snap_at = _now()
	var now := Net.now_ms()
	_interp.push(sent_ms if sent_ms >= 0.0 else now, now, pos, vel, yaw)
	if not _has_snap:
		_has_snap = true
		global_position = pos
		rotation.y = yaw
	if new_hp != hp and not dead:
		hp = new_hp
		hp_changed.emit(hp, max_hp)
	if absf(new_stamina - stamina) > 0.5:
		stamina = new_stamina
		stamina_changed.emit(stamina, max_stamina)
	if absf(new_gauge - gauge) > 0.5:
		gauge = new_gauge
		gauge_changed.emit(gauge, Weapons.GAUGE_MAX)
	if guard in AttackDir.ALL:
		if guard != guard_dir and state == "block":
			guard_dir = guard
			rig.set_pose(Weapons.body_pose(weapon, MoveSet.block_pose(guard_dir)), 22.0)
		guard_dir = guard
	_set_remote_state(st)


func _set_remote_state(st: String) -> void:
	var prev := _snap_state
	_snap_state = st
	if dead:
		return
	if st == "dash" and prev != "dash":
		_play("dash")
		var v := Vector3(_snap_vel.x, 0, _snap_vel.z)
		if v.length() > 0.5:
			rig.dash_pulse(global_transform.basis.inverse() * v.normalized())
	rig.low = 1.0 if st == "slide" else 0.0
	var attacking := state in ["windup", "strike", "recover"]
	match st:
		"block", "iron":
			if not attacking and state != "block":
				sm.go("block")
		"stagger":
			if state != "stagger":
				sm.go("stagger", {"time": 3.0, "big": true})
		_:
			if state in ["block", "stagger"]:
				_back_to_neutral()


## 상대가 공격을 시작했다. wind: 상대 화면에서 남은 준비 시간, info: 상대가 계산한 피해와 성질
func net_attack(move: String, wind: float, info: Dictionary) -> void:
	if dead:
		return
	if not Weapons.move(weapon, move).has("body"):
		move = "slash1"   # 이 몸으로 그릴 수 없는 동작이면 기본 베기 모양으로
	_attack = move
	_net_info = info
	_hit_done = false
	if Weapons.move(weapon, move).has("projectile") or move == "special":
		ammo = ammo_max   # 던질 수 있는지는 상대 컴퓨터가 이미 확인했다
	_net_wind = maxf(wind, 0.0)
	_combo_left = 0
	sm.go("windup")


## 상대가 차지 베기를 모으기 시작했다 (놓을 때 net_attack("charge") 가 온다)
## 상대가 차지(활 시위)를 얼마나 모아 놓았나 (모르면 -1)
func _shot_level() -> float:
	return float(_net_info.get("lv", -1.0))


func net_charge() -> void:
	if dead:
		return
	_attack = "charge"
	_net_info = {}
	_net_wind = 99.0
	sm.go("windup")


## 상대가 휘두르려다 멈췄다 (속임수)
func net_feint() -> void:
	if state == "windup" and not dead:
		_play("feint")
		_back_to_neutral()


## 내 공격이 상대 컴퓨터에서 맞았다 (보이는 효과만. 체력은 상대가 보낸 값을 쓴다)
func net_hit_fx(result: String, damage: int, dir: Vector3, big: bool) -> void:
	match result:
		"hit", "guard_broken", "wrong_guard":
			var r: Dictionary = MoveSet.REACTIONS["stagger" if big else "flinch"]
			rig.hit_kick(global_transform.basis.inverse() * dir, float(r.kick))
			if result == "guard_broken":
				rig.react("guard_break")
			_play(_wsnd("hit", str(target.weapon) if target else ""))
			if big:
				_play("hit_big", -4.0)
			Fx.impact(get_parent(), global_position + Vector3(0, 1.3, 0) - dir * 0.3, -dir + Vector3.UP * 0.4,
					Color(0.75, 0.1, 0.08), 22 if big else 12)
			if damage > 0:
				_spawn_number(damage, big)
		"blocked", "parried":
			_play(_wsnd("clash"))
		"dodged":
			combat_event.emit("상대가 피했다!", Color(1.0, 0.7, 0.4))


## 다른 사람이 이 몸을 때렸다 (2대2): 체력이 준 것을 보고 살짝 움찔하는 모습만
func net_hurt(damage: int) -> void:
	rig.hit_kick(Vector3(0, 0, 1), 0.6 if damage < 25 else 1.2)
	Fx.impact(get_parent(), global_position + Vector3(0, 1.3, 0), Vector3.UP, Color(0.75, 0.1, 0.08), 8)


func is_hanging() -> bool:
	return _snap_state == "hang"


func is_sliding() -> bool:
	return _snap_state == "slide"


## 라운드에서 졌다 (방장이 정한 결과)
func net_die() -> void:
	if dead:
		return
	hp = 0
	hp_changed.emit(hp, max_hp)
	var d := Vector3.FORWARD
	if target:
		d = global_position - target.global_position
		d.y = 0
		d = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	_die(d)


## 점령전: 이 몸이 at 에서 다시 나왔다. 쓰러져 있던 자리 기록을 이어 그리지 않게 비운다
func net_revive(at: Vector3, yaw: float) -> void:
	_interp = NetInterp.new()
	_has_snap = false
	_snap_state = "free"
	_net_info = {}
	revive(at, yaw)
	active = false


func _now() -> float:
	return Time.get_ticks_usec() * 0.000001


# ---------------- 매 프레임: AI 대신 받은 대로 ----------------

func _physics_process(delta: float) -> void:
	if target and is_instance_valid(target):
		var to_t := target.global_position - global_position
		to_t.y = 0
		_dist = to_t.length()
		_dir = to_t / maxf(_dist, 0.001)
		_dy = target.global_position.y - global_position.y
	_iframes = 0.0
	_turn_speed = TURN_SPEED
	skills.tick(delta)   # 스킬 효과가 보이는 시간 (방벽, 표식, 투명, 느려짐)
	if not dead:
		sm.tick(delta)
	_follow(delta)
	_footsteps(delta)


## 받은 자리를 부드럽게 따라간다 (NetInterp: 모아 둔 위치 사이를 이어 그리고, 늦으면 살짝 앞질러 그린다)
func _follow(delta: float) -> void:
	if not _has_snap:
		return
	var s := _interp.sample(Net.now_ms())
	var want: Vector3 = s.pos
	var v: Vector3 = s.vel
	if want.distance_to(global_position) > SNAP_LIMIT:
		global_position = want
	else:
		# 속도만큼 먼저 움직이고 남은 차이를 부드럽게 줄인다 (따라가느라 뒤처지지 않게)
		var real_dt := delta / maxf(Engine.time_scale, 0.05)
		global_position += v * real_dt
		global_position = global_position.lerp(want, 1.0 - exp(-SMOOTH * real_dt))
	velocity = v
	if not dead:
		rotation.y = lerp_angle(rotation.y, float(s.yaw), 1.0 - exp(-30.0 * delta))


## 내 화면의 이 몸이 상대 실제 모습보다 일부러 늦게 그려지는 시간 (밀리초)
func view_delay() -> float:
	return _interp.view_delay()


func _process(delta: float) -> void:
	rig.airborne = not _snap_floor and _snap_state not in ["climb", "grapple", "hang", "zip", "wallrun"]
	rig.vy = _snap_vel.y
	rig.animate(delta, global_transform.basis.inverse() * Vector3(_snap_vel.x, 0, _snap_vel.z))
	_net_web(delta)
	_update_rope()
	_update_trails()
	_skill_visuals(delta)


func _move_state() -> String:
	return _snap_state


var _blink_from := Vector3.ZERO
var _blink_wait := 0.0
var _web_t := 0.0


## 점멸 잔상과 갈고리 줄 (받은 자리로 판단)
func _net_web(delta: float) -> void:
	if _blink_wait > 0.0:
		_blink_wait -= delta
		if global_position.distance_to(_blink_from) > 2.0:
			SkillFx.blink_smear(get_parent(), rig, _blink_from, global_position)
			_blink_wait = 0.0
	if _rope.attached and not _hooking:
		_web_t += delta
		if _web_t > 0.3 and _snap_state != "grapple":
			_rope.release()


## 온라인으로 주고받는 스킬 이름 (NetMatch, TeamMatch 가 이것만 받는다)
const SKILL_MSGS := ["decoy", "time_slow", "reflect", "rewind", "mark", "mark_end", "sprint", "sprint_off", "cloak_off",
		"blink", "haste", "iron_guard", "grapple", "swap", "barricade", "wall_off", "steal"]


## 상대가 스킬을 썼다 (NetMatch 가 넣는다). 효과가 이 화면에서도 보이게 한다.
## 상대를 느리게 하거나 표식을 붙이는 것은 내 캐릭터(target)에 직접 건다 (내 컴퓨터가 내 몸을 움직이니까).
func net_skill(skill: String, m: Dictionary) -> void:
	if dead:
		return
	if CharacterBuild.SKILLS.has(skill) and skill != "steal":
		skills.last_used = skill   # 내가 훔쳐 쓸 수 있다
	if CharacterBuild.SKILLS.has(skill) and not skill in ["sprint", "blink", "haste", "iron_guard", "steal"]:
		_announce(skill)
	match skill:
		"swap":
			_cast_hand(0.35)   # 자리는 NetMatch / TeamMatch 가 정한다
		"barricade":
			var p := NetMatch.vec(m.get("p"))
			if p.is_finite() and p.distance_to(global_position) < 10.0:
				SkillWall.raise(self, {"pos": p, "yaw": float(m.get("y", 0.0)), "h": float(m.get("h", 2.0)), "pillar": bool(m.get("u", false))}, false)
			_cast_hand(0.4)
		"wall_off":
			if is_instance_valid(skill_wall):
				skill_wall.crumble(-global_basis.z)
		"steal":
			_steal_fx()
		"decoy":
			var p = m.get("p", [])
			var at := global_position
			if p is Array and p.size() == 3:
				at = Vector3(float(p[0]), float(p[1]), float(p[2]))
				if at.distance_to(global_position) > 6.0:
					at = global_position
			if is_instance_valid(decoy):
				decoy._vanish(false)
			decoy = Decoy.spawn(get_parent(), self, at, float(m.get("y", rotation.y)), build, weapon)
			skills.cloak_t = float(CharacterBuild.SKILLS.decoy.cloak)
			Audio.play("decoy", self)
		"time_slow":
			var d: Dictionary = CharacterBuild.SKILLS.time_slow
			for b in link.affected(self, float(d.range)):
				b.skills.apply_slow(float(d.slow), float(d.duration), "time")
			_time_slow_fx()
		"reflect":
			skills.barrier_t = float(CharacterBuild.SKILLS.reflect.duration)
			_barrier_flash = 1.0
			_cast_hand(0.35)
			Audio.play("reflect", self)
		"rewind":
			# 몸은 받은 자리대로 움직인다 (상대 화면에서 실제로 되감긴다). 여기선 모습만.
			var dest := global_position
			var p = m.get("p", [])
			if p is Array and p.size() == 3:
				dest = Vector3(float(p[0]), float(p[1]), float(p[2]))
			else:
				var pt := skills.rewind_point()
				if not pt.is_empty():
					dest = pt.pos
			skills.clear_history()
			_rewind_begin_fx(dest)
		"mark":
			if target and is_instance_valid(target):
				target.skills.set_mark(float(CharacterBuild.SKILLS.mark.duration))
			_mark_cast_fx()
		"mark_end":
			skills.marked_t = 0.0   # 내가 붙인 표식이 상대 쪽에서 쓰였다
		"sprint":
			skills.sprint_on = true
			_announce("sprint")
			_sprint_on_fx()
		"sprint_off":
			if skills.sprint_on:
				Audio.play("sprint_off", self)
			skills.sprint_on = false
		"blink":
			# 자리는 다음 받은 위치로 바뀐다: 크게 옮겨지면 그때 잔상을 늘어놓는다
			_blink_from = global_position
			_blink_wait = 0.4
			_play("blink")
		"grapple":
			var p = m.get("p", [])
			if p is Array and p.size() == 3:
				_grap_point = Vector3(float(p[0]), float(p[1]), float(p[2]))
				_grap_on_target = false
				_hooking = false
				_web_t = 0.0
				_web_shot_fx(_grap_point)
				_play("grapple")
		"haste":
			skills._haste_t = float(CharacterBuild.SKILLS.haste.duration)
			_haste_fx()
		"iron_guard":
			SkillFx.body_ghost(get_parent(), rig, SkillVfx.IRON, 0.45, 1.2, 0.0, 1.0, 0.0, 0.12)
			SkillVfx.iron(get_parent(), global_position)
		"cloak_off":
			skills.cloak_t = 0.0


## 발소리: 몸을 직접 옮기니 바닥에 닿았는지는 받은 값으로
func _footsteps(delta: float) -> void:
	if not _snap_floor or state in ["stagger", "dead"] or _snap_state == "dash":
		return
	var hspeed := Vector2(_snap_vel.x, _snap_vel.z).length()
	if hspeed < 1.0:
		return
	_step_dist += hspeed * delta
	if _step_dist >= (2.1 if hspeed > 6.5 else 1.6):
		_step_dist = 0.0
		Audio.step(global_position, 2.0)


# ---------------- AI 판단 끄기 ----------------

func on_target_emote(_id: String) -> void:
	pass   # 받아 줄지는 상대가 정한다

func _think() -> void:
	pass


func _neutral_update(_delta: float) -> void:
	pass


func _try_feint() -> bool:
	return false


func _back_to_neutral() -> void:
	sm.go("idle")
	rig.set_pose(MoveSet.BODY_POSES.guard, 10.0)
	rig.glow(rig.blade_mat.emission, 0.0)
	rig.tremble = 0.0
	rig.reach = 0.0
	rig.leg_kick = 0.0
	_net_info = {}
	if _snap_state in ["block", "iron"]:
		sm.go("block")


func _block_update(_delta: float) -> void:
	pass


func _stagger_update(_delta: float) -> void:
	_turn_speed = 0.0
	if _state_t >= 3.0:
		_back_to_neutral()


func _windup_enter(d: Dictionary) -> void:
	super._windup_enter(d)
	_windup_len = maxf(_net_wind, 0.0)


func _recover_update(delta: float) -> void:
	var data: Dictionary = _mv(_attack)
	rig.glow(rig.blade_mat.emission, move_toward(rig.glow_energy(), 0.0, delta * 10.0))
	if _state_t >= float(data.ai_recover) * _atk_mult():
		_back_to_neutral()


## 이 몸이 휘두르는 칼은 보이기만 한다. 내 캐릭터에 닿았는지는 상대 컴퓨터가 휘두른 칼로 보고
## "맞았는지 봐 줘" 메시지를 보내면, 내 컴퓨터가 내 막기·피하기로 정한다 (NetMatch._on_hit_request).
func _try_hit(_data: Dictionary) -> void:
	pass


func _try_grab(_data: Dictionary) -> void:
	pass


## 필살기의 순간이동 같은 것은 받은 위치로 그린다 (여기서 몸을 옮기지 않는다)
func _special_strike(_data: Dictionary) -> void:
	pass


## 무기별 필살기: 이 몸은 보이기만 한다 (맞았는지는 상대 컴퓨터가 정한다, 몸은 받은 위치로)
func _ult_live() -> bool:
	return false


## 상대가 누르던 필살기를 놓았다 / 돌던 수리검을 날렸다 (NetMatch "ult")
func net_ult(kind: String) -> void:
	if dead:
		return
	match kind:
		"release":
			if _attack == "special" and state == "windup":
				_windup_len = minf(_windup_len, _state_t)
		"orbit_fire":
			if is_instance_valid(_ult_orbit) and target:
				_ult_orbit.fire(target.global_position + Vector3.UP * 1.1)


## 내가 이 몸을 때렸다: 상대 컴퓨터에 맞았는지 물어본다. 결과는 곧 돌아온다 ("pending").
## 수리검처럼 날아가는 것은 상대 화면에도 똑같이 날아가 거기서 정해지니 여기서는 그냥 지나간다.
func take_hit(info: Dictionary, _from: Vector3, attacker: Node3D = null) -> String:
	# 다른 컴퓨터가 움직이는 몸의 공격은 그 컴퓨터가 물어본다 (2대2: 남의 싸움을 두 번 세지 않게)
	if dead or link == null or is_ally(attacker) or not link.acts(attacker):
		return "none"
	var w := str(attacker.get("weapon")) if attacker and attacker.get("weapon") != null else "sword"
	var mv := str(info.get("move", ""))
	if info.get("reflected", false):
		link.send_hit("hit", info, self, attacker)   # 내가 방벽으로 되돌려 보낸 것: 상대 컴퓨터가 판정한다
		return "pending"
	if info.get("projectile", false) and skills.barrier_up():
		_barrier_flash = 1.0
		SkillVfx.reflect_hit(get_parent(), _barrier.global_position, -global_basis.z, false)
		return "blocked"   # 상대 방벽 (되돌아오는 것은 상대 컴퓨터가 정해서 보낸다)
	if Weapons.move(w, mv).has("projectile") or (mv == "special" and str(Weapons.move(w, "special").get("effect", "")) in ["storm", "volley"]):
		return "none"
	link.send_hit("hit", info, self, attacker)
	return "pending"


func take_grab(info: Dictionary, attacker: Node3D) -> String:
	if dead or link == null or is_ally(attacker) or not link.acts(attacker):
		return "none"
	link.send_hit("grab", info, self, attacker)
	return "pending"


## 이 몸이 던진 수리검(상대가 던진 것을 내 화면에 그린 것)이 내 캐릭터에 닿은 결과를 상대에게 알려 준다
func on_projectile_result(result: String, info: Dictionary, body: Node3D) -> void:
	if link and link.judges(body):
		link.send_projectile_result(result, info, self, body)


func apply_knockback(_vec: Vector3) -> void:
	pass


func apply_throw(_vec: Vector3) -> void:
	pass


func on_pickup(_kind: String) -> void:
	pass
