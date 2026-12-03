class_name NetSim
extends RefCounted
## 느린 인터넷 흉내 (점검용). 메시지를 바로 넘기지 않고 잠깐 붙잡아 두었다가 늦게 넘긴다.
##
##   lag    : 더해지는 왕복 시간 (밀리초). 보내는 쪽 절반 + 받는 쪽 절반으로 나눠 늦춘다.
##            그래서 창 하나에만 켜도 핑이 그만큼 늘어난다.
##   jitter : 들쭉날쭉한 정도 (밀리초). 메시지마다 0 ~ jitter 만큼 더 늦는다.
##   loss   : 잃어버리는 비율 (0~0.5). 빠른 메시지(위치)는 그냥 사라지고,
##            믿을 수 있는 메시지(공격·결과)는 다시 보내느라 늦게 도착한다 (진짜 인터넷처럼).
##
## 켜는 법: 컴퓨터 판 실행 인자 `-- lag=150 jitter=40 loss=0.05`, 웹 판은 주소 뒤에 `?lag=150&jitter=40&loss=5`
## (loss 는 5 처럼 백분율로 써도 된다).

var lag_ms := 0.0
var jitter_ms := 0.0
var loss := 0.0

var _rng := RandomNumberGenerator.new()
## 붙잡아 둔 것: {at, data, reliable, seq}
var _queue := []
var _last_reliable_at := {"in": 0.0, "out": 0.0}   # 믿을 수 있는 메시지는 순서가 바뀌면 안 된다
var _seq := {"in": 0, "out": 0}
var _last_fast_seq := {"in": -1, "out": -1}         # 빠른 메시지: 더 새 것이 먼저 나갔으면 옛것은 버린다


func _init(lag := 0.0, jitter := 0.0, lose := 0.0, seed_value := 0) -> void:
	lag_ms = maxf(lag, 0.0)
	jitter_ms = maxf(jitter, 0.0)
	loss = clampf(lose, 0.0, 0.5)
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


func active() -> bool:
	return lag_ms > 0.0 or jitter_ms > 0.0 or loss > 0.0


func describe() -> String:
	var parts := []
	if lag_ms > 0.0:
		parts.append("+%dms" % int(lag_ms))
	if jitter_ms > 0.0:
		parts.append("흔들림 %dms" % int(jitter_ms))
	if loss > 0.0:
		parts.append("손실 %d%%" % int(round(loss * 100.0)))
	return " ".join(parts)


## 메시지 하나를 붙잡는다. way: "in"(받은 것) / "out"(보낼 것). now: 밀리초.
func hold(way: String, data, reliable: bool, now: float) -> void:
	var at := now + lag_ms * 0.5 + _rng.randf() * jitter_ms * 0.5
	if _rng.randf() < loss:
		if not reliable:
			_seq[way] += 1
			return   # 빠른 메시지는 그냥 사라진다
		at += lag_ms + 40.0 + _rng.randf() * jitter_ms   # 다시 보내느라 한 번 더 오간다
	if reliable:
		at = maxf(at, _last_reliable_at[way])
		_last_reliable_at[way] = at
	_queue.append({"at": at, "data": data, "reliable": reliable, "way": way, "seq": _seq[way]})
	_seq[way] += 1


## 때가 된 것을 꺼낸다 (붙잡은 순서대로). [{data, reliable, way}]
func due(now: float) -> Array:
	var out := []
	var keep := []
	for e in _queue:
		if e.at > now:
			keep.append(e)
			continue
		if not e.reliable:
			if e.seq < _last_fast_seq[e.way]:
				continue   # 더 새 위치가 이미 나갔다
			_last_fast_seq[e.way] = e.seq
		out.append(e)
	_queue = keep
	return out


func clear() -> void:
	_queue.clear()


## 실행 인자나 웹 주소에서 설정을 읽는다. 아무것도 없으면 null.
static func from_launch() -> NetSim:
	var kv := {}
	for a in OS.get_cmdline_user_args():
		var i := a.find("=")
		if i > 0:
			kv[a.substr(0, i)] = a.substr(i + 1)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		if q is String:
			for part in (q as String).trim_prefix("?").split("&", false):
				var i := part.find("=")
				if i > 0:
					kv[part.substr(0, i)] = part.substr(i + 1)
	if not (kv.has("lag") or kv.has("jitter") or kv.has("loss")):
		return null
	var l := float(kv.get("loss", "0"))
	if l > 1.0:
		l /= 100.0   # 5 → 5%
	var s := NetSim.new(clampf(float(kv.get("lag", "0")), 0.0, 1000.0), clampf(float(kv.get("jitter", "0")), 0.0, 500.0), l)
	return s if s.active() else null
