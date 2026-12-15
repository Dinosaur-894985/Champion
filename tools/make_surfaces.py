"""경기장 표면 무늬 만들기 (돌 블록, 바위 결, 대리석, 나무 판, 금속 판).

이 게임만의 오리지널 그림이다 (바깥 자료 없이 수학으로 그린다). 결과는 assets/surfaces/ 에
<이름>_a.png (흑백 '얼룩': 재질 색에 곱한다) 와 <이름>_n.png (울퉁불퉁함을 빛으로 보이게 하는 법선 그림).
모두 끝과 끝이 이어지는(반복해도 이음매가 없는) 512 크기.

실행: python3 tools/make_surfaces.py <저장소 루트>
"""
import os
import sys

import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(20261211)


def noise(scale, octaves=4, gain=0.5, n=N):
    """끝이 이어지는 부드러운 무늬 (주파수 영역에서 걸러 만든다). scale: 큰 덩어리 개수"""
    out = np.zeros((n, n))
    amp = 1.0
    f = scale
    for _ in range(octaves):
        w = rng.standard_normal((n, n))
        fy = np.fft.fftfreq(n)[:, None] * n
        fx = np.fft.fftfreq(n)[None, :] * n
        r = np.sqrt(fx * fx + fy * fy)
        filt = np.exp(-(r / f) ** 2)
        layer = np.real(np.fft.ifft2(np.fft.fft2(w) * filt))
        layer /= np.abs(layer).max() + 1e-9
        out += layer * amp
        amp *= gain
        f *= 2.0
    out -= out.min()
    return out / (out.max() + 1e-9)


