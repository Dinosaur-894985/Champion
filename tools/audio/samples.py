"""실제로 녹음한 소리 재료 (효과음/음악 생성기가 합성 소리와 섞어 쓴다).

합성 소리만으로는 '컴퓨터로 만든 티'가 나서, 진짜 녹음(칼 부딪힘, 주먹, 발소리, 옷 스침,
바람, 물결)과 진짜 악기(피아노, 기타)를 밑바탕으로 깔고 합성 소리는 무기 개성을 더하는 데만 쓴다.

출처 (둘 다 상업 판매 가능, 스팀 출시 가능):
- Oculus Audio Pack 01 — Oculus VR, LLC, CC BY 4.0 (크레딧 표기 필요 → audio/CREDITS.md, Credits.ENTRIES)
- Meta Piano / Meta Steel Guitar / Meta Nylon Guitar — Meta, CC0 1.0
모두 github.com/facebookincubator/meta-open-sound 에서 아래 고정된 커밋으로 받는다.
받은 원본은 tools/audio/.cache/ 에만 두고 저장소/게임에는 넣지 않는다 (가공한 결과만 들어감).
"""
import os
import re
import subprocess
import urllib.request

import numpy as np
import scipy.signal as sg

from synth import SR, n_of

REPO = "facebookincubator/meta-open-sound"
COMMIT = "514c926efecdb3c7812bf00eedf8e5c8d61dd681"
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".cache")
OCULUS = "corpora/oculus-audio-pack/ogg/"
INSTR = "systems/instruments/{}/ogg/"

_mem = {}


def _fetch(rel):
    path = os.path.join(CACHE, rel)
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        url = f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/{rel}"
        with urllib.request.urlopen(url, timeout=60) as r:
            data = r.read()
        with open(path + ".part", "wb") as f:
            f.write(data)
        os.replace(path + ".part", path)
    return path


def _decode(path):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, np.float32).astype(float)


def load(rel):
    if rel not in _mem:
        _mem[rel] = _decode(_fetch(rel))
    return _mem[rel].copy()


def trim(x, start_db=-40.0, end_db=-50.0, pre=0.002):
    """앞의 빈 곳과 끝의 안 들리는 꼬리를 자른다."""
    a = np.abs(x)
    pk = a.max() + 1e-12
    on = int(np.argmax(a > pk * 10 ** (start_db / 20)))
    idx = np.where(a > pk * 10 ** (end_db / 20))[0]
    end = idx[-1] + n_of(0.01) if len(idx) else len(x)
    return x[max(0, on - n_of(pre)): end]


def oc(name, take=1, raw=False):
    """Oculus Audio Pack 소리 하나. name 예) 'FGHTImpt_PunchRegular_OS', take 1부터."""
    x = load(f"{OCULUS}{name}_{take:02d}.ogg")
    if raw:
        return x
    x = trim(x)
    return x / (np.abs(x).max() + 1e-12)


def vs(x, ratio):
    """테이프 속도 바꾸기: ratio>1 이면 높고 짧게, <1 이면 낮고 길게 (녹음 소리를 다른 물건처럼)."""
    if abs(ratio - 1.0) < 1e-3:
        return x.copy()
    from fractions import Fraction
    fr = Fraction(1 / ratio).limit_denominator(200)
    return sg.resample_poly(x, fr.numerator, fr.denominator)


def seg(x, start, d, fin=0.005, fout=0.05):
    """긴 녹음의 일부분만 잘라 쓴다 (앞뒤 부드럽게)."""
    y = x[n_of(start): n_of(start + d)].copy()
    a, b = min(n_of(fin), len(y)), min(n_of(fout), len(y))
    if a:
        y[:a] *= np.linspace(0, 1, a)
    if b:
        y[-b:] *= np.linspace(1, 0, b)
    return y


def peak_time(x):
    env = np.convolve(np.abs(x), np.ones(n_of(0.01)) / n_of(0.01), "same")
    return int(np.argmax(env)) / SR


def loudest(x, d):
    """긴 녹음에서 d 초 길이로 가장 소리가 큰 곳의 시작 시간."""
    w = n_of(d)
    e = np.convolve(x ** 2, np.ones(w), "valid")
    return int(np.argmax(e)) / SR


# ------------------------------------------------------------------
# 악기 (음악용): 가장 가까운 음 녹음을 골라 속도를 살짝 바꿔 원하는 음을 낸다
# ------------------------------------------------------------------

_NOTE = {"C": 0, "Cs": 1, "D": 2, "Ds": 3, "E": 4, "F": 5, "Fs": 6, "G": 7, "Gs": 8, "A": 9, "As": 10, "B": 11}
_index = {}


def _list_instrument(inst):
    """그 악기의 파일 목록 (GitHub 에서 한 번 받아 캐시)."""
    path = os.path.join(CACHE, f"{inst}.list")
    if not os.path.exists(path):
        import json
        url = f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/systems/instruments/{inst}/manifest.json"
        with urllib.request.urlopen(url, timeout=60) as r:
            files = [s["file"][:-4] for s in json.load(r)["samples"]]
        os.makedirs(CACHE, exist_ok=True)
        with open(path, "w") as f:
            f.write("\n".join(files))
    with open(path) as f:
        return [ln.strip() for ln in f if ln.strip()]


def _instrument(inst):
    if inst not in _index:
        table = {}
        for name in _list_instrument(inst):
            m = re.search(r"_Vel0?(\d)[A-Za-z]*_([A-G]s?)(\d)_\d+$", name)
            if not m:
                continue
            vel, note, octv = int(m.group(1)), m.group(2), int(m.group(3))
            midi = 12 * (octv + 1) + _NOTE[note]
            table.setdefault(vel, {}).setdefault(midi, []).append(name)
        _index[inst] = table
    return _index[inst]


def note(inst, midi, vel=3, d=None, release=0.12, variant=0):
    """악기 inst ('meta-piano', 'meta-steel-guitar', 'meta-nylon-guitar') 의 midi 음.
    vel: 세기 단계(피아노 1~4, 기타 1~3). d: 이 길이 뒤 손을 뗀다(줄어들며 사라짐)."""
    table = _instrument(inst)
    vel = min(table, key=lambda v: abs(v - vel))
    notes = table[vel]
    src = min(notes, key=lambda m: (abs(m - midi), m < midi))
    names = notes[src]
    name = names[variant % len(names)]
    x = load(INSTR.format(inst) + name + ".ogg")
    x = trim(x, -50, -60, 0.0)
    x = vs(x, 2 ** ((midi - src) / 12.0))
    if d is not None:
        end = min(len(x), n_of(d + release))
        x = x[:end]
        r = min(n_of(release), len(x))
        x[-r:] *= np.linspace(1, 0, r) ** 2
    return x


# ------------------------------------------------------------------
# Kenney "Impact Sounds", "RPG Audio" (CC0) — 사용자가 받아 준 파일을 tools/audio/kenney/ 에 그대로 둔다
# ------------------------------------------------------------------

KENNEY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "kenney")


def ken(name):
    """예) ken('impactMetal_heavy_002'), ken('knifeSlice'). 묶음은 이름으로 알아서 찾는다."""
    if name not in _mem:
        for pack in ("impact", "rpg"):
            p = os.path.join(KENNEY, pack, name + ".ogg")
            if os.path.exists(p):
                _mem[name] = _decode(p)
                break
        else:
            raise FileNotFoundError(name)
    x = trim(_mem[name].copy())
    return x / (np.abs(x).max() + 1e-12)
