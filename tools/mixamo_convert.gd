extends SceneTree
## 믹사모 FBX → assets/motions/*.res (MocapClip)
## 쓰는 법: _mixamo_src/ 폴더(저장소에 안 올림)에 FBX 를 넣고
##   godot --headless --import
##   godot --headless -s res://tools/mixamo_convert.gd            (바꿔 저장)
##   godot --headless -s res://tools/mixamo_convert.gd -- report  (높이/발 위치만 보기)

const SRC := "res://_mixamo_src/"
const OUT := "res://assets/motions/"
const MAP := {
	"pelvis": "Hips", "spine_03": "Spine2", "Head": "Head",
	"thigh_l": "LeftUpLeg", "calf_l": "LeftLeg", "foot_l": "LeftFoot",
	"thigh_r": "RightUpLeg", "calf_r": "RightLeg", "foot_r": "RightFoot",
	"upperarm_l": "LeftArm", "lowerarm_l": "LeftForeArm", "hand_l": "LeftHand",
	"upperarm_r": "RightArm", "lowerarm_r": "RightForeArm", "hand_r": "RightHand",
}
## 게임 이름 → [파일, 반복, 시작 초, 끝 초(음수면 끝까지), 제자리로 (앞으로 나아가는 것 빼기),
##   걸음 맞추기 방향 (왼발이 이쪽으로 가장 멀리 나간 때가 한 바퀴의 시작. ZERO 면 없음)]
## 시작/끝은 동작에서 쓸 부분만: 점프는 발이 떨어진 뒤부터, 맞기·쓰러지기는 가만히 서 있는 앞부분을 뺀다.
const CLIPS := {
	"idle": ["Fighting_Idle", true, 0.0, -1.0, true, Vector3.ZERO],
	"walk": ["Walking", true, 0.0, -1.0, true, Vector3.BACK],
	"run": ["Running", true, 0.0, -1.0, true, Vector3.BACK],
	"run_back": ["Running_Backward", true, 0.0, -1.0, true, Vector3.FORWARD],
	"strafe_l_walk": ["Strafe_Left_Walk", true, 0.0, -1.0, true, Vector3.RIGHT],
	"strafe_r_walk": ["Strafe_Right_Walk", true, 0.0, -1.0, true, Vector3.LEFT],
	"strafe_l_run": ["Strafe_Left_Run", true, 0.0, -1.0, true, Vector3.RIGHT],
	"strafe_r_run": ["Strafe_Right_Run", true, 0.0, -1.0, true, Vector3.LEFT],
	"jump_up": ["Jumping_Up", false, 0.5, -1.0, false, Vector3.ZERO],
	"fall": ["Falling_Idle", true, 0.0, -1.0, true, Vector3.ZERO],
	"land": ["Falling_To_Landing", false, 0.25, 1.0, false, Vector3.ZERO],
	"hit_light": ["Hit_Reaction", false, 0.6, 2.0, false, Vector3.ZERO],
	"hit_heavy": ["Hit_Reaction_2", false, 0.3, 2.3, false, Vector3.ZERO],
	"die_fwd": ["Dying", false, 0.3, 3.2, false, Vector3.ZERO],
	"die_back": ["Dying_Backwards", false, 0.6, 2.9, false, Vector3.ZERO],
	"victory_a": ["Victory", false, 0.0, -1.0, false, Vector3.ZERO],
	"victory_b": ["Victory__1_", false, 0.0, -1.0, false, Vector3.ZERO],
	"victory_idle": ["Victory_Idle", true, 0.0, -1.0, false, Vector3.ZERO],
}


