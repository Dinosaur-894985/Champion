#!/usr/bin/env python3
"""바운드 듀얼리스트 배경음악 생성기 (진짜 오케스트라 녹음으로 연주).

    python3 tools/audio/make_music.py            # 전부
    python3 tools/audio/make_music.py arena      # 경기장만

audio/music/ 에 만드는 것:
- arena.ogg       경기장 '조용한 층': 낮은 현악 지속음, 여린 트레몰로, 심장처럼 뛰는 낮은 스피카토, 여린 호른
- arena_epic.ogg  경기장 '긴박한 층': 몰아치는 현악 스피카토, 팀파니·큰북, 금관 화음과 주제 선율, 심벌
                  두 층은 길이와 박자가 똑같아서 게임이 같이 틀어 두고 긴박한 층 크기만 올린다
                  (처음엔 조용하다가 시간이 지나면 웅장하게 — scripts/audio/audio_director.gd intensity)
- menu.ogg        처음 화면: 같은 주제를 느리고 따뜻하게
- victory.ogg / defeat.ogg  짧은 끝맺음

악보는 전부 이 파일 안의 오리지널이다. 소리는 VS Chamber Orchestra: Community Edition (CC0) 녹음을
한 음씩 이어 붙여 연주한다 (orch.py). 반복 음악은 끝의 울림을 처음에 겹쳐서 이어 틀어도 끊김이 없다.
필요: numpy, scipy, ffmpeg(libvorbis)
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
import scipy.signal as sg

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import SR, T, hp, lp, n_of, write_wav  # noqa: E402
import orch  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio", "music")

MINOR = (0, 3, 7)
MAJOR = (0, 4, 7)
# 화음 이름 → (뿌리음 midi, 모양). 뿌리음은 D3~C#3 근처
CHORDS = {
    "Dm": (50, MINOR), "Bb": (46, MAJOR), "F": (53, MAJOR), "C": (48, MAJOR), "Gm": (55, MINOR),
    "A": (45, MAJOR), "Eb": (51, MAJOR), "Cm": (48, MINOR), "D": (50, MAJOR), "Am": (45, MINOR),
    "Gsus": (55, (0, 5, 7)), "Asus": (45, (0, 5, 7)),
}


def chord(name):
    r, sh = CHORDS[name]
    return [r + i for i in sh]


class Song:
    """스테레오 악보 판. put 에 (2, n) 녹음을 놓고, 소리 크기·좌우·울림 보내기를 정한다."""

    def __init__(self, bpm, bars, seed=0, tail=4.0):
        self.beat = 60.0 / bpm
        self.n = n_of(bars * 4 * self.beat)
        total = self.n + n_of(tail)
        self.dry = np.zeros((2, total))
        self.send = np.zeros((2, total))
        self.rng = np.random.default_rng(seed)

    def t(self, bar, beat=0.0):
        return (bar * 4 + beat) * self.beat

    def put(self, x, time, gain=1.0, pan=0.0, rev=0.25, human=0.0):
        """pan: -1 왼쪽 ~ 1 오른쪽 (녹음의 원래 좌우는 살리고 무게만 옮긴다)."""
        if human:
            time += self.rng.normal(0, human)
        s = n_of(max(0.0, time))
        if s >= self.dry.shape[1]:
            return
        x = x[:, : self.dry.shape[1] - s] * gain
        a = (pan + 1) * np.pi / 4
        x = x * np.array([[np.cos(a) * 1.4142], [np.sin(a) * 1.4142]])
        self.dry[:, s:s + x.shape[1]] += x
        if rev > 0:
            self.send[:, s:s + x.shape[1]] += x * rev

    def _wet(self, rt60, wet, seed=11):
        """홀 울림. 두 층이 같은 울림을 쓰도록 씨앗을 고정한다."""
        rng = np.random.default_rng(seed)
        out = self.dry.copy()
        for ch in range(2):
            tt = T(rt60 * 1.4)
            ir = rng.normal(0, 1, len(tt)) * np.exp(-tt * 6.9 / rt60)
            ir = lp(ir, 4200)
            ir[: n_of(0.025)] = 0
            ir /= np.sqrt(np.sum(ir ** 2))
            out[ch] += sg.fftconvolve(self.send[ch], ir)[: out.shape[1]] * wet
        return out

    def loop(self, rt60=2.2, wet=0.3):
        """반복용: 끝의 울림을 처음에 겹친다 (소리 크기는 아직 안 맞춤)."""
        out = self._wet(rt60, wet)
        body = out[:, : self.n].copy()
        tail = out[:, self.n:]
        body[:, : tail.shape[1]] += tail
        return body

    def oneshot(self, rt60=2.2, wet=0.3):
        out = self._wet(rt60, wet)
        a = np.abs(out).max(axis=0)
        idx = np.where(a > a.max() * 10 ** (-55 / 20))[0]
        out = out[:, : idx[-1] + n_of(0.05)]
        fo = n_of(0.4)
        out[:, -fo:] *= np.linspace(1, 0, fo)
        return out


def tone(x):
    """마감: 아주 낮은 웅웅거림만 걷어낸다 (녹음 소리 색은 그대로)."""
    return np.vstack([hp(x[0], 30), hp(x[1], 30)])


def level(x, rms_db, ref=None):
    """ref(없으면 x)의 소리 크기가 rms_db 가 되도록 x 에 같은 비율을 곱한다."""
    ref = x if ref is None else ref
    rms = np.sqrt(np.mean(ref ** 2)) + 1e-12
    return x * (10 ** (rms_db / 20) / rms)


def peak_guard(*xs, ceil=0.93):
    """여러 층을 다 같이 틀었을 때 넘치지 않게 같은 비율로 줄인다."""
    pk = np.abs(sum(xs)).max()
    k = min(1.0, ceil / pk)
    return [x * k for x in xs]


# ------------------------------------------------------------------
# 경기장: 조용한 층 + 긴박한 층 (D단조, 128 BPM, 48마디 ≈ 90초)
# ------------------------------------------------------------------

ARENA_PROG = (["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A"]        # 1 시작
              + ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A"]       # 2 주제
              + ["Bb", "C", "Dm", "Dm", "Bb", "C", "Asus", "A"]     # 3 밀어붙임
              + ["Gm", "Gm", "Dm", "Dm", "Eb", "Eb", "A", "A"]      # 4 어둡게 (Eb = 한 칸 위 장화음)
              + ["Dm", "Bb", "F", "C", "Gm", "A", "Dm", "A"]        # 5 주제 크게
              + ["Bb", "C", "Dm", "Bb", "Gm", "Gm", "Asus", "A"])   # 6 다시 처음으로 끌어올림

# 주제 (마디, 박, 길이(박), midi) — 8마디, 2·5 구간에서 쓴다
THEME = [(0, 0, 1.5, 62), (0, 1.5, 0.5, 65), (0, 2, 2, 69),
         (1, 0, 1, 70), (1, 1, 1, 69), (1, 2, 2, 65),
         (2, 0, 1.5, 72), (2, 1.5, 0.5, 69), (2, 2, 2, 65),
         (3, 0, 3, 67), (3, 3, 1, 64),
         (4, 0, 1.5, 62), (4, 1.5, 0.5, 65), (4, 2, 2, 69),
         (5, 0, 1, 74), (5, 1, 1, 72), (5, 2, 2, 70),
         (6, 0, 1.5, 70), (6, 1.5, 0.5, 69), (6, 2, 2, 67),
         (7, 0, 4, 69)]
# 4 구간: 높은 바이올린이 길게 우는 대선율
COUNTER = [(0, 0, 4, 74), (1, 0, 4, 74), (2, 0, 2, 77), (2, 2, 2, 76), (3, 0, 4, 74),
           (4, 0, 4, 75), (5, 0, 2, 74), (5, 2, 2, 75), (6, 0, 4, 76), (7, 0, 4, 73)]

# 16분음표 3-3-2 + 3-3-2 강세 (발을 구르는 느낌)
ACC16 = {0, 3, 6, 8, 11, 14}
OST = [0, 0, 1, 0, 2, 0, 1, 0, 0, 0, 1, 0, 3, 2, 1, 2]


def arena_layers():
    bpm, bars = 128, len(ARENA_PROG)
    calm = Song(bpm, bars, seed=1)
    epic = Song(bpm, bars, seed=2)
    b4 = calm.beat * 4
    st = calm.beat / 4  # 16분음표

    for bar, name in enumerate(ARENA_PROG):
        sec = bar // 8
        k8 = bar % 8
        nt = chord(name)
        root = nt[0] if nt[0] <= 50 else nt[0] - 12      # 낮은 뿌리음 D3 이하
        third, fifth = nt[1], nt[2]

        # ================= 조용한 층 =================
        # 바닥: 첼로+콘트라베이스 뿌리음을 마디 내내 (두 마디 같은 화음이면 이어서 길게)
        same_prev = bar > 0 and ARENA_PROG[bar - 1] == name and k8 % 2 == 1
        if not same_prev:
            ln = b4 * (2 if bar + 1 < bars and ARENA_PROG[bar + 1] == name and k8 % 2 == 0 else 1)
            calm.put(orch.note("vc_sus", root, ln, 0.35, rr=bar), calm.t(bar), 0.55, -0.25, 0.3)
            calm.put(orch.note("cb_sus", root - 12, ln, 0.4, rr=bar), calm.t(bar), 0.5, -0.1, 0.25)
            # 비올라: 화음 가운데 음 (3음 → 5음 순으로 흔들림 없이)
            calm.put(orch.note("vla_sus", third + 12 if third < 53 else third, ln, 0.25, rr=bar), calm.t(bar),
                     0.38, 0.15, 0.35)
        # 높은 바이올린 트레몰로: 숨죽인 긴장 (1구간 뒤 4마디부터, 4구간은 쉼)
        if (sec > 0 or k8 >= 4) and sec != 3 and k8 % 2 == 0:
            m = fifth + 12 if fifth + 12 >= 62 else fifth + 24
            calm.put(orch.note("vln_trem", m, b4 * 2, 0.1, rr=bar), calm.t(bar), 0.26, 0.35, 0.45)
        # 심장처럼 뛰는 낮은 첼로 스피카토 (1·3박 강, 엇박 약)
        for bt, d in ((0, 0.55), (0.75, 0.3), (2, 0.5), (2.75, 0.3)):
            calm.put(orch.note("vc_spic", root, st * 1.2, d, rr=bar * 4 + int(bt)), calm.t(bar, bt), 0.45, -0.3, 0.2,
                     human=0.004)
        # 두 마디마다 여린 팀파니
        if k8 % 2 == 0:
            calm.put(orch.timpani(root - 12 if root > 45 else root, 0.25, rr=bar), calm.t(bar), 0.5, 0.0, 0.3)
        # 구간 끝: 팀파니 굴리기로 다음 구간을 예고
        if k8 == 7:
            calm.put(orch.timpani(45, 0.4, roll=True, dur=b4), calm.t(bar), 0.35, 0.0, 0.3)

        # ================= 긴박한 층 =================
        tones = [root + 12, fifth if fifth >= 55 else fifth + 12, third + 12, root + 24]
        tones = [m + 12 if m < 55 else m for m in tones]
        drive = [0.75, 0.85, 0.95, 0.8, 1.0, 0.95][sec]
        # 바이올린 16분음표 스피카토 (3구간부터 비올라가 한 옥타브 아래 겹침)
        for k in range(16):
            acc = k in ACC16
            m = tones[OST[k]]
            epic.put(orch.note("vln_spic", m, st, 0.85 if acc else 0.4, rr=bar * 16 + k),
                     epic.t(bar, k / 4), (0.62 if acc else 0.48) * drive, 0.4, 0.22, human=0.003)
            if sec >= 2:
                epic.put(orch.note("vla_spic", m - 12, st, 0.8 if acc else 0.35, rr=bar * 16 + k + 1),
                         epic.t(bar, k / 4), (0.5 if acc else 0.38) * drive, 0.1, 0.22, human=0.003)
        # 첼로 8분음표: 뿌리음과 옥타브를 3-3-2 로
        for k in range(8):
            m = root + (12 if k in (2, 5) else 0)
            acc = k in (0, 3, 6)
            epic.put(orch.note("vc_spic", m, calm.beat / 2, 0.9 if acc else 0.5, rr=bar * 8 + k),
                     epic.t(bar, k / 2), (0.7 if acc else 0.5) * drive, -0.35, 0.2, human=0.003)
        # 팀파니: 3-3-2 (마디 앞부분) + 뒤에서 몰아치기
        tim = root - 12 if root > 47 else root
        for bt, d in ((0, 0.95), (0.75, 0.6), (1.5, 0.75), (2.5, 0.7), (3, 0.6), (3.5, 0.8)):
            if sec == 0 and bt > 2:
                continue
            epic.put(orch.timpani(tim if bt != 2.5 else tim + 7, d, rr=bar + int(bt * 4)), epic.t(bar, bt),
                     0.85 * drive, -0.05, 0.3)
        # 큰북: 마디 첫 박 (5구간은 3박에도)
        epic.put(orch.bass_drum(0.75 * drive, rr=bar), epic.t(bar), 0.7, 0.0, 0.35)
        if sec == 4:
            epic.put(orch.bass_drum(0.6, rr=bar + 1), epic.t(bar, 2), 0.55, 0.0, 0.35)
        # 금관 바탕: 트롬본 화음 + 튜바 뿌리음 (2구간부터, 짧게 끊었다 다시 부풀기)
        if sec >= 1:
            dyn = 0.55 if sec in (1, 3) else 0.8
            for j, m in enumerate((root + 12, third + 12 if third + 12 <= 62 else third, fifth if fifth >= 50 else fifth + 12)):
                epic.put(orch.note("tbn", m, calm.beat * 1.4, dyn, rr=bar + j), epic.t(bar), 0.32, -0.15 + 0.15 * j, 0.35)
                epic.put(orch.note("tbn", m, calm.beat * 1.8, dyn * 0.85, rr=bar + j + 1), epic.t(bar, 2), 0.28,
                         -0.15 + 0.15 * j, 0.35)
            epic.put(orch.note("tuba", root - 12 if root - 12 >= 31 else root, b4 * 0.9, dyn, rr=bar), epic.t(bar),
                     0.45, -0.1, 0.25)
        # 심벌: 구간 첫 박
        if k8 == 0 and sec > 0:
            epic.put(orch.cymbal("crash_hit_ff_loose" if sec != 4 else "crash_hit_fff_loose"), epic.t(bar), 0.5, 0.25, 0.4)
        # 구간 끝 마디: 심벌 굴리기로 끌어올림 + 팀파니 굴리기
        if k8 == 7:
            epic.put(orch.cymbal("susp_hit_softmall_roll2_cresc")[:, : n_of(b4)], epic.t(bar), 0.55, -0.2, 0.4)
            epic.put(orch.timpani(tim, 0.85, roll=True, dur=b4), epic.t(bar), 0.6, 0.0, 0.3)

    # 주제: 2구간은 호른 여리게(조용한 층에도 아주 옅게), 5구간은 호른 둘+트럼펫으로 크게
    for (b, bt, ln, m) in THEME:
        d = ln * calm.beat * 0.98
        calm.put(orch.note("horn", m - 12, d, 0.25, rr=b), calm.t(8 + b, bt), 0.4, -0.15, 0.45)
        epic.put(orch.note("horn", m, d, 0.6, rr=b), epic.t(8 + b, bt), 0.55, -0.2, 0.4)
        epic.put(orch.note("horn", m, d, 0.95, rr=b), epic.t(32 + b, bt), 0.65, -0.2, 0.4)
        epic.put(orch.note("horn", m - 12, d, 0.9, rr=b + 1), epic.t(32 + b, bt), 0.5, -0.3, 0.4)
        epic.put(orch.note("tpt", m + 12 if m + 12 <= 81 else m, d, 0.8, rr=b), epic.t(32 + b, bt), 0.42, 0.2, 0.4)
    # 4구간 대선율: 높은 바이올린 길게
    for (b, bt, ln, m) in COUNTER:
        epic.put(orch.note("vln_sus", m, ln * calm.beat, 0.8, rr=b), epic.t(24 + b, bt), 0.5, 0.3, 0.45)
    # 6구간: 트럼펫이 길게 버티며 처음으로 넘김
    for i, m in enumerate((70, 72, 74, 70, 74, 74, 76, 73)):
        epic.put(orch.note("tpt", m, b4 * 0.95, 0.7, rr=i), epic.t(40 + i), 0.36, 0.2, 0.4)

    # 조용한 층만 틀면 둘 다 틀었을 때보다 약 8 dB 작게 (작지만 분명히 들리게)
    c = tone(calm.loop(2.3, 0.32)) * 2.2
    e = tone(epic.loop(2.3, 0.32))
    # 둘 다 틀었을 때 -16 dB, 조용한 층만이면 그보다 한참 작게 (비율은 악보 그대로)
    c, e = [level(x, -16.0, ref=c + e) for x in (c, e)]
    c, e = peak_guard(c, e)
    return c, e


# ------------------------------------------------------------------
# 처음 화면 (G단조, 80 BPM, 16마디): 같은 주제를 따뜻하게
# ------------------------------------------------------------------

def menu():
    s = Song(80, 16, seed=3)
    b4 = s.beat * 4
    prog = ["Gm", "Eb", "Bb", "F", "Gm", "Eb", "Cm", "D",
            "Gm", "Eb", "Bb", "F", "Cm", "Gm", "Eb", "D"]
    for bar, name in enumerate(prog):
        nt = chord(name)
        root = nt[0] if nt[0] <= 50 else nt[0] - 12
        s.put(orch.note("vc_sus", root, b4, 0.4, rr=bar), s.t(bar), 0.5, -0.25, 0.35)
        s.put(orch.note("cb_sus", root - 12, b4, 0.35, rr=bar), s.t(bar), 0.4, -0.1, 0.3)
        s.put(orch.note("vla_sus", nt[1] + 12 if nt[1] < 55 else nt[1], b4, 0.3, rr=bar), s.t(bar), 0.4, 0.1, 0.4)
        s.put(orch.note("vln_sus", nt[2] + 12 if nt[2] + 12 <= 74 else nt[2], b4, 0.25, rr=bar), s.t(bar), 0.32, 0.3, 0.45)
        # 부드러운 걸음: 비올라 스피카토 8분음표 아르페지오 (5마디부터)
        if bar >= 4:
            arp = [nt[0] + 12, nt[1] + 12, nt[2] + 12, nt[1] + 12] * 2
            for k, m in enumerate(arp):
                m = m - 12 if m > 74 else m
                s.put(orch.note("vla_spic", m, s.beat / 2, 0.55 if k % 4 == 0 else 0.3, rr=bar * 8 + k),
                      s.t(bar, k / 2), 0.4, 0.2, 0.3, human=0.005)
        if bar % 4 == 0:
            s.put(orch.timpani(43, 0.3, rr=bar), s.t(bar), 0.45, 0.0, 0.35)
    melody = [(8, 0, 2, 74), (8, 2, 1, 72), (8, 3, 1, 70), (9, 0, 3, 70), (9, 3, 1, 67),
              (10, 0, 2, 70), (10, 2, 1, 72), (10, 3, 1, 74), (11, 0, 4, 72),
              (12, 0, 2, 75), (12, 2, 1, 74), (12, 3, 1, 72), (13, 0, 3, 74), (13, 3, 1, 70),
              (14, 0, 2, 70), (14, 2, 2, 72), (15, 0, 4, 69)]
    for (b, bt, ln, m) in melody:
        s.put(orch.note("horn", m - 12, ln * s.beat * 0.98, 0.5, rr=b), s.t(b, bt), 0.6, -0.15, 0.45)
    out = tone(s.loop(2.6, 0.36))
    return peak_guard(level(out, -19.0))[0]


# ------------------------------------------------------------------
# 승리 / 패배 (짧게)
# ------------------------------------------------------------------

def victory():
    s = Song(120, 2, seed=4, tail=4.0)
    for i, m in enumerate((62, 65, 69)):
        s.put(orch.note("tpt", m + 12, s.beat * 0.45, 0.8, rr=i), s.t(0, i * 0.33), 0.5, 0.2, 0.35)
        s.put(orch.note("horn", m, s.beat * 0.45, 0.8, rr=i), s.t(0, i * 0.33), 0.5, -0.2, 0.35)
    end = s.t(0, 1)
    for j, m in enumerate((62, 66, 69, 74)):
        s.put(orch.note("horn", m, s.beat * 3.5, 0.9, rr=j), end, 0.45, -0.3 + 0.2 * j, 0.4)
    s.put(orch.note("tpt", 78, s.beat * 3.5, 0.9), end, 0.4, 0.25, 0.4)
    for j, m in enumerate((50, 57, 62)):
        s.put(orch.note("tbn", m, s.beat * 3.5, 0.85, rr=j), end, 0.35, -0.1, 0.4)
    s.put(orch.note("tuba", 38, s.beat * 3.5, 0.8), end, 0.45, 0.0, 0.3)
    for m in (74, 78, 81):
        s.put(orch.note("vln_sus", m, s.beat * 3.5, 0.8), end, 0.3, 0.35, 0.45)
    s.put(orch.note("vc_sus", 50, s.beat * 3.5, 0.8), end, 0.4, -0.3, 0.35)
    s.put(orch.timpani(45, 0.8, roll=True, dur=s.beat), 0.0, 0.5, 0.0, 0.3)
    s.put(orch.timpani(38, 1.0), end, 0.9, 0.0, 0.35)
    s.put(orch.bass_drum(0.9), end, 0.7, 0.0, 0.35)
    s.put(orch.cymbal("crash_hit_fff_loose"), end, 0.6, 0.2, 0.45)
    return peak_guard(level(tone(s.oneshot(2.4, 0.35)), -16.0))[0]


def defeat():
    s = Song(72, 2, seed=5, tail=4.5)
    for i, m in enumerate((58, 57, 55)):
        ln = s.beat * (0.95 if i < 2 else 3.2)
        s.put(orch.note("horn", m, ln, 0.35, rr=i), s.t(0, i), 0.55, -0.15, 0.45)
    end = s.t(0, 2)
    s.put(orch.note("vc_sus", 43, s.beat * 3.2, 0.4), s.t(0, 1.5), 0.5, -0.3, 0.4)
    s.put(orch.note("cb_sus", 31, s.beat * 3.2, 0.4), s.t(0, 1.5), 0.45, -0.1, 0.35)
    s.put(orch.note("vla_sus", 58, s.beat * 3.2, 0.3), s.t(0, 1.5), 0.35, 0.15, 0.45)
    s.put(orch.note("vln_sus", 62, s.beat * 3.2, 0.25), s.t(0, 1.5), 0.3, 0.3, 0.5)
    s.put(orch.timpani(43, 0.55), end, 0.8, 0.0, 0.4)
    return peak_guard(level(tone(s.oneshot(2.8, 0.4)), -18.0))[0]


# ------------------------------------------------------------------

def save_ogg(name, x):
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, name + ".wav")
        write_wav(wav, x, peak_db=None, stereo=True)
        dst = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", dst], check=True)
    rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
    print(f"{name}: {x.shape[1] / SR:.1f}s  {os.path.getsize(dst) / 1e6:.2f} MB  rms {rms:.1f} dB  peak {np.abs(x).max():.2f}")


def update_bank():
    """scripts/audio/sound_bank.gd 의 MUSIC 목록만 지금 audio/music/ 에 맞게 다시 쓴다 (효과음 부분은 그대로)."""
    import re
    bank = os.path.join(ROOT, "scripts", "audio", "sound_bank.gd")
    lines = ["const MUSIC := {"]
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".ogg"):
            lines.append(f'\t"{f[:-4]}": preload("res://audio/music/{f}"),')
    lines.append("}")
    with open(bank, encoding="utf-8") as fh:
        text = fh.read()
    text = re.sub(r"const MUSIC := \{.*?\n\}", lambda _m: "\n".join(lines), text, count=1, flags=re.S)
    with open(bank, "w", encoding="utf-8") as fh:
        fh.write(text)


def build(name):
    if name == "arena":
        c, e = arena_layers()
        save_ogg("arena", c)
        save_ogg("arena_epic", e)
    else:
        save_ogg(name, globals()[name]())


if __name__ == "__main__":
    for nm in sys.argv[1:] or ["arena", "menu", "victory", "defeat"]:
        build(nm)
    update_bank()
