class_name TeamMatch
extends Node
## 2대2 온라인 한 판 (라운드마다 새로 만든다. 자리와 연결은 TeamNet 이 들고 있다).
##
##  규칙은 1대1(NetMatch)과 같다: 맞는 쪽 컴퓨터가 막기·피하기로 정하고 결과를 돌려준다.
##  다른 점: 몸이 넷이고, 메시지마다 누가(f) 누구에게(to) / 누구를 노리고(tg) 있는지 자리 번호가 붙는다.
##    - 이 컴퓨터가 움직이는 몸(acts): 내 캐릭터, 방장이면 AI 도. 나머지는 NetDuelist (받은 대로)
##    - AI 는 방장 컴퓨터에서 싸우고, 누구를 노릴지는 TeamBrain 이 정한다
##  라운드: 한 팀이 모두 쓰러지면 방장이 결과를 정해 모두에게 알린다.

const SEND_EVERY := 3           # 물리 프레임(초당 120번) 세 번에 한 번 = 초당 40번

var game: Game
var net: Net
var team: TeamNet
var player: Player
var bodies: Array = [null, null, null, null]   # 자리 -> Fighter
var brain: TeamBrain
var started := false
var _decided := false
var _tick := 0
var _next_id := 1
var _pending := {}              # 보낸 "맞았는지 봐 줘": id -> {kind, info, from}
var _history := [[], [], [], []]   # 내가 움직이는 몸의 자리 기록 (NetMatch.far_in_history)
var _ai_state := ["", "", "", ""]
var conquest: Conquest          # 점령전이면 자리 규칙 (아니면 null)
var _key := ""                  # 이 장면이 몇 번째 경기의 몇 라운드인가 (NetMatch.token)
var left_seats := []            # 이번 라운드에 나간 사람 자리


func setup(g: Game, p: Player, list: Array) -> void:
	game = g
	player = p
	bodies = list
	for b in bodies:
		if b is NetDuelist:
			(b as NetDuelist).link = self


func _ready() -> void:
	net = Net.link()
	team = net.team
	_key = NetMatch.token()
	team.round_key = _key
	team.message.connect(_on_msg)
	team.snapshot.connect(_on_snap)
	team.seat_left.connect(_on_seat_left)
	team.ready_changed.connect(_try_start)
	net.disconnected.connect(_on_lost)
	player.attack_started.connect(func(kind: String): _send_player_attack.call_deferred(kind))
	player.charge_started.connect(func():
		_say(player, {"t": "charge"})
		_tell_ai(player, "charge"))
	player.feinted.connect(func():
		_say(player, {"t": "feint"})
		_tell_ai(player, "feint"))
	player.ult_event.connect(func(kind: String):
		_say(player, {"t": "ult", "k": kind})
		_tell_ai(player, "ult", kind))
	var ais := []
	for b in bodies:
		if not acts(b):
			continue
		var f := b as Fighter
		f.died.connect(_on_own_died.bind(f))
		f.emoted.connect(func(id: String):
			_say(f, {"t": "emo", "e": id})
			if f == player and player.opponent is Duelist and acts(player.opponent):
				(player.opponent as Duelist).on_target_emote(id))
		f.emote_stopped.connect(func(): _say(f, {"t": "emo", "e": ""}))
		f.skills.used.connect(_send_skill.bind(f))
		f.skills.ended.connect(_send_skill_end.bind(f))
		if f is Duelist:
			ais.append(f)
			f.attack_began.connect(_send_ai_attack.bind(f))
			f.ult_event.connect(func(kind: String): _say(f, {"t": "ult", "k": kind}))
	if not ais.is_empty():
		brain = TeamBrain.new()
		brain.name = "TeamBrain"
		add_child(brain)
		brain.setup_team(ais, bodies)
	if Conquest.on():
		conquest = Conquest.new()
		conquest.name = "Conquest"
		conquest.setup(self)
		add_child(conquest)
		if brain:
			brain.zone = conquest
		game.hud.set_conquest(conquest)
	for seat in team.gone:
		if team.gone[seat] == _key and not team.is_host():
			_on_seat_left(seat)   # 방장은 이미 이 라운드였다: 내가 불러오는 사이에 나갔다
	team.mark_ready(NetMatch.token())