func _init() -> void:
	var report := OS.get_cmdline_user_args().has("report")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for name in CLIPS:
		var c: Array = CLIPS[name]
		var path: String = SRC + c[0] + ".fbx"
		if not ResourceLoader.exists(path):
			push_error("없음: " + path)
			continue
		var clip := _convert(path, c, report, name)
		if not report:
			ResourceSaver.save(clip, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	quit()


func _convert(path: String, c: Array, report: bool, name: String) -> MocapClip:
	var scene: Node = (load(path) as PackedScene).instantiate()
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var anim := ap.get_animation(ap.get_animation_list()[0])
	var n := sk.get_bone_count()
	var rest_g: Array[Transform3D] = []
	for i in n:
		rest_g.append(sk.get_bone_global_rest(i))
	var hips := sk.find_bone("mixamorig_Hips")
	var height := rest_g[hips].origin.y
	# 뼈마다 트랙
	var pos_t := {}
	var rot_t := {}
	for t in anim.get_track_count():
		var bn := str(anim.track_get_path(t).get_concatenated_subnames())
		var bi := sk.find_bone(bn)
		if bi < 0:
			continue
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			pos_t[bi] = t
		elif anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot_t[bi] = t
	var fps := 30.0
	var t0: float = c[2]
	var t1: float = anim.length if c[3] < 0.0 else c[3]
	var frames := int(round((t1 - t0) * fps)) + (0 if c[1] else 1)
	var clip := MocapClip.new()
	clip.fps = fps
	clip.frames = frames
	clip.loop = c[1]
	var idx := []
	for b in MocapClip.BONES:
		idx.append(sk.find_bone("mixamorig_" + MAP[b]))
	var foot_l := sk.find_bone("mixamorig_LeftFoot")
	var foot_r := sk.find_bone("mixamorig_RightFoot")
	var lines := []
	var sync_dir: Vector3 = c[5]
	var best := -INF
	for f in frames:
		var time := t0 + f / fps
		var glob: Array[Transform3D] = []
		glob.resize(n)
		for i in n:
			var rest := sk.get_bone_rest(i)
			var p := rest.origin
			var q := rest.basis.get_rotation_quaternion()
			if pos_t.has(i):
				p = anim.position_track_interpolate(pos_t[i], time)
			if rot_t.has(i):
				q = anim.rotation_track_interpolate(rot_t[i], time)
			var local := Transform3D(Basis(q), p)
			var par := sk.get_bone_parent(i)
			glob[i] = glob[par] * local if par >= 0 else local
		for k in idx.size():
			var bi: int = idx[k]
			var d := (glob[bi].basis.orthonormalized() * rest_g[bi].basis.orthonormalized().inverse()).get_rotation_quaternion()
			clip.rot.append_array([d.x, d.y, d.z, d.w])
		clip.root.append((glob[hips].origin - rest_g[hips].origin) / height)
		var lead := (glob[foot_l].origin - glob[hips].origin).dot(sync_dir)
		if sync_dir != Vector3.ZERO and lead > best:
			best = lead
			clip.sync = float(f) / float(frames)
		if report and f % 3 == 0:
			var h := glob[hips].origin
			lines.append("%5.2f hips(%.2f,%.2f,%.2f) Lf(%.2f,%.2f) Rf(%.2f,%.2f)" % [time, h.x, h.y, h.z,
					glob[foot_l].origin.y, glob[foot_l].origin.z - h.z, glob[foot_r].origin.y, glob[foot_r].origin.z - h.z])
	if c[4] and frames > 1:
		# 제자리로: 처음과 끝 사이 수평으로 나아간 것을 고르게 뺀다
		var span := float(frames) if c[1] else float(frames - 1)
		var last := clip.root[frames - 1]
		var drift := (last - clip.root[0]) * (span / float(frames - 1))
		drift.y = 0.0
		clip.stride = drift
		for f in frames:
			clip.root[f] -= drift * (float(f) / span)
	if not c[1] and frames > 0:
		# 한 번 하는 동작: 수평 위치는 첫 프레임 기준 (시작할 때 몸이 튀지 않게)
		var first := clip.root[0]
		first.y = 0.0
		for f in frames:
			clip.root[f] -= first
	if report:
		print("== ", name, " len=", anim.length, " frames=", frames, " stride=", clip.stride, " sync=", clip.sync)
		for l in lines:
			print(l)
	scene.free()
	return clip
