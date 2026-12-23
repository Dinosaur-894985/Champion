"""E 달리는 열차 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

짙은 남색 차체 + 크림색 지붕 + 놋쇠 띠의 상상 속 특급 열차. 짐은 주황·청록.
- 지붕 위: 컨테이너(container, container_s), 나무 상자(crate), 전망 객실(cabin), 물탱크(tank), 환기 뚜껑(hatch),
  달리는 벽(billboard), 신호 기둥(mast, 부서짐)
- 차체: 옆벽 2m 조각(hull_side), 끝벽(hull_end), 바퀴 수레(bogie), 이음 통로(gangway), 기관차 머리(loco_nose), 꼬리(tail)
- 옆 선로: 납작 화물차(flatcar)
- 스쳐 가는 것: 다리 기둥(viaduct), 전신주(pole), 풍차(windmill), 농가(farmhouse), 낮은 신호판(signal), 터널(tunnel)

좌표·재질 규칙은 make_ruins.py 와 같다 (게임 좌표로 그림, 재질 이름 → 게임 재질, UV 없음).
"paint" 는 놓을 때 주황/청록으로 바꿔 칠한다 (ArenaKit swap). 게임 쪽: scripts/arena/rail_layout.gd, rail_motion.gd

실행 (pip install bpy):
    python tools/blender/make_rail.py -- <저장소 루트>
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


def rail(p, a, b, r, m, seg=8):
    ptube(p, [Vector(a), Vector(b)], r, m, seg=seg)


# ================================================================ 지붕 위 짐

def _container(name, L):
    """3 x 2.5 x L 짐 컨테이너: 골진 옆면, 모서리 기둥, 끝문, 윗면 미끄럼 막이"""
    p = Piece(name)
    hx, hz, H = 1.5, L / 2, 2.5
    p.box(-hx + 0.1, hx - 0.1, 0.08, H - 0.1, -hz + 0.1, hz - 0.1, "paint")
    # 골 (세로 줄)
    n = int((L - 0.6) / 0.42)
    for k in range(n):
        z = -hz + 0.42 + (L - 0.84) * k / (n - 1)
        for s in (-1, 1):
            x0, x1 = sorted((s * (hx - 0.11), s * (hx - 0.03)))
            p.box(x0, x1, 0.3, H - 0.3, z - 0.1, z + 0.1, "paint", bevel=0.025)
    # 틀: 모서리 기둥과 위아래 보
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.11, 0.11, 0.0, H, 0.03, 0.02, "navy", steps=1, n=2, cx=sx * (hx - 0.11), cz=sz * (hz - 0.11))
            p.rbox(0.13, 0.13, H - 0.16, 0.16, 0.03, 0.02, "brass", steps=1, n=2, cx=sx * (hx - 0.13), cz=sz * (hz - 0.13))
        for y0, y1 in ((0.0, 0.2), (H - 0.2, H - 0.01)):
            x0, x1 = sorted((sx * (hx - 0.18), sx * hx))
            p.box(x0, x1, y0, y1, -hz + 0.2, hz - 0.2, "navy", bevel=0.02)
    for sz in (-1, 1):
        for y0, y1 in ((0.0, 0.2), (H - 0.2, H - 0.01)):
            z0, z1 = sorted((sz * (hz - 0.18), sz * hz))
            p.box(-hx + 0.2, hx - 0.2, y0, y1, z0, z1, "navy", bevel=0.02)
        # 끝문: 두 짝 + 잠금 막대 넷
        def door(q):
            for s in (-1, 1):
                q.box(min(s * 0.03, s * 1.24), max(s * 0.03, s * 1.24), 0.26, H - 0.26, 0.0, 0.05, "paint", bevel=0.02)
                for xx in (0.35, 0.85):
                    q.rbox(0.03, 0.03, 0.3, H - 0.6, 0.015, 0.01, "stone", steps=1, n=2, cx=s * xx, cz=0.075)
                    q.box(s * xx - 0.09, s * xx + 0.09, 0.95, 1.06, 0.06, 0.13, "brass", bevel=0.01)
        side(p, door, rot_y(0.0 if sz > 0 else math.pi, (0, 0, sz * (hz - 0.11))))
    # 옆 문장판
    for s in (-1, 1):
        def plate(q):
            q.rbox(0.42, 0.03, 0.85, 0.84, 0.02, 0.02, "stone", steps=1, n=2)
            emblem(q, 0.0, 1.27, 0.03, 1.0, "navy")
        side(p, plate, rot_y(s * math.pi / 2, (s * (hx + 0.0), 0, 0)))
    # 윗면: 옅은 판 + 가로 골
    p.box(-hx + 0.18, hx - 0.18, H - 0.06, H - 0.015, -hz + 0.18, hz - 0.18, "stone2")
    m = int(L / 0.5)
    for k in range(m):
        z = -hz + 0.4 + (L - 0.8) * k / (m - 1)
        p.box(-hx + 0.3, hx - 0.3, H - 0.02, H + 0.005, z - 0.05, z + 0.05, "stone")
    return p.finish()


def crate():
    """1 x 1 x 1 나무 상자 (늘려 쓴다): 널, 놋쇠 모서리"""
    p = Piece("crate")
    p.box(-0.46, 0.46, 0.02, 0.97, -0.46, 0.46, "wood")
    for k in range(5):
        x = -0.36 + 0.18 * k
        p.box(x - 0.08, x + 0.08, 0.96, 0.995, -0.46, 0.46, "wood", bevel=0.006)
    for a in range(4):
        def f(q):
            for y0, y1 in ((0.0, 0.14), (0.85, 0.985)):
                q.box(-0.5, 0.5, y0, y1, 0.45, 0.5, "wood_dark", bevel=0.01)
            for s in (-1, 1):
                q.box(min(s * 0.36, s * 0.5), max(s * 0.36, s * 0.5), 0.1, 0.9, 0.45, 0.495, "wood_dark", bevel=0.01)
            flat(q, [(-0.34, 0.16), (-0.24, 0.16), (0.34, 0.84), (0.24, 0.84)], 0.455, 0.03, "wood_dark")
            flat(q, [(-0.11, 0.4), (0.11, 0.4), (0.11, 0.6), (-0.11, 0.6)], 0.46, 0.045, "coral")
        side(p, f, rot_y(a * math.pi / 2))
    for sx in (-1, 1):
        for sz in (-1, 1):
            for y in (0.0, 0.88):
                p.rbox(0.07, 0.07, y, 0.12, 0.012, 0.01, "brass", steps=1, n=1, cx=sx * 0.44, cz=sz * 0.44)
    return p.finish()


def cabin():
    """4 x 2.5 x 7.2 전망 객실 (지붕이 발판): 둥근 창 띠, 놋쇠 테, 붉은 차양 없음. 문은 가운데 길 쪽(-x)"""
    p = Piece("cabin")
    hx, hz, H = 2.0, 3.6, 2.5
    p.rbox(hx - 0.08, hz - 0.08, 0.0, 0.55, 0.25, 0.03, "navy", steps=1, n=4)
    p.rbox(hx - 0.14, hz - 0.14, 0.5, H - 0.72, 0.25, 0.02, "stone", steps=1, n=4)
    p.rbox(hx - 0.02, hz - 0.02, 0.5, 0.1, 0.27, 0.03, "brass", steps=2, n=4)
    # 처마와 지붕판
    p.rbox(hx, hz, H - 0.24, 0.235, 0.28, 0.05, "navy", steps=2, n=4)
    p.rbox(hx + 0.015, hz + 0.015, H - 0.2, 0.06, 0.29, 0.02, "brass", steps=1, n=4)
    p.rbox(hx - 0.2, hz - 0.2, H - 0.03, 0.033, 0.2, 0.01, "stone", steps=1, n=3)
    for k in range(7):
        z = -2.9 + k * 0.97
        p.box(-1.5, 1.5, H - 0.01, H + 0.012, z - 0.04, z + 0.04, "stone2")

    def win(q, w):
        q.rbox(w / 2 + 0.09, 0.05, 0.95, 1.0, 0.02, 0.02, "brass", steps=1, n=2)
        q.rbox(w / 2, 0.075, 1.02, 0.86, 0.02, 0.02, "window", steps=1, n=2)
        q.box(-0.025, 0.025, 1.02, 1.88, 0.06, 0.09, "brass")
    for s in (-1, 1):
        for k in range(5):
            z = -2.6 + k * 1.3
            if s < 0 and k == 2:
                continue
            side(p, lambda q: win(q, 0.9), rot_y(s * math.pi / 2, (s * (hx - 0.14), 0, z)))
        for x in (-0.95, 0.95):
            side(p, lambda q: win(q, 1.1), rot_y(0.0 if s > 0 else math.pi, (x, 0, s * (hz - 0.14))))
    def door(q):
        q.rbox(0.56, 0.05, 0.12, 2.02, 0.02, 0.02, "brass", steps=1, n=2)
        q.rbox(0.48, 0.075, 0.16, 1.9, 0.02, 0.02, "coral", steps=1, n=2)
        q.rbox(0.26, 0.09, 1.2, 0.6, 0.02, 0.02, "window", steps=1, n=2)
        q.rbox(0.03, 0.12, 0.95, 0.18, 0.01, 0.01, "brass", steps=1, n=2, cx=0.36)
    side(p, door, rot_y(-math.pi / 2, (-(hx - 0.14), 0, 0)))
    # 등 넷
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.09, 0.09, 1.95, 0.22, 0.04, 0.03, "glow", steps=2, n=3, cx=sx * (hx - 0.02), cz=sz * 1.95)
    return p.finish()


def tank():
    """2.6 x 4.9 x 2.6 물탱크 탑: 네 다리, 둥근 나무 통 + 놋쇠 테, 평평한 뚜껑. 사다리(+x)"""
    p = Piece("tank")
    hw, H = 1.3, 4.9
    p.rbox(hw, hw, 0.0, 0.16, 0.12, 0.04, "navy", steps=2, n=3)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.13, 0.13, 0.1, 1.5, 0.03, 0.01, "navy", steps=1, n=2, cx=sx * 1.02, cz=sz * 1.02)
    for a in range(4):
        def br(q):
            rail(q, (-0.95, 0.25, 1.02), (0.95, 1.4, 1.02), 0.045, "brass", 6)
            rail(q, (0.95, 0.25, 1.02), (-0.95, 1.4, 1.02), 0.045, "brass", 6)
        side(p, br, rot_y(a * math.pi / 2))
    p.rbox(hw, hw, 1.5, 0.2, 0.12, 0.05, "navy", steps=2, n=3)
    # 아래 깔때기
    p.loft([(0.75, circ(0.18, 12)), (1.0, circ(0.24, 12)), (1.5, circ(0.6, 12))], "metal")
    # 통: 널 16
    n = 20
    for k in range(n):
        a0, a1 = TAU * k / n + 0.012, TAU * (k + 1) / n - 0.012
        q = [(math.cos(a) * r, math.sin(a) * r) for a, r in ((a0, 0.9), (a1, 0.9), (a1, 1.19), (a0, 1.19))]
        p.loft([(1.7, q), (H - 0.3, q)], "coral")
    p.loft([(1.7, circ(1.1, 24)), (H - 0.3, circ(1.1, 24))], "navy")
    for y in (1.85, 2.75, 3.65, 4.35):
        p.loft([(y, circ(1.2, 28)), (y, circ(1.245, 28)), (y + 0.12, circ(1.245, 28)), (y + 0.12, circ(1.2, 28))], "brass", False, False)
    # 뚜껑 (윗면이 발판)
    p.rbox(hw, hw, H - 0.3, 0.295, 0.5, 0.06, "navy", steps=2, n=6)
    p.rbox(hw - 0.16, hw - 0.16, H - 0.02, 0.022, 0.42, 0.005, "stone", steps=1, n=6)
    for k in range(4):
        def lamp(q):
            q.rbox(0.34, 0.03, 2.95, 0.6, 0.02, 0.01, "stone", steps=1, n=2)
            emblem(q, 0.0, 3.25, 0.03, 0.72, "navy")
        side(p, lamp, rot_y(k * math.pi / 2 + math.pi / 4, (math.sin(k * math.pi / 2 + math.pi / 4) * 1.2, 0, math.cos(k * math.pi / 2 + math.pi / 4) * 1.2)))
    for s in (-1, 1):
        rail(p, (1.32, 0.1, s * 0.22), (1.32, H - 0.1, s * 0.22), 0.03, "metal", 6)
    for k in range(13):
        y = 0.35 + k * 0.35
        rail(p, (1.32, y, -0.22), (1.32, y, 0.22), 0.02, "metal", 5)
    return p.finish()


def hatch():
    """1.6 x 1.1 x 1.6 환기 뚜껑: 네모 받침 + 놋쇠 바람개비 통풍구 (납작해서 밟을 수 있다)"""
    p = Piece("hatch")
    p.rbox(0.8, 0.8, 0.0, 0.22, 0.1, 0.05, "navy", steps=2, n=3)
    p.rbox(0.68, 0.68, 0.2, 0.7, 0.1, 0.03, "stone", steps=1, n=3)
    for a in range(4):
        def v(q):
            for k in range(4):
                y = 0.3 + k * 0.14
                q.prism([(0.68, y), (0.76, y - 0.03), (0.76, y + 0.01), (0.68, y + 0.08)], -0.5, 0.5, "metal")
        side(p, v, rot_y(a * math.pi / 2))
    p.rbox(0.8, 0.8, 0.88, 0.2, 0.12, 0.06, "coral", steps=3, n=3)
    p.loft([(1.07, circ(0.56, 20)), (1.095, circ(0.56, 20))], "brass")
    p.loft([(1.09, circ(0.44, 20)), (1.1, circ(0.44, 20))], "navy")
    return p.finish()


def billboard():
    """0.6 x 4 x 6 달리는 벽: 남색 광고판 틀 + 크림 판에 바퀴 달린 문장, 앞은 +x (양면)"""
    p = Piece("billboard")
    p.box(-0.18, 0.18, 0.3, 3.85, -2.9, 2.9, "stone")
    p.box(-0.3, 0.3, 0.0, 0.34, -3.0, 3.0, "navy", bevel=0.04)
    p.box(-0.3, 0.3, 3.72, 3.995, -3.0, 3.0, "navy", bevel=0.05)
    p.box(-0.26, 0.26, 3.66, 3.72, -2.95, 2.95, "brass")
    p.box(-0.26, 0.26, 0.34, 0.4, -2.95, 2.95, "brass")
    for z in (-2.88, -0.98, 0.98, 2.88):
        p.box(-0.28, 0.28, 0.3, 3.75, z - 0.12, z + 0.12, "navy", bevel=0.03)
    for s in (-1, 1):
        def art(q):
            for cx in (-1.93, 1.93):
                emblem(q, cx, 2.9, 0.0, 1.5, "coral")
            # 가운데: 달리는 열차 그림 (화살 셋)
            for k in range(3):
                x = -0.6 + k * 0.42
                flat(q, [(x - 0.12, 2.5), (x + 0.14, 2.5), (x + 0.4, 2.95), (x + 0.14, 3.4), (x - 0.12, 3.4), (x + 0.14, 2.95)], 0.0, 0.02, "teal")
            for cx in (-1.93, 0.0, 1.93):
                q.box(cx - 0.72, cx + 0.72, 0.62, 1.2, 0.0, 0.03, "teal")
                q.box(cx - 0.72, cx + 0.72, 1.3, 1.36, 0.0, 0.03, "brass")
        side(p, art, rot_y(s * math.pi / 2, (s * 0.18, 0, 0)))
    return p.finish()


def mast():
    """1.6 x 4.6 x 1.6 신호 기둥 (부서진다): 네모 받침, 격자 기둥, 둥근 신호등 둘, 윗 발판"""
    p = Piece("mast")
    H = 4.6
    p.rbox(0.8, 0.8, 0.0, 0.3, 0.1, 0.05, "navy", steps=2, n=3)
    p.rbox(0.62, 0.62, 0.28, 0.5, 0.08, 0.04, "coral", steps=2, n=3)
    p.rbox(0.36, 0.36, 0.75, H - 1.0, 0.05, 0.01, "stone", steps=1, n=2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.07, 0.07, 0.75, H - 1.0, 0.02, 0.01, "navy", steps=1, n=2, cx=sx * 0.44, cz=sz * 0.44)
    for a in range(4):
        def lad(q):
            for k in range(9):
                y = 0.95 + k * 0.36
                rail(q, (-0.44, y, 0.46), (0.44, y, 0.46), 0.028, "metal", 6)
        side(p, lad, rot_y(a * math.pi / 2))
        def lamp(q):
            q.rbox(0.3, 0.1, 3.05, 0.95, 0.08, 0.03, "navy", steps=1, n=3, cz=0.55)
            for y, m in ((3.28, "warn_glow"), (3.76, "glow")):
                pts = [(math.cos(TAU * i / 14) * 0.17, y + math.sin(TAU * i / 14) * 0.17) for i in range(14)]
                flat(q, pts, 0.64, 0.04, m)
        if a % 2 == 0:
            side(p, lamp, rot_y(a * math.pi / 2))
    p.rbox(0.8, 0.8, H - 0.28, 0.275, 0.12, 0.05, "navy", steps=2, n=3)
    p.rbox(0.81, 0.81, H - 0.2, 0.06, 0.12, 0.02, "brass", steps=1, n=3)
    p.rbox(0.62, 0.62, H - 0.02, 0.022, 0.08, 0.005, "stone", steps=1, n=3)
    return p.finish()


# ================================================================ 차체

def hull_side():
    """옆벽 2m 조각 (+x 쪽이 바깥): 지붕 모서리 놋쇠 띠, 창 하나, 크림 띠, 아래 치마"""
    p = Piece("hull_side")
    z0, z1 = -1.0, 1.0
    # 처마: 둥글게 말린 지붕 모서리
    prof = [(-0.6, -0.02), (-0.05, -0.02), (0.05, -0.1), (0.06, -0.24), (0.0, -0.34), (-0.12, -0.38), (-0.6, -0.38)]
    def along(q, prof2, m):
        rings = [[Vector((x, y, z)) for (x, y) in prof2] for z in (z0, z1)]
        sweep(q, rings, m, smooth=False)
    along(p, prof, "stone")
    along(p, [(-0.12, -0.38), (0.03, -0.38), (0.03, -0.46), (-0.12, -0.46)], "brass")
    along(p, [(-0.3, -0.46), (-0.05, -0.46), (-0.05, -2.9), (-0.3, -2.9)], "navy")
    along(p, [(-0.1, -2.72), (0.0, -2.72), (0.0, -2.9), (-0.1, -2.9)], "brass")
    along(p, [(-0.3, -2.9), (-0.02, -2.9), (-0.1, -4.5), (-0.3, -4.6)], "stone")
    along(p, [(-0.14, -3.6), (0.0, -3.6), (-0.01, -3.78), (-0.14, -3.78)], "coral")
    def win(q):
        q.rbox(0.62, 0.05, -2.3, 1.45, 0.02, 0.03, "brass", steps=2, n=2)
        q.rbox(0.52, 0.075, -2.2, 1.25, 0.02, 0.03, "window", steps=1, n=2)
        q.box(-0.52, 0.52, -1.42, -1.36, 0.07, 0.09, "brass")
        # 커튼
        for s in (-1, 1):
            flat(q, [(s * 0.5 if s < 0 else 0.28, -2.18), (-0.34 if s < 0 else 0.5, -2.18), (-0.22 if s < 0 else 0.5, -1.02), (-0.5 if s < 0 else 0.22, -1.02)], 0.076, 0.006, "sand")
    side(p, win, rot_y(math.pi / 2, (-0.05, 0, 0)))
    for y in (-0.6, -2.55):
        for z in (-0.92, 0.92):
            p.rbox(0.03, 0.03, y, 0.06, 0.02, 0.015, "brass", steps=1, n=2, cx=-0.03, cz=z)
    return p.finish()


def hull_end():
    """끝벽 14m (+z 쪽이 바깥): 가운데 통로 문, 완충기 둘, 사다리"""
    p = Piece("hull_end")
    p.box(-6.9, 6.9, -4.5, -0.02, -0.3, -0.02, "navy")
    p.box(-7.0, 7.0, -0.36, -0.005, -0.4, 0.06, "stone", bevel=0.04)
    p.box(-7.0, 7.0, -0.46, -0.36, -0.2, 0.03, "brass")
    p.box(-7.0, 7.0, -4.7, -4.2, -0.3, 0.12, "coral", bevel=0.04)
    for s in (-1, 1):
        for x in (3.4, 5.5):
            p.rbox(0.62, 0.05, -3.4, 2.2, 0.02, 0.03, "brass", steps=1, n=2, cx=s * x)
            p.rbox(0.52, 0.075, -3.3, 2.0, 0.02, 0.02, "stone", steps=1, n=2, cx=s * x)
        pts = [Vector((s * 4.2, -4.45, 0.1)), Vector((s * 4.2, -4.45, 0.75))]
        ptube(p, pts, 0.16, "metal", seg=10)
        ptube(p, [Vector((s * 4.2, -4.45, 0.72)), Vector((s * 4.2, -4.45, 0.84))], 0.42, "brass", seg=16)
        for k in range(11):
            rail(p, (s * 2.55 - 0.25, -4.0 + k * 0.36, 0.1), (s * 2.55 + 0.25, -4.0 + k * 0.36, 0.1), 0.025, "brass", 5)
    p.box(-1.1, 1.1, -4.2, -1.3, -0.1, 0.05, "coral", bevel=0.03)
    return p.finish()


def bogie():
    """바퀴 수레 (선로 윗면이 원점): 옆 틀, 바퀴 넷, 용수철"""
    p = Piece("bogie")
    for s in (-1, 1):
        x = s * 1.3
        for z in (-1.25, 1.25):
            x0, x1 = sorted((x - s * 0.1, x + s * 0.12))
            p.cyl_x(x0, x1, 0.95, z, 0.78, "metal", seg=20)
            x0, x1 = sorted((x + s * 0.1, x + s * 0.17))
            p.cyl_x(x0, x1, 0.95, z, 0.6, "stone2", seg=20)
            x0, x1 = sorted((x + s * 0.1, x + s * 0.3))
            p.cyl_x(x0, x1, 0.95, z, 0.2, "brass", seg=12)
        x0, x1 = sorted((x + s * 0.2, x + s * 0.4))
        p.box(x0, x1, 0.95, 1.35, -2.2, 2.2, "navy", bevel=0.05)
    p.box(-2.6, 2.6, 1.3, 2.0, -1.9, 1.9, "metal", bevel=0.05)
    return p.finish()


def gangway():
    """칸 사이 이음 통로 4.4 x 2.4: 짙은 판 옆 주황 테, 밑의 주름 상자"""
    p = Piece("gangway")
    for s in (-1, 1):
        x0, x1 = sorted((s * 2.02, s * 2.2))
        p.box(x0, x1, -0.3, 0.05, -1.2, 1.2, "coral", bevel=0.02)
    p.box(-2.1, 2.1, -0.28, -0.03, -1.2, 1.2, "navy")
    n = 7
    for k in range(n):
        z = -1.2 + 2.4 * (k + 0.5) / n
        p.box(-1.35, 1.35, -4.2, -0.3, z - 0.12, z + 0.12, "metal", bevel=0.05)
    return p.finish()


def loco_nose():
    """기관차 머리 (맨 앞 칸 -z 끝에서 앞으로 9m): 유선형 코, 둥근 전조등, 놋쇠 날개, 배장기, 굴뚝"""
    p = Piece("loco_nose")
    N = 20
    def ring(z, hw, top, bot, r):
        pts = []
        for i in range(N + 1):
            a = math.pi * i / N
            # 위가 둥근 네모 (초타원)
            c, s = math.cos(a), math.sin(a)
            e = r
            x = math.copysign(abs(c) ** e, c) * hw
            y = bot + (top - bot) * (abs(s) ** e)
            pts.append(Vector((x, y, z)))
        return pts
    prof = [(0.0, 6.9, -0.05, 0.35), (-1.5, 6.7, -0.12, 0.38), (-3.4, 6.0, -0.5, 0.48), (-5.2, 4.8, -1.2, 0.6), (-6.8, 3.3, -2.1, 0.75), (-8.0, 1.9, -2.9, 0.9), (-8.8, 0.7, -3.6, 1.0)]
    sweep(p, [ring(z, hw, t, -5.4, r) for (z, hw, t, r) in prof], "navy")
    # 코 위를 달리는 크림 띠 셋
    for off, w, m in ((0.0, 0.75, "stone"), (-1.15, 0.12, "brass"), (1.15, 0.12, "brass")):
        path = []
        for (z, hw, t, r) in prof[:-1]:
            k = hw / 6.9
            x = off * (0.35 + 0.65 * k)
            c = min(1.0, abs(x) / hw) ** (1.0 / r)
            y = -5.4 + (t + 5.4) * (math.sqrt(max(0.0, 1 - c * c)) ** r)
            path.append((x, y, z, w * (0.4 + 0.6 * k)))
        rings = [[Vector((x - ww, y - 0.15, z)), Vector((x + ww, y - 0.15, z)), Vector((x + ww, y + 0.06, z)), Vector((x - ww, y + 0.06, z))] for (x, y, z, ww) in path]
        sweep(p, rings, m, smooth=False)
    # 전조등
    for y, z, r in ((-2.05, -7.0, 0.62),):
        ptube(p, [Vector((0, y, z + 0.8)), Vector((0, y, z - 0.2)), Vector((0, y, z - 0.45))], [r * 0.8, r, r], "brass", seg=20)
        ptube(p, [Vector((0, y, z - 0.42)), Vector((0, y, z - 0.52))], r * 0.8, "glow", seg=20)
    # 배장기
    for k in range(-4, 5):
        x = k * 0.72
        ptube(p, [Vector((x * 0.9, -4.3, -8.4 + abs(k) * 0.55)), Vector((x * 1.25, -6.1, -9.6 + abs(k) * 0.62))], 0.11, "coral", seg=6)
    ptube(p, [Vector((s * 4.0, -6.1, -9.6 + abs(s) * 2.75)) if s else Vector((0, -6.1, -9.7)) for s in (-1, 0, 1)], 0.14, "brass", seg=8)
    # 놋쇠 옆 날개
    for s in (-1, 1):
        for k in range(3):
            z = -1.4 - k * 1.3
            hw = 6.9 - k * 0.55
            sweep(p, [[Vector((s * (hw - 0.4), -1.7 - k * 0.55, z + 0.6)), Vector((s * (hw + 0.12), -1.8 - k * 0.55, z + 0.6)), Vector((s * (hw - 0.4), -1.95 - k * 0.55, z + 0.6))],
                      [Vector((s * (hw - 1.0), -1.9 - k * 0.55, z - 1.4)), Vector((s * (hw - 0.55), -2.0 - k * 0.55, z - 1.4)), Vector((s * (hw - 1.0), -2.1 - k * 0.55, z - 1.4))]], "brass", smooth=False)
    # 굴뚝 둘
    for x in (-1.9, 1.9):
        p.loft([(-0.9, circ(0.5, 16, x, -2.6)), (0.25, circ(0.42, 16, x, -2.6)), (0.3, circ(0.55, 16, x, -2.6)), (0.55, circ(0.58, 16, x, -2.6)), (0.55, circ(0.36, 16, x, -2.6))], "brass", True, False)
        p.loft([(0.4, circ(0.37, 16, x, -2.6)), (0.42, circ(0.37, 16, x, -2.6))], "metal")
    return p.finish()


def tail():
    """맨 뒤 전망 꼬리 (+z 로 5m): 둥근 유리 전망실 + 붉은 꼬리등"""
    p = Piece("tail")
    N = 18
    def arc(hw, dz, y):
        return [(math.cos(math.pi * i / N) * hw, math.sin(math.pi * i / N) * dz) for i in range(N + 1)] + [(-hw, -0.1), (hw, -0.1)][0:0]
    def lay(y0, y1, hw, dz, m):
        p.loft([(y0, arc(hw, dz, y0)), (y1, arc(hw, dz, y1))], m)
    lay(-0.36, -0.03, 6.95, 4.6, "stone")
    lay(-0.46, -0.36, 7.0, 4.65, "brass")
    lay(-1.0, -0.46, 6.8, 4.45, "navy")
    lay(-2.6, -1.0, 6.7, 4.35, "window")
    lay(-2.75, -2.6, 6.9, 4.55, "brass")
    lay(-4.6, -2.75, 6.8, 4.45, "navy")
    lay(-3.8, -3.6, 6.86, 4.51, "coral")
    for i in range(1, N):
        a = math.pi * i / N
        x, z = math.cos(a) * 6.74, math.sin(a) * 4.39
        p.rbox(0.07, 0.07, -2.65, 1.7, 0.03, 0.01, "brass", steps=1, n=2, cx=x, cz=z)
    for s in (-1, 1):
        a = math.pi / 2 - s * 0.55
        ptube(p, [Vector((math.cos(a) * 6.6, -3.2, math.sin(a) * 4.3)), Vector((math.cos(a) * 7.0, -3.2, math.sin(a) * 4.7))], 0.3, "warn_glow", seg=14)
    return p.finish()


def flatcar():
    """옆 선로 납작 화물차 5.4 x 26 (윗면 y=0): 나무 널 바닥, 주황 테, 짧은 말뚝, 밑틀과 바퀴"""
    p = Piece("flatcar")
    L = 26.0
    n = 26
    for k in range(n):
        z = -L / 2 + (k + 0.5) * L / n
        p.box(-2.5, 2.5, -0.2, -0.005 - 0.006 * (k % 2), z - 0.48, z + 0.48, "wood", bevel=0.015)
    p.box(-2.5, 2.5, -0.5, -0.15, -L / 2 + 0.05, L / 2 - 0.05, "metal")
    for s in (-1, 1):
        x0, x1 = sorted((s * 2.5, s * 2.7))
        p.box(x0, x1, -0.75, -0.005, -L / 2, L / 2, "coral", bevel=0.03)
        for k in range(9):
            z = -L / 2 + 1.3 + k * (L - 2.6) / 8
            x0, x1 = sorted((s * 2.66, s * 2.78))
            p.box(x0, x1, -0.9, -0.1, z - 0.12, z + 0.12, "brass", bevel=0.02)
        z0, z1 = sorted((s * (L / 2 - 0.2), s * L / 2))
        p.box(-2.7, 2.7, -0.75, -0.005, z0, z1, "coral", bevel=0.03)
    p.box(-0.6, 0.6, -2.2, -0.5, -L / 2 + 2, L / 2 - 2, "navy")
    for e in (-1, 1):
        def bg(q):
            for s in (-1, 1):
                for z in (-1.2, 1.2):
                    x0, x1 = sorted((s * 1.2, s * 1.42))
                    q.cyl_x(x0, x1, -5.05, z, 0.78, "metal", seg=18)
                    x0, x1 = sorted((s * 1.4, s * 1.48))
                    q.cyl_x(x0, x1, -5.05, z, 0.55, "brass", seg=16)
                x0, x1 = sorted((s * 1.5, s * 1.7))
                q.box(x0, x1, -5.1, -4.6, -2.0, 2.0, "navy", bevel=0.04)
            q.box(-1.7, 1.7, -4.7, -3.9, -1.7, 1.7, "metal", bevel=0.05)
            q.loft([(-3.9, circ(0.9, 12)), (-2.2, circ(0.7, 12))], "navy")
        side(p, bg, rot_y(0.0, (0, 0, e * 8.6)))
    # 옆 트러스
    for s in (-1, 1):
        x = s * 2.3
        rail(p, (x, -2.4, -6.0), (x, -2.4, 6.0), 0.12, "navy", 6)
        for k in range(7):
            z = -9.0 + k * 3.0
            rail(p, (x, -0.7, z), (x, -2.4 if abs(z) < 7 else -0.7, z), 0.09, "navy", 6)
        rail(p, (x, -0.7, -9.0), (x, -2.4, -6.0), 0.11, "navy", 6)
        rail(p, (x, -0.7, 9.0), (x, -2.4, 6.0), 0.11, "navy", 6)
    return p.finish()


# ================================================================ 스쳐 지나가는 것

def viaduct():
    """다리 기둥과 아치 40m (다리판 밑면이 y=0, 아래로 19m): 밝은 돌"""
    p = Piece("viaduct")
    H = 18.6
    p.loft([(-H, Piece.rsq(17.5, 3.6, 0.3, 2)), (-H + 1.2, Piece.rsq(17.5, 3.6, 0.3, 2)), (-H + 1.4, Piece.rsq(16.6, 3.0, 0.3, 2)), (-4.6, Piece.rsq(15.8, 2.2, 0.3, 2))], "stone2")
    p.box(-16.4, 16.4, -5.0, -4.4, -2.7, 2.7, "stone", bevel=0.1)
    # 아치 갈비: 양쪽 바깥 면과 가운데
    n = 14
    for s in (-1, 1):
        for x0, x1, m in ((-16.2, -14.6, "stone"), (14.6, 16.2, "stone"), (-14.6, 14.6, "stone2")):
            prof = []
            for i in range(n + 1):
                a = (math.pi / 2) * i / n
                prof.append((s * (2.2 + (1 - math.cos(a)) * 17.8), -4.4 + math.sin(a) * 3.9))
            prof += [(s * 20.0, 0.0), (s * 2.0, 0.0), (s * 2.0, -4.4)]
            if s < 0:
                prof.reverse()
            p.prism(prof, x0, x1, m)
    return p.finish()


def pole():
    """전신주: 나무 기둥 + 가로대 둘 + 애자"""
    p = Piece("pole")
    p.loft([(0.0, circ(0.24, 8)), (12.0, circ(0.15, 8))], "bark")
    for y, w in ((11.2, 1.7), (10.2, 1.3)):
        p.box(-w, w, y - 0.12, y + 0.12, -0.12, 0.12, "bark")
        for x in (-w + 0.2, -w / 2, w / 2, w - 0.2):
            p.loft([(y + 0.1, circ(0.08, 6, x)), (y + 0.4, circ(0.13, 6, x)), (y + 0.5, circ(0.06, 6, x))], "stone")
    return p.finish()


def windmill():
    """풍차 (높이 약 16m): 크림색 몸, 남색 둥근 지붕, 날개 넷 (+z)"""
    p = Piece("windmill")
    p.loft([(0, circ(3.2, 12)), (0.8, circ(3.2, 12)), (0.8, circ(2.9, 12)), (11, circ(1.9, 12))], "stone")
    p.loft([(10.8, circ(2.4, 12)), (11.2, circ(2.4, 12)), (12.6, circ(1.7, 12)), (13.6, circ(0.4, 12))], "coral")
    p.loft([(5.2, circ(3.5, 12)), (5.5, circ(3.5, 12))], "wood_dark")
    p.box(-0.7, 0.7, 0.0, 2.2, 2.5, 3.25, "wood_dark")
    for y in (4.0, 8.2):
        p.box(-0.45, 0.45, y, y + 1.0, 1.9, 2.75 if y < 5 else 2.35, "window")
    ptube(p, [Vector((0, 11.4, 1.2)), Vector((0, 11.4, 3.2))], 0.35, "wood_dark", seg=8)
    for k in range(4):
        a = TAU * k / 4 + 0.35
        c, s = math.cos(a), math.sin(a)
        def T(v, c=c, s=s):
            return Vector((v.x * c - v.y * s, v.x * s + v.y * c + 11.4, v.z + 3.0))
        def blade(q):
            q.box(-0.12, 0.12, 0.0, 8.0, -0.1, 0.1, "wood_dark")
            q.box(0.12, 1.5, 1.6, 7.9, -0.03, 0.03, "stone")
            for j in range(6):
                q.box(0.0, 1.55, 1.6 + j * 1.25, 1.72 + j * 1.25, -0.07, 0.07, "wood_dark")
        side(p, blade, T)
    return p.finish()


def farmhouse():
    p = Piece("farmhouse")
    p.box(-4, 4, 0, 3.2, -2.6, 2.6, "stone")
    p.prism([(-3.2, 3.0), (3.2, 3.0), (0, 5.8)], -4.5, 4.5, "coral")
    p.box(2.0, 2.8, 4.0, 6.6, -0.4, 0.4, "stone2")
    p.box(4.0, 7.4, 0, 2.3, -2.0, 2.0, "stone2")
    p.prism([(-2.4, 2.2), (2.4, 2.2), (0, 3.9)], 3.8, 7.8, "coral")
    for s in (-1, 1):
        for x in (-2.8, 0.0, 2.4):
            p.box(x - 0.45, x + 0.45, 1.1, 2.2, s * 2.6 - 0.04, s * 2.6 + 0.04, "window")
    return p.finish()


def signal():
    """낮은 신호판: 선로를 건너는 문틀(보 8.5m)에서 팔이 내려와 가운데 길 위 y 1.35~2.0 에 주황 빗금 판"""
    p = Piece("signal")
    for s in (-1, 1):
        x = s * 17.0
        for dz in (-0.5, 0.5):
            p.box(x - 0.18, x + 0.18, -6.4, 8.9, dz - 0.14, dz + 0.14, "navy", bevel=0.03)
        for k in range(8):
            y = -5.6 + k * 1.8
            rail(p, (x, y, -0.5), (x, y + 1.5, 0.5), 0.07, "navy", 6)
        p.box(x - 0.6, x + 0.6, -6.5, -5.4, -1.0, 1.0, "stone", bevel=0.06)
    for dz in (-0.5, 0.5):
        for y in (8.4, 9.6):
            p.box(-17.2, 17.2, y - 0.13, y + 0.13, dz - 0.13, dz + 0.13, "navy", bevel=0.03)
        for k in range(17):
            x = -17 + k * 2.0
            rail(p, (x, 8.4, dz), (x + 1.0, 9.6, dz), 0.06, "navy", 5)
            rail(p, (x + 1.0, 9.6, dz), (x + 2.0, 8.4, dz), 0.06, "navy", 5)
    # 내려오는 팔
    for x in (-2.0, 2.0):
        p.box(x - 0.1, x + 0.1, 1.9, 8.5, -0.1, 0.1, "navy", bevel=0.03)
    rail(p, (-2.0, 3.0, 0), (2.0, 6.2, 0), 0.06, "brass", 6)
    rail(p, (2.0, 3.0, 0), (-2.0, 6.2, 0), 0.06, "brass", 6)
    # 판: 주황·크림 빗금 (양면)
    p.box(-2.75, 2.75, 1.38, 1.98, -0.12, 0.12, "stone", bevel=0.04)
    for sz in (-1, 1):
        def st(q):
            for k in range(7):
                x = -2.72 + k * 0.78
                a, b = max(x, -2.7), min(x + 0.42, 2.7)
                c, d = max(min(x + 0.34, 2.7), -2.7), min(x + 0.76, 2.7)
                flat(q, [(a, 1.42), (b, 1.42), (d, 1.94), (c, 1.94)], 0.115, 0.02, "coral")
            for x in (-2.0, 2.0):
                pts = [(x + math.cos(TAU * i / 16) * 0.34, 2.45 + math.sin(TAU * i / 16) * 0.34) for i in range(16)]
                flat(q, pts, 0.08, 0.16, "navy")
                pts = [(x + math.cos(TAU * i / 16) * 0.24, 2.45 + math.sin(TAU * i / 16) * 0.24) for i in range(16)]
                flat(q, pts, 0.24, 0.05, "warn_glow")
        side(p, st, rot_y(0.0 if sz > 0 else math.pi))
    return p.finish()


def tunnel():
    """터널 170m (입구가 z=0, 뒤로 -z): 풀 덮인 언덕, 돌 아치 문, 안쪽 갈비와 등. 천장 6.4m"""
    p = Piece("tunnel")
    L = 170.0
    hw, floor, spring, ceil = 16.8, -6.5, 3.4, 6.4
    n = 16
    bore = [(hw, floor)]
    for i in range(n + 1):
        a = math.pi * i / n
        e = 0.42   # 납작한 아치: 가운데 길 위 천장이 거의 평평하다
        c, s = math.cos(a), math.sin(a)
        bore.append((math.copysign(abs(c) ** e, c) * hw, spring + (ceil - spring) * (abs(s) ** e)))
    bore.append((-hw, floor))

    def ring(pts, z, grow=0.0):
        out = []
        for (x, y) in pts:
            d = math.hypot(x, max(y - spring, 0) * 2 + 0.001)
            out.append(Vector((x + (x / d if d else 0) * grow, y + (grow if y > spring else 0) * min(1.0, max(0.0, (y - spring) / 2.0 + 0.35)), z)))
        return out
    # 안벽
    # (두께 있는 껍질로 만들어 면이 안쪽을 보게 한다)
    A, B = ring(bore, 0.0), ring(bore, -L)
    Ao, Bo = [ring([(x * 1.03, y + (0.35 if y > spring + 0.4 else 0.0)) for (x, y) in bore], z) for z in (0.0, -L)]
    sweep(p, [[a, b, bo, ao] for a, b, bo, ao in zip(A, B, Bo, Ao)], "tunnel")
    # 갈비와 등: 10m 마다
    for k in range(17):
        z = -5.0 - k * 10.0
        r0, r1 = ring(bore, z), [Vector((v.x * 0.965, v.y - (0.0 if v.y < spring + 0.2 else 0.22), v.z)) for v in ring(bore, z)]
        for zz in (0.0,):
            rings = []
            for v, w in zip(r0, r1):
                rings.append([Vector((v.x, v.y + 0.02, z - 0.5)), Vector((v.x, v.y + 0.02, z + 0.5)), Vector((w.x, w.y + 0.01, z + 0.5)), Vector((w.x, w.y + 0.01, z - 0.5))])
            sweep(p, rings, "navy", smooth=False)
        for s in (-1, 1):
            p.box(s * 15.9 - 0.35, s * 15.9 + 0.35, 1.2, 2.2, z - 0.6, z + 0.6, "glow", bevel=0.08)
            p.box(s * 16.2 - 0.3, s * 16.2 + 0.3, 1.0, 2.4, z - 0.8, z + 0.8, "brass", bevel=0.05)
        for x in (-6.5, 6.5):
            p.box(x - 0.25, x + 0.25, 6.36, 6.46, z + 4.4, z + 5.6, "glow")
    # 언덕: 문 위로 부풀어 오른 풀 언덕
    prof = [(62, -27), (50, -20), (40, -6), (31, 6), (20, 15), (7, 19), (-7, 19.5), (-20, 15.5), (-32, 7), (-41, -6), (-52, -19), (-64, -27)]
    inner = [(x * 1.05, y + (0.6 if y > spring + 0.4 else 0.0)) for (x, y) in reversed(bore)]
    inner[0], inner[-1] = (inner[0][0], -27.0), (inner[-1][0], -27.0)
    rings = []
    for z, k in ((-1.2, 0.80), (-14, 0.93), (-50, 1.06), (-100, 1.02), (-150, 0.95), (-L + 1.2, 0.80)):
        rings.append([Vector((x * (0.55 + 0.45 * k), y * k if y > 0 else y, z)) for (x, y) in prof] + [Vector((x, y, z)) for (x, y) in inner])
    sweep(p, rings, "grass")
    # 양 끝 돌 문: 큰 네모 벽에 뚫린 아치
    for z, s in ((0.0, 1), (-L, -1)):
        outer = [(38.0, -27.0), (38.0, -2.0), (30.0, 5.0), (24.0, 11.5), (14.0, 14.0), (0.0, 16.0), (-14.0, 14.0), (-24.0, 11.5), (-30.0, 5.0), (-38.0, -2.0), (-38.0, -27.0)]
        # 벽을 안쪽 구멍 점과 바깥 점 사이 띠로 채운다
        inner = bore
        m = len(inner)
        outs = []
        seg = []
        tot = 0.0
        for i in range(len(outer) - 1):
            d = math.dist(outer[i], outer[i + 1])
            seg.append(d)
            tot += d
        for i in range(m):
            t = tot * i / (m - 1)
            j = 0
            while j < len(seg) - 1 and t > seg[j]:
                t -= seg[j]
                j += 1
            u = min(1.0, t / seg[j])
            outs.append((outer[j][0] + (outer[j + 1][0] - outer[j][0]) * u, outer[j][1] + (outer[j + 1][1] - outer[j][1]) * u))
        rr = []
        for (ix, iy), (ox, oy) in zip(inner, outs):
            rr.append([Vector((ix, iy, z)), Vector((ox, oy, z)), Vector((ox, oy, z - s * 1.6)), Vector((ix, iy, z - s * 1.6))])
        sweep(p, rr, "stone2", smooth=False)
        # 아치 테두리 돌과 쐐기돌
        rr = []
        for (ix, iy) in bore:
            k = 1.075
            oy = iy + (1.1 if iy > spring + 0.4 else 0.0)
            rr.append([Vector((ix, iy, z + s * 0.35)), Vector((ix * k, oy, z + s * 0.35)), Vector((ix * k, oy, z - s * 0.3)), Vector((ix, iy, z - s * 0.3))])
        sweep(p, rr, "stone", smooth=False)
        zz = sorted((z - s * 0.2, z + s * 0.6))
        p.box(-1.1, 1.1, 6.3, 8.6, zz[0], zz[1], "brass", bevel=0.1)
        zz = sorted((z - s * 0.4, z + s * 0.8))
        p.box(-26, 26, 10.6, 11.5, zz[0], zz[1], "stone", bevel=0.12)
        # 천장 높이 경고 띠
        for k in range(12):
            x = -12 + k * 2.0
            zz = sorted((z + s * 0.36, z + s * 0.44))
            p.box(x, x + 1.0, 6.42, 7.0, zz[0], zz[1], "coral")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [_container("container", 6.0), _container("container_s", 3.0), crate(), cabin(), tank(), hatch(), billboard(), mast(),
           hull_side(), hull_end(), bogie(), gangway(), loco_nose(), tail(), flatcar(),
           viaduct(), pole(), windmill(), farmhouse(), signal(), tunnel()]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
        print(ob.name, sum(len(f.vertices) - 2 for f in ob.data.polygons), len(ob.data.materials))
    path = os.path.join(out_dir, "rail_kit.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":
    main()
