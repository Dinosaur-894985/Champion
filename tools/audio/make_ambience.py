#!/usr/bin/env python3
"""경기장 배경 소리(바람, 새, 물결, 풍경) 만들기.

    python3 tools/audio/make_ambience.py

audio/ambience/<경기장>.ogg 를 만든다. 진짜 녹음(Oculus Audio Pack 01, CC BY 4.0)을 섞어
끝과 처음을 겹쳐 이어 붙였기 때문에 반복해서 틀어도 이음매가 안 들린다.
경기 중 계속 깔리는 소리라 아주 작게(멀리서 들리게) 다듬는다.
"""
import os
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import SR, bp, hp, lp, modal, n_of, noise, reverb, write_wav  # noqa: E402
from samples import oc, vs  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "ambience")
XF = 2.0  # 이음매를 겹치는 길이(초)


def tile(x, n, offset=0.0):
    """x 를 이어 붙여 n 샘플로 (offset 초부터 시작)."""
    s = n_of(offset) % len(x)
    reps = int(np.ceil((n + s) / len(x))) + 1
    return np.tile(x, reps)[s:s + n]


def seamless(x, length):
    """length 초 반복 소리: 끝 XF 초를 처음에 겹쳐 놓는다."""
    n, f = n_of(length), n_of(XF)
    body = x[:n].copy()
    tail = x[n:n + f]
    a = np.linspace(0, 1, f)
    body[:f] = body[:f] * np.sqrt(a) + tail * np.sqrt(1 - a)
    return body


def sky():
    """하늘 경기장: 높은 곳의 바람 + 멀리 새소리."""
    wind = oc("WINDVege_LightWindTreesBirds_LOOP", 1, raw=True)
    length = 60.0
    n = n_of(length + XF)
    x = tile(wind, n)
    # 아래쪽 웅웅거림은 덜고(음악·발소리와 안 겹치게), 높은 쪽 쉬익도 살짝 덜어 멀리 있는 느낌
    x = lp(hp(x, 120), 9000)
    return seamless(x, length)


def garden():
    """노을 정원: 호숫가 물결 + 아주 작은 풍경 소리."""
    lake = oc("AMBLake_LakeShore_LOOP", 1, raw=True)
    chimes = oc("MUSCChim_WindChimes_LOOP", 2, raw=True)
    length = 44.0
    n = n_of(length + XF)
    x = lp(hp(tile(lake, n), 100), 9000)
    c = hp(tile(chimes, n, 6.0), 600)
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) + c / (np.sqrt(np.mean(c ** 2)) + 1e-9) * 0.22
    return seamless(x, length)


def snow():
    """설산 사원: 산꼭대기 바람(새소리는 걸러 낸 먹먹한 바람) + 아주 멀리 낮게 울리는 사원 풍경."""
    wind = oc("WINDVege_LightWindTreesBirds_LOOP", 1, raw=True)
    chimes = oc("MUSCChim_WindChimes_LOOP", 2, raw=True)
    length = 52.0
    n = n_of(length + XF)
    # 늦춰 틀면 바람이 더 낮고 묵직해지고, 높은 새소리는 낮은 쪽 거르개로 거의 사라진다
    x = lp(hp(tile(vs(wind, 0.8), n, 9.0), 90), 2600)
    # 풍경을 한 옥타브 낮추면 멀리 산사의 큰 풍경처럼 들린다
    c = lp(hp(tile(vs(chimes, 0.5), n, 3.0), 300), 3000)
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) + c / (np.sqrt(np.mean(c ** 2)) + 1e-9) * 0.16
    return seamless(x, length)


def city():
    """미래 항구: 바닷바람 + 멀리 부서지는 파도(늦춰 틀어 큰 바다처럼) + 아주 작은 도시의 낮은 웅웅거림."""
    wind = oc("WINDVege_LightWindTreesBirds_LOOP", 1, raw=True)
    lake = oc("AMBLake_LakeShore_LOOP", 1, raw=True)
    length = 48.0
    n = n_of(length + XF)
    # 호숫가 물결을 늦추면 파도가 더 크고 느리게 들린다
    w = lp(hp(tile(vs(lake, 0.72), n, 4.0), 80), 5000)
    a = lp(hp(tile(wind, n, 17.0), 200), 7000)
    t = np.arange(n) / SR
    # 도시: 두 낮은 음이 천천히 숨쉬듯 커졌다 작아진다 (반복 길이에 딱 맞는 주기라 이음매가 없다)
    hum = (np.sin(2 * np.pi * 110 * t) + 0.6 * np.sin(2 * np.pi * 164.8 * t)) * (0.6 + 0.4 * np.sin(2 * np.pi * t / (length / 4)))
    x = w / (np.sqrt(np.mean(w ** 2)) + 1e-9) + a / (np.sqrt(np.mean(a ** 2)) + 1e-9) * 0.45 \
        + hum / (np.sqrt(np.mean(hum ** 2)) + 1e-9) * 0.05
    return seamless(x, length)


