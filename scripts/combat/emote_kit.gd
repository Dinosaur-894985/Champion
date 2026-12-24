class_name EmoteKit
extends RefCounted
## 내 캐릭터(Player)의 감정 표현: C 를 꾹 누르는 원형 메뉴와 1인칭 손동작.
##
##  - C 를 HOLD 초 넘게 누르면 메뉴가 열린다. 여는 동안 마우스는 시점 대신 선택지를 고르고, 이동은 그대로 된다.
##    C 를 떼면 고른 것을 한다. 가운데에서 떼면 아무것도 하지 않는다.
##  - C 를 짧게 톡 누르면 예전처럼 슬라이딩한다 (공중에서 톡 치면 착지하면서). 앉기는 crouch 키(기본 왼쪽 Ctrl, 웹은 V).
##  - 공격·막기·스킬을 쓰거나 맞으면 표현은 바로 멈춘다.

const HOLD := 0.17
const DEAD_ZONE := 34.0       # 가운데에서 이만큼(마우스 움직임) 벗어나야 골라진다
const AIM_MAX := 110.0
const SLIDE_BUFFER := 0.3
## 이 상태에서만 할 수 있다 (이동하는 상태는 되고, 손을 쓰는 상태는 안 된다)
const STATES := ["free", "slide", "wallrun", "zip"]
## 왼손에 무기를 쥐어 1인칭에서 손만 뗄 수 없는 무기 (손째로 든다)
const HELD_LEFT := ["daggers", "shuriken", "kusarigama", "shield", "fan"]

var p: Player
var held := false             # C 를 누르고 있다
var open := false             # 메뉴가 열려 있다
var aim := Vector2.ZERO       # 메뉴 가운데에서 마우스가 간 만큼
var slide_want := 0.0         # 공중에서 톡 쳤다: 이 시간 안에 착지하면 슬라이딩
var now := ""                 # 하고 있는 표현
var stage: EmoteStage
var _hold_t := 0.0
var _t := 0.0
var _w := 0.0                 # 1인칭 손동작이 나와 있는 정도
var _side := "l"
var _node: Node3D             # 1인칭 빈손이 갈 자리
var _home: Node3D
var _home_kind := "grip"
var _home_straight := 0.0
var _taken := false           # 손을 원래 자리에서 데려왔다
var _shape := ""
var _view_id := ""


func _init(player: Player) -> void:
	p = player


# ---------------- 메뉴 ----------------

func press() -> void:
	held = true
	open = false
	aim = Vector2.ZERO
	_hold_t = 0.0


func release() -> void:
	if not held:
		return
	held = false
	if open:
		var id := picked()
		open = false
		if id != "":
			play(id)
	elif p.controls_enabled and not p.dead:
		if p.is_on_floor():
			p.tap_slide()
		else:
			slide_want = SLIDE_BUFFER


func cancel_wheel() -> void:
	held = false
	open = false


## 메뉴가 열려 있으면 마우스 움직임을 가져간다
func motion(rel: Vector2) -> bool:
	if open:
		var was := picked()
		aim = (aim + rel).limit_length(AIM_MAX)
		var id := picked()
		if id != was and id != "":
			Audio.ui("ui_tick")
		return true
	if stage != null:
		stage.orbit(rel)
		return true
	return false


## 지금 가리키는 표현 ("" = 가운데)
func picked() -> String:
	if aim.length() < DEAD_ZONE:
		return ""
	var n := Emote.ORDER.size()
	var a := fposmod(aim.angle() + PI * 0.5 + PI / n, TAU)
	return Emote.ORDER[int(a / (TAU / n)) % n]


## 멈춰 서야 하는 표현을 지금 할 수 있나
func can_full() -> bool:
	return p.controls_enabled and p.sm.state == "free" and p.is_on_floor() \
			and Vector2(p.velocity.x, p.velocity.z).length() < 1.2 and not p.wants_move()


# ---------------- 표현 하기 ----------------

func play(id: String) -> bool:
	if not Emote.has(id) or p.dead or not p.sm.state in STATES or p._cast_t > 0.0 or p.rewind_run != null:
		return false
	if Emote.is_full(id) and not can_full():
		p.combat_event.emit("멈춰 서서 할 수 있어요", Color(1.0, 0.85, 0.5))
		return false
	stop_now()
	now = id
	_t = 0.0
	Emote.sound(id, p)
	if Emote.is_full(id):
		stage = EmoteStage.begin(p, id)
	else:
		_take_hand(id)
		p.combat_event.emit(str(Emote.LIST[id].line), UiStyle.GOLD)
	p.emoted.emit(id)
	return true


