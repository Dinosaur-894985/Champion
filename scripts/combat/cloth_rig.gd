class_name ClothRig
extends RefCounted
## 흔들리는 천 (장신구 칸: 망토, 목도리 꼬리, 허리 천).
## 몸 뼈대에 천 뼈 사슬을 더하고, 사슬 점을 매 프레임 굴린다 (관성 + 중력 + 모양 유지 + 몸 캡슐에 안 뚫리게).
## 천 메시는 이 뼈들에 붙어 있어 맞았을 때 번쩍임(overlay)·그림자도 그대로 따라간다.
## 화면에 그리는 일만 한다 (판정·움직임과 상관없다).

const GRAVITY := Vector3(0, -9.8, 0)

var sm: SkinModel
var sk: Skeleton3D
var chains := []     # {root, bones: [], axis: [], rest_local: [], pts, prev, len: [], stiff: []}
var caps := []       # [뼈 a, 뼈 b, 반지름 (뼈대 길이)]
var links := []      # [사슬 a, 사슬 b, 줄마다 거리] 옆 사슬끼리 폭 유지
var kind := ""
var _last_us := 0
var _fresh := true
var _t := 0.0


## 천 모양: 사슬마다 점들 (기준 자세 공간), 붙는 뼈, 메시 폭
func setup(model: SkinModel, what: String, acc: Color) -> void:
	sm = model
	sk = model.skeleton
	kind = what
	var cols := []        # 사슬마다 점 목록
	var root := "spine_03"
	var stiff := []
	var mat := {}
	var sheets := []      # [사슬 번호들, 왼쪽 끝 x 넓힘, 오른쪽 끝 x 넓힘] — 한 장의 천
	match what:
		"cape":
			# 어깨뼈 아래에서 종아리까지, 아래로 갈수록 넓게
			for x in [-1.0, 0.0, 1.0]:
				var pts := PackedVector3Array()
				for i in 6:
					var k := i / 5.0
					pts.append(Vector3(x * lerpf(0.15, 0.25, k), lerpf(1.46, 0.5, k), lerpf(-0.2, -0.29, k)))
				cols.append(pts)
			stiff = [1.0, 0.3, 0.16, 0.1, 0.07, 0.06]
			sheets = [[[0, 1, 2], 0.05]]
			mat = {"base": "acc", "trim": OutfitGear.GOLD, "tw": 0.03, "tm": 0.8, "rough": 0.8, "pat": 0}
		"scarf":
			root = "neck_01"
			for x in [-0.03, 0.035]:
				var pts := PackedVector3Array()
				for i in 7:
					var k := i / 6.0
					var len := 0.78 if x < 0.0 else 0.62   # 두 꼬리 길이를 다르게
					pts.append(Vector3(x + x * 1.2 * k, 1.52 - len * k, lerpf(-0.11, -0.24, k)))
				cols.append(pts)
			stiff = [1.0, 0.2, 0.1, 0.06, 0.04, 0.03, 0.03]
			sheets = [[[0], 0.036], [[1], 0.032]]
			mat = {"base": "acc", "trim": "acc_light", "tw": 0.012, "tm": 0.0, "rough": 0.85, "pat": 0}
		"tails":
			root = "pelvis"
			for side in [1.0, -1.0]:   # 앞, 뒤
				for x in [-0.06, 0.06]:
					var pts := PackedVector3Array()
					for i in 5:
						var k := i / 4.0
						var z0 := 0.14 if side > 0 else -0.17
						pts.append(Vector3(x * (1.0 + k * 0.4), lerpf(0.97, 0.47, k), z0 + side * 0.04 * k))
					cols.append(pts)
			stiff = [1.0, 0.22, 0.12, 0.08, 0.06]
			sheets = [[[0, 1], 0.05], [[2, 3], 0.06]]
			mat = {"base": "acc_dark", "trim": OutfitGear.SAND, "tw": 0.022, "tm": 0.0, "rough": 0.88, "pat": 0}
	if cols.is_empty():
		return
	var ri := sk.find_bone(root)
	var root_rest := sk.get_bone_global_rest(ri)
	# 천 자리는 남자 몸 기준: 다른 몸이면 붙는 뼈가 옮겨 간 만큼 옮긴다
	if model.body != 0:
		var d := root_rest.origin - SkinModel.male_rest(root)
		for ci in cols.size():
			var moved := PackedVector3Array()
			for q in cols[ci]:
				moved.append(q + d)
			cols[ci] = moved
	var skin := Skin.new()
	for ci in cols.size():
		var pts: PackedVector3Array = cols[ci]
		var ch := {"root": ri, "bones": [], "axis": [], "rest_local": [], "len": [], "stiff": stiff,
			"pts": PackedVector3Array(), "prev": PackedVector3Array(), "rest": pts}
		var parent := ri
		for j in pts.size() - 1:
			var bname := "cloth_%d_%d" % [ci, j]
			sk.add_bone(bname)
			var bi := sk.get_bone_count() - 1
			sk.set_bone_parent(bi, parent)
			var local := Transform3D(Basis(), pts[j])
			if j == 0:
				local = root_rest.affine_inverse() * local
			else:
				local = Transform3D(Basis(), pts[j] - pts[j - 1])
			sk.set_bone_rest(bi, local)
			sk.set_bone_pose_position(bi, local.origin)
			sk.set_bone_pose_rotation(bi, local.basis.get_rotation_quaternion())
			skin.add_named_bind(bname, Transform3D(Basis(), pts[j]).affine_inverse())
			ch.bones.append(bi)
			ch.axis.append((pts[j + 1] - pts[j]).normalized())
			ch.len.append(pts[j].distance_to(pts[j + 1]))
			parent = bi
		for p in pts:
			ch.rest_local.append(root_rest.affine_inverse() * p)
		ch.pts.resize(pts.size())
		ch.prev.resize(pts.size())
		chains.append(ch)
	# 옆 사슬끼리 (한 장 안에서) 폭 유지
	for sh in sheets:
		var ids: Array = sh[0]
		for k in ids.size() - 1:
			var a: int = ids[k]
			var b: int = ids[k + 1]
			var d := []
			for j in (cols[a] as PackedVector3Array).size():
				d.append((cols[a][j] as Vector3).distance_to(cols[b][j]))
			links.append([a, b, d])
	# 몸 캡슐 (뚫고 들어가지 않게)
	var cap := func(a: String, b: String, r: float) -> void:
		caps.append([sk.find_bone(a), sk.find_bone(b), r])
	cap.call("spine_01", "spine_03", 0.19 if what == "cape" else 0.155)
	cap.call("spine_03", "neck_01", 0.13)
	cap.call("thigh_l", "thigh_r", 0.12)
	for s in ["l", "r"]:
		cap.call("thigh_" + s, "calf_" + s, 0.09)
		cap.call("calf_" + s, "foot_" + s, 0.07)
	if what == "scarf":
		for s in ["l", "r"]:
			cap.call("clavicle_" + s, "upperarm_" + s, 0.07)

	# 천 메시
	var mi := MeshInstance3D.new()
	mi.name = "Cloth_" + what
	mi.mesh = _sheet_mesh(sheets, cols, skin)
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.material_override = OutfitGear.material(mat, acc, true)
	sm.meshes.append(mi)


