extends SceneTree
## 무기별 손맛 사진 (눈으로 확인용): 1인칭으로 상대를 때리거나 쏜 '맞는 순간' 을 무기마다 한 장씩.
## 실행: xvfb-run godot --fixed-fps 60 -s res://tests/feel_shots.gd -- shots=폴더 [only=무기,무기] [after=프레임]

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _dir := ""
var _i := -1
var _list: Array = ["greatsword", "daggers", "spear", "pistol"]
var _after := 2
var _hit_at := -1
var _hits0 := 0
var _shoot := ""
var _wait := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("only="):
			_list = Array(a.substr(5).split(","))
		elif a.begins_with("after="):
			_after = int(a.substr(6))
	DirAccess.make_dir_recursive_absolute(_dir)
	GameSettings.ensure_loaded()
	GameSettings.quality = "low"
	root.disable_3d = true
	_next()


## 찍는 화면만 그린다 (CPU 로 그리는 클라우드에서 몇 배 빠르다)
func _draw(on: bool) -> void:
	root.disable_3d = not on
	GameSettings.quality = "high" if on else "low"
	GameSettings.apply_graphics()
	GameSettings.quality = "high"   # 이펙트 조각 수는 늘 찍을 화질대로


func _next() -> void:
	_i += 1
	_frame = 0
	_hit_at = -1
	if _game:
		_game.queue_free()
		_game = null
	if _i >= _list.size():
		quit(0)
		return
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = _list[_i]
	Game.current_opponent = CharacterBuild.preset("검객")
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_d: float) -> bool:
	if _shoot != "":
		_wait += 1
		if _wait >= 4:
			root.get_texture().get_image().save_jpg(_dir.path_join(_shoot + ".jpg"), 0.93)
			print("SHOT ", _shoot)
			_shoot = ""
			paused = false
			_draw(false)
			_next()
		return false
	_frame += 1
	if _game == null or not is_instance_valid(_game):
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	var w: String = _list[_i]
	var ranged := w in ["pistol", "bow", "magic", "shuriken"]
	match _frame:
		3:
			_game.hud.hide_menu()
			_game.hud.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_game.arena.director.running = false
		44:
			_draw(false)
		10:
			ai.active = false
			p.global_position = Vector3(0, 0.1, 6.0)
			p.rotation.y = 0.0
			p.head.rotation.x = deg_to_rad(-4)
			ai.global_position = Vector3(0.0, 0.1, 6.0 - (7.0 if ranged else 2.1))
			ai.rotation.y = PI
		60:
			p.controls_enabled = true
			_hits0 = int(ai.stats.get("got_hit", 0))
			p._start_attack("heavy" if ranged else "slash1")
	if _frame > 60 and _hit_at < 0:
		if ranged and p._attack_phase == "active":
			_hit_at = _frame
		elif int(ai.stats.get("got_hit", 0)) > _hits0:
			_hit_at = _frame
	if _hit_at > 0 and _frame == _hit_at + _after:
		_shoot = w
		_wait = 0
		paused = true
		_draw(true)
	elif _frame > 200:
		print("no hit for ", w)
		_next()
	return false
