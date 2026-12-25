class_name Boss
extends Node3D
## 거대 보스들이 함께 쓰는 바탕: 체력과 단계 눈금, 약점(BossSeal), 휘청임, 올라탄 사람, 눈빛, 함께 하는 보스전 맞추기.
## 어떻게 움직이고 공격하는지는 보스마다 따로 있다: Colossus(묶인 거상, 땅), Imugi(묶인 이무기, 하늘).
## 이름·맵·메뉴 글은 BossBook 의 표에 있다.

signal hp_changed(hp: int, max_hp: int)
signal phase_changed(phase: int)
signal announce(text: String, color: Color, big: bool)
signal downed(seconds: float)
signal seal_broken(seal: BossSeal)
signal died
signal dealt(amount: int)       # 이 컴퓨터의 사람이 보스에게 준 피해
signal aimed(who: Node3D)        # 노리는 사람이 바뀌었다 (함께 하는 보스전)

const ORANGE := Color(1.0, 0.62, 0.25)
## 함께 싸우는 사람 수에 맞춘 값. hp: 체력, damage: 아픈 정도, poise: 휘청임이 쌓이는 빠르기, gap: 공격 사이 쉬는 시간.
## 거상은 한 번에 한 사람을 노리므로 사람이 많을수록 저마다 편해진다 → 체력만이 아니라 더 바쁘고 아프게.
## 몇 명이든 걸리는 시간과 한 사람이 쓰러지는 횟수가 비슷하도록 봇으로 재서 맞췄다 (tests/boss_sim.gd people=)
const PARTY := {
	1: {"hp": 1.0, "damage": 1.0, "poise": 1.0, "gap": 1.0},
	2: {"hp": 1.8, "damage": 1.05, "poise": 0.7, "gap": 0.85},
	3: {"hp": 2.6, "damage": 1.1, "poise": 0.55, "gap": 0.74},
	4: {"hp": 3.6, "damage": 1.2, "poise": 0.45, "gap": 0.65},
}
const NET_STATES := ["bound", "idle", "attack", "flinch", "down", "rise", "dead"]
const ULT_BONUS := 1.8           # 필살기는 약점에 더 깊이 박힌다 (한 사람용 피해라 거상에겐 약하다)
const POISE := 100.0

# 보스마다 다른 것 (_init 에서 정한다)
var kind := ""                   # BossBook 의 이름
var tune := {}                   # 난이도 표: hp, damage, wind(예고), gap(쉬는 시간), down(쓰러져 있는 시간)
var gates := {1: 0.70, 2: 0.36, 3: 0.0}   # 이 단계에서 체력이 여기까지 깎이면 다음 단계로
var armor := 0.16                # 갑옷에 맞았을 때 피해 배율
var cools := {}                  # 공격 이름 -> 다시 쓰기까지 쉬는 시간
var moves := [""]                # 공격 이름들 (온라인에서 번호로 보낸다)
var who := "보스"                # 짧은 이름과 알림 글
var weak_say := ""               # 휘청였을 때: weak_say
var rig: BossRig

var arena: Arena
var target: Node3D
var level := "normal"
var weapon := "hammer"           # 맞았을 때 나는 소리가 묵직하게
var damage_mult := 1.0
var max_hp := 2800
var hp := 2800
var phase := 1
var active := false
var dead := false
var poise := 0.0                 # 다 차면 휘청이며 무릎 꿇는다
var state := "bound"             # bound, idle, attack, down, rise, dead
var attack := ""
var seals := {}
var party := 1                   # 함께 싸우는 사람 수
var net: BossNet                 # 함께 하는 보스전이면 화면을 맞추는 것 (혼자면 null)
var puppet := false              # 방장이 보낸 대로만 움직인다 (손님 화면)
var replaying := false           # 방장이 한 일을 그대로 옮기는 중
var stats := {"seals": 0, "topples": 0, "lured": 0}
var _t := 0.0                    # 지금 상태에 머문 시간
var _step := 0                   # 공격의 몇 번째 마디
var _side := "r"
var _gap := 1.2
var _last := ""
var _cd := {}
var _rate := 6.0
var _aim := Vector3.ZERO
var _vel := Vector3.ZERO
var _hit := {}                   # 이번 휘두르기에 이미 맞은 사람
var _mark: BossMark
var _down_len := 9.0
var _after := Callable()
var _ride := 0.0
var _hit_frame := {}
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _beam_end := Vector3.ZERO
var _beam_tick := 0.0
var _beam_heat := {}
var _beam_snd: AudioStreamPlayer3D
var _sweep_a := 0.0
var _breath := 0.0
var _rng := RandomNumberGenerator.new()
var _dead_parts := []

