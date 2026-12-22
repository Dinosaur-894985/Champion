class_name RailMotion
extends Node3D
## E 달리는 열차를 움직이는 것들.
## - 옆 선로 화물차 둘: 지붕 옆으로 2.6m 떨어져 나란히 달리며 앞뒤로 천천히 오간다. 뛰어 건너가 싸울 수 있다
##   (AnimatableBody3D, 위에 선 몸은 엔진이 함께 옮긴다). 60초에 멀어진다.
## - 낮은 신호판: 가운데 길을 허리 높이로 훑고 지나간다. 숙이거나 미끄러지거나 옆으로 비켜야 한다.
## - 터널: 천장이 6.4m. 쌓은 컨테이너·물탱크처럼 높은 곳(4.9m)에 서 있으면 숙여야 한다.
## - 스쳐 지나가는 다리·들판·풍차 풍경 (열차는 가만히 있고 세상이 +z 로 흐른다).
## - 바닥 붕괴 대신: 맨 앞 칸은 앞으로 달려 나가고 맨 뒤 칸은 뒤로 처진다.
## 위험은 대결 시간(ArenaDirector.time)으로 정해 온라인에서도 두 사람에게 같은 때 지나간다. 맞음은 각자 자기 화면에서 판정한다.

const LANE_HALF := 2.6
const SPEED := 34.0              # 풍경이 흐르는 빠르기 (m/s)
const CYCLE := 30.0              # 신호판과 터널이 한 번씩 지나가는 주기
const BOARD_AT := 11.0           # 주기 안에서 신호판이 z=0 을 지나는 때
const TUNNEL_AT := 21.0          # 터널 입구가 z=0 을 지나는 때
const TUNNEL_LEN := 170.0
const CEILING := 6.4
const BOARD_LO := 1.35
const BOARD_HI := 2.0
const BOARD_X := 2.75
const WARN := 2.4
const DAMAGE := {"board": 12, "tunnel": 10}
const DUCK_CHANCE := {"easy": 0.6, "normal": 0.8, "hard": 0.93}
const SIDE_TOP := -0.4
const SIDE_W := 5.4
const SIDE_LEN := 26.0
const SIDE_BOX_Z := 10.6         # 화물차 위 컨테이너 자리 (가운데에서)
const SIDE_BOX := Vector3(3.0, 2.5, 3.0)
const CHUNK := 200.0
const CHUNKS := 5
const GROUND_Y := -26.0

var arena: Arena
var fighters: Array = []
var sides: Array = []            # [AnimatableBody3D, 배치 표]
var force := false               # 점검용: 대결 진행이 꺼져 있어도 위험을 켠다
var hits := {"board": 0, "tunnel": 0}
var _t := 0.0
var _scroll := 0.0
var _chunks: Array[Node3D] = []
var _ground: ShaderMaterial
var _board: Node3D
var _tunnel: Node3D
var _pusher: Node3D              # 밀려나는 방향을 정하는 점 (앞쪽에서 온다)
var _last_board := INF
var _last_mouth := INF
var _said := {}
var _duck_roll := {}             # 상대 -> [번째, 숙일까]
var _cool := {}
var _side_away := -1.0           # 화물차가 멀어지기 시작한 뒤 지난 시간
var _env: Environment
var _env_base := 1.0