## 이 컴퓨터가 움직이는 몸인가 (NetDuelist 가 아니면 그렇다)
func acts(b) -> bool:
	return b is Fighter and not (b is NetDuelist)


func judges(b) -> bool:
	return acts(b)


func body_at(v) -> Fighter:
	if not (v is int) or v < 0 or v >= bodies.size() or not is_instance_valid(bodies[v]):
		return null
	return bodies[v]


## 상대가 쓴 시간 감속이 걸리는, 이 컴퓨터가 움직이는 몸들
func affected(by: NetDuelist, reach: float) -> Array:
	var out := []
	for b in UltKit.foes(by, reach + 1.0):
		if acts(b):
			out.append(b)
	return out


func _try_start() -> void:
	if started or not _live() or not team.is_host() or not team.all_ready(NetMatch.token()):
		return
	_out({"t": "go", "k": NetMatch.token()})
	_go()


func _go() -> void:
	if started:
		return
	started = true
	game.start_online_round()


# ---------------- 보내기 ----------------

## 연결이 막 끊겼거나 방으로 돌아가는 참이면 보내지 않는다 (다음 장면을 불러오는 몇 화면 동안)
func _live() -> bool:
	return Net.online and is_instance_valid(team)


func _out(m: Dictionary) -> void:
	if _live():
		team.send(m)


func _out_fast(s: Array) -> void:
	if _live():
		team.send_fast(s)


## 이 몸이 한 일을 모두에게 알린다. tg: 지금 노리는 상대 (다른 화면에서 이 몸이 그쪽으로 던지고 벤다)
func _say(f: Fighter, m: Dictionary) -> void:
	m.f = f.seat
	var t: Node3D = player.opponent if f == player else (f as Duelist).target
	if t is Fighter and is_instance_valid(t) and not m.has("tg"):
		m.tg = (t as Fighter).seat
	_out(m)


func _physics_process(_delta: float) -> void:
	_tick += 1
	_watch_ai()
	if _tick % SEND_EVERY != 0:
		return
	var now := Net.now_ms()
	for b in bodies:
		if not is_instance_valid(b) or not acts(b):
			continue
		var f := b as Fighter
		var p := f.global_position
		var v := f.velocity
		var h: Array = _history[f.seat]
		h.append([now, p])
		while h.size() > 2 and float(h[0][0]) < now - NetMatch.HISTORY_MS:
			h.pop_front()
		_out_fast(["q", f.seat, p.x, p.y, p.z, v.x, v.y, v.z, f.rotation.y, f.is_on_floor(),
				f.sm.state, f.guard_dir, f.hp, f.get("stamina"), f.get("gauge"), now])


func _process(_delta: float) -> void:
	if game.fighting and not game.round_over and is_instance_valid(player) and not player.dead:
		player.controls_enabled = game.hud.menu_kind() == ""


func _send_player_attack(kind: String) -> void:
	if not is_instance_valid(player):
		return
	var wind := 0.0
	if player._attack_phase == "windup" or (player.sm.state == "special" and player._sp_phase == "windup"):
		wind = maxf(player._attack_timer, 0.0)
	var m := {"t": "atk", "m": kind, "w": wind}
	if kind == "charge":
		m.lv = player._charge_level
	_say(player, m)
	_tell_ai(player, "attack", kind)


func _send_ai_attack(move: String, wind: float, d: Duelist) -> void:
	_say(d, {"t": "atk", "m": move, "w": wind})
	_tell_ai(d, "attack", move)