## 부드럽게 멈춘다
func stop() -> void:
	if now == "":
		return
	now = ""
	p.emote_stopped.emit()
	_end_stage()


## 바로 멈추고 손을 원래 자리로 (스킬 손동작이 손을 이어받기 전에)
func stop_now() -> void:
	stop()
	_w = 0.0
	_give_back()


func _end_stage() -> void:
	if stage != null:
		stage.finish()
		stage = null


func tick(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	slide_want = maxf(slide_want - delta, 0.0)
	if held:
		_hold_t += real
		if p.dead:
			cancel_wheel()
		elif not open and _hold_t >= HOLD:
			open = true
			aim = Vector2.ZERO
			Audio.ui("ui_hover")
	if now == "":
		return
	_t += delta
	var busy := p.dead or not p.sm.state in STATES or p._cast_t > 0.0
	if stage != null and (not can_full() or not is_instance_valid(stage)):
		busy = true
	if busy or _t >= Emote.length(now):
		stop()


# ---------------- 1인칭 손 ----------------

func _take_hand(id: String) -> void:
	_view_id = id
	if p._fp_arms == null or p.weapon in HELD_LEFT:
		return
	_side = "r" if p.weapon == "bow" else "l"   # 활은 왼손이 활을 쥐고 있다
	if id == "cheer" and p.weapon == "bow":
		return
	_home = p._fp_arms._targets[_side]
	_home_kind = p._fp_arms._kinds[_side]
	_home_straight = p._fp_arms._straight[_side]
	if _node == null:
		_node = Node3D.new()
		p.camera.add_child(_node)
	_taken = true
	_shape = ""


func _give_back() -> void:
	if not _taken:
		return
	_taken = false
	p._fp_arms.set_target(_side, _home if is_instance_valid(_home) else null, _home_kind, _home_straight)
	p._fp_arms.model.set_hand_shape(_side, p.fp_hand_shape(_side))


## 매 프레임, 무기 자리가 정해진 뒤 (Player._update_camera 다음)
func apply_view(delta: float) -> void:
	if _view_id == "":
		return
	if now == _view_id:
		_w = Emote.env(now, _t)
	else:
		_w = move_toward(_w, 0.0, delta * 9.0)
		if _w <= 0.0:
			_give_back()
			_view_id = ""
			return
	var e := _w * _w * (3.0 - 2.0 * _w)
	var ow := Emote.view_weapon(_view_id, _t)
	p._weapon_root.position += (ow[0] as Vector3) * e
	p._weapon_root.rotation += (ow[1] as Vector3) * e
	if p.weapon in HELD_LEFT and p._left_root != null:
		var ol := Emote.view_held(_view_id, _t)
		p._left_root.position += (ol[0] as Vector3) * e
		p._left_root.rotation += (ol[1] as Vector3) * e
	if not _taken:
		return
	var v := Emote.view(_view_id, _t)
	var goal := hand_node(v, _side == "r")
	if is_instance_valid(_home):
		var from := p.camera.global_transform.affine_inverse() * _home.global_transform
		_node.transform = Transform3D(from.basis.orthonormalized(), from.origin).interpolate_with(goal, e)
	else:
		_node.transform = goal.translated(Vector3(0, -0.35 * (1.0 - e), 0))
	var out := e > 0.35 or not is_instance_valid(_home)
	p._fp_arms.set_target(_side, _node, "fist" if out else _home_kind, 0.2 if out else _home_straight)
	var want: String = Emote.shape(_view_id, _t) if out else p.fp_hand_shape(_side)
	if want != _shape:
		_shape = want
		p._fp_arms.model.set_hand_shape(_side, want)


## 손목 자리·손가락 방향·엄지 방향 → FpArms 의 "fist" 자리 (FpArms._solve 가 푸는 식을 거꾸로)
static func hand_node(v: Dictionary, right: bool) -> Transform3D:
	var at: Vector3 = v.at
	var f: Vector3 = v.f
	var th: Vector3 = v.th
	if right:
		at.x = -at.x
		f.x = -f.x
		th.x = -th.x
	f = f.normalized()
	th = (th - f * th.dot(f)).normalized()
	var z := -f
	var a := atan(0.8)
	var x := th.rotated(z, -(PI - a if right else a))
	return Transform3D(Basis(x, z.cross(x), z), at)
