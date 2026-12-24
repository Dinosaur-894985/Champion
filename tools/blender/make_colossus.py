"""거대 보스 '묶인 거상'과 보스전 맵(거상의 제단) 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

- 거상(키 약 8m): 관절마다 따로 된 조각. 원점은 관절, 앞이 +Z, 팔다리는 아래(-Y)로 뻗는다.
  움직임은 게임 코드(scripts/boss/colossus_rig.gd)가 만든다. 뼈대(스켈레톤)는 없다.
- 맵 조각: 부서지는 탑·기둥(토막 셋씩: 부서질 때 토막째 무너진다)·담·수정·돌손, 안 부서지는 사슬 탑과 단, 잔해.
재질 이름은 게임(ArenaKit)이 같은 이름의 경기장 재질로 바꿔 칠한다. 거상 재질은 c_ 로 시작한다.

실행 (pip install bpy):
    python tools/blender/make_colossus.py -- <저장소 루트>
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, ptube, flat, sweep, merge_into, emblem, cloth_panel  # noqa: E402

TAU = math.tau
V = Vector


def oct_(hx, hz, c, cx=0.0, cz=0.0):
    """모서리를 비스듬히 깎은 네모 단면"""
    return Piece.rsq(hx, hz, c, 1, cx, cz)


def slab(p, secs, m):
    """secs: [(y, hx, hz, 모서리 깎기, cx, cz), ...] 아래에서 위로. 깎아 만든 돌덩이"""
    p.loft([(s[0], oct_(s[1], s[2], s[3], s[4] if len(s) > 4 else 0.0, s[5] if len(s) > 5 else 0.0)) for s in secs], m)


def block(p, x0, x1, y0, y1, z0, z1, m, b=0.05):
    """모서리를 깎은 돌 (위아래도 깎임)"""
    hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    b = min(b, hx * 0.45, hz * 0.45, (y1 - y0) * 0.45)
    slab(p, [(y0, hx - b, hz - b, b, cx, cz), (y0 + b, hx, hz, b, cx, cz), (y1 - b, hx, hz, b, cx, cz), (y1, hx - b, hz - b, b, cx, cz)], m)


def put(p, build, at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """따로 그린 것을 돌리고 옮겨 붙인다 (rot: 도, x→y→z 차례)"""
    q = Piece("_tmp")
    build(q)
    r = [math.radians(a) for a in rot]
    M = Matrix.Translation(V(at)) @ Matrix.Rotation(r[1], 4, 'Y') @ Matrix.Rotation(r[0], 4, 'X') @ Matrix.Rotation(r[2], 4, 'Z') @ Matrix.Diagonal((*scale, 1))
    merge_into(p, q, lambda v: M @ v)


def ring(p, r0, r1, z0, t, m, n=24, cx=0.0, cy=0.0):
    """앞(+Z)을 보는 고리"""
    for k in range(n):
        a0, a1 = TAU * k / n, TAU * (k + 1) / n
        flat(p, [(cx + math.cos(a) * r, cy + math.sin(a) * r) for a, r in ((a0, r0), (a0, r1), (a1, r1), (a1, r0))], z0, t, m)


def band(p, y, h, hx, hz, c, m, cx=0.0, cz=0.0):
    slab(p, [(y, hx, hz, c, cx, cz), (y + h * 0.25, hx + 0.04, hz + 0.04, c, cx, cz), (y + h * 0.75, hx + 0.04, hz + 0.04, c, cx, cz), (y + h, hx, hz, c, cx, cz)], m)


def cut_ball(p, at, r):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r, location=(at[0], -at[2], at[1]))
    p.cut(bpy.context.view_layer.objects.active)


# ================================================================ 거상

S1, S2, DK, BZ, GL, CL = "c_stone", "c_stone2", "c_dark", "c_bronze", "c_glow", "c_cloth"


def pelvis():
    p = Piece("pelvis")
    slab(p, [(-0.75, 0.55, 0.5, 0.2), (-0.35, 0.95, 0.68, 0.25), (0.15, 1.0, 0.7, 0.25), (0.4, 0.8, 0.6, 0.2)], DK)
    for s in (-1, 1):
        put(p, lambda q: slab(q, [(-0.8, 0.42, 0.1, 0.06), (-0.6, 0.55, 0.12, 0.06), (0.1, 0.6, 0.13, 0.06), (0.2, 0.5, 0.1, 0.05)], S1), (s * 0.62, 0.1, 0.62), (-8, s * 22, s * 6))
        put(p, lambda q: slab(q, [(-0.8, 0.45, 0.1, 0.06), (0.1, 0.62, 0.13, 0.06), (0.2, 0.5, 0.1, 0.05)], S2), (s * 0.6, 0.1, -0.62), (8, -s * 20, -s * 4))
        put(p, lambda q: slab(q, [(-0.7, 0.4, 0.12, 0.06), (0.1, 0.55, 0.14, 0.06), (0.22, 0.45, 0.1, 0.05)], S1), (s * 1.02, 0.08, 0), (0, 90, s * -10))
    band(p, 0.12, 0.26, 1.06, 0.8, 0.28, BZ)
    put(p, lambda q: (flat(q, [(math.cos(TAU * k / 6 + math.pi / 6) * 0.4, math.sin(TAU * k / 6 + math.pi / 6) * 0.4) for k in range(6)], 0, 0.12, BZ), emblem(q, 0, 0, 0.13, 1.3, GL)), (0, 0.22, 0.8))
    # 앞뒤로 늘어진 찢긴 깃발
    put(p, lambda q: cloth_panel(q, 0.85, 1.7, 0.45, CL, wave=0.05), (0, 0.1, 0.92))
    put(p, lambda q: cloth_panel(q, 1.05, 1.9, 0.3, CL, wave=0.06), (0, 0.1, -0.92))
    return p.finish()


def torso():
    """허리(원점)에서 목(y 2.75)까지. 가슴 한가운데(y 1.7, z 1.0)에 심장이 들어갈 구멍"""
    p = Piece("torso")
    slab(p, [(-0.2, 0.62, 0.48, 0.2), (0.4, 0.78, 0.58, 0.22), (1.0, 1.05, 0.72, 0.25)], DK)
    # 배: 겹친 돌 비늘 세 줄
    for i, (y, w) in enumerate(((0.05, 0.56), (0.38, 0.66), (0.71, 0.78))):
        for s in (-1, 1):
            put(p, lambda q: block(q, 0.03, w, 0, 0.3, -0.12, 0.12, S2 if i % 2 else S1, 0.05), (0, y, 0.6 + i * 0.055), (-6, s * 14, 0), (s, 1, 1))
    # 가슴 덩어리
    slab(p, [(0.92, 1.05, 0.72, 0.3), (1.25, 1.42, 0.95, 0.38), (2.1, 1.62, 1.0, 0.42), (2.5, 1.35, 0.8, 0.36), (2.62, 0.8, 0.55, 0.2)], S1)
    cut_ball(p, (0, 1.72, 1.12), 0.62)
    ring(p, 0.60, 0.76, 0.93, 0.14, BZ, 24, 0, 1.72)
    for k in range(6):   # 심장 둘레 결속 못
        a = TAU * k / 6 + math.pi / 6
        put(p, lambda q: block(q, -0.09, 0.09, -0.16, 0.16, 0, 0.16, BZ, 0.03), (math.cos(a) * 0.72, 1.72 + math.sin(a) * 0.72, 0.98), (0, 0, math.degrees(a) - 90))
    # 가슴판 (양쪽으로 비스듬히)
    for s in (-1, 1):
        put(p, lambda q: flat(q, [(0.62, -0.62), (1.28, -0.45), (1.42, 0.35), (1.0, 0.62), (0.55, 0.62), (0.78, 0.1), (0.8, -0.2)], 0.0, 0.16, S2), (0, 1.72, 0.93), (0, s * 5, 0), (s, 1, 1))
        # 빛나는 결 (심장에서 어깨로)
        put(p, lambda q: flat(q, [(0.82, 0.18), (1.2, 0.42), (1.17, 0.47), (0.8, 0.25)], 0.0, 0.05, GL), (0, 1.72, 1.075), (0, s * 5, 0), (s, 1, 1))
        put(p, lambda q: flat(q, [(0.86, -0.12), (1.26, -0.12), (1.26, -0.06), (0.86, -0.06)], 0.0, 0.05, GL), (0, 1.72, 1.075), (0, s * 5, 0), (s, 1, 1))
        # 옆구리 판
        put(p, lambda q: slab(q, [(0.0, 0.42, 0.1, 0.06), (0.9, 0.62, 0.16, 0.08), (1.05, 0.5, 0.1, 0.05)], S2), (s * 1.28, 0.75, 0), (0, 90, 0), (1, 1, 1))
    # 목깃 (청동)
    band(p, 2.5, 0.2, 0.98, 0.66, 0.28, BZ)
    slab(p, [(2.6, 0.5, 0.42, 0.16), (2.95, 0.42, 0.38, 0.14)], DK)
    # 등: 등뼈 돌 다섯 (딛고 오를 수 있는 턱), 양쪽 등판
    for i in range(5):
        y = 0.35 + i * 0.42
        w = 0.26 + 0.05 * i
        put(p, lambda q: slab(q, [(0, w * 0.6, 0.12, 0.05), (0.12, w, 0.26, 0.08), (0.3, w, 0.22, 0.08), (0.36, w * 0.8, 0.12, 0.05)], S2), (0, y, -0.72 - 0.07 * i))
    for s in (-1, 1):
        put(p, lambda q: flat(q, [(0.35, -0.7), (1.0, -0.5), (1.35, 0.35), (1.1, 0.72), (0.4, 0.72)], 0, 0.14, S2), (0, 1.72, -0.95), (0, 180, 0), (s, 1, 1))
        put(p, lambda q: flat(q, [(0.5, -0.3), (0.56, -0.34), (0.98, 0.3), (0.92, 0.34)], 0, 0.04, GL), (0, 1.72, -1.09), (0, 180, 0), (s, 1, 1))
    return p.finish()


def head():
    """목(원점)에서 정수리까지. 가면 같은 투구, 가로로 길게 빛나는 눈, 부러진 뿔 하나"""
    p = Piece("head")
    slab(p, [(0.05, 0.42, 0.42, 0.16, 0, 0.02), (0.35, 0.58, 0.56, 0.2, 0, 0.05), (0.95, 0.62, 0.62, 0.22, 0, 0.0), (1.25, 0.46, 0.48, 0.18, 0, -0.03), (1.36, 0.2, 0.22, 0.08, 0, -0.03)], S1)
    # 눈: 짙은 홈 + 빛
    block(p, -0.5, 0.5, 0.6, 0.82, 0.5, 0.68, DK, 0.03)
    for s in (-1, 1):
        put(p, lambda q: flat(q, [(0.08, -0.03), (0.42, 0.02), (0.44, 0.09), (0.08, 0.05)], 0, 0.05, GL), (0, 0.69, 0.675), (0, 0, 0), (s, 1, 1))
    # 이마 덮개, 콧날, 턱
    put(p, lambda q: slab(q, [(0, 0.62, 0.2, 0.1), (0.14, 0.68, 0.24, 0.12), (0.3, 0.5, 0.16, 0.08)], S2), (0, 0.8, 0.46), (-8, 0, 0))
    put(p, lambda q: flat(q, [(-0.09, -0.45), (0.09, -0.45), (0.13, 0.4), (0.0, 0.62), (-0.13, 0.4)], 0, 0.14, BZ), (0, 0.82, 0.66), (-4, 0, 0))
    for s in (-1, 1):
        put(p, lambda q: flat(q, [(0.12, -0.35), (0.42, -0.2), (0.5, 0.2), (0.12, 0.2)], 0, 0.13, S2), (0, 0.38, 0.55), (0, s * 10, 0), (s, 1, 1))
        for k in range(3):   # 턱의 숨구멍
            put(p, lambda q: block(q, 0.18, 0.4, 0, 0.045, 0, 0.05, DK, 0.01), (0, 0.18 + k * 0.1, 0.665), (0, s * 10, 0), (s, 1, 1))
        put(p, lambda q: slab(q, [(0, 0.3, 0.09, 0.05), (0.5, 0.36, 0.1, 0.05), (0.62, 0.22, 0.07, 0.04)], S2), (s * 0.63, 0.3, 0.02), (0, 90, 0))
    # 뿔: 왼쪽은 온전하고 오른쪽은 부러졌다
    path = [V((0.55, 0.85, -0.05)), V((0.95, 1.0, -0.12)), V((1.22, 1.32, -0.1)), V((1.25, 1.72, 0.02)), V((1.08, 2.05, 0.2))]
    ptube(p, path, [0.22, 0.2, 0.16, 0.1, 0.02], BZ, seg=8)
    ptube(p, [V((-0.55, 0.85, -0.05)), V((-0.92, 1.0, -0.12)), V((-1.08, 1.16, -0.12))], [0.22, 0.2, 0.175], BZ, seg=8)
    for s in (-1, 1):
        put(p, lambda q: ring(q, 0.12, 0.28, 0, 0.08, S1, 8), (s * 0.66, 0.88, -0.07), (0, s * 72, 0))
    return p.finish()


def pauldron():
    """어깨 덮개 (원점 = 어깨 관절, 바깥 +X). 겹친 돌판 셋"""
    p = Piece("pauldron")
    slab(p, [(-0.5, 0.42, 0.46, 0.2), (0.25, 0.5, 0.52, 0.22), (0.5, 0.35, 0.38, 0.16)], DK)
    for i, (y, x, sc) in enumerate(((-0.62, 0.3, 0.86), (-0.3, 0.2, 0.97), (0.05, 0.04, 1.08))):
        put(p, lambda q: slab(q, [(0, 0.66 * sc, 0.74 * sc, 0.3), (0.16, 0.7 * sc, 0.78 * sc, 0.32), (0.42, 0.52 * sc, 0.6 * sc, 0.26), (0.55, 0.3 * sc, 0.36 * sc, 0.14)], S1 if i % 2 == 0 else S2), (x, y, 0), (0, 0, -16))
    put(p, lambda q: band(q, 0, 0.12, 0.76, 0.84, 0.34, BZ), (0.05, 0.02, 0), (0, 0, -16))
    for k in range(3):
        put(p, lambda q: slab(q, [(0, 0.13, 0.13, 0.05), (0.3, 0.09, 0.09, 0.04), (0.5, 0.012, 0.012, 0.004)], BZ), (0.18, 0.42, -0.36 + k * 0.36), (0, 0, -24))
    return p.finish()


def limb(p, L, w0, w1, d0, d1, m):
    """관절(원점)에서 -Y 로 L 만큼 뻗은 속 기둥"""
    slab(p, [(-L, w1 * 0.8, d1 * 0.8, 0.1), (-L * 0.85, w1, d1, 0.14), (-L * 0.2, w0, d0, 0.14), (0.1, w0 * 0.75, d0 * 0.75, 0.1)], m)


def upperarm():
    p = Piece("upperarm")
    limb(p, 1.9, 0.36, 0.32, 0.38, 0.34, DK)
    put(p, lambda q: slab(q, [(-1.55, 0.36, 0.12, 0.07), (-1.2, 0.44, 0.16, 0.08), (-0.4, 0.46, 0.16, 0.08)], S1), (0, 0, 0.32))
    put(p, lambda q: slab(q, [(-1.55, 0.36, 0.12, 0.07), (-0.4, 0.46, 0.16, 0.08)], S2), (0, 0, -0.34))
    band(p, -1.66, 0.16, 0.42, 0.46, 0.16, BZ)
    ptube(p, [V((-0.46, -1.9, 0)), V((0.46, -1.9, 0))], 0.3, BZ, seg=10)   # 팔꿈치 축
    return p.finish()


def forearm():
    """팔뚝: 손목으로 갈수록 굵다. 손목(y -1.95)에 봉인이 붙는다"""
    p = Piece("forearm")
    slab(p, [(-2.0, 0.46, 0.48, 0.18), (-1.4, 0.58, 0.6, 0.22), (-0.5, 0.46, 0.5, 0.18), (0.12, 0.3, 0.34, 0.12)], S1)
    for z, m, k in ((0.52, S2, 1), (-0.52, S2, -1)):
        put(p, lambda q: slab(q, [(-1.75, 0.34, 0.09, 0.05), (-1.3, 0.48, 0.12, 0.06), (-0.35, 0.34, 0.1, 0.05), (-0.1, 0.18, 0.06, 0.03)], m), (0, 0, z))
    band(p, -0.62, 0.18, 0.5, 0.54, 0.2, BZ)
    band(p, -1.92, 0.24, 0.54, 0.56, 0.2, BZ)
    for s in (-1, 1):   # 바깥쪽 지느러미 돌과 빛나는 결
        put(p, lambda q: flat(q, [(-0.1, -1.6), (0.3, -1.3), (0.5, -0.5), (0.34, 0.12), (-0.1, -0.4)], -0.09, 0.18, S2), (s * 0.42, 0, 0), (0, 0, 0), (s, 1, 1))
        put(p, lambda q: flat(q, [(-0.03, -1.35), (0.03, -1.35), (0.03, -0.75), (-0.03, -0.75)], 0, 0.04, GL), (s * 0.24, 0, 0.635))
    return p.finish()


def fist():
    """주먹 (원점 = 손목, 아래로 1.0)"""
    p = Piece("fist")
    slab(p, [(-0.62, 0.52, 0.42, 0.16), (-0.3, 0.6, 0.5, 0.18), (0.05, 0.42, 0.4, 0.14)], S1)
    for k in range(4):
        x = -0.45 + k * 0.3
        put(p, lambda q: (block(q, -0.14, 0.14, -0.28, 0.2, -0.18, 0.2, S2, 0.05), block(q, -0.13, 0.13, -0.36, 0.0, -0.52, -0.16, S1, 0.05)), (x, -0.68 - (0.05 if k in (1, 2) else 0.0), 0.32), (8, 0, 0))
    put(p, lambda q: block(q, -0.15, 0.15, -0.5, 0.08, -0.16, 0.16, S2, 0.05), (0.0, -0.45, 0.6), (0, 0, 62))
    put(p, lambda q: flat(q, [(math.cos(TAU * k / 6) * 0.3, math.sin(TAU * k / 6) * 0.3) for k in range(6)], 0, 0.1, BZ), (0, -0.22, -0.5), (0, 180, 0))
    return p.finish()


def thigh():
    p = Piece("thigh")
    limb(p, 1.75, 0.46, 0.38, 0.5, 0.42, DK)
    put(p, lambda q: slab(q, [(-1.45, 0.4, 0.13, 0.07), (-1.0, 0.52, 0.18, 0.1), (-0.15, 0.5, 0.16, 0.08)], S1), (0, 0, 0.4))
    put(p, lambda q: slab(q, [(-1.4, 0.38, 0.12, 0.07), (-0.2, 0.5, 0.16, 0.08)], S2), (0, 0, -0.42))
    for s in (-1, 1):
        put(p, lambda q: slab(q, [(-1.35, 0.3, 0.09, 0.05), (-0.3, 0.4, 0.12, 0.06)], S2), (s * 0.44, 0, 0), (0, 90, 0))
    ptube(p, [V((-0.52, -1.75, 0)), V((0.52, -1.75, 0))], 0.34, BZ, seg=10)
    return p.finish()


def shin():
    """정강이: 발목(y -1.6). 발목 봉인은 게임이 붙인다"""
    p = Piece("shin")
    slab(p, [(-1.62, 0.5, 0.52, 0.18), (-1.1, 0.6, 0.62, 0.22), (-0.4, 0.5, 0.54, 0.2), (0.1, 0.34, 0.36, 0.12)], S1)
    put(p, lambda q: slab(q, [(-1.35, 0.3, 0.1, 0.05), (-0.6, 0.42, 0.15, 0.07), (0.15, 0.44, 0.2, 0.1), (0.42, 0.24, 0.1, 0.05)], S2), (0, 0, 0.56))
    put(p, lambda q: emblem(q, 0, 0, 0, 1.2, GL), (0, -0.05, 0.775))
    put(p, lambda q: slab(q, [(-1.3, 0.34, 0.1, 0.05), (-0.2, 0.42, 0.14, 0.07)], S2), (0, 0, -0.56))
    band(p, -1.58, 0.22, 0.56, 0.58, 0.2, BZ)
    return p.finish()


def foot():
    """발 (원점 = 발목, 바닥은 y -0.55)"""
    p = Piece("foot")
    slab(p, [(-0.55, 0.62, 0.92, 0.2, 0, 0.18), (-0.35, 0.62, 0.92, 0.2, 0, 0.18), (-0.05, 0.5, 0.6, 0.18, 0, 0.0), (0.12, 0.38, 0.42, 0.14)], S1)
    for k in range(3):
        put(p, lambda q: slab(q, [(-0.55, 0.19, 0.3, 0.08), (-0.3, 0.19, 0.28, 0.08), (-0.16, 0.13, 0.18, 0.05)], S2), (-0.42 + k * 0.42, 0, 1.08))
    put(p, lambda q: slab(q, [(-0.55, 0.34, 0.24, 0.1), (-0.15, 0.28, 0.18, 0.08)], S2), (0, 0, -0.78))
    band(p, -0.2, 0.14, 0.58, 0.76, 0.2, BZ, 0, 0.06)
    return p.finish()


def seal():
    """결속 봉인 (앞 +Z, 지름 약 1.1): 육각 청동 자물쇠 + 가운데 빛나는 수정"""
    p = Piece("seal")
    hexa = lambda r, o=0.0: [(math.cos(TAU * k / 6 + o) * r, math.sin(TAU * k / 6 + o) * r) for k in range(6)]
    flat(p, hexa(0.5), -0.1, 0.12, BZ)
    for k in range(6):
        a0, a1 = TAU * k / 6, TAU * (k + 1) / 6
        flat(p, [(math.cos(a) * r, math.sin(a) * r) for a, r in ((a0, 0.38), (a0, 0.56), (a1, 0.56), (a1, 0.38))], 0.02, 0.12, BZ)
        put(p, lambda q: block(q, -0.07, 0.07, 0.42, 0.66, -0.06, 0.2, DK, 0.03), (0, 0, 0), (0, 0, 60 * k))
    return p.finish()


def gem(name, r, d, n=6):
    """봉인 속 수정 / 심장"""
    p = Piece(name)
    pts = lambda rr, o=0.0: [(math.cos(TAU * k / n + o) * rr, math.sin(TAU * k / n + o) * rr) for k in range(n)]
    rings = [[V((x, y, z)) for (x, y) in pts(rr)] for rr, z in ((r * 0.5, -d * 0.6), (r, 0.0), (r * 0.72, d * 0.55), (r * 0.3, d * 0.85))]
    sweep(p, rings, GL, smooth=False)
    return p.finish()


# ================================================================ 맵: 부서지는 것

def tower_part(name, h, kind):
    """부서지는 봉인 탑 토막 (발자국 3.2m, 바닥 y=0). 하얀 석회암 + 짙은 옥빛 띠"""
    p = Piece(name)
    H = 1.6
    c = 0.55
    if kind == "base":
        slab(p, [(0, H, H, c), (0.55, H, H, c), (0.7, H - 0.12, H - 0.12, c)], "slate")
        slab(p, [(0.7, H - 0.16, H - 0.16, c), (h, H - 0.16, H - 0.16, c)], "stone")
        for f in range(4):
            put(p, lambda q: (flat(q, [(-0.5, -0.7), (0.5, -0.7), (0.5, 0.5), (0.0, 0.85), (-0.5, 0.5)], -0.02, 0.08, "stone2"), emblem(q, 0, 0, 0.065, 1.7, "tech_glow")), (math.sin(f * math.pi / 2) * (H - 0.16), 1.65, math.cos(f * math.pi / 2) * (H - 0.16)), (0, 90 * f, 0))
    elif kind == "mid":
        slab(p, [(0, H - 0.16, H - 0.16, c), (h, H - 0.16, H - 0.16, c)], "stone")
        band(p, 0.0, 0.3, H - 0.12, H - 0.12, c, "teal")
        for f in range(4):
            for s in (-1, 0, 1):
                put(p, lambda q: block(q, -0.2, 0.2, 0.55, h - 0.35, -0.02, 0.09, "stone2", 0.04), (math.sin(f * math.pi / 2) * (H - 0.16) + math.cos(f * math.pi / 2) * s * 0.56, 0, math.cos(f * math.pi / 2) * (H - 0.16) - math.sin(f * math.pi / 2) * s * 0.56), (0, 90 * f, 0))
    else:
        slab(p, [(0, H - 0.16, H - 0.16, c), (h - 0.9, H - 0.16, H - 0.16, c)], "stone")
        band(p, h - 1.15, 0.22, H - 0.1, H - 0.1, c, "brass")
        slab(p, [(h - 0.9, H - 0.1, H - 0.1, c), (h - 0.55, H, H, c), (h - 0.08, H, H, c), (h, H - 0.08, H - 0.08, c)], "stone2")
    return p.finish()


def pillar_part(name, h, kind):
    """부서지는 둥근 기둥 토막 (지름 1.7)"""
    p = Piece(name)
    n = 16
    c = lambda r: [(math.cos(TAU * k / n) * r, math.sin(TAU * k / n) * r) for k in range(n)]
    if kind == "base":
        slab(p, [(0, 0.95, 0.95, 0.3), (0.35, 0.95, 0.95, 0.3), (0.42, 0.88, 0.88, 0.3)], "slate")
        p.loft([(0.42, c(0.86)), (0.6, c(0.86)), (0.7, c(0.74)), (h, c(0.72))], "stone")
    elif kind == "mid":
        p.loft([(0, c(0.72)), (h, c(0.7))], "stone")
        p.loft([(h * 0.45, c(0.74)), (h * 0.45 + 0.05, c(0.78)), (h * 0.45 + 0.25, c(0.78)), (h * 0.45 + 0.3, c(0.74))], "teal")
    else:
        p.loft([(0, c(0.7)), (h - 0.75, c(0.68))], "stone")
        p.loft([(h - 0.75, c(0.76)), (h - 0.6, c(0.76))], "brass")
        slab(p, [(h - 0.6, 0.66, 0.66, 0.3), (h - 0.35, 0.92, 0.92, 0.25), (h - 0.05, 0.92, 0.92, 0.25), (h, 0.87, 0.87, 0.24)], "stone2")
    return p.finish()


def wall():
    """부서지는 담 (너비 4.4, 높이 3, 두께 0.9)"""
    p = Piece("wall")
    block(p, -2.2, 2.2, 0, 0.5, -0.45, 0.45, "slate", 0.06)
    for r in range(3):
        n = 3 if r % 2 == 0 else 4
        for k in range(n):
            x0, x1 = -2.12 + 4.24 * k / n, -2.12 + 4.24 * (k + 1) / n
            block(p, x0 + 0.01, x1 - 0.01, 0.5 + r * 0.72, 0.5 + (r + 1) * 0.72 - 0.015, -0.38, 0.38, "stone" if (k + r) % 3 else "stone2", 0.05)
    block(p, -2.2, 2.2, 2.66, 3.0, -0.45, 0.45, "stone2", 0.08)
    for s in (0, 180):
        put(p, lambda q: (flat(q, [(math.cos(TAU * k / 6) * 0.72, math.sin(TAU * k / 6) * 0.72) for k in range(6)], 0, 0.07, "teal"), emblem(q, 0, 0, 0.075, 1.9, "brass")), (0, 1.6, 0.37 if s == 0 else -0.37), (0, s, 0))
    return p.finish()


def crystal():
    """부서지는 봉인 수정 무리 (높이 약 2.6). 부서지면 조각이 사방으로 튄다"""
    p = Piece("crystal")
    slab(p, [(0, 1.0, 1.0, 0.4), (0.3, 0.9, 0.9, 0.36), (0.42, 0.7, 0.7, 0.3)], "slate")
    for (x, z, rx, rz, r, h) in ((0, 0, 4, -3, 0.42, 2.3), (0.45, 0.2, 14, -24, 0.26, 1.5), (-0.42, 0.25, 16, 22, 0.24, 1.35), (0.1, -0.5, -24, -4, 0.25, 1.4), (-0.3, -0.3, -14, 20, 0.18, 1.0)):
        put(p, lambda q: sweep(q, [[V((math.cos(TAU * k / 6) * rr, y, math.sin(TAU * k / 6) * rr)) for k in range(6)] for y, rr in ((0, r * 0.8), (h * 0.7, r), (h, r * 0.08))], "crystal", smooth=False), (x, 0.3, z), (rx, 0, rz))
    return p.finish()


def hand():
    """땅에서 솟은 옛 거인의 돌손 (높이 약 4.4). 손바닥 위(y 2.5)에 설 수 있다"""
    p = Piece("hand")
    slab(p, [(0, 0.95, 0.8, 0.3), (0.9, 0.75, 0.62, 0.24), (1.3, 0.8, 0.66, 0.26)], "rock")
    band(p, 0.82, 0.26, 0.8, 0.67, 0.26, "brass")
    slab(p, [(1.3, 0.85, 0.7, 0.26), (1.9, 1.35, 1.1, 0.34), (2.4, 1.45, 1.2, 0.36), (2.5, 1.35, 1.1, 0.34)], "stone2")
    for k in range(4):
        x = -1.0 + k * 0.66
        h = (1.4, 1.75, 1.7, 1.3)[k]
        put(p, lambda q: (block(q, -0.25, 0.25, 0, h * 0.52, -0.25, 0.25, "stone2", 0.07)), (x, 2.3, -1.0), (-14, 0, 0))
        put(p, lambda q: (block(q, -0.23, 0.23, 0, h * 0.55, -0.23, 0.23, "stone", 0.07)), (x, 2.3 + h * 0.5, -1.0 - h * 0.12), (16, 0, 0))
    put(p, lambda q: block(q, -0.26, 0.26, 0, 1.15, -0.26, 0.26, "stone", 0.07), (1.35, 1.95, 0.35), (10, 0, -34))
    return p.finish()


# ================================================================ 맵: 안 부서지는 것

def pylon():
    """사슬 탑 (발자국 2.8, 높이 9): 하늘 사슬(짚라인)을 거는 기둥. 꼭대기는 설 수 있는 단"""
    p = Piece("pylon")
    slab(p, [(0, 1.4, 1.4, 0.4), (0.6, 1.4, 1.4, 0.4), (0.8, 1.22, 1.22, 0.36)], "slate")
    slab(p, [(0.8, 1.2, 1.2, 0.36), (8.2, 1.2, 1.2, 0.36)], "stone")
    for y in (2.6, 5.2, 7.7):
        band(p, y, 0.3, 1.24, 1.24, 0.37, "navy" if y < 7 else "brass")
    slab(p, [(8.0, 1.25, 1.25, 0.36), (8.4, 1.4, 1.4, 0.4), (8.92, 1.4, 1.4, 0.4), (9.0, 1.33, 1.33, 0.38)], "stone2")
    for f in range(4):
        a = f * math.pi / 2
        for y0, y1 in ((3.1, 5.0), (5.7, 7.5)):
            put(p, lambda q: block(q, -0.1, 0.1, y0, y1, -0.02, 0.05, "tech_glow", 0.02), (math.sin(a) * 1.2, 0, math.cos(a) * 1.2), (0, 90 * f, 0))
    return p.finish()


def dais(name, w, h):
    """네모 단 (w x h x w)"""
    p = Piece(name)
    H = w / 2
    block(p, -H, H, 0, 0.35, -H, H, "slate", 0.05)
    slab(p, [(0.35, H - 0.1, H - 0.1, 0.16), (h - 0.32, H - 0.1, H - 0.1, 0.16)], "stone")
    block(p, -H, H, h - 0.32, h, -H, H, "stone2", 0.06)
    if h > 1.8:
        for f in range(4):
            a = f * math.pi / 2
            put(p, lambda q: flat(q, [(-H * 0.55, 0.6), (H * 0.55, 0.6), (H * 0.55, h - 0.6), (-H * 0.55, h - 0.6)], -0.02, 0.07, "teal"), (math.sin(a) * (H - 0.1), 0, math.cos(a) * (H - 0.1)), (0, 90 * f, 0))
    return p.finish()


def edge_post():
    p = Piece("edge_post")
    slab(p, [(0, 0.34, 0.34, 0.1), (0.3, 0.34, 0.34, 0.1), (0.36, 0.24, 0.24, 0.08), (1.5, 0.2, 0.2, 0.07)], "stone")
    band(p, 1.5, 0.12, 0.24, 0.24, 0.08, "brass")
    slab(p, [(1.62, 0.16, 0.16, 0.06), (1.95, 0.2, 0.2, 0.07), (2.2, 0.02, 0.02, 0.006)], "tech_glow")
    return p.finish()


def rock_piece(name, seed, r, mats, flatten=0.8):
    """부서진 돌 조각: 각진 덩어리"""
    rnd = random.Random(seed)
    p = Piece(name)
    n = 7
    rings = []
    off = [rnd.uniform(0.8, 1.15) for _ in range(n)]
    for y, k in ((-0.75, 0.55), (-0.3, 1.0), (0.35, 0.92), (0.75, 0.5)):
        rings.append([V((math.cos(TAU * i / n) * r * k * off[i] * rnd.uniform(0.9, 1.1), y * r * flatten + rnd.uniform(-0.08, 0.08) * r, math.sin(TAU * i / n) * r * k * off[i] * rnd.uniform(0.9, 1.1))) for i in range(n)])
    sweep(p, rings, mats[0], smooth=False)
    if len(mats) > 1:
        put(p, lambda q: block(q, -r * 0.62, r * 0.62, r * flatten * 0.35, r * flatten * 0.62, -r * 0.7, r * 0.7, mats[1], 0.04), (0, 0, 0), (6, 20, -5))
    return p.finish()


def rubble():
    """무너진 자리에 남는 돌무더기 (반지름 약 1.5, 높이 0.8): 딛고 뛸 수 있다"""
    rnd = random.Random(11)
    p = Piece("rubble")
    for k in range(11):
        a = TAU * k / 9 + rnd.uniform(-0.2, 0.2)
        d = 0.0 if k >= 9 else rnd.uniform(0.75, 1.3)
        s = rnd.uniform(0.32, 0.5) if k < 9 else 0.62
        m = ("stone", "stone2", "stone", "slate", "teal")[k % 5]
        y = 0.12 if k < 9 else 0.3
        put(p, lambda q: block(q, -s, s, -s * 0.6, s * 0.6, -s * 0.8, s * 0.8, m, 0.06), (math.cos(a) * d, y, math.sin(a) * d), (rnd.uniform(-22, 22), rnd.uniform(0, 360), rnd.uniform(-22, 22)))
    return p.finish()


def export(root, name, obs):
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    path = os.path.join(root, "assets", "arena", name)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    export(root, "colossus.glb", [pelvis(), torso(), head(), pauldron(), upperarm(), forearm(), fist(), thigh(), shin(), foot(),
                                  seal(), gem("seal_gem", 0.36, 0.42), gem("heart", 0.46, 0.6, 8)])
    export(root, "altar_kit.glb", [
        tower_part("tower_base", 2.6, "base"), tower_part("tower_mid", 2.6, "mid"), tower_part("tower_top", 2.8, "top"),
        pillar_part("pillar_base", 2.2, "base"), pillar_part("pillar_mid", 2.2, "mid"), pillar_part("pillar_top", 1.8, "top"),
        wall(), crystal(), hand(), pylon(), dais("dais_low", 5.0, 1.2), dais("dais_high", 3.6, 2.6), edge_post(), rubble(),
        rock_piece("chunk_a", 1, 0.55, ["stone", "teal"]), rock_piece("chunk_b", 2, 0.5, ["stone2"]), rock_piece("chunk_c", 3, 0.42, ["stone", "stone2"], 1.0),
        rock_piece("shard", 4, 0.22, ["crystal"], 2.2), rock_piece("boulder", 5, 1.0, ["rock", "stone2"], 0.95)])


if __name__ == "__main__":
    main()
