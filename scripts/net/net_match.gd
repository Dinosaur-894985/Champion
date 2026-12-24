class_name NetMatch
extends Node
## 온라인 대결 한 판 (라운드마다 새로 만든다. 연결은 Net 이 들고 있다).
##
##  보내는 것
##    - 위치·상태: 초당 60번 (빠른 메시지)
##    - 공격 시작(동작 이름, 남은 준비 시간), 모으기, 속이기: 상대 화면의 내 몸이 똑같이 휘두르게
##    - "맞았는지 봐 줘": 내 칼이 상대 몸에 닿으면, 상대 컴퓨터가 상대의 막기·피하기로 정한다
##  받는 것
##    - 위의 것들을 상대 몸(NetDuelist)에 입힌다
##    - "맞았는지 봐 줘"를 받으면 내 캐릭터로 판정하고 결과를 돌려준다
##  라운드: 방장이 심판이다. 누가 먼저 쓰러졌는지 방장이 정해서 둘 다 같은 결과를 본다.
##
##  지연 보정 (인터넷이 느리거나 들쭉날쭉할 때)
##    - 상대 몸: 받은 위치를 보낸 시각과 함께 모아 부드럽게 이어 그린다 (NetInterp)
##    - 공정한 판정: "맞았는지 봐 줘"에 공격한 쪽 화면에서 내 몸이 있던 자리를 붙여 보낸다. 맞는 쪽은
##      최근(핑 + 그리기 지연만큼) 자기 자리 기록과 견줘, 그동안 한 번도 그 근처에 없었으면(멀리 피했으면) 빗나감.
##      그래서 느린 쪽이 이미 피한 공격에 억울하게 맞지 않는다.
##    - 손맛: 상대가 막는 자세가 아니면 결과를 기다리지 않고 바로 "맞는 순간 멈춤"을 낸다 (예측).
##      막혔다는 결과가 오면 그때 튕겨 나온다.

const SEND_EVERY := 2           # 물리 프레임(초당 120번) 두 번에 한 번 = 초당 60번
const INFO_KEYS := ["move", "react", "guard", "dir", "damage", "pressure", "push", "push_add", "lift",
		"knockdown", "power", "throw", "hits", "pull", "reflected"]

var game: Game
var player: Player
var puppet: NetDuelist
var net: Net

var started := false            # 숫자 세기가 시작됐다
var _tick := 0
var _decided := false
var _pending := {}              # 보낸 "맞았는지 봐 줘": id -> {kind, info}
var _next_id := 1
var _history := []              # 내 자리 기록 [[시각 ms, 위치]] (최근 1초)

const HISTORY_MS := 1000.0
const FAR_H := 1.6              # 공격한 쪽이 본 내 자리에서 이만큼(m) 넘게 떨어져 있었으면 빗나감
const FAR_V := 2.2
const WINDOW_MIN := 120.0       # 되돌아볼 시간 (밀리초): 핑 + 상대 그리기 지연 + 여유, 이 사이로
const WINDOW_MAX := 450.0       # 아무리 느려도 이보다 오래 전 자리로는 맞지 않는다 (느린 쪽만 이득 보지 않게)


func setup(g: Game, p: Player, d: NetDuelist) -> void:
	game = g
	player = p
	puppet = d
	puppet.link = self


func _ready() -> void:
	net = Net.link()
	net.message.connect(_on_msg)
	net.snapshot.connect(_on_snap)
	net.disconnected.connect(_on_lost)
	player.attack_started.connect(func(kind: String): _send_attack.call_deferred(kind))
	player.charge_started.connect(func(): net.send({"t": "charge"}))
	player.feinted.connect(func(): net.send({"t": "feint"}))
	player.ult_event.connect(func(kind: String): net.send({"t": "ult", "k": kind}))
	player.emoted.connect(func(id: String): net.send({"t": "emo", "e": id}))
	player.emote_stopped.connect(func(): net.send({"t": "emo", "e": ""}))
	player.died.connect(_on_local_died)
	player.skills.used.connect(_send_skill)
	player.skills.ended.connect(func(sk: String):
		if sk == "mark":
			net.send({"t": "sk", "s": "mark_end"})
		elif sk == "sprint":
			net.send({"t": "sk", "s": "sprint_off"})
		elif sk == "cloak":
			net.send({"t": "sk", "s": "cloak_off"})
		elif sk == "barricade":
			net.send({"t": "sk", "s": "wall_off"}))
	net.mark_ready(token())
	_try_start()


