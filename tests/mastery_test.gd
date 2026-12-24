extends SceneTree
## 무기 숙련도 점검: 경험치·레벨·색 열기·저장, 온라인으로 건너가는 색, 그리고
## 무기마다 필살기를 쓸 때 이펙트가 '쓴 사람 색'으로만 나오는지 (두 사람 색이 섞이지 않는지).
## 실행: godot --headless --fixed-fps 60 -s res://tests/mastery_test.gd [-- weapons=sword,bow]

const GAME := preload("res://scenes/main.tscn")
const MINE := "jade"
const THEIRS := "crimson"

var _fail := 0
var _list: Array = []
var _i := -1
var _game: Game
var _f := 0
var _seen := {}      # 나 / 상대 차례에 나온 이펙트 색
var _turn := ""


func _check(what: String, ok: bool, info := "") -> void:
	print("  %s %s %s" % ["OK  " if ok else "FAIL", what, info])
	if not ok:
		_fail += 1


func _initialize() -> void:
	seed(7)
	_list = Weapons.ORDER.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("weapons="):
			_list = Array(a.substr(8).split(","))
	DirAccess.remove_absolute(Progress.PATH)
	Game.record_results = false
	_rules()
	await process_frame   # 화면을 붙이려면 창이 먼저 준비되어야 한다
	_try_rules()
	node_added.connect(_on_node)
	_next()


func _rules() -> void:
	print("== 경험치와 색 ==")
	_check("처음은 1레벨, 기본 색만", WeaponMastery.level("sword") == 1 and not WeaponMastery.unlocked("sword", "trail", "crimson"))
	var m := WeaponMastery.add_match("sword", 3, true, WeaponMastery.xp("sword"))
	_check("3라운드 이김 = 200, 2레벨에 칼빛 진홍", m.gain == 200 and m.level == 2 and m.up and m.opened == [["trail", "crimson"]], str(m))
	_check("저장됨, 다른 무기는 그대로", WeaponMastery.xp("sword") == 200 and WeaponMastery.xp("bow") == 0)
	WeaponMastery.set_picks("sword", {"trail": "crimson", "fx": "aurora"})
	_check("안 열린 색은 기본으로", WeaponMastery.picks("sword") == {"trail": "crimson", "fx": ""}, str(WeaponMastery.picks("sword")))
	Records.add_result("bow", "normal", true, 30.0)
	Records.add_result("bow", "normal", false, 30.0)
	_check("예전에 싸운 판도 쳐 준다", WeaponMastery.xp("bow") == 250, str(WeaponMastery.xp("bow")))
	var top := WeaponMastery.add_match("spear", 1, false, 5380)
	_check("10레벨에 오로라 둘", top.level == 10 and top.opened == [["trail", "aurora"], ["fx", "aurora"]] and WeaponMastery.ratio(top.xp) == 1.0, str(top))
	var b := CharacterBuild.new()
	b.paint = {"trail": "violet", "fx": "azure"}
	var got := Net.build_from_dict(Net.build_to_dict(b))
	_check("온라인: 색이 건너간다", got != null and got.paint == b.paint)
	var d := Net.build_to_dict(b)
	d.paint = {"trail": "zzz", "fx": 3}
	_check("온라인: 모르는 색은 기본", Net.build_from_dict(d).paint == {"trail": "", "fx": ""})
	d.erase("paint")
	_check("온라인: 예전 버전 상대도 받는다", Net.build_from_dict(d).paint == {"trail": "", "fx": ""})
	_check("능력치는 그대로", b.max_hp() == CharacterBuild.new().max_hp() and b.damage_mult() == CharacterBuild.new().damage_mult())
	_check("거울 AI 는 기본 색", Game.make_opponent("mirror", b).paint == {"trail": "", "fx": ""})