## AI 가 휘두르려다 그만둔 것(속임수, 피하기, 막기)을 다른 화면에도: 준비하던 상태가 휘두르기 없이 끝났다
func _watch_ai() -> void:
	for b in bodies:
		if not (b is Duelist) or not is_instance_valid(b) or not acts(b):
			continue
		var d := b as Duelist
		var was: String = _ai_state[d.seat]
		if was == "windup" and d.state not in ["windup", "strike", "stagger", "dead"]:
			_say(d, {"t": "feint"})
			_tell_ai(d, "feint")
		_ai_state[d.seat] = d.state


## by 가 공격·속임수를 했다: by 를 상대하던 AI 들이 보고 반응한다 (방장)
func _tell_ai(by: Fighter, what: String, kind := "") -> void:
	for b in bodies:
		if not (b is Duelist) or not is_instance_valid(b) or not acts(b) or (b as Duelist).target != by:
			continue
		var d := b as Duelist
		match what:
			"attack": d.on_target_attack(kind)
			"charge": d.on_target_charge()
			"feint": d.on_target_feint()
			"ult": d.on_target_ult_event(kind)


func _send_skill(skill: String, f: Fighter) -> void:
	if not is_instance_valid(f):
		return
	var m := {"t": "sk", "s": skill}
	match skill:
		"decoy":
			m.p = _arr(f.global_position)
			m.y = f.rotation.y
		"grapple":
			m.p = _arr(player.grapple_aim_point if f == player else (f as Duelist)._grap_point)
		"rewind":
			var run: RewindRun = player.rewind_run if f == player else (f as Duelist)._rw
			if run != null:
				m.p = _arr(run.dest())
		"mark":
			if f == player:
				var t := player._mark_target()
				if t is Fighter:
					m.tg = (t as Fighter).seat
		"swap":
			m.p = _arr(f.global_position)
			var t: Fighter = player.swap_target if f == player else (f as Duelist).target
			m.tg = t.seat
			if acts(t):
				m.q = _arr(t.global_position)   # 둘 다 이 컴퓨터에 있다: 바로 바뀐다 (다른 화면은 효과만)
		"barricade":
			m.merge(NetMatch.wall_msg(f.skill_wall))
	_say(f, m)


static func _arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _send_skill_end(sk: String, f: Fighter) -> void:
	if sk == "mark":
		_say(f, {"t": "sk", "s": "mark_end"})
	elif sk == "sprint":
		_say(f, {"t": "sk", "s": "sprint_off"})
	elif sk == "cloak":
		_say(f, {"t": "sk", "s": "cloak_off"})
	elif sk == "barricade":
		_say(f, {"t": "sk", "s": "wall_off"})


## 다른 컴퓨터의 사람이 세운 벽을 이 컴퓨터의 몸이 쳤다 (SkillWall.take_hit)
func send_wall_hit(owner_body: Fighter, dmg: int) -> void:
	_out({"t": "wh", "f": player.seat, "to": owner_body.seat, "d": dmg})


## 흡혈(변칙 규칙): 이 컴퓨터의 몸 victim 이 맞은 만큼, 때린 by 가 자기 컴퓨터에서 체력을 되찾는다
func send_drain(victim: Fighter, by: NetDuelist, dmg: int) -> void:
	_out({"t": "drain", "f": victim.seat, "to": by.seat, "d": dmg})


## by 가 aim 과 자리를 바꾸자고 했다. aim 이 이 컴퓨터의 몸이면 정해서 답한다 (NetMatch._on_swap 과 같은 규칙)
func _on_swap(m: Dictionary, by: NetDuelist, aim: Fighter) -> void:
	var to := NetMatch.vec(m.get("p"))
	if aim == null or by.is_ally(aim) or not to.is_finite():
		return
	if not acts(aim):
		var q := NetMatch.vec(m.get("q"))
		if q.is_finite():
			SkillSwap.fx(game, to, q)
		return
	var from := aim.global_position
	var ok := started and not game.round_over and to.distance_to(by.global_position) < 8.0 and aim.can_be_swapped()
	if ok:
		aim.swap_to(to, by)
		SkillSwap.fx(game, to, from)
		if aim == player:
			player.combat_event.emit("자리가 바뀌었다!", SkillSwap.COLOR)
	_out({"t": "swr", "f": aim.seat, "to": by.seat, "ok": ok, "p": _arr(from)})


