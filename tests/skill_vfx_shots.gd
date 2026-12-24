extends SceneTree
## 스킬 이펙트(SkillVfx)를 진짜 경기장에서 찍는다. AI 가 실제 스킬을 쓰고, 찍는 화면만 그려서 클라우드에서도 빠르다.
## 실행: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
##        godot --fixed-fps 60 --resolution 1280x720 -s res://tests/skill_vfx_shots.gd -- shots=폴더 [only=blink,haste] [q=high] [map=a]

const GAME := preload("res://scenes/main.tscn")
## 스킬 → 쓴 뒤 찍을 때들(초)
const AT := {
	"blink": [0.07, 0.14], "haste": [0.12, 0.45], "iron_guard": [0.2, 0.5], "decoy": [0.12, 0.3], "time_slow": [0.3, 0.9],
	"reflect": [0.12, 0.3], "rewind": [0.35, 0.75], "mark": [0.08, 0.72], "sprint": [0.1, 0.5], "swap": [0.07, 0.15],
	"barricade": [0.16, 0.92], "steal": [0.12, 0.22], "grapple": [0.08, 0.5],
}

var _o := {"shots": "user://skill_vfx", "q": "high", "map": "a", "only": ""}
var _game: Node
var _f := 0
var _cam: Camera3D
var _todo: Array = []
var _skill := ""
var _t0 := 0
var _at: Array = []
var _shoot := ""
var _wait := 0
var _did := false


func _initialize() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		_o[kv[0]] = kv[1]
	_todo = AT.keys() if _o.only == "" else Array(str(_o.only).split(","))
	DirAccess.make_dir_recursive_absolute(_o.shots)
	GameSettings.ensure_loaded()
	GameSettings.quality = "low"
	root.disable_3d = true
	Game.test_player_build = CharacterBuild.new()
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.current_opponent.weapon = "sword"
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	Game.map_choice = _o.map
	_game = GAME.instantiate()
	root.add_child(_game)


## 1인칭 화면 효과(속도선, 푸른 화면)는 옆에서 찍을 때 가린다
func _hide_overlays(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		_hide_overlays(c)


## 찍지 않는 동안은 3D 를 그리지 않는다
func _draw(on: bool) -> void:
	root.disable_3d = not on
	GameSettings.quality = _o.q if on else "low"
	GameSettings.apply_graphics()
	GameSettings.quality = _o.q


func _reset(p: Player, ai: Duelist) -> void:
	p.global_position = Vector3(0, 0.1, 2.4)
	p.rotation.y = 0.0
	ai.global_position = Vector3(0, 0.1, -2.4)
	ai.rotation.y = PI
	ai.velocity = Vector3.ZERO
	ai.stamina = 100.0
	ai.sm.go("idle")
	ai.build.skills = [_skill]
	ai.skills = SkillKit.new(ai, ai.build)
	p.skills.slow_t = 0.0
	p.skills.marked_t = 0.0


func _use(p: Player, ai: Duelist) -> void:
	var fwd := Vector3(0, 0, 1)
	ai._dir = fwd
	ai._dist = 4.8
	match _skill:
		"blink": ai._blink(fwd, 3.4)
		"haste":
			ai.skills.use("haste")
			ai._haste_fx()
		"iron_guard": ai._use_iron()
		"decoy": ai._use_decoy()
		"time_slow": ai._use_time_slow()
		"reflect": ai._use_reflect()
		"rewind": ai._use_rewind()
		"mark": ai._use_mark()
		"sprint":
			ai.skills.use("sprint")
			ai._sprint_on_fx()
		"swap": SkillSwap.swap(ai, p)
		"barricade": ai._use_barricade()
		"steal": ai._steal_fx()
		"grapple":
			SkillVfx.hook_hit(_game, Vector3(0, 0.06, 0), Vector3.UP)


func _process(_delta: float) -> bool:
	if _shoot != "":
		_wait += 1
		if _wait >= 4:
			root.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_o.shots, _shoot], 0.93)
			print("SHOT ", _shoot, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			_shoot = ""
			paused = false
			_draw(false)
		return false
	var p: Player = _game.player
	var ai: Duelist = _game.duelist
	if _f == 0 and not p.controls_enabled:
		return false
	_f += 1
	if _f == 1:
		if _game.arena.director:
			_game.arena.director.running = false
		_game.hud.visible = false
		for d in [p, ai]:
			d.hp = 100000
			d.max_hp = 100000
		p.controls_enabled = false
		p.head.visible = false
		ai.active = false
		_cam = Camera3D.new()
		_cam.fov = 58.0
		_game.add_child(_cam)
		_cam.global_position = Vector3(4.5, 2.2, 1.0)
		_cam.look_at(Vector3(0, 1.0, 0.1), Vector3.UP)
		_cam.make_current()
	if _at.is_empty():
		if _todo.is_empty():
			quit(0)
			return false
		_skill = _todo.pop_front()
		_at = AT[_skill].duplicate()
		_reset(p, ai)
		_t0 = _f + 240   # 앞 스킬의 자취가 사라질 때까지
		_did = false
	var t := float(_f - _t0) / 60.0
	if _f == _t0:
		_draw(false)
		_use(p, ai)
	if _skill == "rewind" and t < 0.0 and t > -0.9:
		ai.global_position.z = -2.4 + (t + 0.9) * 5.0   # 되감을 길을 만들어 둔다
	if _skill in ["haste", "sprint"] and t > 0.2:
		ai.velocity = Vector3(0, 0, 7.0)
		ai.global_position.z += 7.0 / 60.0
	if not _did:
		if _skill == "mark" and t >= 0.64:
			_did = true
			SkillVfx.mark_burst(_game, p.global_position + Vector3.UP * 1.3)
		elif _skill == "barricade" and t >= 0.8:
			_did = true
			for w in SkillWall.all(ai):
				w.take_hit({"move": "special", "damage": 999}, Vector3(0, 0, 1), p)
		elif _skill == "grapple" and t >= 0.4:
			_did = true
			SkillVfx.air_jump(_game, Vector3(0, 0.6, 0), SkillVfx.HOOK, true)
	if not _at.is_empty() and t >= float(_at[0]):
		_shoot = "%s_%.2f" % [_skill, _at.pop_front()]
		_wait = 0
		paused = true
		_hide_overlays(_game)
		_draw(true)
	return false
