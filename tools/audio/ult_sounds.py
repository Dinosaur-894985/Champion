"""무기별 필살기 15종 소리 (2026-12-24, 새 이펙트 scripts/combat/ult_fx.gd · giant_fx.gd 에 맞춤).

예전엔 필살기마다 소리가 하나라서, 그 안에 녹아 있는 '쾅' 이 화면에서 터지는 때와 어긋났다
(빗나갔는데 때리는 소리, 쏜 다음에 시위 당기는 소리). 이제 셋으로 나눈다.

  sp_<효과>          휘두르기 시작하는 순간 (전투 코드가 낸다). 여기엔 '맞는 소리' 를 넣지 않는다
  ult_<일>           이펙트가 터지는 바로 그 순간 (UltFx / GiantFx 가 낸다): 땅에 꽂힘, X자 베기, 벼락...
  ult_<이름>_loop    이어지는 동안 (이펙트 노드에 붙어 같이 사라진다): 소용돌이, 회오리, 모으기...

도는 소리는 화면에서 도는 빠르기와 박자가 같다 (숫자를 바꾸면 둘 다 바꿀 것).
띵띵 울리는 종소리·긴 사인파는 쓰지 않는다 (사용자 요청 2026-12-06).
make_sfx.py 가 함께 부른다.
"""
import numpy as np

from materials import (boom, chain_rattle, crack, dense, kn, loopable, norm, present, rec, rubble, seq)
from samples import ken, oc, seg, vs
from synth import T, ad, at, bell, bp, drive, drop_sine, expenv, hp, lp, mix, n_of, noise, reverb, svf

# 화면에서 도는 빠르기 (초당 바퀴)
VORTEX_TURNS = 1.7              # UltKit.Vortex: age * TAU * 1.7
ORBIT_TURNS, BLADES = 1.6, 6    # UltKit.Orbit: _spin += delta * TAU * 1.6
WHEEL_TURNS = 24.0 / (2 * np.pi)   # UltFx.Wheel: phase = _t * 24


def roar(r, d, lo=180, hi=1400, attack=0.25):
    """불길·바람이 '화악' 이는 소리: 낮은 잡음이 불규칙하게 펄럭인다."""
    flap = lp(noise(d, r), 14) * 9.0
    x = bp(noise(d, r), lo, hi) * np.clip(0.65 + flap, 0.15, 1.6)
    return norm(x * bell(d, attack, 1.3))


