class_name NetRoom
extends Node
## 방 코드로 친구와 이어 주기 (인터넷).
##
## 1) 두 컴퓨터가 "소개 서버"(PeerJS 공개 서버, 계정 필요 없음)에 웹소켓으로 붙는다.
##    방장은 방 코드로 된 이름(champion1-ABCDE)으로, 들어오는 쪽은 아무 이름으로.
## 2) 들어오는 쪽이 코드로 방장에게 "들어갈게"를 보내면, 둘이 소개 서버를 통해
##    연결 정보(SDP, ICE 후보)를 주고받는다.
## 3) 직접 연결(WebRTC)은 만들자마자 Net 에 넘기고, 이어지면 Net 이 finish 를 불러 소개 서버와 끊는다.
##    그 뒤의 대결 메시지는 서버를 거치지 않는다 (빠르다).
##
## 웹 버전은 브라우저의 WebRTC 를, Windows 버전은 webrtc-native 부품(webrtc/ 폴더, CI 가 받아 넣는다)을 쓴다.
## 소개 서버 주소는 server_url 로 바꿀 수 있다 (점검은 tests/signal_server.gd 를 쓴다).
##
## 빠른 대전 (quick): 서버 없이 모르는 사람끼리 만나게 한다.
##   - 등급(Rank.band)마다 "자리" 이름이 SLOTS 개 있다 (champion1-q2-b1-s0 처럼).
##     찾기 시작하면 내 등급의 비어 있는 첫 자리를 차지하고 기다린다 (소개 서버는 같은 이름을 둘에게 주지 않는다).
##   - 기다리면서 나보다 "앞자리"(낮은 등급, 같은 등급의 앞 번호)에 있는 사람에게 "같이 하자"를 보낸다.
##     앞자리 사람이 답하면(연결 정보) 그 사람이 방장, 나는 들어가는 쪽이 된다. 서로 동시에 묻는 일이 없어 꼬이지 않는다.
##   - 처음엔 같은 등급끼리만, WIDEN_NEAR 초 뒤엔 바로 아래 등급까지, WIDEN_ALL 초 뒤엔 모두와 (사람이 적을 때도 만난다).
##   - 직접 연결이 안 되는 상대는 잠시 피하고 계속 찾는다.

signal status(text: String)
## 직접 연결을 만들기 시작했다: Net 이 바로 받아 게임 연결로 쓴다 (이어지면 Net 이 finish 를 부른다)
signal peer_created(peer: WebRTCMultiplayerPeer)
signal failed(reason: String)

## 우리 전용 소개 서버 (server/signal, Render 무료). 비어 있으면 공개 PeerJS 서버를 쓴다.
## Render 무료 서버는 15분 동안 아무도 안 쓰면 잠들고, 깨는 데 1분쯤 걸린다 → wake() 로 미리 깨운다.
const OWN_SERVER := "wss://bound-duelist-signal.onrender.com/peerjs"
const PUBLIC_SERVER := "wss://0.peerjs.com:443/peerjs"
const DEFAULT_SERVER := PUBLIC_SERVER if OWN_SERVER == "" else OWN_SERVER
const WAKE_HINT := 4.0            # 소개 서버가 이만큼 답이 없으면 "깨우는 중"이라고 알린다
const OPEN_TIMEOUT := 80.0        # 소개 서버가 이만큼 답이 없으면 포기
const KEY := "peerjs"
const ID_PREFIX := "champion1-"
const CODE_CHARS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"   # 헷갈리는 I, L, O, 0, 1 은 뺐다
const CODE_LEN := 5
const ICE_SERVERS := [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]}]
const HEARTBEAT := 5.0
const CONNECT_TIMEOUT := 25.0     # 서로 찾은 뒤 직접 연결이 이만큼 안 되면 포기

static var server_url := DEFAULT_SERVER

var role := ""                    # "host" / "guest"
var code := ""
var _my_id := ""
var _remote := ""                 # 상대의 소개 서버 이름
var _ws := WebSocketPeer.new()
var _ws_open := false
var _open_t := 0.0                # 소개 서버에 붙기 시작한 뒤 지난 시간 (OPEN 받기 전)
var _wait_total := 0.0            # 처음 붙을 때 다시 시도한 것까지 합친 시간 (OPEN_TIMEOUT 과 견준다)
var _retry_t := -1.0              # 처음 붙다가 끊겼다: 이만큼 뒤 다시 붙는다
const RETRY_EVERY := 2.0
var _rtc: WebRTCMultiplayerPeer
var _conn: WebRTCPeerConnection
var _hb := 0.0
var _since_meet := -1.0           # 상대를 찾은 뒤 지난 시간
var _done := false
var _retries := 0
var _wait_t := 0.0                # 들어가기: 방장 답을 기다린 시간
const FIND_TIMEOUT := 15.0

