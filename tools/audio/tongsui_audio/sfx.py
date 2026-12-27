"""界面音和几个仪式性的声音（行动、脚步在 foley.py，这里只管登记和响度）。

界面音的材料只用三样：纸、木头、印泥——和画面的孔版套色是一家。
没有「叮」「咻」这类电子提示音。
"""
from __future__ import annotations

import numpy as np

from . import amb, field, foley, inst
from .dsp import (SR, Mix, bp, bursts, fade, glue, hp, level, lp, midi, modal, moving_band, reson, reverb, rng_for, sec, softclip,
                  swell, times, to_stereo, trim, white)
from .music import P


def tap():
    """按钮：木头戳子落在纸上。"""
    rng = rng_for("tap")
    y = modal(sec(0.12), [410, 965, 1720], [0.035, 0.02, 0.01], [1.0, 0.5, 0.25], rng, 0.0015)
    y[: sec(0.02)] += lp(white(sec(0.02), rng), 2500) * np.linspace(1, 0, sec(0.02)) ** 2 * 0.3
    return y


def page():
    """换页：一张纸抽出来。"""
    rng = rng_for("page")
    d = sec(0.24)
    x = np.linspace(0, 1, d)
    y = moving_band(d, rng, 1800, 6500, 6.0, q=1.5) * np.sin(np.pi * x ** 0.6) ** 1.5
    return y + bursts(d, rng, 60, (0.002, 0.006), (2500, 8000)) * np.sin(np.pi * x) * 2


def toast():
    """提示：小木鱼一样的一下。"""
    rng = rng_for("toast")
    return modal(sec(0.3), [742, 1505, 2310], [0.07, 0.035, 0.015], [1.0, 0.35, 0.15], rng, 0.001)


def error():
    """不行：闷闷的两下，往下走。"""
    rng = rng_for("error")
    mx = Mix(0.5)
    for i, f in enumerate([300, 236]):
        mx.add(modal(sec(0.2), [f, f * 2.3, f * 3.9], [0.05, 0.02, 0.01], [1.0, 0.4, 0.2], rng, 0.002), 0.01 + i * 0.13, 0.9 - 0.2 * i)
    return mx.mono()


def key_tick():
    rng = rng_for("type")
    return modal(sec(0.05), [1650, 2900], [0.008, 0.005], [1.0, 0.5], rng, 0.001) * 0.6


def shake():
    """重新投胎：摇签筒。哗——哗——哗，掉出来一根。"""
    rng = rng_for("shake")
    mx = Mix(1.6)
    for i in range(3):
        d = sec(0.22)
        g = np.zeros(d)
        for _ in range(26):
            at = int(rng.integers(0, d - sec(0.02)))
            f = rng.uniform(1500, 3600)
            c = modal(sec(0.02), [f, f * 1.6], [0.004, 0.003], [1.0, 0.5], rng, 0.0008)
            g[at:at + len(c)] += c * rng.uniform(0.3, 1.0)
        mx.add(g * np.hanning(d) ** 0.5, 0.02 + i * 0.27, 0.8, pan=-0.2 + 0.2 * i)
    stick = modal(sec(0.15), [1250, 2140, 3350], [0.03, 0.02, 0.01], [1.0, 0.6, 0.3], rng, 0.001)
    mx.add(stick, 0.95, 0.9, pan=0.15)
    mx.add(stick * 0.4, 1.06, 0.9, pan=0.2)
    return reverb(mx.buf, 0.4, 0.1, 5000, 23)


def xingmu():
    """事件开场：醒木。说书的、说相声的，开口之前拍这一下。"""
    rng = rng_for("xingmu")
    y = modal(sec(0.5), [318, 742, 1630, 2890, 4400], [0.07, 0.045, 0.025, 0.012, 0.006], [1.0, 0.9, 0.7, 0.5, 0.3], rng, 0.002)
    y[: sec(0.006)] += white(sec(0.006), rng) * np.linspace(1, 0, sec(0.006)) * 0.9
    table = modal(sec(0.5), [96, 171], [0.1, 0.06], [0.7, 0.4])
    return reverb(softclip((y + table) * 1.3, 1.2), 0.7, 0.16, 4000, 25)


