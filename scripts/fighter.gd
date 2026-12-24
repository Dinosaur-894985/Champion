class_name Fighter
extends CharacterBody3D
## 싸우는 몸의 공통 바탕: 사람(Player), AI(Duelist), 온라인 상대(NetDuelist).
## AI 가 사람뿐 아니라 다른 AI 나 온라인 상대와도 싸울 수 있게, 서로를 볼 때 묻는 것들을 여기 모았다.
## 편(team): 0 = 편 없음(1대1, 1대2·1대3: 모두가 상대), 1·2 = 2대2 의 두 팀. 같은 편은 때려도 다치지 않는다.

var team := 0
var seat := -1                  # 2대2 자리 번호 0~3 (scripts/net/team_net.gd), 아니면 -1

## 캐릭터 (능력치, 특수 스킬). 씬에 넣기 전에 정해 둔다.
var build: CharacterBuild
## 들고 있는 무기 (Weapons.WEAPONS). 빌드에서 정해진다.
var weapon := "sword"
var ammo_max := 0               # 던지거나 쏘는 무기가 한 번에 들 수 있는 수
var max_hp := 100
var hp := 100
var dead := false
var skills: SkillKit
## 막기 방향 (AttackDir). 공격과 방향이 같아야 완벽히 막힌다.
var guard_dir := AttackDir.SIDE
var sm := StateMachine.new()    # 행동 상태
var safe_t := 0.0                # 점령전: 다시 나온 직후 다치지 않는 남은 시간 (scripts/net/conquest.gd)
signal emoted(id: String)        # 감정 표현을 시작했다 (Emote.LIST). 온라인이면 상대 화면에도 보낸다
signal emote_stopped             # 도중에 멈췄거나 끝났다
var decoy: Decoy                # 내가 남긴 분신 (AI 가 노린다)
var blocking: bool:
	get: return sm.state == "block"


## 던져서 손에 없는 방패 (Projectile). 손에 돌아오면 스스로 사라진다
var shield_fly: Projectile


func shield_away() -> bool:
	return is_instance_valid(shield_fly) and not shield_fly.is_queued_for_deletion()


## 던진 방패가 손에 돌아왔다 (Projectile 이 부른다)
func catch_shield() -> void:
	shield_fly = null


## 방패가 있어야 하는 동작인데 방패가 날아가 있나
func needs_shield(data: Dictionary) -> bool:
	return shield_away() and (data.get("bash", false) or str(data.get("shot", "")) == "shield")


## 막을 때 드는 기력 배율. 방패를 던져 놓은 동안은 칼로만 막아 훨씬 많이 든다
func block_cost_mult() -> float:
	return Weapons.stat(weapon, "bare_block_cost" if shield_away() else "block_cost")


## 같은 편인가 (자기 자신도 같은 편. 편이 없으면 아무도 같은 편이 아니다)
func is_ally(other) -> bool:
	return team != 0 and other is Fighter and (other as Fighter).team == team


## 이 공격은 그냥 지나간다: 우리 편이 했거나, 다시 나온 직후다
func passes(attacker) -> bool:
	return is_ally(attacker) or safe_t > 0.0


## 공격이 이 몸에 닿았다. 결과: "hit", "blocked", "parried", "dodged", ... "pending"(온라인: 곧 알려 준다)
func hit_by(_info: Dictionary, _attacker: Node3D) -> String:
	return "none"


func take_grab(_info: Dictionary, _attacker: Node3D) -> String:
	return "none"


## 맞아서 체력이 lost 만큼 줄었다 (맞은 쪽 컴퓨터에서만). 변칙 규칙의 날리기와 흡혈 (scripts/net/party_rules.gd)
func party_hit(lost: int, attacker: Node3D, info: Dictionary) -> void:
	if lost <= 0 or PartyRules.active.is_empty() or not (attacker is Fighter):
		return
	if PartyRules.on("vampire"):
		if attacker is NetDuelist:
			(attacker as NetDuelist).link.send_drain(self, attacker, lost)   # 체력은 그 몸을 움직이는 컴퓨터가 안다
		else:
			(attacker as Fighter).drain(lost)
	if PartyRules.on("fling") and not dead and not _in_special() and float(info.get("pull", 0.0)) <= 0.0:
		var away := global_position - attacker.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else global_basis.z
		var f := PartyRules.fling(lost)
		call("apply_throw", away * f.x + Vector3.UP * f.y)


## 흡혈: 내가 준 피해의 일부를 되찾는다
func drain(damage: int) -> void:
	if dead or damage <= 0 or hp >= max_hp:
		return
	hp = mini(hp + maxi(1, roundi(damage * PartyRules.DRAIN)), max_hp)
	emit_signal("hp_changed", hp, max_hp)
	SkillFx.ring(get_parent(), global_position + Vector3.UP * 0.1, Color(1.0, 0.3, 0.4), 1.1, 0.3)


## 필살기를 쓰는 중인가 (맞아도 밀려나지 않는다)
func _in_special() -> bool:
	return sm.state == "special"


## 상대 공격이 빗나갔다고 알려 준다. 막 피한 참이면 true
func notify_whiff(_attacker: Node3D) -> bool:
	return false


func attack_threat() -> bool:
	return false


func attack_dir() -> String:
	return ""


func is_attacking() -> bool:
	return attack_threat()


func is_hanging() -> bool:
	return sm.state == "hang"


func is_sliding() -> bool:
	return sm.state == "slide"


# ---------------- 자리 바꾸기, 벽 세우기 (SkillSwap, SkillWall) ----------------

const SLIP_SPEED := 4.0          # 남의 머리 위에서 미끄러져 내려오는 빠르기

var skill_wall: SkillWall        # 내가 세워 둔 벽
var _swap_free_t := 0            # 겹친 몸이 서로 밀어내지 않게 하는 순번


## 지금 자리를 바꿀 수 있는 상태인가 (온라인 상대 몸은 그 컴퓨터가 정한다)
func can_be_swapped() -> bool:
	return not dead


## pos 로 옮겨지며 뒤로 돌아선다 (바뀐 상대를 계속 마주 본다)
func swap_to(pos: Vector3, other: Node3D) -> void:
	_swap_reset()
	global_position = pos
	rotation.y = wrapf(rotation.y + PI, -PI, PI)
	velocity = Vector3.ZERO
	# 물리 엔진에선 (온라인에선 화면에서도) 상대 몸이 아직 이 자리에 남아 있다: 잠깐 서로 부딪히지 않게.
	# 안 그러면 겹친 몸이 서로를 멀리 튕겨 낸다
	if other is PhysicsBody3D:
		add_collision_exception_with(other)
		_swap_free_t += 1
		var mine := _swap_free_t
		await get_tree().create_timer(0.5, false).timeout
		if mine == _swap_free_t and is_instance_valid(other):
			remove_collision_exception_with(other)


## 다른 사람 머리 위에는 서 있을 수 없다: 옆으로 미끄러져 내려온다.
## (안 그러면 아래 사람은 위를 못 때리고 위 사람은 아래를 못 때려 싸움이 끝나지 않는다)
func _slip_off(delta: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var under := c.get_collider() as Fighter
		if under == null or c.get_normal().y < 0.5 or under.global_position.y > global_position.y - 1.0:
			continue
		var away := global_position - under.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else global_transform.basis.x
		move_and_collide(away * SLIP_SPEED * delta)
		return


## 하던 움직임을 멈춘다 (Player, Duelist 가 채운다)
func _swap_reset() -> void:
	pass