func setup(a: Arena, who: Node3D, difficulty: String, people := 1) -> void:
	arena = a
	target = who
	level = difficulty if tune.has(difficulty) else "normal"
	party = clampi(people, 1, 4)
	max_hp = int(tune[level].hp * float(PARTY[party].hp))
	hp = max_hp
	damage_mult = float(tune[level].damage) * float(PARTY[party].damage)


func _make_beam() -> void:
	_beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.11
	c.bottom_radius = 0.17
	c.height = 1.0
	c.radial_segments = 10
	c.rings = 1
	_beam.mesh = c
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = Color(1.0, 0.93, 0.74)
	_beam_mat.emission_enabled = true
	_beam_mat.emission = Color(1.0, 0.80, 0.45)
	_beam_mat.emission_energy_multiplier = 1.6
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 하얀 심지 둘레의 뜨거운 빛 (겹쳐 더하는 색, 두 겹)
	for l in [[2.0, 0.75], [3.4, 0.35]]:
		var halo := MeshInstance3D.new()
		halo.mesh = c
		halo.scale = Vector3(l[0], 1.0, l[0])
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.albedo_color = Color(1.0, 0.36, 0.08, l[1])
		halo.material_override = hm
		_beam.add_child(halo)
	_beam.visible = false
	_beam.top_level = true
	add_child(_beam)


## 지금 때릴 수 있는 약점들
func open_seals() -> Array:
	return seals.values().filter(func(s): return s.open)


## p 에서 노리기 좋은 약점 (화면 가운데에 가까운 쪽)
func best_seal(eye: Vector3, look: Vector3) -> BossSeal:
	var best: BossSeal = null
	var best_s := -INF
	for s in open_seals():
		var to: Vector3 = s.center() - eye
		var v := look.dot(to.normalized()) * 4.0 - to.length() * 0.12
		if v > best_s:
			best_s = v
			best = s
	return best


## 방장: 거상이 한 일을 손님들에게 알린다. 손님은 play_net 으로 같은 때에 똑같이 한다
func tell(what: String, args := []) -> void:
	if net and not puppet and not dead:
		net.tell(what, args)


func _announce(text: String, color: Color, big: bool) -> void:
	announce.emit(text, color, big)
	tell("say", [text, color, big])


func _sound(snd: String, at: Vector3, vol := 0.0, pitch := 1.0) -> void:
	Audio.play(snd, at, vol, pitch)
	tell("snd", [snd, at, vol, pitch])


## 바닥 표시. kind: disc(자리, 반지름, 초) / sector(자리, 방향, 반지름, 반각, 초, 색, 안쪽) / line(자리, 방향, 길이, 폭, 초)
func _put_mark(kind: String, a: Array) -> void:
	_mark = _make_mark(kind, a)
	tell("mark", [kind, a])


func _make_mark(kind: String, a: Array) -> BossMark:
	match kind:
		"disc":
			return BossMark.disc(get_parent(), a[0], a[1], a[2])
		"sector":
			return BossMark.sector(get_parent(), a[0], a[1], a[2], a[3], a[4], a[5], a[6])
	return BossMark.line(get_parent(), a[0], a[1], a[2], a[3], a[4])


## 방장: 손님이 약점이나 갑옷을 때렸다. 피해는 때린 쪽이 셈한 값
func net_hit(id: String, amount: int, heavy: bool) -> void:
	if dead or state == "bound":
		return
	if id == "":
		_lose(amount)
		return
	var s: BossSeal = seals.get(id)
	if s and s.open:
		s.flash()
		_wound(s, amount, heavy)


