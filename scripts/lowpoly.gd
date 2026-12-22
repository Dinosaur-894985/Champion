class_name LowPoly
extends RefCounted
## 로우폴리 모양을 만드는 도우미 모음.
## 기본 도형(상자, 원기둥, 구 등)을 각진 면(플랫 셰이딩)으로 바꾸고,
## 원하면 꼭짓점을 살짝 흔들어 돌, 나무처럼 자연스러운 모양을 만든다.


## 매끈한 모양으로 만들까 (상자는 모서리를 둥글리고, 원기둥·공은 면을 늘려 부드럽게).
## 끄면 예전처럼 각진 로우폴리. 꼭짓점을 흔드는 것(바위, 나무)은 늘 각지게 둔다.
static var smooth := true
## 상자 모서리를 얼마나 둥글릴까 (가장 짧은 변 대비). 결투사 몸은 더 둥글게 (BodyRig 가 잠깐 바꾼다)
static var round_scale := 0.14


## 도형을 만든다. jitter > 0 이면 꼭짓점을 무작위로 흔든 각진 면 (바위, 나무),
## 아니면 매끈한 모양 (smooth 를 끄면 각진 면).
static func flat(mesh: Mesh, jitter: float = 0.0, seed_value: int = 0) -> ArrayMesh:
	if smooth and jitter <= 0.0:
		var sm := _smooth(mesh)
		if sm:
			return sm
	return _faceted(mesh, jitter, seed_value)


## 매끈한 모양. 못 만드는 도형이면 null (각진 면으로 만든다)
static func _smooth(mesh: Mesh) -> ArrayMesh:
	var fine := _detail_scale()
	if mesh is BoxMesh:
		var sz: Vector3 = (mesh as BoxMesh).size
		var m := minf(sz.x, minf(sz.y, sz.z))
		var body := round_scale >= 0.3    # 결투사 몸: 작은 것도 둥글고 곱게
		if m < (0.05 if body else 0.2):
			return null    # 얇은 판(줄무늬, 벽돌 무늬), 작은 장식은 그대로 (삼각형 아끼기)
		return rounded_box(sz, clampf(m * round_scale, 0.008, 0.1), 2 if body else 1)
	if mesh is CylinderMesh:
		var c := (mesh as CylinderMesh).duplicate() as CylinderMesh
		if c.radial_segments <= 4:
			return null
		var r := maxf(c.top_radius, c.bottom_radius)
		var want := 14 if r < 0.5 else (20 if r < 5.0 else 36)
		c.radial_segments = maxi(c.radial_segments, int(want * fine))
		return _plain_copy(c)
	if mesh is SphereMesh:
		var sp := (mesh as SphereMesh).duplicate() as SphereMesh
		sp.radial_segments = maxi(sp.radial_segments, int(18 * fine))
		sp.rings = maxi(sp.rings, int(10 * fine))
		return _plain_copy(sp)
	return null


## 화질 '낮음'이면 면 수를 줄인다
static func _detail_scale() -> float:
	GameSettings.ensure_loaded()
	return 0.7 if GameSettings.quality == "low" else 1.0


## 기본 도형의 꼭짓점과 (부드러운) 법선만 옮겨 담는다 (merge_children 이 합칠 수 있게)
static func _plain_copy(mesh: PrimitiveMesh) -> ArrayMesh:
	var arrays := mesh.get_mesh_arrays()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	for i in idx:
		ov.append(verts[i])
		on.append(normals[i])
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	var res := ArrayMesh.new()
	res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return res


