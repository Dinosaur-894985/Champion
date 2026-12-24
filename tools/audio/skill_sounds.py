#!/usr/bin/env python3
"""새 스킬 3종 소리: 자리 바꾸기·벽 세우기·스킬 훔치기 (합성만 쓴다: 바깥 녹음 없음).

    python3 tools/audio/skill_sounds.py
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import T, bell, bp, expenv, fade, lp, mix, modal, noise, reverb, sweep_sine, trim_tail, write_wav, at  # noqa: E402


def swap(r):
    """두 소리가 엇갈린다: 하나는 올라가고 하나는 내려가다 '탁' 맞물린다"""
    d = 0.32
    up = sweep_sine(d, 260, 1500, 1.6) * bell(d, 0.75)
    down = sweep_sine(d, 1700, 240, 1.6) * bell(d, 0.75)
    air = bp(noise(d, r), 700, 5200) * bell(d, 0.8) * 0.5
    snap = modal(0.35, [330, 660, 990, 1980], [14, 18, 24, 34], [1.0, 0.6, 0.4, 0.25], r)
    thump = sweep_sine(0.18, 170, 60, 0.6) * expenv(0.18, 18)
    return reverb(mix(up * 0.35, down * 0.35, air, at(snap * 0.55, 0.25), at(thump * 0.9, 0.25)), 0.9, 0.25, r)


def wall_rise(r):
    """돌이 땅을 가르며 솟는다: 낮은 우르릉 + 돌 긁힘 + '쿵' 자리잡기"""
    d = 0.34
    rumble = lp(noise(d, r), 240) * bell(d, 0.7) * 2.6
    grind = bp(noise(d, r), 500, 2400) * bell(d, 0.7) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 31 * T(d)))) * 0.55
    boom = sweep_sine(0.4, 120, 42, 0.6) * expenv(0.4, 9) * 1.2
    crack = bp(noise(0.12, r), 900, 5000) * expenv(0.12, 38) * 0.7
    parts = [rumble, grind, at(boom, 0.24), at(crack, 0.24)]
    for k in range(6):   # 떨어지는 돌 부스러기
        f = r.uniform(700, 1900)
        parts.append(at(modal(0.07, [f, f * 1.7], [60, 80], [1.0, 0.5], r) * r.uniform(0.08, 0.2), 0.3 + r.uniform(0.02, 0.4)))
    return reverb(mix(*parts), 0.9, 0.2, r)


def steal(r):
    """낚아채기: 빨려 드는 바람 + 반짝이는 세 음"""
    d = 0.24
    suck = bp(noise(d, r), 900, 6500) * bell(d, 0.92, 3.0) * 0.8
    parts = [suck, sweep_sine(d, 500, 1300, 2.0) * bell(d, 0.9) * 0.25]
    for k, f in enumerate((784, 1047, 1568)):
        parts.append(at(modal(0.5, [f, f * 2.01, f * 3.02], [9, 14, 20], [1.0, 0.4, 0.2], r) * 0.35, 0.2 + 0.065 * k))
    return reverb(mix(*parts), 1.0, 0.28, r)


NAMES = {"swap": (swap, -4.0), "wall_rise": (wall_rise, -2.0), "steal": (steal, -5.0)}


def build(out):
    for name, (fn, _vol) in NAMES.items():
        rng = np.random.default_rng(sum(map(ord, name)) * 131)
        x = fade(trim_tail(fade(fn(rng))), 0.0, 0.04)
        write_wav(os.path.join(out, name + ".wav"), x)
        print(name, "%.2fs" % (len(x) / 44100.0))


def register(sounds, out):
    """make_sfx.py 가 전부 다시 만들 때 함께 만든다 (예전엔 빠져서 목록에서 사라졌다)."""
    build(out)
    for name, (_fn, vol) in NAMES.items():
        sounds[name] = {"files": [name + ".wav"], "vol": vol, "bus": "SFX"}


if __name__ == "__main__":
    build(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "audio", "sfx"))
