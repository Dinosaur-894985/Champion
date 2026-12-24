extends SceneTree
## 튜토리얼 화면 사진: 단계마다 한 장, 끝난 뒤 메뉴, 처음 화면.
## 실행: godot -s res://tests/tutorial_shots.gd -- shots=폴더  (화면이 있는 환경에서)

const GAME := preload("res://scenes/main.tscn")

const SHOT_AT := [90, 130, 330, 380, 430, 1050, 1130, 1300, 1310]

var _dir := "user://shots"
var _game: Game
var _f := 0
var _taken := {}
var _weapon := "bow"
var _late := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("weapon="):
			_weapon = a.substr(7)
		elif a == "late":
			_late = true
	DirAccess.make_dir_recursive_absolute(_dir)
	if FileAccess.file_exists(Tutorial.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.SAVE_PATH))
	var b := CharacterBuild.preset("검객")
	b.weapon = _weapon
	b.skills.assign(["grapple", "sprint"])   # 설명이 가장 긴 스킬들
	Game.test_player_build = b
	Game.next_mode = "tutorial"
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(_dir.path_join(n + ".png"))
	_taken[n] = true
	print("SHOT ", n)


## 단계마다 안내 글이 화면에 맞는지 한 장씩: 슬라이딩, 완벽 막기, 잡기, 스킬, 필살기, 감정 표현 메뉴, 끝, 처음 화면
func _process(_delta: float) -> bool:
	_f += 1
	var t := _game.tutorial
	if t == null:
		return false
	var p := _game.player
	var d := _game.duelist
	# 찍기 직전 몇 프레임만 그린다 (그래픽 카드 없는 곳에서도 1분 안에 끝나게)
	RenderingServer.render_loop_enabled = SHOT_AT.any(func(at): return _f >= at - 3 and _f <= at) \
			or (_f > 440 and _f < 1000 and d.state == "windup" and d.windup_progress() > 0.45)
	if _f > 100 and _f < 1200:
		var to := d.global_position - p.global_position
		p.rotation.y = atan2(-to.x, -to.z)
	if _late and _f == 60:
		_f = 439   # 앞 사진은 건너뛰고 완벽 막기부터
	match _f:
		90: _shot("1_move")
		100: t.go_to(_step("slide"))
		130: _shot("2_slide")
		140: t.go_to(_step("grab"))
		330: _shot("4_grab")
		340: t.go_to(_step("skill"))
		380: _shot("5_skill")
		390: t.go_to(_step("special"))
		430: _shot("6_special")
		440: t.go_to(_step("perfect"))
		1001:
			t.go_to(_step("emote"))
			p.emotes.press()
		1040: p.emotes.motion(Vector2(0, -80))
		1050: _shot("7_emote")
		1060: p.emotes.release()
		1130: _shot("8_emote_reply")   # 그다음은 저절로 끝나고 메뉴가 뜬다
	if _f > 440 and not _taken.has("3_perfect") and d.state == "windup" and d.windup_progress() > 0.6:
		_shot("3_perfect")
		_f = 1000
	if _f == 1300:
		_shot("9_done")
		_game.hud.show_menu("start")
	if _f == 1310:
		_shot("10_start_menu")
		quit()
	return false


func _step(id: String) -> int:
	for i in Tutorial.STEPS.size():
		if Tutorial.STEPS[i].id == id:
			return i
	return -1
