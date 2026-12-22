"""무기 모델 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

디자인 (2026-12-15 Aicron 시안 12장을 참고해 다시 그림, 시안 그림은 게임에 넣지 않는다):
- 색 셋만 쓴다: 상아(ivory) 몸체 · 청동(brass 재질 이름, 게임에서 청동색) 결속 프레임 · 포인트 색 빛 줄(gem).
  빛 줄 하나만 주인공 색이고, 나머지는 차분한 바탕색 (원색 여러 개 쓰지 않기).
- 반복 모티프 = 육각 '결속 프레임': 청동 육각 테 안에 빛나는 보석. 모든 무기의 가운데(코등이·창 목·망치 머리…)에 있다.
- 결속 무늬가 칼날까지: 날·자루·활대 위로 빛 줄이 흐르고, 날 밑동에선 육각 테두리를 한 번 감싼다.
- 손잡이는 짙은 가죽 감개 + 청동 띠, 폼멜은 육각 고리.

좌표: 게임 좌표(Y 위, 손잡이 0, 앞 -Z)로 그리고 블렌더 좌표로 바꿔 넣는다. glb 로 내보내면 다시 게임 좌표가 된다.
재질 이름(steel, edge, fuller, dark, brass, leather, wood, wood_dark, ivory, accent, gem, crystal, limb, horn)은
게임(scripts/combat/weapons.gd)이 같은 이름의 재질로 바꿔 칠한다 (캐릭터 포인트 색, 공격 때 달아오름 유지).
무기 크기·손잡이·두 손 자리(GRIP2)·끝(tip)은 예전과 같다 (손 쥐기·관통 제한 그대로).

실행 (pip install bpy):
    python tools/blender/make_weapons.py -- <저장소 루트> [무기,무기...]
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


    # 경로를 따라가는 납작한 띠 (단면 w x h 네모). nrm: 띠가 붙는 면의 법선 (기본 +Z)
    def ribbon(self, path, w, h, m, nrm=(0, 0, 1), closed=False):
        n = Vector(nrm).normalized()
        pts = [Vector(p) for p in path]
        k = len(pts)
        rings = []
        for i in range(k):
            if closed:
                t = (pts[(i + 1) % k] - pts[(i - 1) % k]).normalized()
            else:
                t = (pts[min(i + 1, k - 1)] - pts[max(i - 1, 0)]).normalized()
            s = t.cross(n).normalized()
            p = pts[i]
            rings.append([p - s * w / 2 - n * h / 2, p + s * w / 2 - n * h / 2, p + s * w / 2 + n * h / 2, p - s * w / 2 + n * h / 2])
        self.loft(rings, m, path_closed=closed)

    # 축을 Y 로 보는 변환 (c 에 두고 Y 축을 axis 방향으로): lathe/cyl 을 다른 방향으로 쓸 때
    def at(self, c, axis='y', spin=0.0):
        a = {'x': V(1, 0, 0), 'y': V(0, 1, 0), 'z': V(0, 0, 1)}[axis] if isinstance(axis, str) else Vector(axis).normalized()
        q = V(0, 1, 0).rotation_difference(a)
        self.xf = Matrix.Translation(Vector(c)) @ q.to_matrix().to_4x4() @ Matrix.Rotation(spin, 4, 'Y')

    def reset(self):
        self.xf = Matrix.Identity(4)

    # 육각(또는 다각) 기둥: c 가운데, axis 방향 깊이 depth, 반지름 R
    def prism(self, c, axis, R, depth, m, sides=6, rot=0.0, R2=None):
        self.at(c, axis)
        self.lathe([(-depth / 2, R), (depth / 2, R if R2 is None else R2)], m, seg=sides, rot=rot)
        self.reset()

    # 결속 보석: 청동 테 + 납작한 육각 보석 (면 법선 axis 쪽으로 볼록)
    def badge(self, c, axis, R, depth=0.012, frame_m="brass", sides=6, rot=math.pi / 6):
        c = Vector(c)
        n = {'x': V(1, 0, 0), 'y': V(0, 1, 0), 'z': V(0, 0, 1)}[axis] if isinstance(axis, str) else Vector(axis).normalized()
        self.frame(c, n, R, R * 0.32, depth, frame_m, None, sides=sides, rot=rot)
        self.at(c, n)
        ri = R * 0.84
        self.lathe([(-depth * 0.35, ri), (depth * 0.25, ri), (depth * 0.7, ri * 0.55), (depth * 0.72, 0.0)], "gem", seg=sides, rot=rot + math.pi / 2)
        self.reset()

    # 날 앞뒤 면의 빛 줄: pts=[(x,y)], thick(y)=그 높이의 날 두께. 육각 테두리(hex=(x,y,반폭,반높이))도 같이
    def blade_inlay(self, pts, thick, w=0.0042, hexes=(), m="gem"):
        for s in (-1, 1):
            nrm = (0, 0, s)
            def P(x, y):
                return V(x, y, s * (thick(y) / 2 + 0.0002))
            if len(pts) > 1:
                self.ribbon([P(x, y) for x, y in pts], w, 0.0014, m, nrm=nrm)
            for hx, hy, a, h in hexes:
                ring = [(hx, hy + h), (hx + a, hy + h * 0.45), (hx + a, hy - h * 0.45), (hx, hy - h), (hx - a, hy - h * 0.45), (hx - a, hy + h * 0.45)]
                # 모서리를 지나는 점을 더 넣어 띠가 꺾여도 폭이 고르게
                path = []
                for i in range(6):
                    p0, p1 = ring[i], ring[(i + 1) % 6]
                    for k in range(3):
                        t = k / 3
                        path.append(P(p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t))
                self.ribbon(path, w, 0.0014, m, nrm=nrm, closed=True)

    # 자루를 따라 흐르는 빛 줄 (세로, 각도 ang 쪽 겉면)
    def shaft_line(self, y0, y1, r, ang, m="gem", w=0.005, x=0.0, z=0.0):
        d = V(math.cos(ang), 0, math.sin(ang))
        n = 8
        path = [V(x, y0 + (y1 - y0) * i / n, z) + d * (r + 0.0003) for i in range(n + 1)]
        self.ribbon(path, w, 0.0016, m, nrm=d)

    def finish(self, out_dir, bevel_mats=None):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # 날카로운 모서리를 아주 조금 깎아 빛이 맺히게 (모서리 깎기). bevel_mats: 이 재질 면끼리만 깎는다
        keep = None if bevel_mats is None else [self.mats.index(m) for m in bevel_mats if m in self.mats]
        sharp = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0.0) > math.radians(40)
                 and (keep is None or all(f.material_index in keep for f in e.link_faces))]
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

def _lerp_prof(prof, idx):
    """날 단면 표 [(y, xc, hw, t)] 에서 y 높이의 값(idx 번째) 보간"""
    def f(y):
        if y <= prof[0][0]:
            return prof[0][idx]
        for a, b in zip(prof, prof[1:]):
            if y <= b[0]:
                k = (y - a[0]) / max(b[0] - a[0], 1e-6)
                return a[idx] + (b[idx] - a[idx]) * k
        return prof[-1][idx]
    return f


def grip(b, y0, y1, r, bands=(), turns=5, m="leather", wrap_m="dark", x=0.0, z=0.0):
    """가죽 손잡이 + 감개 + 청동 띠"""
    b.lathe([(y0, r * 0.94), (y0 + 0.006, r), (y1 - 0.006, r), (y1, r * 0.94)], m, seg=10, x=x, z=z)
    b.wrap(y0 + 0.008, y1 - 0.008, r + 0.0008, wrap_m, turns=turns, band=0.0036, x=x, z=z)
    for y in bands:
        b.lathe([(y - 0.008, r + 0.003), (y - 0.005, r + 0.005), (y + 0.005, r + 0.005), (y + 0.008, r + 0.003)], "brass", seg=10, x=x, z=z)


def hex_ring(b, c, R, w, d, m="steel", axis='z'):
    """육각 고리 폼멜 (가운데가 뚫린 쇠 고리)"""
    b.frame(c, axis, R, w, d, m, None, rot=0.0)


def sword(b):
    # 손잡이와 육각 고리 폼멜 위에 상아 다이아 폼멜 (시안 1)
    grip(b, -0.1, 0.1, 0.021, bands=(-0.088, 0.088), turns=5)
    b.lathe([(-0.108, 0.02), (-0.1, 0.026), (-0.096, 0.024)], "brass", seg=10)
    b.at((0, -0.15, 0), 'y')
    b.lathe([(0.04, 0.0), (0.028, 0.02), (0.0, 0.027), (-0.03, 0.0)], "ivory", seg=4)
    b.reset()
    b.badge((0, -0.145, 0.0225), 'z', 0.011, 0.006)
    b.badge((0, -0.145, -0.0225), V(0, 0, -1), 0.011, 0.006)
    # 코등이: 가운데 상아 육각 덩이 + 결속 보석 (앞뒤), 끝이 날 쪽으로 휜 상아 날개, 청동 테두리
    b.prism((0, 0.126, 0), 'z', 0.05, 0.034, "ivory", rot=math.pi / 6)
    b.prism((0, 0.126, 0), 'z', 0.055, 0.022, "brass", rot=math.pi / 6)
    for s in (-1, 1):
        b.badge((0, 0.126, s * 0.017), V(0, 0, s), 0.03, 0.008)
        wing = [V(s * 0.04, 0.122, 0), V(s * 0.075, 0.118, 0), V(s * 0.11, 0.124, 0), V(s * 0.135, 0.145, 0), V(s * 0.145, 0.172, 0)]
        b.tube(wing, [0.018, 0.016, 0.0135, 0.01, 0.005], "ivory", seg=8)
        b.ribbon([p + V(0, -0.002, 0.0) for p in wing[:4]], 0.006, 0.033, "brass", nrm=(0, 1, 0))
        b.gem((s * 0.146, 0.176, 0), 0.0065, "brass", axis='y', stretch=1.6)
    # 날 밑동 청동 죔쇠 (시안 1 가까이 본 모양: 날을 물고 있는 갈매기 모양)
    b.prism((0, 0.158, 0), 'z', 0.04, 0.022, "brass", sides=6, rot=math.pi / 6, R2=None)
    # 날 + 가운데 홈 + 빛 줄 (결속 무늬가 날 끝까지)
    prof = [(0.135, 0, 0.031, 0.016), (0.2, 0, 0.032, 0.016), (0.7, 0, 0.029, 0.014), (0.86, 0, 0.024, 0.012), (0.985, 0, 0.0, 0.004)]
    b.blade(prof, edge=0.32)
    th = _lerp_prof(prof, 3)
    b.fuller(0.3, 0.78, 0.0065, 0.014)
    b.blade_inlay([(0, 0.27), (0, 0.84)], th, w=0.0036, hexes=[(0, 0.225, 0.016, 0.04)])


def greatsword(b):
    # 긴 두 손 손잡이 (청동 띠 셋), 청동 띠를 두른 쇠 육각 고리 폼멜 (시안 2)
    grip(b, -0.33, 0.12, 0.027, bands=(-0.31, -0.12, 0.1), turns=9)
    b.lathe([(-0.348, 0.022), (-0.335, 0.034), (-0.328, 0.03)], "brass", seg=10)
    hex_ring(b, (0, -0.39, 0), 0.034, 0.016, 0.026, "steel")
    b.frame((0, -0.39, 0), 'z', 0.034, 0.006, 0.03, "brass", None)
    # 코등이: 넓은 상아 가로대 (청동 테두리, 양끝 청동 촉) + 가운데 큰 결속 보석
    b.box((0, 0.15, 0), (0.33, 0.05, 0.05), "ivory")
    b.box((0, 0.15, 0), (0.34, 0.032, 0.056), "brass")
    for s in (-1, 1):
        b.box((s * 0.19, 0.15, 0), (0.05, 0.055, 0.05), "ivory", rot=(0, 0, s * 18))
        b.at((s * 0.225, 0.158, 0), V(s, 0.35, 0))
        b.lathe([(0.0, 0.022), (0.03, 0.018), (0.055, 0.0)], "brass", seg=6, rot=math.pi / 6)
        b.reset()
    b.prism((0, 0.155, 0), 'z', 0.072, 0.062, "ivory", rot=math.pi / 6)
    b.prism((0, 0.155, 0), 'z', 0.078, 0.04, "brass", rot=math.pi / 6)
    for s in (-1, 1):
        b.badge((0, 0.155, s * 0.031), V(0, 0, s), 0.046, 0.01)
    # 날 밑동: 청동 죔쇠가 날 양면을 문다
    b.prism((0, 0.215, 0), 'z', 0.07, 0.03, "brass", rot=math.pi / 6)
    # 넓은 날 + 홈 + 빛 줄 (밑동에서 육각 테두리, 홈을 따라 끝까지)
    prof = [(0.17, 0, 0.066, 0.024), (0.3, 0, 0.066, 0.024), (0.95, 0, 0.058, 0.02), (1.08, 0, 0.044, 0.016), (1.205, 0, 0.0, 0.005)]
    b.blade(prof, edge=0.26)
    th = _lerp_prof(prof, 3)
    b.fuller(0.38, 1.0, 0.012, 0.022)
    b.blade_inlay([(0, 0.355), (0, 1.06)], th, w=0.005, hexes=[(0, 0.29, 0.026, 0.06)])


def daggers(b):
    # 손잡이 + 쇠 육각 고리 폼멜 (시안 5)
    grip(b, -0.07, 0.065, 0.02, bands=(0.055,), turns=3)
    b.lathe([(-0.078, 0.016), (-0.07, 0.022), (-0.066, 0.02)], "brass", seg=10)
    hex_ring(b, (0, -0.1, 0), 0.024, 0.011, 0.02, "steel")
    # 청동 코등이 (날 쪽이 넓은 쐐기) + 작은 결속 보석
    b.box((0, 0.076, 0), (0.1, 0.022, 0.036), "brass")
    for s in (-1, 1):
        b.box((s * 0.048, 0.084, 0), (0.026, 0.03, 0.034), "brass", rot=(0, 0, s * -20))
        b.badge((0, 0.078, s * 0.018), V(0, 0, s), 0.013, 0.005)
    # 날: 한쪽 날, 끝이 등 쪽으로 휜다 (+X 가 날)
    prof = [(0.085, 0.0, 0.026, 0.012), (0.2, 0.004, 0.026, 0.012), (0.36, 0.016, 0.02, 0.01), (0.47, 0.03, 0.01, 0.007), (0.53, 0.042, 0.0, 0.003)]
    b.blade(prof, edge=0.45, single=True)
    th = _lerp_prof(prof, 3)
    xc = _lerp_prof(prof, 1)
    pts = [(xc(y) - 0.006, y) for y in (0.185, 0.25, 0.32, 0.39, 0.44)]
    b.blade_inlay(pts, th, w=0.003, hexes=[(-0.006, 0.135, 0.011, 0.036)])


def spear(b):
    # 상아 자루, 짙은 가죽 감개 둘 (청동 띠), 쇠 물미 (시안 3)
    b.lathe([(-0.6, 0.022), (1.12, 0.021)], "ivory", seg=10)
    for y0, y1 in ((-0.09, 0.09), (-0.52, -0.38), (0.62, 0.8)):
        grip(b, y0, y1, 0.0235, bands=(y0 + 0.004, y1 - 0.004), turns=3)
    b.lathe([(-0.72, 0.0), (-0.68, 0.016), (-0.62, 0.026), (-0.6, 0.026), (-0.59, 0.023)], "steel", seg=8)
    b.lathe([(-0.6, 0.027), (-0.585, 0.027)], "brass", seg=10)
    # 창 목: 청동 소켓 + 앞뒤 결속 보석 (마름모 판)
    b.lathe([(1.1, 0.024), (1.12, 0.03), (1.2, 0.026), (1.215, 0.016)], "brass", seg=8)
    b.at((0, 1.16, 0), 'z')
    b.lathe([(-0.026, 0.0), (-0.024, 0.036), (0.024, 0.036), (0.026, 0.0)], "brass", seg=4)
    b.reset()
    for s in (-1, 1):
        b.badge((0, 1.16, s * 0.025), V(0, 0, s), 0.017, 0.005)
    # 잎 모양 창날과 가운데 빛 줄
    prof = [(1.2, 0, 0.016, 0.02), (1.27, 0, 0.042, 0.017), (1.38, 0, 0.04, 0.015), (1.5, 0, 0.022, 0.012), (1.63, 0, 0.0, 0.004)]
    b.blade(prof, edge=0.4)
    th = _lerp_prof(prof, 3)
    b.blade_inlay([(0, 1.215), (0, 1.58)], th, w=0.0035)


def staff(b):
    # 상아 봉, 가죽 감개 둘, 결속 빛 줄이 봉을 따라 흐른다, 양 끝 청동 마개 + 보석 (시안 4)
    b.lathe([(-0.8, 0.026), (0.88, 0.026)], "ivory", seg=10)
    for y0, y1 in ((-0.12, 0.12), (-0.58, -0.4)):
        grip(b, y0, y1, 0.0275, bands=(y0 + 0.004, y1 - 0.004), turns=4)
    for y0, y1 in ((0.15, 0.68), (-0.37, -0.15), (-0.78, -0.6)):
        for a in (0.0, math.pi):
            b.shaft_line(y0, y1, 0.026, a + math.pi / 2, w=0.0045)
    for y in (0.15, 0.68, -0.15, -0.37, -0.6):
        b.lathe([(y - 0.006, 0.0285), (y + 0.006, 0.0285)], "brass", seg=10)
    for s, y in ((1, 0.88), (-1, -0.8)):
        b.lathe([(y - s * 0.012, 0.028), (y, 0.034), (y + s * 0.16, 0.034), (y + s * 0.175, 0.03), (y + s * 0.185, 0.0)], "brass", seg=6, rot=math.pi / 6)
        b.lathe([(y + s * 0.02, 0.0355), (y + s * 0.032, 0.0355)], "dark", seg=6, rot=math.pi / 6)
        for a in (0, 2, 4):
            ang = TAU * a / 6
            d = V(math.cos(ang), 0, math.sin(ang))
            b.badge(V(0, y + s * 0.095, 0) + d * 0.0335, d, 0.016, 0.005, sides=6)


def hammer(b):
    # 상아 자루, 아래쪽 가죽 감개(청동 띠), 쇠 마개 (시안 9)
    b.lathe([(-0.45, 0.026), (0.76, 0.025)], "ivory", seg=10)
    grip(b, -0.42, -0.2, 0.029, bands=(-0.4, -0.33, -0.27, -0.22), turns=6)
    grip(b, -0.09, 0.09, 0.028, bands=(-0.08, 0.08), turns=3)
    b.lathe([(-0.5, 0.0), (-0.495, 0.024), (-0.47, 0.032), (-0.44, 0.03)], "steel", seg=6, rot=math.pi / 6)
    b.lathe([(-0.45, 0.033), (-0.437, 0.033)], "brass", seg=10)
    b.shaft_line(0.12, 0.66, 0.025, math.pi / 2, w=0.0045)
    b.shaft_line(0.12, 0.66, 0.025, -math.pi / 2, w=0.0045)
    hy = 0.86
    # 머리: 청동 틀 상자 (모서리 깎음) 안에 쇠, 앞뒤(±Z) 큰 결속 보석
    b.lathe([(0.74, 0.03), (0.75, 0.036), (hy - 0.12, 0.04)], "brass", seg=8)
    b.box((0, hy, 0), (0.25, 0.25, 0.2), "brass")
    b.box((0, hy, 0), (0.18, 0.27, 0.16), "brass")
    for s in (-1, 1):
        b.box((0, hy, s * 0.1), (0.2, 0.2, 0.012), "steel")
        b.badge((0, hy, s * 0.107), V(0, 0, s), 0.058, 0.014)
        # 보석에서 모서리로 뻗는 빛 줄 (결속 무늬)
        for dx in (-1, 1):
            b.ribbon([V(dx * 0.07, hy + 0.0, s * 0.108), V(dx * 0.1, hy + 0.0, s * 0.108)], 0.006, 0.002, "gem", nrm=(0, 0, s))
    # 때리는 면 (+X): 넓은 네모 쇠 머리, 청동 테
    b.at((0.125, hy, 0), 'x')
    b.lathe([(0.0, 0.12), (0.03, 0.15), (0.12, 0.155), (0.135, 0.15), (0.15, 0.13)], "steel", seg=4, rot=math.pi / 4)
    b.lathe([(0.02, 0.153), (0.045, 0.158)], "brass", seg=4, rot=math.pi / 4)
    b.lathe([(0.15, 0.13), (0.172, 0.12), (0.175, 0.0)], "edge", seg=4, rot=math.pi / 4)
    b.reset()
    # 반대쪽 (-X): 청동 목 + 쇠 송곳
    b.at((-0.125, hy, 0), V(-1, 0, 0))
    b.lathe([(0.0, 0.085), (0.04, 0.07), (0.06, 0.066)], "brass", seg=6, rot=math.pi / 6)
    b.lathe([(0.06, 0.06), (0.14, 0.035), (0.23, 0.0)], "steel", seg=6, rot=math.pi / 6)
    b.reset()
    # 머리 위 청동 꼭지
    b.lathe([(hy + 0.125, 0.04), (hy + 0.15, 0.03), (hy + 0.17, 0.0)], "brass", seg=6)


def kusarigama(b):
    # 상아 자루 + 가죽 감개, 청동 물미 (시안 7)
    b.lathe([(-0.11, 0.022), (0.26, 0.02)], "ivory", seg=10)
    grip(b, -0.06, 0.12, 0.023, bands=(-0.052, 0.112), turns=3)
    b.lathe([(-0.13, 0.0), (-0.125, 0.018), (-0.115, 0.026), (-0.1, 0.023)], "brass", seg=8)
    # 날 뿌리: 청동 깃 + 결속 보석 (앞뒤)
    b.lathe([(0.235, 0.022), (0.245, 0.027), (0.305, 0.027), (0.31, 0.022)], "brass", seg=6, rot=math.pi / 6)
    for s in (-1, 1):
        b.badge((0, 0.275, s * 0.025), V(0, 0, s), 0.016, 0.005)
    # 낫 날: 자루 끝에서 -X 로 뻗어 아래로 휜다. 위(바깥)는 두꺼운 등, 아래(안)는 날
    pts = [V(-0.02, 0.285, 0), V(-0.08, 0.295, 0), V(-0.17, 0.288, 0), V(-0.25, 0.256, 0), V(-0.31, 0.2, 0), V(-0.335, 0.14, 0), V(-0.338, 0.115, 0)]
    rings = []
    line = []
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
        if 0 < i < len(pts) - 2:
            line.append((p + nin * w * 0.18, th))
    b.loft(rings, ["steel", "edge", "edge", "steel", "steel"], cap_mat="steel")
    # 날 안쪽을 따라 빛 줄
    for s in (-1, 1):
        b.ribbon([q + V(0, 0, s * (th * 0.43 + 0.0004)) for q, th in line], 0.0035, 0.0014, "gem", nrm=(0, 0, s))


def bow(b):
    # 활대: 상아 (limb), 가운데가 앞(-Z)으로, 끝은 시위 쪽으로 돌아오다 살짝 젖혀진다 (게임의 시위 끝점과 같은 식) (시안 8)
    prof = []
    for i in range(15):
        t = i / 14
        z = -0.075 + 0.085 * t * t - (0.05 * (max(t - 0.72, 0.0) / 0.28) ** 2)
        prof.append((0.075 + t * 0.55, z, t))
    for s in (1, -1):
        rings = []
        line = []
        for y, z, t in prof:
            hw = 0.019 * (1 - t) + 0.009 * t
            ht = 0.012 * (1 - t) + 0.007 * t
            yy = y * s
            rings.append([V(-hw, yy, z - ht), V(hw, yy, z - ht), V(hw, yy, z + ht), V(-hw, yy, z + ht)])
            if 0.12 < t < 0.8:
                line.append((V(0, yy, z), hw))
        b.loft(rings, "limb")
        # 활대 바깥 두 옆면을 따라 빛 줄
        for sx in (-1, 1):
            b.ribbon([p + V(sx * (hw + 0.0004), 0, 0) for p, hw in line], 0.004, 0.0014, "gem", nrm=(sx, 0, 0))
        # 끝: 청동 고리 촉 (시위 거는 곳)
        y, z, t = prof[-1]
        b.tube([V(0, (y - 0.07) * s, z + 0.003), V(0, y * s, z), V(0, (y + 0.025) * s, z - 0.012)], [0.012, 0.0105, 0.004], "brass", seg=6)
        # 손잡이 위아래 청동 결속 덮개 + 보석 (활대 뿌리)
        y0 = 0.1 * s
        b.box((0, y0, -0.075), (0.046, 0.04, 0.034), "brass")
        b.box((0, 0.125 * s, -0.073), (0.04, 0.02, 0.03), "brass", rot=(s * 14, 0, 0))
        for sx in (-1, 1):
            b.badge((sx * 0.023, y0, -0.075), V(sx, 0, 0), 0.012, 0.004)
    # 손잡이: 짙은 가죽 감개
    grip(b, -0.08, 0.08, 0.022, bands=(), turns=4, z=-0.075)
    b.gem((0, 0.0, -0.1), 0.01, "gem")


def pistol(b):
    gy = 0.075
    # 손잡이 (앞으로 기운다): 가죽 감개 + 청동 밑 마개 (시안 10)
    b.xf = Matrix.Translation(V(0, -0.005, 0.012)) @ Matrix.Rotation(math.radians(-14), 4, 'X')
    b.lathe([(-0.066, 0.02), (-0.06, 0.023), (0.04, 0.023), (0.05, 0.021)], "leather", seg=8, rot=math.pi / 8)
    b.wrap(-0.055, 0.04, 0.024, "dark", turns=3, band=0.0035)
    b.lathe([(-0.078, 0.0), (-0.075, 0.019), (-0.064, 0.025), (-0.058, 0.023)], "brass", seg=8, rot=math.pi / 8)
    b.reset()
    # 상아 몸통 (틀) + 청동 테
    b.box((0, gy - 0.004, 0.012), (0.038, 0.054, 0.1), "ivory")
    b.box((0, gy + 0.019, 0.036), (0.03, 0.014, 0.05), "ivory")
    b.box((0, gy - 0.029, 0.01), (0.04, 0.006, 0.1), "brass")
    # 빛나는 탄창 창: 청동 네모 테 안에 빛 (양옆)
    b.xf = Matrix.Translation(V(0, gy - 0.006, -0.028)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')
    b.lathe([(-0.036, 0.029), (-0.032, 0.034), (0.032, 0.034), (0.036, 0.029)], "dark", seg=6, rot=math.pi / 6)
    b.reset()
    for s in (-1, 1):
        # 탄창 옆 큰 빛 창 (시안: 청동 네모 테 안에 빛)
        b.box((s * 0.034, gy - 0.006, -0.028), (0.008, 0.05, 0.078), "brass")
        b.box((s * 0.0385, gy - 0.006, -0.028), (0.002, 0.036, 0.062), "gem")
        b.box((s * 0.0392, gy - 0.006, -0.028), (0.0016, 0.004, 0.066), "brass")
        b.box((s * 0.0392, gy - 0.006, -0.028), (0.0016, 0.04, 0.004), "brass")
    # 총열: 위 쇠 총열 + 아래 상아 받침 (빛 줄)
    b.xf = Matrix.Translation(V(0, gy + 0.008, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'X')
    b.lathe([(0.06, 0.014), (0.235, 0.014)], "steel", seg=8, rot=math.pi / 8)
    b.lathe([(0.228, 0.0165), (0.238, 0.0165), (0.24, 0.009)], "brass", seg=8, rot=math.pi / 8)
    b.reset()
    b.box((0, gy - 0.012, -0.135), (0.026, 0.02, 0.17), "ivory")
    for s in (-1, 1):
        b.box((s * 0.0136, gy - 0.012, -0.14), (0.0016, 0.004, 0.13), "gem")
    b.box((0, gy + 0.025, -0.232), (0.005, 0.012, 0.008), "brass")
    # 공이치기 (뒤, 청동)
    b.box((0, gy + 0.03, 0.062), (0.012, 0.03, 0.016), "brass", rot=(-32, 0, 0))
    # 방아쇠울 + 방아쇠
    b.frame((0, gy - 0.05, -0.016), 'x', 0.022, 0.006, 0.008, "brass", None, rot=0.0, stretch=(1.0, 1.25))
    b.box((0, gy - 0.045, -0.012), (0.006, 0.026, 0.008), "steel", rot=(18, 0, 0))


def magic(b):
    # 상아 자루, 가죽 X 감개, 청동 띠·밑동 (시안 11)
    b.lathe([(-0.44, 0.021), (0.96, 0.026)], "ivory", seg=10)
    b.lathe([(-0.12, 0.0285), (0.12, 0.0285)], "leather", seg=10)
    b.wrap(-0.11, 0.11, 0.029, "dark", turns=2.5, band=0.0045)
    b.xf = Matrix.Scale(-1, 4, V(0, 0, 1))   # 거울로 엇갈린 X 감개
    b.wrap(-0.11, 0.11, 0.029, "dark", turns=2.5, band=0.0045, phase=math.pi)
    b.reset()
    for y in (-0.126, 0.126, 0.55):
        b.lathe([(y - 0.008, 0.03), (y + 0.008, 0.03)], "brass", seg=10)
    b.lathe([(-0.52, 0.0), (-0.51, 0.02), (-0.48, 0.034), (-0.45, 0.028), (-0.43, 0.024)], "brass", seg=8)
    # 머리 밑 빛 갈퀴: 자루 옆으로 내려오는 빛 줄 고리 (시안의 네모 빛 테)
    b.lathe([(0.9, 0.026), (0.93, 0.034), (0.97, 0.03), (0.99, 0.036), (1.0, 0.03)], "brass", seg=8)
    for sx in (-1, 1):
        b.ribbon([V(sx * 0.03, 0.97, 0), V(sx * 0.05, 0.93, 0), V(sx * 0.05, 0.74, 0), V(sx * 0.028, 0.7, 0)], 0.008, 0.006, "gem", nrm=(0, 0, 1))
    # 초승달: 청동, 수정 둘레를 감싸고 위가 열려 있다
    cy = 1.1
    R = 0.098
    arc = []
    for i in range(23):
        a = math.radians(-35 + i * (290 / 22))   # 위 오른쪽이 열린 달
        arc.append((V(math.sin(a) * R, cy - math.cos(a) * R, 0), a))
    rad = []
    for i, (p, a) in enumerate(arc):
        k = i / (len(arc) - 1)
        rad.append(0.004 + 0.022 * math.sin(math.pi * min(1.0, k * 1.05)) ** 0.8)
    rings = []
    for (p, a), r in zip(arc, rad):
        out = V(math.sin(a), -math.cos(a), 0)
        rings.append([p + out * r, p + V(0, 0, 0.016), p - out * r * 0.55, p - V(0, 0, 0.016)])
    b.loft(rings, "brass")
    # 달 아래쪽에 금 간 빛 줄 (앞뒤)
    for s in (-1, 1):
        crack = [p + V(math.sin(a), -math.cos(a), 0) * r * 0.25 + V(0, 0, s * 0.0168) for (p, a), r in list(zip(arc, rad))[5:17]]
        b.ribbon(crack, 0.004, 0.0014, "gem", nrm=(0, 0, s))
    # 달을 자루에 잇는 목
    b.lathe([(1.0, 0.03), (1.012, 0.022)], "brass", seg=8)
    # 수정 구슬 (각진 보석 공)
    b.at((0, cy, 0), 'y')
    b.lathe([(-0.05, 0.0), (-0.038, 0.034), (0.0, 0.05), (0.038, 0.034), (0.05, 0.0)], "crystal", seg=8, rot=0.2)
    b.reset()


def shuriken(b):
    # 네 갈래 별 (XY 면, 앞뒤가 ±Z). 손에 쥐는 높이 0.07, 45도 돌린 모양 (시안 6)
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
    # 갈래마다 끝으로 흐르는 빛 줄 (등줄 위)
    for i in range(0, 8, 2):
        tip = pts[i]
        for s in (-1, 1):
            path = []
            for k in range(5):
                t = 0.3 + k * (0.55 - 0.3) / 4 if k < 4 else 0.85
                p = c + (tip - c) * t
                z = 0.011 * (1 - t / 0.62) + 0.006 * (t / 0.62) if t <= 0.62 else 0.006 * (1 - (t - 0.62) / 0.38)
                path.append(p + V(0, 0, s * (z + 0.0006)))
            b.ribbon(path, 0.0045, 0.0014, "gem", nrm=(0, 0, s))
    # 가운데 청동 결속 보석 (앞뒤)
    b.prism((0, cy, 0), 'z', 0.03, 0.026, "brass", rot=math.pi / 6)
    for s in (-1, 1):
        b.badge((0, cy, s * 0.013), V(0, 0, s), 0.024, 0.006)
    # 쥐는 곳 감개
    b.lathe([(-0.03, 0.019), (0.03, 0.019)], "leather", seg=8)
    b.lathe([(0.016, 0.022), (0.03, 0.022)], "brass", seg=8)


def fists(b):
    """격투가 손목 보호대 (시안 12). 손 공간: +Y 팔꿈치 쪽, -Y 손가락 쪽, +X 손등, -Z 엄지 쪽. 원점 = 손목 가운데.
    상아 팔 덮개(빛 줄 결속 무늬) + 손등 결속 보석 판 + 청동 너클 띠 (징 넷)."""
    # 팔 덮개: 손목에서 팔꿈치 쪽으로, 위가 조금 넓다. 단면은 둥근 팔각
    rings = []
    for y, r in ((-0.012, 0.04), (0.0, 0.044), (0.07, 0.047), (0.13, 0.05), (0.142, 0.046)):
        rings.append([V(math.cos(TAU * k / 10) * r * 1.16, y, math.sin(TAU * k / 10) * r * 1.07) for k in range(10)])
    b.loft(rings, "ivory", caps=False)
    # 청동 테 (위·아래) + 가죽 끈
    for y in (-0.008, 0.135):
        b.lathe([(y - 0.007, 0.0465 + y * 0.03), (y + 0.007, 0.0465 + y * 0.03)], "brass", seg=10)
    b.xf = Matrix.Scale(1.08, 4, V(1, 0, 0))
    b.lathe([(0.036, 0.0465), (0.05, 0.0465)], "leather", seg=10)
    b.lathe([(0.09, 0.049), (0.103, 0.049)], "leather", seg=10)
    b.reset()
    # 결속 무늬 빛 줄: 손등 쪽(+X) 세로 줄 둘 + 엄지 쪽 줄
    for ang, y0, y1 in ((-0.35, 0.0, 0.13), (0.35, 0.0, 0.13), (math.pi, 0.01, 0.12)):
        d = V(math.cos(ang) * 1.08, 0, math.sin(ang)).normalized()
        path = [V(0, y0 + (y1 - y0) * i / 6, 0) + d * (0.0455 + (y0 + (y1 - y0) * i / 6) * 0.03 + 0.0005) for i in range(7)]
        b.ribbon(path, 0.004, 0.0016, "gem", nrm=d)
    # 손등 판: 상아 육각 판 + 결속 보석 (손목에서 손가락 쪽으로)
    b.prism((0.04, -0.045, 0), 'x', 0.036, 0.01, "ivory", rot=0.0)
    b.badge((0.046, -0.045, 0), 'x', 0.022, 0.006, rot=0.0)
    # 너클 띠: 손가락 뿌리를 감싸는 청동 막대 + 징 넷
    b.box((0.03, -0.092, 0), (0.026, 0.024, 0.09), "brass")
    for i in range(4):
        z = -0.033 + i * 0.022
        b.at((0.044, -0.092, z), 'x')
        b.lathe([(0.0, 0.009), (0.006, 0.008), (0.012, 0.0)], "brass", seg=6)
        b.reset()


def shield(b):
    """방패와 한손검의 칼: 넓고 짧은 돌격검. 청동 반달 코등이, 날 밑동에 결속 테두리"""
    grip(b, -0.095, 0.065, 0.02, bands=(-0.088, 0.058), turns=4)
    b.lathe([(-0.104, 0.016), (-0.095, 0.023), (-0.088, 0.021)], "brass", seg=10)
    hex_ring(b, (0, -0.128, 0), 0.025, 0.012, 0.022, "steel")
    # 코등이: 날 쪽으로 솟은 상아 날개 + 청동 틀
    b.box((0, 0.076, 0), (0.12, 0.024, 0.042), "brass")
    for s in (-1, 1):
        b.box((s * 0.07, 0.088, 0), (0.05, 0.026, 0.036), "ivory", rot=(0, 0, s * 28))
        b.box((s * 0.092, 0.104, 0), (0.016, 0.032, 0.04), "brass", rot=(0, 0, s * 28))
    b.lathe([(0.084, 0.03), (0.112, 0.024)], "brass", seg=6)
    for s in (-1, 1):
        b.badge((0, 0.082, s * 0.022), V(0, 0, s), 0.02, 0.007)
    # 날: 허리가 살짝 잘록하고 끝이 넓게 벌어졌다 뾰족해진다
    prof = [(0.1, 0, 0.034, 0.017), (0.24, 0, 0.032, 0.016), (0.42, 0, 0.034, 0.015), (0.56, 0, 0.039, 0.014),
            (0.66, 0, 0.034, 0.012), (0.735, 0, 0.018, 0.009), (0.785, 0, 0.0, 0.003)]
    b.blade(prof, edge=0.36)
    b.fuller(0.25, 0.5, 0.0085, 0.0155)
    th = _lerp_prof(prof, 3)
    b.blade_inlay([(0, 0.215), (0, 0.6)], lambda y: th(y) + 0.0025, w=0.0036, hexes=[(0, 0.165, 0.014, 0.042)])


def shield_l(b):
    """왼손 방패: 세로로 긴 육각 방패 (앞면 법선 -Z, 손잡이는 원점의 Y 축 막대).
    상아 판 여섯 장 + 청동 테 + 결속 보석. 판 사이로 빛 줄이 가운데 보석까지 흐른다."""
    # 육각 꼭짓점 (위·아래가 뾰족): 반폭 0.25, 위 0.34, 아래 0.42
    hexa = [(0.0, 0.35), (0.255, 0.2), (0.235, -0.16), (0.0, -0.43), (-0.235, -0.16), (-0.255, 0.2)]
    zc = -0.098   # 가운데 앞면

    def ring(k, z, cy=-0.02):
        # 꼭짓점 사이에 점을 하나씩 더 넣어 곡면을 부드럽게
        out = []
        for i in range(6):
            p0, p1 = hexa[i], hexa[(i + 1) % 6]
            for t in (0.0, 0.5):
                x = p0[0] + (p1[0] - p0[0]) * t
                y = p0[1] + (p1[1] - p0[1]) * t
                # 바깥 모서리일수록 뒤로 휜다 (좌우로 감싼 방패)
                zz = z + 0.055 * (abs(x) * k / 0.255) ** 2
                out.append(V(x * k, cy + (y - cy) * k, zz))
        return out
    # 앞판(상아)과 뒤판(가죽)
    b.loft([ring(0.93, zc + 0.03), ring(0.8, zc + 0.012), ring(0.5, zc + 0.002), ring(0.3, zc), [V(0, -0.02, zc)]], "ivory", caps=False)
    # 뒤판은 안쪽 면까지 닫힌 얇은 덩어리로 만든다 (열린 면이면 면 방향이 앞으로 정해져 뒤에서 비쳐 보인다)
    b.loft([[V(0, -0.02, zc + 0.008)], ring(0.5, zc + 0.01), ring(0.8, zc + 0.018), ring(0.93, zc + 0.032),
            ring(0.93, zc + 0.034), ring(0.6, zc + 0.02), ring(0.2, zc + 0.016), [V(0, -0.02, zc + 0.016)]], "leather", caps=False)
    # 청동 테: 도톰한 단면으로 한 바퀴
    rim = [ring(0.9, zc + 0.018), ring(0.95, zc + 0.01), ring(1.0, zc + 0.022), ring(1.0, zc + 0.04), ring(0.9, zc + 0.044)]
    n = len(rim[0])
    b.loft([[r[i] for r in rim] for i in range(n)], "brass", path_closed=True)
    # 안쪽 한 겹: 어두운 홈 + 빛 줄 테두리
    def surf(k):
        # 상아 앞판 위의 z
        tab = [(0.3, 0.0), (0.5, 0.002), (0.8, 0.012), (0.93, 0.03)]
        if k <= 0.3:
            return zc
        for a, c in zip(tab, tab[1:]):
            if k <= c[0]:
                return zc + a[1] + (c[1] - a[1]) * (k - a[0]) / (c[0] - a[0])
        return zc + 0.03
    path = [p + V(0, 0, -0.0012) for p in ring(0.72, surf(0.72))]
    b.ribbon(path, 0.0075, 0.003, "gem", nrm=(0, 0, -1), closed=True)
    # 판 가르는 청동 살 여섯 (가운데 → 꼭짓점), 살 위로 빛 줄
    for i in range(6):
        pts = []
        for k in (0.2, 0.35, 0.5, 0.68, 0.8, 0.92):
            r = ring(k, surf(k))[i * 2]
            pts.append(r + V(0, 0, -0.003))
        b.ribbon(pts, 0.026, 0.009, "brass", nrm=(0, 0, -1))
        b.ribbon([p + V(0, 0, -0.0052) for p in pts[1:5]], 0.005, 0.0016, "gem", nrm=(0, 0, -1))
    # 가운데 혹: 청동 육각 받침 + 큰 결속 보석
    b.at((0, -0.02, zc), V(0, 0, -1))
    b.lathe([(-0.006, 0.098), (0.008, 0.098), (0.02, 0.08), (0.03, 0.074)], "brass", seg=6, rot=math.pi / 6 + math.pi / 6)
    b.lathe([(0.018, 0.0665), (0.034, 0.0665), (0.036, 0.0)], "ivory", seg=6, rot=math.pi / 3)
    b.reset()
    b.badge((0, -0.02, zc - 0.04), V(0, 0, -1), 0.046, 0.016)
    # 테 꼭짓점마다 쇠 징
    for i in range(6):
        c = ring(0.95, zc + 0.012)[i * 2]
        b.at(c, V(0, 0, -1))
        b.lathe([(0.0, 0.017), (0.007, 0.015), (0.014, 0.0)], "steel", seg=6)
        b.reset()
    # 뒤 (1인칭에서 늘 보이는 쪽): 상아 띠 + 청동 살 여섯 + 빛 줄 한 바퀴
    def back(k):
        tab = [(0.2, 0.016), (0.6, 0.02), (0.93, 0.034)]
        for a, c in zip(tab, tab[1:]):
            if k <= c[0]:
                return zc + a[1] + (c[1] - a[1]) * (k - a[0]) / (c[0] - a[0])
        return zc + 0.034
    band = [ring(0.92, back(0.92)), ring(0.92, back(0.92) + 0.0035), ring(0.7, back(0.7) + 0.0035), ring(0.7, back(0.7))]
    b.loft([[r[i] for r in band] for i in range(n)], "ivory", path_closed=True)
    b.ribbon([p + V(0, 0, 0.004) for p in ring(0.69, back(0.69))], 0.016, 0.006, "brass", nrm=(0, 0, 1), closed=True)
    b.ribbon([p + V(0, 0, 0.0058) for p in ring(0.81, back(0.81))], 0.0075, 0.003, "gem", nrm=(0, 0, 1), closed=True)
    for i in range(6):
        pts = [ring(k, back(k))[i * 2] + V(0, 0, 0.004) for k in (0.16, 0.4, 0.69)]
        b.ribbon(pts, 0.02, 0.007, "brass", nrm=(0, 0, 1))
    # 손잡이 막대(원점) + 버팀대 둘
    grip(b, -0.07, 0.07, 0.0165, turns=3)
    for y in (-0.082, 0.082):
        b.lathe([(y - 0.013, 0.02), (y + 0.013, 0.02)], "brass", seg=8)
        b.box((0, y, -0.04), (0.026, 0.02, 0.09), "brass")


def scythe(b):
    """대낫: 살짝 굽은 긴 상아 자루 + 자루 끝에서 옆으로 뻗은 큰 초승달 날"""
    b.lathe([(-0.62, 0.021), (1.2, 0.021)], "ivory", seg=10)
    for y0, y1 in ((-0.1, 0.1), (0.36, 0.56), (-0.52, -0.4)):
        grip(b, y0, y1, 0.0235, bands=(y0 + 0.004, y1 - 0.004), turns=3)
    b.lathe([(-0.74, 0.0), (-0.7, 0.014), (-0.64, 0.027), (-0.62, 0.028), (-0.6, 0.024)], "brass", seg=8)
    for a in (math.pi / 2, -math.pi / 2):
        b.shaft_line(0.62, 1.04, 0.021, a, w=0.0045)
    # 자루 끝: 청동 마디 + 상아 판 + 큰 결속 보석
    b.lathe([(1.03, 0.024), (1.05, 0.031), (1.07, 0.028), (1.2, 0.034), (1.225, 0.038), (1.25, 0.03)], "brass", seg=6, rot=math.pi / 6)
    b.box((0.0, 1.155, 0), (0.105, 0.12, 0.05), "brass", rot=(0, 0, 0))
    for s in (-1, 1):
        b.prism((0, 1.155, s * 0.026), 'z', 0.048, 0.01, "ivory", rot=math.pi / 6)
        b.badge((0, 1.155, s * 0.034), V(0, 0, s), 0.031, 0.009)
    # 등 쪽(+X) 뒷날: 짧은 쇠 뿔
    b.at((0.05, 1.16, 0), V(1, 0.35, 0))
    b.lathe([(0.0, 0.026), (0.02, 0.024), (0.13, 0.0)], "steel", seg=4)
    b.reset()
    # 꼭대기 가시
    b.lathe([(1.245, 0.02), (1.27, 0.018), (1.36, 0.0)], "steel", seg=4)
    # 초승달 날: -X 로 뻗어 끝이 아래(손 쪽)로 휜다
    ctl = [(-0.03, 1.165), (-0.14, 1.2), (-0.28, 1.21), (-0.42, 1.18), (-0.55, 1.11), (-0.655, 1.0), (-0.72, 0.87), (-0.742, 0.75)]
    pts = []
    for i in range(len(ctl) - 1):   # Catmull-Rom 으로 매끄럽게
        p0, p1, p2, p3 = (Vector(ctl[max(i - 1, 0)]), Vector(ctl[i]), Vector(ctl[i + 1]), Vector(ctl[min(i + 2, len(ctl) - 1)]))
        for t in (0.0, 0.5):
            q = 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)
            pts.append(V(q.x, q.y, 0))
    pts.append(V(ctl[-1][0], ctl[-1][1], 0))
    rings, line, spine = [], [], []
    n = len(pts)
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        nin = V(-t.y, t.x, 0)   # 곡선 안쪽
        if nin.y > 0.0 or (abs(nin.y) < 0.2 and nin.x < 0):
            nin = -nin
        k = i / (n - 1)
        w = 0.095 + 0.055 * math.sin(math.pi * min(k * 1.7, 1.0)) if k < 0.3 else (0.148 * (1 - k) ** 0.75 + 0.012)
        th = 0.022 * (1 - k) + 0.005 * k
        if i == n - 1:
            rings.append([p])
            continue
        rings.append([p - nin * w * 0.3 - V(0, 0, th * 0.35), p - nin * w * 0.12 - V(0, 0, th / 2), p + nin * w * 0.32 - V(0, 0, th * 0.36),
                      p + nin * w * 0.7,
                      p + nin * w * 0.32 + V(0, 0, th * 0.36), p - nin * w * 0.12 + V(0, 0, th / 2), p - nin * w * 0.3 + V(0, 0, th * 0.35)])
        if 1 < i < n - 3:
            line.append((p + nin * w * 0.1, th))
        if i < n * 0.55:
            spine.append(p - nin * w * 0.3)
    b.loft(rings, ["steel", "steel", "edge", "edge", "steel", "steel", "steel"], cap_mat="steel")
    # 날등을 감싼 청동 뼈대 + 날을 따라 흐르는 빛 줄
    b.tube(spine, [0.02 - 0.012 * i / (len(spine) - 1) for i in range(len(spine))], "brass", seg=6)
    for s in (-1, 1):
        b.ribbon([q + V(0, 0, s * (th * 0.45 + 0.0008)) for q, th in line], 0.006, 0.002, "gem", nrm=(0, 0, s))


def fan(b):
    """전투 부채: 활짝 편 쇠살 부채. 상아 주름판 + 청동 겉살 + 살 끝마다 칼날"""
    grip(b, -0.075, 0.06, 0.018, bands=(-0.068,), turns=3)
    b.lathe([(-0.085, 0.014), (-0.075, 0.021), (-0.068, 0.019)], "brass", seg=10)
    hex_ring(b, (0, -0.105, 0), 0.022, 0.01, 0.018, "steel")
    # 사북(살이 모이는 곳): 청동 육각 + 결속 보석
    b.prism((0, 0.075, 0), 'z', 0.036, 0.034, "brass", rot=math.pi / 6)
    for s in (-1, 1):
        b.badge((0, 0.075, s * 0.018), V(0, 0, s), 0.022, 0.007)
    c = V(0, 0.07, 0)
    half = math.radians(64)
    ribs = 9

    def P(a, r, z=0.0):
        return c + V(math.sin(a) * r, math.cos(a) * r, z)
    # 주름판: 살과 살 사이가 앞뒤로 번갈아 접힌 부채 종이 (두께가 있는 띠)
    m = (ribs - 1) * 2 + 1
    rows = [(0.15, 0.003), (0.235, 0.006), (0.315, 0.008), (0.375, 0.009)]
    for (r0, z0), (r1, z1), mat in ((rows[0], rows[1], "accent"), (rows[1], rows[2], "ivory"), (rows[2], rows[3], "ivory")):
        rings = []
        for i in range(m):
            a = -half + 2 * half * i / (m - 1)
            sg = 1 if i % 2 == 0 else -1
            h = 0.0016
            rings.append([P(a, r0, sg * z0 - h), P(a, r1, sg * z1 - h), P(a, r1, sg * z1 + h), P(a, r0, sg * z0 + h)])
        b.loft(rings, mat)
    # 살과 칼날 끝
    for i in range(ribs):
        a = -half + 2 * half * i / (ribs - 1)
        d = V(math.sin(a), math.cos(a), 0)
        side = V(d.y, -d.x, 0)
        outer = i in (0, ribs - 1)
        rib_m = "brass" if outer else "dark"
        w = 0.02 if outer else 0.009
        th = 0.026 if outer else 0.022
        b.ribbon([P(a, r) for r in (0.03, 0.12, 0.25, 0.385)], w, th, rib_m)
        # 칼날 끝: 납작한 마름모
        L = 0.075 if outer else 0.062
        bw = 0.024
        r0 = 0.37
        rings = []
        for rr, ww, tt in ((r0, bw * 0.55, 0.012), (r0 + 0.02, bw, 0.01), (r0 + L, 0.0, 0.0)):
            q = P(a, rr)
            if ww == 0.0:
                rings.append([q])
            else:
                rings.append([q - side * ww, q - V(0, 0, tt / 2), q + side * ww, q + V(0, 0, tt / 2)])
        b.loft(rings, "edge", cap_mat="steel")
    # 빛 줄: 부채를 가로지르는 호 두 줄 (앞뒤), 겉살 위로 한 줄씩
    for s in (-1, 1):
        for r, w in ((0.235, 0.005), (0.345, 0.0075)):
            b.ribbon([P(-half * 0.98 + 2 * half * 0.98 * i / 24, r, s * 0.0118) for i in range(25)], w, 0.0025, "gem", nrm=(0, 0, s))
        for a in (-half, half):
            b.ribbon([P(a, r, s * 0.0134) for r in (0.12, 0.2, 0.3, 0.37)], 0.0045, 0.0016, "gem", nrm=(0, 0, s))


WEAPONS = {"sword": sword, "greatsword": greatsword, "daggers": daggers, "spear": spear, "staff": staff, "hammer": hammer,
           "kusarigama": kusarigama, "bow": bow, "pistol": pistol, "magic": magic, "shuriken": shuriken, "fists": fists,
           "shield": shield, "shield_l": shield_l, "scythe": scythe, "fan": fan}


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
