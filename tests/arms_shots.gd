extends SceneTree
## 1인칭 팔 사진 (눈으로 확인용): 무기마다 서 있기 / 휘두르기 준비 / 휘두른 뒤 (활은 시위 당기기도)
## 실행: godot --fixed-fps 60 -s res://tests/arms_shots.gd -- shots=폴더 [only=무기,무기] [set=옷 한 벌]
## 화면 있는 godot 로 (클라우드: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run)

const GAME := preload("res://scenes/main.tscn")

var _game: Node
var _frame := 0
var _dir := ""
var _set := ""   # 옷 한 벌 (예: guard)
var _i := -1
var _list: Array = Weapons.ORDER.duplicate()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("set="):
			_set = a.substr(4)
		elif a.begins_with("only="):
			_list = Array(a.substr(5).split(","))
		elif a.begins_with("q="):   # 화질 (클라우드 CPU 그림은 저절로 '낮음'이 된다)
			GameSettings.ensure_loaded()
			GameSettings.quality = a.substr(2)
	_next()


func _next() -> void:
	_i += 1
	_frame = 0
	if _game:
		_game.queue_free()
		_game = null
	if _i >= _list.size():
		quit(0)
		return
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.preset("검객")
	if _set != "":
		Game.test_player_build.wear_set(_set)
	Game.test_player_build.weapon = _list[_i]
	Game.current_opponent = CharacterBuild.preset("검객")
	_game = GAME.instantiate()
	root.add_child(_game)


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(_dir.path_join("%s_%s.png" % [_list[_i], n]))


func _process(_d: float) -> bool:
	_frame += 1
	if _game == null or not is_instance_valid(_game):
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	var w: String = _list[_i]
	match _frame:
		3:
			_game.hud.hide_menu()
			_game.hud.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			ai.active = false
			ai.visible = false
			ai.global_position = Vector3(0, 0.1, -30)
			_game.arena.director.running = false
		10:
			p.global_position = Vector3(0, 0.1, 6.0)
			p.rotation.y = 0.0
			p.head.rotation.x = deg_to_rad(-6)
		60:
			p.controls_enabled = true
		80:
			_shot("1_rest")
			p._start_attack("slash1")
		87:
			_shot("2_windup")
		97:
			_shot("3_strike")
		150:
			if w == "bow":
				Input.action_press("attack")
				p.attack_pressed("", 0.0)
			elif w in ["pistol", "magic", "hammer", "fists", "shield", "scythe", "fan"]:
				p.sm.go("free")
				p._start_attack("slash3" if w == "fists" else "heavy")   # 맨몸: 돌려차기 (발차기 다리)
			else:
				_next()
		158:
			if w in ["pistol", "magic", "hammer", "shield", "scythe", "fan"]:
				_shot("5_heavy")
			if w == "fists":
				_shot("5_kick")
		170:
			if w == "fists":
				_shot("5_kick_b")
		182:
			if w == "fists":
				_shot("5_kick_c")
				_next()
		172:
			if w == "bow":
				_shot("4a_drawing")
		200:
			if w in ["pistol", "magic", "hammer", "shield", "scythe", "fan"]:
				p.sm.go("free")
				p.guard_dir = "side"
				Input.action_press("block")
				p.sm.go("block")
		218:
			if w in ["pistol", "magic", "hammer", "shield", "scythe", "fan"]:
				_shot("6_block")
				p.set_guard("high")
		232:
			if w in ["pistol", "magic", "hammer", "shield", "scythe", "fan"]:
				_shot("7_block_high")
				p.set_guard("mid")
		239:
			if w in ["pistol", "magic", "hammer", "shield", "scythe", "fan"]:
				_shot("8_block_mid")
				Input.action_release("block")
				_next()
		240:
			_shot("4_draw")
			Input.action_release("attack")
			p.attack_released()
		245:
			if w == "bow":
				_shot("4b_release")
		250:
			_next()
	return false