def stamp():
    """做了选择：盖章。"""
    rng = rng_for("stamp")
    thud = modal(sec(0.2), [128, 262, 540], [0.05, 0.03, 0.015], [1.0, 0.6, 0.3], rng, 0.003)
    paper = bp(white(sec(0.06), rng), 1500, 5000) * np.linspace(1, 0, sec(0.06)) ** 2 * 0.2
    thud[: len(paper)] += paper
    return thud


def cord():
    """拉线开关：咔、哒。"""
    rng = rng_for("cord")
    mx = Mix(0.5)
    mx.add(modal(sec(0.06), [3150, 4900, 1400], [0.008, 0.005, 0.012], [1.0, 0.6, 0.5], rng, 0.001), 0.01, 0.8)
    mx.add(modal(sec(0.09), [1820, 2950, 760], [0.012, 0.007, 0.02], [1.0, 0.6, 0.6], rng, 0.001), 0.075, 1.0)
    return reverb(mx.buf, 0.35, 0.1, 4000, 27)


def coin():
    """钢镚儿落在桌上。"""
    rng = rng_for("coin")
    mx = Mix(1.0)
    t, gap, v = 0.01, 0.13, 1.0
    for i in range(5):
        y = modal(sec(0.3), [5230, 7910, 11200, 3120], [0.07, 0.05, 0.03, 0.02], [1.0, 0.7, 0.4, 0.3], rng, 0.0008)
        mx.add(y, t, v)
        t += gap
        gap *= 0.6
        v *= 0.65
    return mx.mono()


def door_open():
    return amb.door(False, 0.25)


def door_close():
    return amb.door(True, 0.3)


def birth():
    """就这样，出生吧：八音盒上弦，然后头三个音。"""
    rng = rng_for("birth")
    mx = Mix(4.5)
    t, gap = 0.03, 0.12
    for i in range(8):
        y = modal(sec(0.05), [2100 * rng.uniform(0.95, 1.05), 3600, 880], [0.008, 0.005, 0.015], [1.0, 0.5, 0.5], rng, 0.001)
        mx.add(y, t, 0.5 + 0.04 * i, pan=-0.2)
        t += gap
        gap *= 0.9
    t += 0.25
    for i, deg in enumerate([3, 5, 6]):
        mx.add(inst.music_box(P(deg, 1), 1.2, 0.8), t + i * 0.42, 0.5, pan=0.1)
    mx.add(inst.music_box(P(6, 2), 1.0, 0.4), t + 2 * 0.42 + 0.21, 0.3, pan=0.25)
    return reverb(mx.buf, 1.6, 0.26, 4500, 37)


def day_end():
    """一天结束：拉灯，八音盒慢慢地「5 3 1」。"""
    mx = Mix(4.5)
    mx.add(to_stereo(cord().mean(axis=1)), 0.0, 0.8)
    for i, (deg, o, gap) in enumerate([(5, 1, 0.0), (3, 1, 0.62), (1, 1, 1.35)]):
        mx.add(inst.music_box(P(deg, o), 1.6, 0.7 - 0.06 * i), 0.55 + gap, 0.5, pan=-0.1 + 0.1 * i)
    return reverb(mx.buf, 2.0, 0.3, 4000, 39)


def death():
    """一声磬。然后什么都没有。"""
    rng = rng_for("death")
    fr, de, am = [], [], []
    for f, d, a in [(221.0, 5.5, 1.0), (608.0, 3.6, 0.6), (1164.0, 2.4, 0.4), (1870.0, 1.5, 0.25), (2710.0, 0.9, 0.15)]:
        for det in (1.0, 1.0032):
            fr.append(f * det)
            de.append(d)
            am.append(a)
    y = modal(sec(8.0), fr, de, am, rng, 0.004)
    y[: sec(0.03)] += lp(white(sec(0.03), rng), 800) * np.linspace(1, 0, sec(0.03)) ** 2 * 0.6
    return reverb(y * 0.3, 3.2, 0.35, 3500, 41)


def online():
    """TA 上线了：对门的门开了。"""
    return door_open()


def offline():
    return door_close()


# ---------------------------------------------------------- 爽感层 ----
# 做完一件事、过一道关、长大一截时的声音（client/scripts/ui/juice.gd、ui/reveal.gd）。还是纸、木头、印泥，
# 加两样：算盘珠（分数往上数，一颗一颗拨上去）和小铃。
# 有音高的都落在 D 宫五声上（D E F# A B），引擎再按五声调 pitch，和配乐不打架。
# 木头和铃是这里自己的（_bar、_bell），不借 inst 里配乐的乐器：配乐改了音色，这几个声音的响度不跟着变，
# mix_table.gd 里按响度量出来的数才一直算数。


