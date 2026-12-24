class_name NetInterp
extends RefCounted
## 상대 몸을 부드럽게 그리는 계산 (지연 보정).
##
## 상대 컴퓨터는 초당 60번 "지금 여기 있다"를 보내지만 인터넷에서는 메시지가 들쭉날쭉 도착하고 가끔 사라진다.
## 받은 것을 바로 그리면 상대가 뚝뚝 끊겨 움직인다. 그래서
##  1) 받은 위치를 보낸 시각과 함께 잠깐 모아 두고 (_buf)
##  2) 아주 조금(흔들림만큼, 보통 0.01~0.06초) 지난 시각의 자리를 앞뒤 두 위치 사이로 이어 그린다.
##     도착이 늦어 앞 위치가 없으면 마지막 속도로 잠깐(0.15초까지) 앞질러 그린다.
##  3) 기다리는 시간은 인터넷이 고를 때는 짧게, 들쭉날쭉하면 길게 저절로 맞춘다.
##
## 시계: 두 컴퓨터의 시계는 다르다. "받은 시각 - 보낸 시각"의 가장 작은 값(가장 빨리 온 메시지)을
## 기준으로 삼으면 시계 차이와 기본 지연이 함께 빠진다. 기준은 천천히 다시 맞춘다 (시계가 조금씩 어긋나도 되게).

const MIN_DELAY := 8.0          # 밀리초. 고른 인터넷에서도 이만큼은 기다린다 (메시지 사이 간격 절반)
const MAX_DELAY := 110.0        # 이보다 오래 기다리면 상대가 너무 늦게 보인다
const EXTRAPOLATE_MAX := 150.0  # 메시지가 끊기면 이만큼까지만 앞질러 그린다
const KEEP := 1000.0            # 이만큼 지난 것은 버린다
const DRIFT := 0.02             # 기준을 1밀리초에 이만큼씩 늦춰 다시 찾는다 (초당 20ms)

var _buf := []                  # [{t, pos, vel, yaw}] 보낸 시각 순서
var _base := INF                # 받은 시각 - 보낸 시각 의 가장 작은 값
var _base_at := 0.0
var _jit := 0.0                 # 들쭉날쭉한 정도 (밀리초, 높은 값 쪽으로 기억)
var delay_ms := MIN_DELAY       # 지금 기다리는 시간
var last_recv := -1.0           # 마지막으로 받은 때 (내 시계)


func has_data() -> bool:
	return not _buf.is_empty()


## 받은 위치 하나. sent: 상대 시계로 보낸 시각(밀리초), now: 내 시계로 받은 시각(밀리초)
func push(sent: float, now: float, pos: Vector3, vel: Vector3, yaw: float) -> void:
	last_recv = now
	var d := now - sent
	if _base == INF:
		_base = d
	else:
		_base += (now - _base_at) * DRIFT
		_base = minf(_base, d)
	_base_at = now
	var j := maxf(d - _base, 0.0)
	# 늦게 온 것은 빨리 기억하고, 잠잠해지면 천천히 잊는다
	_jit = lerpf(_jit, j, 0.35 if j > _jit else 0.01)
	delay_ms = clampf(_jit * 1.2 + MIN_DELAY, MIN_DELAY, MAX_DELAY)
	if not _buf.is_empty() and sent <= float(_buf[-1].t):
		# 순서가 바뀌어 왔다: 제자리에 끼운다 (같은 것은 버린다)
		for i in range(_buf.size() - 1, -1, -1):
			if is_equal_approx(float(_buf[i].t), sent):
				return
			if float(_buf[i].t) < sent:
				_buf.insert(i + 1, {"t": sent, "pos": pos, "vel": vel, "yaw": yaw})
				return
		_buf.insert(0, {"t": sent, "pos": pos, "vel": vel, "yaw": yaw})
		return
	_buf.append({"t": sent, "pos": pos, "vel": vel, "yaw": yaw})
	while _buf.size() > 2 and float(_buf[1].t) < sent - KEEP:
		_buf.pop_front()


## 지금 그릴 때 (상대 시계)
func clock(now: float) -> float:
	return now - _base - delay_ms


## 지금 그릴 자리. {pos, vel, yaw}
func sample(now: float) -> Dictionary:
	if _buf.is_empty():
		return {}
	var t := clock(now)   # 상대 시계로 몇 시의 모습을 그리나
	var first: Dictionary = _buf[0]
	if t <= float(first.t):
		return {"pos": first.pos, "vel": first.vel, "yaw": first.yaw}
	var last: Dictionary = _buf[-1]
	if t >= float(last.t):
		var ahead := minf(t - float(last.t), EXTRAPOLATE_MAX) * 0.001
		return {"pos": last.pos + last.vel * ahead, "vel": last.vel, "yaw": last.yaw}
	for i in range(_buf.size() - 1, 0, -1):
		var a: Dictionary = _buf[i - 1]
		if float(a.t) <= t:
			var b: Dictionary = _buf[i]
			var k := (t - float(a.t)) / maxf(float(b.t) - float(a.t), 0.001)
			return {"pos": (a.pos as Vector3).lerp(b.pos, k), "vel": (a.vel as Vector3).lerp(b.vel, k),
				"yaw": lerp_angle(float(a.yaw), float(b.yaw), k)}
	return {"pos": first.pos, "vel": first.vel, "yaw": first.yaw}


## 내 화면의 상대 모습이 상대 실제 모습보다 얼마나 늦나 (밀리초, 한쪽 길 지연은 빼고)
func view_delay() -> float:
	return delay_ms
