"""하늘을 나는 보스 '묶인 이무기'와 그 맵(승천의 탑) 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

- 이무기(길이 약 25m): 머리, 턱, 몸 마디, 갈기 마디, 꼬리가 따로 된 조각. 앞이 +Z, 위가 +Y, 원점은 마디 가운데 (턱은 경첩).
  움직임은 게임 코드(scripts/boss/imugi_rig.gd)가 머리를 따라 몸을 늘어놓아 만든다. 뼈대(스켈레톤)는 없다.
- 맵 조각: 가운데 기둥 한 층과 꼭대기, 둥근 발코니 30도 조각, 기둥, 떠 있는 바위, 나선 돌판, 부러진 문.
재질 이름은 게임(ArenaKit)이 같은 이름의 재질로 바꿔 칠한다. 이무기 재질은 i_ 로 시작한다.

실행 (pip install bpy):
    python tools/blender/make_imugi.py -- <저장소 루트>
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, G, ptube, flat, sweep, emblem  # noqa: E402
from make_colossus import slab, block, put, band, export  # noqa: E402

TAU = math.tau
V = Vector

SC, SC2, BL, BZ, GL, FN, DK, IV = "i_scale", "i_scale2", "i_belly", "i_bronze", "i_glow", "i_fin", "i_dark", "i_ivory"


# ================================================================ 이무기

def oval(z, rx, ry, a0=0.0, a1=TAU, n=20, cy=0.0, k=1.0):
    """z 자리의 타원 둘레 점 (a 0 = 오른쪽, 90도 = 위). 온 바퀴면 끝점을 뺀다"""
    full = abs(a1 - a0 - TAU) < 1e-6
    m = n if full else n + 1
    return [V((math.cos(a0 + (a1 - a0) * i / n) * rx * k, cy + math.sin(a0 + (a1 - a0) * i / n) * ry * k, z)) for i in range(m)]


def shell(p, stations, a0, a1, t, m, n=10):
    """몸을 감싸는 판: stations [(z, rx, ry, cy)], 각도 a0~a1, 두께 t"""
    rings = []
    for (z, rx, ry, cy) in stations:
        out = oval(z, rx + t, ry + t, a0, a1, n, cy)
        inn = oval(z, rx - 0.03, ry - 0.03, a0, a1, n, cy)
        rings.append(out + list(reversed(inn)))
    sweep(p, rings, m)


def scale(p, z, a, rx, ry, w, front, tail, lift, m):
    """비늘 한 장: 각도 a 에 붙어 뒤(-z)로 뾰족하게 들리는 마름모. 가운데 등줄이 솟아 빛을 받는다"""
    def on(ang, zz, up):
        return V((math.cos(ang) * (rx + up), math.sin(ang) * (ry + up), zz))
    top = [on(a, z + front, 0.0), on(a + w, z, 0.012), on(a + w * 0.72, z - tail * 0.55, lift * 0.55), on(a, z - tail, lift),
           on(a - w * 0.72, z - tail * 0.55, lift * 0.55), on(a - w, z, 0.012)]
    vs = [p.bm.verts.new(G(v)) for v in top]
    ridge = p.bm.verts.new(G(on(a, z - tail * 0.12, lift * 0.62 + 0.03)))
    for i in range(6):
        p.face([vs[i], vs[(i + 1) % 6], ridge], m, False)


def scales(p, size, rows, z0, z1, a0, a1, w, m, m2):
    """등을 덮는 비늘 줄들 (줄마다 반 칸 엇갈림). size(z) = (rx, ry)"""
    step = (z1 - z0) / rows
    for j in range(rows):
        z = z1 - (j + 0.5) * step
        n = int(round((a1 - a0) / (w * 1.62)))
        d = (a1 - a0) / n
        for i in range(n + (j % 2)):
            a = a0 + (i + (0.0 if j % 2 else 0.5)) * d
            rx, ry = size(z)
            edge = min(a - a0, a1 - a) < d * 0.9
            scale(p, z, a, rx, ry, w, step * 0.62, step * 1.0, 0.085, m2 if edge or (i + j) % 7 == 0 else m)


def body_seg(name, mane):
    """몸 마디 (길이 약 2.1, 반지름 약 1). 머리 쪽(+z)이 좁아 앞 마디 밑으로 들어가고, 뒤가 벌어져 비늘처럼 겹친다"""
    p = Piece(name)
    sweep(p, [oval(1.05, 0.72, 0.68), oval(0.6, 0.86, 0.82), oval(-0.5, 0.9, 0.86), oval(-1.05, 0.7, 0.66)], DK)
    deg = math.radians
    st = lambda z0, z1, g: [(z1, 0.80 + g, 0.76 + g, 0), (z1 - (z1 - z0) * 0.45, 0.93 + g, 0.89 + g, 0), (z0, 1.0 + g, 0.96 + g, 0), (z0 - 0.05, 0.93 + g, 0.89 + g, 0)]
    # 등과 옆구리: 겹쳐 덮인 비늘
    skin = lambda z: (0.90 + 0.06 * (0.95 - z) / 1.9, 0.86 + 0.06 * (0.95 - z) / 1.9)
    scales(p, skin, 5, -1.0, 0.95, deg(-24), deg(204), deg(15.5), SC, SC2)
    # 옆줄 (양쪽)
    for s in (0, 1):
        f = lambda a, b: (deg(a), deg(b)) if s == 0 else (deg(180 - b), deg(180 - a))
        # 빛나는 결속 결
        a, b = f(-31, -27)
        shell(p, st(-0.96, 0.9, 0.05), a, b, 0.06, GL, 2)
    # 배: 옅은 가로 판 넷
    for i in range(3):
        z1 = 1.0 - i * 0.66
        shell(p, st(z1 - 0.66, z1, -0.05 + 0.008 * i), deg(207), deg(333), 0.05, BL, 10)
    if mane:
        # 등지느러미 갈기: 뒤로 눕는 큰 깃 하나 + 작은 깃 둘, 밑동은 청동
        put(p, lambda q: slab(q, [(0.86, 0.16, 0.62, 0.08), (1.08, 0.11, 0.5, 0.06), (1.14, 0.06, 0.4, 0.03)], BZ), (0, 0, -0.1))
        for (z, h, back, w) in ((0.15, 1.25, 1.15, 0.62), (0.55, 0.75, 0.7, 0.42), (-0.45, 0.8, 0.85, 0.45)):
            pts = [(-w * 0.5, 0.0), (w * 0.5, 0.0), (w * 0.15 - back * 0.45, h * 0.6), (-back, h), (-w * 0.45 - back * 0.32, h * 0.38)]
            put(p, lambda q: flat(q, pts, -0.035, 0.07, FN), (0, 1.02, z), (0, -90, 0))
    else:
        for i in range(3):
            put(p, lambda q: slab(q, [(0, 0.13, 0.24, 0.05), (0.16, 0.09, 0.16, 0.04), (0.3, 0.015, 0.05, 0.008)], BZ), (0, 0.98, 0.5 - i * 0.55), (-24, 0, 0))
    return p.finish()


def tail():
    """꼬리 (길이 약 4.2, 원점은 앞 끝에서 1.0 뒤): 점점 가늘어지다가 부채 깃으로 끝난다"""
    p = Piece("tail")
    zs = [(1.0, 0.72), (0.3, 0.9), (-0.8, 0.74), (-1.9, 0.5), (-2.7, 0.26), (-3.0, 0.08)]
    sweep(p, [oval(z, r * 0.92, r * 0.88) for z, r in zs], DK)
    deg = math.radians
    for i in range(4):
        z1 = 0.85 - i * 0.82
        g = lambda z: 0.9 - max(0.0, 0.3 - z) * 0.215
        shell(p, [(z1, g(z1) * 0.95, g(z1) * 0.92, 0), (z1 - 0.78, g(z1 - 0.8) + 0.06, g(z1 - 0.8) + 0.04, 0)], deg(205), deg(335), 0.04, BL, 8)
        put(p, lambda q: slab(q, [(0, 0.1, 0.2, 0.04), (0.28, 0.012, 0.05, 0.006)], BZ), (0, g(z1 - 0.5) * 0.98, z1 - 0.45), (-28, 0, 0))
    scales(p, lambda z: ((0.92 - max(0.0, 0.3 - z) * 0.215), (0.89 - max(0.0, 0.3 - z) * 0.215)), 8, -2.3, 0.95, deg(-18), deg(198), deg(17), SC, SC2)
    for a, ln in ((90, 1.7), (38, 1.35), (142, 1.35), (-20, 1.05), (200, 1.05)):
        d = V((math.cos(deg(a)), math.sin(deg(a)), 0))
        base = V((0, 0, -2.35))
        ptube(p, [base, base + d * ln * 0.35 + V((0, 0, -0.55)), base + d * ln * 0.75 + V((0, 0, -1.25)), base + d * ln * 0.8 + V((0, 0, -1.95))], [0.12, 0.24, 0.17, 0.01], FN, seg=6, flat_y=0.35)
    return p.finish()


def head():
    """머리 (원점 = 목 잇는 자리, 앞 +Z 로 약 3.2). 부러진 뿔, 청동 재갈, 길게 휘는 수염. 이마(y 1.0, z 0.75)에 여의주 자리"""
    p = Piece("head")
    deg = math.radians
    # 두개골 → 주둥이 (아래는 납작: 턱이 따로)
    def ring(z, w, top, bot, sq=0.0):
        out = []
        for i in range(18):
            a = TAU * i / 18
            x, y = math.cos(a), math.sin(a)
            y = y * (top if y > 0 else bot)
            out.append(V((x * w * (1 + sq * abs(math.sin(2 * a))), y, z)))
        return out
    sweep(p, [ring(-0.7, 0.72, 0.68, 0.66), ring(-0.1, 1.02, 0.95, 0.72), ring(0.55, 1.06, 0.92, 0.5, 0.05), ring(1.15, 0.82, 0.72, 0.3, 0.08),
              ring(1.9, 0.66, 0.56, 0.2, 0.1), ring(2.6, 0.62, 0.56, 0.18, 0.1), ring(2.95, 0.44, 0.4, 0.14, 0.06), ring(3.05, 0.2, 0.2, 0.08)], SC)
    scales(p, lambda z: (1.05 - abs(z - 0.25) * 0.10, 0.95 - max(0.0, z - 0.4) * 0.30 - max(0.0, -z) * 0.15), 5, -0.55, 0.62, deg(18), deg(162), deg(12), SC, SC2)
    # 콧등 판 셋과 콧구멍
    for i, (z, w, y) in enumerate(((1.35, 0.44, 0.66), (1.85, 0.38, 0.55), (2.35, 0.34, 0.54))):
        put(p, lambda q: slab(q, [(0, w, 0.32, 0.12), (0.1, w * 0.86, 0.27, 0.1), (0.15, w * 0.5, 0.16, 0.06)], SC2), (0, y - 0.03, z), (6, 0, 0))
    for s in (-1, 1):
        put(p, lambda q: slab(q, [(0, 0.17, 0.2, 0.08), (0.16, 0.12, 0.15, 0.06)], SC2), (s * 0.3, 0.45, 2.72), (18, 0, -s * 24))
        put(p, lambda q: block(q, -0.06, 0.06, 0, 0.05, -0.09, 0.09, DK, 0.02), (s * 0.34, 0.60, 2.80), (30, 0, -s * 24))
        # 눈두덩과 눈: 앞을 노려보는 비스듬한 판
        put(p, lambda q: slab(q, [(-0.1, 0.12, 0.5, 0.07), (0.1, 0.24, 0.62, 0.1), (0.22, 0.1, 0.44, 0.05)], SC2), (s * 0.74, 0.62, 0.85), (14, s * 16, -s * 20))
        put(p, lambda q: flat(q, [(-0.34, -0.04), (-0.05, -0.17), (0.3, -0.06), (0.34, 0.07), (-0.05, 0.11)], 0, 0.1, DK), (s * 0.90, 0.40, 0.95), (0, s * 68, 0))
        put(p, lambda q: flat(q, [(-0.24, -0.02), (-0.03, -0.11), (0.22, -0.03), (0.24, 0.05), (-0.03, 0.07)], 0.08, 0.06, GL), (s * 0.90, 0.40, 0.95), (0, s * 68, 0))
        # 뿔: 왼쪽은 자라다 만 짧은 가지뿔, 오른쪽은 부러져 청동으로 감쌌다
        root = V((s * 0.5, 0.78, 0.05))
        if s < 0:
            ptube(p, [root, root + V((-0.3, 0.5, -0.45)), root + V((-0.55, 0.85, -1.05)), root + V((-0.6, 1.25, -1.6))], [0.24, 0.2, 0.14, 0.02], IV, seg=8)
            ptube(p, [root + V((-0.42, 0.68, -0.72)), root + V((-0.85, 0.95, -0.85)), root + V((-1.05, 1.3, -1.05))], [0.13, 0.1, 0.01], IV, seg=7)
        else:
            ptube(p, [root, root + V((0.3, 0.5, -0.45)), root + V((0.4, 0.66, -0.68))], [0.24, 0.2, 0.18], IV, seg=8)
            ptube(p, [root + V((0.1, 0.17, -0.15)), root + V((0.22, 0.36, -0.33))], [0.27, 0.25], BZ, seg=8)
        # 갈기: 볼 뒤로 뻗는 깃 다섯
        for k, (a, ln, m) in enumerate(((62, 1.5, FN), (34, 1.8, FN), (8, 1.65, SC2), (-18, 1.35, FN), (-44, 1.0, SC2))):
            d = V((s * math.cos(deg(a)), math.sin(deg(a)), 0))
            b = V((s * 0.62 * math.cos(deg(a)), 0.62 * math.sin(deg(a)), -0.05))
            ptube(p, [b, b + d * ln * 0.42 + V((0, 0, -0.4)), b + d * ln * 0.78 + V((0, 0, -1.05)), b + d * ln * 0.8 + V((0, 0, -1.9))], [0.16, 0.26, 0.18, 0.01], m, seg=6, flat_y=0.4)
        # 윗니
        for k in range(6):
            z = 2.78 - k * 0.3
            ln = 0.42 if k == 0 else 0.2 + 0.04 * (k % 2)
            put(p, lambda q: slab(q, [(-ln, 0.01, 0.01, 0.004), (0, 0.07, 0.08, 0.03)], IV), (s * (0.4 + 0.045 * k if k else 0.34), -0.1, z), (0, 0, -s * 6))
        # 수염: 콧등에서 길게 뒤로 휜다
        ptube(p, [V((s * 0.5, 0.18, 2.55)), V((s * 1.15, 0.35, 2.75)), V((s * 1.75, 0.2, 2.2)), V((s * 2.0, -0.15, 1.2)), V((s * 2.35, -0.1, 0.1)), V((s * 2.9, 0.3, -0.9))],
              [0.08, 0.075, 0.065, 0.055, 0.04, 0.008], FN, seg=6)
    # 등줄기 갈기
    put(p, lambda q: flat(q, [(-0.3, 0.0), (0.35, 0.0), (-0.35, 0.65), (-1.2, 1.05), (-0.75, 0.4)], -0.05, 0.1, FN), (0, 0.85, -0.2), (0, -90, 0))
    # 끊어진 청동 재갈: 주둥이를 감은 띠와 옆 고리
    for z, w, h in ((1.5, 0.80, 0.70),):
        out = [V((x * 1.09, y * 1.12, zz)) for zz in (z - 0.13, z + 0.13) for x, y, _ in ring(z, w, h, 0.26, 0.09)]
        n = 18
        inn = [V((v.x * 0.88, v.y * 0.88, v.z)) for v in out]
        sweep(p, [inn[:n], out[:n], out[n:], inn[n:]], BZ, cap0=False, cap1=False, smooth=False)
    for s in (-1, 1):
        put(p, lambda q: (flat(q, [(math.cos(TAU * k / 6) * 0.2, math.sin(TAU * k / 6) * 0.2) for k in range(6)], 0, 0.1, BZ), emblem(q, 0, 0, 0.1, 0.62, GL)), (s * 0.82, 0.2, 1.5), (0, s * 90, 0))
    # 여의주 받침 (이마)
    for k in range(6):
        a = TAU * k / 6
        put(p, lambda q: slab(q, [(0, 0.09, 0.07, 0.03), (0.26, 0.05, 0.04, 0.015), (0.42, 0.008, 0.008, 0.003)], BZ), (math.cos(a) * 0.4, 0.80, 0.72 + math.sin(a) * 0.4), (math.sin(a) * 16, 0, -math.cos(a) * 16))
    # 입천장
    put(p, lambda q: block(q, -0.5, 0.5, -0.14, -0.06, 0.9, 2.7, FN, 0.03))
    return p.finish()


def jaw():
    """아래턱 (원점 = 턱 경첩, 앞 +Z 로 약 2.4)"""
    p = Piece("jaw")
    def ring(z, w, top, bot):
        return [V((math.cos(TAU * i / 14) * w, math.sin(TAU * i / 14) * (top if math.sin(TAU * i / 14) > 0 else bot), z)) for i in range(14)]
    sweep(p, [ring(-0.35, 0.5, 0.2, 0.3), ring(0.2, 0.82, 0.16, 0.42), ring(1.0, 0.62, 0.12, 0.32), ring(1.9, 0.52, 0.12, 0.28), ring(2.25, 0.34, 0.1, 0.2), ring(2.36, 0.12, 0.05, 0.08)], BL)
    put(p, lambda q: slab(q, [(0, 0.36, 0.95, 0.15), (0.06, 0.3, 0.85, 0.12)], FN), (0, 0.10, 1.1))
    for s in (-1, 1):
        for k in range(5):
            ln = 0.36 if k == 0 else 0.2
            put(p, lambda q: slab(q, [(0, 0.07, 0.08, 0.03), (ln, 0.01, 0.01, 0.004)], IV), (s * (0.28 + 0.05 * k), 0.07, 2.12 - k * 0.34))
        ptube(p, [V((s * 0.3, -0.25, 1.9)), V((s * 0.5, -0.75, 1.7)), V((s * 0.55, -1.15, 1.2))], [0.09, 0.08, 0.01], FN, seg=6)
    ptube(p, [V((0, -0.24, 2.1)), V((0, -0.85, 2.0)), V((0, -1.4, 1.45))], [0.11, 0.1, 0.01], FN, seg=6)
    return p.finish()


def orb():
    """여의주 (지름 약 0.75)"""
    p = Piece("orb")
    sweep(p, [[V((math.cos(TAU * i / 16) * math.sin(math.pi * j / 9) * 0.38, math.cos(math.pi * j / 9) * 0.38, math.sin(TAU * i / 16) * math.sin(math.pi * j / 9) * 0.38)) for i in range(16)] for j in range(1, 9)], GL)
    return p.finish()


# ================================================================ 맵: 승천의 탑

def ngon(r, n=8, off=math.pi / 8):
    return [(math.cos(TAU * k / n + off) * r, math.sin(TAU * k / n + off) * r) for k in range(n)]


SPIRE_R = 3.2          # 꼭짓점까지
APO = SPIRE_R * math.cos(math.pi / 8)
SEG_H = 5.5


def spire_seg(name, variant):
    """가운데 기둥 한 층 (높이 5.5, 팔각 꼭짓점 반지름 3.2). 면마다 다른 새김: 0 감아 오르는 비늘 띠, 1 결속 문장"""
    p = Piece(name)
    p.loft([(0, ngon(SPIRE_R - 0.08)), (SEG_H, ngon(SPIRE_R - 0.08))], "stone")
    # 돌 이음매: 층마다 모서리를 감싼 귀돌
    for k in range(8):
        a = TAU * k / 8 + math.pi / 8
        for j in range(5):
            h0 = 0.62 + j * 0.88
            w = 0.34 if (j + k) % 2 else 0.24
            put(p, lambda q: slab(q, [(0, w, 0.16, 0.05), (0.78, w, 0.16, 0.05)], "stone2"), (math.cos(a) * (SPIRE_R - 0.17), h0, math.sin(a) * (SPIRE_R - 0.17)), (0, 90 - math.degrees(a), 0))
    for y, h, m, g in ((0.0, 0.42, "slate", 0.1), (0.42, 0.12, "brass", 0.05), (SEG_H - 0.3, 0.3, "slate", 0.06)):
        p.loft([(y, ngon(SPIRE_R + g - 0.03)), (y + 0.05, ngon(SPIRE_R + g)), (y + h - 0.05, ngon(SPIRE_R + g)), (y + h, ngon(SPIRE_R + g - 0.03))], m)
    for k in range(8):
        a = TAU * (k + 0.5) / 8 + math.pi / 8
        at = (math.cos(a) * (APO - 0.08), 0, math.sin(a) * (APO - 0.08))
        rot = (0, 90 - math.degrees(a), 0)
        if (k + variant) % 2 == 0:
            def panel(q):
                flat(q, [(-0.62, 0.95), (0.62, 0.95), (0.62, 4.4), (0.0, 4.85), (-0.62, 4.4)], -0.02, 0.08, "teal")
                flat(q, [(-0.05, 1.2), (0.05, 1.2), (0.05, 2.2), (-0.05, 2.2)], 0.05, 0.03, "tech_glow")
                emblem(q, 0, 2.85, 0.065, 2.2, "tech_glow")
                flat(q, [(-0.05, 3.5), (0.05, 3.5), (0.05, 4.4), (-0.05, 4.4)], 0.05, 0.03, "tech_glow")
            put(p, panel, at, rot)
        else:
            def scales(q):
                # 비스듬히 감아 오르는 비늘 새김
                for r in range(4):
                    for c in range(2):
                        x = -0.36 + c * 0.72
                        y = 1.0 + r * 0.95 + c * 0.3
                        flat(q, [(x - 0.34, y + 0.5), (x - 0.2, y + 0.12), (x, y), (x + 0.2, y + 0.12), (x + 0.34, y + 0.5), (x, y + 0.7)], -0.02, 0.07 + 0.02 * c, "stone2")
            put(p, scales, at, rot)
    return p.finish()


def spire_cap():
    """꼭대기: 세 겹 처마와 부서진 여의주 받침 (바닥 y=0, 지붕 위는 설 수 있는 단 y 1.6)"""
    p = Piece("spire_cap")
    p.loft([(0, ngon(SPIRE_R + 0.1)), (0.35, ngon(SPIRE_R + 0.55)), (0.6, ngon(SPIRE_R + 0.55)), (0.75, ngon(SPIRE_R + 0.3))], "slate")
    p.loft([(0.75, ngon(SPIRE_R + 0.2)), (0.9, ngon(SPIRE_R + 0.2))], "brass")
    p.loft([(0.9, ngon(SPIRE_R - 0.1)), (1.45, ngon(SPIRE_R - 0.1)), (1.6, ngon(SPIRE_R - 0.25))], "stone2")
    for k in range(8):
        a = TAU * k / 8 + math.pi / 8
        put(p, lambda q: slab(q, [(0, 0.2, 0.2, 0.06), (1.1, 0.13, 0.13, 0.04), (1.9 if k % 3 else 1.2, 0.03, 0.03, 0.01)], "brass"), (math.cos(a) * 2.75, 1.5, math.sin(a) * 2.75), (-math.sin(a) * 14, 0, math.cos(a) * 14))
    return p.finish()


R0, R1 = 6.4, 11.6


def arc_pts(r0, r1, h, n=4):
    a = [-h + 2 * h * i / n for i in range(n + 1)]
    return [(math.cos(t) * r1, math.sin(t) * r1) for t in a] + [(math.cos(t) * r0, math.sin(t) * r0) for t in reversed(a)]


def deck_seg():
    """둥근 발코니 30도 조각 (윗면 y=0, 가운데 방향 +X). 원점은 탑 가운데"""
    p = Piece("deck_seg")
    H = math.radians(15)
    e = 0.0035
    p.loft([(-0.75, arc_pts(R0 + 0.15, R1 - 0.15, H)), (-0.6, arc_pts(R0, R1, H)), (-0.05, arc_pts(R0, R1, H))], "slate")
    # 바닥돌: 세 줄, 줄마다 엇갈린 돌
    rows = ((R0 + 0.42, 8.0, 2, "stone"), (8.0, 9.75, 3, "stone2"), (9.75, R1 - 0.42, 3, "stone"))
    for (a, b, n, m) in rows:
        for k in range(n):
            h0 = -H + 2 * H * k / n + e
            h1 = -H + 2 * H * (k + 1) / n - e
            pts = [(math.cos(h0) * b, math.sin(h0) * b), (math.cos((h0 + h1) / 2) * b, math.sin((h0 + h1) / 2) * b), (math.cos(h1) * b, math.sin(h1) * b),
                   (math.cos(h1) * (a + 0.02), math.sin(h1) * (a + 0.02)), (math.cos((h0 + h1) / 2) * (a + 0.02), math.sin((h0 + h1) / 2) * (a + 0.02)), (math.cos(h0) * (a + 0.02), math.sin(h0) * (a + 0.02))]
            p.loft([(-0.1, pts), (0.0, pts)], m)
    # 안팎 테: 옥빛 돌 + 놋쇠 선
    for a, b, m in ((R0 + 0.02, R0 + 0.3, "teal"), (R0 + 0.3, R0 + 0.42, "brass"), (R1 - 0.42, R1 - 0.3, "brass"), (R1 - 0.3, R1 - 0.02, "teal")):
        p.loft([(-0.1, arc_pts(a, b, H)), (0.004, arc_pts(a, b, H))], m)
    # 밑: 받침 서까래와 빛나는 결 (아래에서 올려다보는 일이 많다)
    for s in (-1, 1):
        put(p, lambda q: slab(q, [(-1.15, 1.2, 0.14, 0.05, -0.6, 0), (-0.72, 2.45, 0.2, 0.06, 0, 0)], "stone2"), (9.0 * math.cos(H / 2), 0, s * 9.0 * math.sin(H / 2)), (0, -s * 7.5, 0))
    put(p, lambda q: block(q, 6.9, 11.1, -0.80, -0.74, -0.07, 0.07, "tech_glow", 0.02))
    return p.finish()


def pillar():
    """숨는 기둥 (지름 1.5, 높이 3.4)"""
    p = Piece("cover_pillar")
    p.loft([(0, ngon(0.88)), (0.3, ngon(0.88)), (0.36, ngon(0.74))], "slate")
    p.loft([(0.36, ngon(0.68)), (2.7, ngon(0.64))], "stone")
    p.loft([(1.3, ngon(0.69)), (1.34, ngon(0.73)), (1.6, ngon(0.73)), (1.64, ngon(0.69))], "teal")
    p.loft([(2.7, ngon(0.7)), (2.82, ngon(0.7))], "brass")
    p.loft([(2.82, ngon(0.66)), (3.05, ngon(0.86)), (3.35, ngon(0.86)), (3.4, ngon(0.82))], "stone2")
    return p.finish()


def islet():
    """떠 있는 바위 (윗면 y=0, 반지름 2.3)"""
    rnd = random.Random(9)
    p = Piece("islet")
    n = 9
    off = [rnd.uniform(0.86, 1.1) for _ in range(n)]
    rings = []
    for y, k in ((-4.2, 0.08), (-3.0, 0.42), (-1.7, 0.78), (-0.7, 1.05), (-0.3, 1.0)):
        rings.append([V((math.cos(TAU * i / n) * 2.3 * k * off[i], y + rnd.uniform(-0.15, 0.15) * (k > 0.1), math.sin(TAU * i / n) * 2.3 * k * off[i])) for i in range(n)])
    sweep(p, rings, "rock", smooth=False)
    p.loft([(-0.45, ngon(2.38)), (-0.12, ngon(2.38)), (-0.05, ngon(2.3))], "slate")
    p.loft([(-0.1, ngon(2.22)), (0.0, ngon(2.22))], "stone")
    p.loft([(-0.05, ngon(1.5)), (0.005, ngon(1.5))], "teal")
    p.loft([(-0.05, ngon(1.32)), (0.01, ngon(1.32))], "stone2")
    put(p, lambda q: emblem(q, 0, 0, 0, 3.0, "brass"), (0, 0.006, 0), (-90, 0, 0))
    return p.finish()


def plate():
    """나선 돌판 (윗면 y=0, 지름 3): 연꽃잎이 받친 둥근 돌"""
    p = Piece("plate")
    n = 12
    p.loft([(-0.45, ngon(0.9, n, 0)), (-0.3, ngon(1.42, n, 0)), (-0.06, ngon(1.5, n, 0)), (0, ngon(1.45, n, 0))], "stone2")
    p.loft([(-0.03, ngon(1.2, n, 0)), (0.006, ngon(1.2, n, 0))], "teal")
    p.loft([(-0.03, ngon(1.05, n, 0)), (0.012, ngon(1.05, n, 0))], "stone")
    put(p, lambda q: emblem(q, 0, 0, 0, 2.3, "brass"), (0, 0.008, 0), (-90, 0, 0))
    for k in range(8):
        a = TAU * k / 8
        put(p, lambda q: slab(q, [(-0.75, 0.05, 0.03, 0.01, 0, -0.55), (-0.45, 0.36, 0.05, 0.02, 0, -0.1), (-0.1, 0.42, 0.06, 0.02, 0, 0.08), (0.1, 0.12, 0.04, 0.01, 0, 0.16)], "coral"), (math.cos(a) * 1.4, -0.12, math.sin(a) * 1.4), (0, 90 - math.degrees(a), 0))
    p.loft([(-0.95, ngon(0.18, 8)), (-0.45, ngon(0.5, 8))], "tech_glow")
    return p.finish()


def gate():
    """부러진 승천의 문 (너비 7, 높이 6.4): 바닥 층 가장자리에 서 있는 두 기둥과 끊긴 들보"""
    p = Piece("gate")
    for s in (-1, 1):
        put(p, lambda q: (slab(q, [(0, 0.8, 0.8, 0.2), (0.5, 0.8, 0.8, 0.2), (0.6, 0.62, 0.62, 0.18)], "slate"),
                          slab(q, [(0.6, 0.55, 0.55, 0.18), (5.2, 0.46, 0.46, 0.15)], "coral"),
                          band(q, 4.5, 0.25, 0.5, 0.5, 0.16, "brass"), band(q, 1.0, 0.25, 0.56, 0.56, 0.18, "brass")), (s * 2.9, 0, 0), (0, 0, s * 2.5))
    put(p, lambda q: slab(q, [(0, 0.9, 0.3, 0.06), (0.45, 1.6, 0.36, 0.08), (0.6, 1.75, 0.42, 0.08)], "slate"), (-2.9, 5.2, 0), (0, 0, 4))
    put(p, lambda q: slab(q, [(0, 1.7, 0.26, 0.05), (0.4, 1.7, 0.26, 0.05)], "coral"), (-1.7, 4.0, 0), (0, 0, -3))
    put(p, lambda q: slab(q, [(0, 0.9, 0.3, 0.06), (0.45, 1.25, 0.36, 0.08), (0.6, 1.3, 0.42, 0.08)], "slate"), (2.95, 5.2, 0), (0, 0, -5))
    return p.finish()


def lamp():
    """난간 등 (높이 1.5)"""
    p = Piece("lamp")
    slab(p, [(0, 0.24, 0.24, 0.08), (0.18, 0.24, 0.24, 0.08), (0.24, 0.13, 0.13, 0.05), (0.85, 0.1, 0.1, 0.04)], "brass")
    slab(p, [(0.85, 0.17, 0.17, 0.06), (1.2, 0.2, 0.2, 0.07), (1.25, 0.14, 0.14, 0.05)], "tech_glow")
    slab(p, [(1.22, 0.3, 0.3, 0.1), (1.32, 0.18, 0.18, 0.06), (1.5, 0.02, 0.02, 0.006)], "slate")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    export(root, "imugi.glb", [head(), jaw(), body_seg("seg", False), body_seg("seg_mane", True), tail(), orb()])
    export(root, "spire_kit.glb", [spire_seg("spire_a", 0), spire_seg("spire_b", 1), spire_cap(), deck_seg(), pillar(), islet(), plate(), gate(), lamp()])


if __name__ == "__main__":
    main()
