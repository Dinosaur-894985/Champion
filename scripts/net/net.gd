class_name Net
extends Node
## 온라인 대결 연결: 두 컴퓨터가 서로 메시지를 주고받는다.
##
## 구조 (scripts/net 폴더)
##   Net        (이 파일) 연결 하나를 맡는다. 장면을 다시 불러와도(라운드마다) 끊기지 않게
##              게임 장면 바깥(root)에 붙어 산다. 연결 방법(MultiplayerPeer)은 바꿔 끼울 수 있다:
##              지금은 ENet(같은 컴퓨터·같은 공유기, 점검용), 다음 단계에서 WebRTC(인터넷, 웹 버전).
##   NetMatch   대결 한 판: 내 캐릭터 움직임을 보내고, 받은 것을 상대 캐릭터에 입힌다.
##   TeamNet    2대2 방: 자리(팀), 대기방, 빈자리 AI, 방장이 거쳐 주는 전달 (team_net.gd)
##   TeamMatch  2대2 한 판: NetMatch 의 네 명짜리 (team_match.gd)
##   NetDuelist 상대 캐릭터: AI 대신 상대 컴퓨터가 보낸 대로 움직이고 휘두른다.
##
## 판정 규칙: "맞는 쪽 화면 기준". 상대의 공격은 내 컴퓨터에서 내 캐릭터에 닿았는지, 막았는지 정하고
## 그 결과를 상대에게 알려 준다. 내 화면에서 막았으면 막은 것이다.
##
## 메시지
##   믿을 수 있게(순서대로, 빠짐없이): 사전 {"t": 종류, ...}  인사, 공격 시작, 결과, 라운드
##   빠르게(잃어버려도 됨): 배열 ["s", ...]  초당 60번 보내는 위치·상태

signal connected                    # 상대와 이어지고 인사까지 끝났다
signal disconnected(reason: String) # 끊겼다
signal message(msg: Dictionary)     # 믿을 수 있는 메시지
signal snapshot(s: Array)           # 위치·상태
signal status_changed(text: String) # 방 만들기·들어가기 진행 상황 (화면에 보여 준다)
signal match_found                  # 빠른 대전: 상대를 찾았다 (잠시 뒤 경기 시작. 기다리며 AI와 연습하던 화면에 알린다)

signal team_changed                 # 2대2 대기방: 사람·자리·설정이 바뀌었다

const PROTO := 11                   # 서로 다른 버전끼리는 이어지지 않게 (2: 위치에 보낸 시각을 붙인다, 3: 2대2 방, 4: 새 무기 3종, 5: E·F 맵, 6: 자리 바꾸기·벽 세우기·스킬 훔치기, 7: 점령전, 8: 감정 표현, 9: 변칙 규칙, 10: 함께 하는 보스전, 11: 이무기 보스)
const DEFAULT_PORT := 24680
const PING_EVERY := 1.0

## 온라인 대결 중인가 (연결되고 인사까지 끝남). 게임 곳곳에서 본다 (느린 화면 끄기 등)
static var online := false
static var _inst: Net

var role := ""                      # "host" 방을 만든 쪽 / "guest" 들어온 쪽
var remote_id := 0
var remote_build: CharacterBuild
## 상대 닉네임 (규칙에 안 맞거나 안 보냈으면 "" → 캐릭터 이름을 보인다)
var remote_nick := ""
## 방장이 정하는 경기 설정: arena(경기장), wins(이겨야 하는 판 수)
var settings := {}
var ping_ms := 0.0                  # 왕복 시간 (밀리초)
var status := "":                   # 화면에 보여 줄 연결 상태
	set(v):
		status = v
		status_changed.emit(v)
var room: NetRoom                   # 방 코드로 이어 주는 중 (이어지면 사라진다)
var room_code := ""
var team: TeamNet                   # 2대2 방이면 자리·팀·전달을 맡는다 (1대1 이면 null)
var _auto_begin := false            # 방으로 이어지면 바로 경기를 시작한다
var my_build: CharacterBuild
## 빠른 대전(실력 점수가 걸린 경기)인가. 친구와 대결(방 코드)은 false
var ranked := false
var my_rating := 0
var remote_rating := 0
const FOUND_DELAY := 1.6            # 빠른 대전: 찾았다고 알리고 이만큼 뒤에 경기 시작

## 몇 번째 경기인가 (다시 대결하면 1 늘어난다), 상대가 준비된 라운드 (NetMatch.token)
var match_no := 0
var remote_ready := ""
var _want_rematch := false
var _their_rematch := false

