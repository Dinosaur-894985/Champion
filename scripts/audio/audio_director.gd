extends Node
## 게임 소리 담당 (실제로 소리를 내는 부분). project.godot 에 "AudioDirector" 로 자동 등록된다.
## 다른 코드는 이 파일 대신 scripts/audio/audio.gd 의 Audio.play("이름") 처럼 부른다.
## 장면을 다시 불러와도(다시 대결) 사라지지 않아서 배경음악이 끊기지 않는다.
##
## - 효과음 목록은 scripts/audio/sound_bank.gd (tools/audio/make_sfx.py 가 만든다)
## - 같은 소리를 연달아 내면 여러 버전 중 하나를 고르고, 음 높이를 살짝 바꿔서 덜 기계적으로 들린다
## - 음량(전체/음악/효과음)은 user://settings.cfg 에 저장된다
## - 웹에서는 처음 소리를 낼 때 멈칫하지 않게 시작할 때 모든 소리를 미리 등록해 둔다

const SETTINGS_PATH := "user://settings.cfg"
const BUSES := ["Music", "SFX", "UI"]
const POOL_3D := 24
const POOL_2D := 16
## 같은 소리를 이 시간(초) 안에 또 내면 무시한다 (한 번에 두 번 겹쳐 들리는 것 방지)
const REPEAT_GUARD := 0.035
## 한순간에 겹치는 '맞는 소리' (무기 소리 + 크게 맞음 + 필살기 한 방 + 터지는 소리): 뒤에 온 것일수록 이만큼씩 줄인다.
## 낮은 '쿵' 끼리 그대로 더해지면 웹(눌러 주는 장치 없음)에서 찢어진다
const STACK_TIME := 0.05
const STACK_DB := -3.5
const STACK_MOST := 2
const MUSIC_DB := -2.0
## 효과음 전체를 조금 낮춰서 여러 소리가 겹쳐도 찢어지지 않게 한다
const SFX_DB := -3.0

## 0~1. 화면의 음량 조절 막대와 같다.
const DEFAULT_VOLUMES := {"Master": 0.85, "Music": 0.75, "SFX": 0.9}
var volumes := DEFAULT_VOLUMES.duplicate()

## 점검용: 지금까지 낸 소리별 횟수
var counts := {}
var _p3: Array[AudioStreamPlayer3D] = []
var _p2: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _last_variant := {}
var _last_time := {}
var _stack_t := -1.0   # 마지막으로 맞는 소리가 겹치기 시작한 때
var _stack_n := 0
var _music: Array[AudioStreamPlayer] = []
var _music_i := 0
var _music_name := ""
var _music_tweens: Array[Tween] = [null, null]
var _duck := 0.0
var _stinger: AudioStreamPlayer
var _after_stinger := 0
var _loops := {}
var _pending_music := ""
var _pending_amb := ""
var _amb: AudioStreamPlayer
var _amb_name := ""
var _amb_tween: Tween
## 배경 소리는 효과음 음량을 따르고, 아주 작게 깔린다
const AMBIENCE_DB := -9.0
## 겹쳐 트는 '긴박한 층' (곡 이름 + "_epic", 예: arena_epic). 조용한 층과 길이·박자가 같아서 같이 틀어 두고 크기만 바꾼다
var _layer: AudioStreamPlayer
var _layer_on := false
var _layer_tween: Tween
var _int_now := 0.0
var _int_target := 0.0
## 긴박한 층이 차오르는/가라앉는 빠르기 (1초에 이만큼). 차오를 땐 천천히, 다음 라운드 앞에선 빨리 가라앉는다
const INTENSITY_UP := 0.1
const INTENSITY_DOWN := 0.45


