"""진짜 오케스트라 녹음(VS Chamber Orchestra: Community Edition, CC0)으로 음을 연주하는 도구.

    import orch
    x = orch.note("vln_spic", 62, 0.25, dyn=0.8)   # 바이올린 합주 스피카토 D4, 0.25초, 꽤 세게 → (2, n) 스테레오

녹음 파일은 github.com/sgossner/VSCO-2-CE 의 고정 커밋에서 필요한 것만 받아 tools/audio/.cache/vsco/ 에 둔다
(.cache 는 저장소에 안 올라감). 받을 파일 이름은 vsco_files.txt 에 적어 두었다.
이미 받아 둔 저장소가 있으면 VSCO_LOCAL=/그/폴더 로 알려 주면 거기서 복사한다.

VSCO 파일 이름의 옥타브는 보통 표기보다 하나 낮다 (파일의 A2 = 보통 표기 A3). 소리로 재서 확인함.
"""
import os
import re
import shutil
import subprocess
import urllib.parse
import urllib.request

import numpy as np

from synth import SR, n_of

REPO = "sgossner/VSCO-2-CE"
COMMIT = "440300901dfe9275fd84e0b7763af1f8443ae62e"
HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(HERE, ".cache", "vsco")
LIST = os.path.join(HERE, "vsco_files.txt")

# 이름: (폴더, 소리가 계속 이어지는 악기인지)
INSTR = {
    "vln_spic": ("Strings/Violin Section/Spic", False),
    "vln_sus": ("Strings/Violin Section/susVib", True),
    "vln_trem": ("Strings/Violin Section/Trem", True),
    "vla_spic": ("Strings/Viola Section/spic", False),
    "vla_sus": ("Strings/Viola Section/susvib", True),
    "vc_spic": ("Strings/Cello Section/spic", False),
    "vc_sus": ("Strings/Cello Section/susvib", True),
    "vc_trem": ("Strings/Cello Section/trem", True),
    "cb_sus": ("Strings/Solo Contrabass/SusNV", True),
    "horn": ("Brass/F Horn/sus", True),
    "tbn": ("Brass/Tenor Trombone/sus", True),
    "tpt": ("Brass/Trumpet/sus", True),
    "tuba": ("Brass/Tuba/sus", True),
}
NAMES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}

_files = None
_index = {}
_mem = {}
_gain = {}


def _all():
    global _files
    if _files is None:
        with open(LIST, encoding="utf-8") as f:
            _files = [ln.strip() for ln in f if ln.strip() and not ln.startswith("#")]
    return _files


def _fetch(rel):
    path = os.path.join(CACHE, rel)
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        local = os.environ.get("VSCO_LOCAL", "")
        if local and os.path.exists(os.path.join(local, rel)):
            shutil.copyfile(os.path.join(local, rel), path + ".part")
        else:
            url = f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/" + urllib.parse.quote(rel)
            with urllib.request.urlopen(url, timeout=120) as r:
                data = r.read()
            with open(path + ".part", "wb") as f:
                f.write(data)
        os.replace(path + ".part", path)
    return path


def load(rel):
    """파일 하나를 (2, n) 스테레오 float 로."""
    if rel not in _mem:
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", _fetch(rel), "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"],
                           capture_output=True, check=True)
        x = np.frombuffer(r.stdout, np.float32).astype(float).reshape(-1, 2).T
        # 앞의 빈 곳 자르기 (활 긋는 소리는 남김)
        a = np.abs(x).max(axis=0)
        on = int(np.argmax(a > a.max() * 10 ** (-42 / 20)))
        _mem[rel] = x[:, max(0, on - n_of(0.004)):]
    return _mem[rel]


def _parse(name):
    m = re.search(r"_([A-G]#?)(\d)_", name)
    v = re.search(r"_v(\d)", name)
    rr = re.search(r"_(?:rr|RR)?(\d)(?:_Sum|_Mid)?\.wav$", name)
    if not m:
        return None
    midi = 12 * (int(m.group(2)) + 2) + NAMES[m.group(1)]
    return midi, int(v.group(1)) if v else 1, int(rr.group(1)) if rr else 1


def index(inst):
    """그 악기의 [(midi, 세기 단계 순번, rr, 파일)] 과 세기 단계 목록."""
    if inst not in _index:
        folder = INSTR[inst][0] + "/"
        rows = []
        for rel in _all():
            if rel.startswith(folder) and "/" not in rel[len(folder):]:
                p = _parse(rel[len(folder):])
                if p:
                    rows.append((p[0], p[1], p[2], rel))
        vels = sorted({r[1] for r in rows})
        _index[inst] = (rows, vels)
    return _index[inst]


def _peak_rms(x):
    m = x.mean(axis=0)
    w = n_of(0.05)
    k = len(m) // w
    if k == 0:
        return float(np.sqrt(np.mean(m ** 2)) + 1e-9)
    return float(np.sqrt((m[: k * w].reshape(k, w) ** 2).mean(axis=1)).max() + 1e-9)


