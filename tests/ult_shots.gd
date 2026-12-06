extends SceneTree
## 필살기 게이지가 가득 찰 때 모양 사진 (눈으로 확인용): 64% → 막 찬 순간 → 찬 뒤 반짝임 두 장.
## 실행: godot -s res://tests/ult_shots.gd -- shots=폴더

const GAME := preload("res://scenes/main.tscn")

var _game: Game
var _f := 0
var _dir := ""
var _full_f := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	seed(3)
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.record_results = false
	Game.opponent_mode = "preset"
	Game.opponent_preset = "사냥꾼"
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	if _game.player:
		_game.player.hp = _game.player.max_hp
	if _game.duelist:
		_game.duelist.active = false
	var p: Player = _game.player
	if _f == 200:
		p.gauge = Weapons.GAUGE_MAX * 0.64
		p.gauge_changed.emit(p.gauge, Weapons.GAUGE_MAX)
	elif _f == 210:
		_shot("u1_charging")
	elif _f == 215:
		p.add_gauge(Weapons.GAUGE_MAX)
		_full_f = Time.get_ticks_msec()
	elif _f > 215 and _full_f > 0 and Time.get_ticks_msec() - _full_f > 120:
		_shot("u2_burst")
		_full_f = -1
	elif _f == 300:
		_shot("u3_full_a")
	elif _f == 312:
		_shot("u4_full_b")
	elif _f == 330:
		return true
	return false


func _shot(n: String) -> void:
	if _dir == "":
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("shot ", n)
