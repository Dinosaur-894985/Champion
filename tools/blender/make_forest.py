"""C 노을 숲 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

Aicron 시안(참고만, 게임에 넣지 않음)의 느낌: 해 질 녘 오래된 숲, 굵은 나무 밑동과 뿌리, 이끼 낀 돌,
무너진 돌 아치, 이끼 덮인 쓰러진 통나무, 옥빛 등, 육각 구멍 비석. 밟고 뛰는 구조물의 겉모습을 바꾼다.
- 고목 밑동(trunk_pillar): 바위 기둥 → 뿌리가 퍼진 굵은 나무 밑동 (윗면은 잘린 나이테 판)
- 쓰러진 통나무(log_bridge): 윗면을 평평하게 깎은 통나무, 이끼, 버섯, 가지 그루터기
- 돌 디딤(stone_step): 이끼 낀 깎은 돌 (쌓아 올림), 이끼 바위(moss_rock)
- 옛 돌 회랑(fr_bay·fr_crest): 아치 칸 + 무너진 윗단 + 늘어진 덩굴
- 뿌리 벽(root_wall): 벽 달리기 벽 → 얽힌 뿌리 벽
- 육각 비석(rune_stone): 부서지는 기둥 → 육각 구멍이 뚫린 비석 + 빛나는 새김
- 움직이는 장치: 큰 가지 나무(arch_tree) 에 매단 그네 통나무(swing_log), 튀어 오르는 큰 버섯(mushroom)
- 풍경: 숲 고목(giant_tree), 매단 옥빛 등(lantern_hang)

좌표·재질 규칙은 make_ruins.py 와 같다. 재질 이름 → 게임 재질 (scripts/arena/forest_kit.gd):
bark(나무껍질), wood(잘린 면), wood2(나이테), moss, stone(옛 돌), rock(바위), window(그늘진 구멍),
jade_glow(옥빛 등), canopy(잎), mush_cap(버섯 갓), mush_stem(버섯 대), rope

실행 (pip install bpy):
    python tools/blender/make_forest.py -- <저장소 루트>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, ptube, flat, sweep, merge_into, emblem, Rng  # noqa: E402

TAU = math.tau


def blob_ring(r, n, rng, amp=0.12, cx=0.0, cz=0.0, rot=0.0):
    """울퉁불퉁한 고리 (나무·바위 단면)"""
    return [(cx + math.cos(TAU * k / n + rot) * r * rng.f(1 - amp, 1 + amp),
             cz + math.sin(TAU * k / n + rot) * r * rng.f(1 - amp, 1 + amp)) for k in range(n)]


def circ(r, n=12, cx=0.0, cz=0.0, rot=0.0):
    return [(cx + math.cos(TAU * k / n + rot) * r, cz + math.sin(TAU * k / n + rot) * r) for k in range(n)]


def hexp(r, cx=0.0, cy=0.0):
    return [(cx + math.cos(TAU * k / 6 + math.pi / 6) * r, cy + math.sin(TAU * k / 6 + math.pi / 6) * r) for k in range(6)]


def roots(p, rng, n, y_top, r_trunk, reach, rad, m="bark", y0=0.0):
    """줄기에서 땅으로 퍼지는 뿌리 n 개"""
    for k in range(n):
        a = TAU * k / n + rng.f(-0.25, 0.25)
        d = Vector((math.cos(a), 0, math.sin(a)))
        s = d * r_trunk * 0.8
        path = [s + Vector((0, y_top, 0)), s * 1.15 + Vector((0, y_top * 0.55, 0)), d * (r_trunk + reach * 0.55) + Vector((0, y_top * 0.18 + y0, 0)),
                d * (r_trunk + reach) + Vector((0, y0 - 0.05, 0))]
        ptube(p, path, [rad, rad * 0.9, rad * 0.65, rad * 0.25], m, seg=6, flat_y=0.7)


def bark_ridges(p, rng, n, y0, y1, r_at, twist, m="bark", rad=0.07):
    """줄기를 감아 오르는 나무껍질 골"""
    for k in range(n):
        a0 = TAU * k / n + rng.f(-0.15, 0.15)
        path = []
        for i in range(7):
            t = i / 6
            y = y0 + (y1 - y0) * t
            a = a0 + twist * t
            r = r_at(y) + 0.02
            path.append(Vector((math.cos(a) * r, y, math.sin(a) * r)))
        ptube(p, path, rad * rng.f(0.7, 1.2), m, seg=4)


def moss_cap(p, rng, r, y, n=10, m="moss", t=0.12):
    """윗면 가장자리를 덮는 울퉁불퉁한 이끼 테"""
    ring_o = blob_ring(r + 0.06, n, rng, 0.08)
    ring_i = blob_ring(r * 0.72, n, rng, 0.12)
    for k in range(n):
        j = (k + 1) % n
        pts = [ring_i[k], ring_i[j], ring_o[j], ring_o[k]]
        p.loft([(y - t, pts), (y + 0.02, pts)], m)


# ================================================================ 고목 밑동 (밟는 기둥)

def trunk_pillar():
    """발자국 2.4, 높이 4.5 (게임이 늘린다). 퍼진 뿌리, 감아 오르는 골, 잘린 윗면(나이테), 이끼 테, 앞(+Z) 구멍 문"""
    p = Piece("trunk_pillar")
    rng = Rng(31)
    H = 4.5
    r_at = lambda y: 1.08 + 0.5 * max(0.0, 1.0 - y / 1.4) ** 2
    loops = []
    for i in range(9):
        y = H * i / 8
        loops.append((y, blob_ring(r_at(y), 12, rng, 0.06, rot=i * 0.08)))
    loops[-1] = (H - 0.06, loops[-1][1])
    p.loft(loops, "bark", cap1=False)
    p.loft([(H - 0.07, circ(1.06, 12)), (H, circ(1.02, 12))], "wood")
    for k, rr in enumerate((0.75, 0.45, 0.18)):
        p.loft([(H - 0.01, circ(rr, 12)), (H + 0.004, circ(rr - 0.05, 12))], "wood2")
    bark_ridges(p, rng, 9, 0.3, H - 0.15, r_at, 0.7)
    roots(p, rng, 6, 1.3, 1.1, 1.0, 0.36)
    moss_cap(p, rng, 1.06, H, 12)
    # 앞 구멍 문 (짙은 아치 + 안쪽 옥빛)
    arch = [(0.42, 0.0)] + [(math.cos(a) * 0.42, 1.1 + math.sin(a) * 0.42) for a in [i * math.pi / 8 for i in range(9)]] + [(-0.42, 0.0)]
    flat(p, arch, 1.42, 0.06, "window")
    inner = [(0.2, 0.25), (0.2, 0.9), (0.0, 1.15), (-0.2, 0.9), (-0.2, 0.25)]
    flat(p, list(reversed(inner)), 1.485, 0.01, "jade_glow")
    return p.finish()


# ================================================================ 쓰러진 통나무 다리

def log_bridge():
    """X 를 따라 길이 10.8, 너비 1.6, 윗면 y=0 (평평하게 깎음). 이끼 띠, 버섯, 가지 그루터기, 끝 나이테"""
    p = Piece("log_bridge")
    rng = Rng(7)
    L = 10.8
    r = 0.82
    cy = -r * 0.82
    n = 14
    prof = []
    for k in range(n):
        a = TAU * k / n
        z = math.cos(a) * r
        y = cy + math.sin(a) * r
        prof.append((z, min(y, -0.0)))
    # 몸통: 마디마다 조금씩 굵기가 다르게 (여러 조각을 이어서)
    seg = 6
    for i in range(seg):
        x0 = -L / 2 + L * i / seg
        x1 = -L / 2 + L * (i + 1) / seg
        p.prism([(z * rng.f(0.98, 1.03), y) for (z, y) in prof], x0 - 0.002, x1 + 0.002, "bark", smooth=True)
    # 깎은 윗면 판 (나무 속살)
    p.box(-L / 2 + 0.05, L / 2 - 0.05, -0.06, 0.0, -0.66, 0.66, "wood")
    # 끝 나이테
    for e in (-1, 1):
        x = e * (L / 2 + 0.005)
        q = Piece("_tmp")
        for rr, m in ((r - 0.05, "wood"), (r * 0.6, "wood2"), (r * 0.3, "wood")):
            pts = [(math.cos(TAU * k / 14) * rr, cy + math.sin(TAU * k / 14) * rr) for k in range(14)]
            pts = [(z, min(y, -0.01)) for (z, y) in pts]
            flat(q, pts, 0.0, 0.012 + (0.004 if m == "wood2" else 0), m)
        merge_into(p, q, lambda v, x=x, e=e: Vector((x + v.z * e, v.y, v.x * e)))
    # 껍질 골
    for k in range(8):
        a = math.pi + math.pi * (0.1 + k * 0.11)
        z = math.cos(a) * (r + 0.01)
        y = cy + math.sin(a) * (r + 0.01)
        x0 = -L / 2 + 0.2 + rng.f(0, 1.2)
        x1 = L / 2 - 0.2 - rng.f(0, 1.2)
        ptube(p, [Vector((x0, y, z)), Vector((x1, y, z))], 0.045, "bark", seg=4)
    # 이끼 띠 (옆구리 위쪽, 군데군데)
    for k in range(5):
        x = -L / 2 + 1.0 + k * 2.1 + rng.f(-0.3, 0.3)
        w = rng.f(0.8, 1.5)
        for s in (-1, 1):
            # 끝이 가늘어지는 이끼 띠 (옆구리 위쪽을 따라 조금씩 오르내린다)
            path = []
            for i in range(5):
                a = 0.3 + 0.12 * math.sin(i * 1.7 + k + s)
                path.append(Vector((x - w / 2 + w * i / 4, cy + math.sin(a) * (r + 0.015), s * math.cos(a) * (r + 0.015))))
            ptube(p, path, [0.03, 0.1, 0.13, 0.09, 0.03], "moss", seg=6, flat_y=0.45)
    # 버섯 (옆구리)
    for k in range(4):
        x = -L / 2 + 1.6 + k * 2.6
        s = 1 if k % 2 else -1
        base = Vector((x, cy - 0.05, s * (r + 0.02)))
        out = Vector((0, 0.06, s * 0.16))
        ptube(p, [base, base + out], 0.035, "mush_stem", seg=5)
        c = base + out
        p.loft([(c.y - 0.02, circ(0.15, 8, c.x, c.z)), (c.y + 0.05, circ(0.12, 8, c.x, c.z)), (c.y + 0.08, circ(0.04, 8, c.x, c.z))], "mush_cap")
    # 가지 그루터기
    for k, (x, s) in enumerate(((-2.6, 1), (2.9, -1))):
        b = Vector((x, cy + 0.2, s * r * 0.85))
        ptube(p, [b, b + Vector((0.2, -0.12, s * 0.5))], [0.16, 0.11], "bark", seg=6)
    return p.finish()


# ================================================================ 돌·바위

def stone_step():
    """디딤 돌 한 단 (1 x 1.1 x 1, 아래 y=0, 게임이 늘린다): 모서리 깎은 돌 + 윗면 이끼 판"""
    p = Piece("stone_step")
    rng = Rng(3)
    loops = []
    for (y, ins) in ((0.0, 0.03), (0.08, 0.0), (0.95, 0.0), (1.06, 0.05)):
        loops.append((y, [(x * (0.5 - ins), z * (0.5 - ins)) for (x, z) in
                          [(1, 0.82), (0.82, 1), (-0.82, 1), (-1, 0.82), (-1, -0.82), (-0.82, -1), (0.82, -1), (1, -0.82)]]))
    p.loft(loops, "stone")
    # 깎은 홈 (옆면 가운데 가로줄)
    for f in range(4):
        a = f * math.pi / 2
        d = Vector((math.cos(a), 0, math.sin(a)))
        t = Vector((-d.z, 0, d.x))
        ptube(p, [d * 0.505 - t * 0.33 + Vector((0, 0.55, 0)), d * 0.505 + t * 0.33 + Vector((0, 0.55, 0))], 0.025, "rock", seg=4)
    moss_cap(p, rng, 0.48, 1.1, 8, t=0.08)
    p.loft([(1.06, blob_ring(0.36, 8, rng, 0.1)), (1.1, blob_ring(0.33, 8, rng, 0.1))], "moss")
    return p.finish()


def moss_rock():
    """이끼 바위 (반지름 1, 높이 0.7, 게임이 늘린다)"""
    p = Piece("moss_rock")
    rng = Rng(19)
    p.loft([(0.0, blob_ring(0.92, 9, rng, 0.1)), (0.35, blob_ring(1.0, 9, rng, 0.12, rot=0.2)), (0.62, blob_ring(0.8, 9, rng, 0.12, rot=0.4))], "rock", cap1=False)
    p.loft([(0.58, blob_ring(0.84, 9, rng, 0.08, rot=0.4)), (0.7, blob_ring(0.72, 9, rng, 0.1)), (0.74, blob_ring(0.4, 9, rng, 0.1))], "moss")
    return p.finish()


# ================================================================ 옛 돌 회랑 (건물 둘레 조각, 벽면 z=0, 바깥 +Z)

def fr_bay():
    """아치 한 칸 (가운데 x=0, 아래 y=0, 너비 3, 높이 3): 두 기둥 + 둥근 아치 쐐기돌 + 그늘진 구멍 + 늘어진 덩굴"""
    p = Piece("fr_bay")
    rng = Rng(41)
    # 기둥 (양옆)
    for s in (-1, 1):
        x = s * 1.32
        p.box(x - 0.2, x + 0.2, 0.0, 0.3, 0.0, 0.2, "stone", bevel=0.03)
        p.box(x - 0.16, x + 0.16, 0.3, 2.62, 0.0, 0.14, "stone", bevel=0.03)
        p.box(x - 0.2, x + 0.2, 2.62, 2.8, 0.0, 0.2, "stone", bevel=0.03)
    # 아치 (쐐기돌 7)
    R0, R1, cy = 0.82, 1.08, 1.75
    for k in range(7):
        p.wedge(R0, R1, math.pi * k / 7, math.pi * (k + 1) / 7, 0.0, 0.16 + (0.03 if k == 3 else 0), "stone", cy=cy, seg=2)
    # 구멍 (그늘)
    hole = [(0.82, 0.3)] + [(math.cos(a) * 0.82, cy + math.sin(a) * 0.82) for a in [i * math.pi / 10 for i in range(11)]] + [(-0.82, 0.3)]
    flat(p, hole, 0.005, 0.01, "window")
    # 문턱 돌
    p.box(-0.95, 0.95, 0.0, 0.3, 0.0, 0.22, "stone", bevel=0.03)
    # 늘어진 덩굴 (아치 위에서)
    for k in range(5):
        x = -1.3 + k * 0.65 + rng.f(-0.1, 0.1)
        top = 2.95
        ln = rng.f(0.6, 1.6)
        path = [Vector((x, top, 0.22)), Vector((x + rng.f(-0.1, 0.1), top - ln * 0.5, 0.26)), Vector((x + rng.f(-0.12, 0.12), top - ln, 0.24))]
        ptube(p, path, [0.035, 0.03, 0.02], "canopy", seg=4)
        for i in range(3):
            q = path[0].lerp(path[2], (i + 0.5) / 3)
            p.loft([(q.y - 0.05, circ(0.08, 5, q.x, q.z + 0.03)), (q.y + 0.05, circ(0.05, 5, q.x, q.z + 0.03))], "moss")
    return p.finish()


def fr_crest():
    """윗단 1m (위 y=0): 들쭉날쭉 무너진 돌단 + 이끼 덮임"""
    p = Piece("fr_crest")
    rng = Rng(5)
    p.box(-0.5, 0.5, -0.32, -0.02, -0.04, 0.12, "stone", bevel=0.025)
    for k in range(2):
        x = -0.25 + k * 0.5
        h = rng.f(0.0, 0.18)
        p.box(x - 0.23, x + 0.23, -0.02, h, -0.02, 0.1, "stone", bevel=0.02)
    p.box(-0.5, 0.5, -0.04, 0.03, -0.1, 0.16, "moss", bevel=0.02)
    return p.finish()


def fr_corner():
    """모서리 돌기둥 1m (모서리가 원점, 바깥 대각 +X+Z, 위로 쌓는다)"""
    p = Piece("fr_corner")
    p.rbox(0.2, 0.2, 0.0, 0.96, 0.05, 0.03, "stone", steps=1, n=1)
    return p.finish()


# ================================================================ 뿌리 벽 (벽 달리기)

def root_wall():
    """X 를 따라 길이 6, 두께 0.6, 높이 4: 얽힌 굵은 뿌리 + 가로로 감긴 뿌리 + 이끼 덩이"""
    p = Piece("root_wall")
    rng = Rng(23)
    L, H = 6.0, 4.0
    p.box(-L / 2, L / 2, 0.0, H - 0.1, -0.2, 0.2, "bark")   # 속 (빈틈 메움)
    n = 14
    for k in range(n):
        x = -L / 2 + 0.2 + (L - 0.4) * k / (n - 1)
        for s in (-1, 1):
            ph = rng.f(0, TAU)
            path = [Vector((x + math.sin(ph + y * 1.6) * 0.1, y, s * (0.2 + 0.05 * math.cos(ph + y)))) for y in (0.0, 0.8, 1.6, 2.4, 3.2, H)]
            ptube(p, path, rng.f(0.1, 0.15), "bark", seg=5)
    for y in (1.1, 2.7):
        for s in (-1, 1):
            path = [Vector((-L / 2 + 6 * i / 8, y + math.sin(i * 1.3) * 0.15, s * 0.3)) for i in range(9)]
            ptube(p, path, 0.09, "bark", seg=5)
    p.box(-L / 2 - 0.04, L / 2 + 0.04, H - 0.18, H, -0.32, 0.32, "bark", bevel=0.05)
    for k in range(8):
        x = rng.f(-L / 2 + 0.3, L / 2 - 0.3)
        s = 1 if k % 2 else -1
        y = H if k < 4 else rng.f(0.6, 3.4)
        c = (x, s * 0.3 if k >= 4 else 0.0)
        p.loft([(y - 0.08, blob_ring(0.28, 6, rng, 0.2, *c)), (y + 0.06, blob_ring(0.18, 6, rng, 0.2, *c))], "moss")
    return p.finish()


# ================================================================ 육각 비석 (부서지는 기둥)

def rune_stone():
    """발자국 1.6, 높이 4.6, 밑동 원점: 들쭉날쭉한 비석 + 위쪽 육각 구멍(앞뒤 관통) + 빛나는 새김 + 이끼 + 평평한 윗면"""
    p = Piece("rune_stone")
    rng = Rng(13)
    hx, hz = 0.74, 0.5
    sq = lambda ins, rr: Piece.rsq(hx - ins, hz - ins, rr, 2)
    p.loft([(0.0, sq(-0.12, 0.2)), (0.3, sq(-0.08, 0.2)), (0.4, sq(0.0, 0.18)), (4.45, sq(0.06, 0.16)), (4.6, sq(0.12, 0.12))], "stone")
    import make_ruins as MR
    # 육각 구멍: 깎개 (Z 로 관통하는 육각 기둥)
    import bmesh
    bm = bmesh.new()
    rings = []
    for z in (-0.8, 0.8):
        rings.append([bm.verts.new(MR.G((x, y, z))) for (x, y) in hexp(0.34, 0.0, 3.35)])
    for k in range(6):
        j = (k + 1) % 6
        bm.faces.new([rings[0][k], rings[0][j], rings[1][j], rings[1][k]])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cutter")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("cutter", me)
    bpy.context.scene.collection.objects.link(ob)
    p.cut(ob)
    # 구멍 테 (빛나는 새김) 앞뒤
    for s in (1, -1):
        q = Piece("_tmp")
        ro, ri = hexp(0.44, 0.0, 3.35), hexp(0.37, 0.0, 3.35)
        for k in range(6):
            j = (k + 1) % 6
            flat(q, [ri[k], ri[j], ro[j], ro[k]], hz + 0.005, 0.012, "jade_glow")
        # 아래 세로 새김 셋
        for x, y0, y1 in ((0.0, 1.3, 2.6), (-0.22, 1.6, 2.4), (0.22, 1.6, 2.4)):
            flat(q, [(x - 0.03, y0), (x + 0.03, y0), (x + 0.03, y1), (x - 0.03, y1)], hz + 0.004, 0.01, "jade_glow")
        merge_into(p, q, (lambda v: v) if s > 0 else (lambda v: Vector((-v.x, v.y, -v.z))))
    # 밑동 이끼
    p.loft([(0.0, blob_ring(0.95, 8, rng, 0.1)), (0.22, blob_ring(0.85, 8, rng, 0.1)), (0.34, blob_ring(0.6, 8, rng, 0.1))], "moss", cap0=False)
    p.loft([(4.56, blob_ring(0.45, 7, rng, 0.15)), (4.63, blob_ring(0.3, 7, rng, 0.15))], "moss")
    return p.finish()


# ================================================================ 움직이는 장치

def arch_tree():
    """큰 가지 나무 (밑동 원점, 경기장 밖): 굵은 줄기가 오르다 가지가 +Z 로 길게 뻗어 그네를 매단다.
    가지 끝 매다는 자리 = (0, 13.6, 17.5). 잎 덩어리는 줄기 위와 가지 중간에."""
    p = Piece("arch_tree")
    rng = Rng(61)
    r_at = lambda y: 1.7 + 1.0 * max(0.0, 1.0 - y / 3.0) ** 2 - y * 0.03
    loops = [(-8.0, blob_ring(2.4, 12, rng, 0.06))]
    for i in range(8):
        y = 16.0 * i / 7
        loops.append((y, blob_ring(r_at(y), 12, rng, 0.06, rot=i * 0.1)))
    p.loft(loops, "bark")
    bark_ridges(p, rng, 10, 0.5, 15.0, r_at, 0.9, rad=0.12)
    roots(p, rng, 7, 2.6, 1.8, 2.4, 0.6, y0=0.0)
    # 가지 (위로 휘었다가 끝이 조금 처짐)
    path = [Vector((0, 10.5, 0.3)), Vector((0, 13.5, 4.0)), Vector((0, 15.2, 9.0)), Vector((0, 15.0, 13.5)), Vector((0, 14.2, 17.5)), Vector((0, 13.9, 18.6))]
    ptube(p, path, [1.2, 0.95, 0.75, 0.6, 0.5, 0.4], "bark", seg=9)
    # 곁가지
    for (a, b, rr) in ((Vector((0, 14.6, 7.0)), Vector((2.6, 17.5, 8.8)), 0.35), (Vector((0, 15.0, 12.0)), Vector((-2.4, 17.2, 13.2)), 0.3),
                       (Vector((0, 15.5, 0.0)), Vector((-2.0, 19.0, -1.5)), 0.6), (Vector((0, 15.5, 0.0)), Vector((2.2, 19.5, 0.8)), 0.55)):
        ptube(p, [a, a.lerp(b, 0.5) + Vector((0, 0.4, 0)), b], [rr, rr * 0.8, rr * 0.5], "bark", seg=7)
    # 매다는 고리 (가지 끝 아래)
    ptube(p, [Vector((-0.4, 13.7, 17.5)), Vector((0, 13.4, 17.5)), Vector((0.4, 13.7, 17.5))], 0.08, "rope", seg=5)
    # 잎 덩어리 (낮은 다면체 덩이)
    for (c, r) in ((Vector((0, 20.5, 0)), 4.6), (Vector((-3, 19.5, -2.5)), 3.4), (Vector((3, 19.8, 1.5)), 3.6), (Vector((2.6, 18.2, 9.0)), 2.8),
                   (Vector((-2.4, 17.8, 13.0)), 2.6), (Vector((0, 16.6, 6.0)), 2.2)):
        rings = []
        for i in range(5):
            t = i / 4
            y = c.y - r * 0.55 + r * 1.1 * t
            rr = r * math.sin(math.pi * (0.12 + 0.76 * t)) * (1.15 if i == 1 else 1.0)
            rings.append((y, blob_ring(rr, 9, rng, 0.14, c.x, c.z, rot=i * 0.3)))
        p.loft(rings, "canopy")
    return p.finish()


def swing_log():
    """그네 통나무 발판 (윗면 y=0, X 3.2 x Z 2.4): 통나무 셋을 묶은 뗏목 + 밧줄 매듭 + 옥빛 등 (줄은 게임이 그린다)"""
    p = Piece("swing_log")
    rng = Rng(77)
    r = 0.4
    for k in range(3):
        z = -0.8 + k * 0.8
        prof = [(z + math.cos(TAU * i / 10) * r * rng.f(0.96, 1.04), -r + math.sin(TAU * i / 10) * r) for i in range(10)]
        prof = [(zz, min(y, -0.04)) for (zz, y) in prof]
        p.prism(prof, -1.6, 1.6, "bark", smooth=True)
        p.box(-1.55, 1.55, -0.06, 0.0, z - 0.3, z + 0.3, "wood")
        for e in (-1, 1):
            q = Piece("_tmp")
            flat(q, [(math.cos(TAU * i / 10) * (r - 0.04), -r + math.sin(TAU * i / 10) * (r - 0.04)) for i in range(10)], 0.0, 0.01, "wood")
            merge_into(p, q, lambda v, e=e, z=z: Vector((e * (1.6 + 0.004) + v.z * e, min(v.y, -0.05), z + v.x * e)))
    # 묶은 밧줄 (양 끝 가까이)
    for x in (-1.15, 1.15):
        ring = [Vector((x, -0.4 + math.cos(a) * 0.45, math.sin(a) * 1.25)) for a in [TAU * i / 16 for i in range(17)]]
        ptube(p, ring, 0.045, "rope", seg=5)
    # 밑에 매단 옥빛 등
    ptube(p, [Vector((0, -0.75, 0)), Vector((0, -1.05, 0))], 0.025, "rope", seg=4)
    p.rbox(0.13, 0.13, -1.38, 0.3, 0.04, 0.03, "jade_glow", steps=1, n=2)
    p.rbox(0.17, 0.17, -1.1, 0.06, 0.03, 0.0, "bark", n=2)
    return p.finish()


def mushroom():
    """튀어 오르는 큰 버섯 (밑동 원점, 갓 윗면 y=1.2, 갓 반지름 1.3): 굵은 대 + 둥근 갓 + 흰 점 + 빛나는 주름"""
    p = Piece("mushroom")
    rng = Rng(9)
    p.loft([(0.0, blob_ring(0.62, 10, rng, 0.08)), (0.2, circ(0.48, 10)), (0.75, circ(0.4, 10)), (0.95, circ(0.44, 10))], "mush_stem")
    p.loft([(0.82, circ(1.1, 16)), (0.86, circ(0.5, 16))], "jade_glow")   # 갓 밑 주름 (빛)
    p.loft([(0.8, circ(1.3, 16)), (0.92, circ(1.34, 16)), (1.08, circ(1.18, 16)), (1.18, circ(0.85, 16)), (1.21, circ(0.3, 16))], "mush_cap", cap0=False)
    for k in range(7):
        a = TAU * k / 7 + 0.3
        rr = 0.6 if k % 2 else 0.95
        y = 1.18 if k % 2 else 1.11
        c = (math.cos(a) * rr, math.sin(a) * rr)
        p.loft([(y - 0.01, circ(0.12, 6, *c)), (y + 0.03, circ(0.09, 6, *c))], "mush_stem")
    p.loft([(1.19, circ(0.14, 6)), (1.235, circ(0.1, 6))], "mush_stem")
    roots(p, rng, 4, 0.3, 0.45, 0.4, 0.12, m="mush_stem")
    return p.finish()


# ================================================================ 풍경

def giant_tree():
    """숲 고목 (밑동 원점, 높이 약 30): 퍼진 뿌리, 굵은 줄기, 위쪽 잎 덩어리 셋 + 곁가지 (그림자 없이 멀리 둔다)"""
    p = Piece("giant_tree")
    rng = Rng(101)
    r_at = lambda y: 2.0 + 1.0 * max(0.0, 1.0 - y / 4.0) ** 2 - y * 0.02
    loops = [(-12.0, blob_ring(2.8, 10, rng, 0.06))]
    for i in range(7):
        y = 22.0 * i / 6
        loops.append((y, blob_ring(r_at(y), 10, rng, 0.06)))
    p.loft(loops, "bark")
    roots(p, rng, 6, 3.0, 2.0, 2.8, 0.7)
    for (a, b, rr) in ((Vector((0, 17, 0)), Vector((5, 23, 1)), 0.7), (Vector((0, 18, 0)), Vector((-4.5, 24, -2)), 0.65), (Vector((0, 15, 0)), Vector((1, 21, -5)), 0.55)):
        ptube(p, [a, b], [rr, rr * 0.5], "bark", seg=6)
    for (c, r) in ((Vector((0, 27, 0)), 6.5), (Vector((5.5, 24, 1)), 4.4), (Vector((-5, 25, -2)), 4.6), (Vector((1, 22.5, -5.5)), 3.6)):
        rings = []
        for i in range(5):
            t = i / 4
            y = c.y - r * 0.5 + r * 1.0 * t
            rr = r * math.sin(math.pi * (0.12 + 0.76 * t))
            rings.append((y, blob_ring(rr, 8, rng, 0.14, c.x, c.z, rot=i * 0.3)))
        p.loft(rings, "canopy")
    return p.finish()


def lantern_hang():
    """매단 옥빛 등 (위 고리 y=0, 아래로 0.7): 나무 지붕 + 빛 몸통 + 받침"""
    p = Piece("lantern_hang")
    ptube(p, [Vector((0, 0.0, 0)), Vector((0, -0.18, 0))], 0.02, "rope", seg=4)
    p.loft([(-0.3, circ(0.2, 6)), (-0.2, circ(0.12, 6)), (-0.17, circ(0.05, 6))], "bark")
    p.loft([(-0.6, circ(0.13, 6)), (-0.3, circ(0.15, 6))], "jade_glow")
    p.loft([(-0.68, circ(0.17, 6)), (-0.6, circ(0.17, 6))], "bark")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [trunk_pillar(), log_bridge(), stone_step(), moss_rock(), fr_bay(), fr_crest(), fr_corner(), root_wall(), rune_stone(),
           arch_tree(), swing_log(), mushroom(), giant_tree(), lantern_hang()]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp") or o.name.startswith("cutter"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    path = os.path.join(out_dir, "forest_kit.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":
    main()
