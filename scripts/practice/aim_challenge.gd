class_name AimChallenge
extends Node3D
## 에임 연습: 연습장 앞 버튼으로 고른 맵(A·B·C·D)에서 45초 동안 표적을 맞힌다.
## 표적은 늘 세 개가 떠 있고, 하나를 맞히면 다른 곳(지붕, 기둥 위, 바닥, 공중)에 새로 생긴다.
## 멀리 있을수록, 높이 있을수록 찾기 어렵다. 끝나면 맞힌 수와 이 맵 최고 기록을 보여 준다.

signal changed(text: String)
signal finished(score: int, best: int, new_best: bool)

const TIME := 45.0
const ALIVE := 3
const NEAR := 6.0
const FAR := 26.0

var arena: Arena
var player: Player
var map_id := "a"
var running := false
var score := 0
var time_left := TIME
var _spots: Array = []
var _rng := RandomNumberGenerator.new()
var _alive: Array = []


func setup(a: Arena, p: Player, m: String) -> void:
	arena = a
	player = p
	map_id = m


func _ready() -> void:
	_rng.randomize()
	# 표적 자리 후보: 길찾기 점 (바닥 + 구조물 위). 계단·발판 위 점은 뺀다
	for i in arena._node_pos.size():
		var area: String = arena._node_area[i]
		if area in ["ramp", "lift_top", "clock_move"]:
			continue
		_spots.append(arena._node_pos[i])
	changed.emit(status_text())


func start() -> void:
	running = true
	for i in ALIVE:
		_spawn()


func _spawn() -> void:
	var me := player.global_position
	var pick := Vector3.ZERO
	for _try in 30:
		var p: Vector3 = _spots[_rng.randi() % _spots.size()]
		var d := Vector2(p.x - me.x, p.z - me.z).length()
		if d < NEAR or d > FAR:
			continue
		var clash := false
		for t in _alive:
			if is_instance_valid(t) and (t as Node3D).global_position.distance_to(p) < 4.0:
				clash = true
		if clash:
			continue
		pick = p
		break
	if pick == Vector3.ZERO:
		pick = _spots[_rng.randi() % _spots.size()]
	var t := PracticeTarget.new()
	t.one_shot = true
	var to_me := me - pick
	if _rng.randf() < 0.4:
		t.kind = "float"
		t.color = Color(1.0, 0.74, 0.22)
		t.position = pick + Vector3.UP * _rng.randf_range(1.6, 3.4)
	else:
		t.kind = "stand"
		t.position = pick + Vector3.UP * 0.05
	t.rotation.y = atan2(to_me.x, to_me.z)
	add_child(t)
	t.hit_taken.connect(_on_hit)
	_alive.append(t)
	# 새 표적이 생긴 자리에서 작은 빛 고리
	SkillFx.ring(get_parent(), t.global_position + Vector3.UP * 0.1, Color(1.0, 0.85, 0.4), 1.2, 0.4)


func _on_hit(_dmg: int, t: PracticeTarget) -> void:
	if not running:
		return
	_alive.erase(t)
	score += 1
	Audio.ui("ui_tick")
	changed.emit(status_text())
	_spawn()


func _physics_process(delta: float) -> void:
	if not running:
		return
	time_left = maxf(time_left - delta, 0.0)
	changed.emit(status_text())
	if time_left <= 0.0:
		_finish()


func _finish() -> void:
	running = false
	for t in _alive:
		if is_instance_valid(t):
			t.queue_free()
	_alive.clear()
	var best := best_score(map_id)
	var new_best := score > best
	if new_best:
		Progress.set_value("aim", map_id, score)
		best = score
	finished.emit(score, best, new_best)


func status_text() -> String:
	return "에임 연습  ·  %s\n맞힌 표적  %d\n남은 시간  %d초\n최고 기록  %d" % [Arena.map_name(map_id), score, ceili(time_left), best_score(map_id)]


static func best_score(m: String) -> int:
	return int(Progress.get_value("aim", m, 0))