## 이번 라운드 표시 (양쪽이 같은 라운드에 와 있는지 맞춘다)
static func token() -> String:
	return "%d:%d" % [Net.link().match_no, Game.match_round]


func _try_start() -> void:
	if started:
		return
	if net.role == "host" and net.remote_ready == token():
		net.send({"t": "go", "k": token()})
		_go()


func _go() -> void:
	if started:
		return
	started = true
	game.start_online_round()


# ---------------- 보내기 ----------------

func _physics_process(_delta: float) -> void:
	_tick += 1
	if _tick % SEND_EVERY != 0 or not is_instance_valid(player):
		return
	var p := player.global_position
	var v := player.velocity
	var now := Net.now_ms()
	_history.append([now, p])
	while _history.size() > 2 and float(_history[0][0]) < now - HISTORY_MS:
		_history.pop_front()
	net.send_fast(["s", p.x, p.y, p.z, v.x, v.y, v.z, player.rotation.y, player.is_on_floor(),
			player.sm.state, player.guard_dir, player.hp, player.stamina, player.gauge, now])


func _process(_delta: float) -> void:
	# 온라인에서는 메뉴를 열어도 게임이 멈추지 않는다. 대신 메뉴가 열려 있는 동안은 조종을 막는다.
	if game.fighting and not game.round_over and is_instance_valid(player) and not player.dead:
		player.controls_enabled = game.hud.menu_kind() == ""


func _send_attack(kind: String) -> void:
	if not is_instance_valid(player):
		return
	var wind := 0.0
	if player._attack_phase == "windup" or (player.sm.state == "special" and player._sp_phase == "windup"):
		wind = maxf(player._attack_timer, 0.0)
	var msg := {"t": "atk", "m": kind, "w": wind}
	if kind == "charge":
		msg.lv = player._charge_level   # 활: 얼마나 당겨 쐈나 (상대 화면의 화살 세기)
	net.send(msg)


## 내가 스킬을 썼다: 상대 화면에도 보이게 (느려짐, 표식은 상대 캐릭터에 직접 걸린다)
func _send_skill(skill: String) -> void:
	if not is_instance_valid(player):
		return
	var msg := {"t": "sk", "s": skill}
	if skill == "decoy":
		var p := player.global_position
		msg.p = [p.x, p.y, p.z]
		msg.y = player.rotation.y
	elif skill == "grapple":
		var g: Vector3 = player.grapple_aim_point
		msg.p = [g.x, g.y, g.z]
	elif skill == "rewind" and player.rewind_run != null:
		var d: Vector3 = player.rewind_run.dest()   # 되감아 도착할 자리 (상대 화면의 시계 문양)
		msg.p = [d.x, d.y, d.z]
	elif skill == "swap":
		var o := player.global_position
		msg.p = [o.x, o.y, o.z]
	elif skill == "barricade":
		msg.merge(wall_msg(player.skill_wall))
	net.send(msg)


## 세운 벽의 자리와 모양
static func wall_msg(w: SkillWall) -> Dictionary:
	var p := w.global_position
	return {"p": [p.x, p.y, p.z], "y": w.rotation.y, "h": w.size.y, "u": w.size.x < SkillWall.WALL.x}


static func vec(v) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v is Array and v.size() == 3 else Vector3.INF


## 상대가 세운 벽을 내가 쳤다: 내구도는 세운 쪽이 정한다 (SkillWall.take_hit 이 부른다)
func send_wall_hit(_owner: Fighter, dmg: int) -> void:
	net.send({"t": "wh", "d": dmg})


## 흡혈(변칙 규칙): 내가 맞은 만큼 때린 상대가 체력을 되찾는다
func send_drain(_victim: Fighter, _by: NetDuelist, dmg: int) -> void:
	net.send({"t": "drain", "d": dmg})