def _bar(m: float, dur: float, vel: float = 0.8) -> np.ndarray:
    """软木头：木琴的一根键，毡头槌。泛音按木琴的调法 1 : 4 : 10（两个八度、再上一个大三度），都在五声里。"""
    f = midi(m)
    n = sec(max(dur, 0.15) + 0.6)
    tau = 0.42 * (330.0 / f) ** 0.4
    y = modal(n, [f, 4.0 * f, 10.0 * f], [tau, 0.05, 0.012], [1.0, 0.16 * vel, 0.04 * vel])
    rng = np.random.default_rng(int(m * 100) + 7)
    k = sec(0.01)
    y[:k] += lp(white(k, rng), 1100) * np.linspace(1, 0, k) ** 2 * 0.45 * vel  # 槌头落下那一下，闷的
    return fade(y * vel, 0.001, 0.04)


def _bell(m: float, dur: float, vel: float = 0.6) -> np.ndarray:
    """小铃：铜的，个头小，轻轻碰一下。泛音接近整数倍（音高清楚），每个泛音配一个差几赫兹的影子，
    两个拍出慢慢的「嗡」——金属的味儿从这儿来，不是纯正弦那种电子味。高的泛音短，不扎耳朵。"""
    f = midi(m)
    n = sec(max(dur, 0.2) + 1.2)
    tau = 0.9 * (880.0 / f) ** 0.5
    fr, de, am = [], [], []
    for r, d, a in [(1.0, tau, 1.0), (2.004, tau * 0.45, 0.22), (2.993, tau * 0.22, 0.07 * vel), (4.21, 0.05, 0.03 * vel)]:
        for det, g in ((1.0, 1.0), (1.0 + 2.4 / (f * r), 0.45)):  # 影子：差 2.4 Hz
            fr.append(f * r * det)
            de.append(d)
            am.append(a * g)
    y = modal(n, fr, de, am)
    rng = np.random.default_rng(int(m * 100) + 9)
    k = sec(0.003)
    y[:k] += bp(white(k, rng), 2000, 6000) * np.linspace(1, 0, k) * 0.05 * vel  # 碰上那一下
    return fade(y * vel * 0.7, 0.0005, 0.05)


def gain():
    """长了一点：木琴软软的一下，上面一颗小铃。引擎里按五声音阶调 pitch（juice.gd 的 SCALE），连着几下就往上走。"""
    rng = rng_for("gain")
    mx = Mix(1.0)
    mx.add(_bar(P(1, 1), 0.18, 0.75), 0.0, 0.85)
    mx.add(_bell(P(1, 2), 0.25, 0.4), 0.012, 0.3, pan=0.15)
    paper = bp(white(sec(0.03), rng), 2500, 6000) * np.linspace(1, 0, sec(0.03)) ** 2 * 0.05
    mx.add(paper, 0.0, 1.0)
    return reverb(mx.buf, 0.7, 0.14, 4500, 41)


def bead():
    """算盘珠子：拨上去「嗒」一下。木珠子有音高，调在 D6；reveal.gd 按五声给 pitch，一串数上去是 B D E F# A。
    原来的「嗒」在 2.4 kHz 上最响、几个分音不成音阶，现在基音在 1.2 kHz，上面只留八度和五度，碰的那一下也收窄了。"""
    rng = rng_for("bead")
    f = midi(P(1, 2))
    y = modal(sec(0.09), [f, 2.0 * f, 2.98 * f], [0.02, 0.007, 0.0035], [1.0, 0.4, 0.14], rng, 0.0)
    k = sec(0.0025)
    y[:k] += bp(white(k, rng), 1500, 4500) * np.linspace(1, 0, k) ** 1.5 * 1.1  # 「嗒」：木头碰木头
    y += modal(sec(0.09), [f / 2], [0.016], [0.35])  # 珠子碰到梁：低八度的一声闷响
    return fade(y, 0.0003, 0.02)


