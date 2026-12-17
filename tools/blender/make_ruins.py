"""A 하늘 유적 건축 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

게임 코드로 상자를 쌓던 기둥·건물 장식을 세밀한 조각으로 바꾼다.
- 기둥: 주춧돌(둥근 쇠시리 층), 1m 기둥몸 조각(세로 홈을 실제로 파고, 돌 이음매를 살짝 깎음, 쌓아 올림),
  놋쇠 띠, 기둥머리(곡선으로 벌어지는 받침 + 모서리 소용돌이 + 넓은 머리돌 + 꼭대기 청록 원판)
- 건물: 처마 돌림띠(1m 조각, 이빨 장식), 모서리 엇갈린 귀돌(1m 조각), 아래 굽 돌림띠(1m 조각),
  아치 창(쐐기돌·이맛돌·창턱·창살), 아치 문(널문·징·손잡이 고리)

좌표: 게임 좌표(Y 위, 단위 m)로 그리고 블렌더 좌표로 바꿔 넣는다. glb 로 내보내면 다시 게임 좌표가 된다.
건물 조각은 벽면이 z=0, 바깥이 +Z 이다. 기둥 조각은 발자국 2.4m 기준 (게임이 크기에 맞게 늘린다).
재질 이름(stone, stone2, brass, carve, teal, coral, navy, window, band)은 게임(scripts/arena/ruin_kit.gd)이
같은 이름의 경기장 재질로 바꿔 칠한다. band 는 건물마다 다른 띠 색.
무늬 좌표(UV)는 넣지 않는다: 경기장 돌 무늬는 세상 좌표로 입히고, UV 가 없어야 고리마다 한 덩어리로 합쳐진다.

실행 (pip install bpy):
    python tools/blender/make_ruins.py -- <저장소 루트>
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

TAU = math.tau
W = 2.4          # 기둥 발자국 기준
HW = W / 2


def G(p):
    """게임 좌표 → 블렌더 좌표"""
    return Vector((p[0], -p[2], p[1]))


class Piece:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []
        self.cutters = []

    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def face(self, vs, m, smooth=True):
        try:
            f = self.bm.faces.new(vs)
        except ValueError:
            return None
        f.material_index = self.mi(m)
        f.smooth = smooth
        return f

    # ---------- 둥근 네모 고리를 이어 붙이기 (기둥·받침의 기본) ----------
    @staticmethod
    def rsq(hx, hz, r, n=5, cx=0.0, cz=0.0):
        r = max(min(r, hx - 1e-3, hz - 1e-3), 1e-3)
        pts = []
        for k, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            a0 = k * math.pi / 2
            for i in range(n + 1):
                a = a0 + (math.pi / 2) * i / n
                pts.append((cx + sx * (hx - r) + math.cos(a) * r, cz + sz * (hz - r) + math.sin(a) * r))
        return pts

    def loft(self, loops, m, cap0=True, cap1=True):
        """loops: [(y, [(x, z), ...]), ...] 아래에서 위로. 같은 점 수."""
        rings = [[self.bm.verts.new(G((x, y, z))) for (x, z) in pts] for (y, pts) in loops]
        n = len(rings[0])
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.face([a[i], a[j], b[j], b[i]], m)
        if cap0:
            self.face(list(reversed(rings[0])), m)
        if cap1:
            self.face(rings[-1], m)

    def rbox(self, hx, hz, y0, h, rv, rh, m, steps=3, n=5, cx=0.0, cz=0.0):
        """모서리 반지름 rv(세로 모서리), rh(위아래 모서리)인 둥근 상자"""
        loops = []
        rh = min(rh, h / 2 - 1e-4)
        if rh <= 1e-4:
            loops = [(y0, self.rsq(hx, hz, rv, n, cx, cz)), (y0 + h, self.rsq(hx, hz, rv, n, cx, cz))]
        else:
            for i in range(steps + 1):
                a = (math.pi / 2) * i / steps
                ins = rh * (1 - math.sin(a))
                loops.append((y0 + rh * (1 - math.cos(a)), self.rsq(hx - ins, hz - ins, rv - ins, n, cx, cz)))
            for i in range(steps + 1):
                a = (math.pi / 2) * (1 - i / steps)
                ins = rh * (1 - math.sin(a))
                loops.append((y0 + h - rh * (1 - math.cos(a)), self.rsq(hx - ins, hz - ins, rv - ins, n, cx, cz)))
        self.loft(loops, m)

    def box(self, x0, x1, y0, y1, z0, z1, m, bevel=0.0):
        """축에 나란한 상자 (bevel: 모서리 깎기, 둥근 상자로)"""
        hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
        if bevel > 0:
            self.rbox(hx, hz, y0, y1 - y0, bevel, bevel, m, steps=2, n=2, cx=(x0 + x1) / 2, cz=(z0 + z1) / 2)
        else:
            self.rbox(hx, hz, y0, y1 - y0, 0.0, 0.0, m, n=1, cx=(x0 + x1) / 2, cz=(z0 + z1) / 2)

    def prism(self, prof, x0, x1, m, smooth=False):
        """x 를 따라 민 단면. prof: [(z, y), ...] 닫힌 다각형 (반시계, 바깥에서 볼 때)"""
        a = [self.bm.verts.new(G((x0, y, z))) for (z, y) in prof]
        b = [self.bm.verts.new(G((x1, y, z))) for (z, y) in prof]
        n = len(prof)
        for i in range(n):
            j = (i + 1) % n
            self.face([a[i], a[j], b[j], b[i]], m, smooth)
        self.face(list(reversed(a)), m, False)
        self.face(b, m, False)

    def wedge(self, r0, r1, a0, a1, z0, z1, m, cy=0.0, seg=2, gap=0.012):
        """아치 쐐기돌: 반지름 r0~r1, 각도 a0~a1 (0 = 오른쪽, 위로 돈다), 앞뒤 z0~z1"""
        a0 += gap / r1
        a1 -= gap / r1
        rings = []
        for z in (z0, z1):
            ring = []
            for i in range(seg + 1):
                a = a0 + (a1 - a0) * i / seg
                ring.append(self.bm.verts.new(G((math.cos(a) * r0, cy + math.sin(a) * r0, z))))
            for i in range(seg, -1, -1):
                a = a0 + (a1 - a0) * i / seg
                ring.append(self.bm.verts.new(G((math.cos(a) * r1, cy + math.sin(a) * r1, z))))
            rings.append(ring)
        n = len(rings[0])
        for i in range(n):
            j = (i + 1) % n
            self.face([rings[0][i], rings[0][j], rings[1][j], rings[1][i]], m, False)
        self.face(list(reversed(rings[0])), m, False)
        self.face(rings[1], m, False)

    def tube(self, path, r, m, seg=8):
        """path 를 따라가는 관 (소용돌이 장식)"""
        rings = []
        for i, p in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            up = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
            e1 = t.cross(up).normalized()
            e2 = t.cross(e1).normalized()
            rr = r[i] if isinstance(r, (list, tuple)) else r
            rings.append([self.bm.verts.new(G(p + (e1 * math.cos(TAU * k / seg) + e2 * math.sin(TAU * k / seg)) * rr)) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                j = (k + 1) % seg
                self.face([a[k], a[j], b[j], b[k]], m)
        self.face(list(reversed(rings[0])), m)
        self.face(rings[-1], m)

    def cyl_x(self, x0, x1, y, z, r, m, seg=10):
        """x 를 따라 누운 원통 (구슬 띠)"""
        prof = [(z + math.cos(TAU * k / seg) * r, y + math.sin(TAU * k / seg) * r) for k in range(seg)]
        self.prism(prof, x0, x1, m, smooth=True)

    def cut(self, ob):
        self.cutters.append(ob)

    def finish(self):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for mname in self.mats:
            me.materials.append(bpy.data.materials.get(mname) or bpy.data.materials.new(mname))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        for c in self.cutters:
            mod = ob.modifiers.new("cut", 'BOOLEAN')
            mod.operation = 'DIFFERENCE'
            mod.solver = 'EXACT'
            mod.object = c
            bpy.ops.object.modifier_apply(modifier=mod.name)
            bpy.data.objects.remove(c)
        me = ob.data
        me.set_sharp_from_angle(angle=math.radians(38))
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        print("piece", self.name, "tris", tris)
        return ob


def cutter_cyl(x, z, y0, y1, r, seg=12):
    """세로 원기둥 깎개 (게임 좌표)"""
    bm = bmesh.new()
    rings = []
    for y in (y0, y1):
        rings.append([bm.verts.new(G((x + math.cos(TAU * k / seg) * r, y, z + math.sin(TAU * k / seg) * r))) for k in range(seg)])
    for k in range(seg):
        j = (k + 1) % seg
        bm.faces.new([rings[0][k], rings[0][j], rings[1][j], rings[1][k]])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cutter")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("cutter", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def ease(t):
    return 1 - math.cos(t * math.pi / 2)


# ================================================================ 기둥

RV = 0.55        # 기둥몸 세로 모서리 반지름


def col_base():
    """주춧돌 (높이 0.76): 청회색 팔각 받침 → 청동 띠 → 비스듬히 좁아지는 청회색 목 (시안 그림처럼 짙은 밑동)"""
    p = Piece("col_base")
    p.rbox(HW + 0.3, HW + 0.3, 0.0, 0.48, RV + 0.3, 0.04, "slate", steps=2, n=1)
    p.rbox(HW + 0.2, HW + 0.2, 0.48, 0.09, RV + 0.2, 0.0, "brass", n=1)
    loops = []
    for (y, g) in ((0.57, 0.16), (0.66, 0.16), (0.76, 0.0)):
        loops.append((y, Piece.rsq(HW - 0.04 + g, HW - 0.04 + g, RV + g, 1)))
    p.loft(loops, "slate")
    return p.finish()


def col_shaft(name="col_shaft", m="stone"):
    """1m 기둥몸 조각 (쌓아 올림). 팔각 (모서리를 크게 비스듬히 깎음). 위아래 모서리를 살짝 깎아 돌 이음매가 보인다. 큰 면마다 세로 홈 셋."""
    p = Piece(name)
    p.rbox(HW - 0.04, HW - 0.04, 0.0, 1.0, RV, 0.035, m, steps=2, n=1)
    flat = HW - 0.04 - RV
    for f in range(4):
        d = Vector((math.cos(f * math.pi / 2), 0, math.sin(f * math.pi / 2)))
        along = Vector((-d.z, 0, d.x))
        for k in (-1, 0, 1):
            c = d * (HW - 0.04 + 0.04) + along * (k * flat * 0.62)
            p.cut(cutter_cyl(c.x, c.z, -0.05, 1.05, 0.11, seg=12))
    return p.finish()


def col_band():
    p = Piece("col_band")
    loops = []
    for i in range(7):
        a = math.pi * i / 6
        out = math.sin(a) * 0.035
        loops.append((0.09 * (1 - math.cos(a)), Piece.rsq(HW + 0.0 + out, HW + 0.0 + out, RV + out, 1)))
    p.loft(loops, "brass")
    return p


def col_cap():
    """기둥머리 (높이 1.1, 윗면 = 기둥 꼭대기). 시안처럼 굵고 단순하게:
    청동 띠 → 돌 목 → 가는 청동 선 → 비스듬히 벌어지는 팔각 머리돌 → 윗모서리 깎기"""
    p = Piece("col_cap")
    oc = lambda g: Piece.rsq(HW - 0.04 + g, HW - 0.04 + g, RV + g * 0.6, 1)
    p.loft([(0.0, oc(0.05)), (0.12, oc(0.05))], "brass")
    p.loft([(0.12, oc(0.0)), (0.32, oc(0.0))], "stone2")
    p.loft([(0.32, oc(0.07)), (0.38, oc(0.07))], "brass")
    p.loft([(0.38, oc(0.04)), (0.56, oc(0.3)), (0.98, oc(0.3)), (1.1, oc(0.16))], "stone")
    return p.finish()


def plaque():
    """방패 문장판 (기둥 면에 박음, 높이 0.8): 청동 방패 테 + 짙은 바탕 + 청동 칼·결속 고리. 벽면 z=0, 가운데 원점"""
    p = Piece("plaque")
    def shield(w, h, k=8):
        pts = [(-w, h * 0.5), (-w, -h * 0.05)]
        for i in range(1, k):
            t = i / k
            pts.append((-w * math.cos(t * math.pi / 2), -h * 0.05 - (h * 0.45) * math.sin(t * math.pi / 2)))
        pts.append((0.0, -h * 0.5))
        for i in range(k - 1, 0, -1):
            t = i / k
            pts.append((w * math.cos(t * math.pi / 2), -h * 0.05 - (h * 0.45) * math.sin(t * math.pi / 2)))
        pts += [(w, -h * 0.05), (w, h * 0.5), (w * 0.55, h * 0.56), (0.0, h * 0.5), (-w * 0.55, h * 0.56)]
        return list(reversed(pts))
    flat(p, shield(0.3, 0.8), -0.01, 0.06, "brass")
    flat(p, shield(0.235, 0.66), 0.05, 0.02, "slate")
    emblem(p, 0.0, 0.02, 0.07, 1.15, "brass")
    return p.finish()


# ================================================================ 건물

def cornice():
    """처마 돌림띠 1m (x -0.5~0.5). 윗면 y=0, 벽면 z=0, 바깥 +Z."""
    p = Piece("cornice")
    # 머리 판 + 오지 곡선 (stone)
    prof = [(-0.02, 0.0), (0.2, 0.0), (0.2, -0.07)]
    for i in range(1, 9):
        t = i / 8
        z = 0.2 - 0.1 * t
        y = -0.07 - 0.13 * (0.5 - 0.5 * math.cos(t * math.pi))
        prof.append((z + math.sin(t * math.pi) * 0.025, y))
    prof += [(-0.02, -0.2)]
    p.prism(list(reversed(prof)), -0.5, 0.5, "stone", smooth=True)
    # 이빨 장식 (stone2)
    for k in range(4):
        x = -0.5 + 0.125 + k * 0.25
        p.box(x - 0.06, x + 0.06, -0.33, -0.2, -0.02, 0.13, "stone2")
    # 띠 (band 색) + 구슬 (brass)
    p.box(-0.5, 0.5, -0.56, -0.2, -0.02, 0.08, "band")
    p.cyl_x(-0.5, 0.5, -0.57, 0.08, 0.03, "brass", seg=8)
    return p.finish()


def base_mold():
    """굽 돌림띠 1m. 바닥 y=0."""
    p = Piece("base_mold")
    p.box(-0.5, 0.5, 0.0, 0.42, -0.02, 0.1, "slate")
    prof = [(-0.02, 0.42), (0.1, 0.42)]
    for i in range(1, 7):
        a = math.pi / 2 * i / 6
        prof.append((0.1 - (1 - math.cos(a)) * 0.07 + 0.0, 0.42 + math.sin(a) * 0.07))
    prof.append((-0.02, 0.49))
    p.prism(prof, -0.5, 0.5, "stone2", smooth=True)
    p.cyl_x(-0.5, 0.5, 0.06, 0.1, 0.05, "stone", seg=8)
    return p.finish()


def quoin():
    """모서리 귀돌 1m 조각: 모서리가 원점, 건물 안쪽은 -X, -Z. 0.5m 돌 두 개가 엇갈린다."""
    p = Piece("quoin")
    out = 0.035
    p.box(-0.72, out, 0.02, 0.48, -0.36, out, "stone2", bevel=0.035)
    p.box(-0.36, out, 0.52, 0.98, -0.72, out, "stone2", bevel=0.035)
    return p.finish()


def arch_frame(p, w, jamb, depth, key_m="stone"):
    """아치 틀: 양 기둥(jamb), 반원 쐐기돌, 이맛돌. 구멍 아래 y=0, 벽면 z=0"""
    r0 = w / 2
    r1 = r0 + 0.16
    for s in (-1, 1):
        p.box(s * r0 if s > 0 else -r1, r1 if s > 0 else -r0, 0.0, jamb, -0.02, depth, "stone2", bevel=0.02)
        # 기둥 머리 작은 받침
        p.box(s * r0 - (0.03 if s > 0 else 0.16), s * r0 + (0.16 if s > 0 else 0.03), jamb - 0.06, jamb + 0.04, -0.02, depth + 0.03, "stone", bevel=0.01)
    n = 7
    for i in range(n):
        a0 = math.pi * i / n
        a1 = math.pi * (i + 1) / n
        if i == n // 2:
            p.wedge(r0 - 0.02, r1 + 0.1, a0, a1, -0.02, depth + 0.04, key_m, cy=jamb, seg=2)
        else:
            p.wedge(r0, r1, a0, a1, -0.02, depth, "stone2", cy=jamb, seg=2)


def opening(p, w, jamb, z, m):
    """아치 모양 판 (유리·문짝), 앞면 z"""
    r = w / 2
    pts = [(r, 0.0)]
    for i in range(13):
        a = math.pi * i / 12
        pts.append((math.cos(a) * r, jamb + math.sin(a) * r))
    pts.append((-r, 0.0))
    a = [p.bm.verts.new(G((x, y, z - 0.012))) for (x, y) in pts]
    b = [p.bm.verts.new(G((x, y, z))) for (x, y) in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        p.face([a[i], b[i], b[j], a[j]], m, False)
    p.face(list(reversed(b)), m, False)
    p.face(a, m, False)


def window():
    """아치 창: 폭 0.9, 구멍 아래 y=0"""
    p = Piece("window")
    w, jamb = 0.9, 0.7
    opening(p, w, jamb, 0.014, "window")
    # 창살 (navy)
    p.box(-0.025, 0.025, 0.0, jamb + w / 2 - 0.01, 0.0, 0.035, "navy")
    p.box(-w / 2 + 0.01, w / 2 - 0.01, jamb - 0.025, jamb + 0.025, 0.0, 0.035, "navy")
    arch_frame(p, w, jamb, 0.09)
    # 창턱 + 받침 둘
    p.box(-w / 2 - 0.24, w / 2 + 0.24, -0.1, 0.0, -0.02, 0.16, "stone", bevel=0.02)
    for s in (-1, 1):
        p.box(s * (w / 2 + 0.05) - 0.07, s * (w / 2 + 0.05) + 0.07, -0.26, -0.1, -0.02, 0.1, "stone2", bevel=0.015)
    return p.finish()


def door():
    """아치 문: 폭 1.1, 바닥 y=0"""
    p = Piece("door")
    w, jamb = 1.1, 1.3
    # 널문 (navy): 세로 널 다섯 장, 사이 홈
    r = w / 2
    opening(p, w, jamb, 0.016, "wood")
    for k in range(1, 5):
        x = -r + w * k / 5
        p.box(x - 0.012, x + 0.012, 0.0, jamb + math.sqrt(max(r * r - x * x, 0)) - 0.02, 0.0, 0.022, "wood_dark")
    # 가로 쇠띠 + 징 + 손잡이 고리 (brass)
    for y in (0.35, 1.05):
        p.box(-r + 0.01, r - 0.01, y - 0.035, y + 0.035, 0.0, 0.035, "brass")
        for k in range(5):
            x = -r + w * (k + 0.5) / 5
            p.box(x - 0.025, x + 0.025, y - 0.025, y + 0.025, 0.0, 0.05, "brass", bevel=0.01)
    ring = [Vector((0.28 + math.cos(TAU * i / 16) * 0.07, 0.75 + math.sin(TAU * i / 16) * 0.07, 0.05)) for i in range(17)]
    p.tube(ring, 0.012, "brass", seg=5)
    arch_frame(p, w, jamb, 0.11)
    # 문턱 돌
    p.box(-r - 0.25, r + 0.25, 0.0, 0.08, -0.02, 0.3, "stone", bevel=0.02)
    return p.finish()


# ================================================================ 깃발

def emblem(p, cx, cy, z, s, m):
    """우리 문장: 육각 '결속' 고리 + 가운데 세로 칼날 (무기 결속 프레임과 같은 모양). 앞면 z, 크기 s"""
    ro, ri = 0.22 * s, 0.16 * s
    for k in range(6):
        a0 = TAU * k / 6 + math.pi / 6
        a1 = TAU * (k + 1) / 6 + math.pi / 6
        pts = [(cx + math.cos(a0) * ri, cy + math.sin(a0) * ri), (cx + math.cos(a1) * ri, cy + math.sin(a1) * ri),
               (cx + math.cos(a1) * ro, cy + math.sin(a1) * ro), (cx + math.cos(a0) * ro, cy + math.sin(a0) * ro)]
        flat(p, pts, z, 0.012, m)
    blade = [(cx, cy - 0.3 * s), (cx + 0.05 * s, cy - 0.05 * s), (cx + 0.035 * s, cy + 0.26 * s), (cx, cy + 0.32 * s),
             (cx - 0.035 * s, cy + 0.26 * s), (cx - 0.05 * s, cy - 0.05 * s)]
    flat(p, blade, z, 0.014, m)


def flat(p, pts, z, t, m):
    """xy 평면 다각형을 z 에서 앞(+z)으로 t 만큼 두께. pts 반시계"""
    a = [p.bm.verts.new(G((x, y, z))) for (x, y) in pts]
    b = [p.bm.verts.new(G((x, y, z + t))) for (x, y) in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        p.face([a[i], a[j], b[j], b[i]], m, False)
    p.face(list(reversed(a)), m, False)
    p.face(b, m, False)


def cloth_panel(p, w, length, tail, m, wave=0.03, z0=0.0, cols=6, rows=8):
    """세로로 늘어진 천 (위 가운데 y=0). 아래는 제비꼬리. 살짝 물결. 앞뒤 두께 0.02"""
    def outline_y(x):
        # 제비꼬리: 가운데가 tail 만큼 올라간 V
        return -length + tail * (1 - abs(x) / (w / 2))
    grid = []
    for i in range(cols + 1):
        x = -w / 2 + w * i / cols
        col = []
        yb = outline_y(x)
        for j in range(rows + 1):
            y = yb * j / rows
            zz = z0 + math.sin(x * 4.0 + y * 1.3) * wave * (j / rows)
            col.append((x, y, zz))
        grid.append(col)
    for side, dz in ((1, 0.01), (-1, -0.01)):
        vs = [[p.bm.verts.new(G((x, y, z + dz))) for (x, y, z) in col] for col in grid]
        for i in range(cols):
            for j in range(rows):
                q = [vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]]
                p.face(q if side < 0 else list(reversed(q)), m)


def banner_on(p, w=1.1, length=1.9, rod=True):
    """막대에 매단 깃발 하나 (막대 가운데가 원점, 천은 -y 로 늘어짐, 앞 +z)"""
    tail = 0.32
    cloth_panel(p, w, length, tail, "paper", wave=0.0)
    # 양옆 녹청 띠 + 아래 띠 (천 앞뒤로 살짝 도톰하게)
    for s in (-1, 1):
        x0 = s * (w / 2 - 0.13)
        x1 = s * (w / 2 - 0.05)
        for z, t in ((0.012, 0.006), (-0.018, 0.006)):
            flat(p, [(min(x0, x1), -length + tail * 0.18 + 0.02), (max(x0, x1), -length + tail * 0.18 + 0.02),
                     (max(x0, x1), -0.06), (min(x0, x1), -0.06)], z, t, "teal")
    for z, t in ((0.012, 0.006), (-0.018, 0.006)):
        flat(p, [(-w / 2 + 0.05, -length + tail + 0.12), (w / 2 - 0.05, -length + tail + 0.12),
                 (w / 2 - 0.05, -length + tail + 0.2), (-w / 2 + 0.05, -length + tail + 0.2)], z, t, "teal")
    # 문장 (앞뒤)
    emblem(p, 0.0, -length * 0.45, 0.012, 1.25, "brass")
    for k in range(6):
        pass
    p2 = Piece("_tmp")
    emblem(p2, 0.0, -length * 0.45, 0.0, 1.25, "brass")
    for v in p2.bm.verts:
        v.co.y = -v.co.y + 0.0    # 블렌더 y = -게임 z → 뒤집어 뒷면으로
    for f in p2.bm.faces:
        f.normal_flip()
    bmesh.ops.translate(p2.bm, verts=p2.bm.verts, vec=Vector((0, 0.018, 0)))
    for f in p2.bm.faces:
        vs = [p.bm.verts.new(v.co) for v in f.verts]
        p.face(vs, "brass", False)
    p2.bm.free()
    # 술: 꼬리 두 끝
    for s in (-1, 1):
        x = s * (w / 2 - 0.02)
        p.tube([Vector((x, -length - 0.0, 0)), Vector((x, -length - 0.16, 0))], [0.025, 0.012], "brass", seg=5)
    if rod:
        p.tube([Vector((-w / 2 - 0.12, 0.03, 0)), Vector((w / 2 + 0.12, 0.03, 0))], 0.025, "brass", seg=8)
        for s in (-1, 1):
            c = Vector((s * (w / 2 + 0.17), 0.03, 0))
            ring = [c + Vector((0, math.cos(TAU * i / 10) * 0.05, math.sin(TAU * i / 10) * 0.05)) for i in range(10)]
            p.loft_pts = None
            p.tube([c - Vector((s * 0.05, 0, 0)), c, c + Vector((s * 0.05, 0, 0))], [0.02, 0.05, 0.015], "brass", seg=8)


# ================================================================ 신전 구조물

def stele():
    """맹세 비석 (발자국 1.6, 높이 4.6, 윗면 평평 = 밟는 곳). 시안처럼 판 모양:
    청회색 받침 → 앞뒤로 얇고 넓은 돌판(위 모서리를 크게 깎음) → 아래 청동 모서리 쇠 → 위에 녹청 육각 고리 →
    가운데 움푹 판 글판"""
    p = Piece("stele")
    h = 4.6
    p.rbox(1.0, 0.95, 0.0, 0.4, 0.1, 0.04, "slate", steps=2, n=2)
    p.rbox(0.9, 0.85, 0.4, 0.12, 0.06, 0.03, "stone2", steps=1, n=2)
    # 몸통: 위 모서리를 깎은 판 (앞뒤 두께 1.3, 폭 1.6), 아래로 아주 조금 넓다
    W2, T2, ch = 0.8, 0.76, 0.42
    def outline(y, g):
        return [(-W2 - g, 0.52), (W2 + g, 0.52)]
    prof = [(-0.82, 0.52), (0.82, 0.52), (0.78, h - ch), (0.78 - ch, h), (-0.78 + ch, h), (-0.78, h - ch)]
    for z0, z1 in ((-T2, T2),):
        pass
    a_ = [p.bm.verts.new(G((x, y, -T2))) for (x, y) in prof]
    b_ = [p.bm.verts.new(G((x, y, T2))) for (x, y) in prof]
    for i in range(len(prof)):
        j = (i + 1) % len(prof)
        p.face([a_[i], a_[j], b_[j], b_[i]], "stone", False)
    p.face(list(reversed(b_)), "stone", False)
    p.face(a_, "stone", False)
    for f in (0, 1):
        sgn = 1 if f == 0 else -1
        q = Piece("_f")
        z = T2
        # 테두리 홈 (청동 선) — 깎은 머리 모양을 따라
        rim = [(-0.6, 0.85), (0.6, 0.85), (0.6, h - ch - 0.05), (0.6 - 0.32, h - 0.25), (-0.6 + 0.32, h - 0.25), (-0.6, h - ch - 0.05)]
        for i in range(len(rim)):
            (x0, y0), (x1, y1) = rim[i], rim[(i + 1) % len(rim)]
            d = Vector((x1 - x0, y1 - y0)).normalized()
            n_ = Vector((-d.y, d.x)) * 0.035
            flat(q, [(x0 - n_.x, y0 - n_.y), (x1 - n_.x, y1 - n_.y), (x1 + n_.x, y1 + n_.y), (x0 + n_.x, y0 + n_.y)], z - 0.005, 0.02, "brass")
        # 녹청 육각 고리 (굵게, 튀어나옴) + 가운데 짙은 구멍
        cy = h - 1.05
        for k in range(6):
            a0 = TAU * k / 6 + math.pi / 6
            a1 = TAU * (k + 1) / 6 + math.pi / 6
            ri, ro = 0.22, 0.36
            flat(q, [(math.cos(a0) * ri, cy + math.sin(a0) * ri), (math.cos(a1) * ri, cy + math.sin(a1) * ri),
                     (math.cos(a1) * ro, cy + math.sin(a1) * ro), (math.cos(a0) * ro, cy + math.sin(a0) * ro)], z, 0.07, "verdigris")
        disc = [(math.cos(TAU * k / 16) * 0.2, cy + math.sin(TAU * k / 16) * 0.2) for k in range(16)]
        flat(q, disc, z - 0.01, 0.025, "slate")
        # 글판: 움푹 (짙은 바탕) + 새긴 글줄
        flat(q, [(-0.42, 1.2), (0.42, 1.2), (0.42, cy - 0.6), (-0.42, cy - 0.6)], z - 0.01, 0.02, "slate")
        for k in range(6):
            y = 1.4 + k * 0.24
            w = 0.3 - (k % 3) * 0.06
            flat(q, [(-w, y), (w, y), (w, y + 0.05), (-w, y + 0.05)], z + 0.008, 0.012, "brass" if k == 5 else "stone2")
        # 아래 모서리 청동 쇠 (L 자)
        for sx in (-1, 1):
            flat(q, [(sx * 0.84, 0.5), (sx * 0.52, 0.5), (sx * 0.52, 0.66), (sx * 0.68, 0.66), (sx * 0.68, 1.15), (sx * 0.84, 1.15)][::(-sx)],
                 z - 0.02, 0.05, "brass")
        rot = (lambda v: v) if f == 0 else (lambda v: Vector((-v.x, v.y, -v.z)))
        merge_into(p, q, rot)
    # 옆면 청동 모서리 쇠
    for sx in (-1, 1):
        p.box(sx * 0.82 - 0.05, sx * 0.82 + 0.05, 0.5, 1.15, -T2 - 0.03, T2 + 0.03, "brass")
    return p.finish()


def bridge_arch():
    """떠 있는 다리 밑 아치 (길이 11.6 x 폭 1.8 기준, 다리 밑면 y=0 에서 아래로). 쐐기돌 아치 + 가운데 이맛돌 문장판"""
    p = Piece("bridge_arch")
    L, W = 11.6, 1.8
    n = 15
    rise = 0.9           # 가운데 두께
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        x0, x1 = -L / 2 + L * t0 + 0.015, -L / 2 + L * t1 - 0.015
        def depth(t):
            return 0.22 + rise * (1 - (2 * t - 1) ** 2) * 0.0 + rise * (abs(2 * t - 1) ** 2.2)
        # 끝으로 갈수록 두꺼운 아치 (가운데가 가장 얇다 = 아치 모양)
        d0, d1 = depth(t0), depth(t1)
        m = "stone2" if i % 2 else "stone"
        if i == n // 2:
            m = "slate"
        prof_z = (-W / 2 + 0.06, W / 2 - 0.06)
        a = [p.bm.verts.new(G((x, y, z))) for (x, y) in ((x0, 0.0), (x1, 0.0), (x1, -d1), (x0, -d0)) for z in (prof_z[0],)]
        b = [p.bm.verts.new(G((x, y, z))) for (x, y) in ((x0, 0.0), (x1, 0.0), (x1, -d1), (x0, -d0)) for z in (prof_z[1],)]
        for k in range(4):
            j = (k + 1) % 4
            p.face([a[k], a[j], b[j], b[k]], m, False)
        p.face(list(reversed(a)), m, False)
        p.face(b, m, False)
    # 양옆 처마 줄 (다리 옆면 아래)
    for sz in (-1, 1):
        p.box(-L / 2, L / 2, -0.12, 0.0, sz * (W / 2) - 0.08, sz * (W / 2) + 0.08, "brass")
    return p.finish()


def zip_post():
    """짚라인 기둥 (높이 1 기준, 게임이 늘림): 팔각 돌기둥 + 청동 띠"""
    p = Piece("zip_post")
    oct8 = lambda r: [(math.cos(TAU * k / 8 + math.pi / 8) * r, math.sin(TAU * k / 8 + math.pi / 8) * r) for k in range(8)]
    p.loft([(0.0, oct8(0.15)), (1.0, oct8(0.12))], "stone")
    return p.finish()


def pilaster():
    """벽 기둥 1m 조각 (벽면 z=0, 폭 0.5, 0.08 튀어나옴, 가운데 세로 홈 둘)"""
    p = Piece("pilaster")
    p.box(-0.25, 0.25, 0.0, 1.0, -0.02, 0.08, "stone2")
    for x in (-0.09, 0.09):
        p.box(x - 0.03, x + 0.03, 0.0, 1.0, 0.08, 0.095, "slate")
    return p.finish()


def pilaster_cap():
    p = Piece("pilaster_cap")
    p.box(-0.29, 0.29, 0.0, 0.08, -0.02, 0.12, "brass")
    p.box(-0.33, 0.33, 0.08, 0.26, -0.02, 0.16, "stone2", bevel=0.03)
    return p.finish()


def medallion():
    """벽에 박는 둥근 문장판 (지름 0.7): 청회색 바탕, 돌 테, 청동 문장. 벽면 z=0, 가운데 원점"""
    p = Piece("medallion")
    n = 24
    ring_o = [(math.cos(TAU * k / n) * 0.36, math.sin(TAU * k / n) * 0.36) for k in range(n)]
    ring_i = [(math.cos(TAU * k / n) * 0.29, math.sin(TAU * k / n) * 0.29) for k in range(n)]
    flat(p, ring_i, -0.01, 0.04, "slate")
    for k in range(n):
        j = (k + 1) % n
        flat(p, [ring_i[k], ring_i[j], ring_o[j], ring_o[k]], -0.01, 0.08, "stone2")
    emblem(p, 0.0, 0.0, 0.03, 0.85, "brass")
    return p.finish()


def banner():
    p = Piece("banner")
    banner_on(p)
    return p.finish()


def standard():
    """경기장 가장자리 깃대: 둥근 돌 받침 + 녹청 띠 + 가는 청동 기둥 + 가로대에 매단 깃발 + 꼭지"""
    p = Piece("standard")
    p.rbox(0.32, 0.32, 0.0, 0.32, 0.18, 0.05, "stone2", steps=2)
    p.rbox(0.24, 0.24, 0.32, 0.1, 0.12, 0.02, "stone", steps=1)
    loops = [(0.42, [(math.cos(TAU * k / 12) * r, math.sin(TAU * k / 12) * r) for k in range(12)]) for r in (0.08,)]
    pole = [(y, [(math.cos(TAU * k / 12) * r, math.sin(TAU * k / 12) * r) for k in range(12)]) for (y, r) in ((0.42, 0.075), (3.9, 0.055))]
    p.loft(pole, "brass")
    for y in (0.5, 1.6):
        p.rbox(0.1, 0.1, y, 0.06, 0.1, 0.0, "teal", n=3)
    # 가로대 + 깃발 (기둥 앞으로 조금 나와서)
    import copy
    p2 = Piece("_b")
    banner_on(p2, w=0.95, length=1.75)
    bmesh.ops.translate(p2.bm, verts=p2.bm.verts, vec=G((0, 3.7, 0.0)))
    for f in p2.bm.faces:
        vs = [p.bm.verts.new(v.co) for v in f.verts]
        p.face(vs, p2.mats[f.material_index], f.smooth)
    p2.bm.free()
    # 꼭지: 작은 육각 문장 고리
    p.tube([Vector((0, 3.9, 0)), Vector((0, 4.02, 0))], [0.05, 0.03], "brass", seg=8)
    ring = [Vector((math.cos(TAU * i / 6 + math.pi / 6) * 0.12, 4.16 + math.sin(TAU * i / 6 + math.pi / 6) * 0.12, 0)) for i in range(7)]
    p.tube(ring, 0.018, "brass", seg=5)
    return p.finish()


# ================================================================ 특색: 용 기둥·깨진 돌·용머리 낙수받이

def gx(v):
    """블렌더 좌표 → 게임 좌표"""
    return Vector((v.x, v.z, -v.y))


def merge_into(p, p2, T):
    """p2 조각을 T(게임 점 → 게임 점)로 옮겨 p 에 붙인다"""
    for f in p2.bm.faces:
        vs = [p.bm.verts.new(G(T(gx(v.co)))) for v in f.verts]
        p.face(vs, p2.mats[f.material_index], f.smooth)
    p2.bm.free()


def sweep(p, rings, m, cap0=True, cap1=True, smooth=True):
    """게임 좌표 점 고리들을 이어 붙인다"""
    R = [[p.bm.verts.new(G(v)) for v in ring] for ring in rings]
    n = len(R[0])
    for a, b in zip(R, R[1:]):
        for i in range(n):
            j = (i + 1) % n
            p.face([a[i], a[j], b[j], b[i]], m, smooth)
    if cap0:
        p.face(list(reversed(R[0])), m)
    if cap1:
        p.face(R[-1], m)


def ptube(p, path, radii, m, seg=10, flat_y=1.0):
    """뒤틀림 없는 관 (평행 이동 틀). path: 게임 좌표 Vector 들"""
    n = len(path)
    tans = [(path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized() for i in range(n)]
    ref = Vector((1, 0, 0)) if abs(tans[0].x) < 0.9 else Vector((0, 0, 1))
    e1 = tans[0].cross(ref).normalized()
    rings = []
    for i in range(n):
        if i > 0:
            e1 = (e1 - tans[i] * e1.dot(tans[i])).normalized()
        e2 = tans[i].cross(e1).normalized()
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        rings.append([path[i] + (e1 * math.cos(TAU * k / seg) + e2 * math.sin(TAU * k / seg) * flat_y) * r for k in range(seg)])
    sweep(p, rings, m)


def fin(p, a, b, c, t, m):
    """세모 지느러미 (두께 t)"""
    nrm = (b - a).cross(c - a).normalized() * (t / 2)
    sweep(p, [[a - nrm, b - nrm, c - nrm], [a + nrm, b + nrm, c + nrm]], m, smooth=False)


def cutter_box(center, size, rot):
    """돌을 깨는 깎개 (게임 좌표 상자, rot: 게임 축 기준 회전 (x, y, z) 라디안)"""
    bm = bmesh.new()
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    R = Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[0], 3, 'X') @ Matrix.Rotation(rot[2], 3, 'Z')
    vs = []
    for sx, sy, sz in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
        vs.append(bm.verts.new(G(Vector(center) + R @ Vector((sx * hx, sy * hy, sz * hz)))))
    for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cutter")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("cutter", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


class Rng:
    """씨앗 고정 난수 (모양이 매번 같게)"""
    def __init__(self, seed):
        self.s = seed & 0xffffffff

    def f(self, a=0.0, b=1.0):
        self.s = (self.s * 1664525 + 1013904223) & 0xffffffff
        return a + (b - a) * (self.s / 4294967296.0)


OCT = Piece.rsq(HW - 0.04, HW - 0.04, RV, 1)    # 기둥몸 단면 (x, z)


def surf_r(th):
    """기둥몸 가운데에서 각도 th 방향으로 겉면까지 거리"""
    dx, dz = math.cos(th), math.sin(th)
    best = 9.0
    for i in range(len(OCT)):
        (ax, az), (bx, bz) = OCT[i], OCT[(i + 1) % len(OCT)]
        ex, ez = bx - ax, bz - az
        den = dx * ez - dz * ex
        if abs(den) < 1e-9:
            continue
        s = (ax * ez - az * ex) / den
        u = (ax * dz - az * dx) / den
        if s > 0 and -1e-6 <= u <= 1 + 1e-6:
            best = min(best, s)
    return best


def chip_cutters(p, rng, y0, y1, n_chips, crack=True):
    """기둥몸 모서리(팔각 꺾임)와 이음매가 떨어져 나간 자국 + 가는 금"""
    for _ in range(n_chips):
        k = int(rng.f(0, len(OCT)))
        x, z = OCT[k]
        y = rng.f(y0, y1)
        if rng.f() < 0.35:
            y = y1 - rng.f(0.0, 0.06) if rng.f() < 0.5 else y0 + rng.f(0.0, 0.06)   # 이음매 모서리
        s = rng.f(0.2, 0.34)
        p.cut(cutter_box((x * 1.02, y, z * 1.02), (s, s * rng.f(0.7, 1.3), s), (rng.f(0, 3), rng.f(0, 3), rng.f(0, 3))))
    if crack:
        f = int(rng.f(0, 4))
        d = Vector((math.cos(f * math.pi / 2), 0, math.sin(f * math.pi / 2)))
        along = Vector((-d.z, 0, d.x))
        c = d * (HW - 0.04) + along * rng.f(-0.35, 0.35)
        yc = rng.f(y0 + 0.3, y1 - 0.3)
        for j in range(2):
            ang = rng.f(0.5, 1.1) * (1 if j == 0 else -1)
            off = Vector((0, 0.14 * j, 0)) + along * (0.06 * j)
            p.cut(cutter_box((c.x + off.x, yc + off.y, c.z + off.z), (0.02, 0.36, 0.09), (0, math.atan2(d.x, d.z), ang)))


def col_shaft_worn(name, m, seed):
    """세월에 깨진 기둥몸 조각: 홈은 그대로, 모서리·이음매 조각이 떨어져 나가고 금이 갔다"""
    p = Piece(name)
    p.rbox(HW - 0.04, HW - 0.04, 0.0, 1.0, RV, 0.035, m, steps=2, n=1)
    flat = HW - 0.04 - RV
    for f in range(4):
        d = Vector((math.cos(f * math.pi / 2), 0, math.sin(f * math.pi / 2)))
        along = Vector((-d.z, 0, d.x))
        for k in (-1, 0, 1):
            c = d * (HW - 0.04 + 0.04) + along * (k * flat * 0.62)
            p.cut(cutter_cyl(c.x, c.z, -0.05, 1.05, 0.11, seg=12))
    chip_cutters(p, Rng(seed), 0.0, 1.0, 3, crack=seed % 2 == 1)
    return p.finish()


def quoin_worn(name, seed):
    """귀돌 (모서리가 떨어져 나간 것)"""
    p = Piece(name)
    out = 0.035
    p.box(-0.72, out, 0.02, 0.48, -0.36, out, "stone2", bevel=0.035)
    p.box(-0.36, out, 0.52, 0.98, -0.72, out, "stone2", bevel=0.035)
    rng = Rng(seed)
    for _ in range(2):
        y = rng.f(0.05, 0.95)
        s = rng.f(0.12, 0.2)
        p.cut(cutter_box((out, y, out), (s, s, s), (rng.f(0, 3), rng.f(0, 3), rng.f(0, 3))))
    return p.finish()


def dragon_head(p, T, s=1.0):
    """용머리 (우리 그림체: 굵은 덩어리 + 뿔·수염·갈기). 머리 틀: x 오른쪽, y 위, z 앞 (뒤통수가 원점).
    T: 머리 틀 점 → 게임 점"""
    h = Piece("_h")
    def ring(z, hx, hy, yc, r=0.7, n=2):
        return [Vector((a, yc + b, z)) * s for (a, b) in Piece.rsq(hx, hy, min(hx, hy) * r, n)]
    # 윗머리 + 주둥이 (이마가 불룩, 콧등이 낮아지며 길게)
    secs = [(-0.06, 0.13, 0.13, 0.0), (0.06, 0.19, 0.17, 0.02), (0.18, 0.2, 0.16, 0.04), (0.3, 0.16, 0.11, 0.01),
            (0.44, 0.135, 0.085, -0.01), (0.56, 0.125, 0.08, -0.01), (0.64, 0.1, 0.06, -0.02)]
    sweep(h, [ring(*c) for c in secs], "brass")
    # 콧구멍 혹
    for sx in (-1, 1):
        ptube(h, [Vector((sx * 0.07, 0.05, 0.56)) * s, Vector((sx * 0.075, 0.075, 0.6)) * s, Vector((sx * 0.07, 0.06, 0.65)) * s],
              [0.02 * s, 0.035 * s, 0.015 * s], "brass", seg=6)
    # 아래턱 (살짝 벌림)
    jaw = Piece("_j")
    jsecs = [(0.02, 0.14, 0.05, -0.12), (0.2, 0.13, 0.05, -0.14), (0.4, 0.105, 0.04, -0.15), (0.57, 0.08, 0.03, -0.13)]
    sweep(jaw, [ring(*c, r=0.6) for c in jsecs], "brass")
    # 이빨 (상아빛 송곳니)
    for sx in (-1, 1):
        ptube(jaw, [Vector((sx * 0.07, -0.11, 0.5)) * s, Vector((sx * 0.07, -0.04, 0.52)) * s], [0.022 * s, 0.003], "stone", seg=5)
    a = math.radians(-16)
    pivot = Vector((0, -0.08, 0.02)) * s
    def open_jaw(v):
        q = v - pivot
        return pivot + Vector((q.x, q.y * math.cos(a) - q.z * math.sin(a), q.y * math.sin(a) + q.z * math.cos(a)))
    merge_into(h, jaw, open_jaw)
    # 입 속 (어두운 판)
    sweep(h, [[Vector((x, -0.09, z)) * s for (x, z) in ((-0.09, 0.05), (0.09, 0.05), (0.07, 0.5), (-0.07, 0.5))],
              [Vector((x, -0.06, z)) * s for (x, z) in ((-0.09, 0.05), (0.09, 0.05), (0.07, 0.5), (-0.07, 0.5))]], "window", smooth=False)
    for sx in (-1, 1):
        # 눈두덩 + 눈
        ptube(h, [Vector((sx * 0.1, 0.15, 0.08)) * s, Vector((sx * 0.17, 0.15, 0.2)) * s, Vector((sx * 0.15, 0.11, 0.32)) * s],
              [0.02 * s, 0.05 * s, 0.02 * s], "brass", seg=6)
        ptube(h, [Vector((sx * 0.15, 0.08, 0.22)) * s, Vector((sx * 0.19, 0.085, 0.235)) * s], [0.038 * s, 0.02 * s], "window", seg=8)
        # 뿔: 뒤로 휘어 올라감 (상아)
        horn = [Vector((sx * (0.1 + 0.08 * t), 0.14 + 0.2 * t + 0.12 * t * t, 0.04 - 0.5 * t + 0.12 * t * t * t)) * s for t in [i / 7 for i in range(8)]]
        ptube(h, horn, [0.055 * s * (1 - 0.85 * i / 7) for i in range(8)], "stone", seg=7)
        # 수염: 주둥이 옆에서 뒤로 물결치며
        wh = [Vector((sx * (0.12 + 0.25 * t), -0.02 - 0.1 * t + 0.05 * math.sin(t * 7), 0.52 - 0.55 * t)) * s for t in [i / 9 for i in range(10)]]
        ptube(h, wh, [0.02 * s * (1 - 0.8 * i / 9) for i in range(10)], "brass", seg=5)
        # 볼 갈기 (녹청 지느러미)
        for k in range(3):
            base = Vector((sx * 0.17, 0.02 - k * 0.06, 0.06 - k * 0.03)) * s
            fin(h, base, base + Vector((0, 0.05, 0.08)) * s, base + Vector((sx * 0.14, 0.02 - k * 0.04, -0.2)) * s, 0.02 * s, "teal")
    # 정수리 갈기
    for k in range(4):
        base = Vector((0, 0.17 - k * 0.03, 0.12 - k * 0.12)) * s
        fin(h, base, base + Vector((0, -0.04, -0.1)) * s, base + Vector((0, 0.14 - k * 0.02, -0.16)) * s, 0.025 * s, "teal")
    merge_into(p, h, T)


def dragon_pillar(levels):
    """기둥몸을 감고 오르는 청동 용 (기둥몸 levels 조각 높이, 1 조각 = 1m 기준).
    꼬리는 주춧돌 위, 몸은 (+X,+Z) 모서리를 물결치며 타고 올라, 기둥머리 밑에서 바깥(대각선)으로 고개를 내민다."""
    p = Piece("dragon_%d" % levels)
    y0, y1 = 0.15, levels - 0.85
    waves = max(1.0, levels * 0.32)
    A = 0.5
    n = int((y1 - y0) * 16) + 2
    path, radii, ths = [], [], []
    for i in range(n):
        t = i / (n - 1)
        th = math.pi / 4 + A * math.sin(waves * math.pi * (1 - t)) * min(1.0, (1 - t) * 6)
        rb = 0.05 + 0.2 * min(1.0, t / 0.3) ** 0.8
        if t > 0.92:
            rb = 0.25 - (t - 0.92) * 0.5
        R = surf_r(th) + rb * 0.72
        path.append(Vector((math.cos(th) * R, y0 + (y1 - y0) * t, math.sin(th) * R)))
        radii.append(rb)
        ths.append(th)
    # 목: 겉면에서 바깥 위로 나와 앞으로 숙인다
    diag = Vector((1, 0, 1)).normalized()
    end = path[-1]
    neck = [end + diag * (0.14 * k) + Vector((0, 0.08 * k - 0.008 * k * k, 0)) for k in range(1, 5)]
    path += neck
    radii += [0.22 - 0.008 * k for k in range(1, 5)]
    ptube(p, path, radii, "brass", seg=10, flat_y=1.0)
    # 등지느러미 (녹청, 꼬리 쪽으로 누움)
    for i in range(3, n - 2, 3):
        P = path[i]
        o = Vector((math.cos(ths[i]), 0, math.sin(ths[i])))
        tg = (path[i + 1] - path[i - 1]).normalized()
        rb = radii[i]
        a = P + o * rb * 0.75 - tg * 0.07
        b = P + o * rb * 0.75 + tg * 0.07
        c = P + o * (rb + 0.08 + 0.1 * min(1.0, rb / 0.22)) - tg * 0.16
        fin(p, a, b, c, 0.03, "teal")
    # 다리 넷: 앞다리(위)·뒷다리(아래), 발가락 셋이 기둥을 움켜쥔다
    for tl in (0.38, 0.8):
        i = int(tl * (n - 1))
        P, th, rb = path[i], ths[i], radii[i]
        o = Vector((math.cos(th), 0, math.sin(th)))
        for sgn in (-1, 1):
            th_f = th + sgn * 0.42
            Rf = surf_r(th_f)
            of = Vector((math.cos(th_f), 0, math.sin(th_f)))
            foot = of * (Rf + 0.06) + Vector((0, P.y - 0.22, 0))
            knee = P.lerp(foot, 0.5) + o * 0.24 + Vector((0, 0.12, 0))
            ptube(p, [P, knee, foot], [rb * 0.55, 0.085, 0.065], "brass", seg=7)
            side = Vector((0, 1, 0)).cross(of).normalized()
            for c in (-1, 0, 1):
                tip = foot + side * (0.1 * c) + Vector((0, -0.15, 0)) - of * 0.03
                ptube(p, [foot, foot.lerp(tip, 0.5) + of * 0.05, tip], [0.035, 0.026, 0.005], "stone", seg=5)
    # 꼬리 끝 술 (녹청)
    tp = path[0]
    o0 = Vector((math.cos(ths[0]), 0, math.sin(ths[0])))
    for k in range(3):
        fin(p, tp, tp + Vector((0, 0.06, 0)) + o0 * 0.03, tp + Vector((0, -0.06 + 0.06 * k, 0)) + Vector((-o0.z, 0, o0.x)) * (0.18 - 0.03 * k) + o0 * 0.05, 0.02, "teal")
    # 머리: 목 끝에서 바깥 대각선을 보며 조금 숙임
    hp = path[-1]
    fwd = (diag * math.cos(math.radians(-22)) + Vector((0, math.sin(math.radians(-22)), 0))).normalized()
    right = Vector((0, 1, 0)).cross(fwd).normalized() * -1
    up = fwd.cross(right).normalized() * -1
    if up.y < 0:
        up = -up
    right = up.cross(fwd).normalized()
    dragon_head(p, lambda v: hp + right * v.x + up * v.y + fwd * v.z, 1.45)
    # 용 몸은 판 이음매 없는 매끈한 청동 (리벳 판 무늬는 기둥 띠·장식에만)
    p.mats = ["brass_plain" if m == "brass" else m for m in p.mats]
    return p.finish()


def lantern():
    """돌등 (높이 1.75): 네모 받침 → 팔각 기둥 → 청동 띠 → 등집(네 면 옥빛 창) → 끝이 들린 지붕 → 꼭지 구슬"""
    p = Piece("lantern")
    p.rbox(0.36, 0.36, 0.0, 0.16, 0.06, 0.03, "slate", steps=1, n=2)
    p.rbox(0.28, 0.28, 0.16, 0.12, 0.05, 0.03, "stone2", steps=1, n=2)
    oc = lambda r: [(math.cos(TAU * k / 8 + math.pi / 8) * r, math.sin(TAU * k / 8 + math.pi / 8) * r) for k in range(8)]
    p.loft([(0.28, oc(0.15)), (0.86, oc(0.12))], "stone")
    p.loft([(0.78, oc(0.14)), (0.84, oc(0.14))], "brass")
    p.rbox(0.3, 0.3, 0.86, 0.1, 0.04, 0.02, "stone2", steps=1, n=2)
    # 등집: 네 기둥 + 가운데 옥빛
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(sx * 0.22 - 0.045, sx * 0.22 + 0.045, 0.96, 1.3, sz * 0.22 - 0.045, sz * 0.22 + 0.045, "stone")
    p.box(-0.18, 0.18, 0.98, 1.28, -0.18, 0.18, "jade_glow")
    for sx in (-1, 1):
        p.box(-0.01, 0.01, 0.98, 1.28, sx * 0.18, sx * 0.2, "stone")
        p.box(sx * 0.18, sx * 0.2, 0.98, 1.28, -0.01, 0.01, "stone")
    # 지붕: 아래가 넓고 끝이 살짝 들린 네모 지붕
    loops = []
    for i, (y, r, cr) in enumerate(((1.3, 0.34, 0.05), (1.36, 0.42, 0.06), (1.4, 0.38, 0.05), (1.52, 0.2, 0.04), (1.58, 0.08, 0.03))):
        loops.append((y, Piece.rsq(r, r, cr, 2)))
    p.loft(loops, "stone")
    for sx in (-1, 1):
        for sz in (-1, 1):
            d = Vector((sx, 0, sz)).normalized()
            base = d * 0.48 + Vector((0, 1.36, 0))
            ptube(p, [base - d * 0.12, base, base + d * 0.04 + Vector((0, 0.07, 0))], [0.035, 0.03, 0.015], "stone", seg=5)
    ptube(p, [Vector((0, 1.56, 0)), Vector((0, 1.64, 0)), Vector((0, 1.72, 0)), Vector((0, 1.76, 0))], [0.05, 0.075, 0.05, 0.01], "brass", seg=8)
    return p.finish()


def bell_shrine():
    """종 사당 (폭 2, 높이 2.6): 돌 받침, 짙은 돌 굽 위 나무 기둥 둘, 청회색 기와 맞배지붕(끝이 들림), 녹청 종"""
    p = Piece("bell_shrine")
    p.rbox(1.05, 0.62, 0.0, 0.18, 0.06, 0.03, "stone2", steps=1, n=2)
    for sx in (-1, 1):
        x = sx * 0.78
        p.rbox(0.15, 0.15, 0.18, 0.3, 0.03, 0.02, "slate", steps=1, n=1, cx=x)
        p.box(x - 0.09, x + 0.09, 0.48, 2.05, -0.09, 0.09, "wood")
    p.box(-0.95, 0.95, 1.92, 2.06, -0.1, 0.1, "wood")
    p.box(-0.86, 0.86, 1.62, 1.7, -0.06, 0.06, "wood_dark")
    # 맞배지붕: 용마루 x 축, 두 경사면 (기와 줄), 처마 끝 들림
    ridge = 2.62
    for sz in (-1, 1):
        for k in range(6):
            x0 = -1.18 + k * (2.36 / 6)
            x1 = x0 + 2.36 / 6 - 0.02
            lift = 0.08 if k in (0, 5) else 0.0
            prof = [(sz * 0.02, ridge), (sz * 0.78, 2.08 + lift), (sz * 0.8, 2.0 + lift), (sz * 0.02, ridge - 0.1)]
            if sz < 0:
                prof = list(reversed(prof))
            p.prism([(z, y) for (z, y) in prof], x0, x1, "slate")
    p.box(-1.22, 1.22, ridge - 0.04, ridge + 0.08, -0.07, 0.07, "stone2")
    for sx in (-1, 1):
        ptube(p, [Vector((sx * 1.1, ridge + 0.04, 0)), Vector((sx * 1.26, ridge + 0.1, 0)), Vector((sx * 1.3, ridge + 0.22, 0))], [0.06, 0.05, 0.02], "stone2", seg=6)
    # 종: 고리 + 종 몸 (아래로 벌어짐) + 입술
    ptube(p, [Vector((0, 1.7, 0)), Vector((0, 1.58, 0))], 0.025, "brass", seg=6)
    loops = []
    for (y, r) in ((1.56, 0.1), (1.5, 0.2), (1.3, 0.25), (1.1, 0.3), (1.02, 0.36), (0.98, 0.36)):
        loops.append((y, [(math.cos(TAU * k / 16) * r, math.sin(TAU * k / 16) * r) for k in range(16)]))
    p.loft(list(reversed(loops)), "verdigris")
    p.loft([(1.12, [(math.cos(TAU * k / 16) * 0.31, math.sin(TAU * k / 16) * 0.31) for k in range(16)]),
            (1.16, [(math.cos(TAU * k / 16) * 0.31, math.sin(TAU * k / 16) * 0.31) for k in range(16)])], "brass")
    return p.finish()


def ruin_wall():
    """무너진 낮은 담 (길이 2, 벽면 z=0, 깊이 0.5, x 를 따라): 짙은 돌 밑줄 + 엇갈려 쌓다 무너진 돌 + 이끼"""
    p = Piece("ruin_wall")
    rng = Rng(77)
    p.box(-1.0, 1.0, 0.0, 0.3, -0.25, 0.25, "slate", bevel=0.03)
    heights = [3, 2, 2, 1, 1, 0]
    x = -1.0
    for col in range(6):
        w = 2.0 / 6
        for row in range(heights[col]):
            y0 = 0.32 + row * 0.26
            off = (w * 0.5 if row % 2 else 0.0) if col < 5 else 0.0
            xa = x + (0.0 if row % 2 == 0 else -w * 0.4)
            xb = xa + w - 0.02 + (w * 0.4 if row % 2 else 0.0)
            xa, xb = max(xa, -1.0), min(xb, 1.0)
            tilt = rng.f(-0.02, 0.02)
            p.box(xa, xb, y0 + tilt, y0 + 0.24, -0.23 + rng.f(-0.02, 0.02), 0.23 + rng.f(-0.02, 0.02), "stone2" if (col + row) % 3 else "stone", bevel=0.03)
        x += w
    # 끝에 크게 남은 돌기둥 하나 + 떨어진 돌
    p.box(-1.0, -0.62, 0.3, 1.25, -0.26, 0.26, "stone", bevel=0.04)
    p.cut(cutter_box((-0.62, 1.25, 0.0), (0.5, 0.4, 0.7), (0.0, 0.0, 0.6)))
    p.box(0.95, 1.33, 0.0, 0.2, 0.2, 0.55, "stone2", bevel=0.03)
    # 이끼 (밑줄 위, 돌 틈)
    for (xx, zz, ww) in ((-0.2, 0.24, 0.5), (0.5, -0.24, 0.4), (-0.75, 0.27, 0.25)):
        p.box(xx - ww / 2, xx + ww / 2, 0.29, 0.34, zz - 0.04, zz + 0.04, "moss", bevel=0.015)
    return p.finish()


def gargoyle():
    """건물 위 모서리의 용머리 낙수받이: 귀돌 모서리가 원점, 바깥 대각선이 +Z (게임이 대각선 방향으로 돌림)"""
    p = Piece("gargoyle")
    # 받침 돌 (까치발)
    prof = [(-0.05, 0.0), (0.32, 0.0), (0.32, -0.08)]
    for i in range(1, 6):
        a = math.pi / 2 * i / 5
        prof.append((0.32 - math.sin(a) * 0.37, -0.08 - (1 - math.cos(a)) * 0.3))
    prof.append((-0.05, -0.38))
    p.prism(prof, -0.13, 0.13, "stone2", smooth=True)
    p.box(-0.15, 0.15, 0.0, 0.05, -0.05, 0.36, "brass")
    # 목 + 머리
    ptube(p, [Vector((0, 0.13, 0.0)), Vector((0, 0.16, 0.18)), Vector((0, 0.15, 0.32))], [0.11, 0.1, 0.09], "brass", seg=8)
    fwd = Vector((0, -math.sin(math.radians(20)), math.cos(math.radians(20))))
    up = Vector((0, math.cos(math.radians(20)), math.sin(math.radians(20))))
    hp = Vector((0, 0.16, 0.28))
    dragon_head(p, lambda v: hp + Vector((1, 0, 0)) * v.x + up * v.y + fwd * v.z, 0.62)
    p.mats = ["brass_plain" if m == "brass" else m for m in p.mats]
    return p.finish()


# ================================================================ 움직이는 장치 (A 맵을 더 역동적으로)

def ferry():
    """떠다니는 돌판 (윗면 y=0, 2.6 x 2.6): 팔각 돌판 + 청동 테 + 녹청 육각 상감, 밑은 뾰족한 바위 덩어리 + 옥빛 등"""
    p = Piece("ferry")
    oc = lambda r: Piece.rsq(r, r, r * 0.42, 1)
    p.loft([(-0.42, oc(1.22)), (-0.06, oc(1.3)), (0.0, oc(1.27))], "stone")
    p.loft([(-0.5, oc(1.24)), (-0.4, oc(1.34)), (-0.3, oc(1.34)), (-0.26, oc(1.3))], "brass")
    # 윗면 녹청 육각 (얇게 올림)
    for k in range(6):
        a0 = TAU * k / 6
        a1 = TAU * (k + 1) / 6
        ri, ro = 0.62, 0.74
        pts = [(math.cos(a0) * ri, math.sin(a0) * ri), (math.cos(a1) * ri, math.sin(a1) * ri),
               (math.cos(a1) * ro, math.sin(a1) * ro), (math.cos(a0) * ro, math.sin(a0) * ro)]
        p.loft([(-0.01, pts), (0.012, pts)], "verdigris")
    # 밑: 거꾸로 선 바위 (들쭉날쭉한 팔각 고리를 좁혀 가며)
    rng = Rng(5)
    loops = []
    for i, (y, r) in enumerate(((-0.42, 1.18), (-0.9, 0.95), (-1.5, 0.62), (-2.1, 0.3), (-2.5, 0.08))):
        pts = []
        for k in range(10):
            a = TAU * k / 10 + i * 0.2
            rr = r * rng.f(0.8, 1.1)
            pts.append((math.cos(a) * rr, math.sin(a) * rr))
        loops.append((y, pts))
    p.loft(list(reversed(loops)), "slate")
    # 밑에 매단 옥빛 등
    ptube(p, [Vector((0.0, -2.45, 0.0)), Vector((0.0, -2.75, 0.0))], 0.02, "brass", seg=5)
    p.rbox(0.13, 0.13, -3.05, 0.3, 0.04, 0.03, "jade_glow", steps=1, n=2)
    p.rbox(0.17, 0.17, -2.79, 0.06, 0.03, 0.0, "brass", n=2)
    return p.finish()


def sky_ring_outer():
    """하늘 고리 바깥 테 (반지름 4.6, 굵기 0.34, 가운데 원점): 청동 관 + 돌 마디 여덟 (사슬 거는 곳)"""
    p = Piece("sky_ring_outer")
    R = 4.6
    n = 64
    path = [Vector((math.cos(TAU * k / n) * R, 0, math.sin(TAU * k / n) * R)) for k in range(n + 1)]
    ptube(p, path, 0.2, "brass", seg=10)
    for k in range(8):
        a = TAU * k / 8 + math.pi / 8
        c = Vector((math.cos(a) * R, 0, math.sin(a) * R))
        t = Vector((-math.sin(a), 0, math.cos(a)))
        ptube(p, [c - t * 0.32, c - t * 0.25, c + t * 0.25, c + t * 0.32], [0.24, 0.32, 0.32, 0.24], "stone", seg=8)
    return p.finish()


def sky_ring_inner():
    """하늘 고리 안쪽 (돈다): 녹청 육각별 두 겹 + 가운데 결속 고리와 칼 문장"""
    p = Piece("sky_ring_inner")
    for t, r, m in ((0, 4.1, "verdigris"), (1, 4.1, "brass")):
        pts = []
        for k in range(3):
            a = TAU * k / 3 + t * math.pi / 3
            pts.append(Vector((math.cos(a) * r, 0, math.sin(a) * r)))
        for k in range(3):
            a, b = pts[k], pts[(k + 1) % 3]
            ptube(p, [a, a.lerp(b, 0.5), b], 0.09, m, seg=6)
    # 가운데 육각 고리 (서 있음, 위아래로 보이게) + 칼날
    hexr = [Vector((math.cos(TAU * k / 6 + math.pi / 6) * 1.1, math.sin(TAU * k / 6 + math.pi / 6) * 1.1, 0)) for k in range(7)]
    ptube(p, hexr, 0.13, "brass", seg=8)
    blade = [(0, -1.7), (0.16, -0.3), (0.12, 1.4), (0, 1.75), (-0.12, 1.4), (-0.16, -0.3)]
    flat(p, list(blade), -0.04, 0.08, "stone")
    for k in range(6):
        a = TAU * k / 6
        ptube(p, [Vector((math.cos(a) * 1.0, 0, math.sin(a) * 1.0)), Vector((math.cos(a) * 2.2, 0, math.sin(a) * 2.2))], 0.05, "brass", seg=5)
    return p.finish()


def chain():
    """사슬 1m (아래 y=0 → 위 y=1): 고리 다섯이 엇갈려 이어짐"""
    p = Piece("chain")
    for k in range(5):
        y = 0.1 + k * 0.2
        rot = (k % 2) * math.pi / 2
        pts = []
        for i in range(13):
            a = TAU * i / 12
            x = math.cos(a) * 0.06
            yy = y + math.sin(a) * 0.11
            pts.append(Vector((x * math.cos(rot), yy, x * math.sin(rot))))
        ptube(p, pts, 0.018, "brass", seg=5)
    return p.finish()


def wind_vent():
    """바람 기둥 받침 (반지름 1.7, 윗면 y=0.12): 청회색 둥근 단, 청동 테, 바람 구멍 살, 가운데 녹청 육각"""
    p = Piece("wind_vent")
    circ = lambda r, n=24: [(math.cos(TAU * k / n) * r, math.sin(TAU * k / n) * r) for k in range(n)]
    p.loft([(-0.05, circ(1.75)), (0.06, circ(1.7)), (0.1, circ(1.6))], "slate")
    p.loft([(0.06, circ(1.66)), (0.12, circ(1.66))], "brass")
    p.loft([(0.06, circ(1.42)), (0.1, circ(1.42))], "window")
    for k in range(12):
        a = TAU * k / 12
        d = Vector((math.cos(a), 0, math.sin(a)))
        t = Vector((-d.z, 0, d.x))
        a0 = d * 0.5 + Vector((0, 0.1, 0))
        a1 = d * 1.42 + t * 0.25 + Vector((0, 0.1, 0))
        ptube(p, [a0, a0.lerp(a1, 0.5) + Vector((0, 0.02, 0)), a1], 0.04, "brass", seg=5)
    hexp = [(math.cos(TAU * k / 6) * 0.5, math.sin(TAU * k / 6) * 0.5) for k in range(6)]
    p.loft([(0.06, hexp), (0.16, hexp)], "verdigris")
    return p.finish()



def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [col_base(), col_shaft(), col_shaft("col_shaft_dark", "slate"), col_band().finish(), col_cap(), cornice(), base_mold(), quoin(), window(), door(), banner(), standard(), medallion(), stele(), bridge_arch(), zip_post(), pilaster(), pilaster_cap(), gargoyle(), plaque(), lantern(), bell_shrine(), ruin_wall(), ferry(), sky_ring_outer(), sky_ring_inner(), chain(), wind_vent()]
    for k in range(3):
        obs.append(col_shaft_worn("col_shaft_w%d" % k, "stone", 11 + k * 7))
        obs.append(col_shaft_worn("col_shaft_dark_w%d" % k, "slate", 53 + k * 5))
    for k in range(2):
        obs.append(quoin_worn("quoin_w%d" % k, 90 + k * 13))
    for lv in range(3, 11):
        obs.append(dragon_pillar(lv))
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    path = os.path.join(out_dir, "sky_ruins.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":   # 다른 조각 스크립트(make_harbor.py 등)가 도우미만 가져다 쓸 수 있게
    main()
