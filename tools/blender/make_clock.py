"""F 거대 시계탑 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

크림색 벽 + 호두나무 + 따뜻한 놋쇠, 뒤에서 빛이 비치는 우윳빛 시계판.
- 구조물: 시계함(cabinet), 태엽 탑(spring), 태엽 단(winder), 디딤 상자(step), 공구 상자(chest), 달리는 벽(pipewall),
  괘종시계(longcase, 부서짐), 톱니 계단(gear_post + gear_step)
- 움직이는 것: 시곗바늘 다리(hand)와 굴대(arbor), 종(bell), 종 계단(piston), 톱니 승강기(wheel, wheel_post, basket),
  큰 추(pendulum), 벽 톱니(gear_big)
- 큰 방: 벽(hall_side), 시계판(hall_dial), 창(hall_window), 천장(hall_roof), 바닥 가장자리(edge_tooth, edge_lamp)

좌표·재질 규칙은 make_ruins.py 와 같다. "brass" 는 놓을 때 구릿빛(brass2)으로 바꿔 칠하기도 한다.
게임 쪽: scripts/arena/clock_layout.gd, clock_motion.gd

실행 (pip install bpy):
    python tools/blender/make_clock.py -- <저장소 루트>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, ptube, flat, sweep, merge_into, emblem  # noqa: E402

TAU = math.tau


def circ(r, n=16, cx=0.0, cz=0.0):
    return [(cx + math.cos(TAU * k / n) * r, cz + math.sin(TAU * k / n) * r) for k in range(n)]


def side(p, build, T):
    q = Piece("_tmp")
    build(q)
    merge_into(p, q, T)


def rot_y(a, at=(0, 0, 0)):
    c, s = math.cos(a), math.sin(a)
    return lambda v: Vector((v.x * c + v.z * s + at[0], v.y + at[1], -v.x * s + v.z * c + at[2]))


def lay(at=(0, 0, 0)):
    """xy 평면에 그린 것을 바닥에 눕힌다 (앞면 +z → 위 +y)"""
    return lambda v: Vector((v.x + at[0], v.z + at[1], -v.y + at[2]))


def gear_pts(n, r0, r1, duty=0.5):
    """톱니 둘레 점: 이 뿌리 r0, 이 끝 r1"""
    pts = []
    for k in range(n):
        a = TAU * k / n
        w = TAU / n
        for f, r in ((-0.30, r0), (-0.17, r1), (0.17, r1), (0.30, r0)):
            pts.append((math.cos(a + f * w) * r, math.sin(a + f * w) * r))
    return pts


def ann(p, r0, r1, z0, t, m, n=32, cx=0.0, cy=0.0):
    """xy 평면 고리 (z0 에서 앞으로 t)"""
    for k in range(n):
        a0, a1 = TAU * k / n, TAU * (k + 1) / n
        flat(p, [(cx + math.cos(a0) * r0, cy + math.sin(a0) * r0), (cx + math.cos(a0) * r1, cy + math.sin(a0) * r1),
                 (cx + math.cos(a1) * r1, cy + math.sin(a1) * r1), (cx + math.cos(a1) * r0, cy + math.sin(a1) * r0)], z0, t, m)


def disc(p, r, z0, t, m, n=24, cx=0.0, cy=0.0):
    flat(p, [(cx + math.cos(TAU * k / n) * r, cy + math.sin(TAU * k / n) * r) for k in range(n)], z0, t, m)


def gear_rim(p, n, r_in, r0, r1, z0, t, m):
    """가운데가 뚫린 톱니 테: 안쪽 원과 이빨 둘레 사이를 띠로 채운다"""
    out = gear_pts(n, r0, r1)
    N = len(out)
    rr = []
    for i in range(N + 1):
        ox, oy = out[i % N]
        a = math.atan2(oy, ox)
        ix, iy = math.cos(a) * r_in, math.sin(a) * r_in
        rr.append([Vector((ix, iy, z0)), Vector((ox, oy, z0)), Vector((ox, oy, z0 + t)), Vector((ix, iy, z0 + t))])
    sweep(p, rr, m, cap0=False, cap1=False, smooth=False)


def spokes(p, k, r0, r1, w0, w1, z0, t, m, off=0.0):
    for i in range(k):
        a = TAU * i / k + off
        d, s = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        flat(p, [(d[0] * r0 - s[0] * w0, d[1] * r0 - s[1] * w0), (d[0] * r1 - s[0] * w1, d[1] * r1 - s[1] * w1),
                 (d[0] * r1 + s[0] * w1, d[1] * r1 + s[1] * w1), (d[0] * r0 + s[0] * w0, d[1] * r0 + s[1] * w0)], z0, t, m)


def dial(p, r, z, m_ink="navy", face="dial", rim="brass", hour=10.0, minute=2.0, n=48):
    """작은 시계판 (xy 평면, 앞 +z)"""
    disc(p, r, z, 0.03, face, n)
    ann(p, r * 0.96, r * 1.1, z - 0.04, 0.14 * min(1.0, r) + 0.05, rim, n)
    for k in range(12):
        a = TAU * k / 12
        big = k % 3 == 0
        c, s = math.sin(a), math.cos(a)
        r0, r1, w = (0.68 if big else 0.76) * r, 0.9 * r, (0.045 if big else 0.022) * r
        flat(p, [(c * r0 + s * w, s * r0 - c * w), (c * r1 + s * w, s * r1 - c * w), (c * r1 - s * w, s * r1 + c * w), (c * r0 - s * w, s * r0 + c * w)][::-1], z + 0.03, 0.02, m_ink)
    for v, ln, w in ((hour / 12, 0.48, 0.05), (minute / 12, 0.78, 0.034)):
        a = TAU * v
        c, s = math.sin(a), math.cos(a)
        pts = [(-c * 0.12 * r, -s * 0.12 * r), (c * ln * 0.55 * r + s * w * r * 1.3, s * ln * 0.55 * r - c * w * r * 1.3), (c * ln * r, s * ln * r), (c * ln * 0.55 * r - s * w * r * 1.3, s * ln * 0.55 * r + c * w * r * 1.3)]
        flat(p, pts, z + 0.05, 0.03, m_ink)
    disc(p, 0.07 * r, z + 0.05, 0.06, rim, 12)


# ================================================================ 구조물

def cabinet():
    """9 x 5.25 x 3.6 시계함: 호두나무 큰 장, 앞(+z)에 시계판과 유리 진열창 속 톱니, 옆 세로 기둥"""
    p = Piece("cabinet")
    hx, hz, H = 4.5, 1.8, 5.25
    p.rbox(hx, hz, 0.0, 0.5, 0.08, 0.05, "wood_dark", steps=2, n=2)
    p.rbox(hx - 0.06, hz - 0.06, 0.48, 0.1, 0.07, 0.03, "brass", steps=1, n=2)
    p.box(-hx + 0.22, hx - 0.22, 0.5, H - 0.5, -hz + 0.2, hz - 0.2, "wood")
    p.rbox(hx - 0.1, hz - 0.1, H - 0.72, 0.24, 0.07, 0.05, "wood_dark", steps=2, n=2)
    p.rbox(hx, hz, H - 0.5, 0.49, 0.08, 0.08, "wood_dark", steps=3, n=2)
    p.rbox(hx + 0.012, hz + 0.012, H - 0.3, 0.08, 0.08, 0.02, "brass", steps=1, n=2)
    p.box(-hx + 0.35, hx - 0.35, H - 0.02, H + 0.004, -hz + 0.35, hz - 0.35, "teal")
    p.box(-hx + 0.28, hx - 0.28, H - 0.02, H - 0.002, -hz + 0.28, hz - 0.28, "brass")
    # 세로 기둥 (모서리와 앞뒤 가운데 둘)
    for sz in (-1, 1):
        for x in (-hx + 0.24, -1.55, 1.55, hx - 0.24):
            p.loft([(0.55, circ(0.2, 12, x, sz * (hz - 0.16))), (0.75, circ(0.13, 12, x, sz * (hz - 0.16))), (H - 1.1, circ(0.12, 12, x, sz * (hz - 0.16))), (H - 0.85, circ(0.2, 12, x, sz * (hz - 0.16))), (H - 0.7, circ(0.22, 12, x, sz * (hz - 0.16)))], "brass")
    for sz in (-1, 1):
        def front(q):
            z = hz - 0.2
            # 가운데 큰 시계판
            def d(q2):
                dial(q2, 1.12, 0.0, hour=10 if sz > 0 else 4, minute=2)
            side(q, d, lambda v: Vector((v.x, v.y + 3.12, v.z + z)))
            q.rbox(0.9, 0.05, 0.75, 1.0, 0.02, 0.03, "wood_dark", steps=1, n=2, cz=z)
            emblem(q, 0.0, 1.25, z + 0.05, 1.25, "brass")
            # 양옆 진열창: 안에 톱니 셋
            for s in (-1, 1):
                cx = s * 2.95
                q.rbox(1.12, 0.06, 0.8, 3.5, 0.03, 0.04, "brass", steps=1, n=2, cx=cx, cz=z)
                q.rbox(1.0, 0.085, 0.92, 3.26, 0.03, 0.03, "window", steps=1, n=2, cx=cx, cz=z)
                for gx_, gy, gr, n, m in ((cx - 0.2, 3.25, 0.62, 16, "brass"), (cx + 0.34, 2.28, 0.48, 12, "brass2"), (cx - 0.3, 1.55, 0.5, 13, "brass")):
                    def g(q2):
                        gear_rim(q2, n, gr * 0.68, gr * 0.86, gr, 0.0, 0.05, m)
                        spokes(q2, 5, gr * 0.12, gr * 0.72, 0.04, 0.03, 0.005, 0.035, m)
                        disc(q2, gr * 0.2, 0.0, 0.07, m, 12)
                    side(q, g, lambda v, gx_=gx_, gy=gy: Vector((v.x + gx_, v.y + gy, v.z + z + 0.08)))
        side(p, front, rot_y(0.0 if sz > 0 else math.pi))
    for sx in (-1, 1):
        def end(q):
            q.rbox(1.05, 0.05, 0.85, 3.35, 0.03, 0.03, "wood_dark", steps=1, n=2)
            q.rbox(0.8, 0.07, 1.1, 2.85, 0.02, 0.03, "wood", steps=1, n=2)
            emblem(q, 0.0, 2.5, 0.07, 2.2, "brass")
        side(p, end, rot_y(sx * math.pi / 2, (sx * (hx - 0.24), 0, 0)))
    return p.finish()


def spring():
    """3.2 x 5.25 x 3.2 태엽 탑: 네 기둥 사이에 감긴 태엽(놋쇠 나선), 위아래 두꺼운 판, 앞(+z) 작은 압력 시계"""
    p = Piece("spring")
    h, H = 1.6, 5.25
    p.rbox(h, h, 0.0, 0.45, 0.12, 0.06, "wood_dark", steps=2, n=3)
    p.rbox(h - 0.12, h - 0.12, 0.42, 0.14, 0.1, 0.04, "brass", steps=2, n=3)
    p.rbox(h - 0.1, h - 0.1, H - 0.7, 0.24, 0.12, 0.06, "brass", steps=2, n=3)
    p.rbox(h, h, H - 0.48, 0.47, 0.14, 0.08, "wood_dark", steps=3, n=3)
    p.rbox(h - 0.22, h - 0.22, H - 0.02, 0.018, 0.1, 0.004, "brass", steps=1, n=3)
    p.rbox(h - 0.3, h - 0.3, H - 0.02, 0.024, 0.1, 0.004, "teal", steps=1, n=3)
    p.loft([(0.5, circ(0.62, 20)), (H - 0.6, circ(0.62, 20))], "teal")
    path = []
    turns, n = 7, 7 * 18
    for i in range(n + 1):
        a = TAU * turns * i / n
        path.append(Vector((math.cos(a) * 1.02, 0.72 + (H - 1.6) * i / n, math.sin(a) * 1.02)))
    ptube(p, path, 0.15, "brass", seg=8)
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = (sx * (h - 0.26), sz * (h - 0.26))
            p.loft([(0.5, circ(0.2, 12, *c)), (0.75, circ(0.2, 12, *c)), (0.82, circ(0.13, 12, *c)), (H - 1.05, circ(0.13, 12, *c)), (H - 0.95, circ(0.2, 12, *c)), (H - 0.6, circ(0.2, 12, *c))], "stone")
            for y in (1.9, 3.3):
                p.loft([(y, circ(0.17, 12, *c)), (y + 0.14, circ(0.17, 12, *c))], "brass")
    for sz in (0.0, math.pi):
        def g(q):
            q.box(-0.9, 0.9, 2.35, 2.5, -0.06, 0.04, "wood_dark", bevel=0.02)
            side(q, lambda q2: dial(q2, 0.46, 0.0, hour=7.5, minute=7.5, n=24), lambda v: Vector((v.x, v.y + 2.42, v.z + 0.05)))
        side(p, g, rot_y(sz, (0, 0, math.cos(sz) * (h - 0.2))))
    return p.finish()


def winder():
    """4 x 2.4 x 4 태엽 감는 단: 나무 큰 북통 + 놋쇠 띠, 옆마다 열쇠 구멍"""
    p = Piece("winder")
    h, H = 2.0, 2.4
    p.rbox(h, h, 0.0, 0.34, 0.14, 0.06, "wood_dark", steps=2, n=3)
    p.rbox(h - 0.16, h - 0.16, 0.3, H - 0.6, 0.12, 0.02, "stone", steps=1, n=3)
    p.rbox(h, h, H - 0.36, 0.35, 0.16, 0.08, "wood_dark", steps=3, n=3)
    p.rbox(h + 0.012, h + 0.012, H - 0.22, 0.07, 0.16, 0.02, "brass", steps=1, n=3)
    p.rbox(h - 0.3, h - 0.3, H - 0.02, 0.018, 0.1, 0.004, "brass", steps=1, n=3)
    p.rbox(h - 0.36, h - 0.36, H - 0.02, 0.024, 0.1, 0.004, "wood", steps=1, n=3)
    for a in range(4):
        def f(q):
            z = h - 0.16
            for s in (-1, 1):
                q.rbox(0.13, 0.08, 0.32, H - 0.66, 0.04, 0.02, "wood", steps=1, n=2, cx=s * 1.62, cz=z)
            ann(q, 0.42, 0.56, z, 0.07, "brass", 24, 0.0, 1.18)
            disc(q, 0.43, z, 0.035, "teal", 24, 0.0, 1.18)
            disc(q, 0.13, z + 0.03, 0.02, "navy", 12, 0.0, 1.28)
            flat(q, [(-0.05, 0.9), (0.05, 0.9), (0.08, 1.25), (-0.08, 1.25)], z + 0.03, 0.02, "navy")
            for s in (-1, 1):
                for y in (0.62, 1.74):
                    disc(q, 0.06, z, 0.04, "brass", 8, s * 1.1, y)
        side(p, f, rot_y(a * math.pi / 2))
    return p.finish()


def step():
    """2.4 x 1.2 x 2 디딤 상자"""
    p = Piece("step")
    p.rbox(1.2, 1.0, 0.0, 0.2, 0.08, 0.04, "wood_dark", steps=2, n=2)
    p.rbox(1.08, 0.88, 0.18, 0.8, 0.06, 0.02, "wood", steps=1, n=2)
    p.rbox(1.2, 1.0, 0.96, 0.235, 0.1, 0.05, "wood_dark", steps=2, n=2)
    p.rbox(1.21, 1.01, 1.05, 0.05, 0.1, 0.02, "brass", steps=1, n=2)
    p.rbox(0.98, 0.78, 1.18, 0.022, 0.06, 0.004, "teal", steps=1, n=2)
    for a in range(4):
        w = 0.88 if a % 2 == 0 else 1.08
        def f(q):
            ann(q, 0.2, 0.28, w, 0.05, "brass", 16, 0.0, 0.58)
            for s in (-1, 1):
                q.box(s * 0.62 - 0.05, s * 0.62 + 0.05, 0.2, 0.97, w - 0.02, w + 0.05, "brass", bevel=0.01)
        side(p, f, rot_y(a * math.pi / 2))
    return p.finish()


def chest():
    """1.6 x 1.1 x 3 부품 상자: 뚜껑이 평평한 나무 궤, 놋쇠 띠"""
    p = Piece("chest")
    p.rbox(0.74, 1.44, 0.0, 0.8, 0.05, 0.03, "wood", steps=1, n=2)
    p.rbox(0.8, 1.5, 0.76, 0.335, 0.08, 0.06, "wood_dark", steps=3, n=2)
    p.rbox(0.8, 1.5, 0.0, 0.14, 0.06, 0.03, "wood_dark", steps=1, n=2)
    for z in (-1.0, 0.0, 1.0):
        p.box(-0.79, 0.79, 0.1, 0.8, z - 0.09, z + 0.09, "brass", bevel=0.02)
        p.box(-0.815, 0.815, 0.78, 1.1, z - 0.09, z + 0.09, "brass", bevel=0.02)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.76, s * 0.86))
        p.box(x0, x1, 0.55, 0.9, -0.16, 0.16, "coral", bevel=0.03)
    return p.finish()


def pipewall():
    """0.6 x 4 x 6 달리는 벽: 나무 틀에 세운 종 막대(놋쇠 관)와 크림 판"""
    p = Piece("pipewall")
    p.box(-0.16, 0.16, 0.3, 3.8, -2.9, 2.9, "stone")
    p.box(-0.3, 0.3, 0.0, 0.36, -3.0, 3.0, "wood_dark", bevel=0.05)
    p.box(-0.3, 0.3, 3.66, 3.995, -3.0, 3.0, "wood_dark", bevel=0.06)
    p.box(-0.27, 0.27, 3.58, 3.66, -2.95, 2.95, "brass")
    p.box(-0.27, 0.27, 0.36, 0.44, -2.95, 2.95, "brass")
    for z in (-2.86, 0.0, 2.86):
        p.box(-0.28, 0.28, 0.34, 3.68, z - 0.14, z + 0.14, "wood", bevel=0.03)
    for s in (-1, 1):
        for half in (-1, 1):
            for k in range(8):
                z = half * (0.36 + k * 0.32)
                y0 = 0.62 + 0.16 * k if half > 0 else 0.62 + 0.16 * (7 - k)
                ptube(p, [Vector((s * 0.21, y0, z)), Vector((s * 0.21, 3.5, z))], 0.085, "brass", seg=10)
    return p.finish()


def longcase():
    """1.8 x 5 x 1.8 괘종시계 (부서진다): 네 면 모두 시계판, 아래 유리창 속 추"""
    p = Piece("longcase")
    h, H = 0.9, 5.0
    p.rbox(h, h, 0.0, 0.5, 0.06, 0.05, "wood_dark", steps=2, n=2)
    p.rbox(h - 0.08, h - 0.08, 0.48, 0.1, 0.05, 0.03, "brass", steps=1, n=2)
    p.rbox(h - 0.2, h - 0.2, 0.5, 2.7, 0.05, 0.01, "wood", steps=1, n=2)
    p.rbox(h - 0.05, h - 0.05, 3.1, 0.16, 0.05, 0.04, "wood_dark", steps=2, n=2)
    p.rbox(h - 0.1, h - 0.1, 3.2, 1.4, 0.05, 0.01, "wood", steps=1, n=2)
    p.rbox(h, h, H - 0.45, 0.445, 0.08, 0.1, "wood_dark", steps=3, n=2)
    p.rbox(h + 0.01, h + 0.01, H - 0.3, 0.07, 0.08, 0.02, "brass", steps=1, n=2)
    p.rbox(h - 0.22, h - 0.22, H - 0.02, 0.022, 0.04, 0.004, "teal", steps=1, n=2)
    for a in range(4):
        def f(q):
            z = h - 0.2
            side(q, lambda q2: dial(q2, 0.58, 0.0, hour=1.7 + a * 3, minute=9, n=28), lambda v: Vector((v.x, v.y + 3.9, v.z + h - 0.1)))
            q.rbox(0.42, 0.04, 0.85, 2.1, 0.02, 0.02, "brass", steps=1, n=2, cz=z)
            q.rbox(0.35, 0.055, 0.92, 1.96, 0.02, 0.02, "window", steps=1, n=2, cz=z)
            q.box(-0.025, 0.025, 1.5, 2.86, z + 0.05, z + 0.08, "brass")
            disc(q, 0.22, z + 0.05, 0.06, "brass", 18, 0.0, 1.4)
        side(p, f, rot_y(a * math.pi / 2))
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = (sx * (h - 0.2), sz * (h - 0.2))
            p.loft([(0.6, circ(0.1, 8, *c)), (3.1, circ(0.1, 8, *c))], "brass")
    return p.finish()


def gear_post():
    """톱니 계단 기둥 (높이 1, 늘려 쓴다; 반지름 1.05): 골진 나무 북통"""
    p = Piece("gear_post")
    n = 16
    pts = []
    for k in range(n):
        a = TAU * k / n
        for f, r in ((-0.36, 1.02), (0.36, 1.02), (0.42, 0.92), (0.58, 0.92)):
            pts.append((math.cos(a + f * TAU / n) * r, math.sin(a + f * TAU / n) * r))
    p.loft([(0.0, circ(1.2, 32)), (0.1, circ(1.2, 32)), (0.12, circ(1.08, 32))], "brass")
    p.loft([(0.1, pts), (0.92, pts)], "wood")
    p.loft([(0.88, circ(1.08, 32)), (0.9, circ(1.18, 32)), (1.0, circ(1.18, 32))], "brass")
    return p.finish()


def gear_step():
    """도는 톱니 발판 (윗면 y=0, 반지름 1.4, 두께 0.35)"""
    p = Piece("gear_step")
    def g(q):
        pts = gear_pts(16, 1.22, 1.42)
        flat(q, pts, -0.35, 0.33, "brass")
        ann(q, 0.98, 1.14, -0.03, 0.035, "stone", 32)
        for k in range(6):
            a = TAU * k / 6
            c, s = math.cos(a), math.sin(a)
            flat(q, [(c * 0.4 - s * 0.05, s * 0.4 + c * 0.05), (c * 0.4 + s * 0.05, s * 0.4 - c * 0.05), (c * 0.9 + s * 0.22, s * 0.9 - c * 0.22), (c * 0.94, s * 0.94), (c * 0.9 - s * 0.22, s * 0.9 + c * 0.22)], -0.03, 0.035, "wood_dark")
        disc(q, 0.32, -0.03, 0.036, "teal", 6)
    side(p, g, lay())
    return p.finish()


# ================================================================ 움직이는 것

def hand():
    """시곗바늘 다리 24.8 x 2.2 (윗면 y=0): 남색 바늘 + 놋쇠 테, 양 끝 창날 장식, 가운데 둥근 판"""
    p = Piece("hand")
    hl, hw = 12.4, 1.1
    # 몸통은 놋쇠 테보다 안쪽에서 끝난다 (옆면이 같은 평면에 겹치면 멀리서 두 색이 번갈아 반짝인다)
    p.box(-hl + 0.06, hl - 0.06, -0.4, -0.02, -hw + 0.06, hw - 0.06, "navy", bevel=0.05)
    for s in (-1, 1):
        z0, z1 = sorted((s * (hw - 0.14), s * (hw + 0.0)))
        p.box(-hl, hl, -0.45, 0.0, z0, z1, "brass", bevel=0.03)
        x0, x1 = sorted((s * (hl - 0.2), s * hl))
        p.box(x0, x1, -0.45, 0.0, -hw, hw, "brass", bevel=0.03)
    for k in range(-11, 12):
        if abs(k) < 2:
            continue
        p.box(k * 1.05 - 0.05, k * 1.05 + 0.05, -0.05, 0.004, -hw + 0.18, hw - 0.18, "teal")
    def top(q):
        disc(q, 1.08, -0.02, 0.024, "brass", 32)
        disc(q, 0.9, -0.02, 0.028, "stone", 32)
        disc(q, 0.34, -0.02, 0.032, "coral", 6)
        for s in (-1, 1):
            flat(q, [(s * 10.0, 0.0), (s * 10.9, -0.55 * s), (s * 11.95, 0.0), (s * 10.9, 0.55 * s)], -0.02, 0.026, "brass")
            flat(q, [(s * 10.4, 0.0), (s * 10.95, -0.3 * s), (s * 11.55, 0.0), (s * 10.95, 0.3 * s)], -0.02, 0.03, "coral")
    side(p, top, lay())
    # 아래 갈비와 트러스
    ptube(p, [Vector((-10.5, -0.42, 0)), Vector((-5, -0.8, 0)), Vector((0, -0.95, 0)), Vector((5, -0.8, 0)), Vector((10.5, -0.42, 0))], 0.12, "brass", seg=8)
    p.loft([(-1.05, circ(0.7, 24)), (-0.4, circ(1.0, 24))], "brass")
    return p.finish()


def arbor():
    """바늘을 매단 굴대 (바늘 윗면이 원점, 위로 20m)와 네 사슬. 사람이 지나갈 수 있게 아주 가늘다"""
    p = Piece("arbor")
    p.loft([(3.4, circ(0.14, 12)), (20.0, circ(0.14, 12))], "metal")
    p.loft([(3.2, circ(0.4, 16)), (3.5, circ(0.55, 16)), (3.8, circ(0.4, 16))], "brass")
    for k in range(4):
        a = TAU * k / 4 + math.pi / 4
        ptube(p, [Vector((math.cos(a) * 0.35, 3.4, math.sin(a) * 0.35)), Vector((math.cos(a) * 0.95, 0.0, math.sin(a) * 0.95))], 0.035, "metal", seg=6)
    return p.finish()


def bell():
    """큰 종 (매단 자리가 원점, 아래로 7m)"""
    p = Piece("bell")
    prof = [(0.0, 0.5), (-0.5, 1.1), (-1.2, 1.7), (-3.0, 2.2), (-4.6, 2.9), (-5.6, 3.9), (-6.0, 4.2), (-6.25, 4.2)]
    p.loft([(y, circ(r, 36)) for (y, r) in reversed(prof)], "brass", False, True)
    p.loft([(y, circ(r, 36)) for (y, r) in ((-6.25, 3.85), (-5.4, 3.5), (-3.0, 1.9), (-1.2, 1.3))], "wood_dark", False, True)
    for y, r in ((-1.35, 1.78), (-3.9, 2.62), (-5.2, 3.5)):
        p.loft([(y, circ(r, 36)), (y + 0.02, circ(r + 0.12, 36)), (y + 0.18, circ(r + 0.08, 36)), (y + 0.2, circ(r - 0.1, 36))], "brass2", False, False)
    p.loft([(-7.2, circ(0.3, 12)), (-7.0, circ(0.6, 12)), (-6.5, circ(0.6, 12)), (-6.2, circ(0.18, 12)), (-1.5, circ(0.12, 12))], "metal")
    p.box(-3.4, 3.4, -0.1, 0.7, -0.5, 0.5, "wood_dark", bevel=0.08)
    return p.finish()


def piston():
    """종 계단 기둥 2 x 1.6 (윗면 y=0, 아래로 6m): 종 막대처럼 놋쇠 테를 두른 크림 기둥, 위는 나무 발판"""
    p = Piece("piston")
    p.rbox(1.0, 0.8, -0.32, 0.315, 0.12, 0.05, "wood_dark", steps=2, n=3)
    p.rbox(1.01, 0.81, -0.2, 0.06, 0.12, 0.02, "brass", steps=1, n=3)
    p.rbox(0.8, 0.6, -0.02, 0.024, 0.08, 0.004, "coral", steps=1, n=3)
    p.rbox(0.86, 0.66, -6.0, 5.7, 0.2, 0.01, "stone", steps=1, n=4)
    for k in range(5):
        p.rbox(0.9, 0.7, -0.95 - k * 1.1, 0.12, 0.22, 0.03, "brass", steps=2, n=4)
    return p.finish()


def wheel():
    """톱니 승강기 큰 바퀴 (xy 평면, 반지름 4.2 에 바구니): 앞뒤 두 테"""
    p = Piece("wheel")
    for z in (-1.12, 1.0):
        gear_rim(p, 36, 3.55, 3.85, 4.12, z, 0.12, "brass")
        ann(p, 1.5, 1.72, z + 0.01, 0.1, "brass2", 32)
        spokes(p, 8, 0.4, 3.6, 0.16, 0.1, z + 0.02, 0.08, "brass2", off=TAU / 16)
        disc(p, 0.6, z - 0.03, 0.18, "brass", 20)
        for k in range(4):
            a = TAU * k / 4
            disc(p, 0.24, z - 0.02, 0.16, "coral", 12, math.cos(a) * 3.72, math.sin(a) * 3.72)
    ptube(p, [Vector((0, 0, -1.5)), Vector((0, 0, 1.5))], 0.22, "metal", seg=12)
    return p.finish()


def wheel_post():
    """바퀴 받침 (바닥이 원점, 축 높이 5.35): 앞뒤 A 자 다리"""
    p = Piece("wheel_post")
    for z in (-1.42, 1.42):
        for s in (-1, 1):
            ptube(p, [Vector((s * 1.7, 0.05, z)), Vector((0, 5.35, z))], [0.16, 0.12], "wood_dark", seg=8)
        p.box(-1.1, 1.1, 1.75, 1.95, z - 0.08, z + 0.08, "wood_dark", bevel=0.03)
        p.box(-2.1, 2.1, 0.0, 0.16, z - 0.24, z + 0.24, "brass", bevel=0.04)
        def cap(q):
            disc(q, 0.36, z - 0.12, 0.24, "brass", 16, 0.0, 5.35)
        side(p, cap, lambda v: v)
    return p.finish()


def basket():
    """바퀴 바구니 1.8 x 1.8 (윗면 y=0): 나무 발판 + 놋쇠 테, 밑의 둥근 그릇"""
    p = Piece("basket")
    p.rbox(0.9, 0.9, -0.24, 0.235, 0.12, 0.05, "wood_dark", steps=2, n=3)
    p.rbox(0.91, 0.91, -0.16, 0.06, 0.12, 0.02, "brass", steps=1, n=3)
    p.rbox(0.7, 0.7, -0.02, 0.024, 0.08, 0.004, "coral", steps=1, n=3)
    p.loft([(-0.62, circ(0.2, 16)), (-0.5, circ(0.5, 16)), (-0.22, circ(0.72, 16))], "brass")
    return p.finish()


def pendulum():
    """큰 추 (매단 자리가 원점, 아래로 24.2m 에 지름 3m 원판): 앞은 ±z"""
    p = Piece("pendulum")
    L = 24.2
    for x in (-0.22, 0.22):
        ptube(p, [Vector((x, 0, 0)), Vector((x, -L + 1.3, 0))], 0.07, "brass", seg=8)
    for k in range(5):
        y = -4.0 - k * 4.2
        p.box(-0.42, 0.42, y - 0.1, y + 0.1, -0.1, 0.1, "brass2", bevel=0.03)
    # 볼록한 원판
    rings = []
    for z, r in ((-0.42, 0.5), (-0.36, 1.0), (-0.2, 1.38), (-0.1, 1.5), (0.1, 1.5), (0.2, 1.38), (0.36, 1.0), (0.42, 0.5)):
        rings.append([Vector((math.cos(TAU * k / 40) * r, -L + math.sin(TAU * k / 40) * r, z)) for k in range(40)])
    sweep(p, rings, "brass")
    for s in (-1, 1):
        def f(q):
            ann(q, 1.02, 1.14, 0.34, 0.05, "navy", 36)
            disc(q, 0.62, 0.4, 0.04, "teal", 32)
            emblem(q, 0.0, 0.0, 0.43, 2.1, "brass")
        side(p, f, rot_y(0.0 if s > 0 else math.pi, (0, -L, 0)))
    ptube(p, [Vector((0, -L - 1.4, 0)), Vector((0, -L - 1.62, 0)), Vector((0, -L - 1.72, 0))], [0.2, 0.2, 0.06], "coral", seg=12)
    return p.finish()


def gear_big():
    """벽 톱니 (반지름 9, 앞 +z)"""
    p = Piece("gear_big")
    gear_rim(p, 40, 6.6, 8.2, 9.0, -0.5, 1.0, "brass")
    ann(p, 6.5, 6.9, -0.6, 1.2, "brass", 48)
    spokes(p, 6, 1.4, 6.7, 0.8, 0.45, -0.3, 0.6, "brass")
    ann(p, 0.0, 1.9, -0.6, 1.2, "brass", 28)
    disc(p, 0.9, 0.6, 0.2, "wood_dark", 6)
    return p.finish()


# ================================================================ 큰 방

HR = 60.0
SW = 2 * HR * math.tan(math.pi / 8)     # 팔각 한 변


def hall_side():
    """팔각 큰 방의 한 벽 (안쪽이 +z, 벽면이 z=0 근처, 바닥 y -60 ~ 50): 크림 벽, 나무 기둥과 층마다 회랑 보"""
    p = Piece("hall_side")
    w = SW / 2 + 0.6
    p.box(-w, w, -62, 50, -1.0, 0.0, "stone")
    for s in (-1, 1):
        p.box(s * w - 1.7, s * w + 1.7, -62, 50, -0.8, 1.5, "wood_dark", bevel=0.2)
        p.box(s * w * 0.62 - 0.7, s * w * 0.62 + 0.7, -62, 50, -0.4, 0.8, "wood", bevel=0.12)
        p.box(s * w - 1.95, s * w + 1.95, -4.0, -2.4, -0.8, 1.9, "brass", bevel=0.15)
        p.box(s * w - 1.95, s * w + 1.95, 31.4, 33.0, -0.8, 1.9, "brass", bevel=0.15)
    for y, d, t in ((-34, 2.4, 1.6), (-14, 3.0, 1.8), (32, 3.0, 2.0), (47, 2.0, 2.0)):
        p.box(-w, w, y - t / 2, y + t / 2, -0.5, d, "wood_dark", bevel=0.2)
        p.box(-w, w, y + t / 2, y + t / 2 + 0.3, -0.5, d + 0.15, "brass", bevel=0.05)
    # 회랑 난간 (y -14, 32 층)
    for y in (-13.0, 33.1):
        p.box(-w, w, y + 2.6, y + 2.9, 2.5, 2.8, "wood", bevel=0.06)
        for k in range(26):
            x = -w + 1.0 + k * (2 * w - 2.0) / 25
            p.box(x - 0.1, x + 0.1, y, y + 2.7, 2.55, 2.75, "wood")
    # 벽 판 무늬: 옅은 안쪽 판
    for y0, y1 in ((-31, -17), (35, 45)):
        for x in (-w * 0.31, w * 0.31):
            p.box(x - w * 0.24, x + w * 0.24, y0, y1, -0.2, 0.2, "stone2", bevel=0.1)
    # 벽등
    for s in (-1, 1):
        for y in (-6.0, 24.0):
            p.box(s * w * 0.62 - 0.5, s * w * 0.62 + 0.5, y, y + 1.9, 0.8, 1.7, "glow", bevel=0.2)
            p.box(s * w * 0.62 - 0.65, s * w * 0.62 + 0.65, y - 0.35, y, 0.6, 1.9, "brass", bevel=0.08)
            p.box(s * w * 0.62 - 0.65, s * w * 0.62 + 0.65, y + 1.9, y + 2.2, 0.6, 1.9, "brass", bevel=0.08)
    return p.finish()


NUM = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]


def hall_dial():
    """벽 큰 시계판 (반지름 13, 가운데가 원점, 앞 +z): 뒤에서 빛이 비치는 판을 안에서 본 모습 + 창살"""
    p = Piece("hall_dial")
    R = 13.0
    disc(p, R, -0.2, 0.2, "dial", 64)
    ann(p, R - 0.1, R + 1.3, -0.6, 1.5, "brass", 64)
    ann(p, R + 1.3, R + 2.0, -0.8, 1.1, "wood_dark", 64)
    ann(p, R * 0.66, R * 0.69, 0.0, 0.22, "wood_dark", 64)
    ann(p, R * 0.94, R * 0.955, 0.0, 0.15, "wood_dark", 64)
    ann(p, R * 0.2, R * 0.24, 0.0, 0.3, "brass", 40)
    for k in range(12):
        a = TAU * k / 12 + TAU / 24
        c, s = math.sin(a), math.cos(a)
        w = 0.1
        flat(p, [(c * R * 0.24 - s * w, s * R * 0.24 + c * w), (c * R * 0.24 + s * w, s * R * 0.24 - c * w), (c * R + s * w, s * R - c * w), (c * R - s * w, s * R + c * w)][::-1][::-1], 0.0, 0.16, "wood_dark")
    r0, r1 = R * 0.72, R * 0.92
    W = {"I": 0.62, "V": 1.45, "X": 1.45}
    for k in range(12):
        a = TAU * k / 12
        d, sd = (math.sin(a), math.cos(a)), (math.cos(a), -math.sin(a))
        t = NUM[k]
        tot = sum(W[ch] for ch in t)
        x = -tot / 2
        def bar(x0, x1, hw):
            pts = [(d[0] * r0 + sd[0] * (x0 - hw), d[1] * r0 + sd[1] * (x0 - hw)), (d[0] * r0 + sd[0] * (x0 + hw), d[1] * r0 + sd[1] * (x0 + hw)),
                   (d[0] * r1 + sd[0] * (x1 + hw), d[1] * r1 + sd[1] * (x1 + hw)), (d[0] * r1 + sd[0] * (x1 - hw), d[1] * r1 + sd[1] * (x1 - hw))]
            flat(p, pts, 0.0, 0.3, "navy")
        for ch in t:
            c = x + W[ch] / 2
            h = W[ch] / 2 - 0.2
            if ch == "I":
                bar(c, c, 0.17)
            elif ch == "V":
                bar(c, c - h, 0.19)
                bar(c, c + h, 0.09)
            else:
                bar(c - h, c + h, 0.09)
                bar(c + h, c - h, 0.19)
            x += W[ch]
    for v, ln, w in ((10.17 / 12, 7.0, 0.55), (2.0 / 12, 11.0, 0.38)):
        a = TAU * v
        c, s = math.sin(a), math.cos(a)
        def q(u, o):
            return (c * u + s * o, s * u - c * o)
        flat(p, [q(-2.2, 0.0), q(-1.6, w), q(ln * 0.62, w * 0.6), q(ln * 0.74, w * 1.7), q(ln, 0.0), q(ln * 0.74, -w * 1.7), q(ln * 0.62, -w * 0.6), q(-1.6, -w)], 0.35, 0.25, "navy")
    disc(p, 1.1, 0.3, 0.6, "brass", 24)
    return p.finish()


def hall_window():
    """모서리 벽의 높은 아치 창 (가운데가 원점, 너비 11, 높이 14): 우윳빛 유리 + 창살"""
    p = Piece("hall_window")
    w, h = 5.5, 7.0
    n = 16
    pts = [(-w, -h), (w, -h)] + [(math.cos(math.pi * i / n) * w, h - w + math.sin(math.pi * i / n) * w) for i in range(n + 1)]
    flat(p, pts, -0.1, 0.2, "dial")
    rr = []
    for (x, y) in pts + pts[:1]:
        k = 1.12
        rr.append([Vector((x, y, -0.3)), Vector((x * k, y * k, -0.3)), Vector((x * k, y * k, 1.0)), Vector((x, y, 1.0))])
    sweep(p, rr, "wood_dark", cap0=False, cap1=False, smooth=False)
    for x in (-w / 3, w / 3):
        p.box(x - 0.13, x + 0.13, -h, h - 0.6, 0.0, 0.4, "wood_dark")
    for y in (-h * 0.5, 0.0, h * 0.35):
        p.box(-w, w, y - 0.13, y + 0.13, 0.0, 0.4, "wood_dark")
    p.box(-w - 1.2, w + 1.2, -h - 1.0, -h, -0.3, 1.8, "brass", bevel=0.15)
    return p.finish()


def hall_roof():
    """천장 (처마가 y=0): 팔각 지붕 안쪽, 나무 서까래, 가운데 들보와 종 걸이"""
    p = Piece("hall_roof")
    R = HR / math.cos(math.pi / 8) + 1.0
    N = 8
    lo = [Vector((math.cos(TAU * (k + 0.5) / N) * R, -0.5, math.sin(TAU * (k + 0.5) / N) * R)) for k in range(N)]
    hi = [Vector((v.x * 0.12, 26.0, v.z * 0.12)) for v in lo]
    sweep(p, [[v + Vector((0, 1.0, 0)) for v in lo], [v + Vector((0, 1.0, 0)) for v in hi]], "stone2", cap0=False, cap1=True, smooth=False)
    # 안쪽에서 보이게 뒤집힌 면 한 겹 더 (얇은 판)
    for k in range(N):
        ptube(p, [lo[k], hi[k]], [1.1, 0.7], "wood_dark", seg=6)
        a, b = lo[k], lo[(k + 1) % N]
        for u in (0.33, 0.67):
            m0 = a.lerp(b, u)
            m1 = hi[k].lerp(hi[(k + 1) % N], u)
            ptube(p, [m0, m1], [0.6, 0.35], "wood", seg=4)
        for t in (0.0, 0.35, 0.7):
            ptube(p, [lo[k].lerp(hi[k], t), lo[(k + 1) % N].lerp(hi[(k + 1) % N], t)], 0.7, "wood_dark", seg=4)
    # 가운데 십자 들보 (종과 굴대가 매달린다: 게임에서 y 27~30)
    for a in (0.0, math.pi / 2):
        def beam(q):
            q.box(-HR, HR, -22.6, -20.4, -1.0, 1.0, "wood_dark", bevel=0.15)
            q.box(-HR, HR, -20.4, -20.1, -1.15, 1.15, "brass", bevel=0.05)
        side(p, beam, rot_y(a + math.pi / 4))
    for s in (-1, 1):
        # 추를 매단 들보 (z ±20.5, y 26)
        p.box(-HR, HR, -24.0, -22.6, s * 20.5 - 0.7, s * 20.5 + 0.7, "wood_dark", bevel=0.12)
    return p.finish()


def edge_tooth():
    """바닥 가장자리 4m 조각 (바깥 +z): 시계판 바닥이 큰 톱니처럼 보이게 이빨 하나"""
    p = Piece("edge_tooth")
    p.box(-2.0, 2.0, -1.1, -0.03, -0.3, 0.12, "brass")
    pts = [(-1.15, 0.0), (1.15, 0.0), (0.8, 1.3), (-0.8, 1.3)]
    p.loft([(-1.0, [(x, z) for (x, z) in pts]), (-0.12, [(x, z) for (x, z) in pts])], "brass")
    p.box(-2.0, 2.0, -2.4, -1.1, -0.4, 0.0, "wood_dark")
    return p.finish()


def edge_lamp():
    """가장자리 등불 기둥 (높이 3m)"""
    p = Piece("edge_lamp")
    p.loft([(0, circ(0.3, 12)), (0.14, circ(0.3, 12)), (0.24, circ(0.16, 12)), (0.5, circ(0.1, 12)), (2.3, circ(0.07, 12)), (2.4, circ(0.18, 12)), (2.46, circ(0.18, 12))], "brass")
    p.loft([(2.44, circ(0.12, 12)), (2.6, circ(0.22, 12)), (2.8, circ(0.22, 12)), (2.95, circ(0.1, 12))], "glow")
    p.loft([(2.92, circ(0.2, 12)), (3.0, circ(0.12, 12)), (3.16, circ(0.03, 12))], "brass")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [cabinet(), spring(), winder(), step(), chest(), pipewall(), longcase(), gear_post(), gear_step(),
           hand(), arbor(), bell(), piston(), wheel(), wheel_post(), basket(), pendulum(), gear_big(),
           hall_side(), hall_dial(), hall_window(), hall_roof(), edge_tooth(), edge_lamp()]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    path = os.path.join(out_dir, "clock_kit.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":
    main()