## 상대가 자리를 바꾸자고 했다: 내가 바뀔 수 있으면 상대 자리로 옮겨 가고, 있던 자리를 알려 준다
func _on_swap(m: Dictionary) -> void:
	var to := vec(m.get("p"))
	var from := player.global_position
	var ok := started and not game.round_over and to.is_finite() and to.distance_to(puppet.global_position) < 8.0 and player.can_be_swapped()
	if ok:
		player.swap_to(to, puppet)
		SkillSwap.fx(player.get_parent(), to, from)
		player.combat_event.emit("자리가 바뀌었다!", SkillSwap.COLOR)
	net.send({"t": "swr", "ok": ok, "p": [from.x, from.y, from.z]})


func _on_swap_answer(m: Dictionary) -> void:
	var to := vec(m.get("p"))
	if player.dead or game.round_over:
		return
	var ok := bool(m.get("ok", false)) and to.is_finite()
	if ok:
		var from := player.global_position
		player.swap_to(to, puppet)
		SkillSwap.fx(player.get_parent(), from, to)
	player.swap_done(ok)


## 내 칼이 상대 몸에 닿았다 (NetDuelist.take_hit / take_grab 가 부른다)
func send_hit(kind: String, info: Dictionary, _body: NetDuelist, _attacker: Node3D) -> void:
	var id := _next_id
	_next_id += 1
	var clean := clean_info(info)
	var predicted: bool = kind == "hit" and looks_open(puppet) and not info.get("reflected", false)
	_pending[id] = {"kind": kind, "info": clean, "predicted": predicted}
	var at := puppet.global_position
	net.send({"t": "hit", "id": id, "k": kind, "i": clean, "at": [at.x, at.y, at.z], "vd": puppet.view_delay()})
	if predicted:
		# 결과를 기다리지 않고 바로 맞는 순간 멈춤 (결과가 "맞음"으로 오면 다시 멈추지 않는다)
		player._on_hit_landed(str(clean.get("react", "")) == "stagger" or str(clean.get("move", "")) in ["special", "plunge"])
		player.hitstop_done = true


## 보낼 공격 정보 (받는 쪽이 아는 칸만)
static func clean_info(info: Dictionary) -> Dictionary:
	var clean := {}
	for k in INFO_KEYS:
		if info.has(k):
			clean[k] = info[k]
	return clean


## 이 컴퓨터가 움직이는 몸인가: 그 몸의 공격만 "맞았는지 봐 줘"를 보낸다 (1대1 은 늘 내 공격)
func acts(_attacker) -> bool:
	return true


## 이 몸이 맞았는지 이 컴퓨터가 정하나 (1대1 은 내 캐릭터만)
func judges(body: Node3D) -> bool:
	return body == player


## 상대가 쓴 스킬(시간 감속)이 걸리는, 이 컴퓨터가 움직이는 몸들
func affected(by: NetDuelist, _reach: float) -> Array:
	return [by.target] if by.target and is_instance_valid(by.target) else []


## 내 화면의 상대가 막거나 피하는 중이 아닌가 (그러면 맞았다고 미리 본다)
static func looks_open(d: NetDuelist) -> bool:
	if d == null or d.dead:
		return false
	if d.state in ["block", "stagger"] or d._snap_state in ["block", "iron", "dash", "slide", "stagger"]:
		return false
	return not d.skills.barrier_up()


## 상대가 던진 수리검(내 화면에 그린 것)이 내 캐릭터에 닿은 결과
func send_projectile_result(result: String, info: Dictionary, _thrower: NetDuelist, _body: Node3D) -> void:
	net.send({"t": "pres", "r": result, "m": str(info.get("move", "")), "hp": player.hp})


# ---------------- 받기 ----------------

func _on_snap(s: Array) -> void:
	if s.size() < 14 or not is_instance_valid(puppet):
		return
	puppet.apply_snapshot(Vector3(float(s[1]), float(s[2]), float(s[3])), Vector3(float(s[4]), float(s[5]), float(s[6])),
			float(s[7]), bool(s[8]), str(s[9]), str(s[10]), int(s[11]), float(s[12]), float(s[13]),
			float(s[14]) if s.size() > 14 else -1.0)


