extends SceneTree
## 움직임 필름 (눈으로 확인용): 결투사 하나를 비스듬히 세워 동작을 시간 순서대로 찍는다.
##   walk / run / jump / attack / block 을 장면마다 여러 장 → 폴더에 strip_장면_번호.png
##   그다음 옆걸음 / 뒷걸음 / 약하게 맞기 / 세게 맞기 / 쓰러지기 / 승리 (믹사모 동작 확인용)
##   ual=1 : Quaternius UAL 동작만 (전력 질주 / 미끄러지기 / 넘어졌다 일어나기 / 막기 깨짐 / 쓰러지기 3번째)
## 실행: xvfb-run godot --fixed-fps 60 -s res://tests/motion_strips.gd -- shots=폴더 [weapon=sword] [move=slash1]

const GAME := preload("res://scenes/main.tscn")
const DT := 1.0 / 60.0

var _game: Node
var _dir := ""
var _weapon := "sword"
var _move := "slash1"
var _rig: BodyRig
var _cam: Camera3D
var _frame := 0
var _plan: Array = []   # [장면, 시작 프레임, 길이, 찍는 간격]
var _vel := Vector3.ZERO
var _vy := 0.0
var _lineup := false   # lineup=1 : 무기 9가지를 한 줄로 세워 서 있기/달리기/준비/휘두르기 한 장씩
var _rigs: Array[BodyRig] = []
var _ual := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			_dir = a.substr(6)
		elif a.begins_with("weapon="):
			_weapon = a.substr(7)
		elif a.begins_with("move="):
			_move = a.substr(5)
		elif a == "ual=1":
			_ual = true
		elif a == "lineup=1":
			_lineup = true
		elif a == "mocap=0":
			MocapLayer.enabled = false   # 예전 코드 움직임 (비교용)
	Game.next_mode = "duel"
	Game.test_player_build = CharacterBuild.new()
	Game.current_opponent = CharacterBuild.preset("검객")
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_d: float) -> bool:
	_frame += 1
	if _lineup:
		return _lineup_process()
	if _frame == 4:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_game.duelist.visible = false
		_game.duelist.active = false
		_game.arena.director.running = false
		var b := CharacterBuild.preset("검객")
		b.weapon = _weapon
		var h := Node3D.new()
		_game.add_child(h)
		h.position = Vector3(0, 0.1, 0)
		h.rotation.y = PI - deg_to_rad(65)
		_rig = BodyRig.new()
		_rig.build = b
		_rig.weapon = _weapon
		h.add_child(_rig)
		_rig.set_pose(MoveSet.BODY_POSES.guard, 30.0)
		_cam = Camera3D.new()
		_cam.fov = 40
		_game.add_child(_cam)
		_cam.current = true
		_cam.global_position = Vector3(0, 1.1, 5.2)
		_cam.look_at(Vector3(0, 0.95, 0.0))
	if _rig == null or _frame < 5:
		return false
	if _ual:
		return _ual_process(_frame - 5)
	var t := _frame - 5
	# 장면: 0~ 걷기(60), 60~ 달리기(60), 120~ 점프(70), 190~ 공격(60), 250~ 막기(30)
	if t == 0:
		_vel = Vector3(0, 0, -3.0)
	elif t == 60:
		_vel = Vector3(0, 0, -7.2)
	elif t == 120:
		_vel = Vector3(0, 0, -3.0)
		_vy = 6.5
		_rig.airborne = true
	elif t == 190:
		_vel = Vector3.ZERO
		var m := Weapons.move(_weapon, _move)
		_rig.set_pose(m.body.windup, 2.5 / float(m.get("ai_windup", 0.45)), str(m.get("hand", "")))
	var m2 := Weapons.move(_weapon, _move)
	var wind_f := int(float(m2.get("ai_windup", 0.45)) * 60.0)
	if t == 190 + wind_f:
		_rig.set_pose(m2.body.strike, 30.0, str(m2.get("hand", "")))
	elif t == 190 + wind_f + 6:
		_rig.set_pose(MoveSet.BODY_POSES.guard, 10.0)
	elif t == 280:
		_rig.set_pose(MoveSet.BODY_POSES.block_high, 22.0)
	elif t == 310:
		_rig.set_pose(MoveSet.BODY_POSES.guard, 22.0)
		_vel = Vector3(3.0, 0, 0)
	elif t == 360:
		_vel = Vector3(0, 0, 3.0)
	elif t == 410:
		_vel = Vector3.ZERO
		_rig.hit_kick(Vector3(0, 0, 1), 1.0)
	elif t == 460:
		_rig.hit_kick(Vector3(0, 0, 1), 2.4)
	elif t == 540:
		_rig.fall(Vector3(0, 0, 1))
	elif t == 640:
		_rig.frozen = false
		_rig.celebrate()
	if _rig.airborne:
		_vy -= 18.0 * DT
		_rig.vy = _vy
		if t > 120 and _vy < -6.5:
			_rig.airborne = false
			_vel = Vector3.ZERO
	_rig.animate(DT, _vel)
	# 찍기
	var shoot := ""
	if t >= 20 and t < 60 and (t - 20) % 5 == 0:
		shoot = "a_walk_%02d" % ((t - 20) / 5)
	elif t >= 80 and t < 120 and (t - 80) % 5 == 0:
		shoot = "b_run_%02d" % ((t - 80) / 5)
	elif t >= 120 and t < 190 and (t - 120) % 7 == 0:
		shoot = "c_jump_%02d" % ((t - 120) / 7)
	elif t >= 190 and t < 280 and (t - 190) % 5 == 0:
		shoot = "d_attack_%02d" % ((t - 190) / 5)
	elif t >= 280 and t < 310 and (t - 280) % 5 == 0:
		shoot = "e_block_%02d" % ((t - 280) / 5)
	elif t >= 320 and t < 360 and (t - 320) % 5 == 0:
		shoot = "f_strafe_%02d" % ((t - 320) / 5)
	elif t >= 370 and t < 410 and (t - 370) % 5 == 0:
		shoot = "g_back_%02d" % ((t - 370) / 5)
	elif t >= 410 and t < 460 and (t - 410) % 5 == 0:
		shoot = "h_hit_%02d" % ((t - 410) / 5)
	elif t >= 460 and t < 540 and (t - 460) % 8 == 0:
		shoot = "i_hitbig_%02d" % ((t - 460) / 8)
	elif t >= 540 and t < 640 and (t - 540) % 10 == 0:
		shoot = "j_die_%02d" % ((t - 540) / 10)
	elif t >= 640 and t < 880 and (t - 640) % 24 == 0:
		shoot = "k_win_%02d" % ((t - 640) / 24)
	if shoot != "":
		root.get_texture().get_image().save_png(_dir.path_join("%s_%s.png" % [_weapon, shoot]))
	if t >= 880:
		quit(0)
	return false