# 빠른 대전
const SLOTS := 3                  # 등급마다 자리 수 (다 차면 이름 없는 자리에서 기다린다)
const PROBE_EVERY := 2.5          # 앞자리에 "같이 하자"를 보내는 간격
const WIDEN_NEAR := 6.0           # 이만큼 기다리면 바로 아래 등급까지
const WIDEN_ALL := 15.0           # 이만큼 기다리면 모든 등급과
const RECLAIM := 12.0             # 뒷자리에서 이만큼 기다렸으면 앞자리를 다시 차지해 본다
const QUICK_CONNECT_TIMEOUT := 15.0
const AVOID_SECONDS := 60.0       # 직접 연결이 안 된 상대는 이만큼 피한다

var mode := "room"                # "room" 방 코드 / "quick" 빠른 대전
var band := 0                     # 빠른 대전: 내 등급
var search_time := 0.0            # 빠른 대전: 찾기 시작한 뒤 지난 시간 (화면에 보여 준다)
var _slot := 0                    # 빠른 대전: 차지한 자리 번호 (SLOTS 이면 이름 없는 자리)
var _slot_t := 0.0                # 지금 자리에서 기다린 시간
var _probe_t := 0.0
var _probing := {}                # 이번에 "같이 하자"를 보낸 자리 이름
var _closed_tries := 0           # 자리 이름을 받지 못하고 닫힌 횟수 (계속되면 인터넷 문제)
var _avoid := {}                  # 피할 상대 이름 -> 피하기 끝나는 search_time

# 2대2 방: 방장 하나에 손님 셋까지. 방장이 모두와 직접 잇고, 손님끼리의 소식은 방장이 전해 준다 (TeamNet)
const TEAM_GUESTS := 3
const REOPEN_EVERY := 4.0         # 기다리던 중 소개 서버와 끊기면 이만큼 뒤에 같은 코드로 다시 연다
var team := false                 # 방장: 2대2 방을 연다 / 손님: 들어가 보니 2대2 방이다
var _guests := {}                 # 소개 서버 이름 -> {num, conn, t(잇기 시작한 뒤 지난 시간), done}
var _opened := false              # 한 번은 방이 열렸다 (그 뒤로 끊기면 조용히 다시 연다)
var _reopen_t := -1.0
var _paused := false              # 경기 중에는 방을 닫아 둔다

## 빠른 대전: 연결하다 실패해 다시 찾는다 (Net 은 만들어 둔 연결을 버린다)
signal peer_dropped


## 이 실행본에서 인터넷 대결을 할 수 있나 (Windows 는 webrtc 부품이 있어야 한다)
static func supported() -> bool:
	if OS.has_feature("web"):
		return true
	var c := WebRTCPeerConnection.new()
	return c.initialize({}) == OK


## 방 만들기: 새 방 코드를 정하고 기다린다
func host() -> void:
	role = "host"
	code = _random(CODE_LEN)
	_my_id = ID_PREFIX + code
	if team:
		_rtc = WebRTCMultiplayerPeer.new()
		if not supported() or _rtc.create_server() != OK:
			_fail.call_deferred("이 버전에는 온라인 연결 부품이 없어요")
			return
		peer_created.emit(_rtc)
	_open_ws()
	status.emit("방 만드는 중")


# ---------------- 2대2 방 (방장) ----------------