## 소리 고르기·음높이 흔들기에만 쓰는 난수. 게임 판단(AI)에 쓰는 전역 난수를 건드리지 않게 따로 둔다
## (소리를 하나 더 내는 것만으로 AI 판단과 점검 결과가 바뀌지 않도록)
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	load_settings()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 7.0
		p.max_distance = 70.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		add_child(p)
		_p3.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_p2.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	_stinger = AudioStreamPlayer.new()
	_stinger.bus = "Music"
	add_child(_stinger)
	_layer = AudioStreamPlayer.new()
	_layer.bus = "Music"
	_layer.volume_db = -80.0
	add_child(_layer)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "SFX"
	_amb.volume_db = -80.0
	add_child(_amb)
	_prepare_streams()
	get_tree().node_added.connect(_on_node_added)
	if _pending_music != "":
		music(_pending_music)
	if _pending_amb != "":
		ambience(_pending_amb)


# ---------------- 효과음 ----------------

## 효과음을 낸다.
## at: Vector3 또는 Node3D 면 그 자리에서 (멀면 작게, 왼쪽이면 왼쪽에서), null 이면 내 귀에서 바로.
## vol_db: 기본 음량에서 더하거나 뺄 값. pitch: 음 높이 (1 = 그대로).
func play(sound: String, at: Variant = null, vol_db := 0.0, pitch := 1.0) -> void:
	var info: Dictionary = SoundBank.SFX.get(sound, {})
	if info.is_empty():
		push_warning("효과음 없음: " + sound)
		return
	if not is_inside_tree():
		return
	counts[sound] = int(counts.get(sound, 0)) + 1
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_time.get(sound, -1.0)) < REPEAT_GUARD:
		return
	_last_time[sound] = now
	var stream := _pick(sound, info.streams)
	var p: Node
	var pos: Variant = null
	if at is Node3D:
		pos = (at as Node3D).global_position
	elif at is Vector3:
		pos = at
	if pos != null and is_inside_tree() and get_viewport().get_camera_3d() != null:
		p = _next_3d()
		(p as AudioStreamPlayer3D).global_position = pos
	else:
		p = _next_2d()
	p.stream = stream
	p.volume_db = float(info.vol) + vol_db + SFX_DB + _stack_db(sound, now)
	p.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	p.bus = info.bus
	p.play()


func _stack_db(sound: String, now: float) -> float:
	if not (sound.begins_with("hit_") or sound.begins_with("ult_") or sound == "bolt_strike"):
		return 0.0
	if now - _stack_t > STACK_TIME:
		_stack_t = now
		_stack_n = 0
	_stack_n += 1
	return STACK_DB * float(mini(_stack_n - 1, STACK_MOST))


## 발소리 (걷는 속도에 맞춰 부른다)
func step(at: Variant = null, vol_db := 0.0) -> void:
	play("step", at, vol_db, _rng.randf_range(0.92, 1.08))


## 화면(메뉴) 소리
func ui(sound: String) -> void:
	play(sound)


## 계속 나는 소리 (짚라인 도르래 등). key 로 다시 부르면 멈춘다.
func loop_start(key: String, sound: String, follow: Node3D, vol_db := 0.0) -> void:
	loop_stop(key)
	var info: Dictionary = SoundBank.SFX.get(sound, {})
	if info.is_empty() or follow == null or not follow.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = info.streams[0]
	p.bus = info.bus
	p.unit_size = 7.0
	p.volume_db = float(info.vol) + vol_db + SFX_DB
	p.set_meta("sound", sound)
	follow.add_child(p)
	p.play()
	_loops[key] = p


## 이펙트 노드에 붙는 이어지는 소리 (회오리, 도는 칼날 등). node 와 같이 사라진다
func loop_on(node: Node3D, sound: String, vol_db := 0.0, fade_in := 0.12) -> AudioStreamPlayer3D:
	var info: Dictionary = SoundBank.SFX.get(sound, {})
	if info.is_empty() or node == null or not node.is_inside_tree():
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = info.streams[0]
	p.bus = info.bus
	p.unit_size = 7.0
	p.max_distance = 70.0
	p.panning_strength = 0.8
	var base := float(info.vol) + SFX_DB
	p.set_meta("base", base)
	p.volume_db = base + vol_db
	node.add_child(p)
	p.play()
	if fade_in > 0.0:
		p.create_tween().tween_property(p, "volume_db", base + vol_db, fade_in).from(base + vol_db - 24.0)
	return p


