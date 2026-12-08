extends SceneTree
## Quaternius Universal Animation Library (CC0) → assets/motions/*.res (MocapClip)
## 쓰는 법: 받은 zip 의 Unreal-Godot 폴더 glb 를 _ual_src/ (저장소에 안 올림)에 넣고
##   godot --headless --import
##   godot --headless -s res://tools/ual_convert.gd            (바꿔 저장)
##   godot --headless -s res://tools/ual_convert.gd -- report  (높이/발 위치만 보기)
## 뼈 이름이 게임 몸(Quaternius)과 같고 쉬는 자세도 같은 T 자세라 그대로 옮긴다.
## 바꾸는 식은 tools/mixamo_convert.gd 와 같다 (쉬는 자세에서 세계 기준으로 얼마나 돌았나).

const SRC := "res://_ual_src/"
const OUT := "res://assets/motions/"
## 게임 이름 → [파일, 동작 이름, 반복, 시작 초, 끝 초(음수면 끝까지), 제자리로, 걸음 맞추기 방향]
## 전력 질주는 나아가는 거리를 재야 해서 _RM(뿌리 이동 있음) 파일에서 가져와 제자리로 만든다.
const CLIPS := {
	"sprint": ["UAL1_Standard_RM.glb", "Sprint", true, 0.0, -1.0, true, Vector3.BACK],
	"slide": ["UAL2_Standard.glb", "Slide", true, 0.0, -1.0, false, Vector3.ZERO],
	"slide_in": ["UAL2_Standard.glb", "Slide_Start", false, 0.0, -1.0, false, Vector3.ZERO],
	"knockback": ["UAL2_Standard.glb", "Hit_Knockback", false, 0.0, -1.0, false, Vector3.ZERO],
	"get_up": ["UAL2_Standard.glb", "LayToIdle", false, 0.0, -1.0, false, Vector3.ZERO],
	"guard_break": ["UAL2_Standard.glb", "Idle_Shield_Break", false, 0.0, -1.0, false, Vector3.ZERO],
	"die_side": ["UAL1_Standard.glb", "Death01", false, 0.0, -1.0, false, Vector3.ZERO],
}


func _init() -> void:
	var report := OS.get_cmdline_user_args().has("report")
	var scenes := {}
	for name in CLIPS:
		var c: Array = CLIPS[name]
		var path: String = SRC + c[0]
		if not ResourceLoader.exists(path):
			push_error("없음: " + path)
			continue
		if not scenes.has(path):
			scenes[path] = (load(path) as PackedScene).instantiate()
		var clip := _convert(scenes[path], c, report, name)
		if clip and not report:
			ResourceSaver.save(clip, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	for s in scenes.values():
		s.free()
	quit()


func _convert(scene: Node, c: Array, report: bool, name: String) -> MocapClip:
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	if not ap.has_animation(c[1]):
		push_error("동작 없음: " + str(c[1]))
		return null
	var anim := ap.get_animation(c[1])
	var n := sk.get_bone_count()
	var rest_g: Array[Transform3D] = []
	for i in n:
		rest_g.append(sk.get_bone_global_rest(i))
	var hips := sk.find_bone("pelvis")
	var height := rest_g[hips].origin.y
	var pos_t := {}
	var rot_t := {}
	for t in anim.get_track_count():
		var bi := sk.find_bone(str(anim.track_get_path(t).get_concatenated_subnames()))
		if bi < 0:
			continue
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			pos_t[bi] = t
		elif anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot_t[bi] = t
	var fps := 30.0
	var t0: float = c[3]
	var t1: float = anim.length if c[4] < 0.0 else c[4]
	var loop: bool = c[2]
	var frames := int(round((t1 - t0) * fps)) + (0 if loop else 1)
	var clip := MocapClip.new()
	clip.fps = fps
	clip.frames = frames
	clip.loop = loop
	var idx := []
	for b in MocapClip.BONES:
		idx.append(sk.find_bone(b))
	var foot_l := sk.find_bone("foot_l")
	var foot_r := sk.find_bone("foot_r")
	var lines := []
	var sync_dir: Vector3 = c[6]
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
	if c[5] and frames > 1:
		# 제자리로: 처음과 끝 사이 수평으로 나아간 것을 고르게 뺀다
		var span := float(frames) if loop else float(frames - 1)
		var drift := (clip.root[frames - 1] - clip.root[0]) * (span / float(frames - 1))
		drift.y = 0.0
		clip.stride = drift
		for f in frames:
			clip.root[f] -= drift * (float(f) / span)
	if not loop and frames > 0:
		# 한 번 하는 동작: 수평 위치는 첫 프레임 기준 (시작할 때 몸이 튀지 않게)
		var first := clip.root[0]
		first.y = 0.0
		for f in frames:
			clip.root[f] -= first
	if report:
		print("== ", name, " len=", anim.length, " frames=", frames, " stride=", clip.stride, " sync=", clip.sync)
		for l in lines:
			print(l)
	return clip