## 안 열린 색 미리 보기: 보여 주기만 하고 고른 색·저장은 그대로, 써 보는 색은 연습장에서만
func _try_rules() -> void:
	print("== 안 열린 색 미리 보기 ==")
	var none := {"trail": "", "fx": ""}
	var slots := CharacterBuild.load_all_slots()
	var b := CharacterBuild.new()
	b.weapon = "hammer"
	var ed = load("res://scripts/ui/build_editor.gd").new()
	ed.setup(b)
	ed.build = b
	root.add_child(ed)
	_check("처음엔 써 보기 버튼이 없다", not ed._try_button.visible)
	var sw: Button = ed._mastery._buttons.fx.violet
	_check("안 열린 색도 누를 수 있다", not sw.disabled and sw.text == "9")
	sw.pressed.emit()
	ed._mastery._buttons.trail.aurora.pressed.emit()
	_check("눌러도 고른 색은 그대로", ed.build.paint == none and not sw.button_pressed, str(ed.build.paint))
	_check("미리 보는 색과 써 보기 버튼", ed._shown_paint() == {"trail": "aurora", "fx": "violet"} and ed._try_button.visible)
	ed._mastery._buttons.fx[""].pressed.emit()
	_check("열린 색을 누르면 그 종류는 미리 보기 끝", ed._shown_paint() == {"trail": "aurora", "fx": ""})
	ed._on_weapon("bow")
	_check("무기를 바꾸면 미리 보기 끝", ed._tried.is_empty() and not ed._try_button.visible)
	ed._on_weapon("hammer")
	ed._mastery._buttons.fx.violet.pressed.emit()
	ed._try_button.pressed.emit()
	_check("써 보기: 연습장으로, 저장된 색은 그대로", ed.to_practice and WeaponMastery.picks("hammer") == none
		and WeaponMastery._dict("picks").hammer == none and CharacterBuild.load_saved().paint == none)
	_check("연습장에서는 그 색", WeaponMastery.apply_trial(b, "practice") and b.paint.fx == "violet")
	var other := CharacterBuild.new()
	other.weapon = "bow"
	_check("다른 무기에는 안 입힌다", not WeaponMastery.apply_trial(other, "practice") and other.paint == none)
	for m in ["duel", "boss", "aim", "tutorial", ""]:
		WeaponMastery.trial = {"weapon": "hammer", "paint": {"trail": "aurora", "fx": "aurora"}}
		var c := CharacterBuild.load_saved()
		_check("'%s' 에서는 안 입히고 지운다" % m, not WeaponMastery.apply_trial(c, m) and c.paint == none and WeaponMastery.trial.is_empty())
	WeaponMastery.trial = {"weapon": "hammer", "paint": {"trail": "aurora", "fx": "aurora"}}
	ed.to_practice = false
	ed._on_save()
	_check("그냥 저장하면 써 보기도 끝", WeaponMastery.trial.is_empty())
	ed.free()
	if slots.count(null) == slots.size():
		DirAccess.remove_absolute(CharacterBuild.SAVE_PATH)


func _next() -> void:
	_i += 1
	_f = 0
	_turn = ""
	_seen = {"me": {}, "ai": {}}
	if _game:
		_game.queue_free()
		_game = null
	if _i >= _list.size():
		print("MASTERY => %s" % ("OK" if _fail == 0 else "FAIL (%d)" % _fail))
		quit(0 if _fail == 0 else 1)
		return
	var me := CharacterBuild.new()
	me.weapon = _list[_i]
	me.paint = {"trail": MINE, "fx": MINE}
	var foe := me.duplicate_build()
	foe.paint = {"trail": THEIRS, "fx": THEIRS}
	Game.test_player_build = me
	Game.current_opponent = foe
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	Game.map_choice = "a"
	_game = GAME.instantiate()
	root.add_child(_game)


## 새로 생긴 이펙트 판(셰이더 tint)의 색을 적어 둔다
func _on_node(n: Node) -> void:
	if _turn == "" or not n is MeshInstance3D:
		return
	var m := (n as MeshInstance3D).material_override as ShaderMaterial
	if m == null or m.shader == null or not m.shader.resource_path.contains("/fx_"):
		return
	var c: Variant = m.get_shader_parameter("tint")
	if c is Color and c != Color.WHITE:
		_seen[_turn][(c as Color).to_html(false)] = true


func _process(_delta: float) -> bool:
	if _game == null:
		return false
	var p := _game.player
	var ai := _game.duelist
	if _f == 0 and not p.controls_enabled:
		return false
	_f += 1
	if _f == 1:
		_game.arena.director.running = false
		for d in [p, ai]:
			d.max_hp = 100000
			d.hp = 100000
		ai.active = false
		ai.global_position = p.global_position + Vector3(0, 0, -3.0)
		ai.rotation.y = PI
		p.rotation.y = 0.0
	elif _f == 20:
		_turn = "me"
		p.gauge = Weapons.GAUGE_MAX
		Input.action_press("special")
		p.try_special()
	elif _f == 80:
		Input.action_release("special")
	elif _f == 330:
		_turn = ""
	elif _f == 340:
		_turn = "ai"
		ai.global_position = p.global_position + Vector3(0, 0, -3.0)
		p.controls_enabled = false
		ai.active = true
		ai.gauge = Weapons.GAUGE_MAX
		ai._dist = 3.0
		ai._dir = Vector3(0, 0, 1)
		ai.sm.go("idle")
		ai._start_attack("special")
	elif _f == 600:
		_judge(p, ai)
		_next()
	return false


func _judge(p: Player, ai: Duelist) -> void:
	var w: String = _list[_i]
	var mine := _html(MINE)
	var theirs := _html(THEIRS)
	# 회오리 안쪽 겹처럼 일부러 섞은 색도 있어, 상대 색이 끼어들지 않는지와 기본 색이 남지 않는지를 본다
	var base := (UltFx.STYLE[str(Weapons.get_weapon(w).special.effect)].c as Color).to_html(false)
	_check("%s: 내 필살기 = 내 색" % w, _seen.me.has(mine) and not _seen.me.has(theirs) and not _seen.me.has(base), str(_seen.me.keys()))
	_check("%s: 상대 필살기 = 상대 색" % w, _seen.ai.has(theirs) and not _seen.ai.has(mine) and not _seen.ai.has(base), str(_seen.ai.keys()))
	_check("%s: 칼빛 색" % w, p._trail.style.tail == WeaponMastery.COLORS[MINE].tail and ai._trail.style.tail == WeaponMastery.COLORS[THEIRS].tail)


func _html(id: String) -> String:
	return (WeaponMastery.COLORS[id].c as Color).to_html(false)
