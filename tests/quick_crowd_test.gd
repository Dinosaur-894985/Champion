extends SceneTree
## 빠른 대전 여럿 점검: 한 프로그램 안에서 찾는 사람 네 명(실버 셋, 다이아 하나)을 띄워
## 자리 다툼(같은 자리 동시에), 바쁜 사람에게 물었을 때, 범위 넓히기를 거쳐 둘씩 짝이 지어지는지 본다.
## 실제 WebRTC 연결까지 이어져야 짝으로 친다. 소개 서버는 tests/signal_server.gd (tools/net_test.sh 처럼 먼저 띄운다).
## 실행: godot --headless -s res://tests/quick_crowd_test.gd -- signal=ws://127.0.0.1:9124/peerjs  → "CROWD => OK"

const BANDS := [1, 1, 1, 3]
var _rooms := []
var _peers := {}        # i -> WebRTCMultiplayerPeer
var _paired := {}       # i -> 몇 초에 이어졌나
var _t := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("signal="):
			NetRoom.server_url = a.substr(7)
	for i in BANDS.size():
		var r := NetRoom.new()
		root.add_child(r)
		r.peer_created.connect(func(p: WebRTCMultiplayerPeer): _peers[i] = p)
		r.peer_dropped.connect(func(): _peers.erase(i))
		r.failed.connect(func(why: String): print("CROWD %d failed: %s" % [i, why]))
		r.quick(BANDS[i])
		_rooms.append(r)


## 데이터 통로가 정말 열렸나 (방장 쪽은 상대를 넣자마자 "연결됨"이라 그것만으로는 모른다)
func _open(p: WebRTCMultiplayerPeer) -> bool:
	for id in p.get_peers():
		if p.get_peer(id).get("connected", false):
			return true
	return false


func _process(delta: float) -> bool:
	_t += delta
	for i in _peers.keys():
		var p: WebRTCMultiplayerPeer = _peers[i]
		p.poll()
		if not _paired.has(i) and _open(p):
			_paired[i] = _t
			(_rooms[i] as NetRoom).finish()
			print("CROWD %d (band %d) connected as %s at %.1fs" % [i, BANDS[i], _rooms[i].role, _t])
	if _paired.size() == BANDS.size() or _t > 60.0:
		var ok := _paired.size() == BANDS.size()
		print("CROWD paired=%d/%d time=%.1fs  => %s" % [_paired.size(), BANDS.size(), _t, "OK" if ok else "FAIL"])
		quit(0 if ok else 1)
		return true
	return false