func _on_msg(m: Dictionary) -> void:
	if not is_instance_valid(puppet) or not is_instance_valid(player):
		return
	match str(m.t):
		"ready":
			_try_start()
		"go":
			if str(m.get("k", "")) == token():
				_go()
		"atk":
			var extra := {}
			if m.has("lv"):
				extra.lv = clampf(float(m.lv), 0.0, 1.0)
			puppet.net_attack(str(m.get("m", "slash1")), clampf(float(m.get("w", 0.4)), 0.0, 3.0), extra)
		"charge":
			puppet.net_charge()
		"feint":
			puppet.net_feint()
		"ult":
			var k := str(m.get("k", ""))
			if k in ["release", "orbit_fire"]:
				puppet.net_ult(k)
		"sk":
			var sk := str(m.get("s", ""))
			if sk in NetDuelist.SKILL_MSGS:
				puppet.net_skill(sk, m)
				if sk == "swap":
					_on_swap(m)
		"emo":
			puppet.show_emote(str(m.get("e", "")))
		"swr":
			_on_swap_answer(m)
		"drain":
			if not game.round_over:
				player.drain(clampi(int(m.get("d", 0)), 0, 999))
		"wh":
			if is_instance_valid(player.skill_wall):
				player.skill_wall.hurt(clampi(int(m.get("d", 0)), 0, 999), player.global_position - puppet.global_position)
		"hit":
			_on_hit_request(m)
		"res":
			_on_hit_result(m)
		"pres":
			_on_projectile_result(m)
		"died":
			if net.role == "host":
				_decide(true)
		"round":
			if net.role == "guest":
				_apply_round(bool(m.get("host_won", false)))


## 상대 칼이 상대 화면에서 내 몸에 닿았다: 내 막기·피하기로 판정하고 결과를 돌려준다
func _on_hit_request(m: Dictionary) -> void:
	var id := int(m.get("id", 0))
	var r := "none"
	var info := _sanitize(m.get("i", {}))
	if started and not game.round_over and not player.dead and not puppet.dead and not info.is_empty():
		if was_far(m.get("at"), float(m.get("vd", 0.0))):
			net.send({"t": "res", "id": id, "r": "none", "far": true, "hp": player.hp})
			return
		if str(m.get("k", "")) == "grab":
			r = player.take_grab(info, puppet)
		else:
			r = player.receive_attack(info, puppet)
		puppet._hit_done = true
	net.send({"t": "res", "id": id, "r": r, "hp": player.hp})


## 공격한 쪽이 본 내 자리(at)와 내 최근 자리 기록을 견준다. 되돌아보는 동안 한 번도 근처에 없었으면 true (빗나감)
func was_far(at, view_delay: float) -> bool:
	if not (at is Array) or at.size() != 3:
		return false
	var window := clampf(net.ping_ms + clampf(view_delay, 0.0, 200.0) + 80.0, WINDOW_MIN, WINDOW_MAX)
	return far_in_history(_history, Vector3(float(at[0]), float(at[1]), float(at[2])), Net.now_ms(), window)


static func far_in_history(history: Array, at: Vector3, now: float, window: float) -> bool:
	var seen := false
	for h in history:
		if float(h[0]) < now - window:
			continue
		seen = true
		var p: Vector3 = h[1]
		if Vector2(p.x - at.x, p.z - at.z).length() <= FAR_H and absf(p.y - at.y) <= FAR_V:
			return false
	return seen   # 기록이 없으면 판단하지 않는다


## 받은 공격 정보를 확인한다: 모르는 칸은 버리고, 숫자는 말이 되는 범위로 (잘못된 메시지로 게임이 멈추지 않게)
static func _sanitize(raw) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var i := {
		"move": str(raw.get("move", "slash1")),
		"react": str(raw.get("react", "flinch")),
		"guard": str(raw.get("guard", "normal")),
		"dir": str(raw.get("dir", "")),
		"damage": clampi(int(raw.get("damage", 0)), 0, 120),
		"pressure": clampf(float(raw.get("pressure", 1.0)), 0.0, 4.0),
	}
	if not (i.react in ["flinch", "stagger", "thrown", "launch", "knockdown"]):
		i.react = "flinch"
	if not (i.guard in ["normal", "break", "unblockable", "grab"]):
		i.guard = "normal"
	for k in ["push", "push_add", "lift"]:
		if raw.has(k):
			i[k] = clampf(float(raw[k]), -20.0, 20.0)
	for k in ["knockdown", "power"]:
		if raw.has(k):
			i[k] = bool(raw[k])
	if raw.has("pull"):
		i.pull = clampf(float(raw.pull), 0.0, 6.0)   # 사슬낫: 맞으면 이만큼 앞까지 끌려간다
	if raw.has("reflected"):
		i.reflected = bool(raw.reflected)
	if raw.has("hits"):
		i.hits = clampi(int(raw.hits), 1, 10)
	if raw.get("throw") is Vector3:
		i.throw = (raw.throw as Vector3).limit_length(30.0)
	return i