## 느린 인터넷 흉내 (점검용, scripts/net/net_sim.gd). 켜지 않으면 null
var sim: NetSim
## 상대에게서 마지막으로 무언가 받은 때 (밀리초). 연결 상태 표시에 쓴다
var last_heard := 0.0

var _hello_sent := false
var _hello_got := false
var _ping_t := 0.0


## 연결을 맡는 노드 (없으면 만든다)
static func link() -> Net:
	if _inst == null or not is_instance_valid(_inst):
		_inst = Net.new()
		_inst.name = "Net"
		_inst.process_mode = Node.PROCESS_MODE_ALWAYS
		var tree := Engine.get_main_loop() as SceneTree
		# 처음 장면이 막 붙는 중(_ready)에는 root 에 바로 못 붙인다 → 다음 틈에 붙인다
		tree.root.add_child.call_deferred(_inst)
	return _inst


static func is_host() -> bool:
	return online and _inst != null and _inst.role == "host"


## 게임 전체가 쓰는 연결 (이 노드가 아직 장면에 안 붙었어도 쓸 수 있게 SceneTree 에서 바로 가져온다)
var mp: MultiplayerAPI:
	get: return (Engine.get_main_loop() as SceneTree).get_multiplayer()


func _init() -> void:
	sim = NetSim.from_launch()
	if sim:
		print("Net: 느린 인터넷 흉내 켬 (%s)" % sim.describe())
	multiplayer_ready()


## 지금 시각 (밀리초, 소수점까지)
static func now_ms() -> float:
	return Time.get_ticks_usec() * 0.001


## 연결 상태: "good" / "slow"(핑이 높음) / "unstable"(0.4초 넘게 아무것도 안 옴)
func quality() -> String:
	if remote_id == 0 and (team == null or team.guest_count() == 0):
		return "good"
	if now_ms() - last_heard > 400.0:
		return "unstable"
	if ping_ms > 160.0:
		return "slow"
	return "good"


func multiplayer_ready() -> void:
	mp.peer_connected.connect(_on_peer_connected)
	mp.peer_disconnected.connect(_on_peer_disconnected)
	mp.peer_packet.connect(_on_packet)
	mp.server_disconnected.connect(func(): _lost.call_deferred("방이 닫혔어요"))
	mp.connection_failed.connect(func(): _lost.call_deferred("연결하지 못했어요"))


# ---------------- 연결 ----------------

## 방 만들기 (ENet: 같은 컴퓨터, 같은 공유기). 경기 설정은 방장이 정한다.
func host_enet(build: CharacterBuild, match_settings: Dictionary, port := DEFAULT_PORT) -> Error:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, 1)
	if err != OK:
		status = "방을 만들지 못했어요 (%s)" % error_string(err)
		return err
	settings = match_settings.duplicate()
	_use_peer(p, "host", build)
	status = "상대를 기다리는 중"
	return OK


## 방 들어가기 (ENet)
func join_enet(build: CharacterBuild, address := "127.0.0.1", port := DEFAULT_PORT) -> Error:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	if err != OK:
		status = "들어가지 못했어요 (%s)" % error_string(err)
		return err
	_use_peer(p, "guest", build)
	status = "연결하는 중"
	return OK


## 2대2 방 만들기 (인터넷). 친구 셋까지 같은 코드로 들어와 대기방에서 팀을 고르고, 방장이 시작한다
func host_team_room(build: CharacterBuild, match_settings: Dictionary) -> void:
	close()
	settings = match_settings.duplicate()
	_make_team("host", build)
	_start_room(build, match_settings, "", false, true)


## 2대2 방 (ENet: 같은 컴퓨터, 점검용)
func host_team_enet(build: CharacterBuild, match_settings: Dictionary, port := DEFAULT_PORT) -> Error:
	close()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, NetRoom.TEAM_GUESTS)
	if err != OK:
		return err
	settings = match_settings.duplicate()
	_make_team("host", build)
	_use_peer(p, "host", build)
	return OK


func join_team_enet(build: CharacterBuild, address := "127.0.0.1", port := DEFAULT_PORT) -> Error:
	close()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	if err != OK:
		return err
	_make_team("guest", build)
	_use_peer(p, "guest", build)
	return OK


func _make_team(new_role: String, build: CharacterBuild) -> void:
	_drop_team()
	team = TeamNet.new()
	team.name = "Team"
	team.setup(self, new_role, build)
	add_child(team)


func _drop_team() -> void:
	if team:
		team.queue_free()
	team = null


