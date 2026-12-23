"""이펙트 그림 한 장 만들기: Kenney Particle Pack(CC0)의 그림 16개를 4x4 한 장(assets/fx/fx_atlas.png)으로 묶는다.

한 장으로 묶으면 연기·불꽃·불티를 한 번에 그릴 수 있어 렉이 적다 (scripts/combat/vfx.gd).
  빨강 칸 = 모양(투명도), 초록 칸 = 밝기.  칸 번호는 vfx.gd 의 T_* 와 같은 순서.
실행: python tools/make_fx_atlas.py "<Particle Pack 폴더>/PNG (Transparent)"
필요: pillow, numpy
"""
import os
import sys

import numpy as np
from PIL import Image

TILES = ["smoke_04", "smoke_07", "smoke_08", "smoke_10",
         "fire_01", "fire_02", "scorch_01", "scorch_03",
         "dirt_01", "dirt_02", "star_06", "star_08",
         "trace_01", "circle_05", "spark_05", "muzzle_01"]
CELL = 256
GUTTER = 6   # 작게 줄여 그릴 때 옆 칸이 번지지 않게 비워 두는 테두리


def tile(path):
    a = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32) / 255.0
    alpha = a[..., 3]
    lum = a[..., :3].mean(axis=2)
    # 빈 테두리를 잘라 칸을 꽉 채운다 (가운데는 그대로 둔다: 돌려도 흔들리지 않게)
    ys, xs = np.where(alpha > 0.02)
    h, w = alpha.shape
    half = int(min(w / 2, max(abs(xs - w / 2).max(), abs(ys - h / 2).max()) + 2))
    c = (slice(h // 2 - half, h // 2 + half), slice(w // 2 - half, w // 2 + half))
    alpha, lum = alpha[c], lum[c]
    alpha = alpha / max(float(np.percentile(alpha[alpha > 0.02], 99.5)), 0.01)
    inner = CELL - GUTTER * 2
    out = np.zeros((CELL, CELL, 3), np.uint8)
    for i, ch in enumerate((alpha, lum * (alpha > 0.0))):
        im = Image.fromarray((np.clip(ch, 0, 1) * 255).astype(np.uint8)).resize((inner, inner), Image.LANCZOS)
        out[GUTTER:-GUTTER, GUTTER:-GUTTER, i] = np.asarray(im)
    return out


def main():
    src = sys.argv[1]
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "fx", "fx_atlas.png")
    sheet = np.zeros((CELL * 4, CELL * 4, 3), np.uint8)
    for i, name in enumerate(TILES):
        y, x = divmod(i, 4)
        sheet[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] = tile(os.path.join(src, name + ".png"))
    Image.fromarray(sheet).save(out)
    print("saved", os.path.normpath(out))


if __name__ == "__main__":
    main()