func _on_swap_answer(m: Dictionary, by: NetDuelist) -> void:
	var me := body_at(m.get("to"))
	var to := NetMatch.vec(m.get("p"))
	var ok := bool(m.get("ok", false)) and to.is_finite()
	if me == null or me.dead or game.round_over:
		return
	if not acts(me):
		if ok:
			SkillSwap.fx(game, me.global_position, to)   # 남들끼리 바뀌었다: 보이기만
		return
	if ok:
		var from := me.global_position
		me.swap_to(to, by)
		SkillSwap.fx(game, from, to)
	me.call("swap_done", ok)


## 내가 움직이는 몸의 칼이 다른 컴퓨터의 몸에 닿았다 (NetDuelist.take_hit / take_grab)
func send_hit(kind: String, info: Dictionary, body: NetDuelist, attacker: Node3D) -> void:
	var id := _next_id
	_next_id += 1
	var clean := NetMatch.clean_info(info)
	var by := attacker as Fighter
	var predicted: bool = by == player and kind == "hit" and NetMatch.looks_open(body) and not info.get("reflected", false)
	_pending[id] = {"kind": kind, "info": clean, "from": by.seat}
	_out({"t": "hit", "f": by.seat, "to": body.seat, "id": id, "k": kind, "i": clean,
			"at": _arr(body.global_position), "vd": body.view_delay()})
	if predicted:
		player._on_hit_landed(str(clean.get("react", "")) == "stagger" or str(clean.get("move", "")) in ["special", "plunge"])
		player.hitstop_done = true


## 다른 사람이 던진 것(내 화면에 그린 것)이 내가 움직이는 몸에 닿은 결과
func send_projectile_result(result: String, info: Dictionary, thrower: NetDuelist, body: Node3D) -> void:
	_out({"t": "pres", "f": (body as Fighter).seat, "to": thrower.seat, "r": result, "m": str(info.get("move", "")),
			"d": roundi(float(info.get("damage", 0)) * (Duelist.HALF_BLOCK if result == "wrong_guard" else 1.0)) if UltKit.landed(result) else 0, "hp": (body as Fighter).hp})


# ---------------- 받기 ----------------

func _on_snap(s: Array) -> void:
	var b := body_at(s[1]) as NetDuelist
	if b == null or b.dead:
		return
	if _revives() and int(s[12]) <= 0:
		return   # 쓰러졌을 때 보낸 것이 다시 나온 뒤에 늦게 왔다 (쓰러짐은 "died" 로 온다)
	var before := b.hp
	b.apply_snapshot(Vector3(float(s[2]), float(s[3]), float(s[4])), Vector3(float(s[5]), float(s[6]), float(s[7])),
			float(s[8]), bool(s[9]), str(s[10]), str(s[11]), int(s[12]), float(s[13]), float(s[14]), float(s[15]))
	if b.hp < before:
		b.net_hurt(before - b.hp)