def normal_map(h, strength):
    """높이 그림 → 법선 그림 (끝이 이어지게 np.roll 로 기울기)"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    nz = np.ones_like(h)
    ln = np.sqrt(dx * dx + dy * dy + nz * nz)
    nx, ny, nz = -dx / ln, dy / ln, nz / ln   # Godot: 초록 = 위쪽 (OpenGL 방식)
    rgb = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], -1)
    return (np.clip(rgb, 0, 1) * 255).astype(np.uint8)


def albedo(v, lo, hi):
    """0~1 → lo~hi 회색 (재질 색에 곱하므로 평균이 1 가까이)"""
    g = lo + (hi - lo) * np.clip(v, 0, 1)
    return (g * 255).astype(np.uint8)


def blocks(rows, cols_per_row, mortar, bevel, jitter=0.25):
    """엇갈려 쌓은 돌 블록. 돌려주는 것: 높이(돌 1, 줄눈 0), 돌마다 밝기, 돌 번호"""
    y = (np.arange(N) + 0.5) / N
    x = (np.arange(N) + 0.5) / N
    H = np.zeros((N, N))
    tone = np.zeros((N, N))
    ids = np.zeros((N, N), int)
    rh = 1.0 / rows
    k = 0
    for r in range(rows):
        y0 = r * rh
        ys = (y >= y0) & (y < y0 + rh)
        # 줄마다 블록 폭을 조금씩 다르게 (합이 1 이 되게)
        c = cols_per_row
        widths = 1.0 + rng.uniform(-jitter, jitter, c)
        widths = widths / widths.sum()
        edges = np.concatenate([[0], np.cumsum(widths)])
        off = rng.uniform(0, 1)
        for i in range(c):
            a = (edges[i] + off) % 1.0
            w = widths[i]
            xr = (x - a) % 1.0
            xs = xr < w
            m = ys[:, None] & xs[None, :]
            # 가장자리까지 거리 → 깎인 모서리
            dy = np.minimum(y - y0, y0 + rh - y)[:, None]
            dxx = np.minimum(xr, w - xr)[None, :]
            d = np.minimum(dy, dxx)
            hb = np.clip((d - mortar) / bevel, 0, 1)
            hb = np.sin(hb * np.pi / 2)
            H = np.where(m, hb, H)
            t = rng.uniform(0, 1)
            tone = np.where(m, t, tone)
            ids = np.where(m, k, ids)
            k += 1
    return H, tone, ids


def save(out, name, a, n):
    Image.fromarray(a, "L").save(os.path.join(out, name + "_a.png"), optimize=True)
    Image.fromarray(n, "RGB").save(os.path.join(out, name + "_n.png"), optimize=True)
    print("wrote", name)


def make_stone(out):
    """다듬은 돌 쌓기: 줄 높이·돌 길이가 제각각, 모서리가 군데군데 이 빠지고, 돌마다 결과 밝기가 조금씩 다르다.
    (모든 돌이 같은 크기면 타일 붙인 것처럼 보인다)"""
    r = np.random.default_rng(1213)
    y = (np.arange(N) + 0.5) / N
    x = (np.arange(N) + 0.5) / N
    H = np.zeros((N, N))
    tone = np.zeros((N, N))
    hs = r.uniform(0.7, 1.3, 5)
    hs = hs / hs.sum()
    yedges = np.concatenate([[0], np.cumsum(hs)])
    chip = noise(40, 3)
    mortar, bevel = 0.005, 0.02
    for ri in range(5):
        y0, y1 = yedges[ri], yedges[ri + 1]
        ys = (y >= y0) & (y < y1)
        c = int(r.integers(2, 5))
        widths = r.uniform(0.6, 1.4, c)
        widths = widths / widths.sum()
        edges = np.concatenate([[0], np.cumsum(widths)])
        off = r.uniform(0, 1)
        for i in range(c):
            a = (edges[i] + off) % 1.0
            w = widths[i]
            xr = (x - a) % 1.0
            xs = xr < w
            m = ys[:, None] & xs[None, :]
            dy = np.minimum(y - y0, y1 - y)[:, None]
            dxx = np.minimum(xr, w - xr)[None, :]
            d = np.minimum(dy, dxx)
            # 이 빠진 모서리: 가장자리 깎임 폭을 얼룩으로 흔든다
            hb = np.clip((d - mortar - chip * 0.012) / bevel, 0, 1)
            hb = np.sin(hb * np.pi / 2)
            H = np.where(m, hb, H)
            tone = np.where(m, r.uniform(0, 1), tone)
    grain = noise(24, 5)
    pits = noise(90, 2)
    pits = np.clip((pits - 0.72) * 6, 0, 1)          # 작은 구멍 (석회암 결)
    h = H * 0.85 + grain * 0.1 - pits * 0.06 * H
    v = 0.6 + tone * 0.26 + (grain - 0.5) * 0.3 - pits * 0.12
    v = np.where(H < 0.05, 0.2, v * (0.8 + 0.2 * H))  # 줄눈은 어둡게
    save(out, "stone", albedo(v, 0.74, 1.0), normal_map(h, 7.0))


def make_rock(out):
    y = np.arange(N)[:, None] / N
    warp = noise(3, 3)
    strata = np.sin((y * 9 + warp * 1.6) * 2 * np.pi) * 0.5 + 0.5
    ridges = 1 - np.abs(noise(10, 5) * 2 - 1)
    fine = noise(48, 3)
    h = strata * 0.35 + ridges * 0.45 + fine * 0.2
    v = 0.5 + (strata - 0.5) * 0.4 + (fine - 0.5) * 0.4 + (ridges - 0.5) * 0.25
    save(out, "rock", albedo(v, 0.74, 1.0), normal_map(h, 9.0))


def make_marble(out):
    # 갈라지는 결: 비튼 무늬의 '능선'(값이 0.5 근처인 곳)을 가는 선으로
    warp = noise(3, 3)
    base = noise(5, 5)
    base = np.roll(base, (int(warp.mean() * 50),), axis=0)
    w2 = noise(2, 2)
    b2 = (base * 0.75 + w2 * 0.25)
    ridge = 1 - np.abs(b2 * 2 - 1)
    veins = np.clip((ridge - 0.93) / 0.07, 0, 1) ** 1.2
    fine = 1 - np.abs(noise(9, 4) * 2 - 1)
    veins2 = np.clip((fine - 0.96) / 0.04, 0, 1) * 0.5
    cloud = noise(6, 4)
    v = 0.9 + (cloud - 0.5) * 0.18 - veins * 0.32 - veins2 * 0.18
    # 큰 판 이음매 (2×2 판): 아주 얇은 홈
    x = np.arange(N) / N
    seam = np.minimum((x * 2) % 1.0, 1.0 - (x * 2) % 1.0)
    sx = np.clip(seam / 0.003, 0, 1)
    sm = np.minimum(sx[None, :], sx[:, None])
    v = v * (0.88 + 0.12 * sm)
    h = sm * 1.0 + cloud * 0.03
    save(out, "marble", albedo(v, 0.84, 1.0), normal_map(h, 3.0))


def make_wood(out):
    planks = 6
    y = np.arange(N)[:, None] / N
    x = np.arange(N)[None, :] / N
    idx = np.floor(y * planks).astype(int) % planks
    phase = rng.uniform(0, 1, planks)[idx]
    tone = rng.uniform(0, 1, planks)[idx]
    warp = noise(6, 3)
    grain = np.sin(((y * planks * 7 + warp * 3.0 + phase * 5) % 1.0) * 2 * np.pi) * 0.5 + 0.5
    streak = noise(40, 2)
    lines = np.abs(np.sin(((y * planks * 22 + warp * 6 + streak * 0.3)) * np.pi)) ** 8
    fy = (y * planks) % 1.0
    gap = np.clip(np.minimum(fy, 1 - fy) / 0.03, 0, 1)
    # 판 끝 이음 (판마다 다른 자리)
    ends = ((x + phase * 3.7) * 1.0) % 1.0
    endgap = np.clip(np.minimum(ends, 1 - ends) / 0.006, 0, 1)
    g = np.minimum(gap, endgap)
    v = 0.62 + tone * 0.22 + (grain - 0.5) * 0.18 - lines * 0.18
    v = v * (0.35 + 0.65 * g)
    h = g * 0.8 + grain * 0.1 - lines * 0.08
    save(out, "wood", albedo(v, 0.7, 1.0), normal_map(np.broadcast_to(h, (N, N)).copy(), 6.0))


def make_metal(out):
    x = np.arange(N)[None, :] / N
    y = np.arange(N)[:, None] / N
    cells = 2
    fx = (x * cells) % 1.0
    fy = (y * cells) % 1.0
    ex = np.minimum(fx, 1 - fx)
    ey = np.minimum(fy, 1 - fy)
    seam = np.clip(np.minimum(ex, ey) / 0.008, 0, 1)
    seam = np.sin(np.clip((np.minimum(ex, ey) - 0.002) / 0.012, 0, 1) * np.pi / 2)
    # 판 모서리 볼트
    bolt = np.zeros((N, N))
    for cx in (0.04, 0.46):
        for cy in (0.04, 0.46):
            for ox in (0.0, 0.5):
                for oy in (0.0, 0.5):
                    d = np.sqrt(((x - cx - ox) % 1.0) ** 2 + ((y - cy - oy) % 1.0) ** 2)
                    bolt = np.maximum(bolt, np.clip(1 - d / 0.011, 0, 1))
    brushed = noise(2, 1)[:, :] * 0.0 + np.repeat(noise(64, 2)[:, :1], N, 1)
    brushed = (brushed - brushed.min()) / (np.ptp(brushed) + 1e-9)
    wear = noise(10, 4)
    panel_tone = rng.uniform(0, 1, (cells, cells))
    pt = panel_tone[(np.floor(y * cells).astype(int) % cells), (np.floor(x * cells).astype(int) % cells)]
    v = 0.78 + pt * 0.12 + (brushed - 0.5) * 0.1 + (wear - 0.5) * 0.12
    v = v * (0.55 + 0.45 * seam) + bolt * 0.12
    h = seam * 0.8 + np.sqrt(bolt) * 0.5 + brushed * 0.02
    save(out, "metal", albedo(v, 0.74, 1.0), normal_map(h, 6.0))


def make_bronze(out):
    """하늘 결투 신전 청동판 (Aicron 시안 참고, 오리지널): 큰 판 이음매 + 둘레 리벳 + 이음매·아래로 흘러내린 녹청.
    다른 무늬와 달리 색이 있다 (녹청 자리는 붉은빛을 덜어 곱하면 초록으로 기운다)."""
    r2 = np.random.default_rng(1215)
    x = np.arange(N)[None, :] / N
    y = np.arange(N)[:, None] / N
    cols, rows = 2, 3
    fx = (x * cols) % 1.0
    fy = (y * rows) % 1.0
    ex = np.minimum(fx, 1 - fx) / cols
    ey = np.minimum(fy, 1 - fy) / rows
    e = np.minimum(np.broadcast_to(ex, (N, N)), np.broadcast_to(ey, (N, N)))
    seam = np.sin(np.clip((e - 0.003) / 0.014, 0, 1) * np.pi / 2)
    bolt = np.zeros((N, N))
    for i in range(cols):
        for j in range(rows):
            x0, x1 = i / cols, (i + 1) / cols
            y0, y1 = j / rows, (j + 1) / rows
            pts = [(x0 + 0.03, y0 + 0.03), (x1 - 0.03, y0 + 0.03), (x0 + 0.03, y1 - 0.03), (x1 - 0.03, y1 - 0.03),
                   ((x0 + x1) / 2, y0 + 0.03), ((x0 + x1) / 2, y1 - 0.03)]
            for (cx, cy) in pts:
                d = np.sqrt(((x - cx + 0.5) % 1.0 - 0.5) ** 2 + ((y - cy + 0.5) % 1.0 - 0.5) ** 2)
                bolt = np.maximum(bolt, np.clip(1 - d / 0.012, 0, 1))
    wear = noise(8, 4)
    dent = noise(30, 2)
    tone = r2.uniform(0, 1, (rows, cols))[(np.floor(y * rows).astype(int) % rows), (np.floor(x * cols).astype(int) % cols)]
    # 녹청: 이음매 가까이 + 아래로 흘러내린 줄
    near = np.clip(1 - e / 0.05, 0, 1)
    drip = np.clip(noise(48, 2) * 1.6 - 0.6, 0, 1) * np.clip(1 - fy, 0, 1) ** 0.5
    patina = np.clip(near * (0.5 + wear * 0.8) + drip * 0.5 * (wear > 0.45), 0, 1) ** 1.2
    v = 0.86 + tone * 0.1 + (wear - 0.5) * 0.14 + (dent - 0.5) * 0.06
    v = v * (0.5 + 0.5 * seam) + bolt * 0.1
    rgb = np.stack([v * (1 - 0.42 * patina), v * (1 + 0.05 * patina), v * (1 + 0.1 * patina)], -1)
    a = (np.clip(rgb, 0, 1) * 255).astype(np.uint8)
    h = seam * 0.8 + np.sqrt(bolt) * 0.6 + dent * 0.05 - patina * 0.04
    Image.fromarray(a, "RGB").save(os.path.join(out, "bronze_a.png"))
    Image.fromarray(normal_map(h, 6.0), "RGB").save(os.path.join(out, "bronze_n.png"))
    print("wrote bronze")


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    out = os.path.join(root, "assets", "surfaces")
    os.makedirs(out, exist_ok=True)
    make_stone(out)
    make_rock(out)
    make_marble(out)
    make_wood(out)
    make_metal(out)
    make_bronze(out)


if __name__ == "__main__":
    main()