## 계속 나는 소리의 크기를 바꾼다 (기본 음량에서 더할 dB). 없으면 아무 일도 안 한다
func loop_volume(key: String, vol_db: float) -> void:
	var p = _loops.get(key)
	if p == null or not is_instance_valid(p):
		return
	var info: Dictionary = SoundBank.SFX.get(str(p.get_meta("sound", "")), {})
	p.volume_db = float(info.get("vol", 0.0)) + vol_db + SFX_DB


func is_looping(key: String) -> bool:
	return _loops.has(key) and is_instance_valid(_loops[key])


func loop_stop(key: String) -> void:
	var p = _loops.get(key)
	if p != null and is_instance_valid(p):
		p.queue_free()
	_loops.erase(key)


func _pick(sound: String, streams: Array) -> AudioStream:
	if streams.size() == 1:
		return streams[0]
	var last: int = _last_variant.get(sound, -1)
	var i := _rng.randi() % streams.size()
	if i == last:
		i = (i + 1) % streams.size()
	_last_variant[sound] = i
	return streams[i]


func _next_3d() -> AudioStreamPlayer3D:
	# 쉬고 있는 것을 먼저 쓰고, 다 바쁘면 가장 오래된 것을 끊고 쓴다
	for k in POOL_3D:
		var p := _p3[(_i3 + k) % POOL_3D]
		if not p.playing:
			_i3 = (_i3 + k + 1) % POOL_3D
			return p
	var q := _p3[_i3]
	_i3 = (_i3 + 1) % POOL_3D
	return q


func _next_2d() -> AudioStreamPlayer:
	for k in POOL_2D:
		var p := _p2[(_i2 + k) % POOL_2D]
		if not p.playing:
			_i2 = (_i2 + k + 1) % POOL_2D
			return p
	var q := _p2[_i2]
	_i2 = (_i2 + 1) % POOL_2D
	return q


# ---------------- 배경음악 ----------------

## 배경음악을 바꾼다 ("menu", "arena", "" = 끄기). 이미 그 곡이면 그대로 둔다.
func music(track: String, fade := 1.2, keep_stinger := false) -> void:
	if not is_inside_tree():
		_pending_music = track
		return
	if track != "" and not keep_stinger:
		_after_stinger += 1
		if _stinger.playing:
			_stinger.stop()
	# 웹에서는 AudioStreamPlayer.playing 이 믿을 만하지 않아서 직접 기억한 곡 이름으로 판단한다
	if track == _music_name:
		return
	_music_name = track
	_fade(_music_i, -80.0, fade, true)
	_layer_stop(fade)
	if track == "":
		return
	_music_i = 1 - _music_i
	var m := _music[_music_i]
	m.stream = SoundBank.MUSIC[track]
	m.volume_db = -40.0
	# 긴박한 층이 있는 곡이면 같은 순간에 같이 틀어 둔다 (처음엔 소리 없이)
	var epic: String = track + "_epic"
	if SoundBank.MUSIC.has(epic):
		if _layer_tween and _layer_tween.is_valid():
			_layer_tween.kill()   # 앞 곡의 층을 줄이다 멈추는 트윈이 새 층을 멈추지 않게
		_layer.stop()
		_layer.stream = SoundBank.MUSIC[epic]
		_layer.volume_db = -80.0
		_int_now = 0.0
		_int_target = 0.0
		_layer_on = true
		m.play()
		_layer.play()
	else:
		m.play()
	_fade(_music_i, _music_db(), fade, false)


## 긴박한 층을 얼마나 깔지 (0 = 조용한 층만, 1 = 웅장하게 전부). 서서히 따라간다.
## 경기 화면(main.gd)이 싸운 시간·체력을 보고 정한다
func intensity(value: float) -> void:
	_int_target = clampf(value, 0.0, 1.0)


