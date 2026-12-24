"""효과음 재료 모음: 휙·쿵·돌가루 같은 합성 조각과 진짜 녹음 꺼내 쓰기 (make_sfx.py 와 ult_sounds.py 가 같이 쓴다)."""
from math import gcd

import numpy as np
import scipy.signal as sg

from samples import ken, loudest, oc, peak_time, seg, vs
from synth import (SR, ad, at, bell, bp, drive, drop_sine, expenv, hp, lp, mix, modal, n_of, noise, reverb, svf)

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


def seq(*parts):
    """(시작 초, 소리) 를 차례로 놓는다."""
    return mix(*(at(x, t) for t, x in parts))


# ------------------------------------------------------------------
# 묵직함 (2026-12-24): 작은 스피커에서도 무겁게 들리게, 아주 낮은 음만 키우지 않고 90~200Hz 몸통과 두께(눌러 붙이기)를 더한다
# ------------------------------------------------------------------

def dense(x, amount=2.0):
    """소리를 눌러 두껍게 한다: 뾰족한 끝은 눕고 몸통이 앞으로 나온다."""
    return drive(norm(x), amount)


def snap(x, pre=0.01):
    """녹음 앞의 느린 부분을 잘라 가장 큰 곳이 바로 오게 한다 (화면이 번쩍하는 순간과 소리가 붙게)."""
    s = max(0, int((peak_time(x) - pre) * SR))
    y = x[s:].copy()
    y[:n_of(0.003)] *= np.linspace(0, 1, n_of(0.003))
    return y


def present(x, amount=0.9):
    """안 들리는 떨림(38Hz 아래)은 걷고 가운데 소리를 올린다: 노트북 스피커에서도 '쾅' 이 살아 있게."""
    return hp(x, 38) + bp(x, 260, 4500) * amount


def boom(rng, size=1.0, d=0.9, grit=0.5):
    """터지는 '쾅'. size 가 클수록 낮고 길다. 진짜 주먹·나무 녹음을 낮춘 몸통 + 떨어지는 저음 + 흙먼지 바람."""
    root = size ** 0.5   # 가장 큰 것도 48Hz 아래로는 안 내려간다 (그 밑은 스피커에서 안 들리고 음량 자리만 먹는다)
    low = drive(drop_sine(d, 210 / root, 62 / root, 18) * ad(d, 0.002, 5.5 / size), 2.2)
    x = mix(low * 0.8,
            snap(norm(rec("FGHTImpt_PunchHardest_OS", 1, 0.66 / root))) * 1.0,
            snap(norm(kn("impactSoft_heavy", int(rng.integers(5)), 0.65 / root))) * 0.7,
            norm(bp(noise(0.3, rng), 280, 2600) * expenv(0.3, 16)) * 0.55,
            lp(noise(d, rng), 1500 / size) * expenv(d, 6.5 / size) * 0.55 * (0.5 + grit),
            crack(rng, 0.05, 1500, 70) * 0.55)
    return dense(x, 2.2)


def heft(rng, x, amount, f):
    """맞는 소리에 무게를 싣는다: 가장 큰 순간에 맞춰 낮은 '쿵'과 둔탁한 몸통을 붙이고 눌러 준다. amount 0~1.2, f = 몸통 음(Hz)."""
    x = norm(x)
    t = max(0.0, peak_time(x) - 0.006)
    low = drive(drop_sine(0.34, f * 2.4, f, 34) * ad(0.34, 0.002, 13), 2.0)
    body = snap(lp(norm(kn("impactPunch_heavy", int(rng.integers(5)), 0.72)), 1800), 0.006)
    return dense(present(mix(x, at(low * 0.75 * amount, t), at(body * 0.7 * amount, t))), 1.4 + 0.8 * amount)


def loopable(make, d, xf=0.25):
    """d+xf 초짜리 소리의 끝을 처음에 겹쳐, 이어 붙여도 티가 안 나게 한다."""
    x = make(d + xf)
    n, m = n_of(d), n_of(xf)
    out = x[:n].copy()
    a = np.linspace(0, 1, m)
    out[:m] = out[:m] * np.sqrt(a) + x[n:n + m] * np.sqrt(1 - a)
    return out


# ------------------------------------------------------------------
# 귀에 들리는 크기 (방송용 크기 재기 K 곡선, 0.1초 중 가장 큰 곳). 소리끼리 균형을 이 값으로 맞춘다
# ------------------------------------------------------------------

_K = (([1.53512485958697, -2.69169619938638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585]),
      ([1, -2, 1], [1, -1.99004745483398, 0.99007225036621]))


def ear_level(x, rate):
    g = gcd(48000, rate)
    x = np.concatenate([sg.resample_poly(x, 48000 // g, rate // g), np.zeros(4800)])
    for b, a in _K:
        x = sg.lfilter(b, a, x)
    c = np.concatenate([[0.0], np.cumsum(x ** 2)])
    return 10 * np.log10(((c[4800:] - c[:-4800]) / 4800).max() + 1e-12)