def seal():
    """盖大印：比做选择的章重，印泥压实了，木头桌子跟着闷响一下。过线、搭伴的印章都是它。
    桌子那几个共鸣调在 A2 E3 A4 F#5：揭晓时名次章按 pitch 1.12 放，落在 B2，也还在五声里。"""
    rng = rng_for("seal")
    mx = Mix(0.9)
    thud = modal(sec(0.35), [110.0, 164.8, 440.0, 740.0], [0.08, 0.05, 0.025, 0.012], [1.0, 0.6, 0.35, 0.18], rng, 0.004)
    mx.add(thud, 0.0, 1.0)
    squish = bp(white(sec(0.09), rng), 600, 2600) * np.linspace(1, 0, sec(0.09)) ** 1.5 * 0.25
    mx.add(squish, 0.006, 1.0)
    lift = bp(white(sec(0.05), rng), 1800, 5000) * np.sin(np.linspace(0, np.pi, sec(0.05))) * 0.05
    mx.add(lift, 0.22, 1.0)  # 抬起来，纸被印泥粘了一下
    return reverb(softclip(mx.buf * 1.2, 1.1), 0.5, 0.12, 3800, 43)


def passed():
    """够着线了：印章落下，小铃往上一串 5 6 1 3。配乐那边同时起 <阶段>_pass，这里只是盖章和一串亮的。"""
    mx = Mix(2.6)
    mx.add(to_stereo(seal().mean(axis=1)), 0.0, 0.85)
    for i, (deg, o) in enumerate([(5, 1), (6, 1), (1, 2), (3, 2)]):
        mx.add(_bell(P(deg, o), 0.5 if i < 3 else 1.2, 0.55), 0.16 + i * 0.085, 0.4, pan=-0.2 + 0.13 * i)
    return reverb(mx.buf, 1.4, 0.22, 4500, 45)


def missed():
    """差一点：三声软木头往下走（3 2 6,），最后一下没敲实。不是「错了」，是「差一口气」。"""
    rng = rng_for("missed")
    mx = Mix(1.6)
    for i, (deg, o, v) in enumerate([(3, 0, 0.8), (2, 0, 0.6), (6, -1, 0.42)]):
        mx.add(_bar(P(deg, o), 0.3, v), i * 0.2, 0.7)
    mx.add(lp(white(sec(0.2), rng), 500) * np.linspace(1, 0, sec(0.2)) ** 3 * 0.05, 0.42, 1.0)
    return reverb(mx.buf, 1.1, 0.2, 2800, 47)


def settle():
    """一个阶段过完：翻过一页，小铃慢慢地 1 2 3 5 6，最后一颗高八度停住，底下一声木头托着。"""
    mx = Mix(4.0)
    mx.add(lp(page(), 4500), 0.0, 0.45)  # 纸声收一点高头，不然它比铃还扎
    for i, (deg, o) in enumerate([(1, 1), (2, 1), (3, 1), (5, 1), (6, 1), (1, 2)]):
        mx.add(_bell(P(deg, o), 0.4 if i < 5 else 1.6, 0.5 + 0.04 * i), 0.3 + i * 0.16, 0.42, pan=-0.25 + 0.1 * i)
    mx.add(_bar(P(1, 0), 1.2, 0.55), 0.3 + 5 * 0.16, 0.4)
    return reverb(mx.buf, 1.8, 0.26, 4500, 49)


# ---- 投胎「推门」（client/scripts/ui/birth_page.gd）。门是木头门，光是铜铃，头等是堂鼓加大锣 ----

def _drum(vel: float = 1.0, f: float = 72.0) -> np.ndarray:
    """堂鼓：皮子往下松一点，边上带一声木头。"""
    n = sec(0.9)
    t = np.linspace(0, 0.9, n, endpoint=False)
    y = np.sin(2 * np.pi * (f * t + f * 0.6 * 0.05 * (1 - np.exp(-t / 0.05)))) * np.exp(-t / 0.22)
    y += modal(n, [f * 1.59, f * 2.14, f * 2.92, 410], [0.16, 0.1, 0.07, 0.02], [0.5, 0.35, 0.2, 0.25])
    k = sec(0.012)
    y[:k] += lp(white(k, rng_for("drum")), 2600) * np.linspace(1, 0, k) ** 2 * 0.6
    return fade(softclip(y * 1.4 * vel, 1.2), 0.0005, 0.05)


