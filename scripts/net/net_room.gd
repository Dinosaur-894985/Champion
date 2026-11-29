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

signal status(text: String)
## 직접 연결을 만들기 시작했다: Net 이 바로 받아 게임 연결로 쓴다 (이어지면 Net 이 finish 를 부른다)
signal peer_created(peer: WebRTCMultiplayerPeer)
signal failed(reason: String)

const DEFAULT_SERVER := "wss://0.peerjs.com:443/peerjs"
const KEY := "peerjs"
const ID_PREFIX := "champion1-"
const CODE_CHARS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"   # 헷갈리는 I, L, O, 0, 1 은 뺐다
const CODE_LEN := 5
const ICE_SERVERS := [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]}]
## 중계 서버 (TURN): 공유기·회사망이 직접 연결을 막을 때만 대신 이어 준다.
## Metered Open Relay (무료, 매달 20GB). 앱 이름과 "Credential API 키"를 넣으면 켜진다 (빈칸이면 직접 연결만).
## 이 키는 게임(웹 버전 포함)에 그대로 들어가는 공개용 키다. 계정 비밀 키(secretKey)는 절대 넣지 않는다.
const TURN_APP := ""
const TURN_KEY := ""
const ICE_WAIT := 4.0             # 중계 서버 정보를 이만큼만 기다린다 (못 받으면 직접 연결만)
const HEARTBEAT := 5.0
const CONNECT_TIMEOUT := 25.0     # 서로 찾은 뒤 직접 연결이 이만큼 안 되면 포기

static var server_url := DEFAULT_SERVER

var role := ""                    # "host" / "guest"
var code := ""
var _my_id := ""
var _remote := ""                 # 상대의 소개 서버 이름
var _ws := WebSocketPeer.new()
var _ws_open := false
var _rtc: WebRTCMultiplayerPeer
var _conn: WebRTCPeerConnection
var _hb := 0.0
var _since_meet := -1.0           # 상대를 찾은 뒤 지난 시간
var _done := false
var _retries := 0
var _ice: Array = []              # 이번 연결에 쓸 STUN/TURN 목록
var _ice_ready := false
var _ice_t := 0.0
var _http: HTTPRequest
var _want_join := false           # 들어가기: 소개 서버에 붙었고, 중계 정보가 오면 "들어갈게"를 보낸다
var _pending_join := {}           # 방장: 중계 정보가 오기 전에 들어온 사람
var _wait_t := 0.0                # 들어가기: 방장 답을 기다린 시간
const FIND_TIMEOUT := 15.0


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
	_fetch_ice()
	_open_ws()
	status.emit("방 만드는 중")


## 방 들어가기
func join(room_code: String) -> void:
	role = "guest"
	code = clean_code(room_code)
	_my_id = ID_PREFIX + "g" + _random(10).to_lower()
	_fetch_ice()
	_open_ws()
	status.emit("방 찾는 중")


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


## 중계 서버 정보(짧게 쓰는 아이디·비밀번호 포함)를 받아 온다. 설정이 없거나 실패하면 직접 연결만.
func _fetch_ice() -> void:
	_ice = ICE_SERVERS.duplicate(true)
	_ice_ready = false
	_ice_t = 0.0
	if TURN_APP == "" or TURN_KEY == "":
		_ice_ready = true
		return
	_http = HTTPRequest.new()
	_http.timeout = ICE_WAIT
	add_child(_http)
	_http.request_completed.connect(_on_ice)
	var url := "https://%s.metered.live/api/v1/turn/credentials?apiKey=%s" % [TURN_APP, TURN_KEY]
	if _http.request(url) != OK:
		_ice_ready = true


