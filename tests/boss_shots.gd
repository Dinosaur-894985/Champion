extends SceneTree
## 보스전 사진: 맵과 거상을 정해진 순간에 찍는다 (찍을 때만 그려서 클라우드에서도 빠르다)
## 실행: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##        godot --fixed-fps 60 --resolution 1600x900 -s res://tests/boss_shots.gd -- shots=폴더 [boss=imugi] [only=map,slam,...] [q=high]

const GAME := preload("res://scenes/main.tscn")
## 이름: [공격("" = 그냥 서 있기), 시작한 뒤 몇 초, 사람 자리, 카메라 자리(null = 1인칭), 카메라가 볼 곳, 단계]
const SHOTS := {
	"map": ["", 0.3, Vector3(0, 0.1, 16), Vector3(30, 22, 34), Vector3(0, 1, 0), 1],
	"map2": ["", 0.3, Vector3(0, 0.1, 16), Vector3(-15, 2.2, 24), Vector3(2, 4, -4), 1],
	"stand": ["", 0.3, Vector3(2, 0.1, 6), Vector3(7, 2.6, 9), Vector3(0, 4, 0), 1],
	"back": ["", 0.3, Vector3(2, 0.1, 6), Vector3(-5, 7, -11), Vector3(0, 5, 0), 2],
	"fp": ["", 0.3, Vector3(0, 0.1, 11), null, Vector3(0, 4.5, 0), 1],
	"play": ["slam", 2.0, Vector3(2.9, 0.1, 9.8), null, Vector3(-0.6, 1.2, 0), 2],
	"dodge": ["quake", 2.7, Vector3(-3.5, 0.1, 13.5), null, Vector3(0, 1.2, 0), 2],
	"menu": ["", 0.3, Vector3(0, 0.1, 11), null, Vector3(0, 4.5, 0), 1],
	"slam_up": ["slam", 1.1, Vector3(0, 0.1, 6), Vector3(9, 3, 9), Vector3(0, 4.4, 1), 1],
	"slam": ["slam", 1.7, Vector3(3, 0.1, 9), Vector3(10, 3.2, 8), Vector3(0, 3.0, 2), 2],
	"sweep_low": ["sweep_low", 1.28, Vector3(0, 0.1, 9), Vector3(7, 4, 11), Vector3(0, 3, 1), 1],
	"sweep_high": ["sweep_high", 1.28, Vector3(0, 0.1, 9), Vector3(7, 4, 11), Vector3(0, 3, 1), 1],
	"stomp": ["stomp", 1.4, Vector3(0, 0.1, 8), Vector3(9, 3.4, 11), Vector3(0, 3, 0), 1],
	"throw": ["throw", 1.4, Vector3(0, 0.1, 15), Vector3(8, 3, 9), Vector3(0, 5, 0), 1],
	"beam": ["beam", 2.2, Vector3(3, 0.1, 13), Vector3(9, 4, 14), Vector3(0, 4, 4), 2],
	"charge": ["charge", 1.5, Vector3(0, 0.1, 14), Vector3(9, 4, 12), Vector3(0, 3, 3), 1],
	"quake": ["quake", 1.9, Vector3(0, 0.1, 13), Vector3(12, 5, 13), Vector3(0, 3, 3), 2],
	"down": ["down", 2.0, Vector3(0, 0.1, 8), Vector3(5, 2.6, 8.5), Vector3(0, 2.6, 0), 2],
}

## 이무기: 자리는 탑 기준 (공격은 사람 자리를 보고 날아든다)
const IMUGI := {
	"map": ["", 0.3, Vector3(0, 0.1, 15), Vector3(34, 26, 44), Vector3(0, 13, 0), 1],
	"map2": ["", 0.3, Vector3(0, 0.1, 15), Vector3(-9, 2.0, 24), Vector3(1, 11, 0), 1],
	"deck": ["", 0.3, Vector3(-7, 8.6, 5.5), Vector3(-15, 13, 14), Vector3(0, 9, 0), 1],
	"storm": ["", 0.3, Vector3(6, 17.1, 6), Vector3(26, 27, 30), Vector3(0, 17, 0), 3],
	"weave": ["", 2.0, Vector3(0, 0.1, 13), Vector3(-10, 3, 30), Vector3(4, 7, 8), 1],
	"fp": ["", 1.6, Vector3(-9, 8.6, 1.5), null, Vector3(-20, 14, 6), 1],
	"bite_up": ["bite", 2.2, Vector3(0, 0.1, 12), Vector3(11, 4, 14), Vector3(0, 4, 15), 1],
	"bite": ["bite", 3.6, Vector3(3, 0.1, 9), Vector3(8, 3.6, 17), Vector3(1, 2, 12), 1],
	"ram": ["ram", 2.6, Vector3(0, 0.1, 9.5), Vector3(2, 6, 24), Vector3(-2, 1.5, 9), 1],
	"coil": ["coil", 3.9, Vector3(-9, 8.6, 2), Vector3(-19, 15, 13), Vector3(0, 9, 0), 2],
	"tired": ["coil", 6.0, Vector3(-9, 8.6, 2), Vector3(-15, 13.5, 11), Vector3(-2, 9, 1), 2],
	"bolts": ["bolts", 2.2, Vector3(9, 17.1, 2), Vector3(17, 22, 12), Vector3(5, 18, 0), 2],
	"orbs": ["orbs", 3.0, Vector3(9, 17.1, 2), Vector3(12, 21, -9), Vector3(13, 20, 4), 2],
	"breath": ["breath", 4.6, Vector3(9, 17.1, 2), Vector3(6, 25, 20), Vector3(11, 19, 2), 2],
	"down": ["down", 4.5, Vector3(9, 17.1, 2), Vector3(17, 23, 12), Vector3(5, 18, 0), 2],
	"play": ["down", 4.5, Vector3(9.6, 17.1, 1), null, Vector3(5, 17, 4), 2],
	"menu": ["", 0.3, Vector3(0, 0.1, 13), null, Vector3(0, 4.5, 0), 1],
}