## UAL 동작 필름: 0~ 전력 질주(50), 50~ 미끄러지기(60), 110~ 넘어졌다 일어나기(80), 190~ 막기 깨짐(70), 260~ 쓰러지기(120)
func _ual_process(t: int) -> bool:
	if t == 0:
		_vel = Vector3(0, 0, -7.2)
	elif t == 50:
		_vel = Vector3(0, 0, -8.5)
		_rig.low = 1.0
	elif t == 100:
		_rig.low = 0.0
		_vel = Vector3.ZERO
	elif t == 110:
		_rig.hit_kick(Vector3(0, 0, 1), 2.4)
		_rig.react("knockdown")
	elif t == 190:
		_rig.hit_kick(Vector3(0, 0, 1), 2.4)
		_rig.react("guard_break")
	elif t == 260:
		_rig.frozen = true
		_rig._mo.play_full("die_side", 1.6)
	_rig.animate(DT, _vel)
	var shoot := ""
	if t >= 20 and t < 50 and (t - 20) % 5 == 0:
		shoot = "a_sprint_%02d" % ((t - 20) / 5)
	elif t >= 50 and t < 110 and (t - 50) % 6 == 0:
		shoot = "b_slide_%02d" % ((t - 50) / 6)
	elif t >= 110 and t < 190 and (t - 110) % 6 == 0:
		shoot = "c_knock_%02d" % ((t - 110) / 6)
	elif t >= 190 and t < 260 and (t - 190) % 7 == 0:
		shoot = "d_gbreak_%02d" % ((t - 190) / 7)
	elif t >= 260 and t < 380 and (t - 260) % 10 == 0:
		shoot = "e_die_%02d" % ((t - 260) / 10)
	if shoot != "":
		root.get_texture().get_image().save_png(_dir.path_join("%s_%s.png" % [_weapon, shoot]))
	if t >= 380:
		quit(0)
	return false


func _lineup_process() -> bool:
	if _frame == 4:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_game.duelist.visible = false
		_game.duelist.active = false
		_game.arena.director.running = false
		_game.player.visible = false
		var ws: Array = Weapons.ORDER
		for i in ws.size():
			var b := CharacterBuild.preset("검객")
			b.weapon = ws[i]
			var h := Node3D.new()
			_game.add_child(h)
			h.position = Vector3(-((ws.size() - 1) * 0.5) + i * 1.0, 0.1, 2.5)
			h.rotation.y = PI - deg_to_rad(40)
			var r := BodyRig.new()
			r.build = b
			r.weapon = ws[i]
			h.add_child(r)
			r.set_pose(MoveSet.BODY_POSES.guard, 30.0)
			_rigs.append(r)
		_cam = Camera3D.new()
		_cam.fov = 50
		_game.add_child(_cam)
		_cam.current = true
		_cam.fov = 40
		_cam.global_position = Vector3(0, 1.1, 9.0)
		_cam.look_at(Vector3(0, 0.95, 2.5))
	if _frame <= 4:
		return false
	for r in _rigs:
		r.animate(DT, _vel)
	match _frame:
		50:
			_save("1_stance")
			_vel = Vector3(0, 0, -7.2)
		91:
			_save("2_run")
			_vel = Vector3.ZERO
			for r in _rigs:
				var m := Weapons.move(r.weapon, _move)
				r.set_pose(m.body.windup, 8.0, str(m.get("hand", "")))
		130:
			_save("3_windup")
			for r in _rigs:
				var m := Weapons.move(r.weapon, _move)
				r.set_pose(m.body.strike, 30.0, str(m.get("hand", "")))
		138:
			_save("4_strike")
			quit(0)
	return false


func _save(n: String) -> void:
	root.get_texture().get_image().save_png(_dir.path_join("lineup_%s.png" % n))
