"""B 미래 항구 조각 만들기 (블렌더, 화면 없이). 바깥 자료 없이 이 게임만의 오리지널 모양.

Aicron 시안(참고만, 게임에 넣지 않음)의 느낌: 하얀 둥근 짐 캡슐 + 주황 띠, 어두운 금속 테, 옥빛 빛줄,
유리 벽, 작은 등대, 육각 표지판, 계류 말뚝, 주황 나무 상자. 장식이 아니라 밟고 뛰는 구조물의 겉모습을 바꾼다.
- 짐 캡슐 탑(pod): 탑 기둥을 캡슐을 엇갈려 쌓은 모양으로 (아래 받침 pod_base, 꼭대기 착지판 pod_cap)
- 부두 사무소(hb_*): 처마 띠(주황 띠+빛줄), 아래 굽, 둥근 모서리 기둥, 창, 미닫이 문 (1m 조각을 늘어놓는다)
- 짐 썰매(sled_3x6): 낮은 단상, 짐 상자(crate), 유리 벽(glass_panel·glass_post), 작은 등대(beacon), 육각 화분
- 움직이는 장치: 항구 기중기(crane_mast·crane_jib·crane_cargo), 짐 컨베이어(belt_frame), 계류 말뚝, 표지판

좌표·재질 규칙은 make_ruins.py 와 같다 (게임 좌표로 그림, 재질 이름 → 게임 재질, UV 없음).
재질: white, white2, metal(짙은 금속·고무), coral(주황), tech_glow(옥빛 빛), glass(짙은 유리), glass_light(밝은 유리)
(재질 가짓수가 곧 그리는 횟수라 고무는 짙은 금속과 같이 칠한다)
게임 쪽: scripts/arena/harbor_kit.gd

실행 (pip install bpy):
    python tools/blender/make_harbor.py -- <저장소 루트>
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_ruins import Piece, ptube, flat, sweep, merge_into, emblem, Rng  # noqa: E402

TAU = math.tau
W = 2.4
HW = W / 2


def hexpts(r, cx=0.0, cz=0.0, rot=0.0):
    return [(cx + math.cos(TAU * k / 6 + rot) * r, cz + math.sin(TAU * k / 6 + rot) * r) for k in range(6)]


def circ(r, n=16, cx=0.0, cz=0.0):
    return [(cx + math.cos(TAU * k / n) * r, cz + math.sin(TAU * k / n) * r) for k in range(n)]


def hex_ring(p, ri, ro, y0, y1, m, rot=0.0, cx=0.0, cz=0.0):
    """누운 육각 고리 (바닥 무늬·착지판)"""
    for k in range(6):
        a0 = TAU * k / 6 + rot
        a1 = TAU * (k + 1) / 6 + rot
        pts = [(cx + math.cos(a0) * ri, cz + math.sin(a0) * ri), (cx + math.cos(a1) * ri, cz + math.sin(a1) * ri),
               (cx + math.cos(a1) * ro, cz + math.sin(a1) * ro), (cx + math.cos(a0) * ro, cz + math.sin(a0) * ro)]
        p.loft([(y0, pts), (y1, pts)], m)


def side(p, build, T):
    """임시 조각에 그린 것을 T 로 옮겨 붙인다 (앞면 +Z 로 그린 판을 옆면에 붙일 때)"""
    q = Piece("_tmp")
    build(q)
    merge_into(p, q, T)


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return lambda v: Vector((v.x * c + v.z * s, v.y, -v.x * s + v.z * c))


def door_face(q, hw, y0, y1, z):
    """캡슐 끝면 문: 짙은 금속 테 + 고무 판 + 네 귀 옥빛 + 가운데 잠금 막대 (앞면 z)"""
    flat(q, Piece.rsq(hw, (y1 - y0) / 2, 0.16, 3, 0.0, (y0 + y1) / 2), z, 0.03, "metal")
    flat(q, Piece.rsq(hw - 0.09, (y1 - y0) / 2 - 0.09, 0.1, 3, 0.0, (y0 + y1) / 2), z + 0.03, 0.02, "metal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx = sx * (hw - 0.17)
            cy = (y0 + y1) / 2 + sy * ((y1 - y0) / 2 - 0.17)
            flat(q, [(cx - 0.05, cy - 0.012), (cx + 0.05, cy - 0.012), (cx + 0.05, cy + 0.012), (cx - 0.05, cy + 0.012)], z + 0.05, 0.012, "tech_glow")
            flat(q, [(cx - 0.012, cy - 0.05), (cx + 0.012, cy - 0.05), (cx + 0.012, cy + 0.05), (cx - 0.012, cy + 0.05)], z + 0.05, 0.012, "tech_glow")
    for sx in (-0.14, 0.14):
        flat(q, [(sx - 0.025, y0 + 0.2), (sx + 0.025, y0 + 0.2), (sx + 0.025, y1 - 0.2), (sx - 0.025, y1 - 0.2)], z + 0.05, 0.03, "metal")
    flat(q, [(-0.2, (y0 + y1) / 2 - 0.04), (0.2, (y0 + y1) / 2 - 0.04), (0.2, (y0 + y1) / 2 + 0.04), (-0.2, (y0 + y1) / 2 + 0.04)], z + 0.08, 0.02, "white2")


# ================================================================ 짐 캡슐 탑

def pod():
    """짐 캡슐 하나 (발자국 2.4, 높이 2.0, 게임이 늘린다). 둥근 하얀 몸 + 골판 + 주황 띠 둘 + 끝면(±Z) 짙은 문 + 귀 고무"""
    p = Piece("pod")
    hx = HW - 0.04
    p.rbox(hx - 0.06, hx - 0.06, 0.0, 0.12, 0.3, 0.0, "metal", n=4)
    p.rbox(hx, hx, 0.1, 1.8, 0.42, 0.3, "white", steps=3, n=4)
    # 주황 띠 둘 (몸을 감는다, 끝면 가까이)
    for zc in (-0.6, 0.6):
        p.box(-hx - 0.012, hx + 0.012, 0.32, 1.68, zc - 0.19, zc + 0.19, "coral", bevel=0.04)
    # 옆면(±X) 골판: 가는 세로 홈 띠 (띠 사이에만)
    for sx in (-1, 1):
        for k in range(4):
            z = -0.27 + k * 0.18
            p.box(sx * hx - 0.015, sx * hx + 0.015, 0.42, 1.58, z - 0.03, z + 0.03, "white2")
    # 끝면 문 (앞뒤)
    for sz in (-1, 1):
        side(p, lambda q: door_face(q, 0.8, 0.28, 1.72, hx - 0.02), rot_y(0 if sz > 0 else math.pi))
    # 귀 고무 (여덟 모서리)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for y0 in (0.1, 1.66):
                p.rbox(0.13, 0.13, y0, 0.24, 0.05, 0.04, "metal", steps=1, n=1, cx=sx * (hx - 0.1), cz=sz * (hx - 0.1))
    return p.finish()


def pod_base():
    """탑 받침 (높이 0.5): 짙은 금속 단 + 옥빛 띠 + 볼트"""
    p = Piece("pod_base")
    p.rbox(HW + 0.14, HW + 0.14, 0.0, 0.42, 0.4, 0.05, "metal", steps=2, n=4)
    p.rbox(HW + 0.15, HW + 0.15, 0.3, 0.05, 0.41, 0.0, "tech_glow", n=4)
    p.rbox(HW + 0.08, HW + 0.08, 0.42, 0.08, 0.36, 0.03, "metal", steps=1, n=4)
    for f in range(4):
        T = rot_y(f * math.pi / 2)
        for k in (-0.8, 0.0, 0.8):
            c = T(Vector((k, 0.16, HW + 0.14)))
            p.rbox(0.035, 0.035, 0.12, 0.08, 0.0, 0.0, "white2", n=1, cx=c.x, cz=c.z)
    return p.finish()


def pod_cap():
    """탑 꼭대기 착지판 (윗면 y=0, 발자국 2.4): 짙은 테 + 하얀 판 + 옥빛 육각 고리 + 주황 귀 표시"""
    p = Piece("pod_cap")
    p.rbox(HW + 0.1, HW + 0.1, -0.32, 0.3, 0.42, 0.05, "metal", steps=2, n=4)
    p.rbox(HW - 0.08, HW - 0.08, -0.04, 0.045, 0.3, 0.0, "white2", n=4)
    p.rbox(HW + 0.11, HW + 0.11, -0.24, 0.04, 0.43, 0.0, "tech_glow", n=4)
    hex_ring(p, 0.58, 0.7, -0.01, 0.012, "tech_glow", rot=math.pi / 6)
    hex_ring(p, 0.2, 0.3, -0.01, 0.01, "coral", rot=math.pi / 6)
    for f in range(4):
        a = f * math.pi / 2 + math.pi / 4
        c = Vector((math.cos(a), 0, math.sin(a))) * (HW - 0.32)
        t = Vector((-math.sin(a), 0, math.cos(a)))
        d = Vector((math.cos(a), 0, math.sin(a)))
        pts = [c - t * 0.16, c + d * 0.16, c + t * 0.16, c + t * 0.16 - d * 0.07, c + d * 0.08, c - t * 0.16 - d * 0.07]
        p.loft([(-0.01, [(v.x, v.z) for v in pts]), (0.012, [(v.x, v.z) for v in pts])], "coral")
    return p.finish()


# ================================================================ 부두 사무소 (건물 둘레 1m 조각, 벽면 z=0, 바깥 +Z)

def hb_cornice():
    """처마 띠 (위 y=0, 0.6 높이): 둥근 하얀 난간 턱 + 주황 띠 + 옥빛 줄"""
    p = Piece("hb_cornice")
    prof = [(-0.05, -0.6), (0.05, -0.6), (0.09, -0.55), (0.09, -0.2), (0.13, -0.16), (0.14, -0.08), (0.12, 0.0), (-0.05, 0.0)]
    p.prism(prof, -0.5, 0.5, "white", smooth=True)
    p.prism([(0.088, -0.47), (0.104, -0.47), (0.104, -0.27), (0.088, -0.27)], -0.5, 0.5, "coral")
    p.prism([(0.132, -0.135), (0.15, -0.135), (0.15, -0.105), (0.132, -0.105)], -0.5, 0.5, "tech_glow")
    return p.finish()


def hb_base():
    """아래 굽 (0~0.5): 짙은 금속 판 + 옥빛 줄"""
    p = Piece("hb_base")
    p.prism([(-0.05, 0.0), (0.1, 0.0), (0.1, 0.4), (0.06, 0.48), (-0.05, 0.48)], -0.5, 0.5, "metal", smooth=True)
    p.prism([(0.098, 0.3), (0.112, 0.3), (0.112, 0.34), (0.098, 0.34)], -0.5, 0.5, "tech_glow")
    return p.finish()


def hb_corner():
    """둥근 모서리 기둥 1m (모서리가 원점, 바깥 대각 +X+Z): 하얀 둥근 기둥 + 바깥 옥빛 세로 줄"""
    p = Piece("hb_corner")
    p.loft([(0.0, circ(0.17, 16)), (1.0, circ(0.17, 16))], "white2", cap0=False, cap1=False)
    c = Vector((0.12, 0, 0.12))
    p.rbox(0.028, 0.028, 0.0, 1.0, 0.02, 0.0, "tech_glow", n=1, cx=c.x + 0.012, cz=c.z + 0.012)
    return p.finish()


def hb_window():
    """창 (가운데 x=0, 아래 y=0, 너비 2.0, 높이 1.0): 하얀 둥근 창틀 + 짙은 유리 + 세로 창살 둘 + 창턱"""
    p = Piece("hb_window")
    flat(p, Piece.rsq(1.0, 0.5, 0.16, 3, 0.0, 0.5), 0.0, 0.05, "white2")
    flat(p, Piece.rsq(0.92, 0.42, 0.11, 3, 0.0, 0.5), 0.05, 0.005, "glass")
    for x in (-0.31, 0.31):
        flat(p, [(x - 0.025, 0.08), (x + 0.025, 0.08), (x + 0.025, 0.92), (x - 0.025, 0.92)], 0.05, 0.03, "white2")
    # 유리에 비친 빛 (비스듬한 밝은 줄)
    for x0 in (-0.75, 0.05):
        flat(p, [(x0, 0.15), (x0 + 0.1, 0.15), (x0 + 0.34, 0.85), (x0 + 0.24, 0.85)], 0.056, 0.003, "glass_light")
    p.box(-1.06, 1.06, -0.07, 0.0, 0.0, 0.12, "metal", bevel=0.02)
    p.box(-0.9, 0.9, -0.1, -0.08, 0.0, 0.124, "tech_glow")
    return p.finish()


def hb_door():
    """미닫이 문 (가운데 x=0, 아래 y=0, 너비 1.6, 높이 2.2) + 위에 육각 표지"""
    p = Piece("hb_door")
    flat(p, [(-0.8, 0.0), (0.8, 0.0)] + [(0.8 - 0.25 + math.cos(a) * 0.25, 1.95 + math.sin(a) * 0.25) for a in [i * math.pi / 2 / 4 for i in range(5)]]
         + [(-0.8 + 0.25 - math.sin(a) * 0.25, 1.95 + math.cos(a) * 0.25) for a in [i * math.pi / 2 / 4 for i in range(5)]], 0.0, 0.06, "white2")
    flat(p, [(-0.66, 0.0), (0.66, 0.0), (0.66, 1.9), (-0.66, 1.9)], 0.06, 0.01, "glass")
    flat(p, [(-0.015, 0.0), (0.015, 0.0), (0.015, 1.9), (-0.015, 1.9)], 0.07, 0.01, "tech_glow")
    for sx in (-1, 1):
        flat(p, [(sx * 0.1 - 0.02, 0.85), (sx * 0.1 + 0.02, 0.85), (sx * 0.1 + 0.02, 1.15), (sx * 0.1 - 0.02, 1.15)], 0.07, 0.03, "metal")
    flat(p, [(-0.66, 0.0), (0.66, 0.0), (0.66, 0.06), (-0.66, 0.06)], 0.06, 0.03, "metal")
    # 위 육각 표지 (주황 판 + 우리 문장)
    hx = [(math.cos(TAU * k / 6 + math.pi / 6) * 0.34, 2.55 + math.sin(TAU * k / 6 + math.pi / 6) * 0.34) for k in range(6)]
    hi = [(math.cos(TAU * k / 6 + math.pi / 6) * 0.28, 2.55 + math.sin(TAU * k / 6 + math.pi / 6) * 0.28) for k in range(6)]
    flat(p, hx, 0.0, 0.05, "metal")
    flat(p, hi, 0.05, 0.015, "coral")
    emblem(p, 0.0, 2.55, 0.065, 0.62, "white")
    return p.finish()


# ================================================================ 낮은 단상·상자·벽·등대·화분

def sled_3x6():
    """짐 썰매 단상 (x 3, z 6, 높이 1.2, 아래 y=0): 둥근 하얀 몸 + 주황 옆 띠 + 검은 귀 고무 + 앞뒤 짙은 그릴 + 윗면 판"""
    p = Piece("sled_3x6")
    hx, hz = 1.47, 2.97
    p.rbox(hx - 0.08, hz - 0.08, 0.0, 0.2, 0.4, 0.0, "metal", n=4)
    p.rbox(hx, hz, 0.15, 1.05, 0.45, 0.16, "white", steps=2, n=4)
    p.box(-hx - 0.012, hx + 0.012, 0.42, 0.62, -hz + 0.6, hz - 0.6, "coral", bevel=0.03)
    p.rbox(hx - 0.22, hz - 0.22, 1.16, 0.045, 0.3, 0.0, "white2", n=4)
    for sz in (-1, 1):
        for k in range(5):
            x = -0.8 + k * 0.4
            p.box(x - 0.11, x + 0.11, 0.38, 0.92, sz * hz - 0.03, sz * hz + 0.03, "metal", bevel=0.02)
        p.box(-0.95, 0.95, 0.32, 0.36, sz * hz - 0.02, sz * hz + 0.04, "tech_glow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.2, 0.2, 0.1, 1.0, 0.1, 0.06, "metal", steps=1, n=1, cx=sx * (hx - 0.14), cz=sz * (hz - 0.14))
    # 윗면 미끄럼 막이 육각 무늬 (가운데 줄)
    for k in range(3):
        hex_ring(p, 0.2, 0.26, 1.2, 1.215, "metal", cx=0.0, cz=-1.6 + k * 1.6, rot=math.pi / 6)
    return p.finish()


def crate():
    """짐 상자 (1 x 1 x 1, 아래 y=0, 게임이 늘린다): 주황 판 + 짙은 모서리 테 + 옆면 X 버팀 + 앞뒤 손잡이"""
    p = Piece("crate")
    h = 0.5
    p.rbox(h - 0.02, h - 0.02, 0.0, 1.0, 0.02, 0.02, "coral", steps=1, n=1)
    t = 0.07
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box(sx * h - t, sx * h + 0.01 * sx + (0 if sx > 0 else t), 0.0, 1.0, sz * h - t, sz * h + (t if sz < 0 else 0.01), "metal")
    for y0 in (0.0, 1.0 - t):
        for sz in (-1, 1):
            p.box(-h, h, y0, y0 + t, sz * h - (t if sz > 0 else 0) - 0.005, sz * h + (t if sz < 0 else 0) + 0.005, "metal")
        for sx in (-1, 1):
            p.box(sx * h - (t if sx > 0 else 0) - 0.005, sx * h + (t if sx < 0 else 0) + 0.005, y0, y0 + t, -h, h, "metal")
    # 옆면(±X) X 버팀 (주황 짙은 판자)
    for sx in (-1, 1):
        for d in (1, -1):
            def brace(q, d=d):
                L = math.hypot(0.8, 0.8)
                w = 0.06
                ax = Vector((0.8, 0.8 * d, 0)).normalized()
                nx = Vector((-ax.y, ax.x, 0)) * w
                c = Vector((0, 0.5, 0))
                pts = [c - ax * L / 2 - nx, c + ax * L / 2 - nx, c + ax * L / 2 + nx, c - ax * L / 2 + nx]
                flat(q, [(v.x, v.y) for v in pts], h - 0.005, 0.02, "metal")
            side(p, brace, rot_y(math.pi / 2 if sx > 0 else -math.pi / 2))
    # 앞뒤(±Z) 손잡이 + 흰 글자 띠
    for sz in (-1, 1):
        def front(q):
            flat(q, [(-0.18, 0.62), (0.18, 0.62), (0.18, 0.68), (-0.18, 0.68)], h, 0.04, "metal")
            for x in (-0.18, 0.15):
                flat(q, [(x, 0.56), (x + 0.03, 0.56), (x + 0.03, 0.68), (x, 0.68)], h, 0.04, "metal")
            flat(q, [(-0.3, 0.2), (0.0, 0.2), (0.0, 0.26), (-0.3, 0.26)], h, 0.006, "white")
            flat(q, [(0.08, 0.2), (0.3, 0.2), (0.3, 0.26), (0.08, 0.26)], h, 0.006, "white")
        side(p, front, rot_y(0 if sz > 0 else math.pi))
    return p.finish()


def glass_panel():
    """벽 달리기 유리벽 1.5m (x -0.75~0.75, 두께 z ±0.3, 높이 4): 하얀 받침 레일, 밝은 유리, 위 하얀 레일 + 옥빛 줄, 왼쪽 기둥"""
    p = Piece("glass_panel")
    p.box(-0.75, 0.75, 0.0, 0.34, -0.3, 0.3, "white", bevel=0.05)
    p.box(-0.75, 0.75, 0.3, 0.33, -0.31, 0.31, "tech_glow")
    p.box(-0.68, 0.68, 0.34, 3.72, -0.2, 0.2, "glass_light")
    # 유리에 비친 빛 줄 (양면)
    for sz in (-1, 1):
        for x0, w in ((-0.5, 0.12), (-0.2, 0.05), (0.3, 0.09)):
            def shine(q, x0=x0, w=w):
                flat(q, [(x0, 0.6), (x0 + w, 0.6), (x0 + w + 0.4, 3.4), (x0 + 0.4, 3.4)], 0.2, 0.004, "white2")
            side(p, shine, rot_y(0 if sz > 0 else math.pi))
    p.box(-0.75, 0.75, 3.72, 4.0, -0.3, 0.3, "white", bevel=0.06)
    for sz in (-1, 1):
        p.box(-0.75, 0.75, 3.8, 3.84, sz * 0.3 - 0.01, sz * 0.3 + 0.01, "tech_glow")
    p.rbox(0.1, 0.32, 0.0, 4.02, 0.06, 0.04, "metal", steps=1, n=2, cx=-0.75)
    return p.finish()


def glass_post():
    """유리벽 끝 기둥 (x=0, 높이 4)"""
    p = Piece("glass_post")
    p.rbox(0.1, 0.32, 0.0, 4.02, 0.06, 0.04, "metal", steps=1, n=2)
    p.rbox(0.11, 0.2, 3.3, 0.04, 0.03, 0.0, "tech_glow", n=2)
    return p.finish()


def beacon():
    """작은 등대 (부서지는 기둥, 발자국 1.6, 높이 4.6, 밑동 원점): 짙은 받침, 하얀·주황 줄무늬 몸(위로 좁아짐),
    난간 고리, 유리 등집 + 옥빛 불, 평평한 지붕 (위에 올라설 수 있다)"""
    p = Piece("beacon")
    o = lambda r: Piece.rsq(r, r, r * 0.42, 1)
    p.loft([(0.0, o(0.84)), (0.34, o(0.84)), (0.42, o(0.76))], "metal")
    bands = [(0.42, 1.1, "white"), (1.1, 1.62, "coral"), (1.62, 2.3, "white"), (2.3, 2.82, "coral"), (2.82, 3.3, "white")]
    r_at = lambda y: 0.72 - (y - 0.42) * 0.055
    for y0, y1, m in bands:
        p.loft([(y0, o(r_at(y0))), (y1, o(r_at(y1)))], m, cap0=False, cap1=False)
    # 작은 창 + 문
    flat_door = lambda q: (flat(q, Piece.rsq(0.2, 0.32, 0.12, 2, 0.0, 0.78), r_at(0.78) - 0.01, 0.03, "metal"),
                           flat(q, Piece.rsq(0.14, 0.26, 0.09, 2, 0.0, 0.78), r_at(0.78) + 0.02, 0.01, "glass"))
    side(p, flat_door, lambda v: v)
    for y in (1.95,):
        side(p, lambda q, y=y: flat(q, Piece.rsq(0.08, 0.16, 0.07, 2, 0.0, y), r_at(y) - 0.01, 0.03, "tech_glow"), rot_y(math.pi))
    # 난간 고리
    p.loft([(3.3, o(0.72)), (3.42, o(0.72))], "metal")
    p.loft([(3.36, o(0.74)), (3.4, o(0.74))], "tech_glow", cap0=False, cap1=False)
    # 등집: 짙은 기둥 넷 + 유리 + 옥빛 불
    p.loft([(3.42, o(0.42)), (4.2, o(0.42))], "glass_light")
    p.loft([(3.55, o(0.24)), (4.08, o(0.24))], "tech_glow")
    for k in range(4):
        a = TAU * k / 4 + math.pi / 4
        p.rbox(0.05, 0.05, 3.42, 0.8, 0.03, 0.0, "metal", n=1, cx=math.cos(a) * 0.44, cz=math.sin(a) * 0.44)
    p.loft([(4.2, o(0.6)), (4.32, o(0.64)), (4.6, o(0.6))], "metal")
    p.loft([(4.36, o(0.645)), (4.4, o(0.645))], "coral", cap0=False, cap1=False)
    return p.finish()


def hex_planter():
    """육각 화분 (반지름 0.96, 높이 0.7, 게임이 늘린다): 하얀 몸 + 주황 테 + 옥빛 띠, 위는 흙"""
    p = Piece("hex_planter")
    p.loft([(0.0, hexpts(0.88)), (0.08, hexpts(0.92)), (0.6, hexpts(0.96))], "white")
    p.loft([(0.6, hexpts(0.98)), (0.7, hexpts(0.98))], "coral")
    p.loft([(0.18, hexpts(0.935)), (0.22, hexpts(0.94))], "tech_glow", cap0=False, cap1=False)
    p.loft([(0.6, hexpts(0.86)), (0.66, hexpts(0.86))], "metal")
    return p.finish()


# ================================================================ 발치 소품·테두리

def bollard():
    """계류 말뚝 (높이 0.7): 짙은 몸 + 옥빛 고리 둘 + 양옆 줄 거는 귀"""
    p = Piece("bollard")
    p.loft([(0.0, circ(0.3)), (0.06, circ(0.3)), (0.08, circ(0.22))], "metal")
    p.loft([(0.08, circ(0.18)), (0.52, circ(0.18)), (0.58, circ(0.22)), (0.7, circ(0.22))], "metal")
    p.loft([(0.06, circ(0.305)), (0.075, circ(0.305))], "tech_glow", cap0=False, cap1=False)
    p.loft([(0.6, circ(0.225)), (0.63, circ(0.225))], "tech_glow", cap0=False, cap1=False)
    for sx in (-1, 1):
        ptube(p, [Vector((sx * 0.14, 0.38, 0)), Vector((sx * 0.3, 0.38, 0)), Vector((sx * 0.32, 0.44, 0))], 0.045, "white2", seg=8)
    return p.finish()


def cargo_small():
    """작은 짐 캡슐 (발치 소품, 0.9 x 0.62 x 0.6): 둥근 하얀 몸 + 주황 띠 + 끝 짙은 판"""
    p = Piece("cargo_small")
    p.rbox(0.45, 0.3, 0.0, 0.62, 0.14, 0.12, "white", steps=2, n=3)
    p.box(-0.18, -0.06, 0.04, 0.58, -0.305, 0.305, "coral", bevel=0.02)
    for sx in (-1, 1):
        def endp(q):
            flat(q, Piece.rsq(0.2, 0.2, 0.06, 2, 0.0, 0.31), 0.45, 0.012, "metal")
            flat(q, [(-0.08, 0.3), (0.08, 0.3), (0.08, 0.32), (-0.08, 0.32)], 0.462, 0.006, "tech_glow")
        side(p, endp, rot_y(math.pi / 2 if sx > 0 else -math.pi / 2))
    return p.finish()


def sign_hex():
    """육각 표지판 (높이 2.7, 앞 +Z): 짙은 두 기둥 + 하얀 육각 판 + 옥빛 테 + 주황 문장"""
    p = Piece("sign_hex")
    for sx in (-1, 1):
        p.rbox(0.045, 0.045, 0.0, 2.0, 0.02, 0.0, "metal", n=1, cx=sx * 0.12)
    p.rbox(0.22, 0.12, 0.0, 0.08, 0.04, 0.02, "metal", steps=1, n=2)
    for y in (0.6, 1.3):
        p.box(-0.14, 0.14, y, y + 0.05, -0.03, 0.03, "metal")
    hy = 2.28
    ho = [(math.cos(TAU * k / 6 + math.pi / 6) * 0.42, hy + math.sin(TAU * k / 6 + math.pi / 6) * 0.42) for k in range(6)]
    hm = [(math.cos(TAU * k / 6 + math.pi / 6) * 0.37, hy + math.sin(TAU * k / 6 + math.pi / 6) * 0.37) for k in range(6)]
    hi = [(math.cos(TAU * k / 6 + math.pi / 6) * 0.32, hy + math.sin(TAU * k / 6 + math.pi / 6) * 0.32) for k in range(6)]
    flat(p, ho, -0.05, 0.1, "metal")
    for sz in (1, -1):
        side(p, lambda q: (flat(q, hm, 0.05, 0.008, "tech_glow"), flat(q, hi, 0.058, 0.01, "white"),
                           emblem(q, 0.0, hy, 0.068, 0.9, "coral")), rot_y(0 if sz > 0 else math.pi))
    return p.finish()


def light_post():
    """테두리 등 기둥 (높이 3.4): 짙은 받침, 하얀 기둥, 위 육각 등 + 옥빛 (안쪽 +Z 로 팔)"""
    p = Piece("light_post")
    p.loft([(0.0, circ(0.24, 6)), (0.22, circ(0.22, 6)), (0.3, circ(0.14, 6))], "metal")
    p.loft([(0.3, circ(0.07, 12)), (3.0, circ(0.055, 12))], "white")
    p.loft([(1.0, circ(0.075, 12)), (1.06, circ(0.075, 12))], "coral", cap0=False, cap1=False)
    ptube(p, [Vector((0, 2.95, 0)), Vector((0, 3.15, 0.15)), Vector((0, 3.18, 0.5))], 0.045, "white", seg=8)
    p.loft([(2.92, hexpts(0.17, 0.0, 0.62)), (3.1, hexpts(0.2, 0.0, 0.62)), (3.2, hexpts(0.12, 0.0, 0.62))], "metal")
    p.loft([(2.84, hexpts(0.13, 0.0, 0.62)), (2.93, hexpts(0.15, 0.0, 0.62))], "tech_glow")
    return p.finish()


# ================================================================ 움직이는 장치: 항구 기중기, 짐 컨베이어

def lattice(p, x0, x1, y0, y1, z, m, n, r=0.06):
    """세로 격자 (x 사이를 지그재그 대각선으로)"""
    for k in range(n):
        ya = y0 + (y1 - y0) * k / n
        yb = y0 + (y1 - y0) * (k + 1) / n
        a, b = (x0, x1) if k % 2 == 0 else (x1, x0)
        ptube(p, [Vector((a, ya, z)), Vector((b, yb, z))], r, m, seg=6)


def crane_mast():
    """기중기 기둥 (바닥 y=0 ~ 회전대 y=13): 짙은 받침 덩치(주황·하얀 판) + 격자 탑 + 회전대 받침
    (부두 끝 바다 위에 선다: 경기장 밖)"""
    p = Piece("crane_mast")
    # 받침 덩치 (시안의 로봇 기중기 받침을 우리 식으로: 둥근 짙은 몸 + 하얀 덮개 + 주황 띠 + 옥빛 줄)
    p.rbox(2.2, 2.2, -6.0, 6.0, 0.8, 0.0, "metal", n=4)
    p.rbox(2.3, 2.3, 0.0, 1.2, 0.85, 0.2, "metal", steps=2, n=4)
    p.rbox(2.0, 2.0, 1.2, 1.3, 0.7, 0.3, "white", steps=3, n=4)
    p.rbox(2.02, 2.02, 1.55, 0.3, 0.72, 0.0, "coral", n=4)
    p.rbox(2.31, 2.31, 0.75, 0.06, 0.86, 0.0, "tech_glow", n=4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.55, 0.55, 0.0, 0.9, 0.25, 0.15, "metal", steps=2, n=3, cx=sx * 2.0, cz=sz * 2.0)
    # 격자 탑 (네 기둥 + 지그재그)
    h0, h1 = 2.5, 12.6
    s = 0.85
    for sx in (-1, 1):
        for sz in (-1, 1):
            ptube(p, [Vector((sx * s, h0, sz * s)), Vector((sx * s * 0.8, h1, sz * s * 0.8))], 0.11, "metal", seg=8)
    for f in range(4):
        T = rot_y(f * math.pi / 2)
        q = Piece("_tmp")
        lattice(q, -s * 0.9, s * 0.9, h0, h1, s * 0.9, "metal", 7, r=0.055)
        merge_into(p, q, T)
    for y in (h0 + 0.1, 7.0, h1):
        p.rbox(s + 0.12, s + 0.12, y - 0.1, 0.2, 0.1, 0.0, "white2", n=2)
    p.loft([(h1, circ(1.2, 20)), (h1 + 0.4, circ(1.2, 20))], "metal")
    p.loft([(h1 + 0.18, circ(1.22, 20)), (h1 + 0.24, circ(1.22, 20))], "tech_glow", cap0=False, cap1=False)
    return p.finish()


def crane_jib():
    """기중기 팔 (회전축이 원점, y 0 ~, 팔은 +Z 로 17m): 운전실 + 주황 격자 팔 + 뒤쪽 균형추 + 끝 도르래"""
    p = Piece("crane_jib")
    p.loft([(0.0, circ(1.1, 20)), (0.5, circ(1.1, 20))], "metal")
    # 운전실 (하얀 둥근 상자 + 짙은 유리 + 주황 띠)
    p.rbox(0.9, 0.95, 0.5, 1.6, 0.35, 0.25, "white", steps=2, n=4, cx=1.1, cz=0.6)
    p.box(0.25, 1.95, 1.2, 1.85, 1.52, 1.58, "glass", bevel=0.05)
    p.box(0.18, 2.02, 0.75, 0.9, -0.36, 1.56, "coral")
    # 팔: 위 줄 하나 + 아래 줄 둘의 세모 격자 (주황)
    L = 17.0
    y0, y1 = 1.0, 2.2
    pts_b = [Vector((-0.5, y0, 0.0)), Vector((0.5, y0, 0.0))]
    for sx in (-0.5, 0.5):
        ptube(p, [Vector((sx, y0, -0.5)), Vector((sx * 0.6, y0 + 0.2, L))], 0.09, "coral", seg=6)
    ptube(p, [Vector((0, y1 + 0.3, -0.5)), Vector((0, y0 + 1.0, L))], 0.09, "coral", seg=6)
    n = 14
    for k in range(n):
        za = -0.5 + (L + 0.5) * k / n
        zb = -0.5 + (L + 0.5) * (k + 1) / n
        ta, tb = za / L, zb / L
        top_a = Vector((0, y1 + 0.3 + (y0 + 1.0 - y1 - 0.3) * max(ta, 0), za))
        top_b = Vector((0, y1 + 0.3 + (y0 + 1.0 - y1 - 0.3) * max(tb, 0), zb))
        for sx in (-0.5, 0.5):
            ba = Vector((sx * (1 - 0.4 * max(ta, 0)), y0 + 0.2 * max(ta, 0), za))
            bb = Vector((sx * (1 - 0.4 * max(tb, 0)), y0 + 0.2 * max(tb, 0), zb))
            ptube(p, [ba, top_b] if k % 2 == 0 else [top_a, bb], 0.045, "coral", seg=5)
        ptube(p, [Vector((-0.5 * (1 - 0.4 * max(ta, 0)), y0 + 0.2 * max(ta, 0), za)), Vector((0.5 * (1 - 0.4 * max(ta, 0)), y0 + 0.2 * max(ta, 0), za))], 0.035, "metal", seg=5)
    # 뒤쪽 균형추 (짙은 둥근 덩어리 + 하얀 판 + 옥빛)
    p.rbox(0.9, 1.0, 0.4, 1.4, 0.3, 0.25, "metal", steps=2, n=3, cz=-2.6)
    p.rbox(0.92, 0.5, 1.0, 0.5, 0.2, 0.1, "white", steps=1, n=3, cz=-2.6)
    p.box(-0.93, 0.93, 0.7, 0.76, -3.62, -1.6, "tech_glow")
    ptube(p, [Vector((0, 0.9, -2.0)), Vector((0, 1.2, -0.6))], 0.12, "metal", seg=8)
    # 끝 도르래
    p.rbox(0.36, 0.5, y0 - 0.3, 0.7, 0.15, 0.1, "metal", steps=1, n=3, cz=L - 0.2)
    p.loft([(y0 - 0.45, circ(0.14, 10, 0, L - 0.2)), (y0 - 0.3, circ(0.14, 10, 0, L - 0.2))], "tech_glow")
    return p.finish()


def crane_cargo():
    """기중기에 매달린 짐 캡슐 발판 (윗면 y=0, x 2.8 x z 4.2): 캡슐 지붕을 판판한 착지판으로, 네 줄과 고리 (줄은 게임이 따로 늘인다)"""
    p = Piece("crane_cargo")
    hx, hz = 1.4, 2.1
    p.rbox(hx, hz, -2.2, 2.2, 0.45, 0.35, "white", steps=3, n=5)
    p.rbox(hx - 0.1, hz - 0.1, -0.04, 0.05, 0.36, 0.0, "white2", n=4)
    for zc in (-1.2, 1.2):
        p.box(-hx - 0.012, hx + 0.012, -1.95, -0.25, zc - 0.18, zc + 0.18, "coral", bevel=0.04)
    for sz in (-1, 1):
        side(p, lambda q: door_face(q, 1.0, -1.95, -0.25, hz - 0.02), rot_y(0 if sz > 0 else math.pi))
    for sx in (-1, 1):
        for k in range(4):
            z = -0.6 + k * 0.4
            p.box(sx * hx - 0.015, sx * hx + 0.015, -1.8, -0.4, z - 0.035, z + 0.035, "white2")
    # 윗면 테두리 옥빛 + 고리 귀 넷
    hex_ring(p, 0.5, 0.62, -0.005, 0.015, "tech_glow", rot=math.pi / 6)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rbox(0.14, 0.14, -0.05, 0.12, 0.05, 0.04, "metal", steps=1, n=1, cx=sx * (hx - 0.15), cz=sz * (hz - 0.15))
    return p.finish()


def crane_hook():
    """도르래 고리 뭉치 (위 y=0): 짙은 몸 + 주황 판 + 아래 네 갈래 걸이"""
    p = Piece("crane_hook")
    p.rbox(0.36, 0.26, -0.7, 0.7, 0.14, 0.1, "metal", steps=1, n=3)
    p.box(-0.37, 0.37, -0.55, -0.3, -0.27, 0.27, "coral")
    p.loft([(-0.85, circ(0.14, 10)), (-0.7, circ(0.18, 10))], "metal")
    return p.finish()


def belt_frame():
    """짐 컨베이어 1m 조각 (x -0.5~0.5 진행 방향, 너비 2.0, 윗면 y=0.1): 양옆 짙은 레일 + 옥빛 줄 + 롤러 끝 (띠 면은 게임이 그린다)"""
    p = Piece("belt_frame")
    for sz in (-1, 1):
        p.box(-0.5, 0.5, 0.0, 0.2, sz * 1.0 - 0.12, sz * 1.0 + 0.12, "metal")
        p.box(-0.5, 0.5, 0.14, 0.17, sz * 1.0 + (0.12 if sz > 0 else -0.125), sz * 1.0 + (0.125 if sz > 0 else -0.12), "tech_glow")
        p.loft([(0.2, circ(0.06, 8, 0.0, sz * 1.0)), (0.23, circ(0.06, 8, 0.0, sz * 1.0))], "white2")
    return p.finish()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    root = argv[0] if argv else os.getcwd()
    out_dir = os.path.join(root, "assets", "arena")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obs = [pod(), pod_base(), pod_cap(), hb_cornice(), hb_base(), hb_corner(), hb_window(), hb_door(), sled_3x6(), crate(),
           glass_panel(), glass_post(), beacon(), hex_planter(), bollard(), cargo_small(), sign_hex(), light_post(),
           crane_mast(), crane_jib(), crane_cargo(), crane_hook(), belt_frame()]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_tmp"):
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    path = os.path.join(out_dir, "harbor_kit.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_materials='EXPORT',
                              export_image_format='NONE', export_yup=True, export_apply=True, export_normals=True,
                              export_texcoords=False, export_animations=False)
    print("wrote", path)


if __name__ == "__main__":
    main()