## 사람이 나갔다: 남은 사람 수에 맞게 체력을 같은 비율로 줄인다
func set_party(n: int) -> void:
	n = clampi(n, 1, 4)
	tell("party", [n])
	var k := float(PARTY[n].hp) / float(PARTY[party].hp)
	party = n
	max_hp = int(tune[level].hp * float(PARTY[n].hp))
	damage_mult = float(tune[level].damage) * float(PARTY[n].damage)
	hp = clampi(roundi(hp * k), 1, max_hp)
	for s in seals.values():
		s.max_hp = roundi(s.max_hp * k)
		s.hp = roundi(s.hp * k)
	hp_changed.emit(hp, max_hp)


## 노릴 사람을 고른다: 가까울수록, 한동안 안 노린 사람일수록. 혼자면 늘 그 사람
func _pick_target() -> void:
	if puppet or arena.fighters.size() <= 1:
		return
	var folk := BossDebris.everyone(arena)
	if folk.is_empty():
		return
	var w := []
	var total := 0.0
	for f in folk:
		var v := 1.0 / (6.0 + _flat_to(f.global_position).length())
		if f == target:
			v *= 0.35
		w.append(v)
		total += v
	var r := _rng.randf() * total
	for i in folk.size():
		r -= w[i]
		if r <= 0.0 or i == folk.size() - 1:
			if folk[i] != target:
				target = folk[i]
				aimed.emit(target)
			return


func seal_hit(s: BossSeal, info: Dictionary, dir: Vector3, attacker: Node3D) -> String:
	if dead or state == "bound" or _twice(info, attacker):
		return "none"
	if attacker and attacker.get("net_puppet") == true:
		return "hit"   # 친구의 공격은 친구 컴퓨터가 셈해서 보낸다
	var dmg := float(info.get("damage", 5)) * s.mult
	if s.skills.is_marked():
		dmg *= s.skills.consume_mark()
		SkillVfx.mark_burst(get_parent(), s.center())
		Audio.play("mark_burst", s.center())
	if info.has("knockdown"):
		dmg *= ULT_BONUS
	var heavy: bool = info.get("react", "") == "stagger"
	s.flash()
	var out := s.face()
	Fx.sparks(get_parent(), s.center() + out * 0.3, out, 26 if heavy else 16, Color(1.0, 0.72, 0.35))
	Fx.impact(get_parent(), s.center() + out * 0.3, out + Vector3.UP * 0.4, Color(1.0, 0.60, 0.25), 16 if heavy else 9)
	Audio.play("hit_hammer" if heavy else "pillar_crack", s.center(), 0.0, 1.25)
	var amount := maxi(1, roundi(dmg))
	DamageNumber.spawn(s, s.center() + out * 0.5 + Vector3.UP * 0.4, amount, heavy)
	dealt.emit(amount)
	if puppet:
		net.send_hit(s.id, amount, heavy)
	else:
		_wound(s, amount, heavy)
	return "hit"


func _wound(s: BossSeal, amount: int, _heavy: bool) -> void:
	_lose(amount)
	if s.max_hp > 0 and not dead and not s.broken:
		s.hp = maxi(s.hp - amount, 0)
		if s.hp <= 0 and state != "rise":
			_break_seal(s)


func part_hit(p: BossRig.Part, info: Dictionary, dir: Vector3, attacker: Node3D) -> String:
	if dead or state == "bound":
		return "none"
	if attacker and attacker.get("net_puppet") == true:
		return "hit"
	# 봉인 바로 옆 갑옷을 때렸으면 봉인에 맞은 것으로 친다 (작은 약점에 너무 깐깐하지 않게)
	# 화살·총알·구슬은 날아온 줄이 봉인을 스치면 맞은 것으로 친다
	if attacker:
		var near: BossSeal = null
		var shot: bool = info.get("projectile", false)
		var best := 1.0 if shot else 3.3
		var eye := attacker.global_position + Vector3.UP * 1.4
		var way: Vector3 = -attacker.camera.global_basis.z if shot and attacker is Player else dir
		for s in open_seals():
			var d: float = UltKit.seg_dist(s.center(), eye, eye + way.normalized() * 60.0) if shot else s.center().distance_to(eye)
			if d < best:
				best = d
				near = s
		if near:
			return seal_hit(near, info, dir, attacker)
	if _twice(info, attacker):
		return "none"
	var amount := maxi(1, roundi(float(info.get("damage", 5)) * armor))
	var at := p.global_position
	if attacker:
		at = attacker.global_position + Vector3.UP * 1.4 + dir * 1.4
	Fx.sparks(get_parent(), at, -dir, 8, Color(0.9, 0.9, 1.0))
	Audio.play("clash_hammer", at, -6.0, 0.8)
	DamageNumber.spawn(self, at + Vector3.UP * 0.4, amount, false)
	dealt.emit(amount)
	if puppet:
		net.send_hit("", amount, false)
	else:
		_lose(amount)
	return "hit"


