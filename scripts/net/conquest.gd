class_name Conquest
extends Node3D
## 2대2 점령전: 경기장 가운데 자리를 먼저 need 초 지킨 팀이 라운드를 이긴다.
##
##  - 우리 편만 CAPTURE 초 서 있으면 우리 땅이 된다. 둘이 같이 서 있으면 더 빠르다
##  - 우리 땅이면 자리를 비워도 시간이 쌓인다. 상대가 들어와 있는 동안은 멈춘다
##  - 쓰러지면 RESPAWN 초 뒤 자기 진영에서 다시 나온다 (잠깐 다치지 않고, 먼저 공격하면 풀린다)
##  - LIMIT 초가 지나면 더 오래 지킨 팀이 이긴다 (똑같으면 누가 앞설 때까지)
##
##  자리의 주인과 시간은 방장이 정해 초당 다섯 번 모두에게 보낸다("zone"). 받은 사이에는 저마다 이어서 센다.
##  다시 나오기는 그 몸을 움직이는 컴퓨터가 정하고 알린다("up"). 보이는 것은 CaptureZone, 화면 표시는 ConquestStrip.

static var need := 45.0       # 점검에서는 짧게 줄인다
const CAPTURE := 2.5
const PAIR_SPEED := 1.5        # 둘이 함께 서 있으면 이만큼 빠르게 차지한다
const FADE := 0.4              # 아무도 없으면 차지하던 것이 이 빠르기로 풀린다
const LIMIT := 180.0
const RESPAWN := 5.0
const SAFE := 2.0
const SEND_EVERY := 0.2
const HEIGHT := 3.2            # 자리 위 이 높이까지가 안 (통나무 다리 위는 밖)

## 맵마다 자리 (늘 한가운데, 엄폐물과 길에 맞춘 크기)
const ZONES := {
	"a": {"r": 5.0, "name": "결투 원"},
	"b": {"r": 5.2, "name": "착륙장"},
	"c": {"r": 5.0, "name": "통나무 다리 밑"},
	"d": {"r": 5.4, "name": "사원 앞마당"},
	"e": {"r": 3.4, "name": "가운데 칸"},      # 양옆 컨테이너 사이
	"f": {"r": 5.0, "name": "시계판"},
}

signal owner_changed(team: int)

var game: Game
var link: TeamMatch
var arena: Arena
var bodies: Array = []
var radius := 5.0
var zone_name := ""

var holder := -1                # 지금 주인 (-1 없음, 0·1 팀)
var cap := 0.0                  # 차지하는 정도 0~1
var cap_team := -1              # 차지하고 있는 팀
var score := [0.0, 0.0]         # 지킨 시간
var inside := [0, 0]            # 자리에 서 있는 사람 수
var time := 0.0
var _send_t := 0.0
var _up_at := {}                # 자리 번호 -> 다시 나올 때 (time)
var _warned := [0, 0]           # 알린 남은 초
var _zone: CaptureZone


static func on() -> bool:
	return Net.online and Net.link().team != null and str(Net.link().settings.get("mode", "duel")) == "zone"


func setup(m: TeamMatch) -> void:
	link = m
	game = m.game
	arena = game.arena
	bodies = m.bodies
	var z: Dictionary = ZONES.get(arena.layout, ZONES.a)
	radius = z.r
	zone_name = z.name
	# 바닥이 무너지면 다시 나올 곳이 없다. 떨어진 사람은 가운데가 아니라 자기 진영에 선다
	arena.director.collapse = false
	arena.spawn_rule = spawn_for
	for b in bodies:
		var f := b as Fighter
		f.died.connect(_on_died.bind(f))
	game.player.attack_started.connect(func(_k: String): game.player.safe_t = 0.0)
	for b in bodies:
		if b is Duelist and link.acts(b):
			b.attack_began.connect(func(_k: String, _w: float): b.safe_t = 0.0)
	_zone = CaptureZone.new()
	_zone.setup(self)
	add_child(_zone)


func my_team() -> int:
	return TeamNet.team_of(game.player.seat)


func contains(p: Vector3) -> bool:
	return p.y > -1.0 and p.y < HEIGHT and Vector2(p.x, p.z).length() < radius


func contested() -> bool:
	return inside[0] > 0 and inside[1] > 0


# ---------------- 규칙 ----------------

func _physics_process(delta: float) -> void:
	for b in bodies:
		if is_instance_valid(b):
			b.safe_t = maxf(b.safe_t - delta, 0.0)
	if not game.fighting or game.round_over or not link._live():
		return
	time += delta
	_count()
	_respawn()
	if link.team.is_host():
		_rule(delta)
		_send_t -= delta
		if _send_t <= 0.0:
			_send_t = SEND_EVERY
			_send()
	elif holder >= 0 and inside[1 - holder] == 0:
		score[holder] = minf(score[holder] + delta, need)
	_tell()


