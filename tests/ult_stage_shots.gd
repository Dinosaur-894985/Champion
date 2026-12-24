extends SceneTree
## 필살기 한 번을 단계별로 찍는다 (모으기 → 터지기 → 남는 흔적). 찍는 화면만 그려서 클라우드에서도 빠르다.
## 실행: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##        godot --fixed-fps 60 --resolution 1600x900 -s res://tests/ult_stage_shots.gd -- shots=폴더 [weapon=greatsword]
##        [view=side|fp] [q=high] [map=a] [gap=5] [at=-0.4,0.05,0.2,0.5,1.2]   (at = 휘두른 뒤 초, 음수 = 그 전)
## view=side 는 AI 가 쓰는 것을 옆에서, view=fp 는 내가 쓰는 것을 1인칭으로. hold = 모으는 시간(초). paint=jade 처럼 주면 숙련도 색으로

const GAME := preload("res://scenes/main.tscn")

var _o := {"shots": "user://ult_stage", "weapon": "greatsword", "view": "side", "q": "high", "map": "a", "gap": "5",
		"at": "-0.35,0.05,0.2,0.5,1.2", "hold": "1.6", "paint": ""}
var _game: Node
var _f := 0
var _cam: Camera3D
var _at: Array = []
var _strike := -1
var _cast := -1
var _shoot := ""
var _wait := 0


func _initialize() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		_o[kv[0]] = kv[1]
	for s in str(_o.at).split(","):
		_at.append(float(s))
	DirAccess.make_dir_recursive_absolute(_o.shots)
	GameSettings.ensure_loaded()
	GameSettings.quality = "low"
	root.disable_3d = true
	var fp: bool = _o.view == "fp"
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = _o.weapon if fp else "sword"
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = "sword" if fp else _o.weapon
	for b in [Game.test_player_build, Game.current_opponent]:
		b.paint = WeaponMastery.clean({"trail": _o.paint, "fx": _o.paint})
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	Game.map_choice = _o.map
	_game = GAME.instantiate()
	root.add_child(_game)


## 찍지 않는 동안은 3D 를 아예 그리지 않는다 (CPU 로 그리는 클라우드에서 몇 배 빠르다)
func _draw(on: bool) -> void:
	root.disable_3d = not on
	GameSettings.quality = _o.q if on else "low"
	GameSettings.apply_graphics()
	GameSettings.quality = _o.q   # 이펙트 조각 수는 늘 찍을 화질대로


func _process(_delta: float) -> bool:
	if _shoot != "":
		# 그리기를 켠 다음 화면에서 찍는다. 그동안 게임 시간은 멈춰 둔다
		_wait += 1
		if _wait >= 4:
			root.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_o.shots, _shoot], 0.93)
			print("SHOT ", _shoot, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			_shoot = ""
			paused = false
			_draw(false)
			if _at.is_empty():
				quit(0)
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if _f == 0 and not p.controls_enabled:
		return false
	_f += 1
	var fp: bool = _o.view == "fp"
	var gap := float(_o.gap)
	if _f == 1:
		if _game.arena.director:
			_game.arena.director.running = false
		_game.hud.visible = false
		for d in [p, ai]:
			d.hp = 100000
			d.max_hp = 100000
		p.controls_enabled = fp
	if _f == 30:
		var c := Vector3(0, 0.1, 0)
		p.global_position = c + Vector3(0, 0, gap * 0.5)
		p.rotation.y = 0.0
		ai.global_position = c - Vector3(0, 0, gap * 0.5)
		ai.rotation.y = PI
		ai.velocity = Vector3.ZERO
		if not fp:
			_cam = Camera3D.new()
			_cam.fov = 58.0
			_game.add_child(_cam)
			p.head.visible = false
			_cam.global_position = c + Vector3(6.4, 2.6, 0.6)
			_cam.look_at(c + Vector3(0, 1.15, 0.9), Vector3.UP)
			_cam.make_current()
	if _f == 44:
		_draw(false)
	if _f == 45:
		_cast = _f
		if fp:
			p.gauge = Weapons.GAUGE_MAX
			Input.action_press("special")
			p.try_special()
		else:
			ai.active = true
			ai.gauge = Weapons.GAUGE_MAX
			ai._dist = gap
			ai._dir = Vector3(0, 0, 1)
			ai.sm.go("idle")
			ai._start_attack("special")
			ai._windup_len = float(_o.hold)
	if fp and _cast > 0 and _f == _cast + int(float(_o.hold) * 60.0):
		Input.action_release("special")
	if _cast > 0 and _strike < 0:
		if (fp and p._ult.has("k") and not Input.is_action_pressed("special")) or (not fp and ai.state == "strike"):
			_strike = _f
	if _cast > 0 and not _at.is_empty():
		var t: float = _at[0]
		var now := _f >= _cast + int((float(_o.hold) + t) * 60.0) if t < 0.0 else (_strike > 0 and _f >= _strike + int(t * 60.0))
		if now:
			_at.pop_front()
			_shoot = "%s_%s_%+.2f" % [_o.weapon, _o.view, t]
			_wait = 0
			paused = true
			_draw(true)
	if _f > 900:
		print("NO SHOT")
		quit(1)
	return false