## 인터넷 방 만들기: 방 코드를 받아 친구에게 알려 준다. 이어지면 바로 경기를 시작한다.
func host_room(build: CharacterBuild, match_settings: Dictionary) -> void:
	_start_room(build, match_settings, "")


## 인터넷 방 들어가기 (친구가 알려 준 코드)
func join_room(build: CharacterBuild, code: String) -> void:
	_start_room(build, {}, code)


## 빠른 대전: 실력이 비슷한 모르는 사람을 찾는다 (scripts/net/net_room.gd quick). 이어지면 바로 경기
func quick_match(build: CharacterBuild, match_settings: Dictionary, rating: int) -> void:
	_start_room(build, match_settings, "", true)
	ranked = true
	my_rating = rating
	room.quick(Rank.band(rating))


## 빠른 대전 상대를 찾는 중인가
func in_quick() -> bool:
	return room != null and room.mode == "quick"


## 빠른 대전: 찾기 시작한 뒤 지난 시간 (초)
func search_time() -> float:
	return room.search_time if room else 0.0


func _start_room(build: CharacterBuild, match_settings: Dictionary, code: String, quick := false, for_team := false) -> void:
	if not for_team:
		close()
	room = NetRoom.new()
	room.name = "Room"
	room.team = for_team
	add_child(room)
	room.status.connect(func(t: String):
		if room:
			room_code = room.code
		status = t)
	room.failed.connect(func(reason: String):
		close()
		status = reason
		disconnected.emit(reason))
	room.peer_created.connect(func(p: WebRTCMultiplayerPeer):
		if room.team and team == null:
			_make_team("guest", build)   # 코드로 들어가 보니 2대2 방이다
			_auto_begin = false
		use_peer(p, room.role, build, match_settings))
	room.peer_dropped.connect(_on_room_dropped)
	_auto_begin = not for_team
	if quick:
		return
	if code == "":
		room.host()
	else:
		room.join(code)
	room_code = room.code


## 빠른 대전: 잇던 상대와 직접 연결이 안 돼 버렸다. 그 연결을 놓고 계속 찾는다
func _on_room_dropped() -> void:
	if online:
		return
	remote_id = 0
	_hello_sent = false
	_hello_got = false
	mp.multiplayer_peer = OfflineMultiplayerPeer.new()


func _drop_room() -> void:
	if room:
		room.stop()
		room.queue_free()
	room = null
	room_code = ""


## 방을 만들거나 찾는 중인가
func in_room() -> bool:
	return room != null


## 이미 만들어진 연결(WebRTC 등)을 쓴다. role: "host" 또는 "guest"
func use_peer(p: MultiplayerPeer, new_role: String, build: CharacterBuild, match_settings := {}) -> void:
	if new_role == "host":
		settings = match_settings.duplicate()
	_use_peer(p, new_role, build)


func _use_peer(p: MultiplayerPeer, new_role: String, build: CharacterBuild) -> void:
	_close_peer()
	role = new_role
	my_build = build.duplicate_build()
	# 2대2: 손님끼리의 소식은 TeamNet 이 확인하고 전한다 (엔진의 자동 전달은 끈다. 연결을 비운 채로만 바꿀 수 있다)
	mp.multiplayer_peer = null
	(mp as SceneMultiplayer).server_relay = team == null
	mp.multiplayer_peer = p
	# WebRTC 처럼 이미 이어진 연결이면 peer_connected 가 다시 안 올 수 있다
	for id in mp.get_peers():
		_on_peer_connected(id)


## 연결을 끊는다 (처음 화면으로 갈 때)
func close() -> void:
	_auto_begin = false
	ranked = false
	if team and role == "host":
		team.send_all({"t": "bye"})
	_drop_room()
	_close_peer()
	_drop_team()


func _close_peer() -> void:
	var was := online or remote_id != 0
	if mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		if remote_id != 0:
			send({"t": "bye"})
		mp.multiplayer_peer.close()
	mp.multiplayer_peer = OfflineMultiplayerPeer.new()
	if sim:
		sim.clear()
	online = false
	remote_id = 0
	_hello_sent = false
	_hello_got = false
	role = ""
	match_no = 0
	remote_ready = ""
	_want_rematch = false
	_their_rematch = false
	if was:
		status = ""


