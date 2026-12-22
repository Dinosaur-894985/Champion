extends SceneTree
## 소개영상(트레일러)용 장면 녹화. 장면마다 따로 돌려 avi 하나씩 만든다.
## 실행: xvfb-run -a -s "-screen 0 1920x1080x24" godot --resolution 1920x1080 --fixed-fps 30 \
##        --write-movie /tmp/t/장면.avi -s res://tests/trailer_video.gd -- shot=장면
## 합치기(글자·음악): tools/trailer/make_trailer.sh
## 장면: open fp_sword fp_daggers fp_hammer fp_magic fp_bow fp_pistol fp_kusa squad editor finish

const GAME := preload("res://scenes/main.tscn")

## map, me(무기), skills, style, color, opp(정해진 상대), squad, cam(fp/orbit/chase), frames, ev{프레임: 할 일}
const SHOTS := {
	"open": {"map": "a", "me": "sword", "skills": ["wall", "blink"], "style": "guard", "color": 0, "opp": "광전사",
		"cam": "orbit", "frames": 200},
	"fp_sword": {"map": "a", "me": "sword", "skills": ["wall", "haste"], "style": "guard", "color": 0, "opp": "탱커",
		"cam": "fp", "frames": 190, "ev": {95: "special"}},
	"fp_daggers": {"map": "b", "me": "daggers", "skills": ["blink", "haste"], "style": "gale", "color": 2, "opp": "사냥꾼",
		"cam": "fp", "frames": 180, "ev": {40: "skill:haste", 110: "special"}},
	"fp_hammer": {"map": "d", "me": "hammer", "skills": ["iron_guard", "wall"], "style": "mech", "color": 1, "opp": "검객",
		"cam": "fp", "frames": 170, "ev": {70: "special"}},
	"fp_magic": {"map": "c", "me": "magic", "skills": ["reflect", "time_slow"], "style": "pilgrim", "color": 6, "opp": "봉술가",
		"cam": "fp", "frames": 250, "ev": {30: "skill:time_slow", 200: "special"}},
	"fp_bow": {"map": "b", "me": "bow", "skills": ["mark", "blink"], "style": "lancer", "color": 5, "opp": "망치꾼",
		"cam": "fp", "frames": 250, "ev": {25: "skill:mark", 200: "special"}},
	"fp_pistol": {"map": "d", "me": "pistol", "skills": ["blink", "double_jump"], "style": "gale", "color": 3, "opp": "격투가",
		"cam": "fp", "frames": 250, "ev": {200: "special"}},
	"fp_shuriken": {"map": "a", "me": "shuriken", "skills": ["reflect", "double_jump"], "style": "shadow", "color": 2, "opp": "광전사",
		"cam": "fp", "frames": 250, "ev": {200: "special"}},
	"fp_kusa": {"map": "c", "me": "kusarigama", "skills": ["wall", "double_jump"], "style": "shadow", "color": 4, "opp": "궁수",
		"cam": "fp", "frames": 170, "ev": {100: "special"}},
	"squad": {"map": "c", "me": "greatsword", "skills": ["iron_guard", "sprint"], "style": "heavy", "color": 0, "opp": "암살자",
		"squad": 3, "cam": "fp", "frames": 210, "ev": {120: "special"}},
	"fly_a": {"map": "a", "me": "sword", "skills": [], "style": "guard", "color": 0, "cam": "fly", "frames": 100},
	"fly_b": {"map": "b", "me": "sword", "skills": [], "style": "guard", "color": 0, "cam": "fly", "frames": 100},
	"fly_c": {"map": "c", "me": "sword", "skills": [], "style": "guard", "color": 0, "cam": "fly", "frames": 100},
	"fly_d": {"map": "d", "me": "sword", "skills": [], "style": "guard", "color": 0, "cam": "fly", "frames": 100},
	"fly_p": {"map": "a", "me": "sword", "skills": [], "style": "guard", "color": 0, "cam": "fly", "frames": 100, "practice": true},
	"lineup": {"map": "a", "me": "sword", "skills": [], "style": "guard", "color": 0, "cam": "lineup", "frames": 160},
	# 보여주기용 플레이 영상 (자막 없음)
	"sk_grapple": {"map": "a", "me": "spear", "skills": ["grapple", "double_jump"], "style": "lancer", "color": 5, "opp": "검객",
		"cam": "fp", "frames": 220, "ev": {40: "skill:grapple", 135: "skill:grapple", 185: "special"}},
	"sk_blink": {"map": "b", "me": "sword", "skills": ["blink", "rewind"], "style": "guard", "color": 0, "opp": "광전사",
		"cam": "fp", "frames": 230, "ev": {50: "skill:blink", 140: "skill:rewind", 190: "skill:blink"}},
	"sk_decoy": {"map": "d", "me": "daggers", "skills": ["decoy", "time_slow"], "style": "shadow", "color": 4, "opp": "탱커",
		"cam": "fp", "frames": 220, "ev": {40: "skill:time_slow", 120: "skill:decoy", 170: "special"}},
	"sk_reflect": {"map": "c", "me": "staff", "skills": ["reflect", "sprint"], "style": "monk", "color": 6, "opp": "궁수",
		"cam": "fp", "frames": 220, "ev": {30: "skill:sprint", 90: "skill:reflect", 160: "special"}},
	"duo": {"map": "b", "me": "sword", "skills": ["wall", "haste"], "style": "gale", "color": 0, "opp": "사슬꾼", "squad": 2,
		"cam": "fp", "frames": 240, "ev": {60: "skill:haste", 150: "special"}},
	"duel_long": {"map": "d", "me": "greatsword", "skills": ["iron_guard", "sprint"], "style": "mech", "color": 1, "opp": "사냥꾼",
		"cam": "fp", "frames": 360, "ev": {120: "skill:sprint", 240: "special"}},
	"train": {"map": "a", "me": "sword", "skills": ["wall", "blink"], "style": "guard", "color": 0, "cam": "dummy", "frames": 260,
		"practice": true, "ev": {150: "special"}},
	# 새 필살기(2026-12-06) 영상: 무기마다 필살기를 두 번씩 노린다 (ult: 조건이 맞으면 R)
	"u_sword": {"map": "a", "me": "sword", "skills": ["wall", "haste"], "style": "guard", "color": 0, "opp": "탱커", "cam": "fp", "frames": 250, "ult": true},
	"u_greatsword": {"map": "d", "me": "greatsword", "skills": ["iron_guard", "sprint"], "style": "mech", "color": 1, "opp": "암살자", "cam": "fp", "frames": 250, "ult": true},
	"u_daggers": {"map": "b", "me": "daggers", "skills": ["blink", "haste"], "style": "gale", "color": 2, "opp": "사냥꾼", "cam": "fp", "frames": 250, "ult": true},
	"u_spear": {"map": "a", "me": "spear", "skills": ["grapple", "double_jump"], "style": "lancer", "color": 5, "opp": "검객", "cam": "fp", "frames": 250, "ult": true},
	"u_staff": {"map": "c", "me": "staff", "skills": ["reflect", "sprint"], "style": "monk", "color": 6, "opp": "궁수", "cam": "fp", "frames": 250, "ult": true},
	"u_shuriken": {"map": "a", "me": "shuriken", "skills": ["reflect", "double_jump"], "style": "shadow", "color": 2, "opp": "광전사", "cam": "fp", "frames": 250, "ult": true},
	"u_fists": {"map": "d", "me": "fists", "skills": ["rewind", "haste"], "style": "brawler", "color": 7, "opp": "검객", "cam": "fp", "frames": 250, "ult": true},
	"u_kusarigama": {"map": "c", "me": "kusarigama", "skills": ["wall", "double_jump"], "style": "shadow", "color": 4, "opp": "총잡이", "cam": "fp", "frames": 250, "ult": true},
	"u_bow": {"map": "b", "me": "bow", "skills": ["mark", "blink"], "style": "lancer", "color": 5, "opp": "망치꾼", "cam": "fp", "frames": 250, "ult": true},
	"u_hammer": {"map": "d", "me": "hammer", "skills": ["iron_guard", "wall"], "style": "mech", "color": 1, "opp": "총잡이", "cam": "fp", "frames": 250, "ult": true},
	"u_pistol": {"map": "b", "me": "pistol", "skills": ["blink", "double_jump"], "style": "gale", "color": 3, "opp": "격투가", "cam": "fp", "frames": 250, "ult": true},
	"u_magic": {"map": "c", "me": "magic", "skills": ["reflect", "time_slow"], "style": "pilgrim", "color": 6, "opp": "봉술가", "cam": "fp", "frames": 250, "ult": true},
	"u_squad": {"map": "c", "me": "greatsword", "skills": ["iron_guard", "sprint"], "style": "heavy", "color": 0, "opp": "암살자", "squad": 3, "cam": "fp", "frames": 260, "ult": true},
	"editor2": {"map": "a", "me": "sword", "skills": ["wall", "blink"], "style": "guard", "color": 0, "cam": "editor", "frames": 300, "seq2": true},
	# 2026-12-22 소개영상 다시: 스킬을 섞고 막고 피하는 역동적 싸움 (어려움 AI, 필살기 두 번)
	"d_sword": {"map": "a", "me": "sword", "skills": ["blink", "rewind"], "style": "guard", "color": 0, "opp": "광전사", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_greatsword": {"map": "d", "me": "greatsword", "skills": ["grapple", "iron_guard"], "style": "mech", "color": 1, "opp": "검객", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_daggers": {"map": "b", "me": "daggers", "skills": ["haste", "decoy"], "style": "gale", "color": 2, "opp": "사냥꾼", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_spear": {"map": "c", "me": "spear", "skills": ["grapple", "time_slow"], "style": "lancer", "color": 5, "opp": "사슬꾼", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_hammer": {"map": "d", "me": "hammer", "skills": ["sprint", "iron_guard"], "style": "mech", "color": 3, "opp": "암살자", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_kusa": {"map": "a", "me": "kusarigama", "skills": ["blink", "time_slow"], "style": "shadow", "color": 4, "opp": "궁수", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_fists": {"map": "c", "me": "fists", "skills": ["haste", "rewind"], "style": "brawler", "color": 7, "opp": "검객", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_staff": {"map": "b", "me": "staff", "skills": ["reflect", "sprint"], "style": "monk", "color": 6, "opp": "총잡이", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_bow": {"map": "b", "me": "bow", "skills": ["mark", "blink"], "style": "lancer", "color": 5, "opp": "망치꾼", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_pistol": {"map": "c", "me": "pistol", "skills": ["blink", "decoy"], "style": "gale", "color": 3, "opp": "격투가", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_magic": {"map": "a", "me": "magic", "skills": ["reflect", "time_slow"], "style": "pilgrim", "color": 6, "opp": "봉술가", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	"d_shuriken": {"map": "d", "me": "shuriken", "skills": ["blink", "reflect"], "style": "shadow", "color": 2, "opp": "광전사", "cam": "fp", "frames": 260, "ult": true, "dyn": true, "diff": "hard"},
	# AI 협공 (PR #120): 둘러싸고 함께 덤비는 1대2·1대3
	"co_2": {"map": "c", "me": "sword", "skills": ["blink", "iron_guard"], "style": "guard", "color": 0, "opp": "검객", "squad": 2, "cam": "fp", "frames": 300, "ult": true, "dyn": true, "diff": "hard"},
	"co_3": {"map": "a", "me": "greatsword", "skills": ["grapple", "time_slow"], "style": "mech", "color": 1, "opp": "광전사", "squad": 3, "cam": "fp", "frames": 300, "ult": true, "dyn": true, "diff": "hard"},
	"d_finish": {"map": "b", "me": "sword", "skills": ["blink", "haste"], "style": "guard", "color": 0, "opp": "검객", "cam": "fp", "frames": 260, "finish": true, "dyn": true},
	"editor": {"map": "a", "me": "sword", "skills": ["wall", "blink"], "style": "guard", "color": 0, "cam": "editor", "frames": 210},
	"finish": {"map": "a", "me": "spear", "skills": ["wall", "double_jump"], "style": "lancer", "color": 0, "opp": "수리검사",
		"cam": "fp", "frames": 250, "finish": true},
}

var _shot := "fp_sword"
var _res := Vector2i(1920, 1080)
var _cfg: Dictionary
var _game: Node
var _f := 0
var _cam: Camera3D
var _yaw := 0.0
var _pitch := -4.0
var _orbit := 0.0
var _hold := 0
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="):
			_shot = a.substr(5)
		elif a.begins_with("res="):
			var r := a.substr(4).split("x")
			_res = Vector2i(int(r[0]), int(r[1]))
	_cfg = SHOTS[_shot]
	_rng.seed = hash(_shot)
	seed(hash(_shot))
	GameSettings.ensure_loaded()
	GameSettings.resolution = _res
	GameSettings.window_mode = "windowed"
	Game.record_results = false
	Game.map_choice = _cfg.map
	Game.mix_override = 1
	Game.rounds_override = 1
	Game.difficulty = str(_cfg.get("diff", "normal"))
	var me := CharacterBuild.new()
	me.name = "바운드"
	me.weapon = _cfg.me
	me.skills = _cfg.skills.duplicate()
	me.color = _cfg.color
	me.wear_set(_cfg.style)
	me.parts["back"] = "cape" if OutfitGear.BACK_ORDER.has("cape") else me.parts["back"]
	Game.test_player_build = me
	if _cfg.has("opp"):
		Game.opponent_mode = "preset"
		Game.opponent_preset = _cfg.opp
		Game.current_opponent = CharacterBuild.preset(_cfg.opp)
	Game.squad_size = int(_cfg.get("squad", 1))
	Game.current_squad = []
	Game.next_mode = "practice" if _cfg.cam in ["editor", "fly", "lineup", "dummy"] else "duel"
	Game.test_practice_map = _cfg.get("practice", false)
	_game = GAME.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_f += 1
	# 숫자 세기를 건너뛴다 (처음 몇 프레임만 시간을 빨리 돌린다)
	if _f == 1 and Game.next_mode == "duel":
		Engine.time_scale = 12.0
	if _f == 12:
		Engine.time_scale = 1.0
	# 숫자 세기를 건너뛰면 '싸워라!' 글자가 남는다 → 처음 잠깐 숨긴다
	# 녹화는 실제 시간보다 느려서 '싸워라!' 글자가 계속 남는다 → 조금 보여준 뒤 지운다
	if _f == 40 and _game.hud.get("_match_fx") != null:
		_game.hud._match_fx.clear()
		_game.hud._match_fx.queue_redraw()
	if _f >= _cfg.frames:
		quit()
		return false
	if _cfg.cam == "editor":
		_editor_step()
		return false
	if _cfg.cam == "fly":
		_fly_step()
		return false
	if _cfg.cam == "lineup":
		_lineup_step()
		return false
	if _cfg.cam == "dummy":
		_dummy_step()
		return false
	var p: Player = _game.player
	if _f == 2:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not _cfg.get("dyn", false):
			p.max_hp = 100000
			p.hp = 100000
	# 역동 장면: 체력 칸이 실제처럼 깎이되 쓰러지지는 않게 (45% 아래로 가면 80% 로)
	if _cfg.get("dyn", false) and p.hp < p.max_hp * 0.45:
		p.hp = int(p.max_hp * 0.8)
		p.hp_changed.emit(p.hp, p.max_hp)
	if _f < 12:
		_face(p, 1.0)
		return false
	var ai: Duelist = _nearest(p)
	if ai == null:
		return false
	if _cfg.get("finish", false):
		_finish_step(p, ai)
	else:
		_pilot(p, ai)
		if _cfg.get("ult", false):
			_ult_step(p, ai)
		var ev: Dictionary = _cfg.get("ev", {})
		if ev.has(_f):
			_event(p, str(ev[_f]))
	if _cfg.cam != "fp":
		_third_person(p, ai)
	return false


func _nearest(p: Player) -> Duelist:
	var best: Duelist = null
	for d in _game.duelists:
		if is_instance_valid(d) and not d.dead:
			if best == null or d.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = d
	if best == null and is_instance_valid(_game.duelist):
		best = _game.duelist
	return best


## 새 필살기: 무기마다 알맞은 거리·때에 R 을 누른다. 모으는 것(대검·활)은 누르고 있다가 놓고,
## 수리검 궤도는 조금 뒤 한 번 더 눌러 날린다. 한 장면에 두 번까지.
var _ult_n := 0
var _ult_last := -999
var _ult_hold := 0
var _ult_refire := -1


func _ult_step(p: Player, ai: Duelist) -> void:
	if _ult_hold > 0:
		_ult_hold -= 1
		if _ult_hold == 0:
			Input.action_release("special")
	if _ult_refire > 0 and _f >= _ult_refire:
		_ult_refire = -1
		p.try_special()
	if _ult_n >= 2 or _f < 70 or _f - _ult_last < 95 or _f > _cfg.frames - 60:
		return
	var to := ai.global_position - p.global_position
	to.y = 0.0
	var d := to.length()
	var ok := false
	match p.weapon:
		"sword":
			ok = d < 3.4 and ai.state == "windup"   # 받아치기: 상대가 휘두르려 할 때
		"greatsword":
			ok = d < 7.0
		"daggers", "fists", "staff", "kusarigama":
			ok = d < 5.0
		"hammer":
			ok = d > 4.0 and d < 11.0
		"spear":
			ok = d > 3.0 and d < 12.0
		_:
			ok = d < 13.0
	if not ok and _f - _ult_last < 150:
		return   # 오래 못 쓰면 조건 없이 쓴다
	p.gauge = Weapons.GAUGE_MAX
	Input.action_press("special")
	p.try_special()
	_ult_n += 1
	_ult_last = _f
	print("ULT %s frame=%d dist=%.1f state=%s" % [p.weapon, _f, d, p.sm.state])
	_ult_hold = 45 if p.weapon in ["greatsword", "bow"] else 4
	if p.weapon == "shuriken":
		_ult_refire = _f + 80


func _event(p: Player, e: String) -> void:
	if e == "special":
		p.gauge = Weapons.GAUGE_MAX
		p.try_special()
	elif e.begins_with("skill:"):
		p.use_skill(e.substr(6))


func _face(p: Player, k: float) -> void:
	var ai: Duelist = _nearest(p)
	if ai == null:
		return
	var to := ai.global_position + Vector3.UP * 1.1 - p.camera.global_position
	var yaw := rad_to_deg(atan2(-to.x, -to.z))
	var pitch := rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))
	while yaw - _yaw > 180.0:
		yaw -= 360.0
	while yaw - _yaw < -180.0:
		yaw += 360.0
	_yaw = lerpf(_yaw, yaw, k)
	_pitch = lerpf(_pitch, clampf(pitch, -25.0, 15.0), k)
	p.rotation.y = deg_to_rad(_yaw)
	p.head.rotation.x = deg_to_rad(_pitch)


## 공격적인 자동 조종: 다가가서 베고, 상대가 칼을 들면 막아 튕겨낸다
func _pilot(p: Player, ai: Duelist) -> void:
	_face(p, 0.25)
	var to := ai.global_position - p.global_position
	to.y = 0.0
	var dist := to.length()
	var w: Dictionary = Weapons.get_weapon(p.weapon)
	var ranged: bool = w.get("ranged", false) or p.weapon in ["bow", "pistol", "magic", "shuriken"]
	if ranged:
		_kite(p, ai, dist)
		return
	var want := 7.0 if ranged else 2.0
	if dist > want + 0.6:
		Input.action_press("move_forward")
		Input.action_release("move_back")
	elif ranged and dist < want - 2.5:
		Input.action_press("move_back")
		Input.action_release("move_forward")
	else:
		Input.action_release("move_forward")
		Input.action_release("move_back")
	# 옆걸음으로 움직임을 준다
	if _f % 90 < 30:
		Input.action_press("move_left")
	else:
		Input.action_release("move_left")
	if _cfg.get("dyn", false):
		_dyn_skills(p, ai, dist)
	var threat: bool = ai.state == "windup" and (ai._windup_len - ai._state_t) < 0.16 and dist < 3.4
	if threat and _cfg.get("dyn", false):
		# 상대가 휘두를 때마다 막기·옆으로 피하기·뛰어오르기 중 하나 (한 번 정하면 그 공격 동안 유지)
		if _react_pick == "":
			var r := _rng.randf()
			_react_pick = "block" if r < 0.5 else ("dodge" if r < 0.85 else "jump")
		match _react_pick:
			"dodge":
				p.try_dash(Vector2(-1.0 if _rng.randf() < 0.5 else 1.0, 0.0))
				_counter_at = _f + 8
				return
			"jump":
				Input.action_press("jump")
				_jump_release = _f + 3
				_counter_at = _f + 10
				return
	if ai.state != "windup":
		_react_pick = ""
	if _jump_release > 0 and _f >= _jump_release:
		_jump_release = -1
		Input.action_release("jump")
	if _counter_at > 0 and _f >= _counter_at and dist < 3.2:
		_counter_at = -1
		p.attack_pressed(["left", "right", "up"][_rng.randi_range(0, 2)], 0.0)
		_hold = 2
	if threat:
		p.set_guard(ai.attack_dir() if ai.attack_dir() != "" else "side")
		Input.action_press("block")
		return
	elif p.blocking and ai.state != "strike":
		Input.action_release("block")
	if _hold > 0:
		_hold -= 1
		if _hold == 0:
			p.attack_released()
		return
	var reach := 9.5 if ranged else 2.8
	if dist < reach and p.sm.state in ["free", "attack"] and _f % (14 if not ranged else 18) == 0:
		var dirs := ["left", "right", "up", "down", "mid"]
		p.attack_pressed(dirs[_rng.randi_range(0, dirs.size() - 1)], _rng.randf_range(-1, 1))
		_hold = 10 if p.weapon == "bow" else 2


var _react_pick := ""
var _counter_at := -1
var _jump_release := -1
var _skill_last := -999


## 스킬을 때맞춰 쓴다: 이동 스킬은 멀 때 파고들기, 지키는 스킬은 상대가 휘두를 때
func _dyn_skills(p: Player, ai: Duelist, dist: float) -> void:
	if _f - _skill_last < 40 or not p.sm.state in ["free", "attack", "block"]:
		return
	for sk in p.build.skills:
		if not CharacterBuild.SKILLS[sk].active or not p.skills.can_use(sk):
			continue
		var go := false
		match sk:
			"blink", "grapple", "haste", "sprint":
				go = dist > 5.0
			"mark":
				go = dist < 10.0
			"reflect", "iron_guard", "time_slow", "decoy", "rewind":
				go = ai.state == "windup" and dist < 4.0
		if go and p.use_skill(sk):
			_skill_last = _f
			print("SKILL %s frame=%d" % [sk, _f])
			return


func _blocked(p: Player, dir: Vector3) -> bool:
	dir.y = 0.0
	if dir.length() < 0.01:
		return false
	var from := p.global_position + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 2.5)
	q.exclude = [p.get_rid()]
	return not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 원거리 무기: 거리를 벌리고, 옆으로 돌며 쏘고, 붙으면 뒤로 빠진다
var _kite_side := 1


func _kite(p: Player, ai: Duelist, dist: float) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(a)
	if _cfg.get("dyn", false):
		_dyn_skills(p, ai, maxf(0.0, 10.0 - dist))   # 원거리는 가까울 때 빠지는 스킬로
	if _f % 50 == 0:
		_kite_side = -_kite_side
	var side := "move_right" if _kite_side > 0 else "move_left"
	if dist > 13.0:
		Input.action_press("move_forward")
	elif dist < 8.0:
		# 뒤가 막혔으면(벽·기둥) 물러나지 말고 옆으로 돈다
		if not _blocked(p, p.global_transform.basis.z):
			Input.action_press("move_back")
		elif _blocked(p, p.global_transform.basis.x * float(_kite_side)):
			_kite_side = -_kite_side
			side = "move_right" if _kite_side > 0 else "move_left"
		Input.action_press(side)
		# 바짝 붙으면 뒤로 비스듬히 피한다 (blink 가 있으면 순간이동)
		if dist < 4.0 and _f % 18 == 0:
			if p.build.skills.has("blink") and p.skills.can_use("blink") and _f % 36 == 0:
				p.use_skill("blink")
			else:
				p.try_dash(Vector2(_kite_side, 1))
	else:
		Input.action_press(side)
	# 상대가 휘두르려 하면 막기 대신 뒤로 피한다
	if ai.state == "windup" and dist < 3.6 and (ai._windup_len - ai._state_t) < 0.2:
		p.try_dash(Vector2(_kite_side, 1))
		return
	if _hold > 0:
		_hold -= 1
		if _hold == 0:
			p.attack_released()
		return
	if dist > 15.0 or not p.sm.state in ["free", "attack", "charge"]:
		return
	match p.weapon:
		"bow":
			if p.sm.state != "charge" and _f % 6 == 0:
				p.attack_pressed("mid", 0.0)
				_hold = 20 if dist > 6.0 else 8   # 멀면 끝까지 당겨 쏜다
		"shuriken":
			if _f % 12 == 0:
				p._request_attack("heavy")
		"pistol":
			if _f % 9 == 0:
				p.attack_pressed("mid", 0.0)
				_hold = 2
		_:
			if _f % 14 == 0:
				p.attack_pressed("mid", 0.0)
				_hold = 2


## 마지막 한 방: 상대 체력을 거의 비워 두고 베면 느린 화면 + 승리
func _finish_step(p: Player, ai: Duelist) -> void:
	if _f == 110:
		ai.hp = 1
	_pilot(p, ai)


func _third_person(p: Player, ai: Duelist) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.fov = 62
		_game.add_child(_cam)
		_game.hud.visible = false
	if _game._cine_cam != null and is_instance_valid(_game._cine_cam):
		return
	_cam.make_current()
	p._weapon_root.visible = false
	var mid := (p.global_position + ai.global_position) * 0.5 + Vector3.UP * 1.0
	var want: Vector3
	if _cfg.cam == "orbit":
		_orbit += 0.006
		var ang: float = _game.arena.yaw(0.0) + 0.9 + _orbit
		want = mid + Vector3(sin(ang), 0.0, cos(ang)) * 5.2 + Vector3.UP * 0.5
	else:
		# 내 등 뒤 위에서 상대들을 본다
		var back := p.global_transform.basis.z
		back.y = 0.0
		want = p.global_position + back.normalized() * 4.2 + Vector3.UP * 2.6 + p.global_transform.basis.x * 1.2
		mid = p.global_position.lerp(ai.global_position, 0.6) + Vector3.UP * 0.9
	var space: PhysicsDirectSpaceState3D = _game.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(mid, want, 1))
	if not hit.is_empty():
		want = mid.lerp(hit.position, 0.85)
	_cam.global_position = want if _f < 12 else _cam.global_position.lerp(want, 0.12)
	_cam.look_at(mid)


## 캐릭터 만들기 화면: 무기·옷·색을 바꿔 가며 보여준다
var _ed: Node


func _editor_step() -> void:
	if _f == 3:
		_game.hud.open_build_editor(_game.player.build)
	if _f == 6:
		for n in _game.hud.find_children("*", "", true, false):
			if n.has_method("_on_weapon") and n.has_method("_on_part"):
				_ed = n
				break
	if _ed == null:
		return
	var seq := {30: ["w", "greatsword"], 45: ["p", "torso"], 60: ["l", "color", 3], 75: ["w", "kusarigama"],
		90: ["p", "head"], 105: ["s", "str", 1], 112: ["s", "str", 1], 120: ["l", "color", 6], 135: ["w", "magic"],
		150: ["p", "back"], 165: ["p", "legs"], 180: ["w", "hammer"], 192: ["l", "color", 1]}
	if _cfg.get("seq2", false):
		# 능력치 나누기 → 스킬 고르기 → 무기 고르기 → 겉모습
		seq = {24: ["s", "str", -1], 32: ["s", "str", -1], 40: ["s", "agi", 1], 48: ["s", "agi", 1],
			56: ["s", "tec", 1], 64: ["s", "end", -1], 72: ["s", "vit", 1],
			92: ["k", "wall"], 104: ["k", "grapple"], 118: ["k", "blink"], 128: ["k", "time_slow"],
			150: ["w", "greatsword"], 164: ["w", "kusarigama"], 178: ["w", "bow"], 192: ["w", "magic"], 206: ["w", "daggers"],
			226: ["p", "torso"], 238: ["l", "color", 2], 250: ["p", "head"], 262: ["p", "back"], 274: ["l", "color", 4]}
	if seq.has(_f):
		var s: Array = seq[_f]
		match s[0]:
			"w":
				_ed._on_weapon(s[1])
			"p":
				_ed._on_part(s[1], 1)
			"l":
				_ed._on_look(s[1], s[2])
			"s":
				_ed._change(s[1], s[2])
			"k":
				_ed._on_skill(s[1])


## 경기장 날아서 둘러보기: 높고 먼 곳에서 내려오며 가운데를 본다
func _fly_step() -> void:
	if _f == 3:
		_game.hud.visible = false
		_game.player.visible = false
		_game.player._weapon_root.visible = false
		for d in _game.get_children():
			if d is TrainingDummy:
				d.visible = false
		_cam = Camera3D.new()
		_cam.fov = 64
		_game.add_child(_cam)
	if _cam == null:
		return
	_cam.make_current()
	var a: Arena = _game.arena
	var t := clampf((_f - 3) / float(_cfg.frames - 6), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var from := Vector3(-20, 15, 26)
	var to := Vector3(9, 4.5, 15)
	var look_from := Vector3(2, 0, -4)
	var look_to := Vector3(-1, 2.5, -6)
	_cam.global_position = a.place(from.lerp(to, t))
	_cam.look_at(a.place(look_from.lerp(look_to, t)))


## 결투사 줄 세우기: 옷·무기·색이 다른 여섯 명을 카메라가 훑는다
var _rigs: Array[BodyRig] = []
var _holders: Array[Node3D] = []


func _lineup_step() -> void:
	if _f == 3:
		_game.hud.hide_menu()
		_game.hud.visible = false
		_game.player.visible = false
		_game.player._weapon_root.visible = false
		for d in _game.get_children():
			if d is TrainingDummy:
				d.visible = false
		var looks := [["guard", "sword", 0, "cape"], ["gale", "daggers", 2, "scarf"], ["mech", "hammer", 1, "none"],
			["pilgrim", "magic", 6, "tails"], ["shadow", "kusarigama", 4, "scarf"], ["lancer", "spear", 5, "cape"]]
		for i in looks.size():
			var l: Array = looks[i]
			var b := CharacterBuild.new()
			b.weapon = l[1]
			b.color = l[2]
			b.skin = i % CharacterBuild.SKINS.size()
			b.hair = i % CharacterBuild.HAIRS.size()
			b.wear_set(l[0])
			b.parts["back"] = l[3]
			b.parts["head"] = FaceGear.ORDER[(i * 2 + 1) % FaceGear.ORDER.size()]
			var h := Node3D.new()
			_game.add_child(h)
			h.global_position = _game.arena.place(Vector3(-3.6 + i * 1.8, 0.1, 2.0 - absf(i - 2.5) * 0.3))
			h.rotation.y = _game.arena.yaw(0.0) + PI + deg_to_rad(18.0 - i * 7.0)
			var r := BodyRig.new()
			r.build = b
			r.weapon = b.weapon
			h.add_child(r)
			r.set_pose(MoveSet.BODY_POSES.guard, 30.0)
			_rigs.append(r)
			_holders.append(h)
		_cam = Camera3D.new()
		_cam.fov = 36
		_game.add_child(_cam)
	if _cam == null:
		return
	for d in _game.get_children():
		if d is TrainingDummy or d is Duelist:
			d.visible = false
	for r in _rigs:
		r.animate(1.0 / 30.0, Vector3.ZERO)
	# 한가운데 무렵 모두 공격 자세로
	if _f == 95:
		var moves := ["slash1", "slash3", "heavy", "heavy", "spin", "thrust"]
		for i in _rigs.size():
			var m := Weapons.move(_rigs[i].weapon, moves[i])
			if m.has("body"):
				_rigs[i].set_pose(m.body.strike, 40.0, str(m.get("hand", "")))
	_cam.make_current()
	var a: Arena = _game.arena
	var t := clampf((_f - 3) / float(_cfg.frames - 6), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	_cam.global_position = a.place(Vector3(lerpf(-5.5, 5.5, t), lerpf(1.25, 1.5, t), lerpf(7.2, 7.8, t)))
	_cam.look_at(a.place(Vector3(lerpf(-2.5, 3.0, t), 1.05, 1.5)))


## 연습장: 가까운 허수아비에게 달려가 벤다 (피해 숫자가 뜬다)
func _dummy_step() -> void:
	var p: Player = _game.player
	if _f == 2:
		_game.hud.hide_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		p.controls_enabled = true
	if _f < 4:
		return
	var best: Node3D = null
	for d in _game.find_children("*", "TrainingDummy", true, false):
		if d.visible and (best == null or d.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = d
	if best == null:
		return
	var to := best.global_position + Vector3.UP * 1.1 - p.camera.global_position
	var yaw := rad_to_deg(atan2(-to.x, -to.z))
	while yaw - _yaw > 180.0:
		yaw -= 360.0
	while yaw - _yaw < -180.0:
		yaw += 360.0
	_yaw = lerpf(_yaw, yaw, 0.2)
	_pitch = lerpf(_pitch, clampf(rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())), -25.0, 15.0), 0.2)
	p.rotation.y = deg_to_rad(_yaw)
	p.head.rotation.x = deg_to_rad(_pitch)
	var flat := best.global_position - p.global_position
	flat.y = 0.0
	if flat.length() > 2.0:
		Input.action_press("move_forward")
	else:
		Input.action_release("move_forward")
	var ev: Dictionary = _cfg.get("ev", {})
	if ev.has(_f):
		_event(p, str(ev[_f]))
	if _hold > 0:
		_hold -= 1
		if _hold == 0:
			p.attack_released()
	elif flat.length() < 2.8 and p.sm.state in ["free", "attack"] and _f % 13 == 0:
		var dirs := ["left", "right", "up", "down", "mid"]
		p.attack_pressed(dirs[_rng.randi_range(0, dirs.size() - 1)], _rng.randf_range(-1, 1))
		_hold = 2