## 손님이 들어오고 싶어 한다: 빈 번호(2~4)를 주고 직접 연결을 시작한다
func _team_join(src: String, payload: Dictionary) -> void:
	if int(payload.get("v", 0)) != Net.PROTO:
		_send_to(src, "OFFER", {"k": "version"})
		return
	if _guests.has(src):
		return
	var used := []
	for g in _guests.values():
		used.append(int(g.num))
	var num := 2
	while num in used:
		num += 1
	if num > TEAM_GUESTS + 1:
		_send_to(src, "OFFER", {"k": "full"})
		return
	var conn := WebRTCPeerConnection.new()
	if conn.initialize({"iceServers": ICE_SERVERS}) != OK or _rtc.add_peer(conn, num) != OK:
		_send_to(src, "OFFER", {"k": "failed"})
		return
	_guests[src] = {"num": num, "conn": conn, "t": 0.0, "done": false}
	conn.session_description_created.connect(func(type: String, sdp: String):
		if not _guests.has(src):
			return
		(_guests[src].conn as WebRTCPeerConnection).set_local_description(type, sdp)
		_send_to(src, "OFFER", {"k": "sdp", "sdp": sdp, "n": num, "team": 1}))
	conn.ice_candidate_created.connect(func(mid: String, index: int, name: String):
		if name != "":
			_send_to(src, "CANDIDATE", {"mid": mid, "index": index, "name": name}))
	conn.create_offer()
	status.emit("친구가 들어오는 중")


## 이 번호 손님과 직접 이어졌다 (TeamNet 이 부른다)
func guest_ready(num: int) -> void:
	for g in _guests.values():
		if int(g.num) == num:
			g.done = true
	_team_status()


## 이 번호 손님이 나갔다: 번호를 비운다
func guest_gone(num: int) -> void:
	for src in _guests.keys():
		if int(_guests[src].num) == num:
			_guests.erase(src)
	if _rtc and _rtc.has_peer(num):
		_rtc.remove_peer(num)
	_team_status()


func _team_status() -> void:
	if not _paused and _ws_open:
		status.emit("친구를 기다리는 중")


func _team_tick(delta: float) -> void:
	for src in _guests.keys():
		var g: Dictionary = _guests[src]
		if g.done:
			continue
		g.t += delta
		if g.t > CONNECT_TIMEOUT:
			_send_to(src, "OFFER", {"k": "failed"})
			guest_gone(int(g.num))
			status.emit("한 친구와 직접 연결이 안 됐어요. 그 친구가 다른 인터넷(예: 휴대폰 핫스팟)으로 해 보면 될 수 있어요")


## 경기 중에는 방을 닫고(소개 서버를 놓고), 대기방으로 돌아오면 같은 코드로 다시 연다
func set_paused(on: bool) -> void:
	if on == _paused:
		return
	_paused = on
	if on:
		_ws.close()
		_ws_open = false
		for src in _guests.keys():
			if not _guests[src].done:
				guest_gone(int(_guests[src].num))
	else:
		_reopen_t = -1.0
		_open_ws()


## 이미 열었던 2대2 방의 소개 서버 연결이 끊겼다: 들어와 있는 친구들은 그대로 두고 다시 연다
func _reopen_later(delta: float) -> void:
	if _reopen_t < 0.0:
		_ws_open = false
		_reopen_t = REOPEN_EVERY
		status.emit("방을 다시 여는 중 (들어와 있는 친구는 괜찮아요)")
	_reopen_t -= delta
	if _reopen_t <= 0.0:
		_reopen_t = -1.0
		_open_ws()


## 방 들어가기
func join(room_code: String) -> void:
	role = "guest"
	code = clean_code(room_code)
	_my_id = ID_PREFIX + "g" + _random(10).to_lower()
	_open_ws()
	status.emit("방 찾는 중")


## 빠른 대전 찾기 시작 (my_band: Rank.band)
func quick(my_band: int) -> void:
	mode = "quick"
	role = "host"
	band = clampi(my_band, 0, Rank.BANDS.size() - 1)
	_slot = 0
	search_time = 0.0
	_claim()
	status.emit("상대를 찾는 중")


static func slot_id(b: int, i: int) -> String:
	return ID_PREFIX + "q%d-b%d-s%d" % [Net.PROTO, b, i]


## 자리를 차지한다 (이미 누가 있으면 ID-TAKEN 이 와서 다음 자리로)
func _claim() -> void:
	_ws.close()
	_slot_t = 0.0
	_probe_t = 0.4
	_probing.clear()
	if _slot < SLOTS:
		_my_id = slot_id(band, _slot)
	else:
		_my_id = ID_PREFIX + "q%d-x%s" % [Net.PROTO, _random(10).to_lower()]
	_open_ws()


