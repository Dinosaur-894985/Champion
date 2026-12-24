class_name TeamNet
extends Node
## 2대2 방 (Net 밑에 붙어 산다. 라운드마다 장면을 다시 불러와도 그대로).
##
##  자리 넷: 0·1 = 1팀, 2·3 = 2팀. 사람이 없는 자리는 경기를 시작할 때 AI 가 앉는다.
##  연결은 별 모양: 손님은 방장하고만 이어지고, 손님끼리의 소식은 방장이 확인하고 전해 준다.
##    - 메시지에는 보낸 자리(f)가 있고, 방장은 그 자리가 정말 보낸 사람 것인지 본다 (남인 척 못 하게)
##    - to 가 있으면 그 자리의 주인에게만, 없으면 모두에게 전한다
##    - AI 자리의 주인은 방장이다 (AI 는 방장 컴퓨터가 움직인다)
##  대기방: 자리 바꾸기는 방장이 정한다 (손님은 부탁한다). 바뀔 때마다 모두에게 새 자리표(roster)를 보낸다.
##  경기 도중 손님이 나가면: 그 라운드는 쓰러진 것으로 치고, 다음 라운드부터 AI 가 대신 앉는다.

signal message(m: Dictionary)
signal snapshot(s: Array)          # ["q", 자리, ...위치·상태]
signal boss_state(s: Array)        # ["b", 방장 시각, ...거상의 모습] (함께 하는 보스전, 손님만 받는다)
signal seat_left(seat: int)        # 경기 도중 이 자리 사람이 나갔다
signal ready_changed               # 누가 이번 라운드를 다 불러왔다 (방장)

const SEATS := 4
const HOST := 1                    # 방장의 연결 번호

var net: Net
var role := "host"
var my_build: CharacterBuild
## 자리마다 {} (빈자리) 또는 {peer, nick, build(사전), ai}
var seats: Array = [{}, {}, {}, {}]
var my_seat := 0
var in_match := false
var pings := [0.0, 0.0, 0.0, 0.0]  # 자리마다 방장까지의 왕복 시간 (밀리초)
var round_key := ""                # 지금 이 컴퓨터에 떠 있는 라운드 (TeamMatch 가 적는다)
var gone := {}                     # 나간 사람 자리 -> 방장이 어느 라운드에 있을 때 나갔나
var _ready_at := {}                # 연결 번호 -> 준비된 라운드 (TeamMatch.token)
var _ping_t := 0.0


func setup(n: Net, r: String, b: CharacterBuild) -> void:
	net = n
	role = r
	my_build = b.duplicate_build()
	if role == "host":
		seats[0] = _entry(HOST, PlayerProfile.display(), Net.build_to_dict(my_build))


static func _entry(peer: int, nick: String, build: Dictionary, ai := false) -> Dictionary:
	return {"peer": peer, "nick": nick, "build": build, "ai": ai}


# ---------------- 자리 ----------------

static func team_of(seat: int) -> int:
	return 0 if seat < 2 else 1


func is_host() -> bool:
	return role == "host"


