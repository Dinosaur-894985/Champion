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
var decoy: Decoy                # 내가 남긴 분신 (AI 가 노린다)
var blocking: bool:
	get: return sm.state == "block"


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