## 한 번 휘두르기가 조각 여럿에 닿아도 한 번만 친다
func _twice(info: Dictionary, attacker: Node3D) -> bool:
	var key := "%d/%s" % [attacker.get_instance_id() if attacker else 0, info.get("projectile", false)]
	var now := Engine.get_physics_frames()
	if int(_hit_frame.get(key, -10)) == now:
		return true
	_hit_frame[key] = now
	return false


func _lose(amount: int) -> void:
	var gate := int(max_hp * float(gates[phase]))
	hp = maxi(hp - amount, gate)
	hp_changed.emit(hp, max_hp)
	if hp <= gate and state not in ["rise", "dead"] and not _changing:
		if phase == 3:
			_die()
		else:
			_next_phase()


## 휘청임이 쌓인다. 다 차면 무릎 꿇는다
func add_poise(v: float) -> void:
	if dead or state in ["down", "rise", "bound"]:
		return
	if puppet:
		net.send_poise(v)
		return
	poise = minf(poise + v * float(PARTY[party].poise), POISE)
	if poise >= POISE:
		stats.topples += 1
		_fall_down(float(tune[level].down) * 0.65, weak_say)


var _changing := false


func _seal_gone(s: BossSeal) -> void:
	s.shatter()
	stats.seals += 1
	seal_broken.emit(s)
	shake(0.9, s.center())
	Fx.hitstop(self, 0.09)


## 되돌려 보낸 바위에 맞았다
func rock_back(what := "바위를") -> void:
	announce.emit(what + " 되돌려 맞혔다!", Color(0.6, 0.9, 1.0), true)
	var amount := roundi(max_hp * 0.025)
	dealt.emit(amount)
	if puppet:
		net.send_hit("", amount, true)
	else:
		_lose(amount)
	add_poise(60.0)


func _fall_down(sec: float, say: String) -> void:
	_stop_attack()
	poise = 0.0
	_down_len = sec
	_announce(say, ORANGE, true)
	tell("down", [sec])
	downed.emit(sec)
	Audio.play("boss_roar", global_position + Vector3.UP * 5.0, -2.0, 1.25)
	_go("down")


func _die() -> void:
	tell("die")
	dead = true
	hp = 0
	_stop_attack()
	for s in seals.values():
		s.set_open(false)
	_go("dead")
	Audio.play("boss_roar", global_position + Vector3.UP * 5.0, 4.0, 0.8)
	died.emit()


func _go(s: String) -> void:
	state = s
	_t = 0.0
	_step = 0