## 내 공격이 상대 컴퓨터에서 어떻게 됐나
func _on_hit_result(m: Dictionary) -> void:
	var id := int(m.get("id", 0))
	if not _pending.has(id):
		return
	var p: Dictionary = _pending[id]
	_pending.erase(id)
	apply_result(player, puppet, p, m, _set_enemy_hp(int(m.get("hp", puppet.hp))))


## 내 캐릭터(player)의 공격 p {kind, info} 가 body 에게 어떻게 됐나 (m: 맞은 쪽 컴퓨터의 답). 2대2 도 같이 쓴다
static func apply_result(player: Player, body: NetDuelist, p: Dictionary, m: Dictionary, dmg: int) -> void:
	var r := str(m.get("r", "none"))
	if not (r in ["hit", "guard_broken", "wrong_guard", "thrown"]):
		player.hitstop_done = false   # 미리 멈췄는데 안 맞았다
	if m.get("far", false) and not player.dead:
		player.combat_event.emit("빗나감", Color(0.85, 0.85, 0.85))
		if p.kind == "grab":
			player._grab_result("none", body)
		return
	if r == "none" or player.dead:
		return
	if p.kind == "grab":
		player._grab_result(r, body)
		return
	var info: Dictionary = p.info
	var dir := body.global_position - player.global_position
	dir.y = 0
	dir = dir.normalized() if dir.length() > 0.01 else -player.global_transform.basis.z
	var mv := str(info.get("move", ""))
	var big := str(info.get("react", "")) == "stagger" or mv in ["special", "plunge"]
	if info.get("reflected", false):
		pass   # 방벽으로 되돌려 보낸 것: 내 칼은 그대로
	elif mv in ["special", "plunge"]:
		if r in ["hit", "guard_broken", "wrong_guard"]:
			player._on_hit_landed(true)
		if mv == "special":
			player.on_special_result(r, body)   # 낚아채기: 사슬이 걸렸으면 바로 벤다
	else:
		player._hit_result(r, info, dir, player._blade_tip.global_position)
	player.hitstop_done = false
	body.net_hit_fx(r, dmg, dir, big)


func _on_projectile_result(m: Dictionary) -> void:
	var r := str(m.get("r", "none"))
	var dmg := _set_enemy_hp(int(m.get("hp", puppet.hp)))
	player.on_projectile_result(r, {"move": str(m.get("m", "")), "damage": dmg}, puppet)
	if r in ["hit", "guard_broken", "wrong_guard"] and dmg > 0:
		puppet._spawn_number(dmg, false)


## 상대 체력을 받은 값으로. 줄어든 만큼을 돌려준다.
func _set_enemy_hp(v: int) -> int:
	var dmg := maxi(puppet.hp - v, 0)
	if v != puppet.hp and not puppet.dead:
		puppet.hp = clampi(v, 0, puppet.max_hp)
		puppet.hp_changed.emit(puppet.hp, puppet.max_hp)
	return dmg


# ---------------- 라운드 ----------------

func _on_local_died() -> void:
	if net.role == "host":
		_decide(false)
	else:
		net.send({"t": "died"})


## 방장만: 누가 이겼는지 정해서 알린다
func _decide(host_won: bool) -> void:
	if _decided:
		return
	_decided = true
	net.send({"t": "round", "host_won": host_won})
	_apply_round(host_won)


func _apply_round(host_won: bool) -> void:
	_decided = true
	if game.round_over:
		return
	var i_won := host_won == (net.role == "host")
	if i_won:
		puppet.net_die()
	game._on_round_end(i_won)


func _on_lost(reason: String) -> void:
	if not is_instance_valid(game):
		return
	game.on_online_lost(reason)
