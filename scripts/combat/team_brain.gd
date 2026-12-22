class_name TeamBrain
extends Node
## 2대2 AI 의 판단 (방장 컴퓨터에서만): 누구를 노릴지 정하고, 같은 편끼리 겹치지 않게 한다.
## 1대2·1대3(SquadDirector)과 달리 공격을 서로 맞추지 않는다: 양쪽 머릿수가 같으니 저마다 마음껏 싸운다.
##  - 가까운 상대를 노리되, 우리 편이 이미 맡은 상대는 조금 멀게 친다 (둘이 한 사람만 몰아치지 않게)
##  - 지금 싸우는 상대를 웬만하면 바꾸지 않는다. 휘두르는 도중에는 절대 바꾸지 않는다

const PICK_EVERY := 0.5
const KEEP := 3.0              # 지금 상대는 이만큼(m) 가깝게 친다
const SHARED := 4.0            # 우리 편이 이미 맡은 상대는 이만큼 멀게 친다

const SEPARATION := 1.7        # 우리 편과 이보다 가까우면 비켜 선다

const ZONE_PULL := 5.0         # 점령전: 자리에 들어와 있는 상대는 이만큼 가깝게 친다

var all: Array = []            # 네 명 모두
var zone: Conquest             # 점령전이면 규칙 (AI 가 자리로 가고 지킨다)
var members: Array = []        # 이 컴퓨터가 움직이는 AI
var _pick_t := 0.0


func setup_team(ais: Array, bodies: Array) -> void:
	all = bodies
	members = ais
	for d in ais:
		(d as Duelist).team_brain = self
	pick_targets()


func _physics_process(delta: float) -> void:
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = PICK_EVERY
		pick_targets()


func pick_targets() -> void:
	for m in members:
		var d := m as Duelist
		if not is_instance_valid(d) or d.dead or (d.state in ["windup", "strike"] and d.target and not d.target.dead):
			continue
		var best: Fighter = null
		var best_s := INF
		for b in all:
			if not is_instance_valid(b) or b.dead or d.is_ally(b):
				continue
			var s: float = d.global_position.distance_to(b.global_position)
			if b == d.target:
				s -= KEEP
			if zone and zone.contains(b.global_position):
				s -= ZONE_PULL
			if _taken(d, b):
				s += SHARED
			if s < best_s:
				best_s = s
				best = b
		if best != null:
			d.target = best


## 우리 편 누가 이미 이 상대와 싸우고 있나
func _taken(d: Duelist, foe: Fighter) -> bool:
	for b in all:
		if b == d or not is_instance_valid(b) or b.dead or not d.is_ally(b):
			continue
		if (b.opponent if b is Player else b.target) == foe and b.global_position.distance_to(foe.global_position) < 7.0:
			return true
	return false


## 같은 편끼리만 비켜 선다 (상대에게는 붙어야 하니까)
func separation(d: Duelist) -> Vector3:
	var push := Vector3.ZERO
	for m in all:
		if m == d or not is_instance_valid(m) or m.dead or not d.is_ally(m):
			continue
		var v: Vector3 = d.global_position - m.global_position
		v.y = 0
		var l := v.length()
		if l < SEPARATION:
			push += (v / l if l > 0.05 else Vector3.RIGHT) * (SEPARATION - l) * 4.0
	return push