static func setup_mats(M: Dictionary) -> void:
	# 지붕 강판: 옅은 금속 판 무늬. 차체는 매끈한 칠, 놋쇠는 따뜻하게
	M.floor = RenderStyle.surface((M.vcolor as StandardMaterial3D).duplicate(), "metal", 2.0)
	(M.floor as StandardMaterial3D).roughness = 0.62
	M.stone = LowPoly.mat(Color(0.93, 0.88, 0.77), 0.5)
	M.stone2 = LowPoly.mat(Color(0.62, 0.65, 0.68), 0.6, 0.15)
	M.navy = LowPoly.mat(Color(0.13, 0.20, 0.36), 0.42, 0.1)
	M.brass = LowPoly.mat(Color(0.88, 0.67, 0.32), 0.42, 0.5)
	M.metal = LowPoly.mat(Color(0.27, 0.30, 0.36), 0.5, 0.35)
	for k in ["coral", "teal"]:
		RenderStyle.surface(M[k], "metal", 1.6)
	M.gravel = RenderStyle.surface(LowPoly.mat(Color(0.50, 0.46, 0.42), 0.95), "rock", 2.5)
	M.grass = LowPoly.mat(Color(0.30, 0.45, 0.19), 0.95)
	# 터널 안벽: 등불 빛을 받은 것처럼 스스로 조금 따뜻하게 빛난다 (진짜 등을 여럿 켜는 대신)
	var wall := LowPoly.mat(Color(0.62, 0.50, 0.40), 0.9)
	RenderStyle.surface(wall, "stone", 3.0)
	wall.emission_enabled = true
	wall.emission = Color(0.42, 0.25, 0.13)
	wall.emission_energy_multiplier = 0.45
	M.tunnel = wall


static func build(a: Arena) -> RailMotion:
	if Arena.LAYOUTS[a.layout].get("side_trains", []).is_empty():
		return null
	var rm := RailMotion.new()
	rm.name = "RailMotion"
	rm.arena = a
	a.add_child(rm)
	rm._pusher = Node3D.new()
	rm.add_child(rm._pusher)
	for s in Arena.LAYOUTS[a.layout].side_trains:
		rm._build_side(s)
	rm._build_scenery()
	rm._build_hazards()
	return rm


func set_fighters(list: Array) -> void:
	fighters = list


# ---------------- 옆 선로 화물차 ----------------

func _build_side(s: Dictionary) -> void:
	var M: Dictionary = arena._mats
	var b := AnimatableBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.sync_to_physics = true
	b.set_meta("no_climb", true)
	_box_shape(b, Vector3(SIDE_W, 1.0, SIDE_LEN), Vector3(0, -0.5, 0))
	for e in [-1.0, 1.0]:
		_box_shape(b, SIDE_BOX, Vector3(0, SIDE_BOX.y * 0.5, e * SIDE_BOX_Z))
	b.position = Vector3(s.x, SIDE_TOP, side_offset(s, 0.0))
	add_child(b)
	var vis := Node3D.new()
	b.add_child(vis)
	RailLayout.put(vis, "flatcar", M)
	for e in [-1.0, 1.0]:
		RailLayout.put(vis, "container_s", M, ArenaKit.at(Vector3(0, 0, e * SIDE_BOX_Z)), true, {"paint": "teal" if e > 0.0 else "coral"})
	LowPoly.merge_static(vis)
	sides.append([b, s])


func _box_shape(b: Node3D, size: Vector3, at: Vector3) -> void:
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	col.position = at
	b.add_child(col)


static func side_offset(s: Dictionary, t: float) -> float:
	return float(s.travel) * sin(TAU * (t / float(s.period) + float(s.phase)))


## p 가 옆 화물차 위(세로 자리는 안 따짐)인가
func on_side(p: Vector2) -> bool:
	if _side_away >= 0.0:
		return false
	for s in sides:
		var c: Vector3 = (s[0] as Node3D).position
		if absf(p.x - c.x) < SIDE_W * 0.5 and absf(p.y - c.z) < SIDE_LEN * 0.5:
			return true
	return false


## 길찾기: 화물차가 어디로 오가든 늘 발판이 있는 가운데 자리와, 지붕 가장자리에서 건너뛰는 길
func build_nav() -> void:
	for s in Arena.LAYOUTS[arena.layout].side_trains:
		var steady: float = SIDE_LEN * 0.5 - float(s.travel) - 1.0
		var ids := []
		for z in [-steady * 0.6, steady * 0.6]:
			var id := arena._add_node(Vector3(s.x, SIDE_TOP, z), "side", 2)
			ids.append(id)
			if arena._blocked(Vector2(signf(s.x) * 6.4, z), 0.4):
				continue   # 짐이 막고 있는 자리
			var e := arena._add_node(Vector3(signf(s.x) * 6.4, 0, z), "ground", 0)
			arena._connect_nearest(e, "ground", 3.6, 3)
			var land := arena._add_node(Vector3(signf(s.x) * 10.4, SIDE_TOP, z), "side", 2)
			arena._link(e, land, "hop")
			arena._edge_kind["%d>%d" % [land, e]] = "hop"
			arena._link(land, id, "walk")
		arena._link(ids[0], ids[1], "walk")


