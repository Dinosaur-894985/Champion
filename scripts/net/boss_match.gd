class_name BossMatch
extends TeamMatch
## 친구와 함께 하는 보스전 한 판 (2~4명, 혼자 시작해도 된다). 방과 연결, 친구 몸을 맞추는 것은 2대2(TeamMatch)와 같다.
##  다른 점: 모두 한편이고 빈자리에 AI 가 앉지 않는다. 상대는 보스 하나 (BossNet 이 맞춘다).
##  쓰러지면 친구가 곁에 3초 서 있어 일으켜 준다. 아무도 못 오면 25초 뒤에 혼자 일어나고, 단계가 바뀌면 모두 일어난다.
##  모두 한꺼번에 쓰러져 있으면 진다 (방장이 정한다).

const SAVE_TIME := 3.0           # 한 사람이 일으키는 데 걸리는 시간 (둘이면 반)
const SAVE_R := 2.6
const ALONE := 25.0              # 이만큼 지나면 혼자 일어난다
const BACK_HP := 0.5
const SAFE := 2.5                # 일어난 직후 다치지 않는 시간

var fight: BossFight
var boss_net: BossNet
var saving := {}                 # 쓰러진 자리 -> 얼마나 일으켰나 (0~1)
var down_for := {}               # 쓰러진 자리 -> 쓰러져 있은 시간
var _ghosts := {}                # 자리 -> 그 친구가 노리는 곳


func setup_fight(f: BossFight) -> void:
	fight = f
	boss_net = BossNet.new()
	boss_net.name = "BossNet"
	boss_net.setup(f.boss, self, Net.link().team.is_host())
	add_child(boss_net)
	boss_net.pickup.connect(f.put_pickup)
	f.boss.phase_changed.connect(func(_p: int): _get_up(1.0))
	f.boss.died.connect(func(): _decided = true)


func _ready() -> void:
	super._ready()
	team.boss_state.connect(func(s: Array):
		if not boss_net.host:
			boss_net.got_state(s))
	for b in bodies:
		if b is NetDuelist:
			var g := BossGhost.new()
			g.name = "Aim%d" % b.seat
			game.add_child(g)
			g.global_position = fight.boss.global_position
			b.target = g
			_ghosts[b.seat] = g


func to_host(m: Dictionary) -> void:
	m.merge({"t": "bhit", "f": player.seat, "to": team.seat_of(TeamNet.HOST)})
	_out(m)


## 내가 노리는 약점의 자리도 함께 보낸다 (친구 화면에서 내 칼과 화살이 그쪽으로 가게)
func _say(f: Fighter, m: Dictionary) -> void:
	if f == player and is_instance_valid(player.opponent):
		m.ap = _arr(player.opponent.global_position)
	super._say(f, m)


func _on_msg(m: Dictionary) -> void:
	match str(m.t):
		"bev":
			if not boss_net.host:
				boss_net.got_event(m)
			return
		"bhit":
			if boss_net.host and started and not game.round_over:
				boss_net.from_guest(m, int(m.get("f", -1)))
			return
		"up":
			var b := body_at(m.get("f")) as NetDuelist
			var at := NetMatch.vec(m.get("p"))
			if b and at.is_finite() and not left_seats.has(b.seat):
				_up(b.seat)
				b.net_revive(at, float(m.get("y", 0.0)))
				b.safe_t = SAFE
				_rise_fx(b)
			return
	var ap := NetMatch.vec(m.get("ap"))
	if ap.is_finite() and _ghosts.has(m.get("f")):
		_ghosts[m.f].global_position = ap
	super._on_msg(m)


func _revives() -> bool:
	return true


# ---------------- 쓰러짐과 일으키기 ----------------

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	for b in bodies:
		if not is_instance_valid(b):
			continue
		b.safe_t = maxf(b.safe_t - delta, 0.0)
		if not b.dead or left_seats.has(b.seat) or not started or game.round_over:
			continue
		var n := helpers(b)
		down_for[b.seat] = float(down_for.get(b.seat, 0.0)) + delta
		var k := float(saving.get(b.seat, 0.0)) + (delta * n / SAVE_TIME if n > 0 else -delta * 0.35)
		saving[b.seat] = clampf(k, 0.0, 1.0)
		if b == player and (saving[b.seat] >= 1.0 or down_for[b.seat] >= ALONE):
			_get_up(BACK_HP)


## 쓰러진 b 를 일으키고 있는 사람 수
func helpers(b: Fighter) -> int:
	var n := 0
	for o in bodies:
		if is_instance_valid(o) and not o.dead:
			var d: Vector3 = o.global_position - b.global_position
			if absf(d.y) < 2.2 and Vector2(d.x, d.z).length() < SAVE_R:
				n += 1
	return n


func _up(seat: int) -> void:
	saving.erase(seat)
	down_for.erase(seat)


## 내가 다시 일어난다
func _get_up(part: float) -> void:
	if not player.dead or game.round_over or not _live():
		return
	_up(player.seat)
	var at := player.global_position
	player.revive(at, player.rotation.y)
	player.hp = maxi(1, roundi(player.max_hp * part))
	player.hp_changed.emit(player.hp, player.max_hp)
	player.safe_t = SAFE
	said_up(player, at, player.rotation.y)
	_rise_fx(player)
	game.on_team_up()
	game.hud.show_event("다시 일어났다!", Color(0.55, 1.0, 0.7))


func _rise_fx(b: Fighter) -> void:
	SkillFx.sigil(game, b.global_position + Vector3.UP * 0.06, UiStyle.ME, 1.6, 0.9)
	SkillFx.ring(game, b.global_position + Vector3.UP * 0.1, UiStyle.ME, 2.0, 0.45)
	Audio.play("rewind_end", b.global_position)


func _on_own_died(f: Fighter) -> void:
	_say(f, {"t": "died"})
	_watch_someone()
	if f == player and not game.round_over and game.mate:
		game.on_team_down()
	_check_round()


func _process(delta: float) -> void:
	super._process(delta)
	if player.dead:
		_watch_someone()


## 쓰러져 있는 동안 볼 친구 (보던 친구가 쓰러지면 다른 친구로)
func _watch_someone() -> void:
	if is_instance_valid(game.mate) and not game.mate.dead:
		return
	for b in bodies:
		if b != player and is_instance_valid(b) and not b.dead:
			game.mate = b
			game.hud.set_spectating_name("%s 보는 중" % b.get_meta("title", "친구"))
			return


func _on_seat_left(seat: int) -> void:
	if left_seats.has(seat) or team.gone.get(seat, _key) != _key:
		return
	left_seats.append(seat)
	_up(seat)
	var b := body_at(seat)
	if b == null:
		return
	game.hud.show_event("%s 님이 나갔어요. %s" % [b.get_meta("title", "친구"), BossBook.of(fight.kind).weaker], Color(1.0, 0.75, 0.45))
	if b is NetDuelist:
		(b as NetDuelist).net_die()
	if boss_net.host and not fight.boss.dead:
		boss_net.forget(seat)
		fight.boss.set_party(people())
	_check_round()


## 아직 방에 있는 사람 수
func people() -> int:
	return bodies.filter(func(b): return is_instance_valid(b) and not left_seats.has(b.seat)).size()


# ---------------- 끝 ----------------

## 방장: 모두 쓰러졌으면 진다
func _check_round() -> void:
	if started and not _decided and bodies.all(func(b): return not is_instance_valid(b) or b.dead):
		end_round(1)


func _apply_round(_winner: int) -> void:
	if _decided:
		return
	_decided = true
	fight.lose()
