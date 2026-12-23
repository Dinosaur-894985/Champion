#!/usr/bin/env python3
"""바운드 듀얼리스트 효과음 생성기.

    python3 tools/audio/make_sfx.py

audio/sfx/*.wav 와 scripts/audio/sound_bank.gd (소리 목록) 를 새로 만든다.
합성 소리(synth.py)에 진짜 녹음(samples.py, Oculus Audio Pack 01 CC BY 4.0)을 섞는다.
같은 시드로 돌리면 항상 같은 소리가 나온다.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import (SR, T, ad, at, bell, bp, drive, drop_sine, expenv, fade, hp,  # noqa: E402
                   lp, mix, modal, n_of, noise, pad_to, reverb, saw, square,
                   svf, sweep_sine, trim_tail, write_wav)
import arena_sounds  # noqa: E402
from samples import ken, loudest, oc, peak_time, seg, vs  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "sfx")
BANK = os.path.join(ROOT, "scripts", "audio", "sound_bank.gd")

# 파일 크기를 줄이려고 32kHz 로 저장한다 (효과음에는 충분하다).
RATE = 32000

# 소리 이름 -> {"files": [...], "vol": dB, "bus": "SFX"/"UI"}
SOUNDS = {}


def rng_for(name, i):
    return np.random.default_rng(sum(map(ord, name)) * 131 + i * 7919)


def add(name, fn, variants=1, vol=0.0, bus="SFX", peak=-1.0, rt=None):
    files = []
    for i in range(variants):
        rng = rng_for(name, i)
        x = fn(rng, i)
        x = fade(trim_tail(fade(x)), 0.0, 0.04)
        fname = f"{name}_{i + 1}.wav" if variants > 1 else f"{name}.wav"
        write_wav(os.path.join(OUT, fname), x, peak_db=peak, rate=RATE)
        files.append(fname)
    SOUNDS[name] = {"files": files, "vol": _keep_level(name, files, vol), "bus": bus}


# 예전 소리와 크기가 같게 들리도록 맞춘다 (진짜 녹음을 섞으면 같은 최고 음량이어도 더 크게/작게 들려서
# 게임 안에서 맞춰 둔 소리 균형이 흐트러지지 않게). 다시 돌려도 이미 맞춰진 파일끼리 비교하니 그대로다.
OLD_LEVEL = {}


def loudness(path):
    import wave as _w
    with _w.open(path, "rb") as f:
        x = np.frombuffer(f.readframes(f.getnframes()), "<i2").astype(float) / 32768.0
        rate = f.getframerate()
    w = max(1, int(rate * 0.1))
    if len(x) < w:
        return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)
    e = np.convolve(x ** 2, np.ones(w) / w, "valid")
    return 10 * np.log10(e.max() + 1e-12)


def _keep_level(name, files, vol):
    if name not in OLD_LEVEL:
        return vol
    new = np.mean([loudness(os.path.join(OUT, f)) for f in files])
    return round(float(np.clip(OLD_LEVEL[name] - new, vol - 8.0, vol + 3.0)), 1)


# ------------------------------------------------------------------
# 재료가 되는 소리들
# ------------------------------------------------------------------

def whoosh(rng, d, f0, f1, f2, q=1.2, peak=0.5, air=0.25):
    """휙: 잡음을 중심 주파수가 움직이는 필터에 통과시킨다."""
    n = n_of(d)
    t = np.linspace(0, 1, n, endpoint=False)
    rise = np.clip(t / peak, 0, 1)
    fall = np.clip((t - peak) / (1 - peak), 0, 1)
    fc = np.where(t < peak, f0 + (f1 - f0) * np.sin(rise * np.pi / 2), f1 + (f2 - f1) * fall)
    x = svf(noise(d, rng), fc, q)
    x += hp(noise(d, rng), 3000) * air * 0.25
    return x * bell(d, peak, 1.6)


def body_thump(rng, d=0.3, f_hi=170.0, f_lo=55.0, k=26.0, decay=14.0):
    b = drop_sine(d, f_hi, f_lo, k) * ad(d, 0.002, decay)
    b += lp(noise(d, rng), 1500) * expenv(d, 45) * 0.6
    return b


def crack(rng, d=0.06, f=2500.0, k=110.0):
    return hp(noise(d, rng), f) * expenv(d, k)


def rubble(rng, d, count, k=4.0, lo=300, hi=3500):
    """작은 돌 부스러기가 우르르 떨어지는 소리."""
    out = np.zeros(n_of(d) + n_of(0.1))
    for _ in range(count):
        t0 = rng.exponential(1.0 / k)
        if t0 >= d:
            continue
        gd = rng.uniform(0.008, 0.04)
        g = bp(noise(gd + 0.02, rng), rng.uniform(lo, lo * 2), rng.uniform(hi * 0.6, hi)) * expenv(gd + 0.02, rng.uniform(60, 160))
        s = n_of(t0)
        out[s:s + len(g)] += g * rng.uniform(0.3, 1.0) * np.exp(-t0 * 1.2)
    return out


def metal(rng, d, base, ratios, decays, amps, transient=0.5, scrape=0.0):
    x = modal(d, [base * r for r in ratios], decays, amps, rng)
    x = mix(x, crack(rng, 0.03, 2000, 160) * transient)
    if scrape > 0:
        sd = min(d, 0.25)
        x = mix(x, svf(noise(sd, rng), np.linspace(5000, 2500, n_of(sd)), 3.0) * bell(sd, 0.15) * scrape)
    return x


def chime(rng, freqs, gap, d=0.9, decay=5.0, wet=0.35):
    """작은 종소리 여러 개를 차례로 (아이템, 필살기 준비)."""
    out = np.zeros(n_of(d + gap * len(freqs)))
    for i, f in enumerate(freqs):
        c = modal(d, [f, f * 2.01, f * 3.03], [decay, decay * 1.8, decay * 3], [1, 0.35, 0.15], rng, 0.001)
        s = n_of(i * gap)
        out[s:s + len(c)] += c
    return reverb(out, 1.2, wet, rng)


def kn(name, take=0, ratio=1.0, takes=5):
    """Kenney 소리 (번호가 붙은 것은 take 로 골라 돌려 쓴다)."""
    if takes:
        name = f"{name}_{take % takes:03d}"
    return vs(ken(name), ratio)


def norm(x):
    return x / (np.abs(x).max() + 1e-12)


def rec(name, take=1, ratio=1.0, n_takes=None):
    """실제 녹음 하나 (Oculus Audio Pack). take 가 녹음 수보다 크면 돌려 쓴다. ratio 로 높낮이."""
    if n_takes:
        take = (take - 1) % n_takes + 1
    return vs(oc(name, take), ratio)


def align(real, peak_at):
    """녹음 소리의 가장 큰 곳이 peak_at 초에 오도록 앞을 비운다 (합성 소리와 박자 맞추기)."""
    return at(real, max(0.0, peak_at - peak_time(real)))


def chain_rattle(rng, d, ratio=1.15, take=1):
    """진짜 사슬이 '차르륵' 하는 부분만 잘라 쓴다."""
    x = oc("CHAINMvmt_ChainsCreepy_OS", take, raw=True)
    s0 = loudest(x, d) + rng.uniform(-0.15, 0.15)
    return hp(norm(vs(seg(x, max(0.0, s0), d * ratio, 0.003, 0.04), ratio)), 900)


# 무기마다 휘두를 때 밑에 까는 진짜 '휙' 녹음과 높낮이 (짧은 무기는 높고 짧게, 무거운 무기는 낮고 길게)
REAL_SWING = {
    "sword": ("WHSH_WhooshMedium_OS", 3, 1.05),
    "greatsword": ("SWSH_Swoosh_OS", 6, 0.72),
    "daggers": ("WHSH_WhooshSmall_OS", 3, 1.2),
    "spear": ("WHSH_WhooshMedium_OS", 3, 1.15),
    "staff": ("SWSH_Swoosh_OS", 6, 0.85),
    "shuriken": ("WHSH_WhooshSmall_OS", 3, 1.3),
    "fists": ("WHSH_WhooshSmall_OS", 3, 0.95),
    "kusarigama": ("WHSH_WhooshMedium_OS", 3, 1.1),
    "bow": ("WHSH_WhooshSmall_OS", 3, 0.9),
    "hammer": ("SWSH_Swoosh_OS", 6, 0.62),
    "pistol": ("WHSH_WhooshSmall_OS", 3, 1.1),
    "magic": ("WHSH_WhooshMedium_OS", 3, 0.95),
}


# ------------------------------------------------------------------
# 무기별 소리
# ------------------------------------------------------------------

WEAPONS = {
    "sword": {"swing": (0.26, 600, 2600, 900, 1.3), "clash": (1220, [1, 2.39, 3.67, 5.12, 6.8], [7, 10, 14, 20, 28], 0.9)},
    "greatsword": {"swing": (0.42, 240, 1100, 280, 0.9), "clash": (610, [1, 2.21, 3.45, 4.9, 6.3], [4, 6, 9, 13, 18], 1.3)},
    "daggers": {"swing": (0.15, 1500, 5200, 2000, 1.6), "clash": (2150, [1, 2.47, 3.9, 5.6], [14, 18, 26, 35], 0.45)},
    "spear": {"swing": (0.30, 800, 2100, 1100, 4.0), "clash": (2600, [1, 2.3, 3.8], [30, 40, 55], 0.35)},
    # 봉: 굵은 나무가 공기를 가르는 낮은 '훙'. 부딪히면 나무끼리 '딱'
    "staff": {"swing": (0.32, 380, 1500, 520, 1.0), "clash": (480, [1, 2.6, 4.1], [40, 50, 70], 0.25)},
    # 수리검: 짧고 날카로운 '쉭'. 부딪히면 작은 쇠가 '팅'
    "shuriken": {"swing": (0.13, 1900, 6200, 2600, 1.8), "clash": (3300, [1, 2.71, 4.4], [26, 34, 44], 0.3)},
    # 맨몸: 주먹이 바람을 가르는 '훅'. 막으면 팔뚝에 '퍽'
    "fists": {"swing": (0.15, 450, 1700, 650, 0.9), "clash": (0, [], [], 0.2)},
    # 사슬낫: 낫이 가르는 '쉭' + 사슬이 '차르륵'. 부딪히면 쇠가 '챙'
    "kusarigama": {"swing": (0.24, 900, 3600, 1400, 1.5), "clash": (1750, [1, 2.52, 4.0, 5.7], [10, 14, 20, 28], 0.6)},
    # 활: 나무 활대로 후려치는 '휙'. 막히면 나무가 '탁'
    "bow": {"swing": (0.2, 500, 1800, 700, 1.1), "clash": (560, [1, 2.7, 4.3], [38, 48, 66], 0.22)},
    # 망치: 쇳덩이가 크게 도는 낮은 '부웅'. 부딪히면 무거운 '깡'
    "hammer": {"swing": (0.46, 180, 900, 230, 0.8), "clash": (420, [1, 2.05, 3.1, 4.4], [4, 6, 9, 13], 1.4)},
    # 권총: 총자루로 치는 짧은 '휙'. 막히면 쇠가 '틱'
    "pistol": {"swing": (0.16, 700, 2600, 1100, 1.2), "clash": (2400, [1, 2.6, 4.2], [24, 32, 44], 0.3)},
    # 마법 지팡이: 나무 지팡이 '훙' + 반짝이는 소리. 막히면 나무가 '딱'
    "magic": {"swing": (0.3, 420, 1700, 600, 1.0), "clash": (520, [1, 2.6, 4.1], [40, 50, 70], 0.25)},
}


def make_swing(w, heavy):
    d, f0, f1, f2, q = WEAPONS[w]["swing"]

    def fn(rng, i):
        k = 1.0 + (i - 1) * 0.07
        dd = d * (1.35 if heavy else 1.0) * rng.uniform(0.93, 1.07)
        lo = 0.72 if heavy else 1.0
        x = whoosh(rng, dd, f0 * lo * k, f1 * lo * k, f2 * lo * k, q, peak=rng.uniform(0.4, 0.55))
        if w == "greatsword":
            # 무거운 쇳덩이가 공기를 미는 낮은 '우웅'
            x += sweep_sine(dd, 70, 120) * bell(dd, 0.5, 2) * 0.5
        if w == "staff":
            # 봉 끝이 그리는 큰 원: 두 번 겹쳐 '후웅'
            x = mix(x, at(whoosh(rng, dd * 0.7, f0 * 0.8, f1 * 0.9, f2 * 0.8, q) * 0.45, dd * 0.25))
            x += sweep_sine(dd, 85, 140) * bell(dd, 0.45, 2) * 0.35
        if w == "fists":
            # 옷자락이 펄럭이는 소리 + 짧은 숨
            x = mix(x, bp(noise(dd, rng), 300, 1400) * bell(dd, 0.3, 3) * 0.35)
        if w == "kusarigama":
            # 사슬 고리가 서로 부딪히는 '차르륵'
            x = mix(x, at(chain_rattle(rng, 0.3, 1.15 + 0.05 * i, 1 + i % 2) * 0.35 * np.abs(x).max(), dd * 0.15))
        if w == "hammer":
            # 쇳덩이가 공기를 미는 아주 낮은 '우웅'
            x += sweep_sine(dd, 55, 95) * bell(dd, 0.5, 2) * 0.6
        if w == "daggers" and i == 2:
            # 두 손이 연달아: 휙휙
            x = mix(x, at(whoosh(rng, dd * 0.9, f0 * 1.1, f1 * 1.1, f2, q), dd * 0.45) * 0.8)
        if heavy:
            x = mix(x * 1.0, body_thump(rng, 0.2, 110, 50, 30, 20) * 0.35)
        # 진짜 휘두르는 바람 소리를 밑에 깔고, 합성 소리는 무기 개성(쇳소리, 사슬, 낮은 울림)만 얹는다
        name, takes, ratio = REAL_SWING[w]
        take = i + 1 + (3 if heavy and takes > 3 else 0)
        real = rec(name, take, ratio * (0.86 if heavy else 1.0) * rng.uniform(0.97, 1.03), takes)
        if heavy and takes <= 3:
            real = mix(real, at(rec("SWSH_Swoosh_OS", i + 1, ratio * 0.8) * 0.5, 0.02))
        real = align(norm(real), dd * 0.45)
        return mix(real, norm(x) * 0.3)
    return fn


# 막혔을 때 밑에 까는 진짜 녹음: [(이름, 녹음 수, 높낮이, 크기)], 합성 소리 크기
REAL_CLASH = {
    "sword": ([("WEAPSwrd_SwordClash_OS", 1, 1.0, 1.0)], 0.5),
    "greatsword": ([("METLImpt_MetalHitSurface_OS", 5, 0.8, 1.0), ("WEAPSwrd_SwordClash_OS", 1, 0.8, 0.5)], 0.6),
    "daggers": ([("WEAPSwrd_SwordClash_OS", 1, 1.3, 1.0)], 0.5),
    "spear": ([("METLImpt_MetalHitSurface_OS", 5, 1.15, 0.8)], 0.8),
    "shuriken": ([("METLImpt_MetalObjDrop_OS", 3, 1.2, 0.8)], 0.7),
    "kusarigama": ([("WEAPSwrd_SwordClash_OS", 1, 1.12, 1.0)], 0.5),
    "hammer": ([("METLImpt_HammerAnvil_OS", 1, 0.7, 1.0), ("METLImpt_MetalHitSurface_OS", 5, 0.75, 0.7)], 0.6),
    "pistol": ([("METLImpt_MetalHitSurface_OS", 5, 1.35, 0.8)], 0.7),
    "staff": ([("WOODImpt_LargeWoodDrop_OS", 1, 1.8, 1.0)], 0.8),
    "bow": ([("WOODImpt_LargeWoodDrop_OS", 1, 2.1, 1.0)], 0.8),
    "magic": ([("WOODImpt_LargeWoodDrop_OS", 1, 1.9, 1.0)], 0.8),
    "fists": ([("FGHTImpt_Kick_OS", 5, 0.9, 1.0)], 0.5),
}


# 막혔을 때 더하는 Kenney 소리 (이름, 높낮이). 합성 쇳소리(띵~ 하고 길게 우는 소리)는 아주 작게만 남긴다
KEN_CLASH = {
    "sword": ("impactMetal_medium", 1.0), "greatsword": ("impactMetal_heavy", 0.9), "daggers": ("impactMetal_light", 1.1),
    "spear": ("impactMetal_medium", 1.05), "shuriken": ("impactMetal_light", 1.15), "kusarigama": ("impactMetal_medium", 1.05),
    "hammer": ("impactMetal_heavy", 0.8), "pistol": ("impactMetal_light", 1.0), "staff": ("impactWood_heavy", 1.0),
    "bow": ("impactWood_medium", 1.05), "magic": ("impactWood_medium", 1.0), "fists": ("impactPunch_heavy", 1.0),
}


def make_clash(w):
    base, ratios, decays, d = WEAPONS[w]["clash"]
    synth = make_clash_synth(w)

    def fn(rng, i):
        layers, sg_ = REAL_CLASH[w]
        kname, kr = KEN_CLASH[w]
        parts = [norm(synth(rng, i)) * sg_ * 0.3, norm(kn(kname, i + 1, kr * rng.uniform(0.96, 1.04))) * 0.9]
        for k, (name, takes, ratio, g) in enumerate(layers):
            real = rec(name, i + 1 + k, ratio * rng.uniform(0.95, 1.05), takes)
            if w == "fists":
                real = lp(real, 3500)
            parts.append(norm(real) * g)
        if w == "kusarigama":
            parts.append(at(chain_rattle(rng, 0.22, 1.25, 2) * 0.3, 0.03))
        return mix(*parts)
    return fn


def make_clash_synth(w):
    base, ratios, decays, d = WEAPONS[w]["clash"]

    def fn(rng, i):
        if w in ("staff", "bow", "magic"):
            f = base * rng.uniform(0.92, 1.08)
            wood = modal(0.25, [f, f * 2.6, f * 4.1, f * 6.3], [40, 50, 70, 90], [1, 0.6, 0.35, 0.2], rng)
            return reverb(mix(wood * 1.5, crack(rng, 0.03, 1500, 150) * 0.8, body_thump(rng, 0.15, 220, 90, 35, 25) * 0.4), 0.5, 0.1, rng)
        if w == "fists":
            x = mix(body_thump(rng, 0.2, 210, 80, 32, 22), bp(noise(0.08, rng), 600, 3500) * expenv(0.08, 45) * 0.8)
            return reverb(x, 0.4, 0.08, rng)
        b = base * rng.uniform(0.96, 1.04)
        x = metal(rng, d, b, ratios, decays, [1, 0.7, 0.5, 0.35, 0.2][: len(ratios)], 0.7, 0.35)
        if w in ("greatsword", "hammer"):
            x = mix(x, body_thump(rng, 0.35, 120 if w == "hammer" else 140, 50, 22, 12) * (1.0 if w == "hammer" else 0.7))
        if w == "spear":
            # 나무 자루가 '딱' 하고 받는다
            wood = modal(0.2, [430 * rng.uniform(0.95, 1.05), 1100, 1750], [35, 45, 60], [1, 0.5, 0.3], rng)
            x = mix(wood * 1.4, x * 0.6, crack(rng, 0.03, 1200, 140) * 0.6)
        if w == "daggers":
            x = mix(x, body_thump(rng, 0.1, 300, 150, 40, 40) * 0.2)
        return reverb(x, 0.6, 0.12, rng)
    return fn


# 맞았을 때 밑에 까는 진짜 '퍽' 녹음: (이름, 녹음 수, 높낮이, 녹음 크기, 합성 크기)
REAL_HIT = {
    "sword": ("FGHTImpt_PunchRegular_OS", 6, 1.0, 0.8, 0.8),
    "greatsword": ("FGHTImpt_PunchHarder_OS", 4, 0.85, 1.0, 0.7),
    "daggers": ("FGHTImpt_PunchRegular_OS", 6, 1.15, 0.7, 0.8),
    "spear": ("FGHTImpt_PunchRegular_OS", 6, 1.05, 0.8, 0.8),
    "staff": ("FGHTImpt_PunchHarder_OS", 4, 1.0, 1.0, 0.6),
    "shuriken": ("FGHTImpt_PunchRegular_OS", 6, 1.2, 0.6, 0.8),
    "fists": ("FGHTImpt_PunchRegular_OS", 6, 1.0, 1.0, 0.35),
    "kusarigama": ("FGHTImpt_PunchRegular_OS", 6, 1.05, 0.8, 0.8),
    "hammer": ("FGHTImpt_PunchHarder_OS", 4, 0.78, 1.0, 0.7),
    "pistol": ("FGHTImpt_Kick_OS", 5, 1.1, 0.9, 0.6),
    "magic": ("FGHTImpt_Kick_OS", 5, 1.0, 0.9, 0.6),
    "bow": ("FGHTImpt_Kick_OS", 5, 1.05, 0.9, 0.6),
}


# 날붙이로 맞을 때 더하는 '베이는' 소리 (Kenney RPG Audio)
BLADE_HIT = {"sword": ("knifeSlice", 0.9), "greatsword": ("chop", 0.8), "daggers": ("knifeSlice", 1.1),
             "spear": ("knifeSlice", 0.95), "kusarigama": ("knifeSlice", 1.0), "shuriken": ("knifeSlice2", 1.2)}


def make_hit(w):
    synth = make_hit_synth(w)

    def fn(rng, i):
        name, takes, ratio, g, sg_ = REAL_HIT[w]
        real = norm(rec(name, i + 1 + (3 if takes > 3 and w in ("daggers", "shuriken") else 0), ratio * rng.uniform(0.96, 1.04), takes))
        x = mix(real * g, norm(synth(rng, i)) * sg_ * 0.5)
        # 날붙이는 진짜 '베이는' 소리, 둔기는 묵직한 '퍽' 을 더한다
        if w in BLADE_HIT:
            rname, rr = BLADE_HIT[w]
            x = mix(x, norm(vs(ken(rname if i % 2 == 0 or rname == "chop" else "knifeSlice2"), rr * rng.uniform(0.96, 1.04))) * 0.7)
        else:
            x = mix(x, norm(kn("impactPunch_heavy" if w in ("hammer", "staff", "fists") else "impactPunch_medium", i + 1,
                                0.85 if w == "hammer" else 1.0)) * 0.6)
        if w == "fists" and i == 2:
            x = mix(x, norm(rec("FGHTImpt_Kick_OS", 2, 1.0)) * 0.5)
        return x
    return fn


def make_hit_synth(w):
    def fn(rng, i):
        if w == "greatsword":
            x = body_thump(rng, 0.45, 130, 38, 20, 9) * 1.2
            x = mix(x, lp(noise(0.25, rng), 3000) * expenv(0.25, 18) * 0.9, crack(rng, 0.06, 1500, 70) * 0.7)
            x = drive(x, 2.5)
        elif w == "daggers":
            x = body_thump(rng, 0.18, 260, 90, 40, 26) * 0.7
            x = mix(x, crack(rng, 0.03, 3500, 180), at(crack(rng, 0.03, 3000, 200) * 0.5, 0.05 if i == 1 else 0.0))
        elif w == "staff":
            # 나무로 후려치는 '퍽!'
            x = body_thump(rng, 0.32, 170, 50, 26, 13) * 1.1
            x = mix(x, modal(0.12, [520 * rng.uniform(0.9, 1.1), 1350], [45, 60], [0.7, 0.35], rng), crack(rng, 0.04, 1800, 120) * 0.7)
        elif w == "shuriken":
            x = body_thump(rng, 0.15, 280, 110, 45, 30) * 0.6
            x = mix(x, crack(rng, 0.025, 4200, 220), bp(noise(0.06, rng), 3000, 8000) * expenv(0.06, 60) * 0.5)
        elif w == "fists":
            # 주먹이 꽂히는 둔탁한 '퍽' + 살갗 치는 '찰싹'
            x = drive(body_thump(rng, 0.3, 160, 45, 24, 12) * 1.3, 2.0)
            x = mix(x, bp(noise(0.05, rng), 1200, 6000) * expenv(0.05, 70) * 0.9, crack(rng, 0.03, 2200, 160) * 0.4)
        elif w == "hammer":
            # 쇠망치가 꽂히는 둔탁한 '쿵!'
            x = drive(body_thump(rng, 0.5, 110, 34, 18, 8) * 1.4, 2.6)
            x = mix(x, lp(noise(0.3, rng), 2200) * expenv(0.3, 16) * 0.8, crack(rng, 0.05, 1200, 60) * 0.6)
        elif w == "pistol":
            x = body_thump(rng, 0.2, 230, 80, 36, 22) * 0.8
            x = mix(x, crack(rng, 0.03, 2600, 180) * 0.7)
        elif w == "magic":
            x = body_thump(rng, 0.26, 180, 60, 28, 15) * 0.9
            x = mix(x, modal(0.12, [540 * rng.uniform(0.9, 1.1), 1400], [45, 60], [0.6, 0.3], rng), crack(rng, 0.04, 1700, 120) * 0.5)
        elif w == "bow":
            x = body_thump(rng, 0.22, 190, 60, 30, 18) * 0.9
            x = mix(x, modal(0.1, [560 * rng.uniform(0.9, 1.1), 1500], [50, 65], [0.6, 0.3], rng), crack(rng, 0.03, 1900, 130) * 0.5)
        elif w == "spear":
            x = body_thump(rng, 0.26, 200, 60, 30, 16)
            x = mix(x, modal(0.1, [380, 980], [50, 60], [0.6, 0.3], rng), bp(noise(0.1, rng), 2500, 7000) * expenv(0.1, 40) * 0.6)
        else:
            x = body_thump(rng, 0.3, 180, 55, 28, 14)
            slice_ = svf(noise(0.14, rng), np.linspace(6500, 2500, n_of(0.14)), 2.0) * ad(0.14, 0.003, 22)
            x = mix(x, slice_ * 0.9, crack(rng, 0.05, 2500, 120) * 0.6)
        return reverb(x, 0.35, 0.08, rng)
    return fn


# ------------------------------------------------------------------
# 목록 만들기
# ------------------------------------------------------------------

def build():
    for w in WEAPONS:
        add(f"swing_{w}", make_swing(w, False), 3, vol=-4.0)
        add(f"swing_{w}_heavy", make_swing(w, True), 2, vol=-2.0)
        add(f"clash_{w}", make_clash(w), 3, vol=-3.0)
        add(f"hit_{w}", make_hit(w), 3, vol=-1.0)

    # 크게 맞음 (넘어질 때): 낮게 '쿵'
    add("hit_big", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.85 + 0.08 * i)),
                                           norm(rec("FGHTImpt_PunchHarder_OS", 4 - i, 0.7)) * 0.6,
                                           norm(drive(mix(body_thump(r, 0.7, 120, 32, 14, 6) * 1.3,
                                                          crack(r, 0.08, 1800, 60),
                                                          lp(noise(0.4, r), 2200) * expenv(0.4, 12) * 0.6), 2.0)) * 0.55), 0.8, 0.14, r),
        2, vol=0.0)
    # 내가 맞았을 때 (화면 안에서 들리는 둔탁한 소리 + 귀가 살짝 울림)
    # 내 몸에 맞은 소리라 귀 가까이서 먹먹하게 (진짜 '퍽' 을 낮은 쪽만 남김)
    add("hurt", lambda r, i: mix(norm(lp(rec("FGHTImpt_PunchHarder_OS", i + 1, 0.9), 1400)) * 1.1,
                                 lp(body_thump(r, 0.4, 150, 40, 20, 10), 900) * 0.6,
                                 lp(noise(0.15, r), 600) * expenv(0.15, 30) * 0.5), 3, vol=-2.0)

    # 튕겨내기: 맑고 길게 '챙~' + 칼날이 미끄러지는 '쉬잉'
    # 완벽한 회피: 시간이 느려지는 '우우웅' (거꾸로 빨려 드는 소리)
    add("perfect_dodge", lambda r, i: reverb(mix(norm(rec("SWSH_Swoosh_OS", 3, 0.75))[::-1] * 0.8, whoosh(r, 0.5, 300, 3500, 3500, 1.0, 0.92) * 0.4,
                                                 at(norm(rec("WHSH_WhooshMedium_OS", 1, 0.6)) * 0.6, 0.4)), 1.4, 0.35, r),
        1, vol=-2.0)
    # 막기가 깨짐: 쇠 부딪힘 + 와장창 + 쿵
    add("guard_break", lambda r, i: reverb(mix(norm(rec("METLImpt_MetalHitSurface_OS", 4 if i == 0 else 2, 0.8)) * 1.6,
                                               norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.8)) * 1.2,
                                               metal(r, 0.9, 700, [1, 2.21, 3.45, 4.9], [6, 9, 13, 18], [1, .7, .5, .3], 1.0),
                                               rubble(r, 0.3, 50, 12, 1500, 9000) * 1.2,
                                               drive(body_thump(r, 0.6, 110, 35, 14, 7), 2.0) * 1.2), 0.9, 0.2, r),
        2, vol=0.0)
    # 막는 방향을 바꿀 때 칼이 살짝 스치는 소리
    add("guard_shift", lambda r, i: mix(norm(seg(hp(rec("WEAPSwrd_SwordScrape_OS", i + 1, 1.5), 2000), 0.0, 0.16, 0.002, 0.08)) * 0.7,
                                        modal(0.15, [3100, 4700], [30, 40], [.3, .15], r) * 0.4), 2, vol=-17.0)
    # 속임수: 휙 하다 뚝 끊김
    add("feint", lambda r, i: mix(norm(seg(rec("WHSH_WhooshSmall_OS", i + 1, 1.1), 0.0, 0.11, 0.002, 0.03)), whoosh(r, 0.12, 700, 2200, 2200, 1.3, 0.85) * 0.3, at(crack(r, 0.03, 1800, 150) * 0.3, 0.1)), 2, vol=-6.0)
    # 잡기: 옷자락 붙잡는 소리 + 툭
    add("grab", lambda r, i: mix(norm(rec("CLOTHMvmt_ClothingMovement_OS", i + 1, 1.3)) * 0.8,
                                 norm(rec("FGHTImpt_PunchRegular_OS", i + 3, 1.2)) * 0.6,
                                 *(at(bp(noise(0.07, r), 700, 3500) * ad(0.07, 0.005, 40) * (1 - j * 0.25) * 0.4, j * 0.045) for j in range(3)),
                                 body_thump(r, 0.2, 140, 70, 30, 22) * 0.7), 2, vol=-2.0)
    add("grab_whoosh", lambda r, i: mix(norm(rec("WHSH_WhooshMedium_OS", i + 1, 0.85)), whoosh(r, 0.2, 400, 1500, 500, 1.0, 0.5) * 0.3, at(bp(noise(0.06, r), 900, 3000) * expenv(0.06, 50), 0.12) * 0.6), 2, vol=-5.0)
    add("grab_clash", lambda r, i: mix(norm(rec("FGHTImpt_PunchHarder_OS", 2, 0.9)), at(norm(rec("CLOTHMvmt_MovementWithGear_OS", 2, 1.2)) * 0.5, 0.02),
                                       body_thump(r, 0.25, 150, 60, 25, 16) * 0.5, at(body_thump(r, 0.25, 130, 55, 25, 16), 0.04),
                                       bp(noise(0.15, r), 800, 3000) * expenv(0.15, 25) * 0.6), 1, vol=-2.0)
    # 던지기: 무겁게 '후웅'
    add("throw", lambda r, i: mix(align(norm(rec("SWSH_Swoosh_OS", i + 2, 0.7)), 0.18), norm(rec("CLOTHMvmt_MovementWithGear_OS", i + 3, 1.0)) * 0.4,
                                  whoosh(r, 0.55, 180, 900, 250, 0.9, 0.35) * 0.4, sweep_sine(0.5, 60, 110) * bell(0.5, 0.35) * 0.5), 2, vol=-1.0)
    # 벽꽝: 크게 쾅 + 돌가루 우르르
    add("wall_slam", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.68 + 0.06 * i)) * 1.3,
                                             norm(rec("WOODImpt_LargeWoodDrop_OS", 1, 0.9)) * 0.8,
                                             drive(body_thump(r, 0.9, 100, 28, 12, 5) * 1.5, 2.5),
                                             lp(noise(0.5, r), 2500) * expenv(0.5, 9) * 0.9,
                                             at(rubble(r, 0.9, 70, 4, 250, 3000) * 0.9, 0.03)), 1.2, 0.22, r),
        2, vol=1.0)
    # 차지 끝 (칼이 번쩍)

    # 상대가 공격을 준비하는 신호 (색과 짝: 주황=약, 빨강=강, 보라=잡기, 금빛=필살기)

    # 필살기

    def whirl(r, i):
        d = 0.75
        fc = 700 + 2200 * np.abs(np.sin(np.linspace(0, 2 * np.pi, n_of(d))))
        x = svf(noise(d, r), fc, 1.4) * bell(d, 0.5, 0.7)
        x += sweep_sine(d, 900, 1500) * np.abs(np.sin(np.linspace(0, 2 * np.pi, n_of(d)))) * 0.08
        x = mix(norm(x) * 0.5, norm(rec("SWSH_Swoosh_OS", 2, 0.75)) * 0.8, at(norm(rec("SWSH_Swoosh_OS", 5, 0.7)) * 0.7, 0.3))
        return reverb(x, 0.8, 0.2, r)
    add("sp_whirl", whirl, 1, vol=0.0)
    add("sp_quake", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.55)) * 1.2,
                                            norm(rec("WOODImpt_LargeWoodDrop_OS", 1, 0.6)) * 0.8,
                                            drive(body_thump(r, 1.6, 90, 24, 6, 2.6) * 1.6, 3.0),
                                            lp(noise(1.2, r), 1800) * expenv(1.2, 4) * 0.8,
                                            at(rubble(r, 1.6, 140, 2.5, 200, 2800) * 1.2, 0.05),
                                            metal(r, 1.0, 520, [1, 2.2, 3.4], [5, 8, 12], [1, .5, .3], 0.5) * 0.4), 1.8, 0.3, r), 1, vol=2.0)

    def shadow(r, i):
        rev = mix(norm(rec("WHSH_WhooshMedium_OS", 2, 1.1))[::-1] * 0.8, whoosh(r, 0.35, 300, 4000, 4000, 1.2, 0.95) * 0.4)
        return reverb(mix(rev, at(norm(ken("knifeSlice")) * 0.8, 0.3), at(norm(kn("impactPunch_medium", 2)) * 0.6, 0.33)), 0.9, 0.3, r)
    add("sp_shadow", shadow, 1, vol=-1.0)
    add("sp_rush", lambda r, i: reverb(mix(norm(rec("SWSH_Swoosh_OS", 3, 0.6)) * 1.0, norm(rec("CLOTHMvmt_MovementWithGear_OS", 4, 1.0)) * 0.4,
                                           whoosh(r, 0.9, 250, 2400, 600, 0.8, 0.25) * 0.6,
                                           lp(noise(0.9, r), 400) * bell(0.9, 0.3, 1) * 0.7,
                                           sweep_sine(0.9, 90, 60) * bell(0.9, 0.2, 1) * 0.4), 0.9, 0.25, r), 1, vol=0.0)

    # 새 무기 필살기
    def flurry(r, i):
        parts = [at(mix(norm(rec("WHSH_WhooshSmall_OS", j + 1, 0.95 + 0.04 * j, 3)) * 0.8, whoosh(r, 0.18, 400, 1700, 600, 1.0, 0.45) * 0.3) * (0.7 + 0.06 * j), j * 0.12) for j in range(6)]
        parts.append(at(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.95)), body_thump(r, 0.4, 150, 45, 22, 10) * 0.4), 0.66))
        return reverb(mix(*parts), 0.8, 0.2, r)
    add("sp_flurry", flurry, 1, vol=0.0)

    def storm(r, i):
        parts = []
        for j in range(8):
            d = 0.22
            spin = 0.6 + 0.4 * np.abs(np.sin(2 * np.pi * (38 + j * 3) * T(d)))
            parts.append(at(bp(noise(d, r), 2500, 9000) * spin * ad(d, 0.01, 12) * 0.6, j * 0.06))
        parts.append(svf(noise(0.8, r), np.geomspace(800, 6000, n_of(0.8)), 2.0) * bell(0.8, 0.3, 1.2) * 0.4)
        return reverb(mix(*parts), 0.9, 0.25, r)
    add("sp_storm", storm, 1, vol=-1.0)

    def takedown(r, i):
        grab = mix(*(at(bp(noise(0.07, r), 700, 3500) * ad(0.07, 0.005, 40) * (1 - j * 0.25), j * 0.04) for j in range(3)))
        swing = at(whoosh(r, 0.35, 200, 1200, 300, 0.9, 0.3), 0.08)
        slam = at(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.7)) * 1.2, drive(body_thump(r, 0.8, 110, 30, 14, 6) * 1.5, 2.5) * 0.5), 0.36)
        grab = mix(grab * 0.5, norm(rec("CLOTHMvmt_MovementWithGear_OS", 1, 1.1)) * 0.8)
        dust = at(lp(noise(0.5, r), 2200) * expenv(0.5, 10) * 0.7, 0.37)
        return reverb(mix(grab, swing, slam, dust), 1.0, 0.2, r)
    add("sp_takedown", takedown, 1, vol=1.0)

    # 사슬낫 낚아채기: 사슬이 '촤라락' 뻗어 나갔다가 '척' 감기고, 낫이 '쉭'
    def yank(r, i):
        out = svf(noise(0.3, r), np.geomspace(1200, 7000, n_of(0.3)), 2.2) * bell(0.3, 0.3, 1.2) * 0.6
        links = at(chain_rattle(r, 0.4, 1.3, 1) * 1.4, 0.02)
        catch = at(mix(body_thump(r, 0.25, 180, 70, 30, 20) * 0.8, crack(r, 0.03, 2600, 140) * 0.6), 0.16)
        slash = at(whoosh(r, 0.22, 900, 4000, 1500, 1.5, 0.45) * 0.9, 0.3)
        return reverb(mix(out, links * 0.6, catch, slash), 0.8, 0.2, r)
    add("sp_yank", yank, 1, vol=0.0)

    # 활: 시위를 놓는 '퉁', 박히는 '탁', 맞는 '퍽', 유도 화살은 하늘로 '슈슈슉'
    def release(r, i):
        f = 140 * r.uniform(0.9, 1.1)
        # 시위가 '퉁' (울림은 짧고 낮게: 길게 울면 띵~ 하는 전자음처럼 들린다) + 진짜 휙 + 활대 삐걱
        twang = lp(modal(0.18, [f, f * 2.0], [30, 45], [1, 0.3], r), 900)
        air = norm(rec("WHSH_WhooshSmall_OS", i + 1, 1.4, 3)) * 0.8
        creak = norm(seg(vs(ken("creak1"), 1.6), 0.0, 0.12, 0.002, 0.05)) * 0.25
        return mix(twang * 0.7, air, creak, crack(r, 0.02, 1400, 200) * 0.3)
    add("arrow_release", release, 3, vol=-4.0)
    add("arrow_hit", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchRegular_OS", i + 2, 1.15)) * 1.1, body_thump(r, 0.22, 240, 80, 38, 24) * 0.4, crack(r, 0.03, 3000, 200) * 0.7,
                                             bp(noise(0.05, r), 2000, 6000) * expenv(0.05, 60) * 0.4), 0.3, 0.06, r), 2, vol=-2.0)

    def volley(r, i):
        parts = [at(release(r, j) * 0.6, j * 0.1) for j in range(5)]
        parts.append(svf(noise(0.9, r), np.geomspace(600, 7000, n_of(0.9)), 2.0) * bell(0.9, 0.4, 1.2) * 0.45)
        return reverb(mix(*parts), 1.2, 0.3, r)
    add("sp_volley", volley, 1, vol=-1.0)

    # 수리검: 던질 때 '휘리릭' (빙글빙글 도는 소리), 꽂힐 때 '탁', 맞을 때 '퍽'
    def sh_throw(r, i):
        d = 0.32
        spin = 0.5 + 0.5 * np.abs(np.sin(2 * np.pi * (30 + 4 * i) * T(d)))
        x = bp(noise(d, r), 2200, 8000) * spin * ad(d, 0.006, 9) * 0.9
        return mix(x, whoosh(r, 0.12, 1500, 5000, 2500, 1.6, 0.3) * 0.6)
    add("shuriken_throw", sh_throw, 3, vol=-5.0)
    add("shuriken_hit", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchRegular_OS", i + 4, 1.2)) * 1.0, body_thump(r, 0.2, 260, 90, 40, 26) * 0.4, crack(r, 0.03, 3800, 200) * 0.8,
                                                bp(noise(0.06, r), 2500, 7000) * expenv(0.06, 55) * 0.5), 0.3, 0.06, r), 2, vol=-3.0)

    # 망치: 땅을 내리찍는 '쿵' + 돌가루
    add("slam", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.6 + 0.05 * i)) * 1.2,
                                        norm(rec("METLImpt_HammerAnvil_OS", 1, 0.55)) * 0.35,
                                        drive(body_thump(r, 0.9, 95, 26, 9, 4) * 1.5, 2.6),
                                        at(rubble(r, 0.7, 90, 4, 250, 3000) * 0.9, 0.02),
                                        metal(r, 0.5, 430, [1, 2.05, 3.1], [6, 9, 13], [1, .5, .3], 0.6) * 0.35), 1.1, 0.22, r), 2, vol=0.0)

    # 권총: 쏘는 '탕!', 장전 '철컥', 총알이 맞는 '퍽', 튕기는 '피융'
    def gun_shot(r, i):
        d = 0.45
        blast = drive(lp(noise(d, r), 4500) * ad(d, 0.0008, 26) * 1.6, 2.2)
        crackx = crack(r, 0.03, 3200 * r.uniform(0.9, 1.1), 260) * 1.2
        boom = body_thump(r, 0.3, 160, 55, 30, 18) * 0.9
        mech = at(modal(0.08, [2900, 4600], [70, 90], [0.4, 0.2], r), 0.002)
        # 탄피가 돌바닥에 떨어지는 진짜 소리
        shell = at(norm(rec("BLLTShel_ShellCasingConcrete_OS", i + 1, 1.0)) * 0.12, 0.28)
        return mix(reverb(mix(blast, crackx, boom, mech), 0.9, 0.22, r), shell)
    add("gun_shot", gun_shot, 3, vol=-3.0)
    add("bullet_hit", lambda r, i: reverb(mix(norm(rec("FGHTImpt_Kick_OS", i + 1, 1.2)) * 1.0, body_thump(r, 0.2, 230, 80, 38, 24) * 0.4, crack(r, 0.03, 3400, 220) * 0.8,
                                              bp(noise(0.05, r), 2500, 7000) * expenv(0.05, 60) * 0.4), 0.3, 0.06, r), 2, vol=-3.0)

    # 마법: 구슬을 쏘는 '슈웅', 맞는 '파삭', 낙뢰 경고 '지지직', 낙뢰 '콰광'

    def bolt_warn(r, i):
        d = 0.8
        buzz = lp(np.sign(np.sin(2 * np.pi * np.cumsum(90 + 60 * r.uniform(-1, 1, n_of(d))) / SR)), 2500) * 0.25
        crackle = bp(noise(d, r), 2500, 9000) * (0.3 + 0.7 * (r.uniform(0, 1, n_of(d)) > 0.985)) * 0.5
        return reverb((buzz + crackle) * bell(d, 0.85, 1.0) * np.linspace(0.4, 1.0, n_of(d)), 0.6, 0.2, r)
    add("bolt_warn", bolt_warn, 1, vol=-6.0)
    add("bolt_strike", lambda r, i: reverb(mix(drive(crack(r, 0.06, 2400, 40) * 2.0, 2.0),
                                               drive(body_thump(r, 1.2, 80, 24, 7, 2.5) * 1.5, 2.4),
                                               lp(noise(1.4, r), 1400) * expenv(1.4, 3.5) * 0.9), 1.8, 0.35, r), 1, vol=1.0)

    # 이동
    def step(r, i):
        # 진짜 신발이 돌바닥을 딛는 소리 (뛰는 발 5개 + 걷는 발 5개를 번갈아)
        kind = "FEETHmn_ShoeConcreteRun_OS" if i < 5 else "FEETHmn_ShoeConcreteWalk_OS"
        x = rec(kind, i % 5 + 1)
        return lp(seg(x, 0.0, 0.2, 0.001, 0.06), 6000)
    add("step", step, 10, vol=-15.0)
    add("land", lambda r, i: mix(norm(rec("FEETHmn_ShoeConcreteLand_OS", i + 1)) * 1.0, body_thump(r, 0.25, 140, 60, 30, 18) * 0.4, crack(r, 0.05, 2500, 90) * 0.4, bp(noise(0.12, r), 400, 2500) * expenv(0.12, 30) * 0.5), 2, vol=-7.0)
    add("land_hard", lambda r, i: reverb(mix(norm(rec("FEETHmn_ShoeConcreteLand_OS", i + 1, 0.85)) * 1.0,
                                             norm(lp(rec("FGHTImpt_PunchHarder_OS", i + 3, 0.7), 2500)) * 0.6,
                                             0.6 * drive(body_thump(r, 0.5, 120, 40, 18, 9) * 1.3, 1.6), crack(r, 0.06, 2000, 70) * 0.5,
                                             at(rubble(r, 0.3, 25, 10, 400, 3000) * 0.5, 0.02)), 0.6, 0.12, r), 2, vol=-2.0)
    add("jump", lambda r, i: mix(norm(seg(rec("CLOTHMvmt_ClothingMovement_OS", i + 1, 1.2), 0.0, 0.3, 0.003, 0.1)) * 0.6, whoosh(r, 0.16, 400, 1400, 600, 1.0, 0.35) * 0.3, body_thump(r, 0.1, 150, 90, 40, 40) * 0.35), 2, vol=-11.0)
    add("double_jump", lambda r, i: mix(norm(rec("WHSH_WhooshMedium_OS", 2, 0.9)) * 0.8, norm(seg(rec("CLOTHMvmt_ClothingMovement_OS", 3, 1.2), 0.0, 0.3, 0.003, 0.1)) * 0.4, whoosh(r, 0.28, 300, 2400, 1800, 0.9, 0.3) * 0.4, sweep_sine(0.28, 900, 1800) * ad(0.28, 0.01, 12) * 0.08), 1, vol=-8.0)
    add("dash", lambda r, i: mix(norm(rec("WHSH_WhooshMedium_OS", i + 1, 0.85)) * 1.0, norm(seg(rec("CLOTHMvmt_MovementWithGear_OS", i + 1, 1.3), 0.0, 0.3, 0.003, 0.1)) * 0.35,
                                 whoosh(r, 0.24, 350 * (1 + i * .08), 2000, 600, 1.0, 0.3) * 0.4, body_thump(r, 0.12, 120, 60, 35, 30) * 0.3), 3, vol=-6.0)
    add("climb", lambda r, i: mix(norm(rec("CLOTHMvmt_MovementWithGear_OS", i + 2, 1.15)) * 0.8, 0.4 * bp(noise(0.3, r), 900, 4500) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 24 * T(0.3)))) * bell(0.3, 0.2, 1) * 0.7,
                                 body_thump(r, 0.1, 160, 80, 40, 40) * 0.3), 2, vol=-11.0)
    add("wall_kick", lambda r, i: mix(norm(rec("FEETHmn_ShoeConcreteRun_OS", i + 2, 0.9)) * 1.0, body_thump(r, 0.15, 170, 80, 35, 30) * 0.4, crack(r, 0.04, 2500, 120) * 0.4,
                                      at(whoosh(r, 0.2, 400, 1600, 600, 1.0, 0.3) * 0.6, 0.02)), 2, vol=-8.0)
    add("hang", lambda r, i: mix(norm(rec("CLOTHMvmt_MovementWithGear_OS", 2, 1.2)) * 0.7, crack(r, 0.05, 1500, 120) * 0.4, body_thump(r, 0.12, 200, 90, 40, 35) * 0.5), 1, vol=-9.0)
    add("mantle", lambda r, i: mix(norm(rec("CLOTHMvmt_ClothingMovement_OS", 4, 1.0)) * 0.8, norm(rec("FEETHmn_ShoeConcreteLand_OS", 2, 1.1)) * 0.5, 0.4 * bp(noise(0.25, r), 600, 3000) * bell(0.25, 0.3, 1) * 0.6, body_thump(r, 0.12, 150, 80, 40, 35) * 0.4), 1, vol=-10.0)

    def zip_loop(r, i):
        # 도르래가 줄을 타는 '지이잉' (1초에 정확히 맞게 돌아서 이어 붙여도 티가 안 난다)
        d = 1.0
        t = T(d)
        x = np.zeros_like(t)
        for f, a in ((180, 0.5), (361, 0.3), (543, 0.2), (1210, 0.1)):
            x += np.sin(2 * np.pi * f * t) * a
        x *= 0.7 + 0.3 * np.sin(2 * np.pi * 22 * t)
        nz = bp(noise(d + 0.2, r), 1500, 6000)
        cyc = nz[: n_of(d)].copy()
        xf = n_of(0.1)
        cyc[:xf] = cyc[:xf] * np.linspace(0, 1, xf) + nz[n_of(d):n_of(d) + xf] * np.linspace(1, 0, xf)
        return x * 0.6 + cyc * 0.35
    SOUNDS_LOOP.append("zip_loop")
    add_loop("zip_loop", zip_loop, vol=-12.0)

    def swing_wind(r, i):
        # 웹스윙 중 귀를 스치는 바람 (빠를수록 크게 — 크기는 게임에서 정한다). 1.5초를 이어 붙여도 티가 안 나게 끝을 처음에 겹친다
        d, xf = 1.5, 0.3
        x = lp(hp(noise(d + xf, r), 250), 2200) + bp(noise(d + xf, r), 1500, 4500) * 0.25
        x *= 0.8 + 0.2 * np.sin(2 * np.pi * np.arange(n_of(d + xf)) / SR / (d / 2))
        body = x[:n_of(d)].copy()
        a = np.linspace(0, 1, n_of(xf))
        body[:n_of(xf)] = body[:n_of(xf)] * np.sqrt(a) + x[n_of(d):] * np.sqrt(1 - a)
        return body
    add_loop("swing_wind", swing_wind, vol=-10.0)

    add("plunge_dive", lambda r, i: mix(svf(noise(0.55, r), np.linspace(500, 3500, n_of(0.55)), 1.0) * bell(0.55, 0.9, 1.2),
                                        norm(rec("SWSH_Swoosh_OS", 5, 0.7)) * 0.5), 1, vol=-4.0)
    add("plunge_impact", lambda r, i: reverb(mix(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.62 + 0.06 * i)) * 1.2,
                                                 norm(rec("FEETHmn_ShoeConcreteLand_OS", i + 1, 0.7)) * 0.6,
                                                 drive(body_thump(r, 1.0, 110, 28, 10, 4) * 1.5, 2.5),
                                                 metal(r, 0.6, 620, [1, 2.3, 3.6], [8, 12, 16], [1, .5, .3], 0.6) * 0.5,
                                                 at(rubble(r, 0.8, 80, 4, 250, 3000), 0.03)), 1.2, 0.25, r), 2, vol=1.0)
    add("grapple", lambda r, i: mix(at(chain_rattle(r, 0.25, 1.4, 2) * 0.5, 0.0), svf(noise(0.22, r), np.linspace(6000, 900, n_of(0.22)), 2.0) * ad(0.22, 0.005, 9),
                                    at(metal(r, 0.2, 1500, [1, 2.7], [25, 35], [.4, .2], 0.2), 0.18)), 1, vol=-5.0)
    # 특수 스킬 연출 (2026-12-02): 되감기, 시간 감속, 질주 모드, 분신, 반사 방벽, 표식
    add("sprint_off", lambda r, i: mix(lp(np.sin(2 * np.pi * np.cumsum(np.geomspace(240, 60, n_of(0.5))) / SR), 900) * ad(0.5, 0.01, 6) * 0.45,
                                       whoosh(r, 0.4, 2500, 600, 300, 1.0, 0.2) * 0.5), 1, vol=-7.0)
    add("fall_void", lambda r, i: reverb(svf(noise(1.4, r), np.linspace(2500, 250, n_of(1.4)), 0.9) * bell(1.4, 0.2, 1), 1.5, 0.4, r), 1, vol=-4.0)

    # 경기장
    def floor_warn(r, i):
        d = 1.9
        rum = lp(noise(d, r), 130, 4) * 3.0 * bell(d, 0.5, 0.7)
        cr = rubble(r, d, 30, 6, 600, 5000) * 0.6
        horn = np.zeros(n_of(d))
        for k in range(3):
            hd = 0.32
            h = lp(saw(220, hd, 30) + saw(233, hd, 30), 1400) * bell(hd, 0.15, 0.6) * 0.35
            s = n_of(k * 0.45)
            horn[s:s + len(h)] += h
        return reverb(mix(rum, cr, horn), 1.0, 0.25, r)
    add("floor_warn", floor_warn, 1, vol=-3.0)
    arena_sounds.register(add)   # 열차 기적, 시계탑 종 (E, F 맵)
    add("floor_collapse", lambda r, i: reverb(mix(drive(lp(noise(3.0, r), 200, 4) * 4.0, 1.5) * bell(3.0, 0.1, 0.8),
                                                  rubble(r, 2.6, 400, 1.2, 200, 3500) * 1.3,
                                                  body_thump(r, 1.2, 80, 25, 6, 3) * 1.0), 1.8, 0.3, r), 1, vol=0.0)
    add("pillar_crack", lambda r, i: mix(crack(r, 0.08, 1200, 50) * 1.2, rubble(r, 0.25, 20, 12, 500, 4000) * 0.8, body_thump(r, 0.25, 120, 50, 25, 14) * 0.6), 2, vol=-3.0)
    add("pillar_break", lambda r, i: reverb(mix(drive(body_thump(r, 0.9, 90, 30, 10, 4) * 1.4, 2.0), rubble(r, 1.4, 180, 2.0, 200, 3500) * 1.3,
                                                crack(r, 0.1, 900, 40)), 1.4, 0.25, r), 1, vol=0.0)
    add("dummy_fall", lambda r, i: mix(norm(rec("WOODImpt_LargeWoodDrop_OS", 1, 1.0)) * 1.2, body_thump(r, 0.5, 110, 45, 14, 8) * 0.5, modal(0.3, [240, 610], [20, 30], [.6, .3], r), at(body_thump(r, 0.3, 120, 50, 18, 12) * 0.6, 0.18)), 1, vol=-3.0)

    # 화면(메뉴) 소리
    # 화면 소리: 진짜 나무 버튼 '딸깍' 을 바탕으로 (삐- 하는 전자음 대신)
    add("ui_hover", lambda r, i: seg(rec("UIClick_WoodBack_OS", 1, 1.6), 0.0, 0.07, 0.001, 0.04), 1, vol=-16.0, bus="UI")
    add("ui_click", lambda r, i: seg(rec("UIClick_WoodConfirm_OS", 1, 1.0), 0.0, 0.2, 0.001, 0.06), 1, vol=-9.0, bus="UI")
    add("ui_back", lambda r, i: seg(rec("UIClick_WoodBack_OS", 1, 0.95), 0.0, 0.2, 0.001, 0.06), 1, vol=-10.0, bus="UI")
    add("ui_tick", lambda r, i: seg(rec("UIClick_WoodConfirm_OS", 1, 1.9), 0.0, 0.04, 0.0005, 0.02), 1, vol=-14.0, bus="UI")

    # ------------------------------------------------------------------
    # 띵띵 거리는 전자음 없애기 (2026-12-06, 사용자 요청): 종소리·사인파 대신 진짜 녹음
    # (Kenney Impact Sounds / RPG Audio CC0, Oculus Audio Pack) 으로 만든다.
    # ------------------------------------------------------------------
    # 필살기 준비 완료: 칼을 뽑는 '스릉' + 묵직한 '척'
    add("special_ready", lambda r, i: reverb(mix(norm(ken("drawKnife2")), at(norm(kn("impactPlate_heavy", 1, 0.8)) * 0.5, 0.12)), 0.8, 0.2, r),
        1, vol=-5.0, bus="UI")
    # 필살기 시전 전 모으기: 바람이 빨려 드는 소리 + 옷자락 + 칼 뽑기
    add("special_windup", lambda r, i: reverb(mix(svf(noise(0.7, r), np.geomspace(300, 6000, n_of(0.7)), 2.0) * bell(0.7, 0.92, 1.3) * 0.7,
                                                  norm(rec("CLOTHMvmt_MovementWithGear_OS", 3, 1.0)) * 0.5,
                                                  at(norm(ken("drawKnife1")) * 0.6, 0.35)), 1.0, 0.3, r), 1, vol=-2.0)
    add("charge_ready", lambda r, i: mix(norm(ken("drawKnife3")), norm(ken("metalClick")) * 0.3), 1, vol=-6.0)
    # 차지 중: 활대·가죽이 팽팽해지는 삐걱 (낮게)
    add("charge_hum", lambda r, i: pad_to(lp(norm(seg(vs(ken("creak2"), 0.8), 0.0, 1.0, 0.05, 0.3)), 2500), n_of(1.0)) * bell(1.0, 0.95, 1), 1, vol=-14.0)

    # 상대가 공격을 준비하는 신호: 같은 색끼리 소리 결이 다르게 (약=칼 스치기, 강=무거운 장비, 잡기=가죽, 필살기=칼 뽑기+바람)
    add("warn_light", lambda r, i: mix(norm(seg(ken("drawKnife1"), 0.0, 0.25, 0.002, 0.1)), norm(rec("CLOTHMvmt_ClothingMovement_OS", 2, 1.3)) * 0.4), 1, vol=-6.0)
    add("warn_heavy", lambda r, i: mix(norm(rec("CLOTHMvmt_MovementWithGear_OS", 1, 0.85)), norm(ken("beltHandle1")) * 0.6,
                                       lp(noise(0.5, r), 300) * bell(0.5, 0.8, 1.2) * 0.6), 1, vol=-5.0)
    add("warn_grab", lambda r, i: mix(norm(ken("handleSmallLeather")), norm(rec("CLOTHMvmt_ClothingMovement_OS", 3, 1.1)) * 0.6), 1, vol=-5.0)
    add("warn_special", lambda r, i: reverb(mix(svf(noise(0.9, r), np.linspace(400, 5000, n_of(0.9)), 2.5) * bell(0.9, 0.95, 1.5) * 0.6,
                                                norm(rec("CLOTHMvmt_MovementWithGear_OS", 4, 0.9)) * 0.5,
                                                at(norm(ken("drawKnife2")) * 0.9, 0.25),
                                                at(norm(kn("impactSoft_heavy", 2, 0.6)) * 0.7, 0.7)), 1.6, 0.3, r), 1, vol=-1.0)

    # 아이템: 떨어지는 '툭' + 바람, 주울 때 장비 챙기는 소리
    add("pickup_spawn", lambda r, i: reverb(mix(norm(kn("impactSoft_medium", 1)) * 0.8, svf(noise(0.6, r), np.linspace(4000, 800, n_of(0.6)), 1.5) * bell(0.6, 0.2) * 0.4),
                                            0.8, 0.25, r), 1, vol=-8.0)
    add("pickup_get", lambda r, i: mix(norm(ken("beltHandle2")), at(norm(ken("metalLatch")) * 0.5, 0.08)), 1, vol=-4.0)

    # 경기 시작: 숫자는 큰 나무북 '둥', 시작은 북 + 칼 부딪힘, 끝은 무겁게 '쿵'
    add("countdown", lambda r, i: reverb(mix(norm(kn("impactWood_heavy", 3, 0.6)) * 0.8, lp(drop_sine(0.35, 150, 60, 25), 400) * expenv(0.35, 10) * 0.8),
                                         0.8, 0.2, r), 1, vol=-5.0, bus="UI")
    add("fight", lambda r, i: reverb(mix(drive(body_thump(r, 1.0, 120, 40, 10, 4) * 1.4, 1.8) * 0.7, norm(rec("WEAPSwrd_SwordClash_OS", 1, 0.9)),
                                         norm(kn("impactWood_heavy", 1, 0.55)) * 0.8), 1.8, 0.35, r), 1, vol=-1.0, bus="UI")
    add("ko", lambda r, i: reverb(mix(drive(body_thump(r, 1.4, 90, 26, 8, 3) * 1.5, 2.0) * 0.7, norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.7)),
                                      norm(kn("impactWood_heavy", 4, 0.5)) * 0.7, lp(noise(0.6, r), 1500) * expenv(0.6, 8) * 0.5), 2.2, 0.4, r),
        1, vol=0.0, bus="UI")
    add("ui_confirm", lambda r, i: mix(norm(ken("metalLatch")), norm(rec("UIClick_WoodConfirm_OS", 1, 0.9)) * 0.6), 1, vol=-7.0, bus="UI")

    # 튕겨내기: 진짜 칼 부딪힘 + 쇠 부딪힘 + 칼날 미끄러짐 (합성 쇳소리는 뺐다)
    add("parry", lambda r, i: reverb(mix(norm(rec("WEAPSwrd_SwordClash_OS", 1, 0.92 + 0.05 * i)) * 1.2, norm(kn("impactMetal_heavy", i + 2)) * 0.7,
                                         at(norm(hp(rec("WEAPSwrd_SwordScrape_OS", i + 1, 1.3), 1500)) * 0.3, 0.02)), 1.0, 0.25, r), 2, vol=0.0)

    # 특수 스킬
    add("blink", lambda r, i: reverb(mix(norm(rec("WHSH_WhooshMedium_OS", 1, 1.2)), at(norm(rec("WHSH_WhooshSmall_OS", 2, 0.9))[::-1] * 0.6, 0.0),
                                         at(norm(rec("CLOTHMvmt_ClothingMovement_OS", 1, 1.3)) * 0.4, 0.15)), 0.7, 0.3, r), 1, vol=-4.0)
    add("haste", lambda r, i: reverb(mix(norm(rec("SWSH_Swoosh_OS", 4, 0.9)), norm(rec("CLOTHMvmt_MovementWithGear_OS", 2, 1.2)) * 0.5), 0.9, 0.25, r), 1, vol=-5.0)
    add("iron", lambda r, i: reverb(mix(norm(kn("impactPlate_heavy", 0, 0.75)), at(norm(kn("impactPlate_heavy", 3, 0.7)) * 0.7, 0.09),
                                        norm(ken("clothBelt")) * 0.4), 1.2, 0.25, r), 1, vol=-4.0)

    def rewind(r, i):
        # 거꾸로 감기: 거꾸로 튼 진짜 휙 소리 + 빨라지는 째깍 + 위아래로 떨리는 바람 (종소리는 뺐다)
        d = 0.75
        back = pad_to(norm(rec("SWSH_Swoosh_OS", 2, 0.8))[::-1], n_of(d)) * 0.7
        tape = svf(noise(d, r), 900 + 2600 * np.abs(np.sin(np.linspace(0, 7.5 * np.pi, n_of(d)))) * np.linspace(0.4, 1.0, n_of(d)), 2.2)
        tape = tape * bell(d, 0.6, 1.2) * 0.6
        ticks = np.zeros(n_of(d))
        tt, gap = 0.02, 0.11
        click = norm(ken("metalClick"))[: n_of(0.03)]
        while tt < d - 0.05:
            s0 = n_of(tt)
            ticks[s0:s0 + len(click)] += click[: len(ticks) - s0]
            tt += gap
            gap = max(0.028, gap * 0.8)
        return reverb(mix(back, tape, ticks * 0.35), 0.9, 0.3, r)
    add("rewind", rewind, 1, vol=-3.0)
    add("rewind_end", lambda r, i: reverb(mix(norm(rec("FEETHmn_ShoeConcreteLand_OS", 1)) * 0.8, norm(rec("WHSH_WhooshSmall_OS", 3, 0.8)) * 0.6),
                                          0.8, 0.3, r), 1, vol=-4.0)
    add("time_slow", lambda r, i: reverb(mix(norm(vs(rec("SWSH_Swoosh_OS", 1), 0.45))[::-1] * 0.8, norm(kn("impactSoft_heavy", 4, 0.5)) * 0.6,
                                             lp(noise(0.9, r), 300) * bell(0.9, 0.2, 1) * 0.4), 1.6, 0.4, r), 1, vol=-4.0)
    add("sprint_on", lambda r, i: reverb(mix(drive(lp(noise(0.55, r), 400) * bell(0.55, 0.7, 1.5) * 2.0, 1.5) * 0.4,
                                             norm(rec("SWSH_Swoosh_OS", 6, 0.85)) * 0.8, norm(rec("FEETHmn_ShoeConcreteRun_OS", 1)) * 0.4,
                                             at(norm(rec("FEETHmn_ShoeConcreteRun_OS", 3)) * 0.4, 0.14)), 0.6, 0.2, r), 1, vol=-4.0)
    add("decoy", lambda r, i: reverb(mix(norm(rec("CLOTHMvmt_ClothingMovement_OS", 4, 1.1)) * 0.7, norm(rec("WHSH_WhooshMedium_OS", 3, 1.1)) * 0.6,
                                         norm(kn("impactSoft_medium", 3, 1.2)) * 0.5), 0.9, 0.3, r), 1, vol=-5.0)
    add("reflect", lambda r, i: reverb(mix(norm(kn("impactGlass_heavy", 1, 0.8)) * 0.7, norm(kn("impactPlate_medium", 2, 0.9)) * 0.7,
                                           norm(rec("WHSH_WhooshSmall_OS", 1, 1.2)) * 0.4), 0.9, 0.25, r), 1, vol=-5.0)
    add("mark", lambda r, i: mix(norm(seg(ken("knifeSlice"), 0.0, 0.15, 0.001, 0.05)) * 0.8, norm(kn("impactPlate_light", 1, 1.1)) * 0.6), 1, vol=-6.0)
    add("mark_burst", lambda r, i: reverb(mix(drive(body_thump(r, 0.5, 140, 45, 18, 8) * 1.3, 1.8) * 0.6, norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.9)),
                                              norm(kn("impactPlate_heavy", 2, 0.85)) * 0.6), 1.0, 0.25, r), 1, vol=-3.0)

    # 마법: 진짜 주문 소리 + 바람만 (반짝이는 종소리·사인파는 뺐다)
    def orb_cast(r, i):
        d = 0.5
        air = svf(noise(d, r), np.geomspace(500, 4000, n_of(d)), 2.0) * bell(d, 0.25, 1.4) * 0.6
        spell = norm(seg(vs(oc("MAGSpel_MagicSpell_OS", 1 + i % 2), 1.1 + 0.08 * i), 0.0, 0.55, 0.003, 0.25))
        return reverb(mix(norm(air) * 0.5, spell * 0.8, norm(rec("WHSH_WhooshSmall_OS", i + 1, 0.9)) * 0.4), 0.9, 0.3, r)
    add("orb_cast", orb_cast, 3, vol=-5.0)
    add("orb_hit", lambda r, i: reverb(mix(norm(kn("impactPunch_medium", i + 1)) * 0.8, norm(kn("impactGlass_light", i + 1, 0.9)) * 0.5,
                                           svf(noise(0.3, r), np.geomspace(6000, 900, n_of(0.3)), 2.0) * ad(0.3, 0.003, 12) * 0.5), 0.7, 0.25, r), 2, vol=-3.0)
    add("sp_bolt", lambda r, i: reverb(mix(norm(seg(oc("MAGSpel_MagicSpell_OS", 2), 0.0, 1.2, 0.003, 0.4)) * 0.7,
                                           svf(noise(0.6, r), np.geomspace(300, 7000, n_of(0.6)), 3.0) * bell(0.6, 0.7, 1.3) * 0.5), 1.2, 0.35, r), 1, vol=-2.0)

    # 쇠·나무 물건 소리: 합성 쇳소리 대신 진짜 녹음
    add("zip_attach", lambda r, i: mix(norm(ken("metalLatch")), at(norm(kn("impactMetal_light", 2)) * 0.6, 0.05)), 1, vol=-5.0)
    add("zip_release", lambda r, i: mix(norm(ken("metalClick")) * 0.8, norm(rec("WHSH_WhooshSmall_OS", 2, 0.9)) * 0.6), 1, vol=-7.0)
    add("dummy_hit", lambda r, i: mix(norm(rec("FGHTImpt_PunchRegular_OS", i + 1, 0.95)), norm(kn("impactWood_medium", i + 1, 0.9)) * 0.7), 3, vol=-2.0)
    add("arrow_stick", lambda r, i: mix(norm(kn("impactWood_light", i + 1, 1.2)), norm(rec("WOODImpt_LargeWoodDrop_OS", 1, 2.6 + 0.2 * i)) * 0.4), 2, vol=-5.0)
    add("shuriken_stick", lambda r, i: mix(norm(kn("impactMetal_light", i + 3, 1.2)), norm(kn("impactWood_light", i + 1, 1.3)) * 0.5), 2, vol=-6.0)
    add("reload", lambda r, i: mix(norm(ken("metalLatch")), at(norm(ken("metalClick")) * 0.8, 0.16)), 1, vol=-6.0)
    add("bullet_ricochet", lambda r, i: mix(norm(kn("impactMetal_light", i + 1, 1.3)), norm(rec("WHSH_WhooshSmall_OS", i + 1, 1.6)) * 0.5), 2, vol=-8.0)


    # ------------------------------------------------------------------
    # 무기별 필살기 11종 (2026-12-15): 다른 소리를 빌려 쓰던 것을 저마다 진짜 녹음으로
    # ------------------------------------------------------------------
    def seq_(*parts):
        return mix(*(at(x, t) for t, x in parts))

    # 검 '맹세의 반격': 방패처럼 세운 칼에 '철컹' + 칼 뽑기 + 앞으로 퍼지는 바람
    add("sp_vow", lambda r, i: reverb(seq_((0.0, norm(kn("impactPlate_heavy", 1, 0.85)) * 0.9), (0.02, norm(ken("drawKnife2")) * 0.7),
                                           (0.18, norm(rec("SWSH_Swoosh_OS", 1, 0.8)) * 0.8)), 0.9, 0.25, r), 1, vol=-1.0)
    # 대검 '거인의 칼': 낮게 '스르릉' 커지는 칼 + 큰 휘두르기 + 땅이 울리는 '쾅'
    add("sp_colossus", lambda r, i: reverb(seq_((0.0, norm(vs(ken("drawKnife3"), 0.6)) * 0.8), (0.05, norm(rec("CLOTHMvmt_MovementWithGear_OS", 4, 0.8)) * 0.5),
                                                (0.35, norm(rec("SWSH_Swoosh_OS", 6, 0.55)) * 1.0),
                                                (0.62, norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.55)) * 1.1), (0.62, norm(kn("impactMetal_heavy", 4, 0.6)) * 0.6),
                                                (0.64, norm(rec("WOODImpt_LargeWoodDrop_OS", 1, 0.55)) * 0.7)), 1.6, 0.3, r), 1, vol=3.0)
    # 쌍검 '그림자 연무': 뛰어오르는 옷자락 + 다섯 번 '쉭쉭' 베기, 마지막은 세게
    add("sp_dance", lambda r, i: reverb(seq_((0.0, norm(rec("CLOTHMvmt_ClothingMovement_OS", 2, 1.2)) * 0.6), (0.0, norm(rec("WHSH_WhooshMedium_OS", 2, 0.9)) * 0.6),
                                             *((0.16 + k * 0.1, mix(norm(rec("WHSH_WhooshSmall_OS", k + 1, 1.15 + 0.04 * k, 3)) * 0.6,
                                                                    norm(ken("knifeSlice" if k % 2 == 0 else "knifeSlice2")) * (0.5 + 0.1 * k))) for k in range(5))),
                                        0.8, 0.25, r), 1, vol=-1.0)
    # 창 '비상 투창': 몸을 젖히는 '끼익' + 묵직하게 던지는 '후웅' + 멀리 꽂히는 '쿵'
    add("sp_javelin", lambda r, i: reverb(seq_((0.0, norm(seg(vs(ken("creak3"), 1.3), 0.0, 0.3, 0.005, 0.1)) * 0.5),
                                               (0.15, norm(rec("SWSH_Swoosh_OS", 3, 0.7)) * 1.0), (0.17, norm(rec("WHSH_WhooshMedium_OS", 3, 1.15)) * 0.6),
                                               (0.7, norm(kn("impactWood_heavy", 2, 0.7)) * 0.8), (0.7, norm(rec("FGHTImpt_PunchHarder_OS", 2, 0.7)) * 0.7)), 1.2, 0.3, r), 1, vol=-0.5)
    # 봉 '회전 방벽': 봉이 빠르게 돌며 '휭휭휭' (점점 빨라짐)
    def spinwall(r, i):
        parts, t, gap = [], 0.0, 0.2
        for k in range(7):
            parts.append((t, norm(rec("SWSH_Swoosh_OS", k % 6 + 1, 0.85 + 0.03 * k)) * (0.6 + 0.05 * k)))
            t += gap
            gap = max(0.11, gap * 0.85)
        parts.append((0.0, norm(ken("clothBelt")) * 0.4))
        return reverb(seq_(*parts), 0.8, 0.2, r)
    add("sp_spinwall", spinwall, 1, vol=0.0)
    # 수리검 '칼날 궤도': 여섯 장이 '촥' 펼쳐지며 쇠끼리 '차라락' + 도는 바람
    def orbit(r, i):
        parts = [(0.0, norm(ken("drawKnife1")) * 0.6)]
        for k in range(6):
            parts.append((0.06 + k * 0.05, norm(kn("impactMetal_light", k, 1.3 + 0.04 * k)) * 0.45))
        spin = bp(noise(1.0, r), 2500, 8000) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 9 * T(1.0)))) * bell(1.0, 0.3, 1.2) * 0.35
        parts.append((0.3, spin))
        return reverb(seq_(*parts), 0.8, 0.25, r)
    add("sp_orbit", orbit, 1, vol=-1.0)
    # 맨몸 '백열 연권': 달려드는 바람 + 다섯 번 '퍽퍽퍽퍽' 마지막 한 방은 크게
    add("sp_meteor", lambda r, i: reverb(seq_((0.0, norm(rec("SWSH_Swoosh_OS", 4, 0.75)) * 0.8), (0.0, norm(rec("FEETHmn_ShoeConcreteRun_OS", 2)) * 0.5),
                                              *((0.3 + k * 0.12, norm(kn("impactPunch_medium" if k < 4 else "impactPunch_heavy", k, 1.0 - 0.04 * k)) * (0.6 + 0.08 * k)) for k in range(5)),
                                              (0.78, norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.9)) * 0.9)), 0.9, 0.2, r), 1, vol=2.0)
    # 사슬낫 '사슬 소용돌이': 사슬이 길게 '차르르르' 돌고 바람이 빨려 든다
    add("sp_vortex", lambda r, i: reverb(mix(chain_rattle(r, 1.2, 1.0, 1) * 0.8, at(chain_rattle(r, 0.8, 1.2, 2) * 0.5, 0.3),
                                             svf(noise(1.4, r), 800 + 2500 * np.abs(np.sin(np.linspace(0, 6 * np.pi, n_of(1.4)))), 1.5) * bell(1.4, 0.4, 1.2) * 0.5,
                                             norm(rec("SWSH_Swoosh_OS", 2, 0.7))[::-1] * 0.5), 1.0, 0.3, r), 1, vol=-0.5)
    # 활 '별빛 저격': 시위를 길게 '끼이익' 당겼다가 '퉁' + 날카롭게 가르는 '쉬익'
    add("sp_snipe", lambda r, i: reverb(seq_((0.0, norm(seg(vs(ken("creak1"), 0.9), 0.0, 0.7, 0.05, 0.1)) * 0.6), (0.0, norm(ken("handleSmallLeather")) * 0.4),
                                             (0.7, lp(modal(0.25, [120, 240], [22, 35], [1, 0.3], r), 900) * 0.8),
                                             (0.7, norm(rec("WHSH_WhooshMedium_OS", 1, 1.35)) * 0.9), (0.72, norm(rec("WHSH_WhooshSmall_OS", 3, 1.6)) * 0.6)),
                                        0.9, 0.25, r), 1, vol=-1.0)
    # 망치 '천둥 낙하': 높이 뛰는 '후웅' + 떨어지는 바람 + 땅을 찍는 '콰앙' + 돌가루
    add("sp_leap", lambda r, i: reverb(seq_((0.0, norm(rec("CLOTHMvmt_MovementWithGear_OS", 1, 0.85)) * 0.6), (0.0, norm(rec("SWSH_Swoosh_OS", 5, 0.65)) * 0.8),
                                            (0.35, svf(noise(0.45, r), np.linspace(600, 3500, n_of(0.45)), 1.0) * bell(0.45, 0.9, 1.2) * 0.6),
                                            (0.8, norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.5)) * 1.2), (0.8, norm(kn("impactMining", 1, 0.6)) * 0.8),
                                            (0.82, rubble(r, 0.9, 90, 4, 250, 3000) * 0.8)), 1.5, 0.3, r), 1, vol=2.0)
    # 권총 '총잡이의 춤': 세 번 구르는 옷자락·발 디딤 (총소리는 쏠 때 따로 난다)
    add("sp_gundance", lambda r, i: reverb(seq_(*((k * 0.3, mix(norm(rec("CLOTHMvmt_MovementWithGear_OS", k + 1, 1.15)) * 0.7,
                                                                at(norm(rec("FEETHmn_ShoeConcreteLand_OS", k % 2 + 1, 1.1)) * 0.6, 0.2))) for k in range(3)),
                                                (0.0, norm(ken("metalClick")) * 0.4)), 0.7, 0.2, r), 1, vol=-2.0)

    # ------------------------------------------------------------------
    # 경기 연출 (2026-12-15): VS 소개, 3·2·1, 라운드 결과, 승리 포즈, 위급 심장 박동, 웹스윙 바람
    # ------------------------------------------------------------------
    # "나 VS 상대" 판이 양쪽에서 날아와 '쾅' 부딪힌다
    add("versus", lambda r, i: reverb(seq_((0.0, norm(rec("WHSH_WhooshMedium_OS", 2, 0.75)) * 0.7), (0.05, norm(rec("WHSH_WhooshMedium_OS", 3, 0.8)) * 0.6),
                                           (0.22, norm(kn("impactPlate_heavy", 2, 0.7)) * 1.0), (0.22, norm(rec("WEAPSwrd_SwordClash_OS", 1, 0.8)) * 0.7),
                                           (0.23, lp(drop_sine(0.6, 140, 45, 18), 400) * expenv(0.6, 6) * 0.8)), 1.4, 0.3, r), 1, vol=-2.0, bus="UI")
    # 3·2·1: 큰 나무북, 숫자가 줄수록 조금 높고 세게
    for n_, (ratio, take) in {"count_3": (0.55, 1), "count_2": (0.62, 2), "count_1": (0.7, 3)}.items():
        add(n_, (lambda ratio, take: lambda r, i: reverb(mix(norm(kn("impactWood_heavy", take, ratio)) * 0.9,
                                                             lp(drop_sine(0.35, 160 * ratio / 0.55, 60, 25), 450) * expenv(0.35, 10) * 0.7), 0.8, 0.2, r))(ratio, take),
            1, vol=-5.0 + (take - 1) * 1.0, bus="UI")
    # 라운드 결과: 이기면 칼을 털어 '챙', 지면 낮게 '쿵' 하고 옷자락
    add("round_win", lambda r, i: reverb(seq_((0.0, norm(rec("WHSH_WhooshSmall_OS", 1, 1.0)) * 0.6), (0.08, norm(rec("WEAPSwrd_SwordClash_OS", 1, 1.05)) * 0.9),
                                              (0.08, norm(kn("impactWood_heavy", 4, 0.6)) * 0.7)), 1.2, 0.3, r), 1, vol=-3.0, bus="UI")
    add("round_lose", lambda r, i: reverb(seq_((0.0, norm(kn("impactSoft_heavy", 1, 0.6)) * 0.9), (0.0, lp(drop_sine(0.6, 110, 40, 12), 300) * expenv(0.6, 5) * 0.7),
                                               (0.1, norm(rec("CLOTHMvmt_ClothingMovement_OS", 3, 0.85)) * 0.5)), 1.4, 0.3, r), 1, vol=-4.0, bus="UI")
    # 승리 포즈: 무기를 두 번 휘둘러 멈추는 '휙-휙-척'
    add("pose", lambda r, i: reverb(seq_((0.0, norm(rec("CLOTHMvmt_MovementWithGear_OS", 3, 1.0)) * 0.6), (0.1, norm(rec("SWSH_Swoosh_OS", 1, 0.95)) * 0.7),
                                         (0.38, norm(rec("SWSH_Swoosh_OS", 4, 1.05)) * 0.6), (0.62, norm(kn("impactPlate_medium", 1, 0.9)) * 0.6),
                                         (0.62, norm(ken("beltHandle1")) * 0.4)), 0.9, 0.25, r), 1, vol=-5.0)
    # 위급할 때 심장 박동: '쿵-쿵' (먹먹하게, 화면 깜빡임과 박자가 같다)
    add("heartbeat", lambda r, i: lp(mix(norm(kn("impactSoft_heavy", 3, 0.45)), drop_sine(0.2, 70, 40, 20) * expenv(0.2, 14) * 0.8,
                                         at(norm(kn("impactSoft_heavy", 4, 0.5)) * 0.7, 0.22), at(drop_sine(0.2, 65, 38, 20) * expenv(0.2, 14) * 0.55, 0.22)), 500),
        1, vol=-12.0, bus="UI")



def made(fname, ratio=1.0):
    """이미 만들어 둔 소리(audio/sfx)를 불러온다. ratio 가 1 보다 작으면 낮고 길게."""
    import wave as _w
    with _w.open(os.path.join(OUT, fname + ".wav"), "rb") as f:
        x = np.frombuffer(f.readframes(f.getnframes()), "<i2").astype(float) / 32768.0
        rate = f.getframerate()
    n = int(len(x) * SR / rate / ratio)
    return norm(np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x))


def layered(*parts):
    """(파일 이름, 빠르기, 세기, 늦추는 초) 를 겹친다. 이름의 %d 에는 변형 번호가 들어간다."""
    return lambda r, i: mix(*[at(made(p[0] % (i + 1) if "%d" in p[0] else p[0], p[1]) * p[2], p[3] if len(p) > 3 else 0.0) for p in parts])


def build_new_weapons():
    """방패와 한손검 · 대낫 · 쌍부채 (2026-12): 위에서 만든 우리 소리를 겹쳐 저마다의 결을 낸다."""
    # 방패와 한손검: 짧은 칼바람 / 쇠와 나무가 함께 울리는 두툼한 '텅'
    add("swing_shield", layered(("swing_sword_%d", 1.12, 0.9)), 3, vol=-4.0)
    add("swing_shield_heavy", layered(("swing_hammer_heavy_%d", 1.1, 0.8), ("swing_sword_heavy_%d", 0.95, 0.5, 0.04)), 2, vol=-2.0)
    add("clash_shield", layered(("clash_hammer_%d", 1.15, 0.8), ("clash_sword_%d", 0.72, 0.6)), 3, vol=-3.0)
    add("hit_shield", layered(("hit_sword_%d", 0.95, 0.9), ("hit_hammer_%d", 1.3, 0.35)), 3, vol=-1.0)
    # 대낫: 길고 낮게 휘감는 바람 / 얇은 날이 길게 운다
    add("swing_scythe", layered(("swing_greatsword_%d", 1.08, 0.8), ("swing_kusarigama_%d", 0.72, 0.6, 0.05)), 3, vol=-4.0)
    add("swing_scythe_heavy", layered(("swing_greatsword_heavy_%d", 0.95, 0.8), ("swing_kusarigama_heavy_%d", 0.65, 0.7, 0.06)), 2, vol=-2.0)
    add("clash_scythe", layered(("clash_kusarigama_%d", 0.78, 0.8), ("clash_greatsword_%d", 1.12, 0.6)), 3, vol=-3.0)
    add("hit_scythe", layered(("hit_greatsword_%d", 1.08, 0.8), ("hit_kusarigama_%d", 0.85, 0.6, 0.02)), 3, vol=-1.0)
    # 쌍부채: 짧고 가벼운 바람 / 여러 장의 쇠살이 촤르륵
    add("swing_fan", layered(("swing_daggers_%d", 0.88, 0.7), ("swing_fists_%d", 1.25, 0.7, 0.03)), 3, vol=-4.0)
    add("swing_fan_heavy", layered(("swing_staff_heavy_%d", 0.8, 0.9), ("swing_fists_heavy_%d", 0.7, 0.7, 0.05)), 2, vol=-1.0)
    add("clash_fan", layered(("clash_daggers_%d", 1.15, 0.8), ("clash_shuriken_%d", 1.2, 0.5, 0.03), ("clash_shuriken_%d", 1.35, 0.35, 0.06)), 3, vol=-3.0)
    add("hit_fan", layered(("hit_daggers_%d", 1.05, 0.9), ("hit_shuriken_%d", 1.1, 0.4, 0.02)), 3, vol=-1.0)
    # 필살기: 성벽 돌격 / 영혼 수확 / 폭풍의 눈
    add("sp_bulwark", layered(("reflect", 0.7, 0.7), ("sp_quake", 0.9, 0.7), ("sp_rush", 0.85, 0.8, 0.1)), 1, vol=0.0)
    add("sp_reap", layered(("sp_shadow", 0.6, 0.8), ("swing_greatsword_heavy_1", 0.7, 0.9), ("sp_yank", 0.8, 0.5, 0.2)), 1, vol=0.0)
    add("sp_tempest", layered(("sp_whirl", 0.8, 0.9), ("swing_wind", 0.9, 0.7), ("swing_staff_heavy_1", 0.6, 0.6)), 1, vol=0.0)


SOUNDS_LOOP = []


def add_loop(name, fn, vol=0.0, bus="SFX"):
    """반복용 소리: 꼬리를 자르거나 페이드하지 않는다 (처음과 끝이 이어지게 만든다)."""
    rng = rng_for(name, 0)
    x = fn(rng, 0)
    write_wav(os.path.join(OUT, name + ".wav"), x, peak_db=-1.0, rate=RATE)
    SOUNDS[name] = {"files": [name + ".wav"], "vol": vol, "bus": bus, "loop": True}


# 다른 소리를 그대로 다시 쓰는 이름: 이름 -> (원래 소리, 원래 소리보다 더할 음량 dB)
# (무기별 필살기 2026-12 개편 때 결이 맞는 소리를 다시 쓰기로 한 것)
ALIASES = {}  # 2026-12-15: 무기별 필살기 11종은 이제 저마다 소리가 있다 (아래 build 의 '무기별 필살기')


def write_bank():
    lines = [
        "class_name SoundBank",
        "extends RefCounted",
        "## 자동으로 만든 파일: tools/audio/make_sfx.py 와 make_music.py 가 쓴다. 직접 고치지 말 것.",
        "## 이름 -> 소리 파일들(여러 개면 번갈아 무작위로), 기본 음량(dB), 버스.",
        "",
        "const SFX := {",
    ]
    for name, s in SOUNDS.items():
        files = ", ".join(f'preload("res://audio/sfx/{f}")' for f in s["files"])
        loop = ', "loop": true' if s.get("loop") else ""
        lines.append(f'\t"{name}": {{"streams": [{files}], "vol": {s["vol"]:.1f}, "bus": "{s["bus"]}"{loop}}},')
    for name, (src, dv) in ALIASES.items():
        s = SOUNDS[src]
        files = ", ".join(f'preload("res://audio/sfx/{f}")' for f in s["files"])
        lines.append(f'\t"{name}": {{"streams": [{files}], "vol": {s["vol"] + dv:.1f}, "bus": "{s["bus"]}"}},')
    lines.append("}")
    lines.append("")
    music_dir = os.path.join(ROOT, "audio", "music")
    lines.append("const MUSIC := {")
    if os.path.isdir(music_dir):
        for f in sorted(os.listdir(music_dir)):
            if f.endswith(".ogg"):
                lines.append(f'\t"{f[:-4]}": preload("res://audio/music/{f}"),')
    lines.append("}")
    lines.append("")
    amb_dir = os.path.join(ROOT, "audio", "ambience")
    lines.append("const AMBIENCE := {")
    if os.path.isdir(amb_dir):
        for f in sorted(os.listdir(amb_dir)):
            if f.endswith(".ogg"):
                lines.append(f'\t"{f[:-4]}": preload("res://audio/ambience/{f}"),')
    lines.append("}")
    os.makedirs(os.path.dirname(BANK), exist_ok=True)
    with open(BANK, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")


def _remember_levels():
    """지우기 전에 지금 소리들의 크기를 이름별로 기억 (sound_bank 의 음량까지 더해서)."""
    import re as _re
    if not os.path.exists(BANK):
        return
    for line in open(BANK, encoding="utf-8"):
        m = _re.match(r'\t"([a-z_0-9]+)": \{"streams": \[(.*?)\], "vol": (-?[0-9.]+)', line)
        if not m:
            continue
        files = _re.findall(r'res://audio/sfx/([^"]+)', m.group(2))
        paths = [os.path.join(OUT, f) for f in files]
        if paths and all(os.path.exists(p) for p in paths):
            OLD_LEVEL[m.group(1)] = float(np.mean([loudness(p) for p in paths])) + float(m.group(3))


if __name__ == "__main__":
    _remember_levels()
    for f in os.listdir(OUT) if os.path.isdir(OUT) else []:
        if f.endswith(".wav"):
            os.remove(os.path.join(OUT, f))
    build()
    build_new_weapons()
    write_bank()
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".wav"))
    print(f"{sum(len(s['files']) for s in SOUNDS.values())} files, {len(SOUNDS)} sounds, {total / 1e6:.2f} MB")