def gain_of(inst):
    """가장 센 단계 녹음들이 같은 크기가 되게 맞추는 값 (세기 단계 사이 차이는 녹음 그대로 둔다)."""
    if inst not in _gain:
        rows, vels = index(inst)
        top = [r for r in rows if r[1] == vels[-1]]
        top = top[:: max(1, len(top) // 6)][:6]
        ref = np.median([_peak_rms(load(r[3])) for r in top])
        _gain[inst] = 0.25 / ref
    return _gain[inst]


def shift(x, semis):
    """음 높이를 semis 반음만큼 (재생 속도를 바꿔서). 조금만 옮길 때 쓴다."""
    if abs(semis) < 1e-3:
        return x
    r = 2 ** (semis / 12)
    n = int((x.shape[1] - 1) / r)
    t = np.arange(n) * r
    return np.vstack([np.interp(t, np.arange(x.shape[1]), x[c]) for c in range(2)])


def note(inst, midi, dur, dyn=0.7, rr=0, release=None):
    """악기 inst 로 midi 음을 dur 초 동안. dyn 0~1 (세기). (2, n) 을 돌려준다 (놓은 뒤 울림 포함)."""
    rows, vels = index(inst)
    vi = vels[min(len(vels) - 1, int(dyn * len(vels) * 0.999))]
    cand = [r for r in rows if r[1] == vi]
    best = min(abs(r[0] - midi) for r in cand)
    near = [r for r in cand if abs(r[0] - midi) == best]
    pick = near[rr % len(near)]
    x = shift(load(pick[3]), midi - pick[0])
    sustained = INSTR[inst][1]
    if release is None:
        release = 0.35 if sustained else 0.12
    keep = n_of(dur) + n_of(release)
    if sustained or x.shape[1] > keep:
        x = x[:, :keep].copy()
        fo = min(n_of(release), x.shape[1])
        x[:, -fo:] *= np.linspace(1, 0, fo) ** 1.5
    # 같은 단계 안에서도 dyn 에 따라 크기를 조금 더 나눈다
    lo = vels.index(vi) / len(vels)
    hi = (vels.index(vi) + 1) / len(vels)
    frac = (dyn - lo) / max(hi - lo, 1e-6)
    return x * gain_of(inst) * (0.8 + 0.25 * np.clip(frac, 0, 1))


# ---------------- 타악기 ----------------

def _f0(x):
    m = x.mean(axis=0)[n_of(0.03): n_of(0.6)]
    m = m * np.hanning(len(m))
    N = 1 << 17
    s = np.abs(np.fft.rfft(m, N))
    fr = np.fft.rfftfreq(N, 1 / SR)
    lo, hi = np.searchsorted(fr, 50), np.searchsorted(fr, 300)
    return fr[lo + np.argmax(s[lo:hi])]


_timp = None


def timpani(midi, dyn=0.8, roll=False, rr=0, dur=None):
    """팀파니. 가장 가까운 북을 골라 음을 맞춘다. roll=True 면 굴리기(점점 커지게 쓰기 좋음)."""
    global _timp
    if _timp is None:
        _timp = {}
        for rel in _all():
            if rel.startswith("Percussion/Timpani/"):
                m = re.search(r"Timpani(\d)_(Hit|Roll)_v(\d)_rr(\d)", rel)
                if m:
                    f = _f0(load(rel))
                    _timp.setdefault(m.group(2), []).append((69 + 12 * np.log2(f / 440), int(m.group(3)), int(m.group(4)), rel))
    rows = _timp["Roll" if roll else "Hit"]
    vels = sorted({r[1] for r in rows})
    vi = vels[min(len(vels) - 1, int(dyn * len(vels) * 0.999))]
    cand = [r for r in rows if r[1] == vi]
    best = min(abs(r[0] - midi) for r in cand)
    near = [r for r in cand if abs(r[0] - midi) - best < 0.5]
    pick = near[rr % len(near)]
    x = shift(load(pick[3]), midi - pick[0])
    if dur is not None:
        x = x[:, : n_of(dur)].copy()
        fo = min(n_of(0.25), x.shape[1])
        x[:, -fo:] *= np.linspace(1, 0, fo)
    return x * 0.5


def bass_drum(dyn=0.8, rr=0):
    """오케스트라 큰북. dyn 0~1 → 녹음된 7단계 중 하나."""
    v = 1 + min(6, int(dyn * 7 * 0.999))
    return load(f"Percussion/BDrumNewhit_v{v}_rr{1 + rr % 2}_Sum.wav") * 0.6


def cymbal(name):
    """심벌 한 번 (name 은 파일 이름, 예: 'crash_hit_ff_loose', 'susp_hit_softmall_roll2_cresc')."""
    rows = [r for r in _all() if r.split("/")[-1] == name + ".wav"]
    if not rows:
        raise KeyError(name)
    return load(rows[0]) * 0.6