## 천 한 장들을 격자로 만든다. 정점은 가까운 두 사슬, 위아래 두 뼈에 무게를 나눈다
func _sheet_mesh(sheets: Array, cols: Array, skin: Skin) -> ArrayMesh:
	var v_pos := PackedVector3Array()
	var v_n := PackedVector3Array()
	var v_uv := PackedVector2Array()
	var v_uv2 := PackedVector2Array()
	var v_b := PackedInt32Array()
	var v_w := PackedFloat32Array()
	var idx := PackedInt32Array()
	var bind_of := func(ci: int, j: int) -> int:
		var nb: int = chains[ci].bones.size()
		return ci * nb + clampi(j, 0, nb - 1)   # 묶음 번호 = 추가한 순서
	for sh in sheets:
		var ids: Array = sh[0]
		var flare: float = sh[1]
		var npts: int = (cols[ids[0]] as PackedVector3Array).size()
		var segs := npts - 1
		var rows := segs * 3 + 1
		var across := 7 if ids.size() > 1 else 3
		var base := v_pos.size()
		for r in rows:
			var v := float(r) / 3.0          # 사슬을 따라 (점 번호 단위)
			var j := mini(int(floor(v)), segs - 1)
			var s := v - j
			for c in across:
				var u := float(c) / (across - 1)    # 0..1 왼쪽 → 오른쪽
				# 사슬 사이 자리
				var cu := u * (ids.size() - 1)
				var c0 := mini(int(floor(cu)), maxi(ids.size() - 2, 0))
				var cf := cu - c0 if ids.size() > 1 else 0.0
				var ca: int = ids[c0]
				var cb: int = ids[mini(c0 + 1, ids.size() - 1)]
				var pa: Vector3 = (cols[ca][j] as Vector3).lerp(cols[ca][j + 1], s)
				var pb: Vector3 = (cols[cb][j] as Vector3).lerp(cols[cb][j + 1], s)
				var p := pa.lerp(pb, cf)
				# 양 끝을 조금 넓혀 천 끝이 사슬 밖으로 나오게
				var side := (u - 0.5) * 2.0
				p.x += side * flare * (1.0 if ids.size() > 1 else 1.0)
				v_pos.append(p)
				v_n.append(Vector3(0, 0, -1) if p.z < 0.0 else Vector3(0, 0, 1))
				v_uv.append(Vector2(p.x, p.y))
				# 가장자리 거리 (양옆과 아래)
				var width := absf(pb.x - pa.x) + flare * 2.0 if ids.size() > 1 else flare * 2.0
				var e := minf(minf(u, 1.0 - u) * width, minf(segs - v, v) * (chains[ca].len[j] as float))
				v_uv2.append(Vector2(p.z, e))
				# 무게: 위아래 뼈 (j-1, j, j+1) × 두 사슬
				var wb := {}
				var rowsw := []
				if s < 0.5:
					rowsw = [[j, 0.5 + s], [j - 1, 0.5 - s]] if j > 0 else [[j, 1.0]]
				else:
					rowsw = [[j, 1.5 - s], [j + 1, s - 0.5]] if j + 1 < segs else [[j, 1.0]]
				for rw in rowsw:
					var k1: int = bind_of.call(ca, rw[0])
					var k2: int = bind_of.call(cb, rw[0])
					wb[k1] = wb.get(k1, 0.0) + rw[1] * (1.0 - cf)
					wb[k2] = wb.get(k2, 0.0) + rw[1] * cf
				var list := []
				for k in wb:
					list.append([k, wb[k]])
				list.sort_custom(func(x, y): return x[1] > y[1])
				list = list.slice(0, 4)
				var sum := 0.0
				for e2 in list:
					sum += e2[1]
				for q in 4:
					if q < list.size():
						v_b.append(list[q][0])
						v_w.append(list[q][1] / sum)
					else:
						v_b.append(0)
						v_w.append(0.0)
		for r in rows - 1:
			for c in across - 1:
				var a := base + r * across + c
				var b := a + 1
				var d := a + across
				var e := d + 1
				idx.append_array(PackedInt32Array([a, b, e, a, e, d]))
	# 법선: 면에서 계산 (천은 양면)
	var nrm := PackedVector3Array()
	nrm.resize(v_pos.size())
	for t in range(0, idx.size(), 3):
		var c := (v_pos[idx[t + 1]] - v_pos[idx[t]]).cross(v_pos[idx[t + 2]] - v_pos[idx[t]])
		for q in 3:
			nrm[idx[t + q]] += c
	for i in nrm.size():
		var n := nrm[i].normalized()
		# 바깥(몸 반대쪽)을 보게
		if n.dot(v_n[i]) < 0.0:
			n = -n
		nrm[i] = n
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v_pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = v_uv
	arrays[Mesh.ARRAY_TEX_UV2] = v_uv2
	arrays[Mesh.ARRAY_BONES] = v_b
	arrays[Mesh.ARRAY_WEIGHTS] = v_w
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 매 프레임 (SkinModel.apply 끝에서): 사슬 점을 굴리고 천 뼈를 그 방향으로 돌린다
func update() -> void:
	if chains.is_empty() or not sk.is_inside_tree():
		return
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_us) / 1000000.0, 1.0 / 240.0, 1.0 / 30.0)
	if _last_us == 0:
		dt = 1.0 / 60.0
	_last_us = now
	_t += dt
	var X := sk.global_transform
	var scl := X.basis.get_scale().x
	var xb_inv := X.basis.inverse()
	# 몸 캡슐 (월드)
	var wcaps := []
	for c in caps:
		wcaps.append([X * sk.get_bone_global_pose(c[0]).origin, X * sk.get_bone_global_pose(c[1]).origin, float(c[2]) * scl])
	var sway := 0.0
	if kind == "scarf":
		sway = 1.0
	for ch in chains:
		var root_g: Transform3D = X * sk.get_bone_global_pose(ch.root)
		var pts: PackedVector3Array = ch.pts
		var prev: PackedVector3Array = ch.prev
		var n := pts.size()
		var goal := PackedVector3Array()
		goal.resize(n)
		for i in n:
			goal[i] = root_g * (ch.rest_local[i] as Vector3)
		if _fresh or pts[0].distance_to(goal[0]) > 1.5:
			for i in n:
				pts[i] = goal[i]
				prev[i] = goal[i]
		pts[0] = goal[0]
		prev[0] = goal[0]
		for i in range(1, n):
			var vel := (pts[i] - prev[i]) * 0.94
			prev[i] = pts[i]
			var flutter := Vector3.ZERO
			if sway > 0.0:
				flutter = root_g.basis.x.normalized() * sin(_t * 9.0 + i * 0.9) * 0.0006 * i
			pts[i] += vel + GRAVITY * dt * dt + flutter
			pts[i] = pts[i].lerp(goal[i], float(ch.stiff[i]))
		ch.pts = pts
		ch.prev = prev
	# 길이·폭·몸 충돌
	for it in 3:
		for ch in chains:
			var pts: PackedVector3Array = ch.pts
			for i in range(1, pts.size()):
				var d := pts[i] - pts[i - 1]
				var L: float = float(ch.len[i - 1]) * scl
				pts[i] = pts[i - 1] + d.normalized() * L if d.length() > 1e-6 else pts[i - 1] + Vector3(0, -L, 0)
				for c in wcaps:
					pts[i] = _push_out(pts[i], c[0], c[1], c[2])
			ch.pts = pts
		for lk in links:
			var A: PackedVector3Array = chains[lk[0]].pts
			var Bp: PackedVector3Array = chains[lk[1]].pts
			for i in range(1, A.size()):
				var want: float = float(lk[2][i]) * scl
				var d := Bp[i] - A[i]
				var cur := d.length()
				if cur < 1e-6:
					continue
				var fix := d * ((cur - want) / cur) * 0.25
				A[i] += fix
				Bp[i] -= fix
			chains[lk[0]].pts = A
			chains[lk[1]].pts = Bp
	_fresh = false
	# 천 뼈 돌리기
	for ch in chains:
		var pg: Basis = sk.get_bone_global_pose(ch.root).basis.orthonormalized()
		var pts: PackedVector3Array = ch.pts
		for j in ch.bones.size():
			var bi: int = ch.bones[j]
			var rest_b := sk.get_bone_rest(bi).basis
			var g_rest := pg * rest_b
			var cur := (g_rest * (ch.axis[j] as Vector3)).normalized()
			var want := (xb_inv * (pts[j + 1] - pts[j])).normalized()
			var g := g_rest
			if cur.cross(want).length() > 1e-5:
				g = Basis(Quaternion(cur, want)) * g_rest
			var local := (pg.inverse() * g).orthonormalized()
			sk.set_bone_pose_rotation(bi, local.get_rotation_quaternion())
			pg = g.orthonormalized()


static func _push_out(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	var c := a + ab * t
	var d := p - c
	var len := d.length()
	if len >= r or len < 1e-6:
		return p
	return c + d / len * r