func current_intensity() -> float:
	return _int_now


func _process(delta: float) -> void:
	if not _layer_on:
		return
	var rate := INTENSITY_UP if _int_target > _int_now else INTENSITY_DOWN
	_int_now = move_toward(_int_now, _int_target, rate * delta)
	_layer.volume_db = _layer_db()


func _layer_db() -> float:
	if _int_now <= 0.001:
		return -80.0
	# 귀가 느끼는 크기로 자연스럽게 (막대 값의 제곱 → dB)
	return _music_db() + linear_to_db(_int_now * _int_now)


func _layer_stop(fade: float) -> void:
	if not _layer_on:
		return
	_layer_on = false
	_int_target = 0.0
	if _layer_tween and _layer_tween.is_valid():
		_layer_tween.kill()
	_layer_tween = create_tween()
	_layer_tween.tween_property(_layer, "volume_db", -80.0, maxf(fade, 0.05))
	_layer_tween.tween_callback(_layer.stop)


## 짧은 음악(승리/패배). 배경음악은 잠깐 끄고, 끝나면 then 곡을 천천히 튼다.
func stinger(track: String, then := "") -> void:
	if not is_inside_tree():
		return
	music("", 0.4)
	_stinger.stream = SoundBank.MUSIC[track]
	_stinger.volume_db = 0.0
	_stinger.play()
	_after_stinger += 1
	if then == "":
		return
	var token := _after_stinger
	var wait := maxf(_stinger.stream.get_length() - 1.0, 1.0)
	get_tree().create_timer(wait, true, false, true).timeout.connect(func():
		# 그 사이에 다른 곡을 틀었으면(다시 대결 등) 그대로 둔다
		if token == _after_stinger and _music_name == "":
			music(then, 2.5, true))


## 경기장 배경 소리 (바람·새·물결). 같은 이름이면 그대로 두어서 다시 대결해도 끊기지 않는다.
func ambience(name: String, fade := 1.5) -> void:
	if not is_inside_tree():
		_pending_amb = name
		return
	if not SoundBank.AMBIENCE.has(name):
		name = ""
	if name == _amb_name:
		return
	_amb_name = name
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = create_tween()
	if name == "":
		_amb_tween.tween_property(_amb, "volume_db", -80.0, fade)
		_amb_tween.tween_callback(_amb.stop)
		return
	_amb.stop()
	_amb.stream = SoundBank.AMBIENCE[name]
	_amb.volume_db = -40.0
	_amb.play()
	_amb_tween.tween_property(_amb, "volume_db", AMBIENCE_DB, fade).set_trans(Tween.TRANS_SINE)


func current_ambience() -> String:
	return _amb_name


## 일시정지 메뉴가 열리면 음악을 살짝 줄인다
func duck(on: bool) -> void:
	_duck = -7.0 if on else 0.0   # 긴박한 층은 _process 에서 _music_db() 를 따라 같이 줄어든다
	if _music_name != "":
		_fade(_music_i, _music_db(), 0.3, false)


func current_music() -> String:
	return _music_name


func _music_db() -> float:
	return MUSIC_DB + _duck


func _fade(i: int, to_db: float, time: float, stop_after: bool) -> void:
	if _music_tweens[i] and _music_tweens[i].is_valid():
		_music_tweens[i].kill()
	var m := _music[i]
	if m.stream == null:
		return
	var tw := create_tween()
	tw.tween_property(m, "volume_db", to_db, time).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tw.tween_callback(func():
			m.stop()
			m.stream = null)
	_music_tweens[i] = tw


# ---------------- 음량 ----------------

func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volume(bus)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	for k in volumes:
		cfg.set_value("volume", k, volumes[k])
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for k in volumes:
			volumes[k] = clampf(float(cfg.get_value("volume", k, volumes[k])), 0.0, 1.0)
	for k in volumes:
		_apply_volume(k)