func _on_msg(m: Dictionary) -> void:
	match str(m.t):
		"go":
			if str(m.get("k", "")) == NetMatch.token():
				_go()
			return
		"round":
			_apply_round(clampi(int(m.get("w", 0)), 0, 1))
			return
		"zone":
			if conquest:
				conquest.receive(m)
			return
	var by := body_at(m.get("f")) as NetDuelist   # 이 소식을 보낸 몸 (늘 다른 컴퓨터 것)
	if by == null:
		return
	var aim := body_at(m.get("tg"))
	if aim != null and not by.is_ally(aim):
		by.target = aim
	match str(m.t):
		"atk":
			var extra := {}
			if m.has("lv"):
				extra.lv = clampf(float(m.lv), 0.0, 1.0)
			var kind := str(m.get("m", "slash1"))
			by.net_attack(kind, clampf(float(m.get("w", 0.4)), 0.0, 3.0), extra)
			_tell_ai(by, "attack", kind)
		"charge":
			by.net_charge()
			_tell_ai(by, "charge")
		"feint":
			by.net_feint()
			_tell_ai(by, "feint")
		"ult":
			var k := str(m.get("k", ""))
			if k in ["release", "orbit_fire"]:
				by.net_ult(k)
				_tell_ai(by, "ult", k)
		"sk":
			var sk := str(m.get("s", ""))
			if sk in NetDuelist.SKILL_MSGS:
				by.net_skill(sk, m)
				if sk == "swap":
					_on_swap(m, by, aim)
		"emo":
			var e := str(m.get("e", ""))
			by.show_emote(e)
			if aim is Duelist and acts(aim):
				(aim as Duelist).on_target_emote(e)
		"swr":
			_on_swap_answer(m, by)
		"drain":
			var biter := body_at(m.get("to"))
			if biter != null and acts(biter) and not biter.is_ally(by) and not game.round_over:
				biter.drain(clampi(int(m.get("d", 0)), 0, 999))
		"wh":
			var own := body_at(m.get("to"))
			if own != null and acts(own) and is_instance_valid(own.skill_wall):
				own.skill_wall.hurt(clampi(int(m.get("d", 0)), 0, 999), own.global_position - by.global_position)
		"hit":
			_on_hit_request(m, by)
		"res":
			_on_hit_result(m, by)
		"pres":
			_on_projectile_result(m, by)
		"died":
			by.net_die()
			_check_round()
		"up":
			var p = m.get("p")
			if conquest and p is Array and p.size() == 3:
				conquest.net_up(by, Vector3(float(p[0]), float(p[1]), float(p[2])), float(m.get("y", 0.0)))


func _on_hit_request(m: Dictionary, by: NetDuelist) -> void:
	var me := body_at(m.get("to"))
	if me == null or not acts(me):
		return
	var out := {"t": "res", "f": me.seat, "to": by.seat, "id": int(m.get("id", 0)), "r": "none"}
	var info := NetMatch._sanitize(m.get("i", {}))
	var before := me.hp
	if started and not game.round_over and not me.dead and not by.dead and not me.is_ally(by) and not info.is_empty():
		if _was_far(m.get("at"), float(m.get("vd", 0.0)), me.seat, by.seat):
			out.far = true
		else:
			out.r = me.take_grab(info, by) if str(m.get("k", "")) == "grab" else me.hit_by(info, by)
			by._hit_done = true
	out.d = maxi(before - me.hp, 0)
	out.hp = me.hp
	_out(out)


## 공격한 쪽이 본 자리(at)와 맞은 몸의 최근 자리 기록을 견준다 (NetMatch.was_far 와 같은 규칙)
func _was_far(at, view_delay: float, me: int, by: int) -> bool:
	if not (at is Array) or at.size() != 3:
		return false
	var window := clampf(team.ping_between(me, by) + clampf(view_delay, 0.0, 200.0) + 80.0, NetMatch.WINDOW_MIN, NetMatch.WINDOW_MAX)
	return NetMatch.far_in_history(_history[me], Vector3(float(at[0]), float(at[1]), float(at[2])), Net.now_ms(), window)


func _on_hit_result(m: Dictionary, body: NetDuelist) -> void:
	var id := int(m.get("id", 0))
	if not _pending.has(id) or int(_pending[id].from) != int(m.get("to", -1)):
		return
	var p: Dictionary = _pending[id]
	_pending.erase(id)
	var dmg := clampi(int(m.get("d", 0)), 0, 999)
	_set_hp(body, int(m.get("hp", body.hp)))
	var me := body_at(p.from)
	if me == player:
		_count_mine(dmg)
		NetMatch.apply_result(player, body, p, m, dmg)
	elif me is Duelist and acts(me):
		var r := str(m.get("r", "none"))
		(me as Duelist).net_result(p.kind, r, p.info, body)
		if r != "none" and p.kind != "grab":
			var dir := body.global_position - me.global_position
			dir.y = 0
			body.net_hit_fx(r, dmg, dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD, str(p.info.get("react", "")) == "stagger")