func _flat_to(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0
	return d


func _fwd() -> Vector3:
	return global_basis.z


func _wind(sec: float) -> float:
	return sec * float(tune[level].wind) * (0.88 if phase == 3 else 1.0)


## 공격 하나를 시작한다 (점검에서도 부른다)
func start(kind: String) -> void:   # kind: 공격 이름
	_stop_attack()
	attack = kind
	_last = kind
	_cd[kind] = cools.get(kind, 0.0)
	_hit = {}
	var lx := to_local(target.global_position).x if is_instance_valid(target) else 0.0
	_side = "l" if lx > 0.4 else ("r" if lx < -0.4 else ["l", "r"][_rng.randi() % 2])
	tell("start", [kind])
	_go("attack")


func _next() -> void:
	_step += 1
	_t = 0.0


func _beam_burn(delta: float) -> void:
	var eye := rig.eye_at()
	var dir := (_beam_end - eye).normalized()
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 60.0, 1)
	var ex: Array[RID] = []
	for p in rig.parts.values():
		ex.append((p as CollisionObject3D).get_rid())
	for f in arena.fighters:
		if is_instance_valid(f):
			ex.append((f as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if not hit.is_empty() else eye + dir * 60.0
	var mid := (eye + end) * 0.5
	var y := (eye - end).normalized()
	var x := y.cross(Vector3.UP).normalized() if absf(y.y) < 0.99 else Vector3.RIGHT
	var fl := 1.0 + 0.16 * sin(_t * 70.0)
	_beam.global_transform = Transform3D(Basis(x * fl, y * eye.distance_to(end), x.cross(y) * fl), mid)
	if not hit.is_empty() and hit.collider is AltarProp:
		var pr: AltarProp = hit.collider
		_beam_heat[pr] = float(_beam_heat.get(pr, 0.0)) + delta
		if _beam_heat[pr] > 0.75:
			pr.smash(Vector3(dir.x, 0, dir.z), self)
	_beam_tick -= delta
	if _beam_tick > 0.0:
		return
	_beam_tick = 0.06
	Fx.sparks(get_parent(), end, Vector3.UP, 7, Color(1.0, 0.7, 0.3))
	if int(_t / 0.06) % 3 == 0:
		UltFx.use(null)
		UltFx.crack(get_parent(), Vector3(end.x, end.y if hit.get("normal", Vector3.UP).y > 0.7 else 0.0, end.z), Color(1.0, 0.45, 0.12), 0.9, 1.4)
	for f in BossDebris.targets(arena):
		if float(_hit.get(f, -1.0)) > _t - 0.45 and _hit.has(f):
			continue
		if UltKit.body_line_dist(f, eye, end) < 0.75:
			_hit[f] = _t
			BossDebris.hurt(f, self, 11, eye, {"react": "flinch", "guard": "normal", "projectile": false, "push": 2.0, "lift": 1.0})


## 완벽 막기·튕겨내기로 받아 내면 거상이 휘청인다
func _parry_check(r: String) -> void:
	if r == "parried":
		announce.emit(who + "의 일격을 튕겨냈다!", Color(0.6, 0.9, 1.0), false)
		add_poise(38.0)
	elif r == "blocked":
		add_poise(12.0)


func shake(power: float, at: Vector3, reach := 26.0) -> void:
	for f in arena.fighters:
		if f is Player and is_instance_valid(f):
			var k := clampf(1.0 - f.global_position.distance_to(at) / reach, 0.0, 1.0)
			f._shake = maxf(f._shake, power * k)


## 거상 몸에 올라 있거나 매달린 사람들
func riders(all := false) -> Array:
	var out := []
	for f in (BossDebris.everyone(arena) if all else BossDebris.targets(arena)):
		if _part_under(f) != null:
			out.append(f)
	return out


## 몸에 올라 있을 만한 자리인가 (먼저 거르기)
func _near_body(p: Vector3) -> bool:
	return p.y > 1.0 and _flat_to(p).length() < 7.0


func _part_under(f: Node3D) -> BossRig.Part:
	var p: Vector3 = f.global_position
	if not _near_body(p):
		return null
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.DOWN * 0.5, 1)
	q.exclude = [(f as CollisionObject3D).get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty() and h.collider is BossRig.Part:
		return h.collider
	if (f._move_state() if f is NetDuelist else f.sm.state) in ["climb", "hang", "wallrun"]:
		q.from = p + Vector3.UP * 1.0
		q.to = q.from - f.global_basis.z * 1.3
		h = get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty() and h.collider is BossRig.Part:
			return h.collider
	return null


var _held := []


## 매달리거나 기어오르는 몸은 물리 엔진이 실어 주지 않으니 조각을 따라 옮긴다
func _carry_before() -> void:
	_held.clear()
	for f in BossDebris.targets(arena):
		if f.sm.is_in(["climb", "hang"]):
			var p := _part_under(f)
			if p:
				_held.append([f, p, p.global_transform.affine_inverse() * f.global_position])


func _carry_after() -> void:
	for h in _held:
		h[0].global_position = h[1].global_transform * (h[2] as Vector3)


# ---------------- 보스마다 다시 쓰는 것 ----------------

func awaken() -> void:
	pass


func _stop_attack() -> void:
	pass


func _next_phase() -> void:
	pass


func _break_seal(_s: BossSeal) -> void:
	pass


## 보스에게만 있는 일 하나를 손님 화면에서 옮긴다
func _play_own(_what: String, _a: Array) -> void:
	pass


func _flags() -> int:
	return 0


func _take_flags(_f: int) -> void:
	pass


# ---------------- 방장의 모습 옮기기 ----------------

## 손님: 방장의 보스가 한 일 하나를 옮긴다 (BossNet 이 자세와 같은 때에 부른다)
func play_net(what: String, a: Array) -> void:
	if dead:
		return
	replaying = true
	match what:
		"say":
			announce.emit(a[0], a[1], a[2])
		"snd":
			Audio.play(a[0], a[1], a[2], a[3])
		"start":
			_hit = {}
			_beam_heat = {}
		"mark":
			_mark = _make_mark(a[0], a[1])
		"calm":
			if is_instance_valid(_mark):
				_mark.cancel()
		"rock":
			BossBoulder.launch(arena, self, a[0], a[1], a[2], a[3])
		"wave":
			BossDebris.wave(arena, self, a[0], a[1], a[2], a[3])
		"seal":
			_seal_gone(seals[a[0]])
		"crack":
			seals[a[0]].shatter()
		"down":
			downed.emit(a[0])
			Audio.play("boss_roar", global_position + Vector3.UP * 5.0, -2.0, 1.25)
		"phase":
			phase = a[0]
			phase_changed.emit(phase)
		"party":
			set_party(a[0])
		"pick":
			net.pickup.emit(a[0], a[1])
		"die":
			_die()
		_:
			_play_own(what, a)
	replaying = false


## 방장: 지금 모습 한 장. 자세까지 그대로 보내므로 손님 화면의 보스는 방장 것과 똑같이 움직인다
func net_state() -> Array:
	var life := PackedInt32Array()
	for k in seals:
		life.append(-1 if seals[k].broken else seals[k].hp)
	return [global_position, rotation.y, NET_STATES.find(state), moves.find(attack), _step, _t, _flags(), hp, poise,
			_beam_end, _sweep_a, target.seat if target is Fighter else -1, life, rig.net_pose()]


## 손님: 두 장 사이 k 만큼의 모습으로 (a, b 는 net_state)
func _take_net(a: Array, b: Array, k: float) -> void:
	global_position = (a[0] as Vector3).lerp(b[0], k)
	rotation.y = lerp_angle(a[1], b[1], k)
	var was_state := state
	state = NET_STATES[clampi(a[2], 0, NET_STATES.size() - 1)]
	attack = moves[clampi(a[3], 0, moves.size() - 1)]
	if state == "dead":
		state = was_state   # 무너지는 것은 "die" 를 받고 스스로 한다
	_step = a[4]
	_t = lerpf(a[5], b[5], k) if a[4] == b[4] and b[5] >= a[5] else float(a[5])
	_take_flags(a[6])
	if hp != a[7]:
		hp = a[7]
		hp_changed.emit(hp, max_hp)
	poise = a[8]
	_beam_end = (a[9] as Vector3).lerp(b[9], k)
	_sweep_a = lerpf(a[10], b[10], k) if a[4] == b[4] and a[3] == b[3] else float(a[10])
	if net:
		var aim_at := net.link.body_at(a[11])
		if aim_at and aim_at != target:
			target = aim_at
			aimed.emit(aim_at)
	var i := 0
	for key in seals:
		var s: BossSeal = seals[key]
		var left: int = a[12][i]
		i += 1
		if left >= 0 and s.broken:
			s.restore(int(max_hp * _seal_share() * 0.6))
		if left >= 0:
			s.hp = left
	rig.take_net_pose(a[13], b[13], k)


func _seal_share() -> float:
	return 0.13


## 손님 화면: 눈빛 소리를 켜고 끈다
func _beam_sound() -> void:
	if _beam.visible == is_instance_valid(_beam_snd):
		return
	if _beam.visible:
		_beam_snd = Audio.loop_on(self, "boss_beam", 2.0, 0.05)
	else:
		_beam_snd.queue_free()
		_beam_snd = null
		rig.glow.emission_energy_multiplier = 2.2