## 내가 "같이 하자"를 보낼 앞자리들 (기다린 시간만큼 넓어진다)
func quick_targets() -> Array:
	var out := []
	var low := band
	if search_time >= WIDEN_ALL:
		low = 0
	elif search_time >= WIDEN_NEAR:
		low = maxi(band - 1, 0)
	for b in range(band, low - 1, -1):
		for i in SLOTS:
			if b < band or i < _slot:
				out.append(slot_id(b, i))
	return out


func _quick_tick(delta: float) -> void:
	search_time += delta
	if not _ws_open or _remote != "":
		return
	_slot_t += delta
	if _slot > 0 and _slot_t > RECLAIM:
		_slot = 0   # 앞자리가 비었을 수 있다: 처음부터 다시 차지해 본다
		_claim()
		return
	_probe_t -= delta
	if _probe_t <= 0.0:
		_probe_t = PROBE_EVERY
		_probing.clear()
		for id in quick_targets():
			if float(_avoid.get(id, -1.0)) > search_time:
				continue
			_probing[id] = true
			_send_to(id, "OFFER", {"k": "join", "v": Net.PROTO, "q": 1})


static func clean_code(s: String) -> String:
	var out := ""
	for ch in s.to_upper():
		if ch in CODE_CHARS:
			out += ch
	return out.left(CODE_LEN)


func _random(n: int) -> String:
	var s := ""
	for i in n:
		s += CODE_CHARS[randi() % CODE_CHARS.length()]
	return s


func _open_ws(retry := false) -> void:
	_ws = WebSocketPeer.new()
	_ws_open = false
	_open_t = 0.0
	if not retry:
		_wait_total = 0.0
		_retry_t = -1.0
	var url := "%s?key=%s&id=%s&token=%s" % [server_url, KEY, _my_id, _random(12).to_lower()]
	# 소개 서버는 Cloudflare 뒤에 있어서, 브라우저 같은 머리말(User-Agent·Origin)이 없으면 문을 닫을 수 있다.
	# 웹 버전은 브라우저가 알아서 붙이고(여기 값은 무시됨), Windows 앱은 직접 붙인다.
	_ws.handshake_headers = PackedStringArray([
		"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) BoundDuelist/1.0",
		"Origin: https://dinosaur-894985.github.io",
	])
	var err := _ws.connect_to_url(url)
	if err != OK:
		_fail("소개 서버에 붙지 못했어요 (인터넷 연결을 확인해 주세요)")


## 전용 소개 서버가 잠들어 있으면 미리 깨운다 (온라인 메뉴를 열 때 부른다). 답은 기다리지 않는다.
static func wake(parent: Node) -> void:
	if not server_url.begins_with("wss://") or server_url == PUBLIC_SERVER:
		return
	var http := HTTPRequest.new()
	http.timeout = 90.0
	parent.add_child(http)
	http.request_completed.connect(func(_r, _c, _h, _b): http.queue_free())
	var host := server_url.trim_prefix("wss://").get_slice("/", 0)
	if http.request("https://%s/" % host) != OK:
		http.queue_free()


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	_ws.close()
	if _rtc:
		_rtc.close()
	failed.emit(reason)


func _send(type: String, payload: Dictionary) -> void:
	_send_to(_remote, type, payload)


func _send_to(dst: String, type: String, payload: Dictionary) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or dst == "":
		return
	_ws.send_text(JSON.stringify({"type": type, "src": _my_id, "dst": dst, "payload": peerjs_payload(type, payload)}))


## 공개 소개 서버(0.peerjs.com)는 2026-12 무렵부터 PeerJS 모양이 아닌 소식을 받으면 연결을 끊는다.
## 그래서 우리 소식(k, v, mid …)은 그대로 두고, 서버가 검사하는 칸을 PeerJS 와 똑같이 채워 보낸다.
##   OFFER: type·connectionId·label·reliable·serialization + sdp {type, sdp("v=0" 으로 시작)}
##   ANSWER: type·connectionId + sdp {type, sdp}
##   CANDIDATE: type·connectionId + candidate {candidate, sdpMid, sdpMLineIndex}
## 받는 쪽은 _plain_payload 로 sdp 를 다시 글자로 푼다.
const PEERJS_CONN := "dc_bound_duelist"