func _count() -> void:
	inside = [0, 0]
	for b in bodies:
		if is_instance_valid(b) and not b.dead and contains(b.global_position):
			inside[TeamNet.team_of(b.seat)] += 1


func _rule(delta: float) -> void:
	step(delta)
	var w := winner()
	if w >= 0:
		_send()
		link.end_round(w)


## 한 걸음 (방장). inside 를 보고 주인·시간을 바꾼다
func step(delta: float) -> void:
	var before := holder
	if not contested():
		var t := 0 if inside[0] > 0 else (1 if inside[1] > 0 else -1)
		var rate := delta / CAPTURE * (PAIR_SPEED if t >= 0 and inside[t] > 1 else 1.0)
		if t >= 0 and t != holder and (cap_team == t or cap <= 0.0):
			cap_team = t
			cap += rate
			if cap >= 1.0:
				holder = t
				cap = 0.0
				cap_team = -1
		elif cap > 0.0:
			# 비었거나 다른 팀이 들어왔다: 차지하던 것이 풀린다
			cap = maxf(cap - (rate * 2.0 if t >= 0 else delta / CAPTURE * FADE), 0.0)
			if cap <= 0.0:
				cap_team = -1
	if holder >= 0 and inside[1 - holder] == 0:
		score[holder] = minf(score[holder] + delta, need)
	if holder != before:
		_changed()


## 이긴 팀 (아직이면 -1)
func winner() -> int:
	for t in 2:
		if score[t] >= need:
			return t
	if time >= LIMIT and absf(score[0] - score[1]) > 0.05:
		return 0 if score[0] > score[1] else 1
	return -1


func _send() -> void:
	link._out({"t": "zone", "h": holder, "c": cap, "ct": cap_team, "s": score, "tm": time})


## 손님: 방장이 정한 자리 상태
func receive(m: Dictionary) -> void:
	var s = m.get("s")
	if not (s is Array) or s.size() != 2:
		return
	score = [clampf(float(s[0]), 0.0, need), clampf(float(s[1]), 0.0, need)]
	cap = clampf(float(m.get("c", 0.0)), 0.0, 1.0)
	cap_team = clampi(int(m.get("ct", -1)), -1, 1)
	time = maxf(float(m.get("tm", time)), 0.0)
	var h := clampi(int(m.get("h", -1)), -1, 1)
	if h != holder:
		holder = h
		_changed()


# ---------------- 알림 ----------------

func _changed() -> void:
	owner_changed.emit(holder)
	if holder < 0 or game == null or game.round_over:
		return
	var mine := holder == my_team()
	game.hud.show_big("자리를 차지했다!" if mine else "자리를 빼앗겼다!", UiStyle.ME.lightened(0.2) if mine else UiStyle.FOE.lightened(0.15), 0.6)
	Audio.play("special_ready" if mine else "floor_warn")
	_zone.burst()


## 이기기 직전 카운트: 10초에 한 번, 마지막 5초는 매초 똑딱
func _tell() -> void:
	if holder < 0:
		return
	var left := int(ceilf(need - score[holder]))
	if left > 10 or left <= 0 or left == _warned[holder]:
		return
	var first: bool = _warned[holder] == 0
	_warned[holder] = left
	if first:
		var mine := holder == my_team()
		game.hud.show_event("%d초만 더 지키면 이겨요!" % left if mine else "상대가 %d초 뒤 이겨요! 자리로!" % left,
				UiStyle.ME.lightened(0.2) if mine else Color(1.0, 0.6, 0.45))
	if first or left <= 5:
		Audio.ui("countdown")


# ---------------- 쓰러짐, 다시 나오기 ----------------

func _on_died(f: Fighter) -> void:
	if not link.left_seats.has(f.seat):
		_up_at[f.seat] = time + RESPAWN


## 다시 나올 때까지 남은 초 (서 있거나 돌아오지 않으면 -1)
func down_left(seat: int) -> float:
	var b := link.body_at(seat)
	if b == null or not b.dead or not _up_at.has(seat) or link.left_seats.has(seat):
		return -1.0
	return maxf(_up_at[seat] - time, 0.0)


func _respawn() -> void:
	for b in bodies:
		if not is_instance_valid(b) or not b.dead or not link.acts(b) or down_left(b.seat) != 0.0:
			continue
		_up_at.erase(b.seat)
		var at := spawn_for(b)
		var yaw := atan2(at.x, at.z)
		b.revive(at, yaw)
		b.safe_t = SAFE
		link.said_up(b, at, yaw)
		rise_fx(b)