func _on_projectile_result(m: Dictionary, body: NetDuelist) -> void:
	var me := body_at(m.get("to"))
	if me == null or not acts(me):
		return
	var r := str(m.get("r", "none"))
	var dmg := clampi(int(m.get("d", 0)), 0, 999)
	_set_hp(body, int(m.get("hp", body.hp)))
	me.call("on_projectile_result", r, {"move": str(m.get("m", "")), "damage": dmg}, body)
	if me == player:
		_count_mine(dmg)
		if dmg > 0:
			body._spawn_number(dmg, false)


func _count_mine(dmg: int) -> void:
	if dmg > 0:
		game.stats.dealt += dmg
		game.stats.hits += 1


func _set_hp(body: NetDuelist, v: int) -> void:
	if v != body.hp and not body.dead:
		body.hp = clampi(v, 0, body.max_hp)
		body.hp_changed.emit(body.hp, body.max_hp)


# ---------------- 쓰러짐, 라운드 ----------------

func _on_own_died(f: Fighter) -> void:
	_say(f, {"t": "died"})
	if f == player and not game.round_over:
		game.on_team_down()
	_check_round()


## 경기 도중 나간 사람: 이 라운드는 쓰러진 것으로 친다 (다음 라운드부터 AI 가 대신).
## 방장이 앞 라운드에 있을 때 나갔으면 이 라운드에는 벌써 AI 가 앉아 있다. 그때 쓰러뜨리면
## 내 화면에서만 죽은 몸이 되어 서로 때릴 수 없고, 라운드가 끝나지 않는다
func _on_seat_left(seat: int) -> void:
	if left_seats.has(seat) or team.gone.get(seat, _key) != _key:
		return
	left_seats.append(seat)
	var b := body_at(seat)
	if b == null:
		return
	game.hud.show_event("%s 님이 나갔어요. 다음 라운드부터 AI가 대신해요" % (b as Duelist).get_meta("title", "친구"), Color(1.0, 0.75, 0.45))
	if b is NetDuelist:
		(b as NetDuelist).net_die()
	_check_round()


func _alive(t: int) -> int:
	var n := 0
	for b in bodies:
		if is_instance_valid(b) and not b.dead and TeamNet.team_of(b.seat) == t:
			n += 1
	return n


## 쓰러진 사람이 이 판에서 다시 나오나
func _revives() -> bool:
	return conquest != null


## 방장만: 한 팀이 모두 쓰러졌으면 결과를 정해 알린다
func _check_round() -> void:
	if conquest:
		return   # 점령전은 쓰러져도 다시 나온다 (Conquest 가 끝을 정한다)
	for t in 2:
		if _alive(t) == 0:
			end_round(1 - t)
			return


## 방장만: 이긴 팀을 정해 모두에게 알린다
func end_round(winner: int) -> void:
	if not _live() or not team.is_host() or _decided:
		return
	_out({"t": "round", "w": winner})
	_apply_round(winner)


## 내가 움직이는 몸이 다시 나왔다 (점령전)
func said_up(f: Fighter, at: Vector3, yaw: float) -> void:
	_history[f.seat].clear()
	_say(f, {"t": "up", "p": _arr(at), "y": yaw})


func _apply_round(winner: int) -> void:
	if _decided:
		return
	_decided = true
	for b in bodies:
		if conquest:
			if b is Duelist and is_instance_valid(b) and b.dead and TeamNet.team_of(b.seat) == winner:
				(b as Duelist).revive(b.global_position, b.rotation.y)   # 승리 동작을 할 수 있게 일으킨다
		elif is_instance_valid(b) and TeamNet.team_of(b.seat) != winner and b is NetDuelist:
			(b as NetDuelist).net_die()
		if b is Duelist and is_instance_valid(b):
			(b as Duelist).active = false
	if not game.round_over:
		game._on_round_end(winner == TeamNet.team_of(player.seat))


func _on_lost(reason: String) -> void:
	if is_instance_valid(game):
		game.on_online_lost(reason)