static func peerjs_payload(type: String, payload: Dictionary) -> Dictionary:
	var p := payload.duplicate()
	p["type"] = "data"
	p["connectionId"] = PEERJS_CONN
	match type:
		"OFFER", "ANSWER":
			var sdp := str(payload.get("sdp", ""))
			if not sdp.begins_with("v=0"):
				sdp = "v=0\r\n"   # 방 들어가기 같은 짧은 소식: 서버 검사용 빈 SDP
			p["sdp"] = {"type": "offer" if type == "OFFER" else "answer", "sdp": sdp}
			if type == "OFFER":
				p["label"] = PEERJS_CONN
				p["reliable"] = false
				p["serialization"] = "binary"
		"CANDIDATE":
			p["candidate"] = {"candidate": str(payload.get("name", "")), "sdpMid": str(payload.get("mid", "")),
				"sdpMLineIndex": int(payload.get("index", 0))}
	return p


static func _plain_payload(payload: Dictionary) -> Dictionary:
	var sdp = payload.get("sdp")
	if sdp is Dictionary:
		payload["sdp"] = str(sdp.get("sdp", ""))
	return payload


func _process(delta: float) -> void:
	if _done or _paused:
		return
	if team and role == "host":
		_team_tick(delta)
	if _reopen_t >= 0.0:
		_reopen_later(delta)
		return
	if _retry_t >= 0.0:
		# 잠든 무료 서버는 깨는 동안 접속을 끊어 버리기도 한다 ([-1]): 잠깐 쉬고 같은 이름으로 다시 붙는다
		_retry_t -= delta
		_wait_total += delta
		if _retry_t < 0.0:
			_open_ws(true)
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if not _ws_open and st != WebSocketPeer.STATE_CLOSED:
		var before := _wait_total
		_open_t += delta
		_wait_total += delta
		if before < WAKE_HINT and _wait_total >= WAKE_HINT:
			status.emit("서버를 깨우는 중이에요 (처음엔 1분쯤 걸려요)")
		if _open_t > OPEN_TIMEOUT or (not _opened and _wait_total > OPEN_TIMEOUT):
			if _opened:
				_ws.close()
				_reopen_later(0.0)
				return
			_fail("소개 서버가 답하지 않아요. 잠시 뒤 다시 해 주세요")
			return
	if st == WebSocketPeer.STATE_OPEN:
		_hb -= delta
		if _hb <= 0.0:
			_hb = HEARTBEAT
			_ws.send_text(JSON.stringify({"type": "HEARTBEAT"}))
		while _ws.get_available_packet_count() > 0:
			var txt := _ws.get_packet().get_string_from_utf8()
			var v = JSON.parse_string(txt)
			if v is Dictionary:
				_on_signal(v)
				if _done:
					return
	elif st == WebSocketPeer.STATE_CLOSED and not _done:
		# 닫히기 직전에 온 소식(ID-TAKEN 등)을 먼저 읽는다: 그걸 보고 새로 붙었으면 실패가 아니다
		var old := _ws
		while old.get_available_packet_count() > 0 and old == _ws and not _done:
			var v2 = JSON.parse_string(old.get_packet().get_string_from_utf8())
			if v2 is Dictionary:
				_on_signal(v2)
		if old != _ws or _done:
			return
		if _opened:
			if _reopen_t < 0.0:
				_reopen_later(0.0)
			return
		if mode == "quick" and not _ws_open and _closed_tries < SLOTS + 2:
			# 자리 이름을 받기 전에 닫혔다: 그 자리를 누가 쓰고 있다는 뜻 (ID-TAKEN 이 못 오고 닫히기도 한다)
			_closed_tries += 1
			_slot += 1
			_claim()
			return
		if not _ws_open and _wait_total < OPEN_TIMEOUT:
			if _wait_total < WAKE_HINT:
				_wait_total = WAKE_HINT   # 바로 "깨우는 중" 을 보인다
				status.emit("서버를 깨우는 중이에요 (처음엔 1분쯤 걸려요)")
			_retry_t = RETRY_EVERY
			return
		var why := "" if _ws_open else " [%d]" % _ws.get_close_code()   # 붙기 전에 닫혔으면 원인 번호를 함께 보인다
		_fail("소개 서버와 연결이 끊겼어요 (인터넷 연결을 확인해 주세요)%s" % why)
		return
	if mode == "quick":
		_quick_tick(delta)
		if _since_meet >= 0.0:
			_since_meet += delta
			if _since_meet > QUICK_CONNECT_TIMEOUT:
				_give_up_peer()   # 직접 연결이 안 됐다: 그 상대는 잠시 피하고 계속 찾는다
		return
	if role == "guest" and _ws_open and _rtc == null:
		_wait_t += delta
		if _wait_t > FIND_TIMEOUT:
			_fail("방을 찾지 못했어요. 코드를 확인하고, 친구가 방을 열어 두었는지 봐 주세요")
			return
	if _since_meet >= 0.0:
		_since_meet += delta
		if _since_meet > CONNECT_TIMEOUT:
			_fail("친구를 찾았지만 직접 연결이 안 됐어요. 둘 중 한 명이 다른 인터넷(예: 휴대폰 핫스팟)으로 해 보세요")