## 다른 컴퓨터의 몸이 다시 나왔다
func net_up(b: NetDuelist, at: Vector3, yaw: float) -> void:
	_up_at.erase(b.seat)
	b.net_revive(at, yaw)
	rise_fx(b)


func rise_fx(b: Fighter) -> void:
	var col := UiStyle.ME if TeamNet.team_of(b.seat) == my_team() else UiStyle.FOE
	SkillFx.sigil(game, b.global_position + Vector3.UP * 0.06, col, 1.6, 0.9)
	SkillFx.ring(game, b.global_position + Vector3.UP * 0.1, col, 2.0, 0.45)
	if b == game.player:
		game.on_team_up()
		Audio.play("rewind_end")


## 다시 설 자리: 자기 진영에서 상대와 가장 먼 곳, 우리 편과는 겹치지 않게
func spawn_for(me: Node3D) -> Vector3:
	var f := me as Fighter
	var best := Vector3.ZERO
	var best_s := -INF
	for p in camp(arena, TeamNet.team_of(f.seat)):
		var s := 0.0
		var near := 30.0
		for b in bodies:
			if b == me or not is_instance_valid(b) or b.dead:
				continue
			var d: float = b.global_position.distance_to(p)
			if f.is_ally(b):
				s -= 40.0 if d < 1.6 else 0.0
			else:
				near = minf(near, d)
		for w in SkillWall.all(self):
			s -= 40.0 if w.gap(p) < 1.2 else 0.0   # 세워 둔 벽 속에서 나오지 않게
		s += near
		if s > best_s:
			best_s = s
			best = p
	return best


# ---------------- 진영 ----------------

const CAMP_DIST := 16.0         # 가운데에서 진영까지
const CAMP_SPOTS := 4

## 팀 진영의 설 자리들 (좋은 순서). 길목 점 가운데 넓고, 가운데까지 걸어갈 수 있고, 바람 발판이 없는 곳.
## 경기장 모양만 보고 정하니 모든 컴퓨터에서 같다.
static func camp(a: Arena, t: int) -> Array:
	var key := "camp%d" % t
	if a.has_meta(key):
		return a.get_meta(key)
	var dir := a.place(Vector3(0, 0, 1.0 if t == 0 else -1.0)).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var list := []
	for i in a.node_count():
		if a._node_area[i] != "ground":
			continue
		var p: Vector3 = a._node_pos[i]
		var along := p.dot(dir)
		var off := absf(p.dot(side))
		if along < 12.0 or along > 19.0 or off > 9.0:
			continue
		var pad_near := false
		for pd in a.pads:
			pad_near = pad_near or pd.global_position.distance_to(p) < 2.6
		if pad_near:
			continue
		list.append([absf(along - CAMP_DIST) + off * 0.8 + i * 0.0001, p])
	list.sort_custom(func(x, y): return x[0] < y[0])
	var out := []
	for it in list:
		if out.size() >= CAMP_SPOTS:
			break
		if a.find_path(it[1], Vector3.ZERO, false).is_empty():
			continue
		out.append(it[1] + Vector3.UP * 0.1)
	if out.is_empty():
		out = [dir * 8.0 + Vector3.UP * 0.1]
	a.set_meta(key, out)
	return out


# ---------------- AI ----------------

## AI 가 자리에서 서 있을 곳: 같은 팀 둘은 서로 반대편
func guard_point(d: Fighter) -> Vector3:
	var a := PI * 0.5 + PI * float(d.seat % 2) + PI * 0.25 * TeamNet.team_of(d.seat)
	return Vector3(cos(a), 0, sin(a)) * radius * 0.45


## 이 AI 가 지금 할 일: "" 싸운다, "go" 자리로 간다, "guard" 자리를 지키며 기다린다
func duty(d: Duelist) -> String:
	var foe: Fighter = d.target
	var up := foe != null and not foe.dead
	var dist := d.global_position.distance_to(foe.global_position) if foe != null else 99.0
	var level := foe != null and absf(foe.global_position.y - d.global_position.y) < 1.8
	if not contains(d.global_position):
		# 우리 편이 자리에 있으면 눈앞의 상대와 싸우고, 아무도 없으면 아주 가까울 때만 상대한다
		var near := 5.0 if inside[TeamNet.team_of(d.seat)] > 0 else 3.2
		return "" if up and level and dist < near else "go"
	if not up or (not contains(foe.global_position) and (dist > 5.0 or not level)):
		return "guard"
	return ""
