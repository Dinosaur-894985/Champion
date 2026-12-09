"""나무·바위·덤불 모델 만들기 (블렌더, 화면 없이).

원본: Quaternius 'Ultimate Stylized Nature' (CC0, quaternius.com). 받은 FBX 와 잎 그림을
게임에 맞게 다듬어 assets/nature/ 에 .glb 와 .png 로 내보낸다.

다듬는 것
- 조각을 하나로 합치고, 크기·회전을 굳히고, 밑바닥 가운데를 원점으로.
- 재질 이름을 bark / leaves / rock / flowers / snow 로 통일 (게임이 맵 색으로 다시 칠한다).
- 꼭짓점 색으로 '그늘'을 굽는다: 잎은 안쪽·아래가 어둡고 바깥·위가 밝게, 줄기는 밑동이 어둡게,
  바위는 아래가 어둡고 윗면이 밝게. 실시간 계산 없이 입체감이 산다.
- 전나무는 위를 보는 잎 면을 따로 떼어 '눈' 재질로 (pine_*_snow).
- 잎 그림은 흑백(색을 입힐 수 있게)으로 512 크기로 줄인다.

실행 (blender 의 파이썬 모듈 bpy 필요: pip install bpy):
    python tools/blender/make_nature.py -- <원본 폴더(sources)> <저장소 루트>
"""
import bpy
import bmesh
import os
import sys
import math
from mathutils import Vector

# 게임 이름: (원본 FBX, 전나무 눈 덮인 판도 만들까)
MODELS = {
	"tree_round_1": ("NormalTree_5", False),
	"tree_round_2": ("BirchTree_4", False),
	"tree_maple_1": ("MapleTree_1", False),
	"tree_maple_2": ("MapleTree_2", False),
	"tree_maple_3": ("MapleTree_4", False),
	"pine_1": ("PineTree_1", True),
	"pine_2": ("PineTree_2", True),
	"pine_3": ("PineTree_3", True),
	"pine_4": ("PineTree_5", True),
	"bush_1": ("Bush", False),
	"bush_2": ("Bush_Large", False),
	"bush_3": ("Bush_Small", False),
	"bush_flowers_1": ("Bush_Flowers", False),
	"bush_flowers_2": ("Bush_Large_Flowers", False),
	"rock_1": ("Rock_1", False),
	"rock_2": ("Rock_2", False),
	"rock_3": ("Rock_3", False),
	"rock_4": ("Rock_4", False),
	"rock_5": ("Rock_5", False),
	"grass_1": ("Grass_Large", False),
	"flowers_1": ("Flower_3_Clump", False),
}
# 잎 그림: (원본, 흑백으로 바꿀까)
TEXTURES = {
	"leaves_round": ("Leaves_BW", False),
	"leaves_maple": ("MapleTree_Leaves_BW", False),
	"leaves_pine": ("PineTree_Leaves", True),
	"flowers": ("Flowers", False),
}
TEX_SIZE = 512


def kind_of(mat_name: str) -> str:
	n = mat_name.lower()
	if "leaves" in n or "leaf" in n:
		return "leaves"
	if "bark" in n or "trunk" in n:
		return "bark"
	if "rock" in n:
		return "rock"
	if "flower" in n:
		return "flowers"
	if "grass" in n:
		return "grass"
	return "bark"


def clean_scene():
	bpy.ops.wm.read_factory_settings(use_empty=True)


def load(fbx: str):
	bpy.ops.import_scene.fbx(filepath=fbx)
	meshes = [o for o in bpy.data.objects if o.type == "MESH"]
	for o in bpy.data.objects:
		o.select_set(o.type == "MESH")
	bpy.context.view_layer.objects.active = meshes[0]
	if len(meshes) > 1:
		bpy.ops.object.join()
	obj = bpy.context.view_layer.objects.active
	# 부모(빈 물체)를 떼고 크기·회전을 굳힌다
	mw = obj.matrix_world.copy()
	obj.parent = None
	obj.matrix_world = mw
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	for o in list(bpy.data.objects):
		if o != obj:
			bpy.data.objects.remove(o)
	# 원본마다 위 방향이 다르다 (대부분 -Y, 단풍나무는 +Z, 큰 풀은 +Y).
	# 밑바닥이 0 에 붙어 있는 축 가운데 가장 길게 뻗은 쪽을 위로 본다 → 블렌더의 위(+Z)로 세운다
	me = obj.data
	xs = [v.co for v in me.vertices]
	lo = Vector((min(c.x for c in xs), min(c.y for c in xs), min(c.z for c in xs)))
	hi = Vector((max(c.x for c in xs), max(c.y for c in xs), max(c.z for c in xs)))
	cands = []
	if hi.y < 0.3:
		cands.append((-lo.y, "-y"))
	if lo.y > -0.3:
		cands.append((hi.y, "+y"))
	if lo.z > -0.3:
		cands.append((hi.z, "+z"))
	up = max(cands)[1] if cands else "+z"
	for v in me.vertices:
		c = v.co.copy()
		if up == "-y":
			v.co = Vector((c.x, c.z, -c.y))
		elif up == "+y":
			v.co = Vector((c.x, -c.z, c.y))
	me.update()
	return obj




