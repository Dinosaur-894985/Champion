"""협곡 훈련장 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

Aicron 시안(참고만, 게임에 넣지 않음)의 느낌: 붉은 사암 협곡의 훈련 마을. 흙벽 집(통나무 서까래 끝·나무 창),
천막 차양, 나무 상자 더미, 물탱크 탑, 밧줄 다리, 사다리, 옥빛 깃발. 넓은 바깥 마을·보급 기지·원거리 사격장의 겉모습.
- 흙벽 집: plaster_band(지붕 둘레 띠), viga(서까래 끝), window_adobe, door_adobe, awning(천막 차양), pole(나무 기둥)
- 나무: crate(상자), barrel(통), plank_wall(널빤지 벽), post(네모 기둥), ladder(사다리 1m)
- 다리: plank_deck(널판 1m), rope_rail(밧줄 난간 1m)
- 탑: tank(물탱크 머리), banner(깃발), dist_sign(거리 표지판)
- 움직이는 장치: balloon_deck(열기구 발판)

좌표·재질 규칙은 make_ruins.py 와 같다. 재질 이름 → 게임 재질 (scripts/arena/canyon_kit.gd):
stone, stone2, wood, wood2, wood_dark, rope, paper, teal, coral, metal, gold, window, glow

실행 (pip install bpy):
    python tools/blender/make_canyon.py -- <저장소 루트>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, ptube, flat, Rng, G  # noqa: E402

TAU = math.tau


def circ(r, n=12, cx=0.0, cz=0.0):
    return [(cx + math.cos(TAU * k / n) * r, cz + math.sin(TAU * k / n) * r) for k in range(n)]


def striped(p, prof, mats, m=12):
    """세로 조각마다 재질이 번갈아 바뀌는 회전체. prof: [(y, r), ...] 아래에서 위로 (점을 같이 써서 매끈하다)"""
    grid = [[p.bm.verts.new(G((math.cos(TAU * k / m) * r, y, -math.sin(TAU * k / m) * r))) for k in range(m)] for (y, r) in prof]
    for i in range(len(prof) - 1):
        for k in range(m):
            k1 = (k + 1) % m
            p.face([grid[i][k], grid[i][k1], grid[i + 1][k1], grid[i + 1][k]], mats[k % len(mats)])


# ================================================================ 흙벽 집

def plaster_band():
    """지붕 둘레 띠 1m (X 를 따라, 벽면 z=0, 윗면 y=0 에서 아래로 0.42): 둥글게 부푼 흙 테 + 밑 그림자 홈"""
    p = Piece("plaster_band")
    p.prism([(0.0, 0.0), (0.0, -0.42), (0.06, -0.42), (0.12, -0.36), (0.14, -0.12), (0.1, -0.02), (0.05, 0.0)], -0.5, 0.5, "stone", smooth=True)
    p.box(-0.5, 0.5, -0.5, -0.42, 0.0, 0.05, "stone2")
    return p.finish()


def viga():
    """서까래 끝 (벽면 z=0 에서 바깥으로 0.55, 가운데 y=0): 껍질 벗긴 통나무 + 잘린 면"""
    p = Piece("viga")
    prof = [(0.0, 0.13), (0.4, 0.125), (0.5, 0.115), (0.55, 0.105)]
    # z 를 따라 가는 관: (x, y) 원을 z 위치에
    path = [Vector((0, 0, z)) for (z, _) in prof]
    ptube(p, path, 0.12, "wood2", seg=8)
    flat(p, [(math.cos(TAU * k / 8) * 0.09, math.sin(TAU * k / 8) * 0.09) for k in range(8)], 0.555, 0.012, "wood")
    return p.finish()


def window_adobe():
    """흙벽 창 (가운데 x=0, 밑 y=0, 너비 1.0, 높이 1.1, 벽면 z=0): 어두운 안 + 나무 틀 + 십자 창살 + 통나무 상인방 + 덧문 한 짝"""
    p = Piece("window_adobe")
    W, H = 0.5, 1.1
    p.box(-W, W, 0.0, H, -0.04, 0.0, "window")
    p.box(-W - 0.08, W + 0.08, -0.08, 0.0, -0.02, 0.1, "wood_dark")
    for s in (-1, 1):
        p.box(s * W - 0.06 if s > 0 else -W - 0.0, s * W + 0.0 if s < 0 else W + 0.06, 0.0, H, -0.02, 0.06, "wood")
    p.box(-0.025, 0.025, 0.0, H, -0.02, 0.03, "wood_dark")
    p.box(-W, W, H * 0.5 - 0.025, H * 0.5 + 0.025, -0.02, 0.03, "wood_dark")
    p.cyl_x(-W - 0.3, W + 0.3, H + 0.1, 0.06, 0.1, "wood2", seg=8)
    # 덧문 (옥빛 칠, 왼쪽으로 열림)
    p.box(-W - 0.56, -W - 0.06, 0.02, H - 0.02, 0.02, 0.06, "teal")
    for k in range(4):
        y = 0.12 + k * 0.27
        p.box(-W - 0.54, -W - 0.08, y, y + 0.05, 0.06, 0.08, "wood_dark")
    return p.finish()


def door_adobe():
    """흙벽 문 (가운데 x=0, 밑 y=0, 너비 1.3, 높이 2.25, 벽면 z=0): 널빤지 문 + 쇠 띠 + 통나무 상인방 + 문턱 돌"""
    p = Piece("door_adobe")
    W, H = 0.65, 2.25
    p.box(-W, W, 0.0, H, -0.06, 0.0, "window")
    n = 6
    for k in range(n):
        x0 = -W + 0.04 + (2 * W - 0.08) * k / n
        x1 = -W + 0.04 + (2 * W - 0.08) * (k + 1) / n - 0.015
        p.box(x0, x1, 0.02, H - 0.04, -0.04, 0.02, "wood" if k % 2 else "wood2")
    for y in (0.45, 1.75):
        p.box(-W + 0.06, W - 0.06, y, y + 0.08, 0.02, 0.04, "metal")
    p.loft([(1.05, circ(0.045, 8, W - 0.22, 0.05)), (1.2, circ(0.045, 8, W - 0.22, 0.05))], "gold")
    for s in (-1, 1):
        p.box(s * W - 0.1 if s > 0 else -W - 0.1, W + 0.1 if s > 0 else -W + 0.1, 0.0, H, -0.02, 0.08, "wood_dark")
    p.cyl_x(-W - 0.4, W + 0.4, H + 0.12, 0.07, 0.12, "wood2", seg=8)
    p.box(-W - 0.15, W + 0.15, -0.02, 0.08, -0.06, 0.32, "stone2", bevel=0.02)
    return p.finish()


def awning():
    """천막 차양 1m 폭 (X 를 따라, 벽면 z=0, 벽 쪽 윗면 y=0 에서 바깥 1.6 으로 기울어 y -0.55): 줄무늬 천 + 물결 끝단 + 앞 들보"""
    p = Piece("awning")
    D, DROP = 1.6, 0.55
    n = 5
    prof = []
    for i in range(n + 1):
        t = i / n
        prof.append((t * D, -DROP * t - 0.08 * math.sin(math.pi * t)))
    top = list(prof)
    bot = [(z, y - 0.03) for (z, y) in reversed(prof)]
    # 줄무늬: 반은 옥빛, 반은 천색
    p.prism(top + bot, -0.5, 0.0, "teal", smooth=True)
    p.prism(top + bot, 0.0, 0.5, "paper", smooth=True)
    # 물결 끝단 (작은 삼각 깃 두 개)
    zl, yl = prof[-1]
    for k, m in ((0, "teal"), (1, "paper")):
        x0 = -0.5 + k * 0.5
        p.prism([(zl - 0.01, yl), (zl + 0.01, yl), (zl + 0.01, yl - 0.2), (zl - 0.01, yl - 0.2)], x0 + 0.06, x0 + 0.44, m)
    # 앞 들보 (끝단 밑)
    p.cyl_x(-0.5, 0.5, yl - 0.04, zl - 0.06, 0.045, "wood2", seg=6)
    # 벽에 붙은 들보
    p.cyl_x(-0.5, 0.5, 0.02, 0.04, 0.05, "wood_dark", seg=6)
    return p.finish()


def pole():
    """나무 기둥 1m (밑 y=0, 위로 늘린다): 둥근 통나무 + 밑 돌 받침"""
    p = Piece("pole")
    p.loft([(0.0, circ(0.09, 8)), (1.0, circ(0.08, 8))], "wood2")
    return p.finish()


# ================================================================ 나무

def crate():
    """나무 상자 1 x 1 x 1 (가운데 x,z = 0, 밑 y=0): 짙은 테 + 널판 면 + X 버팀 + 쇠 모서리"""
    p = Piece("crate")
    h = 0.5
    p.box(-h + 0.03, h - 0.03, 0.03, 0.97, -h + 0.03, h - 0.03, "wood")
    e = 0.075
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(sx * h - e if sx > 0 else -h, h if sx > 0 else -h + e, 0.0, 1.0, sz * h - e if sz > 0 else -h, h if sz > 0 else -h + e, "wood_dark")
    for y0 in (0.0, 1.0 - e):
        p.box(-h, h, y0, y0 + e, -h, -h + e, "wood_dark")
        p.box(-h, h, y0, y0 + e, h - e, h, "wood_dark")
        p.box(-h, -h + e, y0, y0 + e, -h, h, "wood_dark")
        p.box(h - e, h, y0, y0 + e, -h, h, "wood_dark")
    # 네 옆면의 X 버팀 (한 줄씩)
    for f in range(4):
        a = f * math.pi / 2
        c, s = math.cos(a), math.sin(a)
        d = h - 0.01
        ends = [(-0.4, 0.1), (0.4, 0.9)] if f % 2 == 0 else [(-0.4, 0.9), (0.4, 0.1)]
        path = [Vector((x * c + d * s, y, -x * s + d * c)) for (x, y) in ends]
        ptube(p, path, 0.045, "wood_dark", seg=4, flat_y=0.6)
    # 쇠 모서리 (위 네 귀)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(sx * h - 0.1 if sx > 0 else -h - 0.01, h + 0.01 if sx > 0 else -h + 0.1, 0.88, 1.01, sz * h - 0.1 if sz > 0 else -h - 0.01, h + 0.01 if sz > 0 else -h + 0.1, "metal")
    return p.finish()


def barrel():
    """나무 통 (지름 0.8, 높이 1.0, 밑 y=0): 배부른 통 + 쇠 테 두 줄 + 뚜껑"""
    p = Piece("barrel")
    prof = [(0.0, 0.34), (0.15, 0.38), (0.5, 0.41), (0.85, 0.38), (1.0, 0.34)]
    p.loft([(y, circ(r, 12)) for (y, r) in prof], "wood")
    for y in (0.18, 0.82):
        r = 0.39 if y < 0.5 else 0.39
        p.loft([(y - 0.035, circ(r + 0.012, 12)), (y + 0.035, circ(r + 0.012, 12))], "metal")
    p.loft([(0.99, circ(0.33, 12)), (1.01, circ(0.31, 12))], "wood_dark")
    return p.finish()


def plank_wall():
    """널빤지 벽 1 x 1 (가운데 x=0, 밑 y=0, 벽면 z=0, 앞 +Z): 세로 널 다섯 장 (두께·색이 조금씩 다름) + 가로 띠"""
    p = Piece("plank_wall")
    rng = Rng(7)
    for k in range(5):
        x0 = -0.5 + k * 0.2 + 0.006
        x1 = x0 + 0.188
        p.box(x0, x1, 0.0, 1.0, 0.0, rng.f(0.03, 0.05), "wood" if k % 2 == 0 else "wood2")
    p.box(-0.5, 0.5, 0.42, 0.52, 0.0, 0.07, "wood_dark")
    return p.finish()


def post():
    """네모 기둥 1m (밑 y=0, 위로 늘린다, 0.4 x 0.4): 모서리 깎은 각목"""
    p = Piece("post")
    p.rbox(0.2, 0.2, 0.0, 1.0, 0.03, 0.0, "wood_dark", n=2)
    return p.finish()


def ladder():
    """사다리 1m (가운데 x=0, 밑 y=0, 벽면 z=0 에서 앞으로): 두 기둥 + 가로대 3"""
    p = Piece("ladder")
    for s in (-1, 1):
        p.box(s * 0.26 - 0.035, s * 0.26 + 0.035, 0.0, 1.0, 0.04, 0.12, "wood2")
    for k in range(3):
        y = 0.17 + k * 0.33
        p.cyl_x(-0.26, 0.26, y, 0.08, 0.025, "wood_dark", seg=6)
    return p.finish()


# ================================================================ 다리

def plank_deck():
    """다리 널판 1m (X 를 따라, 너비 1: z -0.5~0.5, 윗면 y=0): 가로 널 다섯 장 + 양옆 들보"""
    p = Piece("plank_deck")
    rng = Rng(11)
    for k in range(5):
        x0 = -0.5 + k * 0.2 + 0.012
        dz = rng.f(-0.03, 0.03)
        p.box(x0, x0 + 0.176, -0.06, 0.0, -0.48 + dz, 0.48 + dz, "wood" if k % 2 else "wood2")
    for s in (-1, 1):
        p.box(-0.5, 0.5, -0.16, -0.06, s * 0.45 - 0.05, s * 0.45 + 0.05, "wood_dark")
    return p.finish()


def rope_rail():
    """밧줄 난간 1m (X 를 따라, 바닥 y=0, z=0 줄): 짧은 기둥 + 처진 밧줄 두 줄"""
    p = Piece("rope_rail")
    p.box(-0.5, -0.44, 0.0, 0.95, -0.03, 0.03, "wood_dark")
    for y in (0.5, 0.9):
        path = [Vector((-0.47 + 0.94 * t, y - 0.07 * math.sin(math.pi * t), 0)) for t in (0, 0.25, 0.5, 0.75, 1.0)]
        ptube(p, path, 0.035, "rope", seg=5)
    return p.finish()


# ================================================================ 탑·깃발·표지판

def tank():
    """물탱크 머리 (지름 3, 밑 y=0, 높이 2.6, 평평한 지붕 윗면 y=2.6): 세로 널 통 + 쇠 테 + 낮은 지붕 테"""
    p = Piece("tank")
    R = 1.45
    n = 16
    p.loft([(0.0, circ(R, n)), (2.4, circ(R, n))], "wood")
    for k in range(n):
        a = TAU * (k + 0.5) / n
        x, z = math.cos(a) * (R + 0.005), math.sin(a) * (R + 0.005)
        p.loft([(0.0, circ(0.012, 3, x, z)), (2.4, circ(0.012, 3, x, z))], "wood_dark", cap0=False, cap1=False)
    for y in (0.35, 1.2, 2.05):
        p.loft([(y - 0.05, circ(R + 0.03, n)), (y + 0.05, circ(R + 0.03, n))], "metal")
    p.loft([(2.4, circ(R + 0.06, n)), (2.5, circ(R + 0.06, n)), (2.6, circ(R - 0.02, n))], "teal")
    return p.finish()


def banner():
    """깃발 (밑 y=0, 높이 4.2): 나무 장대 + 창끝 + 가로대 + 옥빛 천(아래 뾰족) + 금빛 육각 문양"""
    p = Piece("banner")
    p.loft([(0.0, circ(0.06, 8)), (4.0, circ(0.05, 8))], "wood2")
    p.loft([(4.0, circ(0.07, 6)), (4.06, circ(0.07, 6)), (4.3, circ(0.005, 6))], "gold")
    p.cyl_x(-0.05, 0.75, 3.8, 0.0, 0.035, "wood_dark", seg=6)
    # 천 (x 0.05~0.7, y 3.78 → 1.6, 아래 가운데 뾰족)
    flat(p, [(0.05, 3.78), (0.05, 1.9), (0.375, 1.55), (0.7, 1.9), (0.7, 3.78)][::-1], -0.012, 0.024, "teal")
    hexo = [(0.375 + math.cos(TAU * k / 6) * 0.17, 3.0 + math.sin(TAU * k / 6) * 0.17) for k in range(6)]
    hexi = [(0.375 + math.cos(TAU * k / 6) * 0.11, 3.0 + math.sin(TAU * k / 6) * 0.11) for k in range(6)]
    for z0 in (0.012, -0.022):
        for k in range(6):
            a0, a1 = hexo[k], hexo[(k + 1) % 6]
            b0, b1 = hexi[k], hexi[(k + 1) % 6]
            flat(p, [a0, a1, b1, b0], z0, 0.01, "gold")
    return p.finish()


def dist_sign():
    """거리 표지판 (밑 y=0): 기둥 둘 + 널빤지 판 (가운데 y 1.7, 너비 1.4, 앞 +Z) — 글씨는 게임에서 붙인다"""
    p = Piece("dist_sign")
    for s in (-1, 1):
        p.box(s * 0.6 - 0.05, s * 0.6 + 0.05, 0.0, 2.1, -0.05, 0.05, "wood_dark")
    p.box(-0.72, 0.72, 1.35, 2.05, 0.05, 0.11, "wood")
    p.box(-0.76, 0.76, 1.97, 2.09, 0.03, 0.13, "teal")
    return p.finish()


# ================================================================ 바위

def rock_block():
    """붉은 사암 덩어리 1 x 1 x 1 (가운데 x,z = 0, 밑 y=0, 윗면 y=1 평평): 층마다 조금씩 들고 난 줄무늬 바위 + 윗면 사암판.
    발자국 상자 (±0.5) 안에 들어간다 (충돌 상자와 겉모습이 어긋나지 않게)"""
    p = Piece("rock_block")
    rng = Rng(23)
    layers = [(0.0, 0.26, "rock"), (0.26, 0.42, "sand"), (0.42, 0.7, "rock"), (0.7, 0.8, "rock2"), (0.8, 0.95, "rock")]
    base = Piece.rsq(0.5, 0.5, 0.16, n=3)
    for (y0, y1, m) in layers:
        inset = rng.f(0.02, 0.1)
        loop0 = [(x * (1 - inset - rng.f(0.0, 0.12)), z * (1 - inset - rng.f(0.0, 0.12))) for (x, z) in base]
        loop1 = [(x * (1 - inset * 0.3 - 0.0), z * (1 - inset * 0.3)) for (x, z) in base]
        loop2 = [(x * (1 - inset - rng.f(0.0, 0.12)), z * (1 - inset - rng.f(0.0, 0.12))) for (x, z) in base]
        p.loft([(y0, loop0), (y0 + (y1 - y0) * 0.45, loop1), (y1, loop2)], m, cap0=(y0 == 0.0))
    p.rbox(0.5, 0.5, 0.95, 0.05, 0.08, 0.02, "stone2", n=3)
    return p.finish()


# ================================================================ 움직이는 장치

def balloon_deck():
    """열기구 발판 (윗면 y=0, 반지름 1.3): 둥근 널판 바닥 + 쇠 테 + 밧줄 넷 + 머리 위 (y 4.6) 줄무늬 풍선 + 밑 모래주머니"""
    p = Piece("balloon_deck")
    R = 1.3
    n = 14
    p.loft([(-0.25, circ(R - 0.05, n)), (-0.02, circ(R, n)), (0.0, circ(R - 0.02, n))], "wood")
    for k in range(-2, 3):
        p.box(k * 0.5 - 0.02, k * 0.5 + 0.02, 0.0, 0.012, -math.sqrt(max(R * R - (k * 0.5) ** 2, 0.01)) + 0.06, math.sqrt(max(R * R - (k * 0.5) ** 2, 0.01)) - 0.06, "wood_dark")
    p.loft([(-0.08, circ(R + 0.04, n)), (0.02, circ(R + 0.04, n))], "metal")
    # 밧줄 넷 (바깥 테에서 풍선 밑 고리로)
    for k in range(4):
        a = TAU * k / 4 + math.pi / 4
        x0, z0 = math.cos(a) * (R - 0.05), math.sin(a) * (R - 0.05)
        x1, z1 = math.cos(a) * 0.7, math.sin(a) * 0.7
        ptube(p, [Vector((x0, 0.0, z0)), Vector((x1, 3.2, z1))], 0.025, "rope", seg=4)
    p.loft([(3.15, circ(0.72, 10)), (3.3, circ(0.72, 10))], "wood_dark")
    # 풍선 (줄무늬: 옥빛·천색 번갈아, 세로 조각)
    prof = [(3.3, 0.5), (3.6, 1.1), (4.1, 1.6), (4.7, 1.85), (5.3, 1.8), (5.8, 1.5), (6.2, 0.9), (6.38, 0.3), (6.42, 0.01)]
    striped(p, prof, ["teal", "paper"], 12)
    # 띠 (금빛) — 풍선 가장 넓은 곳
    p.loft([(4.95, circ(1.86, 12)), (5.05, circ(1.86, 12))], "gold")
    # 밑 모래주머니 넷
    for k in range(4):
        a = TAU * k / 4
        cx, cz = math.cos(a) * (R + 0.05), math.sin(a) * (R + 0.05)
        p.loft([(-0.55, circ(0.1, 6, cx, cz)), (-0.45, circ(0.14, 6, cx, cz)), (-0.3, circ(0.12, 6, cx, cz)), (-0.24, circ(0.05, 6, cx, cz))], "paper")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [plaster_band(), viga(), window_adobe(), door_adobe(), awning(), pole(), crate(), barrel(), plank_wall(), post(),
           ladder(), plank_deck(), rope_rail(), tank(), banner(), dist_sign(), rock_block(), balloon_deck()]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp") or o.name.startswith("cutter"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
        print("piece", ob.name, len(ob.data.polygons))
    path = os.path.join(out_dir, "canyon_kit.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":
    main()
