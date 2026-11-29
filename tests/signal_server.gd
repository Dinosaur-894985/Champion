extends SceneTree
## 점검용 소개 서버: PeerJS 공개 서버(0.peerjs.com)가 하는 일 중 우리 게임이 쓰는 만큼만 흉내 낸다.
## (클라우드 점검 환경에서는 바깥 서버에 못 붙어서 같은 컴퓨터에 띄워 쓴다. tools/net_test.sh)
##   - ws://127.0.0.1:포트/peerjs?key=..&id=..&token=..  로 붙으면 {"type":"OPEN"}
##   - 같은 id 가 이미 있으면 ID-TAKEN
##   - OFFER/ANSWER/CANDIDATE/LEAVE 는 dst 에게 src 를 붙여 그대로 전한다
##   - dst 가 없으면 잠시 뒤 EXPIRE 를 돌려준다
## 실행: godot --headless -s res://tests/signal_server.gd -- port=9123 [seconds=180]

var _tcp := TCPServer.new()
var _pending: Array = []          # 아직 인사가 안 끝난 연결 [WebSocketPeer]
var _clients := {}                # id -> WebSocketPeer
var _expire: Array = []           # [남은 시간, ws, 메시지]
var _life := 180.0


func _initialize() -> void:
	var port := 9123
	for a in OS.get_cmdline_user_args():
		if a.begins_with("port="):
			port = int(a.substr(5))
		elif a.begins_with("seconds="):
			_life = float(a.substr(8))
	var err := _tcp.listen(port, "127.0.0.1")
	print("SIGNAL listening %d: %s" % [port, error_string(err)])


func _process(delta: float) -> bool:
	_life -= delta
	if _life <= 0.0:
		print("SIGNAL done")
		return true
	while _tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(_tcp.take_connection())
		_pending.append(ws)
	for ws in _pending.duplicate():
		ws.poll()
		var st: int = ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			_pending.erase(ws)
			_on_open(ws)
		elif st == WebSocketPeer.STATE_CLOSED:
			_pending.erase(ws)
	for id in _clients.keys():
		var ws: WebSocketPeer = _clients[id]
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_clients.erase(id)
			continue
		while ws.get_available_packet_count() > 0:
			var v = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if v is Dictionary:
				_relay(id, v)
	for e in _expire.duplicate():
		e[0] -= delta
		if e[0] <= 0.0:
			_expire.erase(e)
			if (e[1] as WebSocketPeer).get_ready_state() == WebSocketPeer.STATE_OPEN:
				(e[1] as WebSocketPeer).send_text(JSON.stringify(e[2]))
	return false


func _on_open(ws: WebSocketPeer) -> void:
	var url := ws.get_requested_url()
	var q := url.substr(url.find("?") + 1) if url.find("?") >= 0 else ""
	var id := ""
	for part in q.split("&"):
		if part.begins_with("id="):
			id = part.substr(3).uri_decode()
	if id == "":
		ws.send_text(JSON.stringify({"type": "ERROR", "payload": {"msg": "No id"}}))
		ws.close()
		return
	if _clients.has(id):
		ws.send_text(JSON.stringify({"type": "ID-TAKEN", "payload": {"msg": "ID is taken"}}))
		ws.close()
		return
	_clients[id] = ws
	ws.send_text(JSON.stringify({"type": "OPEN"}))
	print("SIGNAL open %s" % id)


func _relay(src: String, m: Dictionary) -> void:
	var type := str(m.get("type", ""))
	if type == "HEARTBEAT":
		return
	var dst := str(m.get("dst", ""))
	m.src = src
	if _clients.has(dst):
		(_clients[dst] as WebSocketPeer).send_text(JSON.stringify(m))
	elif type not in ["LEAVE", "EXPIRE"]:
		_expire.append([1.0, _clients[src], {"type": "EXPIRE", "src": dst, "dst": src}])