def to_base_origin(obj):
	me = obj.data
	xs = [v.co.x for v in me.vertices]
	ys = [v.co.y for v in me.vertices]
	zs = [v.co.z for v in me.vertices]
	off = Vector(((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, min(zs)))
	for v in me.vertices:
		v.co -= off


def unify_materials(obj, want_snow: bool):
	me = obj.data
	names = []
	for m in me.materials:
		names.append(kind_of(m.name if m else ""))
	# 같은 종류는 하나로
	kinds = []
	for k in names:
		if k not in kinds:
			kinds.append(k)
	if want_snow:
		kinds.append("snow")
	new_mats = []
	for k in kinds:
		m = bpy.data.materials.get(k) or bpy.data.materials.new(k)
		new_mats.append(m)
	remap = [kinds.index(k) for k in names]
	idx = [remap[p.material_index] if p.material_index < len(remap) else 0 for p in me.polygons]
	me.materials.clear()   # (재질 칸을 비우면 면 번호도 0 이 된다 → 아래서 다시 넣는다)
	for m in new_mats:
		me.materials.append(m)
	for p, i in zip(me.polygons, idx):
		p.material_index = i
	if want_snow:
		snow_i = kinds.index("snow")
		leaf_i = kinds.index("leaves") if "leaves" in kinds else -1
		for p in me.polygons:
			if p.material_index == leaf_i and p.normal.z > 0.8:
				p.material_index = snow_i
	return kinds


def bake_shade(obj, kinds):
	"""꼭짓점 색에 그늘을 굽는다 (게임 재질이 색에 곱한다)."""
	me = obj.data
	zs = [v.co.z for v in me.vertices]
	z0, z1 = min(zs), max(zs)
	h = max(z1 - z0, 1e-3)
	# 잎 덩어리의 가운데 (잎이 있는 꼭짓점의 평균)
	leaf_i = kinds.index("leaves") if "leaves" in kinds else -1
	lv = set()
	for p in me.polygons:
		if p.material_index == leaf_i:
			lv.update(p.vertices)
	if lv:
		c = sum((me.vertices[i].co for i in lv), Vector()) / len(lv)
		lr = max(max((me.vertices[i].co - c).length for i in lv), 1e-3)
		lz0 = min(me.vertices[i].co.z for i in lv)
		lz1 = max(me.vertices[i].co.z for i in lv)
	attr = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
	for p in me.polygons:
		k = kinds[p.material_index]
		for li in p.loop_indices:
			v = me.vertices[me.loops[li].vertex_index]
			t = (v.co.z - z0) / h
			if k in ("leaves", "snow", "flowers") and lv:
				out = (v.co - c).length / lr                      # 바깥일수록 밝게
				up = (v.co.z - lz0) / max(lz1 - lz0, 1e-3)         # 위일수록 밝게
				s = 0.52 + 0.30 * min(out, 1.0) + 0.22 * up
				if k == "snow":
					s = 0.86 + 0.14 * up
			elif k == "bark":
				s = 0.55 + 0.45 * min(t * 2.5, 1.0)
			elif k == "rock":
				s = 0.62 + 0.28 * t + 0.12 * max(p.normal.z, 0.0)
			else:  # grass
				s = 0.55 + 0.45 * t
			s = max(0.0, min(s, 1.0))
			attr.data[li].color = (s, s, s, 1.0)
	me.color_attributes.active_color = attr


def export(obj, path: str):
	for o in bpy.data.objects:
		o.select_set(o == obj)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
			export_image_format="NONE", export_materials="EXPORT",
			export_vertex_color="ACTIVE", export_normals=True, export_texcoords=True,
			export_yup=True, export_apply=True)


def make_texture(src: str, dst: str, gray: bool):
	img = bpy.data.images.load(src)
	img.scale(TEX_SIZE, TEX_SIZE)
	if gray:
		px = list(img.pixels)
		for i in range(0, len(px), 4):
			l = 0.2126 * px[i] + 0.7152 * px[i + 1] + 0.0722 * px[i + 2]
			l = min(1.0, l * 1.6)   # 흑백을 밝게 (색을 곱해 입힌다)
			px[i] = px[i + 1] = px[i + 2] = l
		img.pixels[:] = px
	img.filepath_raw = dst
	img.file_format = "PNG"
	img.save()


def main():
	args = sys.argv[sys.argv.index("--") + 1:]
	src, root = args[0], args[1]
	out = os.path.join(root, "assets", "nature")
	os.makedirs(out, exist_ok=True)
	for name, (fbx, snow) in MODELS.items():
		variants = [(name, False)] + ([(name + "_snow", True)] if snow else [])
		for vname, want_snow in variants:
			clean_scene()
			obj = load(os.path.join(src, "FBX", fbx + ".fbx"))
			to_base_origin(obj)
			kinds = unify_materials(obj, want_snow)
			bake_shade(obj, kinds)
			export(obj, os.path.join(out, vname + ".glb"))
			print("MODEL", vname, kinds, len(obj.data.polygons))
	for name, (tex, gray) in TEXTURES.items():
		make_texture(os.path.join(src, "Textures", tex + ".png"), os.path.join(out, name + ".png"), gray)
		print("TEX", name)


main()