# ---------------- 풍경 ----------------

func _build_scenery() -> void:
	var M: Dictionary = arena._mats
	var gm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1500, 1500)
	gm.mesh = pm
	_ground = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	_ground.shader = sh
	_ground.set_shader_parameter("noise_tex", RenderStyle.cloud_texture())
	gm.material_override = _ground
	gm.position.y = GROUND_Y
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gm)
	for i in CHUNKS:
		var c := Node3D.new()
		add_child(c)
		_chunks.append(c)
		_fill_chunk(c, i, M)
	# 바람 줄기: 앞에서 뒤로 스쳐 간다
	var wind := CPUParticles3D.new()
	wind.amount = 26
	wind.lifetime = 1.6
	wind.preprocess = 1.6
	wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind.emission_box_extents = Vector3(16, 4, 14)
	wind.position = Vector3(0, 3.0, -34)
	wind.direction = Vector3(0, 0, 1)
	wind.spread = 1.0
	wind.gravity = Vector3.ZERO
	wind.initial_velocity_min = 38.0
	wind.initial_velocity_max = 48.0
	var streak := BoxMesh.new()
	streak.size = Vector3(0.018, 0.018, 1.7)
	wind.mesh = streak
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(1, 1, 1, 0.22)
	wind.material_override = wm
	wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wind)