func _on_signal(m: Dictionary) -> void:
	var type := str(m.get("type", ""))
	var payload = m.get("payload", {})
	if not (payload is Dictionary):
		payload = {}
	payload = _plain_payload(payload)
	var src := str(m.get("src", ""))
	match type:
		"OPEN":
			_ws_open = true
			_closed_tries = 0
			if mode == "quick":
				status.emit("상대를 찾는 중")
			elif role == "host":
				_opened = team
				status.emit("친구를 기다리는 중")
			else:
				_remote = ID_PREFIX + code
				_send("OFFER", {"k": "join", "v": Net.PROTO})
				status.emit("방장에게 연결하는 중")
		"ID-TAKEN":
			if mode == "quick":
				_slot += 1   # 이 자리엔 누가 기다리고 있다: 다음 자리에서 기다리며 그 사람에게 묻는다
				_claim()
			elif _opened:
				_ws.close()   # 끊기기 전의 내 연결이 아직 남아 있다: 조금 뒤 다시
				_reopen_later(0.0)
			elif role == "host" and _retries < 3:
				_retries += 1   # 같은 코드가 이미 쓰이고 있다: 다른 코드로
				_ws.close()
				code = _random(CODE_LEN)
				_my_id = ID_PREFIX + code
				_open_ws()
			else:
				_fail("방을 만들지 못했어요. 잠시 뒤 다시 해 주세요")
		"ERROR":
			if not _opened:
				_fail("소개 서버 오류: %s" % str(payload.get("msg", "")))
		"EXPIRE":
			if mode == "quick":
				pass   # 빈 자리에 물었다: 괜찮다
			elif role == "guest" and _rtc == null:
				_fail("방을 찾지 못했어요. 코드를 확인해 주세요")
		"LEAVE":
			if team and role == "host":
				if _guests.has(src) and not _guests[src].done:
					guest_gone(int(_guests[src].num))   # 잇는 도중에 그만뒀다
				return
			if src == _remote and _remote != "":
				if mode == "quick":
					_give_up_peer()
				elif role == "host":
					_reset_guest()   # 들어오던 사람이 나갔다: 계속 기다린다
				else:
					_fail("방장이 방을 닫았어요")
		"OFFER":
			if mode == "quick":
				_quick_offer(src, payload)
			elif role == "host" and str(payload.get("k", "")) == "join":
				if team:
					_team_join(src, payload)
				else:
					_on_join(src, payload)
			elif role == "guest" and src == _remote:
				match str(payload.get("k", "")):
					"sdp":
						team = int(payload.get("team", 0)) == 1
						_guest_offer(str(payload.get("sdp", "")), clampi(int(payload.get("n", 2)), 2, TEAM_GUESTS + 1))
					"failed":
						_fail("방은 찾았지만 방장과 직접 연결이 안 됐어요. 다른 인터넷(예: 휴대폰 핫스팟)으로 해 보세요")
					"full":
						_fail("방에 이미 다른 사람이 들어와 있어요")
					"version":
						_fail("게임 버전이 달라요. 둘 다 최신 버전으로 해 주세요")
		"ANSWER":
			if _guests.has(src):
				(_guests[src].conn as WebRTCPeerConnection).set_remote_description("answer", str(payload.get("sdp", "")))
				return
			if role == "host" and src == _remote and _conn:
				_conn.set_remote_description("answer", str(payload.get("sdp", "")))
		"CANDIDATE":
			if _guests.has(src):
				(_guests[src].conn as WebRTCPeerConnection).add_ice_candidate(str(payload.get("mid", "")), int(payload.get("index", 0)), str(payload.get("name", "")))
				return
			if src == _remote and _conn:
				_conn.add_ice_candidate(str(payload.get("mid", "")), int(payload.get("index", 0)), str(payload.get("name", "")))


