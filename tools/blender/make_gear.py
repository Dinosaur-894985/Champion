"""옷 단단한 장식 모델 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

디자인 (2026-12-15 Aicron 옷·장식 시안을 참고해 다시 그림, 시안 그림은 게임에 넣지 않는다):
- 무기와 같은 결속 디자인: 상아(ivory) 판 · 청동(brass) 테 · 캐릭터 색으로 빛나는 육각 보석(gem).
- 옷마다 어깨 갑옷과 몸통 장식:
  하늘 근위대 = 큰 상아 어깨 갑옷 + 작은 날개 + 가슴 결속 보석 + 허리 버클
  질풍       = 겹친 색 판 어깨 + 깃털 날개 + 목 깃 고리
  노을 순례자 = 두드린 청동 어깨 + 감은 천·가죽 끈 + 가슴 끈·등 짐말이·수정 목걸이·허리 등불
  수정 기갑   = 두꺼운 기계 어깨 + 등 동력통(수정 셋) + 가슴 핵 + 무릎 보석
- 장신구: 망토 = 청동 브로치 둘 + 어깨 너머 사슬, 목도리 = 보석 핀, 허리 천 = 가죽 띠 + 청동 버클·고리.

몸 모양(assets/characters/Superhero_Male.glb)을 읽어 몸 겉면에서 띄워 맞춘다 (몸을 뚫지 않게).
좌표는 몸 모델의 기준 자세(T 자세) 공간 = 게임 좌표(앞 +Z, 위 +Y, 왼팔 +X). 양쪽 조각은 한 메시에 같이 넣고,
게임(scripts/combat/outfit_hard.gd)이 x 부호로 왼쪽/오른쪽 뼈를 고르고 뼈 무게를 붙인다. 여자 몸은 게임이 옮기고 줄인다.
재질 이름(ivory, brass, gem, leather, enamel, enamel_dark, graphite, steel, cloth, cream, dark, feather)은
게임이 같은 이름의 재질로 칠한다 (enamel·gem 은 캐릭터 포인트 색).

실행 (pip install bpy):
    python tools/blender/make_gear.py -- <저장소 루트> [조각,조각...]
"""
import bpy
import math
import os
import sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_weapons import Builder, V, TAU  # noqa: E402

# 모서리 깎기는 판 재질에만 (깃털·사슬·끈은 그대로 둬서 세모 수를 아낀다)
BEVEL_MATS = ("ivory", "graphite", "enamel", "enamel_dark")

BODY = None   # 남자 몸 BVH (게임 좌표)
ARM_Y = 1.456
ARM_Z = -0.072


def load_body(root):
    global BODY
    bpy.ops.import_scene.gltf(filepath=os.path.join(root, "assets", "characters", "Superhero_Male.glb"))
    verts, polys = [], []
    for ob in list(bpy.data.objects):
        if ob.type == 'MESH' and ob.name.startswith("SuperHero"):
            mw = ob.matrix_world
            for v in ob.data.vertices:
                w = mw @ v.co
                verts.append(Vector((w.x, w.z, -w.y)))
            for p in ob.data.polygons:
                polys.append(list(p.vertices))
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    BODY = BVHTree.FromPolygons(verts, polys)


def depth(origin, d, far=0.6):
    """몸 안쪽 origin 에서 d 방향으로 몸 겉면까지 거리 (없으면 0)"""
    d = Vector(d).normalized()
    hit = BODY.ray_cast(Vector(origin), d, far)
    if hit[0] is None:
        return 0.0
    # 가장 바깥 겉면까지 (팔·몸이 겹치는 곳)
    t = hit[3]
    for _ in range(3):
        o2 = Vector(origin) + d * (t + 0.002)
        h2 = BODY.ray_cast(o2, d, far)
        if h2[0] is None or h2[3] > 0.03:
            break
        t += 0.002 + h2[3]
    return t


def on_body(origin, d, off):
    """origin 에서 d 방향 겉면 + off"""
    d = Vector(d).normalized()
    return Vector(origin) + d * (depth(origin, d) + off)


def push_out(p, d, clr, step=0.004, reach=0.08):
    """p 를 d 방향으로 밀어 몸 겉면에서 clr 만큼 떨어지게 (팔 속을 지나는 방향처럼 겉면을 못 찾을 때)"""
    p0 = p = Vector(p)
    d = Vector(d).normalized()
    for _ in range(int(reach / step)):
        if clearance(p) >= clr:
            return p
        p = p + d * step
    return p0   # 8 cm 안에 못 빠져나오면 (목·머리 쪽) 그대로 둔다