## 200m 한 토막: 다리(선로 셋·침목·난간·아치 기둥), 전신주, 나무, 풍차
func _fill_chunk(c: Node3D, i: int, M: Dictionary) -> void:
	var st := Node3D.new()
	c.add_child(st)
	var y := RailLayout.DECK_Y
	_flat_box(st, Vector3(33, 1.4, CHUNK), M.stone2, Vector3(0, y - 0.7, 0))
	_flat_box(st, Vector3(31.6, 0.1, CHUNK), M.gravel, Vector3(0, y - 0.03, 0))
	for s in [-1.0, 1.0]:
		_flat_box(st, Vector3(0.8, 1.2, CHUNK), M.stone, Vector3(s * 16.4, y + 0.6, 0))
		for k in 25:
			_flat_box(st, Vector3(1.1, 1.6, 1.1), M.stone, Vector3(s * 16.4, y + 0.8, -CHUNK * 0.5 + 4.0 + k * 8.0))
	for x in [-12.3, 0.0, 12.3]:
		for s in [-1.0, 1.0]:
			_flat_box(st, Vector3(0.16, 0.24, CHUNK), M.metal, Vector3(x + s * 1.3, y + 0.2, 0))
		for k in 80:
			_flat_box(st, Vector3(4.0, 0.12, 0.7), M.bark, Vector3(x, y + 0.05, -CHUNK * 0.5 + (k + 0.5) * 2.5))
	for k in 5:
		RailLayout.put(st, "viaduct", M, ArenaKit.at(Vector3(0, y - 1.4, -CHUNK * 0.5 + 20.0 + k * 40.0)), false)
	for k in 4:
		for s in [-1.0, 1.0]:
			RailLayout.put(st, "pole", M, ArenaKit.at(Vector3(s * 17.6, y - 1.0, -CHUNK * 0.5 + 25.0 + k * 50.0), Vector3.ONE, 0.0 if s > 0.0 else 180.0), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + i
	var mill := i % 2 == 0
	if mill:
		RailLayout.put(st, "windmill", M, ArenaKit.at(Vector3(70 + rng.randf() * 30, GROUND_Y, rng.randf_range(-50, 50)), Vector3.ONE * 1.5, -70), false)
	else:
		RailLayout.put(st, "windmill", M, ArenaKit.at(Vector3(-80 - rng.randf() * 30, GROUND_Y, rng.randf_range(-50, 50)), Vector3.ONE * 1.7, 70), false)
	for s in [-1.0, 1.0]:
		for k in 2:
			RailLayout.put(st, "farmhouse", M, ArenaKit.at(Vector3(s * rng.randf_range(55, 130), GROUND_Y, rng.randf_range(-90, 90)), Vector3.ONE * rng.randf_range(1.3, 1.8), rng.randf_range(0, 360)), false)
	LowPoly.merge_static(st)
	var cols := {"leaf": Color(0.38, 0.60, 0.26), "bark": Color(0.40, 0.30, 0.22)}
	var bt := Nature.Batch.new(c, cols)
	for k in 46:
		var side := -1.0 if k % 2 == 0 else 1.0
		var x := side * (30.0 + pow(rng.randf(), 1.5) * 170.0)
		bt.add_h(["tree_round_1", "tree_round_2"][k % 2], Vector3(x, GROUND_Y - 0.4, rng.randf_range(-100, 100)), rng.randf() * TAU, rng.randf_range(9, 17), rng.randf_range(0.85, 1.12))
	bt.done()


func _flat_box(p: Node3D, size: Vector3, m: Material, at: Vector3) -> void:
	var mi := LowPoly.part(p, LowPoly.box(size), m, at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


const GROUND_SHADER := """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float scroll = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = vec2(wp.x, wp.z - scroll);
	float n = texture(noise_tex, q * 0.0021).r;
	float d = texture(noise_tex, q * 0.017).r;
	// 네모난 밭: 비스듬한 칸마다 다른 풀빛
	vec2 f = vec2(q.x + (n - 0.5) * 50.0, q.y + q.x * 0.25) / vec2(74.0, 120.0);
	vec2 id = floor(f);
	float h = fract(sin(dot(id, vec2(12.7, 78.2))) * 4375.5);
	vec3 meadow = mix(vec3(0.20, 0.42, 0.10), vec3(0.32, 0.54, 0.14), n);
	vec3 crop = h > 0.78 ? vec3(0.78, 0.60, 0.18) : (h > 0.6 ? vec3(0.46, 0.60, 0.18) : meadow);
	vec3 c = mix(meadow, crop, step(46.0, abs(wp.x)) * 0.85);
	vec2 e = min(fract(f), 1.0 - fract(f));
	float hedge = 1.0 - smoothstep(0.008, 0.02, min(e.x, e.y));
	c = mix(c, vec3(0.20, 0.38, 0.14), hedge * 0.7 * step(46.0, abs(wp.x)));
	c *= 0.86 + 0.28 * d;
	// 다리 밑 시내
	float river = 1.0 - smoothstep(5.0, 7.0, abs(wp.x + 34.0 + sin(q.y * 0.02) * 9.0));
	c = mix(c, vec3(0.34, 0.62, 0.74), river);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.25, river);
	SPECULAR = 0.25;
}
"""


# ---------------- 신호판과 터널 ----------------

func _build_hazards() -> void:
	var M: Dictionary = arena._mats
	_board = Node3D.new()
	add_child(_board)
	RailLayout.put(_board, "signal", M)
	LowPoly.merge_static(_board)
	_board.visible = false
	_tunnel = Node3D.new()
	add_child(_tunnel)
	RailLayout.put(_tunnel, "tunnel", M, Transform3D.IDENTITY, false)
	LowPoly.merge_static(_tunnel)
	# 터널 안이 어두워지게: 지붕만 그림자를 드리운다
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(60, 1.0, TUNNEL_LEN)
	roof.mesh = rm
	roof.position = Vector3(0, CEILING + 2.0, -TUNNEL_LEN * 0.5)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_tunnel.add_child(roof)
	_tunnel.visible = false


## 대결 시간 (진행이 꺼져 있으면 자기 시계)
func clock_time() -> float:
	if arena.director and (arena.director.running or arena.director.time > 0.0):
		return arena.director.time
	return _t if force else 0.0


## 시각 t 에 신호판이 있는 z (멀리 있으면 INF)
static func board_z(t: float) -> float:
	var v := fposmod(t - BOARD_AT + 13.0, CYCLE) - 13.0
	return INF if v > 9.0 or t < BOARD_AT - 13.0 else v * SPEED


## 시각 t 에 터널 입구가 있는 z (뒤로 TUNNEL_LEN 만큼 -z 쪽으로 이어진다)
static func mouth_z(t: float) -> float:
	var v := fposmod(t - TUNNEL_AT + 13.0, CYCLE) - 13.0
	return INF if t < TUNNEL_AT - 13.0 else v * SPEED


## z 자리가 지금 터널 안인가
func in_tunnel(z: float) -> bool:
	var m := mouth_z(clock_time())
	return is_finite(m) and z < m and z > m - TUNNEL_LEN


func _process(delta: float) -> void:
	_scroll = fposmod(_scroll + SPEED * delta, CHUNK * 512.0)
	for i in CHUNKS:
		_chunks[i].position.z = fposmod(_scroll + i * CHUNK, CHUNK * CHUNKS) - CHUNK * CHUNKS * 0.62
	_ground.set_shader_parameter("scroll", _scroll)
	var t := clock_time()
	var bz := board_z(t)
	_board.visible = is_finite(bz)
	if _board.visible:
		_board.position.z = bz
	var mz := mouth_z(t)
	_tunnel.visible = is_finite(mz)
	if _tunnel.visible:
		_tunnel.position.z = mz
	_dim(delta)


## 터널 안에서는 하늘빛을 줄인다
func _dim(delta: float) -> void:
	if _env == null:
		_env = get_viewport().world_3d.environment if get_viewport() and get_viewport().world_3d else null
		if _env == null:
			return
		_env_base = _env.ambient_light_energy
	var cam := get_viewport().get_camera_3d()
	var want := _env_base * (0.55 if cam and in_tunnel(cam.global_position.z) else 1.0)
	_env.ambient_light_energy = move_toward(_env.ambient_light_energy, want, _env_base * delta * 3.0)


func _exit_tree() -> void:
	if _env:
		_env.ambient_light_energy = _env_base


func _physics_process(delta: float) -> void:
	_t += delta
	var t := clock_time()
	if _side_away >= 0.0:
		_side_away += delta
	for s in sides:
		var b: AnimatableBody3D = s[0]
		var z := side_offset(s[1], t)
		if _side_away >= 0.0:
			z += 5.0 * _side_away * _side_away   # 연결이 풀려 뒤로 처진다
		b.position = Vector3(s[1].x, SIDE_TOP, z)
	if _side_away > 1.6:
		for s in sides:
			(s[0] as AnimatableBody3D).collision_layer = 0
	if _side_away > 9.0:
		for s in sides:
			s[0].queue_free()
		sides.clear()
	for k in _cool.keys():
		_cool[k] -= delta
		if _cool[k] <= 0.0:
			_cool.erase(k)
	if t <= 0.0:
		return
	_board_step(t)
	_tunnel_step(t)


func _alert(kind: String, n: int, text: String, sound_z: float) -> void:
	if _said.get(kind, -1) == n:
		return
	_said[kind] = n
	if arena.director:
		arena.director.announce.emit(GameSettings.fill(text), Color(1.0, 0.72, 0.3), false)
	Audio.play("train_horn", Vector3(0, 4, sound_z), 0.0, 1.0 if kind == "tunnel" else 1.25)


func _board_step(t: float) -> void:
	var z := board_z(t)
	var n := int(floor((t - BOARD_AT + 13.0) / CYCLE))
	if is_finite(z) and z > -WARN * SPEED and z < 0.0:
		_alert("board", n, "낮은 신호판이 온다! {crouch} 로 숙여!", -40.0)
	if is_finite(z):
		for f in _mine():
			var p: Vector3 = f.global_position
			if absf(p.x) > BOARD_X + 0.35:
				continue
			# 닿기 직전 AI 는 몸을 낮춘다 (난이도마다 가끔 놓친다)
			var eta := (p.z - z) / SPEED
			if f is Duelist and eta > 0.0 and eta < 0.35 and _will_duck(f, n):
				f.duck(0.6)
			if _last_board <= p.z and z > p.z and is_finite(_last_board) and z - _last_board < 6.0:
				if p.y < BOARD_HI and p.y + head(f) > BOARD_LO:
					_strike(f, "board")
	_last_board = z


func _tunnel_step(t: float) -> void:
	var m := mouth_z(t)
	var n := int(floor((t - TUNNEL_AT + 13.0) / CYCLE)) + 1000
	if is_finite(m) and m > -WARN * SPEED - 30.0 and m < 0.0:
		_alert("tunnel", n, "터널이다! 높은 곳에서는 {crouch} 로 숙여!", -40.0)
	if is_finite(m):
		for f in _mine():
			var p: Vector3 = f.global_position
			var eta := (p.z - m) / SPEED
			var inside := eta <= 0.0 and p.z > m - TUNNEL_LEN
			if f is Duelist and eta < 0.35 and p.z > m - TUNNEL_LEN and p.y + 1.85 > CEILING and _will_duck(f, n):
				f.duck(0.25)
			var over := p.y + head(f) - CEILING
			if over <= 0.0:
				continue
			if _last_mouth <= p.z and m > p.z and is_finite(_last_mouth) and m - _last_mouth < 6.0:
				_strike(f, "tunnel")
			elif inside:
				# 터널 안에서는 천장 위로 솟지 못한다
				f.velocity.y = minf(f.velocity.y, -1.0 if over < 0.5 else -4.0)
				if over > 0.25 and not _cool.has(f):
					_strike(f, "tunnel")
	_last_mouth = m


## 이 화면에서 판정할 싸움꾼 (온라인 상대는 자기 화면에서 판정한다)
func _mine() -> Array:
	var out := []
	for f in fighters:
		if is_instance_valid(f) and not f.dead and f.get("net_puppet") != true:
			out.append(f)
	return out


## 발에서 머리 꼭대기까지
static func head(f: Node3D) -> float:
	if f is Player:
		return (f as Player)._cap.height
	return 1.0 if f.ducking() else 1.85


func _will_duck(f: Node3D, n: int) -> bool:
	var r: Array = _duck_roll.get(f, [-1, false])
	if int(r[0]) != n:
		r = [n, randf() < float(DUCK_CHANCE.get(f.difficulty, 0.8))]
		_duck_roll[f] = r
	return r[1]


func _strike(f: Node3D, kind: String) -> void:
	if _cool.has(f):
		return
	_cool[f] = 1.3
	hits[kind] += 1
	_pusher.global_position = f.global_position + Vector3(0, 0, -2)
	var info := {"damage": DAMAGE[kind], "react": "stagger", "guard": "unblockable", "move": "hazard", "dir": "", "push": 7.0, "lift": 0.0}
	if f is Player:
		f.receive_attack(info, _pusher)
	else:
		f.take_hit(info, Vector3(0, 0, 1), _pusher)
	Audio.play("wall_slam", f.global_position)
	Fx.impact(arena, f.global_position + Vector3.UP * 1.5, Vector3.BACK, arena._pal.gold, 14)


# ---------------- 칸이 떨어져 나간다 ----------------

func on_collapse(r: int) -> void:
	if r == 2:
		_side_away = 0.0
		return
	if not arena._halves.has(r):
		return
	Audio.play("train_horn", Vector3(0, 4, -30), -2.0, 0.85)
	for k in 2:
		var h: Node3D = arena._halves[r][k]
		var way := -1.0 if k == 0 else 1.0
		for x in [-2.0, 2.0]:
			Fx.impact(arena, Vector3(x, -0.6, way * (float(arena.rings[r]) - 10.0)), Vector3.UP, arena._pal.gold, 12)
		var tw := create_tween()
		tw.tween_property(h, "position:z", way * 420.0, 9.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(h.hide)