func _on_ice(result: int, code_: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _ice_ready:
		return
	_ice_ready = true
	if result != HTTPRequest.RESULT_SUCCESS or code_ != 200:
		return
	_ice.append_array(parse_ice(body.get_string_from_utf8()))


## Metered 가 준 목록을 Godot 모양으로 ([{"urls": [...], "username", "credential"}])
static func parse_ice(text: String) -> Array:
	var out := []
	var v = JSON.parse_string(text)
	if not (v is Array):
		return out
	for e in v:
		if not (e is Dictionary) or not e.has("urls"):
			continue
		var urls = e.urls
		var list := []
		for u in (urls if urls is Array else [urls]):
			var us := str(u)
			if us.begins_with("stun:") or us.begins_with("turn:") or us.begins_with("turns:"):
				list.append(us)
		if list.is_empty():
			continue
		var item := {"urls": list}
		if e.has("username"):
			item.username = str(e.username)
			item.credential = str(e.get("credential", ""))
		out.append(item)
	return out


## 중계 서버가 들어 있나 (점검·화면 표시용)
func has_turn() -> bool:
	for e in _ice:
		for u in e.urls:
			if str(u).begins_with("turn"):
				return true
	return false


func _open_ws() -> void:
	_ws = WebSocketPeer.new()
	_ws_open = false
	var url := "%s?key=%s&id=%s&token=%s" % [server_url, KEY, _my_id, _random(12).to_lower()]
	var err := _ws.connect_to_url(url)
	if err != OK:
		_fail("소개 서버에 붙지 못했어요 (인터넷 연결을 확인해 주세요)")


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	_ws.close()
	if _rtc:
		_rtc.close()
	failed.emit(reason)


func _send(type: String, payload: Dictionary) -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ws.send_text(JSON.stringify({"type": type, "src": _my_id, "dst": _remote, "payload": payload}))


func _process(delta: float) -> void:
	if _done:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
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
		_fail("소개 서버와 연결이 끊겼어요 (인터넷 연결을 확인해 주세요)")
		return
	if not _ice_ready:
		_ice_t += delta
		if _ice_t > ICE_WAIT + 0.5:
			_ice_ready = true   # 중계 정보가 안 온다: 직접 연결만으로
	if _ice_ready and _want_join:
		_want_join = false
		_send("OFFER", {"k": "join", "v": Net.PROTO})
	if _ice_ready and not _pending_join.is_empty():
		var pj := _pending_join
		_pending_join = {}
		_on_join(str(pj.src), pj.payload)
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
	var src := str(m.get("src", ""))
	match type:
		"OPEN":
			_ws_open = true
			if role == "host":
				status.emit("친구를 기다리는 중")
			else:
				_remote = ID_PREFIX + code
				_want_join = true
				status.emit("방장에게 연결하는 중")
		"ID-TAKEN":
			if role == "host" and _retries < 3:
				_retries += 1   # 같은 코드가 이미 쓰이고 있다: 다른 코드로
				_ws.close()
				code = _random(CODE_LEN)
				_my_id = ID_PREFIX + code
				_open_ws()
			else:
				_fail("방을 만들지 못했어요. 잠시 뒤 다시 해 주세요")
		"ERROR":
			_fail("소개 서버 오류: %s" % str(payload.get("msg", "")))
		"EXPIRE":
			if role == "guest" and _rtc == null:
				_fail("방을 찾지 못했어요. 코드를 확인해 주세요")
		"LEAVE":
			if src == _remote and _remote != "":
				if role == "host":
					_reset_guest()   # 들어오던 사람이 나갔다: 계속 기다린다
				else:
					_fail("방장이 방을 닫았어요")
		"OFFER":
			if role == "host" and str(payload.get("k", "")) == "join":
				if _ice_ready:
					_on_join(src, payload)
				else:
					_pending_join = {"src": src, "payload": payload}
			elif role == "guest" and src == _remote:
				match str(payload.get("k", "")):
					"sdp":
						_guest_offer(str(payload.get("sdp", "")))
					"full":
						_fail("방에 이미 다른 사람이 들어와 있어요")
					"version":
						_fail("게임 버전이 달라요. 둘 다 최신 버전으로 해 주세요")
		"ANSWER":
			if role == "host" and src == _remote and _conn:
				_conn.set_remote_description("answer", str(payload.get("sdp", "")))
		"CANDIDATE":
			if src == _remote and _conn:
				_conn.add_ice_candidate(str(payload.get("mid", "")), int(payload.get("index", 0)), str(payload.get("name", "")))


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


func _guest_offer(sdp: String) -> void:
	if _conn == null and not _make_conn(2):
		return
	_conn.set_remote_description("offer", sdp)
	status.emit("방을 찾았어요! 연결하는 중")


## 내 번호: 방장 1, 들어온 쪽 2 (WebRTCMultiplayerPeer)
func _make_conn(my_num: int) -> bool:
	_rtc = WebRTCMultiplayerPeer.new()
	var err := _rtc.create_server() if my_num == 1 else _rtc.create_client(2)
	if err != OK:
		_fail("연결 준비에 실패했어요 (%s)" % error_string(err))
		return false
	_conn = WebRTCPeerConnection.new()
	if _conn.initialize({"iceServers": _ice}) != OK:
		_fail("이 버전에는 온라인 연결 부품이 없어요")
		return false
	_conn.session_description_created.connect(_on_sdp)
	_conn.ice_candidate_created.connect(func(mid: String, index: int, name: String):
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
		_rtc.close()
	_rtc = null
	_conn = null
	status.emit("친구를 기다리는 중")


## 그만두기 (취소). 연결은 Net 이 닫는다.
func stop() -> void:
	_done = true
	_ws.close()