def _gong(vel: float = 1.0, dur: float = 3.4) -> np.ndarray:
    """大锣：一群不成整数倍的分音，高的慢慢才上来（「哐——」后头那一口气）。"""
    rng = rng_for("gong")
    n = sec(dur)
    t = np.linspace(0, dur, n, endpoint=False)
    y = np.zeros(n)
    for i, r in enumerate([1.0, 1.52, 2.03, 2.71, 3.36, 4.17, 5.43, 6.79]):
        f = 118.0 * r
        rise = 1 - np.exp(-t / (0.012 + 0.03 * i))
        for det in (-0.7, 0.9):
            y += np.sin(2 * np.pi * (f + det) * t + rng.uniform(0, 6)) * np.exp(-t / (1.5 / (1 + 0.22 * i))) * rise * 0.5 / (1 + 0.45 * i)
    wash = bp(white(n, rng), 900, 4200) * np.exp(-t / 0.55) * (1 - np.exp(-t / 0.05)) * 0.16
    return fade((y + wash) * vel, 0.001, 0.2)


def gate_push():
    """推一扇老木门：门轴吃着劲，吱——呀，底下一声闷的。"""
    rng = rng_for("gate_push")
    mx = Mix(1.4)
    mx.add(foley._creak(rng, 0.95, 95.0, 420.0), 0.03, 0.75)
    mx.add(foley._creak(rng, 0.5, 140.0, 640.0), 0.42, 0.35, pan=0.15)
    mx.add(modal(sec(0.4), [84, 133, 260], [0.09, 0.05, 0.03], [1.0, 0.5, 0.25], rng, 0.006), 0.0, 0.8)
    return reverb(mx.buf, 0.9, 0.18, 2800, 61)


def gate_glow():
    """门缝里亮了：一颗铜铃，底下一口气托着。二等再亮一截时引擎里抬五度。"""
    rng = rng_for("gate_glow")
    mx = Mix(2.4)
    n = sec(1.1)
    mx.add(lp(white(n, rng), 1400) * swell(n, 0.35, 1.6) * 0.16, 0.0, 1.0)
    mx.add(_bell(P(1, 1), 0.8, 0.6), 0.02, 0.6, pan=-0.1)
    mx.add(_bell(P(5, 1), 0.8, 0.4), 0.10, 0.4, pan=0.2)
    return reverb(mx.buf, 1.6, 0.28, 4200, 63)


def gate_hush():
    """头等前头那半秒：声音全往门缝里抽走，断在最响的地方。"""
    rng = rng_for("gate_hush")
    n = sec(0.42)
    u = np.linspace(0, 1, n)
    y = moving_band(n, rng, 500, 3200, 3.0, q=1.4) * u ** 3
    y += np.sin(2 * np.pi * np.cumsum(60 + 90 * u ** 2) / (n / 0.42)) * u ** 2 * 0.5
    return fade(y, 0.01, 0.006)


def gate_gold():
    """金光从门缝里炸出来：一声锣，铃一把撒开往上跑，后头碎碎的一片亮。"""
    rng = rng_for("gate_gold")
    mx = Mix(4.2)
    mx.add(_drum(1.0, 62.0), 0.0, 0.9)
    mx.add(_gong(0.8, 3.2), 0.0, 0.6)
    for i, (d, o) in enumerate([(1, 1), (3, 1), (5, 1), (1, 2), (3, 2), (5, 2), (1, 3)]):
        mx.add(_bell(P(d, o), 1.0, 0.7), 0.02 + i * 0.045, 0.42, pan=-0.45 + 0.15 * i)
    for i in range(26):
        mx.add(_bell(P(int(rng.choice([1, 3, 5, 6])), 3), 0.2, 0.3), 0.4 + rng.uniform(0, 1) ** 1.4 * 1.8, 0.10 * rng.uniform(0.4, 1.0), pan=rng.uniform(-0.8, 0.8))
    return reverb(mx.buf, 2.4, 0.26, 5200, 65)


def _gate_swing(rng, heavy: float) -> Mix:
    mx = Mix(3.6)
    mx.add(foley._creak(rng, 0.55, 150.0 - 60.0 * heavy, 700.0 - 260.0 * heavy), 0.0, 0.6)
    for at, pan in ((0.34, -0.4), (0.41, 0.4)):  # 两扇门碰到墙
        mx.add(modal(sec(0.5), [150 - 50 * heavy, 244 - 60 * heavy, 520], [0.08 + 0.05 * heavy, 0.05, 0.02], [1.0, 0.6, 0.3], rng, 0.003), at, 0.6 + 0.3 * heavy, pan=pan)
    return mx