def clearance(p):
    """점이 몸 겉면에서 떨어진 거리 (안쪽이면 음수)"""
    loc, nrm, _i, dist = BODY.find_nearest(Vector(p))
    if loc is None:
        return 1.0
    return (Vector(p) - loc).dot(nrm)


# ---------------------------------------------------------------- 도우미

def shell(b, P, nu, nv, thick, m, inside, rim=None, rim_r=0.0035, rim_edges=("u0", "u1", "v0", "v1"), inner_m=None):
    """두께 있는 곡면 판. P(u,v)->점 (u,v 0~1). inside(p)->판 안쪽(몸 쪽) 점. rim: 가장자리 관 재질"""
    O = [[Vector(P(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    N = [[None] * (nv + 1) for _ in range(nu + 1)]
    for i in range(nu + 1):
        for j in range(nv + 1):
            du = O[min(i + 1, nu)][j] - O[max(i - 1, 0)][j]
            dv = O[i][min(j + 1, nv)] - O[i][max(j - 1, 0)]
            n = du.cross(dv)
            if n.length < 1e-9:
                n = O[i][j] - Vector(inside(O[i][j]))
            n.normalize()
            if n.dot(O[i][j] - Vector(inside(O[i][j]))) < 0:
                n = -n
            N[i][j] = n
    I = [[O[i][j] - N[i][j] * thick for j in range(nv + 1)] for i in range(nu + 1)]
    vo = [[b.v(p) for p in row] for row in O]
    vi = [[b.v(p) for p in row] for row in I]
    im = inner_m or m
    # 감는 방향: 바깥 법선과 맞춘다
    flip = (O[1][0] - O[0][0]).cross(O[0][1] - O[0][0]).dot(N[0][0]) < 0
    for i in range(nu):
        for j in range(nv):
            q = [vo[i][j], vo[i + 1][j], vo[i + 1][j + 1], vo[i][j + 1]]
            r = [vi[i][j], vi[i][j + 1], vi[i + 1][j + 1], vi[i + 1][j]]
            if flip:
                q.reverse()
                r.reverse()
            b.face(q, m)
            b.face(r, im)
    # 옆면
    def side(seq_o, seq_i):
        for k in range(len(seq_o) - 1):
            b.face([seq_o[k], seq_o[k + 1], seq_i[k + 1], seq_i[k]], m)
    side([vo[i][0] for i in range(nu + 1)], [vi[i][0] for i in range(nu + 1)])
    side([vo[i][nv] for i in range(nu + 1)], [vi[i][nv] for i in range(nu + 1)])
    side([vo[0][j] for j in range(nv + 1)], [vi[0][j] for j in range(nv + 1)])
    side([vo[nu][j] for j in range(nv + 1)], [vi[nu][j] for j in range(nv + 1)])
    if rim:
        edges = {
            "u0": [O[0][j] - N[0][j] * thick * 0.5 for j in range(nv + 1)],
            "u1": [O[nu][j] - N[nu][j] * thick * 0.5 for j in range(nv + 1)],
            "v0": [O[i][0] - N[i][0] * thick * 0.5 for i in range(nu + 1)],
            "v1": [O[i][nv] - N[i][nv] * thick * 0.5 for i in range(nu + 1)],
        }
        for e in rim_edges:
            b.tube(edges[e], max(rim_r, thick * 0.75), rim, seg=6)
    return O, N


def surf_ribbon(b, pts, nrms, w, h, m):
    """곡면 위에 붙는 띠 (점마다 법선)"""
    k = len(pts)
    rings = []
    for i in range(k):
        t = (pts[min(i + 1, k - 1)] - pts[max(i - 1, 0)]).normalized()
        n = nrms[i]
        s = t.cross(n).normalized()
        p = pts[i]
        rings.append([p - s * w / 2 - n * h / 2, p + s * w / 2 - n * h / 2, p + s * w / 2 + n * h / 2, p - s * w / 2 + n * h / 2])
    b.loft(rings, m)


def feather(b, root, dirv, nrm, L, W, m="feather", tip_m=None, th=0.005):
    """깃털 하나: 뿌리에서 dirv 쪽으로 길이 L, 폭 W, 판 법선 nrm"""
    d = Vector(dirv).normalized()
    n = Vector(nrm).normalized()
    s = d.cross(n).normalized()
    rings = []
    K = 5
    for k in range(K + 1):
        t = k / K
        if k == K:
            rings.append([Vector(root) + d * L])
            continue
        w = W * math.sin(math.pi * (0.12 + 0.88 * t) ** 0.8) * (1.0 - 0.25 * t)
        c = Vector(root) + d * (L * t) + n * (0.012 * math.sin(math.pi * t))   # 살짝 휜다
        tt = th * (1.0 - 0.6 * t)
        # 한쪽이 더 넓은 깃 (바깥쪽 날개깃)
        rings.append([c - s * w * 0.7, c - n * tt * 0.5, c + s * w * 1.0, c + n * tt * 0.5])
    b.loft(rings, m)
    if tip_m:
        # 가운데 깃대 (빛 줄)
        path = [Vector(root) + d * (L * t) + n * (0.012 * math.sin(math.pi * t) + th * 0.45) for t in (0.05, 0.35, 0.65, 0.85)]
        b.ribbon(path, 0.0035, 0.0012, tip_m, nrm=n)


def wing(b, root, up, out, n_feathers, L0, L1, W, side, m="feather", tip_m="gem", base_m="brass"):
    """깃털 날개: root 에서 up(첫 깃)~out(끝 깃) 사이로 부채꼴. side 는 x 부호"""
    up = Vector(up).normalized()
    out = Vector(out).normalized()
    nrm = up.cross(out).normalized()
    for row, (sc, back) in enumerate(((1.0, 0.0), (0.72, 0.014))):
        for k in range(n_feathers):
            t = k / max(n_feathers - 1, 1)
            d = (up * (1 - t) + out * t).normalized()
            L = (L0 + (L1 - L0) * t) * sc
            r = Vector(root) + d * 0.01 - nrm * back
            feather(b, r, d, nrm, L, W * (0.8 + 0.4 * t) * sc, m, tip_m if row == 0 else None)
    # 뿌리 청동 덮개
    b.at(root, nrm)
    b.lathe([(-0.016, 0.0), (-0.014, 0.026), (0.0, 0.032), (0.014, 0.026), (0.016, 0.0)], base_m, seg=8)
    b.reset()
    b.badge(Vector(root) + nrm * 0.017, nrm, 0.013, 0.006)


def arm_axis(x):
    return Vector((x, ARM_Y, ARM_Z))


def arm_inside(p):
    ax = abs(p.x)
    if ax < 0.2:
        return Vector((math.copysign(0.2, p.x), ARM_Y - 0.03, ARM_Z))
    return Vector((p.x, ARM_Y, ARM_Z))


def dome_point(C, d, R, clr):
    """둥근 갑옷 겉면 점: C 에서 d 방향 R (몸 겉면보다 clr 바깥)"""
    d = Vector(d).normalized()
    r = max(R, depth(C, d, R + 0.01) + clr)
    q = Vector(C) + d * r
    if abs(q.x) > 0.25 and clearance(q) < clr * 0.8:
        # 팔 속을 따라가는 방향: 팔 축에서 바깥으로 민다
        rd = V(0, q.y - ARM_Y, q.z - ARM_Z)
        if rd.length < 0.02:
            rd = V(0, 1, 0)
        return push_out(q, rd, clr * 0.8, reach=0.16)
    return push_out(q, d, clr * 0.8)


def dome(b, side, C, pole, R, a_max, m, rim, clr=0.03, nu=8, nv=14, thick=0.008, squash=1.0, keep_top=None):
    """어깨를 덮는 둥근 갑옷: C 가운데, pole 쪽이 꼭대기, 반각 a_max. 몸 겉면보다 clr 만큼 바깥."""
    pole = Vector(pole).normalized()
    a = V(0, 0, 1) if abs(pole.z) < 0.9 else V(1, 0, 0)
    e1 = (a - pole * a.dot(pole)).normalized()
    e2 = pole.cross(e1)
    C = Vector(C)

    def P(u, v):
        al = a_max * max(u, 0.02)
        be = TAU * v
        d = (pole * math.cos(al) + (e1 * math.cos(be) * squash + e2 * math.sin(be)) * math.sin(al)).normalized()
        return dome_point(C, d, R, clr)
    # 한 바퀴 이어지게 v 를 0~1 로 두고 이음선은 같은 점
    return shell(b, P, nu, nv, thick, m, lambda p: C, rim, rim_edges=("u1",))


def band(b, side, x0, x1, th0, th1, r0, r1, m, rim, clr=0.012, nu=4, nv=14, thick=0.007, droop=0.0):
    """팔을 감는 띠 판 (어깨 아래 겹판). th: 위에서 앞(+)/뒤(-)로 잰 각 (도)"""
    s = side

    def P(u, v):
        x = (x0 + (x1 - x0) * u) * s
        th = math.radians(th0 + (th1 - th0) * v)
        d = V(0, math.cos(th), math.sin(th))
        c = arm_axis(x) + V(0, -droop * u, 0)
        r = max(r0 + (r1 - r0) * u, depth(arm_axis(x), d) + clr)
        return c + d * r
    return shell(b, P, nu, nv, thick, m, arm_inside, rim, rim_edges=("u1",))


def torso_inside(p):
    return Vector((0.0, p.y, -0.02))


def front_point(x, y, off, back=False):
    """몸통 앞(뒤) 겉면 점 + off, 그 점의 바깥 방향"""
    o = V(x * 0.4, y, -0.02)
    d = V(x, 0, -1 if back else 1).normalized()
    p = on_body(o, d, off)
    return p, d


def body_path(pts, off, axis_fn=torso_inside):
    """대략의 점들을 몸 겉면 + off 로 옮긴다 (안쪽 점에서 바깥으로 쏴서)"""
    out, nrm = [], []
    for p in pts:
        p = Vector(p)
        o = axis_fn(p)
        d = (p - o).normalized()
        q = on_body(o, d, off)
        out.append(q)
        nrm.append(d)
    return out, nrm


def chain(b, pts, m="brass", link=0.012, r=0.0022):
    """사슬: 경로를 따라 작은 고리를 번갈아 돌려 놓는다"""
    pts = [Vector(p) for p in pts]
    seg = []
    for a, c in zip(pts, pts[1:]):
        n = max(1, int((c - a).length / (link * 1.6)))
        for k in range(n):
            seg.append(a.lerp(c, k / n))
    seg.append(pts[-1])
    for k in range(len(seg) - 1):
        a, c = seg[k], seg[k + 1]
        t = (c - a).normalized()
        ref = V(0, 1, 0) if abs(t.y) < 0.9 else V(1, 0, 0)
        u = t.cross(ref).normalized()
        if k % 2:
            u = t.cross(u).normalized()
        mid = (a + c) / 2
        ring = [mid + t * math.cos(TAU * i / 5) * link * 0.55 + u * math.sin(TAU * i / 5) * link * 0.32 for i in range(5)]
        b.tube(ring + [ring[0]], r, m, seg=3, caps=False)


def pendant(b, top, length, nrm, gem_r=0.016):
    """끈에 매단 수정 (청동 모자 + 길쭉한 보석)"""
    top = Vector(top)
    bot = top + V(0, -length, 0)
    b.tube([top, bot], 0.0018, "leather", seg=4)
    b.cyl(bot.y - 0.008, bot.y, gem_r * 0.75, gem_r * 0.55, "brass", seg=6, x=bot.x, z=bot.z)
    c = bot + V(0, -0.008 - gem_r * 1.4, 0)
    b.at(c, 'y')
    b.lathe([(-gem_r * 1.5, 0.0), (-gem_r * 0.4, gem_r), (gem_r * 0.9, gem_r * 0.85), (gem_r * 1.4, 0.0)], "gem", seg=6)
    b.reset()


# ---------------------------------------------------------------- 하늘 근위대

def guard_pauldron(b):
    for s in (1, -1):
        C = V(0.235 * s, 1.43, -0.07)
        pole = V(0.42 * s, 1, 0)
        O, N = dome(b, s, C, pole, 0.158, math.radians(72), "ivory", "brass", clr=0.05, squash=1.1)
        # 아래 겹판 둘 (상아 + 청동 테)
        band(b, s, 0.31, 0.37, 84, -94, 0.108, 0.114, "ivory", "brass", clr=0.03, droop=0.012)
        band(b, s, 0.36, 0.415, 78, -88, 0.1, 0.106, "ivory", "brass", clr=0.026, droop=0.014)
        # 색 띠 (꼭대기를 앞뒤로 가로지른다)
        pts, nrm = [], []
        pd = pole.normalized()
        for k in range(13):
            be = math.radians(-70 + 140 * k / 12)
            d = (pd * math.cos(math.radians(20) + 0.0) + V(0, 0, 1) * math.sin(be) * 0.9 + V(s, -0.3, 0).normalized() * 0.35).normalized()
            d = (V(0.62 * s, math.cos(be) * 0.95, math.sin(be))).normalized()
            r = max(0.158, depth(C, d, 0.17) + 0.05)
            pts.append(push_out(C + d * r, d, 0.04) + d * 0.0045)
            nrm.append(d)
        surf_ribbon(b, pts, nrm, 0.026, 0.004, "enamel")
        surf_ribbon(b, [p + n * 0.0022 for p, n in zip(pts, nrm)], nrm, 0.007, 0.002, "brass")
        # 바깥 면 결속 보석
        d = V(s, 0.25, 0.05).normalized()
        p = dome_point(C, d, 0.158, 0.05) + d * 0.002
        b.badge(p, d, 0.024, 0.012)
        # 작은 날개 (어깨 뒤에서 위·바깥으로)
        root = C + V(-0.02 * s, 0.08, -0.125)
        wing(b, root, V(0.25 * s, 1, -0.45), V(1.0 * s, 0.05, -0.55), 6, 0.21, 0.14, 0.032, s)


def guard_crest(b):
    # 가슴 결속 보석 (흉갑 위)
    p, d = front_point(0.0, 1.35, 0.047)
    b.frame(p, d, 0.05, 0.014, 0.012, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(p + d * 0.004, d, 0.036, 0.014)
    # 보석 양옆 청동 날개 장식 (빛 줄)
    for s in (1, -1):
        pts, nrm = body_path([V(s * (0.06 + 0.012 * k), 1.36 + 0.012 * k - 0.0016 * k * k, 0.15) for k in range(7)], 0.044)
        surf_ribbon(b, pts, nrm, 0.012, 0.005, "brass")
        surf_ribbon(b, [q + n * 0.0028 for q, n in zip(pts, nrm)], nrm, 0.0035, 0.0015, "gem")
    # 허리 버클
    p, d = front_point(0.0, 0.975, 0.036)
    b.frame(p, d, 0.03, 0.011, 0.01, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(p + d * 0.002, d, 0.02, 0.01)


# ---------------------------------------------------------------- 질풍

def gale_pauldron(b):
    for s in (1, -1):
        C = V(0.235 * s, 1.44, -0.07)
        # 겹친 날렵한 판 셋 (색 판 + 청동 테), 위에서 아래로
        band(b, s, 0.18, 0.27, 100, -100, 0.09, 0.098, "enamel", "brass", clr=0.026, thick=0.007)
        band(b, s, 0.245, 0.315, 92, -96, 0.092, 0.1, "enamel_dark", "brass", clr=0.024, droop=0.008)
        band(b, s, 0.295, 0.36, 86, -90, 0.09, 0.096, "enamel", "brass", clr=0.022, droop=0.012)
        d = V(s, 0.35, 0.0).normalized()
        p = arm_axis(0.27 * s) + d * (depth(arm_axis(0.27 * s), d) + 0.036)
        b.badge(p, d, 0.017, 0.009)
        # 깃털 날개 (뒤로 휘날리는 모양, 작게)
        root = C + V(0.03 * s, 0.07, -0.08)
        wing(b, root, V(0.35 * s, 0.6, -0.75), V(0.95 * s, -0.1, -0.5), 5, 0.17, 0.11, 0.026, s)


def gale_clasp(b):
    # 높은 깃 앞 청동 고리 + 보석
    p, d = front_point(0.0, 1.5, 0.02)
    p = p + V(0, 0, 0.004)
    b.frame(p, d, 0.022, 0.009, 0.01, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(p + d * 0.003, d, 0.016, 0.009)


# ---------------------------------------------------------------- 노을 순례자

def pilgrim_pauldron(b):
    for s in (1, -1):
        C = V(0.23 * s, 1.43, -0.07)
        pole = V(0.5 * s, 1, 0)
        # 두드린 청동 둥근 판 (작은 우묵 무늬는 면을 조금씩 들쭉날쭉)
        dome(b, s, C, pole, 0.122, math.radians(64), "brass", "brass", clr=0.04, nu=9, nv=18, thick=0.007, squash=1.05)
        # 그 아래로 감아 늘어진 천 (색 천) — 팔을 감는 넓은 띠, 끝이 처진다
        band(b, s, 0.27, 0.37, 98, -98, 0.094, 0.1, "cloth", None, clr=0.03, nu=5, nv=16, thick=0.006, droop=0.018)
        # 가죽 끈: 둥근 판 꼭대기를 앞뒤로 감는다
        pts, nrm = [], []
        for k in range(15):
            be = math.radians(-80 + 160 * k / 14)
            d = V(0.75 * s, math.cos(be), math.sin(be)).normalized()
            r = max(0.122, depth(C, d, 0.14) + 0.04)
            pts.append(push_out(C + d * r, d, 0.032) + d * 0.006)
            nrm.append(d)
        surf_ribbon(b, pts, nrm, 0.016, 0.004, "leather")
        # 끈 가운데 청동 고리 + 매단 수정
        mid = pts[7] + nrm[7] * 0.003
        b.frame(mid, nrm[7], 0.011, 0.005, 0.005, "brass", None, sides=6)
        low = pts[13] + V(0, -0.005, 0)
        pendant(b, low, 0.03, nrm[13], 0.009)


def pilgrim_gear(b):
    off = 0.046
    # 가슴에 엇갈린 가죽 끈 (어깨 위 → 반대쪽 허리), 앞뒤로
    for back in (False, True):
        zs = -1 if back else 1
        for s in (1, -1):
            rough = []
            for k in range(13):
                t = k / 12
                x = s * (0.15 - 0.3 * t)
                y = 1.52 - 0.52 * t
                rough.append(V(x, y, zs * 0.2))
            # 어깨 위쪽은 몸통 위로 넘어가게
            pts, nrm = body_path(rough, off)
            surf_ribbon(b, pts, nrm, 0.024, 0.006, "leather")
            if not back:
                # 청동 버클
                q, n = pts[3], nrm[3]
                b.frame(q + n * 0.004, n, 0.013, 0.005, 0.006, "brass", None, sides=4, rot=math.pi / 4)
    # 엇갈린 자리 가운데 청동 고리
    p, d = front_point(0.0, 1.26, off + 0.008)
    b.frame(p, d, 0.02, 0.008, 0.008, "brass", None, sides=6, rot=math.pi / 6)
    # 수정 목걸이 (목 → 가슴)
    for s in (1, -1):
        pts, _n = body_path([V(s * (0.07 - 0.07 * t), 1.53 - 0.13 * t, 0.15) for t in (0, 0.3, 0.6, 0.85, 1.0)], 0.05)
        b.tube(pts, 0.0018, "leather", seg=4)
    p, d = front_point(0.0, 1.4, 0.052)
    pendant(b, p, 0.012, d, 0.015)
    # 등 짐말이 (크림색 짠 천, 가죽 끈 둘)
    yb = 1.36
    zc = -depth(V(0, yb, -0.02), V(0, 0, -1)) - 0.02 - 0.06 - 0.046
    b.at(V(0, yb, zc), 'x')
    # 감은 천 결 (한 덩어리로, 둥근 골이 9줄)
    prof = [(-0.19, 0.056)]
    for k in range(37):
        y = -0.185 + 0.37 * k / 36
        prof.append((y, 0.058 + 0.0025 * math.cos(TAU * k / 4)))
    prof.append((0.19, 0.056))
    b.lathe(prof, "cream", seg=14)
    for y in (-0.12, 0.12):
        b.lathe([(y - 0.011, 0.061), (y - 0.009, 0.0645), (y + 0.009, 0.0645), (y + 0.011, 0.061)], "leather", seg=14)
    b.lathe([(-0.192, 0.0), (-0.191, 0.05), (-0.19, 0.056)], "cream", seg=14)
    b.lathe([(0.19, 0.056), (0.191, 0.05), (0.192, 0.0)], "cream", seg=14)
    b.reset()
    # 말이 끝의 감은 무늬 (나선)
    for s in (1, -1):
        b.at(V(s * 0.193, yb, zc), V(s, 0, 0))
        path = [V(math.cos(a) * 0.05 * a / 12, 0.001, math.sin(a) * 0.05 * a / 12) for a in [i * 0.5 for i in range(25)]]
        b.tube(path, 0.002, "leather", seg=4)
        b.reset()
    # 허리 뒤 왼쪽 등불 (청동 틀 + 빛나는 보석 심지)
    lp = V(0.11, 0.86, 0)
    lp.z = -depth(V(0.1, 0.86, -0.03), V(0.2, 0, -1)) - 0.03 - 0.06
    b.tube([lp + V(0, 0.11, 0.035), lp + V(0, 0.075, 0)], 0.003, "leather", seg=4)
    b.cyl(lp.y + 0.05, lp.y + 0.075, 0.03, 0.008, "brass", seg=6, x=lp.x, z=lp.z)
    b.cyl(lp.y - 0.055, lp.y - 0.04, 0.034, 0.034, "brass", seg=6, x=lp.x, z=lp.z)
    for k in range(6):
        a = TAU * k / 6
        x = lp.x + math.cos(a) * 0.03
        z = lp.z + math.sin(a) * 0.03
        b.cyl(lp.y - 0.04, lp.y + 0.05, 0.004, 0.004, "brass", seg=4, x=x, z=z)
    b.at(lp, 'y')
    b.lathe([(-0.034, 0.0), (-0.01, 0.019), (0.016, 0.017), (0.036, 0.0)], "gem", seg=6)
    b.reset()


# ---------------------------------------------------------------- 수정 기갑

def mech_pauldron(b):
    for s in (1, -1):
        C = V(0.24 * s, 1.43, -0.072)
        pole = V(0.55 * s, 1, 0)
        dome(b, s, C, pole, 0.168, math.radians(70), "ivory", "brass", clr=0.06, nu=8, nv=12, thick=0.012, squash=1.05)
        # 겹판 (흑연 + 상아)
        band(b, s, 0.31, 0.37, 84, -94, 0.11, 0.115, "graphite", "brass", clr=0.038, nu=3, nv=10, thick=0.012, droop=0.012)
        band(b, s, 0.36, 0.41, 78, -88, 0.104, 0.108, "ivory", "brass", clr=0.032, nu=3, nv=10, thick=0.01, droop=0.014)
        # 옆면 큰 결속 보석 + 테
        d = V(s, 0.2, 0.15).normalized()
        p = dome_point(C, d, 0.168, 0.06) + d * 0.004
        b.frame(p, d, 0.04, 0.012, 0.014, "graphite", None, sides=6, rot=math.pi / 6)
        b.badge(p + d * 0.004, d, 0.03, 0.016)
        # 바람 구멍 (짙은 홈 셋 + 빛 줄)
        up = V(0.15 * s, 1, -0.55).normalized()
        q0 = C + up * (max(0.168, depth(C, up, 0.18) + 0.06) + 0.001)
        for k in range(3):
            q = q0 + V(0.022 * s * (k - 1), -0.01 * (k - 1), 0.0)
            b.box(q, (0.008, 0.006, 0.05), "dark", rot=(math.degrees(math.atan2(-up.z, up.y)) * 0, 0, 0))
        b.box(q0 + V(0, 0.004, 0.03), (0.06, 0.004, 0.006), "gem")


def mech_reactor(b):
    # 가슴 핵: 흑연 육각 테 + 큰 보석
    p, d = front_point(0.0, 1.33, 0.05)
    b.frame(p, d, 0.05, 0.016, 0.016, "graphite", None, sides=6, rot=math.pi / 6)
    b.frame(p + d * 0.006, d, 0.06, 0.006, 0.008, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(p + d * 0.006, d, 0.038, 0.02)
    # 등 동력통: 등판 위 상자 + 위로 솟은 수정 셋 + 옆 바람 구멍
    yb = 1.3
    zb = -depth(V(0, yb, -0.02), V(0, 0, -1)) - 0.02 - 0.034

    def P(u, v):
        x = -0.13 + 0.26 * u
        y = 1.15 + 0.3 * v
        o = V(x * 0.4, y, -0.02)
        dd = V(x, 0, -1).normalized()
        return on_body(o, dd, 0.052)
    shell(b, P, 6, 6, 0.014, "ivory", torso_inside, "brass", rim_r=0.004)
    c = V(0, 1.31, zb - 0.06)
    # 가운데 상자 (흑연), 보석 테
    b.prism(c, 'z', 0.085, 0.07, "graphite", sides=6, rot=math.pi / 6, R2=0.075)
    b.frame(c + V(0, 0, -0.036), V(0, 0, -1), 0.06, 0.012, 0.012, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(c + V(0, 0, -0.04), V(0, 0, -1), 0.045, 0.02)
    # 위로 솟은 수정 셋 (가운데가 가장 크다)
    for k, (x, h, tilt) in enumerate(((-0.05, 0.08, -0.35), (0.0, 0.12, 0.0), (0.05, 0.08, 0.35))):
        base = c + V(x, 0.065, 0.005)
        ax = V(math.sin(tilt), 1, -0.25).normalized()
        b.at(base, ax)
        r = 0.016 if k != 1 else 0.021
        b.lathe([(-0.01, r * 1.25), (0.0, r * 1.25)], "brass", seg=6)
        b.lathe([(0.0, r), (h * 0.75, r * 0.9), (h, 0.0)], "gem", seg=6, rot=0.3)
        b.reset()
    # 양옆 원통 (흑연 + 청동 띠 + 빛 줄)
    for s in (1, -1):
        b.at(c + V(s * 0.1, -0.01, 0.01), 'y')
        b.lathe([(-0.07, 0.0), (-0.068, 0.022), (0.06, 0.022), (0.065, 0.015), (0.066, 0.0)], "graphite", seg=8)
        for y in (-0.045, 0.035):
            b.lathe([(y - 0.006, 0.0235), (y + 0.006, 0.0235)], "brass", seg=8)
        b.reset()
        b.box(c + V(s * 0.1, -0.005, 0.01 - 0.023), (0.006, 0.07, 0.003), "gem")


def mech_knee(b):
    for s in (1, -1):
        o = V(0.114 * s, 0.55, -0.03)
        d = V(0.15 * s, 0.05, 1).normalized()
        p = on_body(o, d, 0.046)
        b.frame(p, d, 0.028, 0.01, 0.012, "brass", None, sides=6, rot=math.pi / 6)
        b.badge(p + d * 0.003, d, 0.021, 0.012)


# ---------------------------------------------------------------- 장신구

def cape_clasp(b):
    # 앞 가슴 양쪽 청동 브로치 + 그 사이 늘어진 사슬 + 어깨 너머 망토 끝까지 사슬
    ps = []
    for s in (1, -1):
        p, d = front_point(0.11 * s, 1.43, 0.05)
        ps.append((p, d))
        b.frame(p, d, 0.026, 0.01, 0.012, "brass", None, sides=6, rot=math.pi / 6)
        b.badge(p + d * 0.003, d, 0.019, 0.01)
        # 어깨 위를 넘어 뒤로 (망토 위 모서리 0.15, 1.46, -0.2)
        rough = [p, V(0.12 * s, 1.5, 0.06), V(0.13 * s, 1.545, -0.06), V(0.145 * s, 1.5, -0.17)]
        pts, _n = body_path(rough[1:], 0.045)
        chain(b, [p] + pts + [V(0.15 * s, 1.465, -0.205)])
    a, c = ps[0][0], ps[1][0]
    mid = (a + c) / 2 + V(0, -0.05, 0.01)
    path = [a.lerp(mid, t) + V(0, -0.01 * math.sin(math.pi * t), 0) for t in (0, 0.5, 1)] + [mid.lerp(c, t) for t in (0.5, 1)]
    chain(b, path)


def scarf_pin(b):
    # 목도리 앞 결속 핀 (목도리 감개 위)
    p = V(0.035, 1.5, 0.0)
    p.z = depth(V(0.03, 1.5, -0.03), V(0, 0, 1)) - 0.03 + 0.045 + 0.012
    d = V(0.25, 0.1, 1).normalized()
    b.frame(p, d, 0.02, 0.008, 0.01, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(p + d * 0.003, d, 0.015, 0.009)
    b.tube([p + V(-0.03, 0.02, -0.005), p + V(0.035, -0.025, 0.004)], 0.0025, "brass", seg=5)


def tails_belt(b):
    # 허리 천을 묶는 가죽 띠 + 청동 버클 + 옆 고리
    off = 0.04

    def P(u, v):
        a = TAU * u
        y = 0.955 + 0.045 * v - 0.012 * math.cos(a)   # 앞이 조금 내려간다
        o = V(0, y, -0.03)
        dd = V(math.sin(a), 0, math.cos(a))
        return on_body(o, dd, off)
    shell(b, P, 28, 2, 0.008, "leather", lambda p: V(0, p.y, -0.03), "brass", rim_r=0.0025, rim_edges=("v0", "v1"))
    p, d = front_point(0.0, 0.966, off + 0.006)
    b.frame(p, d, 0.032, 0.012, 0.012, "brass", None, sides=6, rot=math.pi / 6)
    b.badge(p + d * 0.004, d, 0.022, 0.011)
    for s in (1, -1):
        q, dd = front_point(0.17 * s, 0.96, off + 0.006)
        ax = V(dd.z, 0, -dd.x)
        b.frame(q + V(0, -0.025, 0), V(s, 0, 0.3), 0.02, 0.005, 0.005, "brass", None, sides=12)


PIECES = {
    "guard_pauldron": guard_pauldron, "guard_crest": guard_crest,
    "gale_pauldron": gale_pauldron, "gale_clasp": gale_clasp,
    "pilgrim_pauldron": pilgrim_pauldron, "pilgrim_gear": pilgrim_gear,
    "mech_pauldron": mech_pauldron, "mech_reactor": mech_reactor, "mech_knee": mech_knee,
    "cape_clasp": cape_clasp, "scarf_pin": scarf_pin, "tails_belt": tails_belt,
}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else "."
    only = argv[1].split(",") if len(argv) > 1 else list(PIECES)
    out = os.path.join(root, "assets", "outfits", "hard")
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    load_body(root)
    for name in only:
        b = Builder(name)
        PIECES[name](b)
        # 몸을 뚫는 점 확인 (기준 자세)
        worst = min((clearance(b.xf @ Vector((v.co.x, v.co.z, -v.co.y))) for v in b.bm.verts), default=1.0)
        print("clearance", name, "%.4f" % worst)
        b.finish(out, BEVEL_MATS)


if __name__ == "__main__":
    main()