## 빠른 대전 소개 메시지
func _quick_offer(src: String, payload: Dictionary) -> void:
	match str(payload.get("k", "")):
		"join":
			# 뒷자리 사람이 같이 하자고 한다: 내가 방장
			if _remote != "" or float(_avoid.get(src, -1.0)) > search_time \
					or int(payload.get("v", 0)) != Net.PROTO or int(payload.get("q", 0)) != 1:
				_send_to(src, "OFFER", {"k": "full"})
				return
			role = "host"
			_remote = src
			status.emit("상대를 찾았어요! 연결하는 중")
			if _make_conn(1):
				_conn.create_offer()
		"sdp":
			# 앞자리 사람이 받아 줬다: 내가 들어가는 쪽
			if _remote == "" and _probing.has(src):
				role = "guest"
				_remote = src
				status.emit("상대를 찾았어요! 연결하는 중")
				_guest_offer(str(payload.get("sdp", "")))
			elif src != _remote:
				_send_to(src, "OFFER", {"k": "bye"})   # 이미 다른 사람과 잇는 중
		"bye":
			if src == _remote:
				_reset_guest()


## 빠른 대전: 지금 잇던 상대를 버리고 다시 찾는다
func _give_up_peer() -> void:
	if _remote != "":
		_avoid[_remote] = search_time + AVOID_SECONDS
		_send("OFFER", {"k": "bye"})
	_reset_guest()


func _on_join(src: String, payload: Dictionary) -> void:
	if _remote != "" and _remote != src:
		var keep := _remote
		_remote = src
		_send("OFFER", {"k": "full"})
		_remote = keep
		return
	if int(payload.get("v", 0)) != Net.PROTO:
		_remote = src
		_send("OFFER", {"k": "version"})
		_remote = ""
		return
	_remote = src
	status.emit("친구를 찾았어요! 연결하는 중")
	if not _make_conn(1):
		return
	_conn.create_offer()


func _guest_offer(sdp: String, num := 2) -> void:
	if _conn == null and not _make_conn(num):
		return
	_conn.set_remote_description("offer", sdp)
	status.emit("방을 찾았어요! 연결하는 중")


## 내 번호: 방장 1, 들어온 쪽 2 (2대2 방은 2~4) (WebRTCMultiplayerPeer)
func _make_conn(my_num: int) -> bool:
	_rtc = WebRTCMultiplayerPeer.new()
	var err := _rtc.create_server() if my_num == 1 else _rtc.create_client(my_num)
	if err != OK:
		_fail("연결 준비에 실패했어요 (%s)" % error_string(err))
		return false
	_conn = WebRTCPeerConnection.new()
	if _conn.initialize({"iceServers": ICE_SERVERS}) != OK:
		_fail("이 버전에는 온라인 연결 부품이 없어요")
		return false
	_conn.session_description_created.connect(_on_sdp)
	_conn.ice_candidate_created.connect(func(mid: String, index: int, name: String):
		if name != "":   # 빈 후보는 소개 서버가 받지 않는다
			_send("CANDIDATE", {"mid": mid, "index": index, "name": name}))
	_rtc.add_peer(_conn, 2 if my_num == 1 else 1)
	_since_meet = 0.0
	peer_created.emit(_rtc)
	return true


func _on_sdp(type: String, sdp: String) -> void:
	_conn.set_local_description(type, sdp)
	_send("OFFER" if type == "offer" else "ANSWER", {"k": "sdp", "sdp": sdp})


## 직접 이어졌다 (Net 이 부른다): 이제 소개 서버는 필요 없다 (방 코드도 사라진다)
func finish() -> void:
	_done = true
	_since_meet = -1.0
	_ws.close()


func _reset_guest() -> void:
	_remote = ""
	_since_meet = -1.0
	if _rtc:
		peer_dropped.emit()   # Net 이 먼저 놓게 한다 (닫힌 연결 때문에 "끊겼다"로 오해하지 않게)
		_rtc.close()
	_rtc = null
	_conn = null
	if mode == "quick":
		role = "host"
		_probe_t = 0.5
		status.emit("상대를 찾는 중")
	else:
		status.emit("친구를 기다리는 중")


## 그만두기 (취소). 연결은 Net 이 닫는다.
func stop() -> void:
	_done = true
	_ws.close()