def gate_open_yard():
    """穷人家的门：没锁，一推就开。木琴三个音往上，像谁在院里喊了一声「来啦」。"""
    mx = _gate_swing(rng_for("gate_open_yard"), 0.0)
    for i, (d, o) in enumerate([(3, 0), (5, 0), (1, 1)]):
        mx.add(_bar(P(d, o), 0.6, 0.8), 0.40 + i * 0.13, 0.7, pan=-0.2 + 0.2 * i)
    return reverb(mx.buf, 1.0, 0.16, 3600, 67)


def gate_open():
    """中间三等：门沉一些，木琴上头加铃。"""
    mx = _gate_swing(rng_for("gate_open"), 0.55)
    for i, (d, o) in enumerate([(1, 0), (3, 0), (5, 0), (1, 1), (3, 1)]):
        mx.add(_bar(P(d, o), 0.8, 0.8), 0.40 + i * 0.1, 0.55, pan=-0.3 + 0.15 * i)
        mx.add(_bell(P(d, o + 1), 0.9, 0.5), 0.41 + i * 0.1, 0.3, pan=0.3 - 0.15 * i)
    return reverb(mx.buf, 1.6, 0.22, 4400, 69)


def gate_open_top():
    """头等：两扇大门轰地撞在墙上，堂鼓紧着三下。"""
    mx = _gate_swing(rng_for("gate_open_top"), 1.0)
    for at, v in ((0.0, 0.7), (0.34, 1.0), (0.41, 0.8)):
        mx.add(_drum(v, 64.0), at, 0.9)
    mx.add(_gong(0.7, 2.6), 0.34, 0.5)
    return reverb(softclip(mx.buf * 1.1, 1.1), 1.9, 0.22, 4600, 71)


def gate_rush():
    """人往门里冲：一阵风从耳朵边过去。"""
    rng = rng_for("gate_rush")
    n = sec(0.6)
    u = np.linspace(0, 1, n)
    return moving_band(n, rng, 350, 2600, 2.0, q=1.1) * np.sin(np.pi * u ** 1.6) ** 1.4


def gate_beat():
    """看一眼，一下鼓。"""
    return reverb(to_stereo(_drum(1.0, 74.0)), 0.8, 0.14, 3000, 73)


def gate_top():
    """「富贵」砸下来：大锣、堂鼓、印，铃铺成一个亮的和弦，后头撒一把钢镚儿。"""
    rng = rng_for("gate_top")
    mx = Mix(5.2)
    mx.add(_gong(1.0, 4.2), 0.0, 0.8)
    mx.add(_drum(1.0, 58.0), 0.0, 1.0)
    mx.add(_drum(0.8, 70.0), 0.16, 0.7)
    for i, (d, o) in enumerate([(1, 0), (5, 0), (1, 1), (3, 1), (5, 1), (1, 2), (3, 2)]):
        mx.add(_bell(P(d, o), 2.0, 0.7), 0.02 + i * 0.02, 0.36, pan=-0.45 + 0.15 * i)
    for i in range(30):
        f = rng.uniform(3000, 5600)
        mx.add(modal(sec(0.2), [f, f * 1.51], [0.05, 0.03], [1.0, 0.5], rng, 0.0008), 0.5 + rng.uniform(0, 1) ** 1.3 * 2.0, 0.09 * rng.uniform(0.3, 1.0), pan=rng.uniform(-0.8, 0.8))
    return reverb(softclip(mx.buf, 1.1), 2.6, 0.26, 5000, 75)


# 咳嗽：[嗓子多粗（赫兹）, 几处共鸣（频率、多尖、多响）, 中间那口气多长, 收尾多长, 嘶声, 嗓子里的颤]
# 数是照机器耳朵（ear.py）一轮一轮试出来的：头一版它只听成「说话」，这一版头两名是打喷嚏和咳嗽
COUGH = {
    "cough": (135.0, ((745, 7.5, 1.19), (1610, 6.5, 1.21), (3760, 0.63, 0.16)), 0.286, 0.25, 0.14, 0.43),
    "cough_mei": (235.0, ((720, 5.5, 0.96), (1666, 4.2, 0.96), (6950, 2.8, 0.88)), 0.184, 0.21, 0.055, 0.10),
}


