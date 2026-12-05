extends SceneTree
## 불러오는 화면 점검: 처음 화면 → '대결 시작'처럼 restart("duel") →
##  1) 누른 바로 다음 화면에 불러오는 화면이 떠 있다 (멈춘 경기 화면이 보이지 않음)
##  2) 새 장면도 불러오는 화면을 켠 채 시작하고, 맵 이름이 적혀 있다
##  3) 안정되면 걷히고, 그 뒤에 숫자 세기가 시작된다 (걷히기 전엔 조작 불가)
##  4) 다음 라운드(다시 restart)도 같은 순서
## 실행: godot --headless --fixed-fps 60 -s res://tests/loading_test.gd   (화면 사진: -- shots=폴더, 그림 있는 실행에서)

const GAME := preload("res://scenes/main.tscn")

var _fail := []
var _f := 0
var _dir := ""
var _step := 0
var _game: Game
var _t_click := 0
var _saw_loading_new := false
var _name_ok := false
var _revealed_at := -1
var _countdown_before_reveal := false
var _round := 0
var _spikes := []
var _last := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	Game.test_player_build = CharacterBuild.preset("검객")
	Game.record_results = false
	Game.map_choice = "d"
	Game.next_mode = ""
	change_scene_to_packed(GAME)


func _check(name: String, ok: bool, info := "") -> void:
	print("LOADING %-36s %s  => %s" % [name, info, "OK" if ok else "FAIL"])
	if not ok:
		_fail.append(name)


func _shot(n: String) -> void:
	if _dir != "":
		root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))


func _hud() -> Node:
	return _game.hud if is_instance_valid(_game) else null


func _process(_d: float) -> bool:
	_f += 1
	var now := Time.get_ticks_usec()
	if _step == 3 and _last > 0 and _revealed_at >= 0 and _f - _revealed_at > 2:
		var ms := (now - _last) / 1000.0
		if ms > 50.0:
			_spikes.append("%d@%d(f=%d)" % [int(ms), _f - _revealed_at, Engine.get_process_frames()])
	_last = now
	_game = current_scene as Game
	match _step:
		0:
			if _f == 30 and _game:
				_t_click = _f
				_game.restart("duel")
				_step = 1
		1:
			# 누른 바로 다음 화면: 옛 장면 위에 불러오는 화면
			if _f == _t_click + 1:
				_check("누르자마자 불러오는 화면", _hud() != null and _hud().is_loading())
				_shot("1_click")
			if _game and _game.mode == "duel" and _f > _t_click + 3:
				_step = 2
		2:
			_saw_loading_new = _hud().is_loading()
			_name_ok = str(_hud()._loading_title.text).contains("설산")
			_check("새 장면도 불러오는 화면으로 시작", _saw_loading_new)
			_check("맵 이름", _name_ok, _hud()._loading_title.text)
			_check("걷히기 전엔 조작 불가", not _game.player.controls_enabled)
			_shot("2_loading")
			_step = 3
		3:
			if _revealed_at < 0 and not _game._revealing:
				_revealed_at = _f
				_countdown_before_reveal = _game.player.controls_enabled
			if _revealed_at >= 0 and _f == _revealed_at + 12:
				_shot("3_revealed")
			if _revealed_at >= 0 and _game.player.controls_enabled:
				_check("걷힌 뒤 숫자 세기 끝나고 싸움 시작", not _countdown_before_reveal, "reveal f+%d" % (_revealed_at - _t_click))
				_round += 1
				if _round >= 2:
					_finish()
					return false
				# 다음 라운드처럼 한 번 더
				_t_click = _f
				_revealed_at = -1
				_game.restart("duel")
				_step = 1
	if _f > 60 * 60:
		_check("시간 안에 끝남", false)
		_finish()
	return false


func _finish() -> void:
	if _dir != "":
		print("LOADING spikes after reveal (ms): ", _spikes)
	if _fail.is_empty():
		print("LOADING => OK []")
		quit(0)
	else:
		print("LOADING => FAIL ", _fail)
		quit(1)
