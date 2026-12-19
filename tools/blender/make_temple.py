"""D 설산 사원 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

Aicron 시안(참고만, 게임에 넣지 않음)의 느낌: 눈 덮인 산꼭대기 사원, 붉은 옻칠 나무 기둥, 짙은 기와 처마와 고드름,
돌 축대, 창살 창, 석등, 종. 밟고 뛰는 구조물의 겉모습을 바꾼다.
- 처마(eave·eave_corner): 건물·탑·종탑 윗단 둘레 (윗면은 그대로 평평해 밟을 수 있다)
- 옻칠 기둥(lac_post)·들보(lac_beam)·창살 판(lattice)·창살 문(lattice_door)·돌 축대(stone_foot)
- 종(bell), 큰 석등(stone_lantern: 부서지는 기둥), 작은 석등(lantern_small: 낮은 엄폐물)
- 하늘 제단 돌판(altar_slab), 눈 담장(snow_wall: 벽 달리기 벽)
- 움직이는 장치: 하늘 등불 발판(lantern_deck)

좌표·재질 규칙은 make_ruins.py 와 같다. 재질 이름 → 게임 재질 (scripts/arena/temple_kit.gd):
stone, stone2, lacquer, wood_dark, paper, roof_tile, snow, brass, glow, window, gold

실행 (pip install bpy):
    python tools/blender/make_temple.py -- <저장소 루트>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, ptube, flat, Rng, G  # noqa: E402

TAU = math.tau


def octa(r, cx=0.0, cz=0.0):
    return [(cx + math.cos(TAU * k / 8 + math.pi / 8) * r, cz + math.sin(TAU * k / 8 + math.pi / 8) * r) for k in range(8)]


def circ(r, n=12, cx=0.0, cz=0.0):
    return [(cx + math.cos(TAU * k / n) * r, cz + math.sin(TAU * k / n) * r) for k in range(n)]


def icicle(p, x, y, z, ln, r=0.04):
    p.loft([(y - ln, circ(0.004, 5, x, z)), (y - ln * 0.4, circ(r * 0.6, 5, x, z)), (y, circ(r, 5, x, z))], "snow", cap0=False)


# ================================================================ 처마

DEPTH = 1.0     # 벽에서 바깥으로
DROP = 0.42     # 바깥 끝이 내려가는 만큼


def eave():
    """처마 1m (X 를 따라, 벽면 z=0, 바깥 +Z, 윗면 높이 y=0 에서 바깥으로 기울어 내려감):
    들보 + 서까래 끝 + 기와 판(골 기와 줄) + 막새 줄 + 위에 쌓인 눈 + 고드름"""
    p = Piece("eave")
    rng = Rng(3)
    # 벽에 붙은 들보와 서까래 끝 (처마 밑)
    p.box(-0.5, 0.5, -0.5, -0.24, 0.0, 0.22, "lacquer")
    for x in (-0.25, 0.25):
        p.box(x - 0.05, x + 0.05, -0.36, -0.24, 0.2, 0.78, "wood_dark")
        p.box(x - 0.055, x + 0.055, -0.38, -0.22, 0.78, 0.8, "gold")
    # 기와 판: 벽(0, 0.0) → 바깥 (DEPTH, -DROP), 아래로 살짝 휜 단면
    prof = []
    n = 6
    for i in range(n + 1):
        t = i / n
        z = t * DEPTH
        y = -DROP * (t ** 1.4)
        prof.append((z, y))
    top = [(z, y) for (z, y) in prof]
    bot = [(z, y - 0.09) for (z, y) in reversed(prof)]
    p.prism(top + bot, -0.5, 0.5, "roof_tile")
    # 골 기와 줄 (둥근 수키와) 4 줄
    for k in range(4):
        x = -0.375 + k * 0.25
        path = [Vector((x, y + 0.035, z)) for (z, y) in prof[:-1]] + [Vector((x, prof[-1][1] + 0.035, DEPTH + 0.02))]
        ptube(p, path, 0.05, "roof_tile", seg=6, flat_y=0.7)
        # 막새 (끝 동그라미)
        flat(p, [(x + math.cos(TAU * i / 8) * 0.06, prof[-1][1] - 0.01 + math.sin(TAU * i / 8) * 0.06) for i in range(8)], DEPTH + 0.02, 0.025, "gold")
    # 쌓인 눈 (위쪽 2/3, 끝은 둥글게 흘러내림)
    snow = []
    for i in range(n):
        t = i / n
        z = t * DEPTH * 0.9
        y = -DROP * (t ** 1.4) + 0.05
        snow.append((z, y))
    stop = [(z, y + 0.09 + 0.03 * math.sin(z * 7)) for (z, y) in snow]
    p.prism(stop + list(reversed(snow)), -0.5, 0.5, "snow", smooth=True)
    # 고드름
    for k in range(3):
        x = -0.35 + k * 0.35 + rng.f(-0.05, 0.05)
        icicle(p, x, prof[-1][1] - 0.08, DEPTH - 0.02, rng.f(0.15, 0.4))
    return p.finish()


def eave_corner():
    """처마 모서리 (모서리가 원점, 바깥 대각 +X+Z): 들린 끝 + 귀 기와 + 눈 + 고드름"""
    p = Piece("eave_corner")
    rng = Rng(9)
    n = 5
    # 사분면을 덮는 기와 판: (u, v) ∈ [0,1]² → 높이는 벽에서 먼 쪽 기준으로 내려가고 끝 모서리는 들린다
    def hgt(u, v):
        d = max(u, v)
        lift = 0.28 * (min(u, v) ** 2) * (d ** 2)
        return -DROP * (d ** 1.4) + lift
    verts_top = []
    verts_bot = []
    for i in range(n + 1):
        row_t = []
        row_b = []
        for j in range(n + 1):
            u, v = i / n * DEPTH, j / n * DEPTH
            y = hgt(u / DEPTH, v / DEPTH)
            row_t.append(Vector((u, y, v)))
            row_b.append(Vector((u, y - 0.09, v)))
        verts_top.append(row_t)
        verts_bot.append(row_b)
    T = [[p.bm.verts.new(G(v)) for v in row] for row in verts_top]
    B = [[p.bm.verts.new(G(v)) for v in row] for row in verts_bot]
    for i in range(n):
        for j in range(n):
            p.face([T[i][j], T[i + 1][j], T[i + 1][j + 1], T[i][j + 1]], "roof_tile")
            p.face([B[i][j], B[i][j + 1], B[i + 1][j + 1], B[i + 1][j]], "roof_tile")
    for k in range(n):
        for (a, b, c, d) in ((T[n][k], T[n][k + 1], B[n][k + 1], B[n][k]), (T[k][n], B[k][n], B[k + 1][n], T[k + 1][n])):
            p.face([a, b, c, d], "roof_tile")
    # 귀 마루 (대각으로 솟은 마루 기와)
    path = [Vector((t, hgt(t, t) + 0.06, t)) for t in (0.0, 0.3, 0.6, 0.85, 1.0)] + [Vector((1.12, hgt(1, 1) + 0.2, 1.12))]
    ptube(p, path, [0.08, 0.08, 0.075, 0.07, 0.07, 0.04], "roof_tile", seg=6)
    # 눈 (대각 마루 양옆 덩어리)
    for t in (0.2, 0.45, 0.7):
        c = (t, t)
        y = hgt(t, t) + 0.05
        p.loft([(y, circ(0.22 - t * 0.1, 7, *c)), (y + 0.09, circ(0.14 - t * 0.06, 7, *c))], "snow")
    for (x, z) in ((1.0, 0.5), (0.5, 1.0), (1.0, 0.85)):
        icicle(p, x, hgt(x, z) - 0.08, z, rng.f(0.15, 0.35))
    # 밑의 들보 모서리
    p.box(-0.02, 0.24, -0.5, -0.24, -0.02, 0.24, "lacquer")
    return p.finish()


# ================================================================ 나무 뼈대·벽

def lac_post():
    """옻칠 기둥 1m (밑 y=0, 위로 늘린다): 둥근 모서리 + 위아래 검은 테"""
    p = Piece("lac_post")
    p.rbox(0.17, 0.17, 0.0, 1.0, 0.06, 0.0, "lacquer", n=2)
    p.rbox(0.19, 0.19, 0.0, 0.06, 0.05, 0.0, "wood_dark", n=2)
    p.rbox(0.19, 0.19, 0.94, 0.06, 0.05, 0.0, "wood_dark", n=2)
    return p.finish()


def lac_beam():
    """옻칠 들보 1m (X 를 따라, 가운데 y=0, 벽면 z=0 에서 앞으로)"""
    p = Piece("lac_beam")
    p.box(-0.5, 0.5, -0.11, 0.11, 0.0, 0.16, "lacquer")
    p.box(-0.5, 0.5, -0.13, -0.09, 0.0, 0.18, "wood_dark")
    return p.finish()


def lattice():
    """창살 판 1 x 1 (가운데 x=0, 밑 y=0, 벽면 z=0, 앞 +Z): 짙은 나무 테 + 격자 창살 + 한지"""
    p = Piece("lattice")
    p.box(-0.48, 0.48, 0.06, 0.94, 0.0, 0.02, "paper")
    p.box(-0.5, 0.5, 0.0, 0.07, 0.0, 0.07, "wood_dark")
    p.box(-0.5, 0.5, 0.93, 1.0, 0.0, 0.07, "wood_dark")
    p.box(-0.5, -0.43, 0.0, 1.0, 0.0, 0.07, "wood_dark")
    p.box(0.43, 0.5, 0.0, 1.0, 0.0, 0.07, "wood_dark")
    for k in range(1, 5):
        x = -0.43 + 0.86 * k / 5
        p.box(x - 0.012, x + 0.012, 0.07, 0.93, 0.02, 0.05, "wood_dark")
    for k in range(1, 5):
        y = 0.07 + 0.86 * k / 5
        p.box(-0.43, 0.43, y - 0.012, y + 0.012, 0.02, 0.05, "wood_dark")
    return p.finish()


def lattice_door():
    """창살 문 두 짝 (가운데 x=0, 밑 y=0, 너비 1.6, 높이 2.1, 벽면 z=0): 아래 널판 + 위 창살 + 문틀 + 놋쇠 고리"""
    p = Piece("lattice_door")
    W, H = 0.8, 2.1
    p.box(-W - 0.12, W + 0.12, H, H + 0.16, 0.0, 0.12, "lacquer")
    for s in (-1, 1):
        p.box(s * W - 0.12, s * W + 0.12, 0.0, H, 0.0, 0.12, "lacquer")   # 문설주
        x0, x1 = (0.01, W) if s > 0 else (-W, -0.01)
        p.box(x0, x1, 0.0, 0.75, 0.0, 0.05, "wood_dark")
        p.box(x0, x1, 0.75, H, 0.0, 0.02, "paper")
        p.box(x0, x1, 0.75, 0.81, 0.0, 0.06, "wood_dark")
        for k in range(1, 4):
            x = x0 + (x1 - x0) * k / 4
            p.box(x - 0.015, x + 0.015, 0.81, H, 0.02, 0.05, "wood_dark")
        for k in range(1, 6):
            y = 0.81 + (H - 0.81) * k / 6
            p.box(x0, x1, y - 0.015, y + 0.015, 0.02, 0.05, "wood_dark")
        p.loft([(1.04, circ(0.05, 8, s * 0.1, 0.07)), (1.16, circ(0.05, 8, s * 0.1, 0.07))], "brass")
    # 문턱 돌
    p.box(-W - 0.2, W + 0.2, -0.02, 0.1, -0.05, 0.3, "stone2", bevel=0.02)
    return p.finish()


def stone_foot():
    """돌 축대 1m (X 를 따라, 밑 y=0, 높이 1, 벽면 z=0 에서 앞으로 0.16): 크기 다른 돌 두 줄 + 윗단 눈"""
    p = Piece("stone_foot")
    rng = Rng(17)
    for row, (y0, y1) in enumerate(((0.0, 0.5), (0.5, 0.92))):
        x = -0.5
        while x < 0.49:
            w = min(rng.f(0.28, 0.5), 0.5 - x)
            if 0.5 - (x + w) < 0.12:
                w = 0.5 - x
            out = rng.f(0.1, 0.16)
            p.box(x + 0.012, x + w - 0.012, y0 + 0.012, y1 - 0.012, 0.0, out, "stone" if (row + int(x * 7)) % 3 else "stone2")
            x += w
    p.box(-0.5, 0.5, 0.0, 0.92, 0.0, 0.06, "stone2")       # 줄눈 (틈 메움)
    p.box(-0.52, 0.52, 0.9, 1.0, -0.02, 0.22, "stone2", bevel=0.025)
    p.box(-0.5, 0.5, 1.0, 1.06, 0.0, 0.18, "snow", bevel=0.02)
    return p.finish()


def bell():
    """매단 놋쇠 종 (위 고리 y=0, 높이 0.6): 고리 + 몸 + 띠 + 입술"""
    p = Piece("bell")
    p.loft([(-0.1, circ(0.03, 6)), (0.0, circ(0.03, 6))], "wood_dark")
    prof = [(-0.6, 0.24), (-0.55, 0.25), (-0.5, 0.22), (-0.35, 0.18), (-0.2, 0.16), (-0.12, 0.13), (-0.08, 0.08)]
    p.loft([(y, circ(r, 12)) for (y, r) in prof], "brass")
    p.loft([(-0.42, circ(0.205, 12)), (-0.38, circ(0.2, 12))], "gold")
    return p.finish()


# ================================================================ 석등

def stone_lantern():
    """큰 석등 (발자국 1.6, 높이 4.6, 밑동 원점, 평평한 윗면): 팔각 받침 - 기둥 - 연꽃 받침 - 불 창 - 기와 지붕 - 보주 자리"""
    p = Piece("stone_lantern")
    p.loft([(0.0, octa(0.86)), (0.35, octa(0.86)), (0.42, octa(0.78)), (0.7, octa(0.72)), (0.78, octa(0.6))], "stone")
    p.loft([(0.78, octa(0.36)), (2.1, octa(0.32))], "stone")
    p.loft([(2.1, octa(0.42)), (2.3, octa(0.66)), (2.45, octa(0.72))], "stone")
    # 불 창 (네 기둥 + 빛)
    for k in range(4):
        a = TAU * k / 4 + math.pi / 4
        c = (math.cos(a) * 0.46, math.sin(a) * 0.46)
        p.loft([(2.45, octa(0.1, *c)), (3.35, octa(0.1, *c))], "stone")
    p.loft([(2.5, octa(0.42)), (3.3, octa(0.42))], "glow")
    p.loft([(3.35, octa(0.62)), (3.5, octa(0.88)), (3.62, octa(0.98)), (3.8, octa(0.7)), (4.3, octa(0.5)), (4.45, octa(0.56)), (4.6, octa(0.5))], "stone2")
    p.loft([(3.6, octa(0.92)), (3.75, octa(0.85)), (3.95, octa(0.55))], "snow", cap0=False)
    for k in range(8):
        a = TAU * k / 8 + math.pi / 8
        icicle(p, math.cos(a) * 0.93, 3.57, math.sin(a) * 0.93, 0.12 + 0.1 * (k % 3))
    return p.finish()


def lantern_small():
    """작은 석등 (발자국 1.4, 높이 1.1, 평평한 윗면): 낮고 넓은 받침 + 빛 창 + 넓적한 지붕돌"""
    p = Piece("lantern_small")
    p.loft([(0.0, octa(0.72)), (0.22, octa(0.72)), (0.3, octa(0.6))], "stone")
    for k in range(4):
        a = TAU * k / 4 + math.pi / 4
        c = (math.cos(a) * 0.4, math.sin(a) * 0.4)
        p.loft([(0.3, octa(0.09, *c)), (0.78, octa(0.09, *c))], "stone")
    p.loft([(0.32, octa(0.36)), (0.76, octa(0.36))], "glow")
    p.loft([(0.78, octa(0.6)), (0.88, octa(0.76)), (0.98, octa(0.74)), (1.1, octa(0.58))], "stone2")
    p.loft([(0.96, octa(0.7)), (1.12, octa(0.56))], "snow", cap0=False)
    return p.finish()


# ================================================================ 하늘 제단·담장

def altar_slab():
    """하늘 제단 돌판 (X 6 x Z 3, 윗면 y=0, 두께 0.5): 깎은 테두리 돌 + 가운데 팔각 문양 + 밑의 거꾸로 선 바위 + 매단 등"""
    p = Piece("altar_slab")
    rng = Rng(29)
    p.box(-3.0, 3.0, -0.5, -0.06, -1.5, 1.5, "stone2", bevel=0.06)
    p.box(-2.95, 2.95, -0.08, 0.0, -1.45, 1.45, "stone", bevel=0.03)
    # 테두리 돌 줄눈
    for x in (-2.0, -1.0, 0.0, 1.0, 2.0):
        for s in (-1, 1):
            p.box(x - 0.02, x + 0.02, -0.45, -0.1, s * 1.5 - 0.01, s * 1.5 + 0.01, "window")
    # 팔각 문양 (판에 박힌 놋쇠 + 짙은 돌)
    p.loft([(-0.002, octa(1.2)), (0.004, octa(1.2))], "roof_tile")
    p.loft([(0.004, octa(1.02)), (0.008, octa(1.02))], "stone2")
    ring_o, ring_i = octa(0.86), octa(0.7)
    for k in range(8):
        j = (k + 1) % 8
        flat_pts = [ring_i[k], ring_i[j], ring_o[j], ring_o[k]]
        p.loft([(0.006, flat_pts), (0.012, flat_pts)], "gold")
    p.loft([(0.006, octa(0.32)), (0.012, octa(0.32))], "gold")
    # 밑의 거꾸로 선 바위 (뿌리처럼 가늘어짐)
    for (cx, cz, r, d) in ((0.0, 0.0, 1.3, 2.4), (-1.8, 0.2, 0.8, 1.4), (1.9, -0.3, 0.75, 1.3)):
        loops = []
        for i in range(5):
            t = i / 4
            rr = r * (1 - t * 0.85)
            pts = [(cx + math.cos(TAU * k / 8) * rr * rng.f(0.85, 1.1), cz + math.sin(TAU * k / 8) * rr * 0.7 * rng.f(0.85, 1.1)) for k in range(8)]
            loops.append((-0.48 - d * t, pts))
        p.loft(list(reversed(loops)), "stone2")
    # 양 끝 매단 등
    for x in (-2.6, 2.6):
        p.loft([(-0.9, circ(0.015, 4, x, 0)), (-0.5, circ(0.015, 4, x, 0))], "wood_dark")
        p.loft([(-1.35, circ(0.16, 8, x, 0)), (-1.3, circ(0.2, 8, x, 0)), (-1.0, circ(0.2, 8, x, 0)), (-0.95, circ(0.16, 8, x, 0))], "glow")
        p.loft([(-0.95, circ(0.24, 8, x, 0)), (-0.88, circ(0.12, 8, x, 0))], "lacquer")
    # 윗면 가장자리 눈
    for s in (-1, 1):
        p.box(-2.9, 2.9, 0.0, 0.05, s * 1.42 - 0.06, s * 1.42 + 0.06, "snow", bevel=0.02)
    return p.finish()


def snow_wall():
    """눈 담장 (X 를 따라 길이 6, 두께 0.6, 높이 4): 돌 쌓기 (크기 다른 돌) + 기와 지붕 덮개 + 눈 + 고드름"""
    p = Piece("snow_wall")
    rng = Rng(31)
    L, H = 6.0, 4.0
    p.box(-L / 2, L / 2, 0.0, H - 0.4, -0.26, 0.26, "stone2")
    y = 0.0
    row = 0
    while y < H - 0.45:
        h = min(rng.f(0.45, 0.7), H - 0.4 - y)
        for s in (-1, 1):
            x = -L / 2
            if row % 2:
                x += 0.3
                p.box(-L / 2, x - 0.015, y + 0.015, y + h - 0.015, s * 0.26 - 0.04 if s < 0 else 0.22, s * 0.26 + 0.04 if s > 0 else -0.22, "stone")
            while x < L / 2 - 0.01:
                w = min(rng.f(0.7, 1.3), L / 2 - x)
                if L / 2 - (x + w) < 0.2:
                    w = L / 2 - x
                z0, z1 = (0.22, 0.3 + rng.f(0, 0.03)) if s > 0 else (-0.3 - rng.f(0, 0.03), -0.22)
                p.box(x + 0.015, x + w - 0.015, y + 0.015, y + h - 0.015, z0, z1, "stone" if (row + int(x * 3)) % 3 else "stone2")
                x += w
        y += h
        row += 1
    # 기와 덮개 (양쪽으로 기운 맞배)
    yb = H - 0.42
    for s in (-1, 1):
        prof = [(0.0, yb + 0.42), (s * 0.55, yb + 0.12), (s * 0.55, yb + 0.04), (0.0, yb + 0.34)]
        if s < 0:
            prof = list(reversed(prof))
        p.prism(prof, -L / 2 - 0.1, L / 2 + 0.1, "roof_tile")
        sn = [(0.0, yb + 0.5), (s * 0.45, yb + 0.22), (s * 0.4, yb + 0.16), (0.0, yb + 0.42)]
        if s < 0:
            sn = list(reversed(sn))
        p.prism(sn, -L / 2 - 0.05, L / 2 + 0.05, "snow", smooth=True)
        for k in range(9):
            icicle(p, -L / 2 + 0.3 + k * 0.68 + rng.f(-0.1, 0.1), yb + 0.06, s * 0.55, rng.f(0.12, 0.35))
    p.box(-L / 2 - 0.12, L / 2 + 0.12, yb + 0.36, yb + 0.48, -0.08, 0.08, "roof_tile", bevel=0.03)
    return p.finish()


# ================================================================ 움직이는 장치

def lantern_deck():
    """하늘 등불 발판 (윗면 y=0, 반지름 1.3): 팔각 나무 마루 + 옻칠 테 + 밑에 매단 큰 종이 등 (빛) + 술"""
    p = Piece("lantern_deck")
    p.loft([(-0.24, octa(1.22)), (-0.05, octa(1.3)), (0.0, octa(1.26))], "wood_dark")
    for k in range(8):
        a0 = TAU * k / 8 + math.pi / 8
        a1 = TAU * (k + 1) / 8 + math.pi / 8
        pts = [(math.cos(a0) * 1.31, math.sin(a0) * 1.31), (math.cos(a1) * 1.31, math.sin(a1) * 1.31),
               (math.cos(a1) * 1.16, math.sin(a1) * 1.16), (math.cos(a0) * 1.16, math.sin(a0) * 1.16)]
        p.loft([(-0.2, pts), (0.012, pts)], "lacquer")
    # 마루 널 줄
    for k in range(-3, 4):
        p.box(k * 0.3 - 0.01, k * 0.3 + 0.01, -0.01, 0.006, -1.0, 1.0, "window")
    # 밑에 매단 등 (낮게 내려앉아도 땅에 닿지 않게 짧게): 가운데 큰 등 + 둘레 작은 등 넷
    p.loft([(-0.3, octa(0.34)), (-0.22, octa(0.2))], "lacquer")
    p.loft([(-0.86, octa(0.36)), (-0.8, octa(0.46)), (-0.5, octa(0.5)), (-0.36, octa(0.36))], "glow")
    for k in range(8):
        a = TAU * k / 8 + math.pi / 8
        path = [Vector((math.cos(a) * r, y, math.sin(a) * r)) for (y, r) in ((-0.82, 0.4), (-0.78, 0.48), (-0.5, 0.52), (-0.38, 0.4))]
        ptube(p, path, 0.016, "wood_dark", seg=4)
    p.loft([(-0.92, octa(0.3)), (-0.86, octa(0.38))], "lacquer")
    p.loft([(-1.05, circ(0.06, 6)), (-0.92, circ(0.03, 6))], "gold")
    for k in range(4):
        a = TAU * k / 4
        cx, cz = math.cos(a) * 1.0, math.sin(a) * 1.0
        p.loft([(-0.42, circ(0.012, 4, cx, cz)), (-0.24, circ(0.012, 4, cx, cz))], "wood_dark")
        p.loft([(-0.68, circ(0.1, 6, cx, cz)), (-0.62, circ(0.13, 6, cx, cz)), (-0.46, circ(0.13, 6, cx, cz)), (-0.42, circ(0.1, 6, cx, cz))], "glow")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [eave(), eave_corner(), lac_post(), lac_beam(), lattice(), lattice_door(), stone_foot(), bell(),
           stone_lantern(), lantern_small(), altar_slab(), snow_wall(), lantern_deck()]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp") or o.name.startswith("cutter"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    path = os.path.join(out_dir, "temple_kit.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":
    main()