def cough(name: str):
    """「串供」里咳的一声：气猛地冲开嗓子，在胸口和嘴里嗡一下，往下收。一下就是一声，数得清几下。"""
    f0, form, mid, tail, hiss, flap = COUGH[name]
    rng = rng_for(name)
    n = sec(0.55)
    t = times(n)
    air = white(n, rng)
    y = sum(reson(air, f, q) * g for f, q, g in form)
    y = y / np.abs(y).max() + bp(air, 1500, 7600) * hiss * np.exp(-t / 0.28)
    y *= np.interp(t, [0, 0.016, 0.046, mid, mid + tail], [0, 1, 0.9, 0.49, 0])
    ph = np.cumsum(np.interp(t, [0, 0.04, mid + tail], [f0 * 1.6, f0 * 1.15, f0 * 0.6])) / SR
    y *= 1 - flap + flap * 1.6 * np.maximum(0, 1 - (ph % 1) * 5)
    return softclip(fade(y, 0.001, 0.05), 1.0 if name == "cough" else 3.0)


UI = {
    "cough": lambda: cough("cough"), "cough_mei": lambda: cough("cough_mei"),
    "gate_push": gate_push, "gate_glow": gate_glow, "gate_hush": gate_hush, "gate_gold": gate_gold, "gate_open_yard": gate_open_yard,
    "gate_open": gate_open, "gate_open_top": gate_open_top, "gate_rush": gate_rush, "gate_beat": gate_beat, "gate_top": gate_top,
    "gain": gain, "bead": bead, "seal": seal, "pass": passed, "miss": missed, "settle": settle,
    "tap": tap, "page": page, "toast": toast, "error": error, "type": key_tick, "shake": shake, "xingmu": xingmu,
    "stamp": stamp, "cord": cord, "coin": coin, "birth": birth, "day_end": day_end, "death": death,
    "door_open": door_open, "door_close": door_close, "bell_duet": amb.bell_duet,
    **foley.KNOCKS,
}
# 行动（act_<名字>）和脚步在 foley.py；睡觉是拉灯，上学是电铃
ACTIONS = {**foley.ACTIONS, "sleep": cord, "school": lambda: amb.school_bell(True)}
STEPS = foley.STEPS
WORK = {k: v for k, v in field.use({k: None for k in field.CLIPS if k.startswith("work_")}).items() if v}      # 一直做一件事（client/scripts/audio/work_sound.gd）：翻书、铅笔、拍球……



def _pong(name: str, wood: bool) -> np.ndarray:
    """乒乓球：赛璐珞的空壳碰一下，不到一毫秒就弹开。碰台子是台面的木头跟着响，碰拍子隔着一层胶皮，闷一点、短一点。"""
    rng = rng_for(name)
    k = 1 + rng.uniform(-.04, .04)
    n = sec(0.16)
    shell = modal(n, [3150 * k, 5400 * k, 7900 * k], [0.007, 0.005, 0.003], [0.55, 0.4, 0.25], rng, 0.0004)
    if wood:
        body = modal(n, [405 * k, 760 * k, 1290 * k, 2050 * k], [0.022, 0.018, 0.012, 0.008], [0.5, 0.75, 0.8, 0.45], rng, 0.0008)
    else:
        body = lp(modal(n, [560 * k, 980 * k, 1450 * k], [0.013, 0.011, 0.008], [0.8, 0.9, 0.5], rng, 0.0016), 3800)
        shell = shell * 0.5
    return body + shell


def _birdie(name: str, hard: float) -> np.ndarray:
    """羽毛球碰拍：软木球托撞在绷紧的线床上，嘣的一声短响。线床的音高按弦算：0.68 毫米的尼龙线、二十二厘米长、十来公斤，
    f = 1/2L·√(T/μ) ≈ 1160 Hz（同一个式子算网球拍是 600 Hz 上下，和量出来的对得上）。打得越狠，线床陷得越深：起头更脆、更亮，拍杆跟着嗡一下。"""
    rng = rng_for(name)
    k = 1 + rng.uniform(-.03, .03)
    n = sec(0.22)
    f = 1160 * k * (1 + .04 * hard)
    bed = modal(n, [f, f * 1.59, f * 2.14, f * 2.65, f * 3.5], [0.014, 0.010, 0.008, 0.006, 0.004], [1.0, .55, .42, .25 + .25 * hard, .1 + .35 * hard], rng, 0.0016 - .0011 * hard)
    cork = modal(n, [520 * k, 860 * k], [0.009, 0.007], [.55, .4], rng, 0.0009)
    shaft = modal(n, [128 * k, 305 * k], [0.030, 0.016], [.8, .5], rng, 0.0012) * (.12 + .4 * hard)
    crack = hp(rng.standard_normal(n) * np.exp(-np.arange(n) / SR / (.0025 + .003 * hard)), 1800) * .22 * hard
    y = bed + cork + shaft + crack
    return y if hard > .3 else lp(y, 5200)