def zap(r, d, dens=0.985, k=6.0):
    """전기가 '빠지직': 드문드문 튀는 거친 잡음 (삐- 하는 음은 없다)."""
    n = n_of(d)
    gate = (r.uniform(0, 1, n) > dens).astype(float)
    x = np.convolve(gate * r.uniform(-1, 1, n), np.exp(-np.arange(90) / 14.0), "same")
    x = hp(x, 900) + bp(noise(d, r), 1800, 7000) * np.repeat(r.uniform(0, 1, n // 400 + 1) > 0.55, 400)[:n] * 0.5
    return norm(x * expenv(d, k))


def swing(take, ratio, low=0.35):
    """무거운 휘두르기 녹음 + 밑에 한 번 더 낮춘 것."""
    a = norm(rec("SWSH_Swoosh_OS", take, ratio))
    return mix(a, norm(rec("SWSH_Swoosh_OS", take % 6 + 1, ratio * 0.62)) * low)


def slash(k, ratio=1.0):
    return norm(vs(ken("knifeSlice" if k % 2 == 0 else "knifeSlice2"), ratio))


def debris(r, d, count, big=1.0):
    """뒤늦게 떨어지는 돌조각. 진짜 돌 부딪힘을 섞어 묵직하게."""
    x = rubble(r, d, count, 3.0 / d, 220, 2600)
    stones = [(r.uniform(0.12, d * 0.8), norm(kn("impactMining", int(r.integers(5)), r.uniform(0.6, 0.95))) * r.uniform(0.12, 0.3) * big) for _ in range(5)]
    return mix(x * 0.8, seq(*stones))


# ------------------------------------------------------------------
# 휘두르기 시작 (sp_)
# ------------------------------------------------------------------

def sp_vow(r, i):
    # 칼을 세우는 '철컹' + 기운이 조여 드는 바람 (맞는 소리는 받아쳤을 때만)
    return reverb(seq((0.0, dense(mix(norm(kn("impactPlate_heavy", 1, 0.75)), norm(kn("impactSoft_heavy", 2, 0.6)) * 0.7), 1.8) * 0.9),
                      (0.02, norm(ken("drawKnife2")) * 0.55),
                      (0.05, norm(rec("WHSH_WhooshMedium_OS", 1, 0.6))[::-1] * 0.45)), 0.9, 0.22, r)


def sp_colossus(r, i):
    # 큰 칼이 머리 위에서 떨어지는 바람 (땅이 갈라지는 소리는 ult_fissure)
    return reverb(mix(swing(6, 0.6, 0.6), norm(ken("chop")) * 0.4, roar(r, 0.5, 120, 900, 0.15) * 0.5), 0.8, 0.18, r)


def sp_dance(r, i):
    # 그림자로 사라지는 '훅' + 옷자락 (베는 소리는 한 번 벨 때마다)
    return reverb(seq((0.0, norm(kn("impactSoft_medium", 2, 0.7)) * 0.7), (0.0, norm(rec("WHSH_WhooshMedium_OS", 2, 0.75)) * 0.9),
                      (0.0, norm(rec("CLOTHMvmt_ClothingMovement_OS", 2, 1.1)) * 0.5), (0.0, roar(r, 0.35, 150, 700, 0.1) * 0.5)), 0.8, 0.25, r)


def sp_javelin(r, i):
    # 온몸으로 던지는 '후웅' + 창에 감긴 번개
    return reverb(mix(swing(3, 0.72, 0.6), norm(rec("WHSH_WhooshMedium_OS", 3, 1.05)) * 0.6, zap(r, 0.45, 0.988) * 0.35,
                      norm(kn("impactSoft_heavy", 1, 0.7)) * 0.6), 0.9, 0.22, r)


def sp_spinwall(r, i):
    # 봉이 확 돌기 시작한다 (도는 동안은 ult_wheel_loop)
    return reverb(seq((0.0, norm(ken("clothBelt")) * 0.4), (0.0, swing(1, 0.8, 0.5)), (0.14, swing(4, 0.95, 0.3) * 0.7)), 0.7, 0.18, r)


def sp_orbit(r, i):
    # 여섯 장이 '촤라락' 펼쳐진다
    parts = [(0.0, norm(ken("drawKnife1")) * 0.6), (0.0, norm(kn("impactSoft_medium", 0, 0.7)) * 0.7), (0.0, norm(rec("WHSH_WhooshMedium_OS", 3, 0.85)) * 0.7)]
    parts += [(0.03 + k * 0.035, norm(kn("impactMetal_light", k, 1.0 + 0.03 * k)) * 0.35) for k in range(6)]
    return reverb(seq(*parts), 0.7, 0.2, r)


def sp_meteor(r, i):
    # 불을 두르고 파고든다: 발로 땅을 박차는 '쿵' + '화악'
    return reverb(seq((0.0, dense(norm(kn("impactSoft_heavy", 3, 0.6)), 1.6) * 0.8), (0.0, norm(rec("FEETHmn_ShoeConcreteLand_OS", 1, 0.8)) * 0.4),
                      (0.0, roar(r, 0.65, 130, 1700, 0.18) * 1.0), (0.0, swing(4, 0.7, 0.5) * 0.7)), 0.8, 0.2, r)


def sp_vortex(r, i):
    # 사슬을 확 풀어 던진다
    return reverb(seq((0.0, chain_rattle(r, 0.55, 0.9, 1) * 0.9), (0.0, swing(2, 0.7, 0.6) * 0.9), (0.0, norm(kn("impactMetal_medium", 1, 0.7)) * 0.35)), 0.8, 0.2, r)


def sp_snipe(r, i):
    # 시위를 놓는 '투웅': 짧고 두껍게 (당기는 소리는 모으는 동안 ult_draw_loop)
    string = lp(drop_sine(0.22, 230, 95, 30) * expenv(0.22, 20), 900)
    return mix(dense(string, 2.5) * 0.7, norm(kn("impactWood_heavy", 2, 0.85)) * 0.5, norm(rec("WHSH_WhooshSmall_OS", 1, 1.2)) * 0.5, crack(r, 0.02, 1500, 200) * 0.4)


def sp_leap(r, i):
    # 땅을 박차고 솟는다 (떨어지는 '콰앙' 은 진짜 닿을 때 ult_leap_land)
    return reverb(seq((0.0, dense(mix(norm(kn("impactSoft_heavy", 0, 0.55)), norm(rec("FEETHmn_ShoeConcreteLand_OS", 2, 0.65)) * 0.7), 1.8) * 0.9),
                      (0.02, swing(5, 0.62, 0.6) * 0.9), (0.02, rubble(r, 0.4, 35, 9, 250, 2600) * 0.5)), 0.9, 0.2, r)


def sp_gundance(r, i):
    # 몸을 낮추며 노리쇠를 당긴다 (구르기·총소리는 그때그때)
    return reverb(seq((0.0, norm(ken("metalLatch")) * 0.7), (0.0, norm(kn("impactPlate_medium", 0, 0.7)) * 0.4), (0.03, norm(rec("CLOTHMvmt_MovementWithGear_OS", 1, 1.0)) * 0.7)), 0.6, 0.15, r)


def sp_bulwark(r, i):
    # 빛 방패가 펼쳐지는 '텅' + 달려 나가는 발
    return reverb(seq((0.0, dense(mix(norm(kn("impactPlate_heavy", 2, 0.6)), norm(kn("impactMetal_heavy", 1, 0.6)) * 0.5, norm(kn("impactSoft_heavy", 4, 0.55)) * 0.8), 2.0)),
                      (0.06, swing(3, 0.65, 0.5) * 0.7), (0.1, norm(rec("CLOTHMvmt_MovementWithGear_OS", 4, 0.9)) * 0.4)), 1.0, 0.22, r)


def sp_reap(r, i):
    # 아주 큰 낫이 앞을 휩쓸고(0.16초), 넋이 안으로 끌려온다(0.5초까지 거꾸로 부는 바람)
    pull = norm(rec("SWSH_Swoosh_OS", 5, 0.62))[::-1][-n_of(0.45):]
    moan = svf(noise(0.5, r), np.linspace(900, 260, n_of(0.5)), 3.5) * bell(0.5, 0.6, 1.4)
    return reverb(seq((0.0, swing(6, 0.7, 0.7)), (0.02, slash(1, 0.55) * 0.5), (0.05, pull * 0.6), (0.05, norm(moan) * 0.35)), 1.1, 0.28, r)


def sp_tempest(r, i):
    # 두 부채를 크게 부쳐 바람을 민다
    return reverb(mix(swing(4, 0.62, 0.8), roar(r, 0.8, 160, 1500, 0.15) * 0.8, norm(ken("cloth2")) * 0.5), 1.0, 0.22, r)


def sp_bolt(r, i):
    # 주문: 지팡이로 땅을 짚고 하늘로 기운이 오른다
    air = svf(noise(0.55, r), np.geomspace(250, 3500, n_of(0.55)), 1.6) * bell(0.55, 0.75, 1.4)
    return reverb(mix(norm(seg(oc("MAGSpel_MagicSpell_OS", 2), 0.0, 1.0, 0.003, 0.4)) * 0.5, norm(air) * 0.5, norm(kn("impactWood_heavy", 0, 0.7)) * 0.7,
                      zap(r, 0.5, 0.99, 3.0) * 0.25), 1.1, 0.28, r)


# ------------------------------------------------------------------
# 터지는 순간 (ult_)
# ------------------------------------------------------------------

def windup(r, i):
    # 내 필살기 발동: 준비가 0.1~0.3초로 짧아서 앞에서 바로 '훅' 하고 기운이 솟는다 (예전엔 0.6초에 커져서 휘두른 뒤에 들렸다)
    return reverb(mix(dense(mix(norm(kn("impactSoft_heavy", 2, 0.5)), drop_sine(0.4, 130, 48, 14) * expenv(0.4, 9)), 1.8) * 0.8,
                      roar(r, 0.4, 200, 2600, 0.3) * 0.5, norm(ken("drawKnife1")) * 0.35, norm(rec("CLOTHMvmt_MovementWithGear_OS", 3, 1.0)) * 0.3), 0.8, 0.22, r)


def ult_hit(r, i):
    # 필살기에 제대로 맞은 순간: 무기 소리 밑에 깔리는 묵직한 한 방
    return reverb(mix(boom(r, 0.9, 0.55, 0.3), norm(rec("FGHTImpt_PunchHarder_OS", i + 1, 0.8)) * 0.7), 0.6, 0.1, r)


def ult_fissure(r, i):
    # 대검: '쾅' → 0.4초 동안 앞으로 달려 나가며 갈라지는 땅 → 떨어지는 돌
    run = [(0.03 + k * 0.055, norm(kn("impactMining", (k + i) % 5, 0.5 + 0.03 * k)) * (0.62 - 0.06 * k)) for k in range(7)]
    return reverb(seq((0.0, boom(r, 1.45, 1.3, 0.9) * 1.1), (0.0, norm(kn("impactMetal_heavy", 4, 0.5)) * 0.3), *run, (0.05, roar(r, 0.9, 90, 1100, 0.2) * 0.55),
                      (0.12, debris(r, 1.2, 90) * 0.55)), 1.5, 0.24, r)


def ult_cross(r, i):
    # X자 베기: 엇갈린 두 번의 큰 '촤악' (0.05초 사이) + 묵직한 끝
    return reverb(seq((0.0, slash(i, 0.8)), (0.05, slash(i + 1, 0.68)), (0.0, swing(2 + i, 0.95, 0.4) * 0.6),
                      (0.04, norm(rec("WEAPSwrd_SwordClash_OS", 1, 0.62)) * 0.3), (0.05, boom(r, 0.95, 0.6, 0.3) * 0.85)), 0.9, 0.2, r)


def ult_parry(r, i):
    # 받아친 순간 ('챙' 은 parry 가 낸다) 밑에서 공기가 '둥' 밀린다
    return reverb(mix(boom(r, 1.1, 0.7, 0.2), norm(kn("impactPlate_heavy", 3, 0.6)) * 0.5), 1.0, 0.25, r)


def ult_wave(r, i):
    # 날아가는 검기: 낮게 '부웅' 가르며 멀어진다
    return reverb(mix(swing(2, 0.7, 0.8), slash(1, 0.55) * 0.45, svf(noise(0.75, r), np.geomspace(1900, 350, n_of(0.75)), 1.6) * ad(0.75, 0.03, 4) * 0.5), 0.9, 0.22, r)


def ult_cut(r, i):
    # 쌍단검 연무 한 번: 짧고 날카로운데 밑이 단단하게
    return mix(norm(rec("WHSH_WhooshSmall_OS", i + 1, 0.95)) * 0.55, slash(i, 0.95 + 0.06 * i), at(dense(norm(kn("impactPunch_medium", i + 1, 0.85)), 1.8) * 0.7, 0.02),
               lp(noise(0.12, r), 500) * expenv(0.12, 26) * 0.5)


def ult_shatter(r, i):
    # 날아가던 것이 벽에 부딪혀 부서진다
    return reverb(mix(dense(norm(kn("impactMining", i + 1, 0.85)), 1.8), norm(kn("impactSoft_heavy", i, 0.75)) * 0.6, rubble(r, 0.45, 40, 9, 350, 3200) * 0.6), 0.6, 0.15, r)


def ult_spear_land(r, i):
    # 창이 꽂힌다: 나무가 울리는 '투웅' + 번개
    return reverb(mix(dense(mix(norm(kn("impactWood_heavy", 2, 0.62)), norm(kn("impactMetal_heavy", 0, 0.7)) * 0.5), 1.8), boom(r, 0.85, 0.5, 0.3) * 0.7,
                      zap(r, 0.45, 0.982, 7.0) * 0.5), 0.9, 0.2, r)


def ult_spear_slam(r, i):
    # 뒤따라 날아와 내리찍는다: '쾅' + 바닥을 타고 퍼지는 번개
    return reverb(seq((0.0, boom(r, 1.15, 0.9, 0.6)), (0.0, zap(r, 0.8, 0.978, 4.5) * 0.6), (0.02, norm(kn("impactMining", 2, 0.6)) * 0.5), (0.08, debris(r, 0.8, 45) * 0.45)), 1.1, 0.2, r)


def ult_gale(r, i):
    # 봉 마지막 쳐올리기: 바람이 위로 솟구친다
    up = svf(noise(0.7, r), np.geomspace(260, 3200, n_of(0.7)), 1.3) * bell(0.7, 0.35, 1.4)
    return reverb(mix(boom(r, 0.95, 0.6, 0.4) * 0.9, swing(6, 0.75, 0.6), norm(up) * 0.6, norm(kn("impactWood_heavy", 3, 0.7)) * 0.5), 1.0, 0.22, r)


def ult_orbit_fire(r, i):
    # 여섯 날이 한꺼번에 날아간다
    fly = [(k * 0.018, norm(rec("WHSH_WhooshSmall_OS", k % 3 + 1, 0.8 + 0.07 * k)) * 0.45) for k in range(6)]
    return reverb(seq((0.0, swing(4, 0.9, 0.5) * 0.9), (0.0, norm(kn("impactSoft_heavy", 1, 0.75)) * 0.6), (0.0, slash(0, 0.8) * 0.6), *fly), 0.8, 0.2, r)


def ult_fist(r, i):
    # 불주먹 한 방: '퍽' + '화륵'
    return mix(dense(mix(norm(rec("FGHTImpt_PunchHarder_OS", i + 1, 0.85)), norm(kn("impactPunch_heavy", i, 0.75)) * 0.8,
                         drop_sine(0.25, 170, 62, 30) * expenv(0.25, 14) * 0.7), 2.2), roar(r, 0.32, 250, 2400, 0.12) * 0.45)


def ult_fist_slam(r, i):
    # 내리꽂기: '쾅' + 불기둥
    return reverb(seq((0.0, boom(r, 1.25, 1.1, 0.7) * 1.1), (0.0, norm(rec("FGHTImpt_PunchHarder_OS", 1, 0.7)) * 0.6), (0.02, roar(r, 1.0, 100, 1500, 0.12) * 0.7),
                      (0.1, debris(r, 0.9, 55) * 0.45)), 1.2, 0.2, r)


def ult_vortex_end(r, i):
    # 소용돌이 끝 한 바퀴 베기 (칼자국 둘이 0.06초 사이)
    return reverb(seq((0.0, swing(6, 0.72, 0.6)), (0.0, chain_rattle(r, 0.4, 1.0, 2) * 0.6), (0.03, slash(0, 0.7) * 0.8), (0.09, slash(1, 0.62) * 0.7),
                      (0.05, boom(r, 1.05, 0.7, 0.4) * 0.8)), 1.0, 0.2, r)


def ult_snipe(r, i):
    # 빛줄기가 공기를 뚫는다: 채찍처럼 '짝' + 뒤따르는 '쿠웅' + 멀어지는 바람
    tail = svf(noise(1.0, r), np.geomspace(2600, 220, n_of(1.0)), 1.2) * ad(1.0, 0.01, 4)
    return reverb(mix(drive(crack(r, 0.05, 1500, 60) * 1.6, 2.0) * 0.8, boom(r, 1.1, 0.8, 0.3) * 0.9, norm(tail) * 0.5, norm(rec("WHSH_WhooshMedium_OS", 1, 1.15)) * 0.5), 1.5, 0.28, r)


def ult_leap_land(r, i):
    # 망치: '콰앙' → 흙기둥이 두 번에 걸쳐 솟고(0.03, 0.14초) → 돌이 쏟아진다
    return reverb(seq((0.0, boom(r, 1.6, 1.4, 1.0) * 1.15), (0.0, norm(rec("METLImpt_HammerAnvil_OS", 1, 0.42)) * 0.22),
                      (0.03, norm(kn("impactMining", 1, 0.5)) * 0.7), (0.14, norm(kn("impactMining", 3, 0.55)) * 0.55), (0.14, norm(kn("impactSoft_heavy", 2, 0.5)) * 0.5),
                      (0.1, debris(r, 1.4, 120, 1.3) * 0.65)), 1.6, 0.24, r)


def ult_shot(r, i):
    # 총소리(gun_shot) 밑에 깔리는 화약 '쿵'
    return reverb(mix(boom(r, 0.85, 0.45, 0.4), drive(lp(noise(0.2, r), 3000) * ad(0.2, 0.001, 24) * 1.5, 2.0) * 0.5), 0.8, 0.18, r)


def ult_bulwark_end(r, i):
    # 방패가 앞으로 터진다
    return reverb(seq((0.0, boom(r, 1.15, 0.9, 0.5)), (0.0, dense(norm(kn("impactPlate_heavy", 0, 0.6)), 1.6) * 0.6), (0.0, norm(kn("impactMetal_heavy", 2, 0.55)) * 0.35),
                      (0.03, roar(r, 0.6, 120, 1200, 0.1) * 0.5)), 1.1, 0.2, r)


def ult_reap_cut(r, i):
    # 거두어 베기: 머리 위에서 떨어지는 낫 + 바닥 + 넋이 솟는다
    ghost = svf(noise(1.1, r), 420 + 260 * np.sin(np.linspace(0, 5 * np.pi, n_of(1.1))), 4.0) * bell(1.1, 0.25, 1.3)
    return reverb(seq((0.0, slash(1, 0.58)), (0.0, swing(6, 0.85, 0.5) * 0.5), (0.03, boom(r, 1.3, 1.0, 0.5) * 1.05), (0.08, norm(ghost) * 0.4)), 1.5, 0.28, r)


def bolt_strike(r, i):
    # 벼락: 찢어지는 '빠직' → '콰광' → 멀리 구르는 울림
    roll = lp(noise(1.6, r), 260, 4) * (0.6 + 0.4 * np.sin(np.linspace(0, 9, n_of(1.6))) ** 2) * ad(1.6, 0.12, 2.0)
    return reverb(seq((0.0, drive(crack(r, 0.09, 1600, 34) * 2.0, 2.2) * 0.9), (0.0, zap(r, 1.1, 0.976, 3.0) * 0.5), (0.02, boom(r, 1.5, 1.3, 0.8) * 1.1),
                      (0.05, norm(roll) * 0.6), (0.12, debris(r, 0.9, 50) * 0.35)), 1.8, 0.28, r)


def ult_storm_end(r, i):
    # 회오리가 터진다
    return reverb(mix(boom(r, 1.2, 0.9, 0.7) * 0.9, roar(r, 1.0, 140, 2200, 0.08) * 0.8, swing(4, 0.6, 0.7) * 0.7), 1.3, 0.24, r)


# ------------------------------------------------------------------
# 이어지는 동안 (ult_*_loop)
# ------------------------------------------------------------------

def pulses(d, per_sec, sharp=2.0, phase=0.0):
    """한 번 돌 때마다 커지는 박자. d 안에 딱 떨어지게 부를 것."""
    return (0.5 + 0.5 * np.cos(2 * np.pi * (per_sec * T(d) - phase))) ** sharp


def charge_loop(r, i):
    # 대검 모으기: 땅이 낮게 떨고 잔돌이 구르며 불씨가 튄다
    def make(d):
        rum = drive(lp(noise(d, r), 150, 4) * 5.0 * (0.8 + 0.2 * np.sin(2 * np.pi * 7 * T(d))), 1.6)
        return mix(rum * 0.8, norm(bp(noise(d, r), 200, 700)) * 0.16, norm(rubble(r, d, 40, 0.01, 400, 3000)[:n_of(d)]) * 0.12,
                   (r.uniform(0, 1, n_of(d)) > 0.9994) * r.uniform(-1, 1, n_of(d)) * 0.5)[:n_of(d)]
    return loopable(make, 2.0)


def draw_loop(r, i):
    # 활 모으기: 활대가 삐걱이며 팽팽해지고 공기가 가늘게 떤다
    creak = norm(vs(ken("creak1"), 0.7))
    creak2 = norm(vs(ken("creak3"), 0.8))

    def make(d):
        x = bp(noise(d, r), 300, 1500) * (0.7 + 0.3 * np.sin(2 * np.pi * 11 * T(d))) * 0.35
        for t0, c in ((0.0, creak), (d * 0.5, creak2)):
            s, m = n_of(t0), min(len(c), n_of(d) - n_of(t0))
            x[s:s + m] += c[:m] * 0.55
        return x
    return loopable(make, 1.6)


def vortex_loop(r, i):
    # 사슬이 머리 위를 한 바퀴 돌 때마다 '후웅-차르륵'
    d = 4 / VORTEX_TURNS
    links = norm(np.concatenate([chain_rattle(r, 1.3, 1.0, 1), chain_rattle(r, 1.5, 1.0, 2), chain_rattle(r, 1.3, 0.95, 1)]))

    def make(dd):
        p = pulses(dd, VORTEX_TURNS, 1.5)
        air = norm(svf(noise(dd, r), 260 + 900 * p, 1.1)) * (0.2 + 0.8 * p)
        low = norm(lp(noise(dd, r), 170, 4)) * (0.3 + 0.7 * p)
        c = np.resize(links, n_of(dd)) * (0.25 + 0.75 * pulses(dd, VORTEX_TURNS, 1.5, 0.12))
        return air * 0.8 + low * 0.5 + c * 0.35
    return loopable(make, d)


def orbit_loop(r, i):
    # 날 여섯이 귀 옆을 스치는 '슈슈슈슉'
    d = 2 / ORBIT_TURNS

    def make(dd):
        p = pulses(dd, ORBIT_TURNS * BLADES, 1.2)
        turn = pulses(dd, ORBIT_TURNS, 1.0)
        return norm(bp(noise(dd, r), 700, 4200)) * (0.15 + 0.85 * p) * (0.6 + 0.4 * turn) + norm(bp(noise(dd, r), 120, 500)) * 0.35 * (0.5 + 0.5 * p)
    return loopable(make, d)


def wheel_loop(r, i):
    # 회전 방벽: 봉 양끝이 번갈아 지나가는 굵은 '웅웅웅'
    d = 6 / WHEEL_TURNS

    def make(dd):
        p = pulses(dd, WHEEL_TURNS * 2, 1.4)
        return norm(svf(noise(dd, r), 220 + 700 * p, 1.0)) * (0.15 + 0.85 * p) + norm(lp(noise(dd, r), 160, 4)) * 0.6 * (0.35 + 0.65 * p)
    return loopable(make, d)


def rush_loop(r, i):
    # 방패를 앞세우고 땅을 밀고 간다
    def make(d):
        gr = np.clip(0.6 + lp(noise(d, r), 18) * 7.0, 0.1, 1.6)
        return norm(lp(noise(d, r), 190, 4)) * 0.9 + norm(bp(noise(d, r), 250, 1600) * gr) * 0.5
    return loopable(make, 1.5)


def storm_loop(r, i):
    # 회오리: 높낮이가 천천히 도는 바람 + 낮은 울림
    d = 2.4

    def make(dd):
        w = 2 * np.pi * T(dd) / d
        howl = norm(svf(noise(dd, r), 520 + 260 * np.sin(w * 3) + 120 * np.sin(w * 5), 2.2))
        return howl * (0.7 + 0.3 * np.sin(w * 4)) * 0.6 + norm(lp(noise(dd, r), 180, 4)) * 0.6 + norm(bp(noise(dd, r), 1200, 4500)) * 0.18
    return loopable(make, d)


# 이름 -> (만드는 함수, 변형 수, 들리는 크기). 크기 어림: 보통 맞는 소리 -12, 크게 맞음 -8.6, 필살기가 터지는 순간 -8.5 안팎.
# 한순간에 무기 소리 + hit_big + ult_hit + 터지는 소리가 겹치므로 하나하나는 욕심내지 않는다 (겹친 합은 게임에서 녹음해 재 볼 것)
ONE_SHOT = {
    "special_windup": (windup, 1, -11.0),
    "sp_vow": (sp_vow, 1, -11.5), "sp_colossus": (sp_colossus, 1, -10.5), "sp_dance": (sp_dance, 1, -11.5), "sp_javelin": (sp_javelin, 1, -9.5),
    "sp_spinwall": (sp_spinwall, 1, -11.0), "sp_orbit": (sp_orbit, 1, -11.0), "sp_meteor": (sp_meteor, 1, -9.0), "sp_vortex": (sp_vortex, 1, -10.0),
    "sp_snipe": (sp_snipe, 1, -11.0), "sp_leap": (sp_leap, 1, -9.5), "sp_gundance": (sp_gundance, 1, -13.0), "sp_bulwark": (sp_bulwark, 1, -8.8),
    "sp_reap": (sp_reap, 1, -9.0), "sp_tempest": (sp_tempest, 1, -9.0), "sp_bolt": (sp_bolt, 1, -11.0),
    "ult_hit": (ult_hit, 2, -12.0),
    "ult_fissure": (ult_fissure, 2, -8.0), "ult_cross": (ult_cross, 2, -9.3), "ult_parry": (ult_parry, 1, -9.0), "ult_wave": (ult_wave, 1, -9.5),
    "ult_cut": (ult_cut, 3, -11.0), "ult_shatter": (ult_shatter, 2, -11.0), "ult_spear_land": (ult_spear_land, 1, -10.3),
    "ult_spear_slam": (ult_spear_slam, 1, -8.5), "ult_gale": (ult_gale, 1, -9.5), "ult_orbit_fire": (ult_orbit_fire, 1, -9.5),
    "ult_fist": (ult_fist, 3, -9.5), "ult_fist_slam": (ult_fist_slam, 1, -8.2), "ult_vortex_end": (ult_vortex_end, 1, -9.3),
    "ult_snipe": (ult_snipe, 1, -8.7), "ult_leap_land": (ult_leap_land, 2, -7.7), "ult_shot": (ult_shot, 2, -11.0),
    "ult_bulwark_end": (ult_bulwark_end, 1, -8.7), "ult_reap_cut": (ult_reap_cut, 1, -8.5), "bolt_strike": (bolt_strike, 1, -8.0),
    "ult_storm_end": (ult_storm_end, 1, -9.0),
}
LOOPS = {
    "ult_charge_loop": (charge_loop, -17.0), "ult_draw_loop": (draw_loop, -20.0), "ult_vortex_loop": (vortex_loop, -15.0),
    "ult_orbit_loop": (orbit_loop, -20.0), "ult_wheel_loop": (wheel_loop, -15.0), "ult_rush_loop": (rush_loop, -15.0), "ult_storm_loop": (storm_loop, -14.0),
}


def pressed(fn):
    """터지는 소리는 마지막에 한 번 더 눌러 꽉 차게 한다."""
    return lambda r, i: dense(present(fn(r, i)), 1.7)


def register(add, add_loop):
    for name, (fn, variants, level) in ONE_SHOT.items():
        add(name, (lambda f: lambda r, i: hp(f(r, i), 50, 4))(fn) if name.startswith("sp_") else pressed(fn), variants, level=level)
    for name, (fn, level) in LOOPS.items():
        add_loop(name, fn, level=level)