var _shots := SHOTS
var _o := {"boss": "colossus", "shots": "user://boss", "only": "", "q": "high"}
var _game: Game
var _list := []
var _f := 0
var _t0 := -1
var _wait := -1
var _cam: Camera3D


func _initialize() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		_o[kv[0]] = kv[1]
	if _o.boss == "imugi":
		_shots = IMUGI
	BossBook.choose(_o.boss)
	_list = Array(str(_o.only).split(",", false)) if _o.only != "" else _shots.keys()
	DirAccess.make_dir_recursive_absolute(_o.shots)
	GameSettings.ensure_loaded()
	GameSettings.quality = "low"
	root.disable_3d = true
	Game.record_results = false
	BossFight.seen_intro = {"colossus": true, "imugi": true}
	Game.test_player_build = CharacterBuild.new()
	Game.next_mode = "boss"
	_game = GAME.instantiate()
	root.add_child(_game)
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_game.add_child(_cam)


func _draw(on: bool) -> void:
	root.disable_3d = not on
	GameSettings.quality = _o.q if on else "low"
	GameSettings.apply_graphics()
	GameSettings.quality = _o.q


func _process(_delta: float) -> bool:
	if _wait >= 0:
		_wait += 1
		if _wait >= (50 if _list[0] == "menu" else 4):   # 메뉴는 펼쳐지는 움직임이 끝난 뒤에
			root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_o.shots, _list[0]], 0.92)
			print("SHOT ", _list[0], " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			_wait = -1
			_t0 = -1
			paused = false
			_game.hud.hide_menu()
			_draw(false)
			_list.pop_front()
			if _list.is_empty():
				quit(0)
				return true
		return false
	var b: Boss = _game.boss_fight.boss if _game.boss_fight else null
	if b == null or not _game.boss_fight.running:
		return false
	_f += 1
	var s: Array = _shots[_list[0]]
	var p := _game.player
	if _t0 < 0:
		_t0 = _f
		b.damage_mult = 0.01   # 사진 찍는 동안 쓰러지지 않게
		p.controls_enabled = false
		p.global_position = s[2]
		p.velocity = Vector3.ZERO
		b._stop_attack()
		b._go("idle")
		b.active = false
		b.phase = s[5]
		if b is Colossus:
			b.global_position = Vector3.ZERO
			b.rotation.y = 0.0
			b._plant_feet()
		else:
			_game.arena.spire.jump_to(s[5])
			b._ride = 0.0
		b.poise = 40.0
	var t := (_f - _t0) / 60.0 - 0.5
	if absf(t) < 0.001 and s[0] != "":
		if s[0] == "down":
			b._fall_down(8.0, "쓰러졌다! 지금이다!")
		else:
			b.start(s[0])
	if t >= float(s[1]):
		if s[3] == null:
			p.look_at(Vector3(s[4].x, p.global_position.y, s[4].z))
			p.head.rotation.x = 0.28 if s[4].y > 3.0 else 0.06
			p.camera.make_current()
		else:
			_cam.global_position = s[3]
			_cam.look_at(s[4])
			_cam.make_current()
		b.active = true
		var bar := _game.boss_fight.bar
		bar._show = 1.0
		b.hp = roundi(b.max_hp * (0.86 if s[5] == 1 else 0.52))
		bar.goal = _game.boss_fight.book.goals[s[5]]
		if _list[0] == "menu":
			_game.hud.show_menu("boss")
		paused = true
		_draw(true)
		_wait = 0
	return false
