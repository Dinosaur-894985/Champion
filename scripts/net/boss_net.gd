class_name BossNet
extends Node
## 함께 하는 보스전에서 거상을 모두의 화면에 똑같이 보이게 한다.
##
##  - 거상은 방장 컴퓨터에서만 생각하고 움직인다. 방장은 초당 30번 거상의 모습(자리, 자세, 하는 일)을 보내고,
##    그 사이에 한 일(내리치기, 조각 던지기, 기물 부수기 ...)은 하나씩 따로 보낸다.
##  - 손님은 둘 다 '방장이 보낸 시각' 순서대로 조금 늦게 되돌려 그린다. 그래서 주먹이 땅에 닿는 순간과
##    다치는 순간이 손님 화면에서도 꼭 맞는다.
##  - 내가 맞았는지는 내 컴퓨터가 내 화면을 보고 정한다. 내가 거상을 때린 것은 방장에게 보내고, 거상의 체력은 방장이 정한다.

signal pickup(kind: String, spot: String)

const EVERY := 4                 # 물리 프레임(초당 120번) 네 번에 한 번 = 초당 30번
const BUFFER := 38.0             # 모습 한 장 간격보다 조금 더 늦게 그린다 (밀리초)
const MAX_HIT := 2500            # 손님이 한 번에 줄 수 있는 가장 큰 피해

var boss: Colossus
var link: BossMatch
var host := false
var _tick := 0
var _clock := NetInterp.new()
var _at := -INF                  # 지금 그리고 있는 때 (방장 시계)
var _states := []                # [[방장 시각, net_state], ...]
var _todo := []                  # 아직 옮기지 않은 일 [[방장 시각, 이름, 값들], ...]
var _slows := {}                 # 자리 -> 그 사람이 건 시간 감속
var _told_slow := 1.0


func setup(b: Colossus, l: BossMatch, is_host: bool) -> void:
	boss = b
	link = l
	host = is_host
	boss.net = self
	boss.puppet = not is_host


# ---------------- 방장 ----------------

func tell(what: String, args: Array) -> void:
	link._out({"t": "bev", "n": Net.now_ms(), "k": what, "a": args})


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(boss) or boss.dead or not link._live():
		return
	if not host:
		_tell_slow()
		return
	_tick += 1
	if _tick % EVERY == 0:
		link.team.send_fast(["b", Net.now_ms()] + boss.net_state())


## 손님들이 봉인에 건 시간 감속 가운데 가장 센 것
func slow() -> float:
	var v := 1.0
	for s in _slows.values():
		v = minf(v, s)
	return v


## 손님이 보낸 것 (방장)
func from_guest(m: Dictionary, seat: int) -> void:
	match str(m.get("k", "")):
		"hit":
			boss.net_hit(str(m.get("s", "")), clampi(int(m.get("d", 0)), 0, MAX_HIT), bool(m.get("h", false)))
		"poise":
			boss.add_poise(clampf(float(m.get("v", 0.0)), 0.0, 60.0))
		"slow":
			_slows[seat] = clampf(float(m.get("m", 1.0)), 0.2, 1.0)


func forget(seat: int) -> void:
	_slows.erase(seat)


# ---------------- 손님 ----------------

func send_hit(seal: String, amount: int, heavy: bool) -> void:
	link.to_host({"k": "hit", "s": seal, "d": amount, "h": heavy})


func send_poise(v: float) -> void:
	link.to_host({"k": "poise", "v": v})


func _tell_slow() -> void:
	var v := 1.0
	for s in boss.seals.values():
		if s.open:
			v = minf(v, s.skills.time_mult())
	if not is_equal_approx(v, _told_slow):
		_told_slow = v
		link.to_host({"k": "slow", "m": v})


func got_event(m: Dictionary) -> void:
	if m.get("a") is Array:
		_todo.append([float(m.get("n", 0.0)), str(m.get("k", "")), m.a])


func got_state(s: Array) -> void:
	if s.size() != 16 or not (s[14] is PackedInt32Array) or s[14].size() != boss.seals.size() \
			or not (s[15] is PackedFloat32Array) or s[15].size() != Colossus.POSE_KEYS.size() * 3:
		return
	var sent := float(s[1])
	_clock.push(sent, Net.now_ms(), Vector3.ZERO, Vector3.ZERO, 0.0)
	if _states.is_empty() or sent > float(_states[-1][0]):
		_states.append([sent, s.slice(2)])


## 거상을 지금 그릴 때까지 옮긴다: 그때까지의 일을 하고, 앞뒤 두 모습 사이를 잇는다
func advance() -> void:
	if _states.is_empty():
		return
	_at = maxf(_at, _clock.clock(Net.now_ms()) - BUFFER)
	while _states.size() > 2 and float(_states[1][0]) <= _at:
		_states.pop_front()
	while not _todo.is_empty() and float(_todo[0][0]) <= _at:
		var e: Array = _todo.pop_front()
		boss.play_net(e[1], e[2])
		if boss.dead:
			return
	var a: Array = _states[0]
	var b: Array = _states[mini(1, _states.size() - 1)]
	var k := clampf((_at - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001), 0.0, 1.0)
	boss._take_net(a[1] if k < 1.0 else b[1], b[1], k)