## 모서리가 둥근 상자. r: 둥근 모서리 반지름. bands: 모서리 띠 칸 수 (1 = 비스듬히 깎은 모서리, 2 이상 = 둥근 모서리)
static func rounded_box(size: Vector3, r: float, bands := 2) -> ArrayMesh:
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.95)
	var inner := h - Vector3(r, r, r)
	var coords := []
	for a in 3:
		var e: float = h[a]
		var k: float = inner[a]
		# 모서리 띠 칸: 1 = 비스듬히 깎기, 2 이상 = 둥글게 (칸이 많을수록 매끈)
		var row := [-e]
		for i in range(bands - 1, 0, -1):
			row.append(-(k + r * sin(i * PI / (2.0 * bands))))
		row.append_array([-k, k])
		for i in range(1, bands):
			row.append(k + r * sin(i * PI / (2.0 * bands)))
		row.append(e)
		coords.append(row)
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side in [-1.0, 1.0]:
			var cu: Array = coords[u]
			var cv: Array = coords[v]
			var grid := []
			for i in cu.size():
				var row := []
				for j in cv.size():
					var p := Vector3.ZERO
					p[axis] = side * h[axis]
					p[u] = cu[i]
					p[v] = cv[j]
					var q := p.clamp(-inner, inner)
					var d := p - q
					var n := Vector3.ZERO
					n[axis] = side
					if d.length() > 1e-6:
						n = d.normalized()
					row.append([q + n * r if d.length() > 1e-6 else p, n])
				grid.append(row)
			for i in cu.size() - 1:
				for j in cv.size() - 1:
					var a0: Array = grid[i][j]
					var a1: Array = grid[i + 1][j]
					var a2: Array = grid[i + 1][j + 1]
					var a3: Array = grid[i][j + 1]
					for tri in [[a0, a1, a2], [a0, a2, a3]]:
						var p0: Vector3 = tri[0][0]
						var p1: Vector3 = tri[1][0]
						var p2: Vector3 = tri[2][0]
						var fn := (p1 - p0).cross(p2 - p0)
						if fn.length_squared() < 1e-14:
							continue
						var avg: Vector3 = tri[0][1] + tri[1][1] + tri[2][1]
						# Godot 은 시계 방향이 앞면: 바깥을 볼 때 시계 방향이 되도록
						var order := [0, 1, 2] if fn.dot(avg) < 0.0 else [0, 2, 1]
						for o in order:
							ov.append(tri[o][0])
							on.append(tri[o][1])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	var res := ArrayMesh.new()
	res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return res


static func _faceted(mesh: Mesh, jitter: float = 0.0, seed_value: int = 0) -> ArrayMesh:
	var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		indices.resize(verts.size())
		for i in verts.size():
			indices[i] = i

	# 같은 위치의 꼭짓점은 같은 만큼 흔들어야 틈이 생기지 않는다.
	var moved := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var shifted := PackedVector3Array()
	shifted.resize(verts.size())
	for i in verts.size():
		var v := verts[i]
		if jitter > 0.0:
			var key := Vector3i(roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0))
			if not moved.has(key):
				moved[key] = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter
			v += moved[key]
		shifted[i] = v

	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	for t in range(0, indices.size(), 3):
		var ia := indices[t]
		var ib := indices[t + 1]
		var ic := indices[t + 2]
		var a := shifted[ia]
		var b := shifted[ib]
		var c := shifted[ic]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-12:
			continue
		n = n.normalized()
		var orig := normals[ia] + normals[ib] + normals[ic]
		if orig.dot(n) < 0.0:
			n = -n
		out_v.append(a)
		out_v.append(b)
		out_v.append(c)
		out_n.append(n)
		out_n.append(n)
		out_n.append(n)

	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_v
	out[Mesh.ARRAY_NORMAL] = out_n
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return result


static func mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return RenderStyle.finish(m)   # 테두리 빛, 옅은 얼룩 (scripts/render_style.gd)


## 각진 도형 하나를 MeshInstance3D 로 만들어 parent 아래에 붙인다.
static func part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO,
		rot_deg: Vector3 = Vector3.ZERO, jitter: float = 0.0, seed_value: int = 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = flat(mesh, jitter, seed_value)
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func cyl(top: float, bottom: float, height: float, segments: int = 8, rings: int = 1) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = rings
	return m


static func sphere(radius: float, segments: int = 8, rings: int = 5) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	return m