func _apply_volume(bus: String) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	var v: float = volumes[bus]
	# 귀는 소리 크기를 로그로 느끼므로 막대 값을 제곱해서 dB 로 바꾼다 (가운데쯤이 '절반' 으로 들림)
	# 웹에는 마지막에 눌러 주는 장치(HardLimiter)가 없어서 전체를 조금 낮춰 자리를 남긴다
	var room := -2.0 if bus == "Master" and OS.has_feature("web") else 0.0
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v * v, 0.0001)) + room)
	AudioServer.set_bus_mute(idx, v <= 0.001)


func _setup_buses() -> void:
	# 큰 소리가 한꺼번에 겹쳐도 찢어지는 소리가 나지 않게 마지막에 눌러 준다 (컴퓨터판. 웹은 브라우저가 처리)
	if AudioServer.get_bus_effect_count(0) == 0 and ClassDB.class_exists("AudioEffectHardLimiter"):
		var lim: AudioEffect = ClassDB.instantiate("AudioEffectHardLimiter")
		lim.set("ceiling_db", -0.5)
		AudioServer.add_bus_effect(0, lim)
	# 버스(Music/SFX/UI)는 default_bus_layout.tres 에 미리 만들어 둔다.
	# 실행 중에 add_bus 로 만들면 웹(Godot 4.7)에서 브라우저 쪽 통로가 꼬여서(Master→SFX→UI 돌기만 함)
	# 스피커까지 소리가 하나도 안 간다. 아래는 그 파일이 없을 때만 쓰는 대비책.
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			# 화면 소리는 효과음 음량을 따른다
			AudioServer.set_bus_send(idx, "SFX" if b == "UI" else "Master")


# ---------------- 미리 준비 ----------------

## 반복 소리 설정 + 웹에서 첫 재생 때 멈칫하지 않게 모든 소리를 미리 등록
func _prepare_streams() -> void:
	for sound in SoundBank.SFX:
		var info: Dictionary = SoundBank.SFX[sound]
		if info.get("loop", false):
			for s in info.streams:
				var w := s as AudioStreamWAV
				if w:
					w.loop_mode = AudioStreamWAV.LOOP_FORWARD
					w.loop_begin = 0
					w.loop_end = w.data.size() / 2
	for track in SoundBank.MUSIC:
		var ogg := SoundBank.MUSIC[track] as AudioStreamOggVorbis
		if ogg:
			ogg.loop = track in ["menu", "arena", "arena_epic"]
	for a in SoundBank.AMBIENCE:
		var amb := SoundBank.AMBIENCE[a] as AudioStreamOggVorbis
		if amb:
			amb.loop = true
	if not OS.has_feature("web"):
		return
	for sound in SoundBank.SFX:
		for s in SoundBank.SFX[sound].streams:
			if not AudioServer.is_stream_registered_as_sample(s):
				AudioServer.register_stream_as_sample(s)
	for track in SoundBank.MUSIC:
		var s: AudioStream = SoundBank.MUSIC[track]
		if not AudioServer.is_stream_registered_as_sample(s):
			AudioServer.register_stream_as_sample(s)
	for a in SoundBank.AMBIENCE:
		var s: AudioStream = SoundBank.AMBIENCE[a]
		if not AudioServer.is_stream_registered_as_sample(s):
			AudioServer.register_stream_as_sample(s)


# ---------------- 버튼 소리 자동 연결 ----------------

## 화면에 버튼이 생기면 자동으로 '딸깍' 소리를 붙인다 (메뉴, 캐릭터 만들기 화면 모두).
## 버튼에 meta "sfx" 를 붙이면 그 소리를 낸다 ("ui_confirm", "ui_back" 등).
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var b := node as BaseButton
		b.mouse_entered.connect(func():
			if not b.disabled:
				ui("ui_hover"))
		b.pressed.connect(func(): ui(str(b.get_meta("sfx", "ui_click"))))
	elif node is Slider:
		var s := node as Slider
		s.value_changed.connect(func(_v): ui("ui_tick"))