func human(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and not seats[seat].is_empty() and not seats[seat].ai


func humans() -> int:
	var n := 0
	for i in SEATS:
		if human(i):
			n += 1
	return n


func guest_count() -> int:
	return humans() - 1 if is_host() else 0


func seat_of(peer: int) -> int:
	for i in SEATS:
		if human(i) and int(seats[i].peer) == peer:
			return i
	return -1


## 이 자리를 이 컴퓨터가 움직이나 (내 자리, 방장이면 AI 자리도)
func owns(seat: int) -> bool:
	if seat < 0 or seat >= SEATS or seats[seat].is_empty():
		return false
	if seats[seat].ai:
		return is_host()
	return seat == my_seat


## 화면에 보일 이름
func title(seat: int) -> String:
	var e: Dictionary = seats[seat]
	if e.is_empty():
		return ""
	var b := str((e.build as Dictionary).get("name", "")) if e.build is Dictionary else ""
	if e.ai:
		return "AI " + b
	return str(e.nick) if str(e.nick) != "" else b


## 두 자리 사이의 왕복 시간 (방장을 거친다)
func ping_between(a: int, b: int) -> float:
	return float(pings[a]) + float(pings[b])


# ---------------- 대기방 ----------------

## 다른 팀으로 옮긴다. 자리가 다 찼으면 방장만 마주 보는 자리와 맞바꿀 수 있다 (손님은 방장에게 부탁)
func change_team(seat: int) -> void:
	if in_match:
		return
	if not is_host():
		net.send({"t": "move"})
		return
	_move(seat, true)


## 대기방에서 내 캐릭터를 바꿨다
func change_build(b: CharacterBuild) -> void:
	var d := Net.build_to_dict(b)
	if in_match or d == Net.build_to_dict(my_build):
		return
	my_build = b.duplicate_build()
	if is_host():
		seats[my_seat].build = d
		_sync()
	else:
		net.send({"t": "build", "build": d})


func _move(seat: int, swap: bool) -> bool:
	if not human(seat):
		return false
	var base := 2 if team_of(seat) == 0 else 0
	var to := -1
	for i in [base, base + 1]:
		if seats[i].is_empty():
			to = i
			break
	if to < 0:
		if not swap:
			return false
		to = base + seat % 2
	var tmp: Dictionary = seats[to]
	seats[to] = seats[seat]
	seats[seat] = tmp
	_sync()
	return true


## 방장이 맵·판 수·난이도를 바꿨다 (화면에 보여 줄 글)
func set_info(info: Dictionary) -> void:
	net.settings.merge(info, true)
	_sync()


func _sync() -> void:
	my_seat = seat_of(HOST)
	_send_roster("roster")
	net.team_changed.emit()


func _send_roster(kind: String) -> void:
	send_all({"t": kind, "seats": seats, "set": net.settings, "code": net.room_code, "in": in_match, "n": net.match_no})


## 방장: 빈자리에 AI 를 앉히고 경기를 시작한다
func start_match(match_settings: Dictionary) -> void:
	if not is_host() or in_match:
		return
	net.settings = match_settings.duplicate()
	if not coop():
		_seat_ai()
	in_match = true
	if net.room:
		net.room.set_paused(true)
	_send_roster("start")
	_enter()


## 같은 팀으로 새 경기 (경기가 끝난 뒤 방장이)
func again(mix: int) -> void:
	if not is_host() or not in_match:
		return
	if int(net.settings.get("mix", 0)) != 0:
		net.settings.mix = mix
	_send_roster("start")
	_enter()


## 대기방으로 돌아간다 (방장이 정하면 모두 같이). AI 는 자리를 비운다
func to_lobby() -> void:
	if not is_host():
		return
	in_match = false
	for i in SEATS:
		if not seats[i].is_empty() and seats[i].ai:
			seats[i] = {}
	_send_roster("lobby")
	if net.room:
		net.room.set_paused(false)
	_leave_match()


func _enter() -> void:
	Net.online = true
	_ready_at.clear()
	net.begin_match()


func _leave_match() -> void:
	Net.online = false
	in_match = false
	net.team_changed.emit()
	Game.reopen_menu = "team_lobby"
	var g := get_tree().current_scene
	if g is Game:
		(g as Game).restart("")


## 함께 하는 보스전: 모두 한편이고 AI 가 앉지 않는다
func coop() -> bool:
	return str(net.settings.get("mode", "")) == "boss"


func _seat_ai() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var taken := []
	for e in seats:
		if not e.is_empty():
			taken.append(str(e.build.get("weapon", "")))
	for i in SEATS:
		if seats[i].is_empty():
			seats[i] = _ai_entry(rng, taken)


func _ai_entry(rng: RandomNumberGenerator, taken: Array) -> Dictionary:
	var b := CharacterBuild.random_build(rng)
	for _try in 6:
		if not taken.has(b.weapon):
			break
		b = CharacterBuild.random_build(rng)
	taken.append(b.weapon)
	b.name = Weapons.display_name(b.weapon)   # "AI 창" 처럼 무기로 부른다
	return _entry(HOST, "", Net.build_to_dict(b), true)


# ---------------- 사람이 들어오고 나감 ----------------

## 손님: 방장과 이어졌다. 나를 소개한다
func hello() -> void:
	net.status = "방에 들어가는 중"
	net.send({"t": "hello", "v": Net.PROTO, "team": 1, "build": Net.build_to_dict(my_build), "nick": PlayerProfile.display()})


func peer_in(id: int) -> void:
	if net.room:
		net.room.guest_ready(id)


func peer_out(id: int) -> void:
	_ready_at.erase(id)
	if net.room:
		net.room.guest_gone(id)
	var s := seat_of(id)
	if s < 0:
		return
	if in_match:
		# 다음 라운드부터 같은 캐릭터를 AI 가 잇는다
		var e: Dictionary = seats[s]
		# 라운드가 바뀌는 참이면 손님이 먼저 새 라운드에 가 있을 수 있다: 어느 라운드에서 나간 것인지 함께 알린다
		gone[s] = round_key
		send_all({"t": "left", "f": s, "k": round_key})
		seats[s] = {} if coop() else _entry(HOST, "", e.build, true)
		_send_roster("roster")
		seat_left.emit(s)
		ready_changed.emit()
	else:
		seats[s] = {}
		_sync()


func _guest_hello(id: int, m: Dictionary) -> void:
	if seat_of(id) >= 0:
		return
	var why := ""
	if int(m.get("v", 0)) != Net.PROTO:
		why = "게임 버전이 달라요. 모두 최신 버전으로 해 주세요"
	elif in_match:
		why = "이미 경기가 시작된 방이에요. 끝난 뒤에 다시 들어와 주세요"
	var b := Net.build_from_dict(m.get("build", {}))
	if why == "" and b == null:
		why = "캐릭터 정보가 잘못됐어요"
	# 사람이 적은 팀부터, 같으면 1팀부터 앉는다
	var order := [0, 1, 2, 3]
	var n := [0, 0]
	for i in SEATS:
		if human(i):
			n[team_of(i)] += 1
	if n[1] < n[0]:
		order = [2, 3, 0, 1]
	var seat := -1
	for i in order:
		if seats[i].is_empty():
			seat = i
			break
	if why == "" and seat < 0:
		why = "방이 꽉 찼어요"
	if why != "":
		send_to(id, {"t": "no", "why": why})
		return
	var nick := PlayerProfile.clean(str(m.get("nick", "")))
	seats[seat] = _entry(id, nick if PlayerProfile.check(nick) == "" else "", Net.build_to_dict(b))
	_sync()


# ---------------- 보내기 ----------------

## 경기 메시지를 보낸다. 방장이면 받을 사람에게 바로, 손님이면 방장에게 (방장이 전한다)
func send(m: Dictionary) -> void:
	if is_host():
		_route(m, HOST)
	else:
		net.send(m)


func send_fast(s: Array) -> void:
	if is_host():
		_spread(s, HOST)
	else:
		net.send_fast(s)


func send_all(m: Dictionary, except := 0) -> void:
	for id in net.mp.get_peers():
		if id != except and seat_of(id) >= 0:
			send_to(id, m)


func send_to(id: int, m: Dictionary) -> void:
	if id in net.mp.get_peers():
		net.mp.send_bytes(var_to_bytes(m), id, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 0)


func _spread(s: Array, except: int) -> void:
	var bytes := var_to_bytes(s)
	for id in net.mp.get_peers():
		if id != except and seat_of(id) >= 0:
			net.mp.send_bytes(bytes, id, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, 0)


## 방장: 메시지를 받을 곳으로 보낸다 (from: 보낸 사람 연결 번호). 내가 받을 것이면 내 경기로
func _route(m: Dictionary, from: int) -> void:
	if not m.has("to"):
		send_all(m, from)
		if from != HOST:
			message.emit(m)
		return
	var to := int(m.to)
	if to < 0 or to >= SEATS or seats[to].is_empty():
		return
	var id := int(seats[to].peer)
	if id == HOST:
		message.emit(m)
	elif id != from:
		send_to(id, m)


# ---------------- 받기 ----------------

func receive(id: int, v) -> void:
	if v is Array:
		if in_match and not is_host() and v.size() > 2 and v[0] is String and v[0] == "b":
			boss_state.emit(v)
			return
		if in_match and v.size() >= 16 and v[0] is String and v[0] == "q" and v[1] is int:
			var s: int = v[1]
			if s < 0 or s >= SEATS or owns(s):
				return
			if is_host():
				if seat_of(id) != s:
					return
				_spread(v, id)
			snapshot.emit(v)
		return
	if not (v is Dictionary) or not (v.get("t") is String):
		return
	if is_host():
		_host_receive(id, v)
	else:
		_guest_receive(v)


func _host_receive(id: int, m: Dictionary) -> void:
	match str(m.t):
		"hello":
			_guest_hello(id, m)
		"ping":
			send_to(id, {"t": "pong", "c": m.get("c", 0)})
		"pong":
			var s := seat_of(id)
			if s >= 0:
				var rtt := maxf(float(Time.get_ticks_msec() - int(m.get("c", 0))), 0.0)
				pings[s] = rtt if pings[s] <= 0.0 else lerpf(pings[s], rtt, 0.25)
		"bye":
			if id in net.mp.get_peers():
				net.mp.multiplayer_peer.disconnect_peer(id)
		"move":
			var s := seat_of(id)
			if s >= 0 and not in_match and not _move(s, false):
				send_to(id, {"t": "note", "text": "상대 팀이 꽉 찼어요. 방장이 자리를 바꿔 줄 수 있어요"})
		"build":
			var s := seat_of(id)
			var b := Net.build_from_dict(m.get("build", {}))
			if s >= 0 and b != null and not in_match:
				seats[s].build = Net.build_to_dict(b)
				_sync()
		"ready":
			_ready_at[id] = str(m.get("k", ""))
			ready_changed.emit()
		"start", "roster", "lobby", "left", "note", "no", "go", "round", "zone", "bev":
			pass   # 방장만 보낼 수 있는 것들
		_:
			var f = m.get("f")
			if in_match and f is int and f >= 0 and seat_of(id) == f:
				_route(m, id)


func _guest_receive(m: Dictionary) -> void:
	match str(m.t):
		"roster", "start", "lobby":
			if not _take_roster(m):
				net._lost("방 정보를 읽지 못했어요")
				return
			match str(m.t):
				"start":
					in_match = true
					net.match_no = int(m.get("n", 0))   # 늦게 들어온 사람도 몇 번째 경기인지 똑같이 세게
					_enter()
				"lobby":
					_leave_match()
				_:
					in_match = m.get("in") == true
					net.status = ""
					net.team_changed.emit()
		"note":
			net.status = str(m.get("text", "")).left(80)
			net.team_changed.emit()
		"no":
			net._lost(str(m.get("why", "")).left(80))
		"left":
			if m.get("f") is int and human(m.f):
				gone[int(m.f)] = str(m.get("k", round_key)).left(24)
				seat_left.emit(int(m.f))
		"pings":
			var p = m.get("p")
			if p is Array and p.size() == SEATS:
				for i in SEATS:
					pings[i] = clampf(float(p[i]), 0.0, 5000.0) if (p[i] is float or p[i] is int) else 0.0
		_:
			if in_match:
				message.emit(m)


## 받은 자리표를 확인해서 쓴다 (캐릭터는 규칙에 맞는 것만)
func _take_roster(m: Dictionary) -> bool:
	var list = m.get("seats")
	if not (list is Array) or list.size() != SEATS:
		return false
	var out := []
	var mine := -1
	for i in SEATS:
		var e = list[i]
		if not (e is Dictionary):
			return false
		if e.is_empty():
			out.append({})
			continue
		var b := Net.build_from_dict(e.get("build", {}))
		if b == null:
			return false
		var nick := PlayerProfile.clean(str(e.get("nick", "")))
		out.append(_entry(int(e.get("peer", 0)), nick if PlayerProfile.check(nick) == "" else "", Net.build_to_dict(b), e.get("ai") == true))
		if not out[i].ai and int(out[i].peer) == net.mp.get_unique_id():
			mine = i
	if mine < 0:
		return false
	seats = out
	my_seat = mine
	if m.get("set") is Dictionary:
		net.settings = m.set
	net.room_code = str(m.get("code", "")).left(NetRoom.CODE_LEN)
	return true


# ---------------- 준비, 핑 ----------------

func mark_ready(token: String) -> void:
	if is_host():
		_ready_at[HOST] = token
		ready_changed.emit()
	else:
		net.send({"t": "ready", "k": token})


## 사람이 모두 이 라운드를 불러왔나 (방장)
func all_ready(token: String) -> bool:
	for i in SEATS:
		if human(i) and str(_ready_at.get(int(seats[i].peer), "")) != token:
			return false
	return true


func _process(delta: float) -> void:
	if not is_host():
		return
	_ping_t -= delta
	if _ping_t > 0.0:
		return
	_ping_t = Net.PING_EVERY
	for id in net.mp.get_peers():
		send_to(id, {"t": "ping", "c": Time.get_ticks_msec()})
	pings[my_seat] = 0.0
	var worst := 0.0
	for i in SEATS:
		if not human(i):
			pings[i] = 0.0
		worst = maxf(worst, pings[i])
	net.ping_ms = worst
	send_all({"t": "pings", "p": pings})