static func prism(size: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = size
	return m


## node 아래의 각진 도형(MeshInstance3D)들을 재질별로 한 덩어리로 합친다.
## 웹(WebGL) 버전은 그릴 물체가 약 1000개를 넘으면 화면 전체가 안 그려진다.
## 그래서 따로 움직이지 않는 장식은 합쳐서 물체 수를 줄인다.
##   deep: 손자 노드 아래까지 합친다 (false 면 바로 아래 자식만)
##   skip: 합치지 않을 것 (나중에 따로 다루는 것)
##   bake: 색만 다른 재질을 한 덩어리로 (색을 꼭짓점에 칠한다). 게임 중에 재질 색을 바꾸지 않는 곳에서만.
## 그림자를 끈 것, 숨긴 것, 자식이 달린 것은 그대로 둔다. 합친 MeshInstance3D 를 돌려준다.
static func merge_children(node: Node3D, deep := true, skip: Array = [], bake := false) -> MeshInstance3D:
	return _merge(node, 1 if deep else 0, skip, bake)


## 움직이지 않는 것만 골라 깊이 합친다 (경기장 고리처럼 통째로만 움직이는 곳).
## 스크립트가 붙은 것(발판·승강기·부서지는 기둥 등), 움직이는 몸체, 숨긴 것, meta "no_merge" 가 붙은 것은
## 안으로 들어가지 않는다. 색만 다른 재질은 한 덩어리로 묶고(bake), 그림자를 끈 장식도 따로 한 덩어리로 묶는다.
## 게임 중에 재질을 바꾸는 것(깜빡임 등)은 skip 에 넣거나 meta "no_merge" 를 붙일 것.
static func merge_static(node: Node3D, skip: Array = []) -> MeshInstance3D:
	return _merge(node, 2, skip, true)


## 들어가서 합쳐도 되는 '가만히 있는' 노드인가 (merge_static 용)
static func _static_holder(n: Node3D) -> bool:
	return n.get_script() == null and n.visible and not n.has_meta("no_merge") \
			and not (n is AnimatableBody3D or n is RigidBody3D or n is CharacterBody3D or n is Skeleton3D \
				or n is GPUParticles3D or n is CPUParticles3D or n is Camera3D)


## 색을 꼭짓점에 칠해 합칠 수 있는 재질인가 (불투명, 그림 없음, 이미 꼭짓점 색을 쓰지 않음)
static func _bakeable(m: Material) -> bool:
	var b := m as BaseMaterial3D
	return b != null and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.albedo_texture == null \
			and not b.vertex_color_use_as_albedo and b.albedo_color.a >= 0.999 and b.next_pass == null


## 겉모습이 같은 재질끼리 같은 열쇠. no_color: 색은 빼고 비교 (색은 꼭짓점에 칠한다)
static func _look_key(m: Material, no_color: bool) -> Variant:
	if not (m is BaseMaterial3D):
		return m
	var parts := PackedStringArray()
	for pr in m.get_property_list():
		if not (pr.usage & PROPERTY_USAGE_STORAGE) or pr.name in ["resource_name", "resource_path", "resource_local_to_scene", "script"]:
			continue
		if no_color and pr.name == "albedo_color":
			continue
		var v: Variant = m.get(pr.name)
		parts.append(str(v.get_instance_id()) if v is Object else var_to_str(v))
	return "|".join(parts)


## mode 0: 바로 아래 자식만, 1: 메시가 아닌 노드 안까지 모두, 2: 가만히 있는 노드 안까지
##   (+ 그림자 끈 것, 그림자만 그리는 것도 따로 합침)
## 합친 도형은 번호(인덱스)를 그대로 살려 같은 꼭짓점을 다시 쓴다: 그래픽 카드가 꼭짓점을 세 번씩 다시 계산하지 않는다.
## 불러오기를 빠르게: 같은 도형은 꼭짓점을 한 번만 꺼내 오고(그래픽 서버에서 꺼내는 일이 비싸다),
## 법선 돌리기는 한꺼번에 계산한다 (웹은 스크립트 한 줄 한 줄이 느리다).
static func _merge(node: Node3D, mode: int, skip: Array, bake: bool) -> MeshInstance3D:
	# 1) 합칠 조각과 그 위치를 모은다
	var parts: Array = []      # [MeshInstance3D, Transform3D]
	var stack: Array = [[node, Transform3D.IDENTITY]]
	var plain_ok := {}         # 도형 -> 합칠 수 있나 (한 번만 확인)
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		for c in (it[0] as Node).get_children():
			var n3 := c as Node3D
			if n3 == null:
				continue
			var xf: Transform3D = it[1] * n3.transform
			var mi := c as MeshInstance3D
			var cast: int = mi.cast_shadow if mi != null else -1
			var ok_cast := cast == GeometryInstance3D.SHADOW_CASTING_SETTING_ON or (mode == 2 and \
					(cast == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or cast == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
			if mi != null and mi.mesh != null and mi.get_child_count() == 0 and mi.visible and ok_cast \
					and mi.material_overlay == null and not skip.has(mi):
				if not plain_ok.has(mi.mesh):
					plain_ok[mi.mesh] = _plain(mi.mesh)
				if plain_ok[mi.mesh]:
					parts.append([mi, xf])
			elif mi == null and (mode == 1 or (mode == 2 and _static_holder(n3) and not skip.has(c))):
				stack.append([c, xf])
	# 2) 재질(겉모습)·그림자가 같은 것끼리 꼭짓점을 모은다
	var groups := {}       # 열쇠 -> [꼭짓점, 법선, 색(또는 null), 재질, 그림자 설정, 번호]
	var looks := {}        # 재질 -> 겉모습 열쇠 (한 번만 계산)
	var arrays := {}       # [도형, 면 번호] -> 꼭짓점 배열 (한 번만 꺼낸다)
	var order: Array = []
	for pr in parts:
		var mi: MeshInstance3D = pr[0]
		var xf: Transform3D = pr[1]
		var cast: int = mi.cast_shadow
		# 법선 돌리기: 고르게 늘린(또는 그대로인) 회전이면 한꺼번에, 한쪽만 늘렸으면 하나씩 정규화
		var basis_n := xf.basis.inverse().transposed()
		var uniform := basis_n.is_conformal()
		if uniform:
			basis_n = basis_n * (1.0 / basis_n.x.length())
		var nxf := Transform3D(basis_n, Vector3.ZERO)
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(s)
			var colored := bake and _bakeable(m)
			var key: Variant = [m, cast]
			if bake:
				if not looks.has(m):
					looks[m] = _look_key(m, colored)
				key = [looks[m], colored, cast]
			if not groups.has(key):
				groups[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray() if colored else null, m, cast, PackedInt32Array()]
				order.append(key)
			var ak := [mi.mesh, s]
			if not arrays.has(ak):
				arrays[ak] = mi.mesh.surface_get_arrays(s)
			var arr: Array = arrays[ak]
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var g: Array = groups[key]
			var base: int = g[0].size()
			g[0].append_array(xf * vs)
			var nn: PackedVector3Array = nxf * ns
			if not uniform:
				for i in nn.size():
					nn[i] = nn[i].normalized()
			g[1].append_array(nn)
			if colored:
				var cc := PackedColorArray()
				cc.resize(vs.size())
				cc.fill((m as BaseMaterial3D).albedo_color)
				g[2].append_array(cc)
			var gi: PackedInt32Array = g[5]
			if idx.is_empty():
				for i in vs.size():
					gi.append(base + i)
			elif base == 0:
				gi.append_array(idx)
			else:
				var off := idx.duplicate()
				for i in off.size():
					off[i] += base
				gi.append_array(off)
			g[5] = gi
	# 3) 그림자 설정마다 한 도형으로 (그림자 켠 것은 비어도 만들어 돌려준다)
	var res := MeshInstance3D.new()
	res.mesh = _build(groups, order, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	node.add_child(res)
	for cast in [GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]:
		var more := _build(groups, order, cast)
		if more.get_surface_count() > 0:
			var r2 := MeshInstance3D.new()
			r2.mesh = more
			r2.cast_shadow = cast
			node.add_child(r2)
	for pr in parts:
		var p: Node = pr[0]
		p.get_parent().remove_child(p)
		p.free()
	return res


## 모은 조각으로 도형 하나 (cast: 이 그림자 설정인 것만)
static func _build(groups: Dictionary, order: Array, cast: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for key in order:
		var g: Array = groups[key]
		if g[4] != cast:
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g[0]
		a[Mesh.ARRAY_NORMAL] = g[1]
		a[Mesh.ARRAY_INDEX] = g[5]
		var m: Material = g[3]
		if g[2] != null:
			a[Mesh.ARRAY_COLOR] = g[2]
			# 색은 꼭짓점에서: 재질은 흰색 + 꼭짓점 색 (꼭짓점 색은 sRGB 로 읽어야 원래 색과 같다)
			var bm := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
			bm.albedo_color = Color.WHITE
			bm.vertex_color_use_as_albedo = true
			bm.vertex_color_is_srgb = true
			m = bm
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out


## 꼭짓점과 법선만 있는 삼각형 도형인가 (색, 무늬 좌표가 있으면 합치지 않는다)
static func _plain(mesh: Mesh) -> bool:
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var arr := mesh.surface_get_arrays(s)
		if arr[Mesh.ARRAY_COLOR] != null or arr[Mesh.ARRAY_TEX_UV] != null:
			return false
	return true
