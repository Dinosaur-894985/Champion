extends SceneTree
## 경기 연출 사진 (눈으로 확인용): 나 VS 상대, 숫자, 싸워라!, 마지막 한 방 슬로모션, 승리 포즈.
## 실행: godot -s res://tests/match_fx_shots.gd -- shots=폴더  (화면 있는 환경, 단판으로 끝나는 경기)

const GAME := preload("res://scenes/main.tscn")

var _game: Game
var _f := 0
var _dir := ""
var _end_f := -1
var _kill_f := -1
var _shots := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
	seed(5)
	var me := CharacterBuild.preset("검객")
	me.name = "오이지"
	Game.test_player_build = me
	Game.record_results = false
	Game.opponent_mode = "preset"
	Game.opponent_preset = "사냥꾼"
	Game.rounds_override = 1
	Game.reset_match()
	Game.next_mode = "duel"
	Game.current_opponent = null
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	var hud = _game.hud
	# 게임이 스스로 하는 라운드 시작 연출을 지켜보다가 알맞은 순간에 찍는다
	var fx: MatchFx = hud._match_fx
	var now := Time.get_ticks_msec() / 1000.0
	if not _shots.has("m1") and not fx._vs.is_empty() and now - float(fx._vs.t0) > 0.85:
		_shots["m1"] = true
		_shot("m1_versus")
	if not _shots.has("m2") and not fx._num.is_empty() and str(fx._num.text) == "2" and now - float(fx._num.t0) > 0.15:
		_shots["m2"] = true
		_shot("m2_count")
	if not _shots.has("m3") and now - fx._fight > 0.08 and now - fx._fight < 0.6:
		_shots["m3"] = true
		_shot("m3_fight")
		_kill_f = _f + 6
	if _f == _kill_f:
		# 마지막 한 방 (상대는 멈춰 두고 바로 쓰러뜨림)
		var d: Duelist = _game.duelist
		d.active = false
		d._apply_damage(9999, Vector3.FORWARD, true)
	if _f == _kill_f + 2:
		_shot("m4_finisher")
	match _f:
		-1:
			pass
	if _kill_f > 0 and _f > _kill_f and _game._pose_target != null:
		if _end_f < 0:
			_end_f = _f
		if _f == _end_f + 8:
			_shot("m5_pose")
		if _f == _end_f + 10:
			quit(0)
	if _f > 1500:
		quit(1)
	return false


func _shot(n: String) -> void:
	if _dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))