func _on_peer_connected(id: int) -> void:
	if team and role == "host":
		team.peer_in(id)
		return
	if remote_id != 0 and remote_id != id:
		return   # 1대1: 세 번째 사람은 받지 않는다
	remote_id = id
	if room:
		# 방 코드로 이어졌다: 소개 서버와는 끊는다
		room.finish()
		room.queue_free()
		room = null
	if team:
		team.hello()
		return
	if not _hello_sent:
		_hello_sent = true
		var hello := {"t": "hello", "v": PROTO, "build": build_to_dict(my_build), "nick": PlayerProfile.display()}
		if role == "host":
			hello.settings = settings
		if ranked:
			hello.rating = my_rating
		send(hello)


func _on_peer_disconnected(id: int) -> void:
	if team and role == "host":
		team.peer_out(id)
	elif id == remote_id:
		# 연결 부품이 이 소식을 알리는 도중에 그 연결을 지우면 게임이 꺼진다 → 이번 일을 마친 다음에
		_lost.call_deferred("방장과 연결이 끊겼어요" if team else "상대와 연결이 끊겼어요")


func _lost(reason: String) -> void:
	if role == "" and room == null:
		return   # 이미 끊고 정리했다 (같은 소식이 두 번 온 것)
	if in_quick() and not online:
		return   # 빠른 대전 연결 시도가 실패했다: 소개 쪽(NetRoom)이 알아서 다음 상대를 찾는다
	var was := online or remote_id != 0 or role != ""
	close()
	status = reason
	if was:
		disconnected.emit(reason)


# ---------------- 보내기 / 받기 ----------------

## 믿을 수 있는 메시지 (순서대로, 빠짐없이)
func send(msg: Dictionary) -> void:
	if not _can_send():
		return
	if sim:
		sim.hold("out", var_to_bytes(msg), true, now_ms())
		return
	mp.send_bytes(var_to_bytes(msg), remote_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 0)


## 빠른 메시지 (늦거나 잃어버린 것은 버린다)
func send_fast(data: Array) -> void:
	if not _can_send():
		return
	if sim:
		sim.hold("out", var_to_bytes(data), false, now_ms())
		return
	mp.send_bytes(var_to_bytes(data), remote_id, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, 0)


func _can_send() -> bool:
	return remote_id != 0 and mp.multiplayer_peer != null and remote_id in mp.get_peers()


func _on_packet(id: int, bytes: PackedByteArray) -> void:
	if team and role == "host":
		last_heard = now_ms()
		team.receive(id, bytes_to_var(bytes))
		return
	if id != remote_id:
		return
	# 물건(Object)은 받지 않는다: 숫자, 글자, 배열, 사전만
	var v = bytes_to_var(bytes)
	if sim:
		sim.hold("in", v, not (v is Array), now_ms())
		return
	_deliver(v)


## 늦춰 둔 메시지를 때가 되면 보내고 받는다 (느린 인터넷 흉내)
func _pump_sim() -> void:
	if sim == null:
		return
	for e in sim.due(now_ms()):
		if e.way == "in":
			_deliver(e.data)
		elif _can_send():
			mp.send_bytes(e.data, remote_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE if e.reliable
					else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED, 0)


func _physics_process(_delta: float) -> void:
	_pump_sim()


func _deliver(v) -> void:
	last_heard = now_ms()
	if team and not (v is Dictionary and str(v.get("t", "")) in ["ping", "pong", "bye"]):
		team.receive(remote_id, v)
		return
	if v is Array:
		if online and v.size() > 0 and v[0] == "s":
			snapshot.emit(v)
		return
	if not (v is Dictionary) or not v.has("t"):
		return
	var msg: Dictionary = v
	match str(msg.t):
		"hello":
			if int(msg.get("v", 0)) != PROTO:
				_lost("게임 버전이 달라요. 둘 다 최신 버전으로 해 주세요")
				return
			var b := build_from_dict(msg.get("build", {}))
			if b == null:
				_lost("상대 캐릭터 정보가 잘못됐어요")
				return
			remote_build = b
			var nick := PlayerProfile.clean(str(msg.get("nick", "")))
			remote_nick = nick if PlayerProfile.check(nick) == "" else ""   # 상대 쪽에서 규칙을 어겼으면 안 보인다
			if role == "guest" and msg.get("settings") is Dictionary:
				settings = msg.settings
			remote_rating = clampi(int(msg.get("rating", Rank.START)), Rank.MIN_RATING, Rank.MAX_RATING)
			_hello_got = true
			if _hello_sent and not online:
				online = true
				status = "연결됨"
				connected.emit()
				if _auto_begin:
					_auto_begin = false
					if ranked:
						# 빠른 대전: "찾았어요!"를 잠깐 보여 주고 시작 (AI와 연습하며 기다리던 중일 수도 있다)
						match_found.emit()
						await get_tree().create_timer(FOUND_DELAY, true, false, true).timeout
						if not online:
							return
					begin_match()
		"ping":
			send({"t": "pong", "c": msg.get("c", 0)})
		"pong":
			var rtt := float(Time.get_ticks_msec() - int(msg.get("c", 0)))
			ping_ms = rtt if ping_ms <= 0.0 else lerpf(ping_ms, rtt, 0.25)
		"bye":
			_lost("방장이 방을 닫았어요" if team else "상대가 나갔어요")
		"ready":
			remote_ready = str(msg.get("k", ""))
			message.emit(msg)
		"rematch":
			_their_rematch = true
			_check_rematch()
		"rematch_go":
			_do_rematch()
		_:
			if online:
				message.emit(msg)