def _birdie_floor() -> np.ndarray:
    """球落了地：球托磕一下，羽毛蹭着地弹一小下。"""
    rng = rng_for("birdie_floor")
    n = sec(0.4)
    y = modal(n, [430, 990, 1740], [0.012, 0.008, 0.005], [1, .5, .3], rng, .0012)
    y[sec(.13):] += .3 * y[:n - sec(.13)]
    e = np.exp(-np.arange(n) / SR / .035)
    return y + hp(lp(rng.standard_normal(n), 7000), 2500) * e * .06


def _erhu_train() -> np.ndarray:
    """拿二胡学火车：短弓越拉越快，末了两声汽笛。"""
    from . import sampler
    seq, t, gap = [], 0.35, 0.34
    while t < 3.2:
        seq.append((t, gap * 0.55, 62 if len(seq) % 4 else 57, 0.75 if len(seq) % 4 == 0 else 0.5))
        t, gap = t + gap, max(0.085, gap * 0.93)
    seq += [(3.45, 0.42, 81, 0.8), (3.95, 0.75, 78, 0.85)]
    return sampler.line(seq, 5.2, "erhu")


for _n in "ab":
    WORK["work_paddle_" + _n] = lambda n=_n: _pong("paddle" + n, False)
    WORK["work_table_" + _n] = lambda n=_n: _pong("table" + n, True)
WORK["work_train"] = _erhu_train
for _i, _n in enumerate("abc"):
    WORK["work_smash_" + _n] = lambda n=_n: _birdie("smash" + n, 1.0)
    WORK["work_clear_" + _n] = lambda n=_n, i=_i: _birdie("clear" + n, .45 + .1 * i)
    WORK["work_tap_" + _n] = lambda n=_n: _birdie("tap" + n, .1)
WORK["work_shuttle"] = _birdie_floor
WORK = field.use(WORK)

PEAKS = {"tap": -8, "page": -12, "toast": -10, "type": -16, "error": -8, "stamp": -6, "coin": -10}
# 脚步按响度对齐（不然走起来一步轻一步重），峰值不过 -6。
# 沙沙的那几种地 2~6 kHz 占得多，再轻 2 dB（和 analyze.py 的 HARSH_LU 同一个口径）；草和沙子本来就轻
STEP_LUFS = {"brick": -23.0, "asphalt": -23.0, "dirt": -23.5, "gravel": -23.5, "wet": -23.5, "snow": -23.5, "grass": -25.5, "sand": -25.5}


def render(name: str) -> np.ndarray:
    """文件都按峰值放到 -4 dBFS 左右（上面 PEAKS 的几个例外），谁该多响由 client/scripts/audio/mix_table.gd 的 CUE_DB 管。"""
    table = field.use({**UI, **{"act_" + k: v for k, v in ACTIONS.items()}, **STEPS, **WORK})
    if "join" in field.CLIPS.get(name, {}):                                   # 循环的那两条不修尾巴
        return level(table[name]().mean(axis=1), None, -6.0)
    y = trim(to_stereo(table[name]()), -52 if name.startswith("act_") else -58, 0.12)
    if name.startswith("step"):
        return field.loud(name, level(glue(y, 12.0), STEP_LUFS.get(name.split("_")[1], -21.5), -6.0)[:, 0], -6.0)
    if name.startswith("act_") and np.allclose(y[:, 0], y[:, 1]):
        y = y[:, 0]  # 手边的声音没有左右，存成单声道
    if name.startswith("act_"):
        y = glue(y)
    return field.loud(name, level(y, None, PEAKS.get(name, -4.0)))


def names():
    return list(UI) + ["act_" + k for k in ACTIONS] + list(STEPS) + list(WORK)
