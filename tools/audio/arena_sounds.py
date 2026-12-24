#!/usr/bin/env python3
"""E 달리는 열차·F 거대 시계탑 맵과 보스전(거상) 소리 (합성만 쓴다: 바깥 녹음 없음).

make_sfx.py 의 build() 가 함께 부른다. 이것만 다시 만들 때:
    python3 tools/audio/arena_sounds.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import T, bell, bp, expenv, fade, lp, mix, modal, n_of, noise, reverb, saw, trim_tail, write_wav, at  # noqa: E402


def train_horn(r, i):
    """기적: 세 음 화음이 살짝 떨리며 길게 울린다 + 김 빠지는 소리"""
    d = 1.5
    env = np.minimum(1.0, T(d) / 0.07) * np.minimum(1.0, (d - T(d)) / 0.35)
    x = sum(lp(saw(f * (1 + 0.002 * k), d, 26), 2200) * a for k, (f, a) in enumerate(((311, 1.0), (370, 0.8), (466, 0.7), (155.5, 0.6))))
    x = x * (1 + 0.05 * np.sin(2 * np.pi * 6.0 * T(d))) * env * 0.4
    steam = bp(noise(d, r), 1500, 7000) * env * 0.12
    return reverb(mix(x, steam), 1.6, 0.35, r)


def bell_toll(r, i):
    """큰 종: 낮은 울림(기음 아래 옥타브) + 천천히 사라지는 배음 + 때리는 쇳소리"""
    f = 98.0
    ratios = [0.5, 1.0, 1.19, 1.5, 2.0, 2.52, 3.01, 4.1, 5.4]
    x = modal(4.5, [f * k for k in ratios], [0.7, 0.9, 1.2, 1.4, 1.5, 2.4, 3.0, 4.5, 6.0], [0.9, 1.0, 0.55, 0.4, 0.75, 0.35, 0.3, 0.2, 0.12], r)
    hit = bp(noise(0.12, r), 700, 4200) * expenv(0.12, 40) * 0.6
    return reverb(mix(x, hit), 2.4, 0.3, r)


def clock_tick(r, i):
    """곧 종이 울린다: 큰 톱니가 다섯 번 또각거린다"""
    parts = []
    for k in range(5):
        tk = modal(0.16, [520 if k % 2 == 0 else 430, 1340, 2650, 4100], [28, 40, 55, 70], [1.0, 0.7, 0.4, 0.25], r)
        tk = mix(tk, bp(noise(0.03, r), 1200, 6000) * expenv(0.03, 120) * 0.8)
        parts.append(at(tk * (0.6 + 0.1 * k), 0.45 * k))
    return reverb(mix(*parts), 1.2, 0.25, r)


def boss_roar(r, i):
    """거상의 포효: 돌이 갈리는 낮은 울음 (음이 올랐다 가라앉는다) + 가슴 속 울림 + 숨"""
    d = 2.1
    t = T(d)
    env = np.minimum(1.0, t / 0.12) * np.minimum(1.0, (d - t) / 0.9) ** 1.3
    f = 58 + 30 * np.sin(np.pi * np.minimum(t / 1.2, 1.0)) - 10 * t
    ph = 2 * np.pi * np.cumsum(f) / len(t) * d
    growl = np.tanh(2.6 * (np.sin(ph) + 0.6 * np.sin(2.01 * ph + 0.6) + 0.45 * np.sin(3.02 * ph)) * (1 + 0.55 * np.sin(2 * np.pi * 27 * t + 2 * np.sin(2 * np.pi * 3 * t))))
    throat = bp(growl, 90, 900) + 0.5 * bp(growl, 420, 760)
    grind = bp(noise(d, r), 160, 1400) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 19 * t))) * 0.5
    sub = np.sin(ph * 0.5) * 0.6
    return reverb(mix(throat * env * 0.8, grind * env, sub * env), 2.6, 0.35, r)


def boss_step(r, i):
    """거상의 발걸음: 묵직한 쿵 + 자갈"""
    d = 0.7
    t = T(d)
    f = 34 + 46 * np.exp(-t * 26)
    thump = np.sin(2 * np.pi * np.cumsum(f) / len(t) * d) * expenv(d, 8.5)
    slab = lp(noise(d, r), 420) * expenv(d, 17) * 1.1
    grit = bp(noise(d, r), 900, 4200) * expenv(d, 13) * 0.16
    return reverb(mix(np.tanh(thump * 1.7), slab, grit), 1.0, 0.18, r)


def boss_charge(r, i):
    """눈에 빛이 모인다: 올라가는 웅웅거림"""
    d = 1.3
    t = T(d)
    f = 110 * 2 ** (1.7 * (t / d) ** 1.6)
    ph = 2 * np.pi * np.cumsum(f) / len(t) * d
    x = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.35 * np.sin(3.01 * ph)
    x = x * (0.6 + 0.4 * np.sin(2 * np.pi * (8 + 16 * t / d) * t))
    hiss = bp(noise(d, r), 2500, 8000) * (t / d) ** 2 * 0.35
    env = (0.15 + 0.85 * (t / d) ** 1.4) * np.minimum(1.0, (d - t) / 0.05)
    return reverb(mix(x * env * 0.5, hiss * env), 0.9, 0.2, r)


def boss_beam(r, i):
    """눈빛이 바닥을 태운다 (이어 붙여 되풀이: 모든 음이 1초에 정수 번 떨린다)"""
    d = 1.0
    t = T(d)
    tone = sum(np.sin(2 * np.pi * f * t + k) * a for k, (f, a) in enumerate(((82, 1.0), (164, 0.7), (247, 0.45), (415, 0.25), (830, 0.12))))
    tone = np.tanh(tone * (1 + 0.35 * np.sin(2 * np.pi * 30 * t)))
    n = bp(noise(d * 1.25, r), 700, 6000)
    k = n_of(d * 0.25)
    m = n_of(d)
    fire = n[:m].copy()
    ramp = np.linspace(0, 1, k)
    fire[:k] = fire[:k] * ramp + n[m:m + k] * (1 - ramp)
    q = min(len(tone), len(fire))
    return tone[:q] * 0.6 + fire[:q] * 0.5


SOUNDS = {"train_horn": (train_horn, 0.0), "bell_toll": (bell_toll, 1.0), "clock_tick": (clock_tick, -3.0),
          "boss_roar": (boss_roar, 3.0), "boss_step": (boss_step, 0.0), "boss_charge": (boss_charge, -1.0), "boss_beam": (boss_beam, -5.0)}
LOOPS = ["boss_beam"]


def register(add, add_loop):
    for name, (fn, vol) in SOUNDS.items():
        if name in LOOPS:
            add_loop(name, fn, vol=vol)
        else:
            add(name, fn, 1, vol=vol)


if __name__ == "__main__":
    import re
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    bank = os.path.join(root, "scripts", "audio", "sound_bank.gd")
    text = open(bank, encoding="utf-8").read()
    for name, (fn, vol) in SOUNDS.items():
        rng = np.random.default_rng(sum(map(ord, name)) * 131)
        x = fn(rng, 0) if name in LOOPS else fade(trim_tail(fade(fn(rng, 0))), 0.0, 0.04)
        write_wav(os.path.join(root, "audio", "sfx", name + ".wav"), x, peak_db=-1.0, rate=32000)
        loop = ', "loop": true' if name in LOOPS else ""
        line = f'\t"{name}": {{"streams": [preload("res://audio/sfx/{name}.wav")], "vol": {vol:.1f}, "bus": "SFX"{loop}}},'
        text = re.sub(rf'\t"{name}": .*\n', "", text)
        text = text.replace('\t"floor_collapse":', line + '\n\t"floor_collapse":', 1)
        print(name, round(len(x) / 44100, 2), "s")
    open(bank, "w", encoding="utf-8").write(text)