func _process(delta: float) -> void:
	_pump_sim()
	if remote_id == 0:
		return
	_ping_t -= delta
	if _ping_t <= 0.0:
		_ping_t = PING_EVERY
		send({"t": "ping", "c": Time.get_ticks_msec()})


## 이 라운드 준비됐다 (장면을 불러온 뒤 NetMatch 가 부른다)
func mark_ready(token: String) -> void:
	send({"t": "ready", "k": token})


## 경기를 시작한다: 둘 다 대결 장면으로 (연결되고 나서 부른다)
func begin_match() -> void:
	match_no += 1
	remote_ready = ""
	_want_rematch = false
	_their_rematch = false
	Game.reset_match()
	Game.next_mode = "boss" if team and team.coop() else "duel"
	var tree := get_tree()
	if tree.current_scene is Game:
		(tree.current_scene as Game).restart(Game.next_mode)
	else:
		tree.change_scene_to_file("res://scenes/main.tscn")


## 경기가 끝나고 "다시 대결": 둘 다 누르면 방장이 새 경기를 시작한다
func request_rematch() -> void:
	_want_rematch = true
	send({"t": "rematch"})
	_check_rematch()


func waiting_rematch() -> bool:
	return _want_rematch and not _their_rematch


func _check_rematch() -> void:
	if role == "host" and _want_rematch and _their_rematch:
		send({"t": "rematch_go"})
		_do_rematch()


func _do_rematch() -> void:
	begin_match()


## 한쪽 방향으로 걸리는 시간 (초). 아직 모르면 0.
func one_way() -> float:
	return ping_ms * 0.0005


# ---------------- 캐릭터 정보 주고받기 ----------------

static func build_to_dict(b: CharacterBuild) -> Dictionary:
	return {"name": b.name, "weapon": b.weapon, "stats": b.stats.duplicate(), "skills": b.skills.duplicate(),
		"color": b.color, "skin": b.skin, "hair": b.hair, "body": b.body, "parts": b.parts.duplicate(), "paint": b.paint.duplicate()}


## 받은 캐릭터 정보를 규칙대로 확인한다 (규칙에 안 맞으면 null: 점수를 부풀린 캐릭터는 받지 않는다)
static func build_from_dict(d) -> CharacterBuild:
	if not (d is Dictionary):
		return null
	var b := CharacterBuild.new()
	b.name = CharacterBuild.clean_name(str(d.get("name", "상대")))
	if b.name == "":
		b.name = "상대"
	b.weapon = Weapons.valid(str(d.get("weapon", "sword")))
	var st = d.get("stats", {})
	if not (st is Dictionary):
		return null
	for k in CharacterBuild.STAT_ORDER:
		b.stats[k] = int(st.get(k, 5))
	b.skills = []
	var sk = d.get("skills", [])
	if sk is Array:
		for s in sk:
			if CharacterBuild.SKILLS.has(s) and not (s in b.skills) and b.skills.size() < CharacterBuild.MAX_SKILLS:
				b.skills.append(str(s))
	b.color = clampi(int(d.get("color", 0)), 0, CharacterBuild.COLORS.size() - 1)
	b.skin = clampi(int(d.get("skin", 1)), 0, CharacterBuild.SKINS.size() - 1)
	b.hair = clampi(int(d.get("hair", 0)), 0, CharacterBuild.HAIRS.size() - 1)
	b.body = clampi(int(d.get("body", 0)), 0, CharacterBuild.BODIES.size() - 1)
	var pt = d.get("parts", {})
	if pt is Dictionary:
		for p in CharacterBuild.PART_ORDER:
			if CharacterBuild.valid_part(p, str(pt.get(p, ""))):
				b.parts[p] = str(pt[p])
	b.paint = WeaponMastery.clean(d.get("paint", {}))
	return b if b.is_valid() else null
