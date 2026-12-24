extends SceneTree
## 필살기 소리 점검: 무기 15종을 한 번씩 쓰면서, 이펙트가 터지는 순간의 소리(ult_*)가 실제로 나는지와
## 끝난 뒤 이어지는 소리(ult_*_loop)가 남지 않는지 본다.
## 실행: godot --headless --fixed-fps 60 -s res://tests/ult_sound_test.gd [-- log=1 weapon=hammer]   (log=1 이면 소리가 난 시각을 다 적는다)

const GAME := preload("res://scenes/main.tscn")
## 무기: [상대와의 거리, 모으는 초, 나야 하는 소리들, 이어지는 소리]
const WANT := {
	"sword": [5.0, 0.0, ["sp_vow", "ult_wave", "ult_hit"], ""],
	"greatsword": [4.0, 1.9, ["sp_colossus", "ult_shatter", "ult_fissure", "ult_hit"], "ult_charge_loop"],
	"daggers": [4.0, 0.0, ["sp_dance", "ult_cut", "ult_cross"], ""],
	"spear": [9.0, 0.0, ["sp_javelin", "ult_spear_land", "ult_spear_slam"], ""],
	"staff": [2.0, 0.0, ["sp_spinwall", "ult_gale"], "ult_wheel_loop"],
	"shuriken": [5.0, 0.0, ["sp_orbit", "ult_orbit_fire"], "ult_orbit_loop"],
	"fists": [3.0, 0.0, ["sp_meteor", "ult_fist", "ult_fist_slam"], ""],
	"kusarigama": [4.0, 0.0, ["sp_vortex", "ult_vortex_end"], "ult_vortex_loop"],
	"bow": [5.0, 1.2, ["sp_snipe", "ult_snipe", "ult_hit"], "ult_draw_loop"],
	"hammer": [8.0, 0.0, ["sp_leap", "ult_leap_land"], ""],
	"pistol": [6.0, 0.0, ["sp_gundance", "gun_shot", "ult_shot"], ""],
	"magic": [7.0, 0.0, ["sp_bolt", "bolt_warn", "bolt_strike"], ""],
	"shield": [5.0, 0.0, ["sp_bulwark", "ult_bulwark_end"], "ult_rush_loop"],
	"scythe": [4.0, 0.0, ["sp_reap", "ult_reap_cut"], ""],
	"fan": [6.0, 0.0, ["sp_tempest", "ult_storm_end"], "ult_storm_loop"],
}
const START := 2       # 자리를 잡고 이때 누른다 (프레임)
const LAST := 60 * 7   # 이때까지 다 끝나 있어야 한다

var _names: Array = WANT.keys()
var _i := -1
var _f := 0
var _game: Node
var _fail := []
var _heard_loop := false
var _seen := {}
var _log := false


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a == "log=1":
			_log = true
		elif a.begins_with("weapon="):
			_names = [a.trim_prefix("weapon=")]
	for w in Weapons.ORDER:
		if not WANT.has(w):
			_fail.append("%s 의 소리 표가 없다" % w)
	_next()


func _next() -> void:
	if _game:
		_game.free()
	if InputMap.has_action("special"):
		Input.action_release("special")
	_i += 1
	_f = 0
	if _i >= _names.size():
		print("ULTSOUND => %s %s" % ["OK" if _fail.is_empty() else "FAIL", _fail])
		quit(0 if _fail.is_empty() else 1)
		return
	Game.test_player_build = CharacterBuild.new()
	Game.test_player_build.weapon = _names[_i]
	Game.current_opponent = CharacterBuild.preset("검객")
	Game.opponent_mode = "preset"
	Game.next_mode = "duel"
	_game = GAME.instantiate()
	root.add_child(_game)


func _loops() -> Array:
	return _game.find_children("*", "AudioStreamPlayer3D", true, false).filter(
			func(p): return p.has_meta("base") and not p.is_queued_for_deletion()).map(func(p): return p.stream)


func _process(_delta: float) -> bool:
	if _i >= _names.size():
		return false
	var p: Player = _game.player
	if _f == 0 and not p.controls_enabled:
		return false   # 경기 전 소개·숫자 세기
	_f += 1
	var ai: Duelist = _game.duelist
	var w: String = _names[_i]
	var want: Array = WANT[w]
	if _f < START:
		return false
	if _f == START:
		_game.arena.director.running = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for d in [p, ai]:
			d.hp = 100000
			d.max_hp = 100000
		ai.active = false
		ai.parry_chance = 0.0
		ai.block_chance = 0.0
		ai.dodge_chance = 0.0
		ai.counter_chance = 0.0
		ai.sm.go("idle")
		p.global_position = Vector3(0, 0.1, float(want[0]) * 0.5)
		p.rotation.y = 0.0
		p.head.rotation.x = 0.0
		ai.global_position = Vector3(0, 0.1, -float(want[0]) * 0.5)
		ai.rotation.y = PI
		p.velocity = Vector3.ZERO
		ai.velocity = Vector3.ZERO
		ai._push = Vector3.ZERO   # 소개 때 달려들던 힘으로 미끄러져 빗나가지 않게
		p.gauge = Weapons.GAUGE_MAX
		Audio.director().counts.clear()
		_seen = {}
		_heard_loop = false
		Input.action_press("special")
		p.try_special()
	if _f == START + 2 + int(float(want[1]) * 60.0):
		Input.action_release("special")
	for s in Audio.director().counts:
		if int(Audio.director().counts[s]) > int(_seen.get(s, 0)):
			_seen[s] = Audio.director().counts[s]
			if _log:
				print("  %-10s %.2f초  %s" % [w, float(_f - START) / 60.0, s])
	if want[3] != "" and SoundBank.SFX[want[3]].streams[0] in _loops():
		_heard_loop = true
	if _f >= LAST:
		var missing: Array = want[2].filter(func(s): return not _seen.has(s))
		if want[3] != "" and not _heard_loop:
			missing.append(want[3])
		var left := _loops().size()
		var ok := missing.is_empty() and left == 0
		print("%-10s 안 난 소리=%s 남은 반복=%d  => %s" % [w, missing, left, "OK" if ok else "FAIL"])
		if not ok:
			_fail.append(w)
		_next()
	return false
