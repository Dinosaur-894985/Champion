"""무기 모델 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

디자인: 누가 봐도 그 무기인 기본 윤곽은 지키고, 모든 무기에 같은 '결속 프레임'을 넣는다.
- 결속 프레임 = 짙은 쇠로 된 육각 고리, 안쪽에 포인트 색으로 빛나는 줄 (게임 이름 Bound 의 '묶음')
- 검: 날이 육각 프레임 코등이를 꿰뚫고, 폼멜도 작은 프레임에 보석
- 대검: 날 밑동에 '창' 모양 프레임 테두리와 빛나는 심
- 망치: 머리 가운데가 뚫린 육각 프레임, 그 안에 빛나는 심. 한쪽은 육각 때리는 면, 반대쪽은 뿔
- 창: 창날 목에 프레임 고리와 프레임 날개
- 봉: 양 끝 육각 쇠 마개에 프레임 띠
- 마법 지팡이: 수정 둘레에 엇갈린 프레임 두 개 (자이로)
- 활: 손잡이 앞 프레임 창, 사슬낫: 날 뿌리 프레임, 권총: 육각 탄창과 프레임 방아쇠울, 수리검: 가운데 프레임

좌표: 게임 좌표(Y 위, 손잡이 0, 앞 -Z)로 그리고 블렌더 좌표로 바꿔 넣는다. glb 로 내보내면 다시 게임 좌표가 된다.
재질 이름(steel, edge, fuller, dark, brass, leather, wood, wood_dark, accent, gem, crystal, limb, horn)은
게임(scripts/combat/weapons.gd)이 같은 이름의 재질로 바꿔 칠한다 (캐릭터 포인트 색, 공격 때 달아오름 유지).

실행 (pip install bpy):
    python tools/blender/make_weapons.py -- <저장소 루트>
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

TAU = math.tau


def G(p):
    """게임 좌표 → 블렌더 좌표"""
    return Vector((p[0], -p[2], p[1]))


def V(x, y, z):
    return Vector((x, y, z))


class Builder:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []
        self.xf = Matrix.Identity(4)

    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def v(self, p):
        return self.bm.verts.new(G(self.xf @ Vector(p)))

    def face(self, vs, m):
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return
        f.material_index = self.mi(m)
        f.smooth = True

    # 고리(단면)들을 이어 붙인다. rings: [[점...], ...] 같은 개수, 또는 점 하나(뾰족 끝)
    def loft(self, rings, mats, closed=True, caps=True, cap_mat=None, path_closed=False):
        vs = []
        for r in rings:
            vs.append([self.v(p) for p in r])
        nr = len(rings)
        for i in range(nr if path_closed else nr - 1):
            A = vs[i]
            B = vs[(i + 1) % nr]
            n = max(len(A), len(B))
            segs = n if closed else n - 1
            for j in range(segs):
                m = mats[j % len(mats)] if isinstance(mats, list) else mats
                if len(A) == 1:
                    self.face([A[0], B[j], B[(j + 1) % n]], m)
                elif len(B) == 1:
                    self.face([A[j], A[(j + 1) % n], B[0]], m)
                else:
                    self.face([A[j], A[(j + 1) % n], B[(j + 1) % n], B[j]], m)
        if caps and not path_closed:
            cm = cap_mat or (mats[0] if isinstance(mats, list) else mats)
            if len(vs[0]) > 2:
                self.face(list(reversed(vs[0])), cm)
            if len(vs[-1]) > 2:
                self.face(vs[-1], cm)

    # Y 축 원기둥 (r0 아래, r1 위). x,z: 중심
    def cyl(self, y0, y1, r0, r1, m, seg=12, x=0.0, z=0.0, rot=0.0, cap_mat=None):
        def ring(y, r):
            if r <= 0.0:
                return [V(x, y, z)]
            return [V(x + math.cos(TAU * k / seg + rot) * r, y, z + math.sin(TAU * k / seg + rot) * r) for k in range(seg)]
        self.loft([ring(y0, r0), ring(y1, r1)], m, cap_mat=cap_mat)

    # 여러 단 원기둥 (단면 반지름 목록): prof = [(y, r), ...]
    def lathe(self, prof, m, seg=12, x=0.0, z=0.0, rot=0.0):
        rings = []
        for y, r in prof:
            if r <= 0.0:
                rings.append([V(x, y, z)])
            else:
                rings.append([V(x + math.cos(TAU * k / seg + rot) * r, y, z + math.sin(TAU * k / seg + rot) * r) for k in range(seg)])
        self.loft(rings, m)

    # 경로를 따라가는 관 (사슬·덩굴·감개). r: 반지름 (숫자 또는 목록)
    def tube(self, path, r, m, seg=6, caps=True):
        rings = []
        n = len(path)
        prev_u = None
        for i in range(n):
            p = Vector(path[i])
            t = (Vector(path[min(i + 1, n - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
            if prev_u is None:
                ref = V(0, 1, 0) if abs(t.y) < 0.9 else V(1, 0, 0)
                u = t.cross(ref).normalized()
            else:
                u = (prev_u - t * prev_u.dot(t)).normalized()
            prev_u = u
            w = t.cross(u)
            rr = r[i] if isinstance(r, list) else r
            rings.append([p + (u * math.cos(TAU * k / seg) + w * math.sin(TAU * k / seg)) * rr for k in range(seg)])
        self.loft(rings, m, caps=caps)

    def box(self, c, size, m, rot=(0, 0, 0)):
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        R = (Matrix.Rotation(math.radians(rot[2]), 4, 'Z') @ Matrix.Rotation(math.radians(rot[1]), 4, 'Y')
             @ Matrix.Rotation(math.radians(rot[0]), 4, 'X'))
        def P(x, y, z):
            return Vector(c) + (R @ V(x, y, z).to_4d()).to_3d()
        bot = [P(-hx, -hy, -hz), P(hx, -hy, -hz), P(hx, -hy, hz), P(-hx, -hy, hz)]
        top = [P(-hx, hy, -hz), P(hx, hy, -hz), P(hx, hy, hz), P(-hx, hy, hz)]
        self.loft([bot, top], m)

    # 결속 프레임: 다각 고리 (단면은 네모). c: 가운데, axis: 고리 면의 법선 ('x','y','z' 또는 벡터)
    # R: 반지름(가운데 선), w: 고리 폭, d: 두께, inner: 안쪽 빛 줄 재질 (없으면 안 그림)
    def frame(self, c, axis, R, w, d, m="dark", inner="gem", sides=6, rot=0.0, stretch=(1.0, 1.0)):
        c = Vector(c)
        n = {'x': V(1, 0, 0), 'y': V(0, 1, 0), 'z': V(0, 0, 1)}[axis] if isinstance(axis, str) else Vector(axis).normalized()
        a = V(0, 1, 0) if abs(n.y) < 0.9 else V(1, 0, 0)
        e1 = (a - n * a.dot(n)).normalized()
        e2 = n.cross(e1)
        half = math.pi / sides
        k = 1.0 / math.cos(half)
        rings = []
        for i in range(sides):
            ang = TAU * i / sides + rot
            dirv = (e1 * math.cos(ang) * stretch[0] + e2 * math.sin(ang) * stretch[1])
            out = dirv.normalized()
            base = c + dirv * R
            sec = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
            rings.append([base + out * (s[0] * k) + n * s[1] for s in sec])
        self.loft(rings, m, path_closed=True)
        if inner:
            # 안쪽 빛 줄: 구멍 안쪽 면 + 앞뒤 면 가운데 선 (조금 튀어나와 어느 쪽에서도 보인다)
            for kind in ("hole", "front", "back"):
                rings2 = []
                for i in range(sides):
                    ang = TAU * i / sides + rot
                    dirv = (e1 * math.cos(ang) * stretch[0] + e2 * math.sin(ang) * stretch[1])
                    out = dirv.normalized()
                    if kind == "hole":
                        base = c + dirv * (R - w * 0.5)
                        sec = [(-0.0012, -d * 0.3), (0.0004, -d * 0.3), (0.0004, d * 0.3), (-0.0012, d * 0.3)]
                    else:
                        sg = 1.0 if kind == "front" else -1.0
                        base = c + dirv * R + n * sg * (d / 2)
                        sec = [(-w * 0.17, -0.0006), (w * 0.17, -0.0006), (w * 0.17, 0.0008), (-w * 0.17, 0.0008)]
                        sec = [(a, b * sg) for a, b in sec]
                    rings2.append([base + out * (q[0] * k) + n * q[1] for q in sec])
                self.loft(rings2, inner, path_closed=True)

    # 납작한 날: prof = [(y, 가운데 x, 반폭, 두께)], 단면은 가운데가 도톰한 육각 (양날). edge 비율만큼 날
    def blade(self, prof, body="steel", edge_m="edge", edge=0.3, single=False):
        rings = []
        for y, xc, hw, t in prof:
            if hw <= 0.0005:
                rings.append([V(xc, y, 0.0)])
                continue
            e = hw * edge
            if single:   # 한쪽 날 (+X 가 날)
                rings.append([V(xc - hw, y, -t / 2), V(xc + hw - e, y, -t / 2), V(xc + hw, y, 0), V(xc + hw - e, y, t / 2), V(xc - hw, y, t / 2), V(xc - hw - t * 0.1, y, 0)])
            else:
                rings.append([V(xc - hw, y, 0), V(xc - hw + e, y, -t / 2), V(xc + hw - e, y, -t / 2), V(xc + hw, y, 0), V(xc + hw - e, y, t / 2), V(xc - hw + e, y, t / 2)])
        if single:
            mats = [body, edge_m, edge_m, body, body, body]
        else:
            mats = [edge_m, body, edge_m, edge_m, body, edge_m]
        self.loft(rings, mats, cap_mat=body)

    # 가운데 홈 (날 앞뒤 면에 얇은 띠)
    def fuller(self, y0, y1, hw, t, m="fuller", xc=0.0):
        for s in (-1, 1):
            z = s * (t / 2 + 0.0006)
            self.box((xc, (y0 + y1) / 2, z), (hw * 2, y1 - y0, 0.0012), m)

    # 감개: 손잡이를 감아 오르는 띠
    def wrap(self, y0, y1, r, m, turns=5, band=0.005, seg=6, phase=0.0, x=0.0, z=0.0):
        n = int(turns * 16)
        path = [V(x + math.cos(TAU * turns * i / n + phase) * r, y0 + (y1 - y0) * i / n, z + math.sin(TAU * turns * i / n + phase) * r) for i in range(n + 1)]
        self.tube(path, band, m, seg=seg)

    def gem(self, c, r, m="gem", stretch=1.0, axis='z'):
        # 육각 쌍뿔 보석
        c = Vector(c)
        n = {'x': V(1, 0, 0), 'y': V(0, 1, 0), 'z': V(0, 0, 1)}[axis]
        a = V(0, 1, 0) if abs(n.y) < 0.9 else V(1, 0, 0)
        e1 = (a - n * a.dot(n)).normalized()
        e2 = n.cross(e1)
        ring = [c + (e1 * math.cos(TAU * k / 6) + e2 * math.sin(TAU * k / 6)) * r for k in range(6)]
        self.loft([[c - n * r * stretch], ring, [c + n * r * stretch]], m)

    def finish(self, out_dir):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # 날카로운 모서리를 아주 조금 깎아 빛이 맺히게 (모서리 깎기)
        sharp = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0.0) > math.radians(40)]
        if sharp:
            bmesh.ops.bevel(bm, geom=sharp, offset=0.0009, segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for mname in self.mats:
            mat = bpy.data.materials.get(mname) or bpy.data.materials.new(mname)
            me.materials.append(mat)
        me.set_sharp_from_angle(angle=math.radians(34))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action='DESELECT')
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        path = os.path.join(out_dir, self.name + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                                  export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                                  export_texcoords=False, export_animations=False)
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        print("wrote", self.name, "tris", tris)
        bpy.data.objects.remove(ob)


# ---------------------------------------------------------------- 무기들

def sword(b):
    # 손잡이: 가죽 + 포인트 색 감개
    b.lathe([(-0.105, 0.022), (-0.1, 0.024), (0.1, 0.021), (0.105, 0.019)], "leather", seg=10)
    b.wrap(-0.095, 0.095, 0.0235, "accent", turns=5, band=0.0042)
    # 폼멜: 작은 결속 프레임 + 보석
    b.lathe([(-0.112, 0.018), (-0.104, 0.024)], "dark", seg=10)
    b.frame((0, -0.14, 0), 'z', 0.026, 0.011, 0.022, "dark", "gem")
    b.gem((0, -0.14, 0), 0.014, "gem")
    # 코등이: 날이 꿰뚫는 가로 육각 프레임 + 양옆 쇠뿔 (끝이 위로 휜다)
    b.lathe([(0.102, 0.022), (0.108, 0.03)], "dark", seg=10)
    b.frame((0, 0.128, 0), 'y', 0.045, 0.016, 0.026, "dark", "gem", rot=math.pi / 6)
    for s in (-1, 1):
        b.tube([V(s * 0.055, 0.128, 0), V(s * 0.09, 0.126, 0), V(s * 0.12, 0.136, 0), V(s * 0.138, 0.158, 0)],
               [0.011, 0.0095, 0.008, 0.006], "brass", seg=6)
        b.gem((s * 0.14, 0.162, 0), 0.007, "brass", axis='y')
    # 날
    b.blade([(0.135, 0, 0.031, 0.016), (0.2, 0, 0.032, 0.016), (0.7, 0, 0.029, 0.014), (0.86, 0, 0.024, 0.012), (0.985, 0, 0.0, 0.004)], edge=0.32)
    b.fuller(0.16, 0.72, 0.006, 0.014)


def greatsword(b):
    b.lathe([(-0.33, 0.028), (-0.3, 0.03), (0.12, 0.026), (0.13, 0.024)], "leather", seg=10)
    b.wrap(-0.29, 0.11, 0.0285, "dark", turns=8, band=0.0045)
    for y in (-0.2, 0.0):
        b.lathe([(y - 0.012, 0.032), (y + 0.012, 0.032)], "accent", seg=10)
    # 폼멜: 세로 결속 프레임 + 보석
    b.lathe([(-0.345, 0.024), (-0.33, 0.035)], "dark", seg=10)
    b.frame((0, -0.39, 0), 'z', 0.036, 0.014, 0.03, "dark", "gem")
    b.gem((0, -0.39, 0), 0.019, "gem")
    # 코등이: 넓은 가로대, 양끝이 아래로 꺾인다 + 가운데 큰 프레임
    for s in (-1, 1):
        b.box((s * 0.12, 0.15, 0), (0.15, 0.045, 0.06), "dark")
        b.box((s * 0.205, 0.128, 0), (0.05, 0.075, 0.05), "dark", rot=(0, 0, s * -28))
        b.gem((s * 0.215, 0.09, 0), 0.016, "steel", axis='y', stretch=1.8)
    b.frame((0, 0.16, 0), 'y', 0.08, 0.02, 0.04, "dark", "gem", rot=math.pi / 6, stretch=(1.0, 0.55))
    b.box((0, 0.2, 0), (0.1, 0.06, 0.034), "dark")
    # 날: 넓고 길다
    b.blade([(0.17, 0, 0.066, 0.024), (0.3, 0, 0.066, 0.024), (0.95, 0, 0.058, 0.02), (1.08, 0, 0.044, 0.016), (1.205, 0, 0.0, 0.005)], edge=0.26)
    # 날 밑동의 프레임 창: 앞뒤 면에 테두리 + 빛나는 심
    for s in (-1, 1):
        z = s * 0.0125
        for x in (-0.042, 0.042):
            b.box((x, 0.42, z), (0.012, 0.32, 0.006), "dark")
        for y in (0.26, 0.58):
            b.box((0, y, z), (0.096, 0.012, 0.006), "dark")
        b.box((0, 0.42, z), (0.016, 0.28, 0.004), "gem")
    b.fuller(0.62, 0.98, 0.009, 0.022)


def daggers(b):
    b.lathe([(-0.075, 0.02), (-0.07, 0.022), (0.065, 0.019), (0.07, 0.018)], "leather", seg=10)
    b.wrap(-0.065, 0.06, 0.0215, "accent", turns=3, band=0.0038)
    b.frame((0, -0.09, 0), 'z', 0.02, 0.009, 0.018, "dark", "gem")
    b.gem((0, -0.09, 0), 0.01, "gem")
    # 손가락 보호대: 코등이에서 폼멜까지 이어진 D 모양 프레임
    b.tube([V(0.03, 0.075, 0), V(0.058, 0.06, 0), V(0.064, 0.0, 0), V(0.056, -0.058, 0), V(0.024, -0.082, 0)],
           0.0065, "dark", seg=6)
    b.frame((0, 0.08, 0), 'y', 0.03, 0.012, 0.02, "dark", "gem", rot=math.pi / 6)
    b.box((-0.045, 0.08, 0), (0.04, 0.016, 0.018), "dark", rot=(0, 0, 12))
    # 날: 한쪽 날, 앞으로 살짝 휜다
    b.blade([(0.085, 0.0, 0.026, 0.012), (0.2, 0.004, 0.026, 0.012), (0.36, 0.016, 0.02, 0.01), (0.47, 0.03, 0.01, 0.007), (0.53, 0.042, 0.0, 0.003)], edge=0.45, single=True)
    b.fuller(0.1, 0.33, 0.004, 0.011, xc=-0.008)


def spear(b):
    b.lathe([(-0.6, 0.023), (1.12, 0.022)], "wood", seg=10)
    b.lathe([(-0.7, 0.0), (-0.66, 0.02), (-0.6, 0.028), (-0.585, 0.028)], "dark", seg=8)
    for y0, y1 in ((-0.08, 0.08), (-0.51, -0.39)):
        b.lathe([(y0, 0.026), (y1, 0.026)], "leather", seg=10)
        b.wrap(y0, y1, 0.026, "dark", turns=3, band=0.0035)
    for y in (-0.3, 0.35, 0.7):
        b.lathe([(y - 0.012, 0.027), (y + 0.012, 0.027)], "dark", seg=8)
    # 술 (포인트 색)
    b.lathe([(1.07, 0.03), (1.1, 0.038), (1.12, 0.03)], "accent", seg=10)
    for i in range(8):
        a = TAU * i / 8
        b.tube([V(math.cos(a) * 0.03, 1.08, math.sin(a) * 0.03), V(math.cos(a) * 0.045, 1.0, math.sin(a) * 0.045), V(math.cos(a) * 0.05, 0.93, math.sin(a) * 0.05)],
               [0.008, 0.006, 0.003], "accent", seg=5)
    # 창날 목: 결속 프레임 고리 + 양옆 프레임 날개
    b.lathe([(1.11, 0.03), (1.2, 0.024), (1.22, 0.018)], "dark", seg=8)
    b.frame((0, 1.16, 0), 'y', 0.042, 0.014, 0.03, "dark", "gem", rot=math.pi / 6)
    for s in (-1, 1):
        b.frame((s * 0.07, 1.19, 0), 'z', 0.026, 0.01, 0.014, "dark", "gem", rot=math.pi / 2)
    # 잎 모양 창날과 가운데 등줄
    b.blade([(1.2, 0, 0.016, 0.02), (1.27, 0, 0.042, 0.017), (1.38, 0, 0.04, 0.015), (1.5, 0, 0.022, 0.012), (1.63, 0, 0.0, 0.004)], edge=0.4)
    for s in (-1, 1):
        b.tube([V(0, 1.22, s * 0.009), V(0, 1.4, s * 0.0085), V(0, 1.58, s * 0.003)], [0.004, 0.0035, 0.0015], "edge", seg=4)


def staff(b):
    b.lathe([(-0.88, 0.026), (0.9, 0.026)], "wood", seg=10)
    for y in (-0.62, -0.3, 0.42, 0.72):
        b.lathe([(y - 0.025, 0.0275), (y + 0.025, 0.0275)], "wood_dark", seg=10)
    for y0, y1 in ((-0.1, 0.1), (-0.58, -0.42)):
        b.lathe([(y0, 0.029), (y1, 0.029)], "accent", seg=10)
        b.wrap(y0, y1, 0.029, "leather", turns=4, band=0.0035)
    # 양 끝: 육각 쇠 마개 + 결속 프레임 띠 (위쪽이 때리는 쪽)
    for s, y in ((1, 0.88), (-1, -0.78)):
        b.lathe([(y, 0.03), (y + s * 0.02, 0.036), (y + s * 0.15, 0.036), (y + s * 0.175, 0.022), (y + s * 0.185, 0.0)], "steel", seg=6, rot=math.pi / 6)
        b.frame((0, y + s * 0.03, 0), 'y', 0.04, 0.012, 0.022, "dark", "gem")
        b.frame((0, y + s * 0.13, 0), 'y', 0.04, 0.012, 0.016, "dark", None)


def hammer(b):
    b.lathe([(-0.45, 0.028), (0.84, 0.025)], "wood_dark", seg=10)
    for y0, y1 in ((-0.1, 0.1), (-0.4, -0.24)):
        b.lathe([(y0, 0.031), (y1, 0.031)], "leather", seg=10)
        b.wrap(y0, y1, 0.031, "dark", turns=4, band=0.004)
    for y in (-0.12, 0.3, 0.55):
        b.lathe([(y - 0.012, 0.032), (y + 0.012, 0.032)], "dark", seg=8)
    b.lathe([(-0.5, 0.0), (-0.49, 0.03), (-0.43, 0.045), (-0.42, 0.03)], "brass", seg=8)
    b.gem((0, -0.51, 0), 0.016, "gem", axis='y', stretch=1.4)
    hy = 0.86
    # 머리 가운데: 뚫린 결속 프레임 (앞에서 보면 육각 창), 그 안에 빛나는 심
    b.frame((0, hy, 0), 'z', 0.1, 0.05, 0.2, "steel", None)
    b.frame((0, hy, 0), 'z', 0.1, 0.012, 0.21, "dark", None)
    b.frame((0, hy, 0), 'z', 0.072, 0.008, 0.16, "gem", None)
    b.gem((0, hy, 0), 0.05, "gem", axis='z', stretch=1.5)
    b.lathe([(0.78, 0.03), (hy - 0.125, 0.04)], "dark", seg=8)
    # 때리는 면 (+X): 육각 기둥, 끝에 밝은 면과 짙은 테
    def hex_x(x0, x1, r0, r1, m):
        b.xf = Matrix.Translation(V(0, hy, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'Z')
        b.lathe([(x0, r0), (x1, r1)], m, seg=6, rot=math.pi / 6)
        b.xf = Matrix.Identity(4)
    hex_x(0.12, 0.17, 0.11, 0.135, "steel")
    hex_x(0.17, 0.27, 0.135, 0.14, "steel")
    hex_x(0.27, 0.285, 0.145, 0.145, "dark")
    hex_x(0.285, 0.3, 0.13, 0.12, "edge")
    # 반대쪽 뿔 (-X)
    hex_x(-0.12, -0.17, 0.09, 0.085, "dark")
    b.xf = Matrix.Translation(V(0, hy, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'Z')
    b.lathe([(-0.17, 0.08), (-0.25, 0.05), (-0.36, 0.0)], "steel", seg=6, rot=math.pi / 6)
    b.xf = Matrix.Identity(4)
    # 머리 위 꼭지
    b.lathe([(hy + 0.13, 0.035), (hy + 0.17, 0.024), (hy + 0.2, 0.0)], "brass", seg=6)


def kusarigama(b):
    b.lathe([(-0.11, 0.023), (0.26, 0.02)], "wood", seg=10)
    for y in (-0.04, 0.04, 0.12):
        b.lathe([(y - 0.011, 0.025), (y + 0.011, 0.025)], "accent", seg=10)
    b.lathe([(-0.13, 0.016), (-0.115, 0.026), (-0.1, 0.022)], "brass", seg=8)
    # 날 뿌리: 결속 프레임 (앞에서 보이는 육각) + 보석
    b.lathe([(0.24, 0.024), (0.3, 0.026)], "dark", seg=8)
    b.frame((0, 0.275, 0), 'z', 0.034, 0.012, 0.03, "dark", "gem")
    b.gem((0, 0.275, 0), 0.014, "gem")
    # 낫 날: 자루 끝에서 -X 로 뻗어 아래로 휜다. 위(바깥)는 두꺼운 등, 아래(안)는 날
    pts = [V(-0.02, 0.285, 0), V(-0.08, 0.295, 0), V(-0.17, 0.288, 0), V(-0.25, 0.256, 0), V(-0.31, 0.2, 0), V(-0.335, 0.14, 0), V(-0.338, 0.115, 0)]
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        nin = V(-t.y, t.x, 0)   # 곡선 안쪽 (아래)
        if nin.y > 0:
            nin = -nin
        k = i / (len(pts) - 1)
        w = 0.055 * (1 - k) + 0.006 * k
        th = 0.013 * (1 - k) + 0.004 * k
        if i == len(pts) - 1:
            rings.append([p])
            continue
        rings.append([p - nin * w * 0.35 - V(0, 0, th / 2), p + nin * w * 0.3 - V(0, 0, th * 0.3), p + nin * w * 0.65,
                      p + nin * w * 0.3 + V(0, 0, th * 0.3), p - nin * w * 0.35 + V(0, 0, th / 2)])
    b.loft(rings, ["steel", "edge", "edge", "steel", "steel"], cap_mat="steel")


def bow(b):
    # 활대: 가운데가 앞(-Z)으로, 끝은 시위 쪽으로 돌아오다 살짝 젖혀진다 (게임의 시위 끝점과 같은 식)
    prof = []
    for i in range(15):
        t = i / 14
        z = -0.075 + 0.085 * t * t - (0.05 * (max(t - 0.72, 0.0) / 0.28) ** 2)
        prof.append((0.075 + t * 0.55, z, t))
    for s in (1, -1):
        rings = []
        for y, z, t in prof:
            hw = 0.019 * (1 - t) + 0.009 * t
            ht = 0.012 * (1 - t) + 0.007 * t
            yy = y * s
            rings.append([V(-hw, yy, z - ht), V(hw, yy, z - ht), V(hw, yy, z + ht), V(-hw, yy, z + ht)])
        b.loft(rings, "limb")
        # 끝 뿔 (시위 거는 곳)
        y, z, t = prof[-1]
        b.tube([V(0, (y - 0.06) * s, z + 0.002), V(0, y * s, z), V(0, (y + 0.025) * s, z - 0.012)], [0.011, 0.01, 0.004], "horn", seg=6)
        # 활대 가운데 띠
        b.box((0, 0.25 * s, -0.066), (0.044, 0.03, 0.03), "accent")
    # 손잡이와 손잡이 앞 결속 프레임 창 (활을 쥐면 앞에 보인다)
    b.lathe([(-0.09, 0.022), (-0.08, 0.024), (0.08, 0.024), (0.09, 0.022)], "leather", seg=10, z=-0.075)
    b.wrap(-0.075, 0.075, 0.024, "dark", turns=3, band=0.003, z=-0.075)
    b.xf = Matrix.Translation(V(0, 0, -0.075))
    b.frame((0, 0, -0.035), 'x', 0.05, 0.016, 0.02, "dark", "gem", rot=math.pi / 2, stretch=(2.2, 0.75))
    b.xf = Matrix.Identity(4)
    b.box((0, 0.1, -0.09), (0.03, 0.03, 0.05), "dark")
    b.box((0, -0.1, -0.09), (0.03, 0.03, 0.05), "dark")
    b.gem((0, 0.0, -0.118), 0.012, "gem")


def pistol(b):
    gy = 0.075
    # 손잡이 (앞으로 기운다), 포인트 색 판
    b.xf = Matrix.Translation(V(0, -0.005, 0.012)) @ Matrix.Rotation(math.radians(-14), 4, 'X')
    b.lathe([(-0.07, 0.0), (-0.068, 0.02), (0.05, 0.022)], "wood_dark", seg=8, rot=math.pi / 8)
    b.box((0, -0.01, 0), (0.044, 0.08, 0.026), "accent")
    b.box((0, -0.072, 0.004), (0.032, 0.012, 0.05), "dark")
    b.xf = Matrix.Identity(4)
    b.gem((0.022, -0.01, 0.012), 0.008, "gem", axis='x')
    # 몸통 (짙은 틀)
    b.box((0, gy - 0.006, 0.01), (0.04, 0.05, 0.1), "dark")
    b.box((0, gy + 0.02, 0.04), (0.03, 0.012, 0.05), "dark")
    # 육각 탄창 (회전 원통) + 결속 프레임 띠
    b.xf = Matrix.Translation(V(0, gy - 0.008, -0.03)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')
    b.lathe([(-0.034, 0.03), (-0.03, 0.035), (0.03, 0.035), (0.034, 0.03)], "steel", seg=6, rot=math.pi / 6)
    b.xf = Matrix.Identity(4)
    b.frame((0, gy - 0.008, -0.03), 'z', 0.035, 0.008, 0.012, "brass", "gem")
    # 총열 (팔각) + 위 가늠자 줄 + 황동 총구
    b.xf = Matrix.Translation(V(0, gy, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')
    b.lathe([(0.06, 0.017), (0.225, 0.015)], "steel", seg=8, rot=math.pi / 8)
    b.lathe([(0.215, 0.019), (0.235, 0.019), (0.238, 0.008)], "brass", seg=8, rot=math.pi / 8)
    b.xf = Matrix.Identity(4)
    b.box((0, gy + 0.017, -0.14), (0.01, 0.01, 0.17), "dark")
    b.box((0, gy + 0.026, -0.222), (0.006, 0.014, 0.01), "brass")
    # 공이치기 (뒤)
    b.box((0, gy + 0.022, 0.058), (0.012, 0.03, 0.02), "dark", rot=(-30, 0, 0))
    # 방아쇠울: 결속 프레임 모양
    b.frame((0, gy - 0.052, -0.018), 'x', 0.024, 0.006, 0.008, "dark", None, rot=0.0, stretch=(1.0, 1.25))
    b.box((0, gy - 0.045, -0.012), (0.006, 0.026, 0.008), "steel", rot=(18, 0, 0))


def magic(b):
    b.lathe([(-0.44, 0.02), (0.98, 0.026)], "wood", seg=10)
    b.lathe([(-0.09, 0.029), (0.09, 0.029)], "leather", seg=10)
    b.wrap(-0.085, 0.085, 0.029, "accent", turns=3, band=0.0035)
    for y in (0.42, 0.62, 0.82):
        b.lathe([(y - 0.009, 0.027), (y + 0.009, 0.027)], "brass", seg=10)
    b.lathe([(-0.52, 0.0), (-0.5, 0.012), (-0.44, 0.03)], "brass", seg=8)
    # 감아 오르는 덩굴
    for ph in (0.0, math.pi):
        b.wrap(0.1, 0.92, 0.028, "wood_dark", turns=2.2, band=0.0065, phase=ph)
    # 머리: 황동 받침 + 세 갈래 손 + 수정
    cy = 1.1
    b.lathe([(0.95, 0.026), (0.99, 0.042), (1.0, 0.036)], "brass", seg=8)
    for i in range(3):
        a = TAU * i / 3
        b.tube([V(math.cos(a) * 0.03, 0.99, math.sin(a) * 0.03), V(math.cos(a) * 0.07, 1.04, math.sin(a) * 0.07),
                V(math.cos(a) * 0.072, 1.12, math.sin(a) * 0.072), V(math.cos(a) * 0.045, 1.19, math.sin(a) * 0.045)],
               [0.01, 0.009, 0.007, 0.004], "brass", seg=6)
    b.lathe([(cy - 0.06, 0.0), (cy, 0.055), (cy + 0.02, 0.05), (cy + 0.13, 0.0)], "crystal", seg=6)
    # 수정 둘레 엇갈린 결속 프레임 두 개 (자이로)
    b.frame((0, cy, 0), V(0.25, 0.2, 1.0), 0.1, 0.012, 0.014, "brass", "gem")
    b.frame((0, cy, 0), V(1.0, 0.25, -0.2), 0.1, 0.012, 0.014, "brass", "gem")


def shuriken(b):
    # 네 갈래 별 (XY 면, 앞뒤가 ±Z). 손에 쥐는 높이 0.07, 45도 돌린 모양
    cy = 0.07
    ro = 0.125
    ri = 0.04
    pts = []
    for i in range(8):
        a = TAU * i / 8 + math.pi / 4
        r = ro if i % 2 == 0 else ri
        pts.append(V(math.cos(a) * r, cy + math.sin(a) * r, 0))
    c = V(0, cy, 0)
    for i in range(8):
        p0 = pts[i]
        p1 = pts[(i + 1) % 8]
        top = c + V(0, 0, 0.011)
        bot = c - V(0, 0, 0.011)
        # 가운데가 도톰하고 바깥이 날 (끝으로 갈수록 밝은 날)
        m0 = (p0 * 0.62 + c * 0.38)
        m1 = (p1 * 0.62 + c * 0.38)
        e = 0.006
        for z, sgn in ((e, 1), (-e, -1)):
            mz0 = m0 + V(0, 0, z)
            mz1 = m1 + V(0, 0, z)
            vs = [b.v(top if sgn > 0 else bot), b.v(mz0), b.v(mz1)]
            b.face(vs if sgn > 0 else list(reversed(vs)), "steel")
            vs = [b.v(mz0), b.v(p0), b.v(p1), b.v(mz1)]
            b.face(vs if sgn > 0 else list(reversed(vs)), "edge")
    # 가운데 결속 프레임 + 보석
    b.frame((0, cy, 0), 'z', 0.03, 0.012, 0.026, "dark", "gem", rot=math.pi / 4)
    b.gem((0, cy, 0), 0.012, "gem")
    # 쥐는 곳 감개
    b.lathe([(-0.03, 0.02), (0.03, 0.02)], "leather", seg=8)
    b.lathe([(0.012, 0.024), (0.028, 0.024)], "accent", seg=8)


WEAPONS = {"sword": sword, "greatsword": greatsword, "daggers": daggers, "spear": spear, "staff": staff, "hammer": hammer,
           "kusarigama": kusarigama, "bow": bow, "pistol": pistol, "magic": magic, "shuriken": shuriken}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else "."
    only = argv[1].split(",") if len(argv) > 1 else list(WEAPONS)
    out = os.path.join(root, "assets", "weapons")
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in only:
        b = Builder(name)
        WEAPONS[name](b)
        b.finish(out)


if __name__ == "__main__":
    main()