def rail():
    """달리는 열차: 레일 이음매 덜컹임(두 번씩) + 낮은 바퀴 울림 + 스치는 바람 (합성만)"""
    rng = np.random.default_rng(71)
    beat = 0.75
    length = beat * 48
    n = n_of(length + XF)
    d = n / SR
    t = np.arange(n) / SR
    rumble = lp(noise(d, rng)[:n], 110, 4) * 5.0
    wind = bp(noise(d, rng)[:n], 350, 2600) * (0.75 + 0.25 * np.sin(2 * np.pi * t / (length / 6)))
    clack = np.zeros(n)
    k = 0
    while k * beat < d:
        for off, a in ((0.0, 1.0), (0.13, 0.75)):
            s = n_of(k * beat + off) if k * beat + off > 0 else 0
            hit = modal(0.2, [92, 210, 640, 1180], [26, 34, 60, 80], [1.0, 0.6, 0.22, 0.12], np.random.default_rng(5 + int(off * 100)))
            e = min(n, s + len(hit))
            if e > s:
                clack[s:e] += hit[:e - s] * a
        k += 1
    r = lambda v: v / (np.sqrt(np.mean(v ** 2)) + 1e-9)
    return seamless(r(rumble) + r(wind) * 0.55 + r(clack) * 0.8, length)


def clock():
    """거대 시계탑 안: 느린 똑딱 + 낮은 방 울림 + 멀리 톱니 걸리는 소리 (합성만)"""
    rng = np.random.default_rng(72)
    length = 40.0
    n = n_of(length + XF)
    d = n / SR
    t = np.arange(n) / SR
    room = lp(noise(d, rng)[:n], 260, 3) * (0.8 + 0.2 * np.sin(2 * np.pi * t / (length / 4)))
    hum = np.sin(2 * np.pi * 65 * t) + 0.5 * np.sin(2 * np.pi * 97.5 * t)
    x = np.zeros(n)
    for k in range(int(d)):
        f = 300 if k % 2 == 0 else 245
        tick = modal(0.35, [f, f * 2.7, f * 5.1], [16, 30, 48], [1.0, 0.5, 0.25], np.random.default_rng(3 + k % 2))
        s = int(k * SR)
        e = min(n, s + len(tick))
        x[s:e] += tick[:e - s]
        for j in range(3):   # 톱니 걸리는 작은 소리
            s = int((k + 0.25 * (j + 1)) * SR)
            c = modal(0.05, [1900, 3300], [90, 120], [1.0, 0.6], np.random.default_rng(9 + j)) * 0.16
            e = min(n, s + len(c))
            if e > s:
                x[s:e] += c[:e - s]
    r = lambda v: v / (np.sqrt(np.mean(v ** 2)) + 1e-9)
    return seamless(r(room) * 0.6 + r(hum) * 0.18 + r(reverb(x, 1.8, 0.35, rng)[:n]) * 0.6, length)


def save(name, x, target_rms_db=-24.0):
    os.makedirs(OUT, exist_ok=True)
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * 10 ** (target_rms_db / 20)
    x = np.clip(x, -0.98, 0.98)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, name + ".wav")
        # write_wav 는 최고 음량을 맞추므로 지금 크기 그대로 쓰도록 peak 를 계산해 넘긴다
        write_wav(wav, x, peak_db=20 * np.log10(np.abs(x).max()))
        dst = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "2", dst], check=True)
    print(name, f"{len(x) / SR:.1f}s", f"{os.path.getsize(dst) / 1e6:.2f} MB")


if __name__ == "__main__":
    for name in sys.argv[1:] or ["sky", "garden", "snow", "city", "rail", "clock"]:
        save(name, globals()[name]())
