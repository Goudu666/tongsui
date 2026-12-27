"""拟音：脚步，和 194 件事各自的声音。

做一件事响一次，两三秒，说清楚手上在干什么就行：筷子碰碗、算盘、车钥匙、鱼漂落水。
零件来自 mat.py（材料）、sampler.py（真乐器）、tape.py（真录音）；都在近处录的样子，屋子多大由游戏里的总线加。
哪件事用哪个声音在 client/scripts/audio/audio_director.gd 的 ACT_ALIAS；这里的键是声音的名字。
"""
from __future__ import annotations

import numpy as np

from . import mat, places, tape
from .dsp import SR, TAU, Mix, bp, colored, fade, hp, lfo_noise, lp, modal, reson, reverb, rng_for, sec, swell, times, white
from .places import key_click, mono, norm, pencil
from .sampler import _note as note
from .sampler import line as sung

# ============================================================ 脚步 ====
# 一步两下：脚跟落地、前掌跟上。硬地听的是鞋底和地面的「嗒」，软地听的是碎东西被压开。
# 名字: (脚跟的材料, 频率, 多响, 前掌多响, 碎屑每秒几粒, 碎屑频段, 碎屑多响, 蹭地多响, 底下的闷响)
FLOOR = {
    "concrete": ("stone", 210, 0.55, 0.45, 260, (900, 5000), 0.10, 0.20, 0.7),
    "tile": ("stone", 420, 0.62, 0.46, 60, (1800, 7000), 0.05, 0.12, 0.5),
    "wood": ("plank", 118, 0.95, 0.60, 40, (600, 2600), 0.05, 0.10, 0.8),
    "metal": ("tin", 165, 0.75, 0.50, 90, (1200, 6000), 0.08, 0.10, 0.6),
    "asphalt": ("stone", 180, 0.42, 0.40, 700, (1200, 6500), 0.20, 0.26, 0.6),
    "brick": ("stone", 250, 0.55, 0.45, 420, (1000, 6000), 0.17, 0.24, 0.55),
    "dirt": ("card", 120, 0.40, 0.35, 1500, (500, 4200), 0.34, 0.22, 0.8),
    "grass": ("card", 95, 0.24, 0.20, 2600, (1200, 6000), 0.26, 0.40, 0.55),
    "gravel": ("stone", 700, 0.34, 0.36, 2200, (700, 4600), 0.55, 0.35, 0.5),
    "sand": ("card", 85, 0.20, 0.18, 6500, (450, 3600), 0.30, 0.55, 0.7),
    "wet": ("stone", 200, 0.42, 0.36, 300, (800, 4200), 0.08, 0.30, 0.7),
    "snow": ("card", 90, 0.16, 0.16, 5200, (600, 4600), 0.55, 0.30, 0.6),
}
STEP_TAKES = 5


def step(surface: str, i: int) -> np.ndarray:
    rng = rng_for("step_%s_%d" % (surface, i))
    kind, f0, heel, toe, rate, band, grit, scuff, thud = FLOOR[surface]
    mx = Mix(0.42)
    roll = float(rng.uniform(0.055, 0.085))   # 脚跟到前掌隔多久
    f = f0 * float(rng.uniform(0.9, 1.1))
    n = sec(0.12)
    tt = times(n)
    for t, g in ((0.006, 1.0), (0.006 + roll, 0.55)):  # 身子的分量：一团闷响，没有音高
        mx.add(bp(white(n, rng), 55, 260) * np.exp(-tt / 0.020) * np.minimum(1, tt / 0.004), t, thud * g * 1.1)
        mx.add(bp(white(n, rng), 250, 1300) * np.exp(-tt / 0.011) * np.minimum(1, tt / 0.0025), t, (heel if g == 1.0 else toe) * 0.95)
    if surface not in ("snow", "sand"):
        mx.add(mat.struck(kind, f, rng, 0.75, 0.14), 0.006, heel * 0.28)
        mx.add(mat.struck(kind, f * 1.25, rng, 0.55, 0.12), 0.006 + roll, toe * 0.2)
    d = 0.24 if surface in ("snow", "sand", "gravel", "grass") else 0.15
    n = sec(d)
    x = np.linspace(0, 1, n)
    soft = surface in ("snow", "sand", "gravel", "grass", "wet")  # 脚陷下去，不是磕上去：声音是涨起来的
    env = np.clip(x / (0.24 if soft else 0.08), 0, 1) * (1 - x) ** 1.6 + 0.6 * np.exp(-((x - roll / d - 0.06) / 0.12) ** 2)
    mx.add(mat.crackle(n, rng, rate, band, 2.0) * env, 0.004, grit)
    mx.add(bp(white(n, rng), band[0] * 0.8, band[1]) * env, 0.004, scuff * 0.16)
    if surface == "wet":
        mx.add(bp(white(n, rng), 700, 5200) * env * (0.6 + 0.4 * np.abs(lfo_noise(n, 60, rng))), 0.01, 0.14)
        for _ in range(3):
            mx.add(mat.bubble(rng, float(rng.uniform(900, 2400)), 0.008, 0.8), float(rng.uniform(0.03, 0.16)), 0.10)
    if surface == "wood" and i == 3:  # 五步里有一步踩在松的那块板上
        n = sec(0.16)
        c = np.diff(np.floor(np.cumsum(170 + 60 * lfo_noise(n, 18, rng)) / SR), prepend=0.0)
        mx.add(norm(reson(c, 900, 6) + reson(c, 1900, 7)) * swell(n, 0.5), 0.05, 0.07)
    return fade(mx.mono()[: sec(0.40)], 0.001, 0.05)


# ============================================================ 吃喝 ====

def _sip(rng, d: float = 0.35) -> np.ndarray:
    """吸溜一口。"""
    n = sec(d)
    y = bp(white(n, rng), 1100, 6500) * (0.5 + 0.5 * np.abs(lfo_noise(n, 55, rng))) * swell(n, 0.7, 0.8)
    return y * 0.5 + mono(mat.water(d, rng, 90, 700, 2400))[:n] * swell(n, 0.7) * 0.3


def eat() -> np.ndarray:
    """家里吃饭：筷子碰碗沿，扒两口，碗放下。"""
    rng = rng_for("act_eat2")
    mx = Mix(2.4)
    for t, g in ((0.03, 0.7), (0.19, 0.5), (0.62, 0.6), (0.74, 0.8), (0.86, 0.5)):
        mx.add(mat.struck("china", rng.uniform(1650, 1900), rng, 0.6, 0.35), t, g * 0.8)
        mx.add(mat.struck("wood", rng.uniform(900, 1200), rng, 0.6, 0.05), t, g * 0.5)
    mx.add(_sip(rng, 0.4), 1.05, 0.4)
    mx.add(mat.struck("china", 980, rng, 0.7, 0.3), 1.7, 0.8), mx.add(mat.struck("plank", 170, rng, 0.8, 0.15), 1.7, 0.7)
    return mx.mono()


def feast() -> np.ndarray:
    """一桌子人吃：碟子碰碟子（真录音），杯子碰一下。"""
    rng = rng_for("act_feast")
    mx = Mix(2.8)
    mx.add(tape.cut("dishes", 7.0, 1.4, 300), 0.02, 0.9)
    for t in (1.45, 1.49, 1.56):
        mx.add(mat.struck("glass", rng.uniform(1900, 2500), rng, 0.7, 0.7), t, 0.6)
    mx.add(_sip(rng, 0.35), 2.05, 0.4)
    return mx.mono()


def drink() -> np.ndarray:
    """倒一杯，咕咚咕咚喝下去，杯子放回桌上。"""
    rng = rng_for("act_drink")
    mx = Mix(2.8)
    mx.add(mat.pour(rng, 0.9, 2.0), 0.02, 0.9)
    for i in range(3):
        n = sec(0.09)
        tt = times(n)
        mx.add(np.sin(TAU * np.cumsum(210 + 260 * tt / 0.09) / SR) * np.sin(np.pi * tt / 0.09), 1.15 + i * 0.3, 0.45)
        mx.add(bp(white(n, rng), 500, 2500) * np.exp(-tt / 0.012), 1.15 + i * 0.3, 0.2)
    mx.add(mat.struck("glass", 1350, rng, 0.6, 0.25), 2.25, 0.5), mx.add(mat.struck("plank", 190, rng, 0.8, 0.12), 2.25, 0.7)
    return mx.mono()


def pancake() -> np.ndarray:
    """摊煎饼：刮子转一圈，磕蛋，滋啦，翻过来。"""
    rng = rng_for("act_pancake")
    mx = Mix(3.0)
    mx.add(mat.scrub(rng, 0.55, 900, 5500, 140), 0.02, 0.7)
    for t in (0.72, 0.84):
        mx.add(mat.struck("stone", 1900, rng, 0.8, 0.04), t, 0.7), mx.add(mat.crackle(sec(0.05), rng, 900, (2000, 8000)), t, 0.4)
    n = sec(1.7)
    f = mat.frying(n, rng, 1.2)
    mx.add(f / np.abs(f).max() * np.minimum(1, times(n) / 0.04) * np.exp(-times(n) / 0.7), 0.95, 1.0)
    mx.add(mat.struck("pan", 420, rng, 0.7, 0.3), 1.75, 0.45), mx.add(mat.scrub(rng, 0.2, 1200, 6000, 160), 1.55, 0.5)
    return mx.mono()


def cook() -> np.ndarray:
    """切两刀，下锅，颠一下。"""
    mx = Mix(3.4)
    mx.add(mono(places.chop(0))[: sec(1.1)], 0.0, 0.7), mx.add(places.wok_toss(0), 1.15, 0.9)
    return fade(mx.mono(), 0.001, 0.2)


def spoon() -> np.ndarray:
    """小勺刮玻璃杯。"""
    rng = rng_for("act_spoon")
    mx = Mix(2.2)
    for t in (0.03, 0.55, 0.72, 1.3):
        mx.add(mat.struck("glass", rng.uniform(1700, 2100), rng, 0.6, 0.6), t, 0.8), mx.add(mat.scrub(rng, 0.16, 2200, 8000, 260), t + 0.04, 0.3)
    return mx.mono()


# ============================================================ 纸笔 ====

def study() -> np.ndarray:
    """写作业：翻开本子，铅笔沙沙写一行。"""
    rng = rng_for("act_study2")
    mx = Mix(2.8)
    mx.add(mat.paper(rng, 0.4, 0.4), 0.02, 0.6), mx.add(pencil(rng, 13), 0.6, 0.9)
    return fade(mx.mono()[: sec(2.7)], 0.001, 0.05)


def read() -> np.ndarray:
    """翻书：手指捻起一角，翻过去，按平，过一会儿再翻一页。"""
    rng = rng_for("act_read")
    mx = Mix(2.4)
    for t, d in ((0.03, 0.5), (1.45, 0.42)):
        mx.add(mat.paper(rng, d, 0.5), t, 0.9), mx.add(mat.cloth(rng, 0.25, 0.2), t + d, 0.35)
        mx.add(mat.struck("card", 160, rng, 0.6, 0.08), t + d - 0.03, 0.25)
    return mx.mono()


def newspaper() -> np.ndarray:
    """抖开一张报纸，哗啦。"""
    rng = rng_for("act_paper")
    n = sec(1.5)
    e = swell(n, 0.12, 0.7) + 0.7 * np.exp(-((np.linspace(0, 1, n) - 0.55) / 0.10) ** 2)
    return (mat.crackle(n, rng, 1500, (900, 8000), 1.8) + bp(white(n, rng), 1200, 7000) * 0.10) * e


def brush() -> np.ndarray:
    """毛笔：蘸墨，在砚台边上掭一掭，落纸，长长的一笔。"""
    rng = rng_for("act_brush")
    mx = Mix(2.8)
    mx.add(mat.struck("stone", 700, rng, 0.5, 0.05), 0.03, 0.4)
    for t in (0.1, 0.3):
        mx.add(mat.scrub(rng, 0.14, 1200, 5000, 90), t, 0.4)
    for t, d in ((0.75, 0.6), (1.5, 0.25), (1.9, 0.7)):
        n = sec(d)
        mx.add(bp(white(n, rng), 1100, 6000) * swell(n, 0.35, 0.7) * (0.8 + 0.2 * lfo_noise(n, 40, rng)), t, 0.22)
    return mx.mono()


def chalk() -> np.ndarray:
    """粉笔：笃、笃，吱——。"""
    rng = rng_for("act_chalk")
    mx = Mix(2.4)
    t = 0.02
    for d in (0.18, 0.12, 0.26, 0.1, 0.1, 0.3, 0.14):
        mx.add(mat.struck("stone", 620, rng, 0.8, 0.05), t, 0.8), mx.add(mat.scrub(rng, d, 1400, 7000, 260), t, 0.7)
        t += d + rng.uniform(0.06, 0.16)
    return mx.mono()


def abacus() -> np.ndarray:
    """噼里啪啦一溜算盘，最后「哗」地归零。"""
    rng = rng_for("act_abacus")
    mx, t = Mix(2.6), 0.02
    for i in range(12):
        mx.add(mat.struck("wood", rng.uniform(1250, 1700), rng, 0.8, 0.06), t, rng.uniform(0.6, 1.0))
        t += rng.uniform(0.07, 0.16)
    for i in range(16):
        mx.add(mat.struck("wood", rng.uniform(1100, 1800), rng, 0.6, 0.05), t + 0.2 + i * 0.012, 0.5)
    return mx.mono()


def typing() -> np.ndarray:
    rng = rng_for("act_typing")
    mx, t = Mix(2.4), 0.02
    while t < 2.0:
        mx.add(key_click(rng), t, rng.uniform(0.5, 1.0))
        t += rng.uniform(0.07, 0.15) + (0.25 if rng.uniform() < 0.1 else 0)
    mx.add(mat.struck("plastic", 330, rng, 1.0, 0.1), 2.15, 1.0)
    return mx.mono()


def cassette() -> np.ndarray:
    """按下放音键「咔哒」，磁带嘶嘶转，喇叭里一句外国话，跟着念一句。"""
    rng = rng_for("act_cassette")
    mx = Mix(3.4)
    mx.add(mat.struck("plastic", 420, rng, 1.0, 0.08), 0.02, 1.0), mx.add(mat.struck("tin", 800, rng, 0.6, 0.06), 0.05, 0.4)
    n = sec(1.7)
    mx.add(fade(bp(white(n, rng), 2500, 9000), 0.05, 0.1), 0.15, 0.02)
    mx.add(bp(mat.talk(rng, 200, 5, 4.6, 1.1, 0.5, 0.3), 450, 3800), 0.4, 0.6)
    mx.add(mat.talk(rng, 285, 5, 4.2, 1.2, 0.5, 0.3), 1.85, 0.55)
    return mx.mono()


def stamp() -> np.ndarray:
    """窗口办事：递一张单子，盖个章。"""
    rng = rng_for("act_window")
    mx = Mix(1.8)
    mx.add(mat.paper(rng, 0.4, 0.7), 0.02, 0.7)
    for t in (0.75, 1.15):
        mx.add(mat.struck("plank", 135, rng, 1.0, 0.2), t, 1.0), mx.add(mat.struck("tin", 520, rng, 0.5, 0.1), t + 0.01, 0.25)
    return mx.mono()


# ============================================================ 水 ====

def wash() -> np.ndarray:
    """搪瓷盆「当」一声搁下，倒水，撩两把。"""
    rng = rng_for("act_wash2")
    mx = Mix(3.2)
    mx.add(mat.struck("pan", 290, rng, 0.8, 0.6), 0.02, 0.6), mx.add(mat.pour(rng, 1.0, 1.7), 0.3, 0.9)
    mx.add(mat.splash(rng, 0.6, 0.2), 1.45, 0.6), mx.add(mat.splash(rng, 0.7, 0.25), 2.05, 0.6)
    return mx.mono()


def bath() -> np.ndarray:
    """拧开龙头（真录音的水），冲下来，撩水。"""
    rng = rng_for("act_bath")
    mx = Mix(3.0)
    mx.add(mat.struck("tin", 640, rng, 0.6, 0.12), 0.02, 0.5)
    y = tape.cut("tap", 6.0, 2.6)
    mx.add(y * swell(len(y), 0.3, 0.5), 0.12, 0.9), mx.add(mat.splash(rng, 0.8, 0.4), 1.1, 0.6)
    return mx.mono()


def dish_wash() -> np.ndarray:
    """后厨刷碗（真录音）。"""
    y = tape.cut("dishes", 1.2, 2.6, 160)
    return y * np.interp(times(len(y)), [0, 0.1, 2.2, 2.6], [0, 1, 1, 0])


def swim() -> np.ndarray:
    """扑进去，划两下。"""
    rng = rng_for("act_swim")
    mx = Mix(3.0)
    mx.add(mat.splash(rng, 1.1, 1.0), 0.02, 1.0)
    for t in (1.05, 1.6, 2.15):
        mx.add(mat.splash(rng, 0.6, 0.35), t, 0.6)
    return mx.mono()


def wade() -> np.ndarray:
    """蹚着水摸东西：哗啦，翻开一块石头，哗啦。"""
    rng = rng_for("act_wade")
    mx = Mix(2.8)
    for t, g in ((0.02, 0.8), (0.6, 0.6), (1.9, 0.8)):
        mx.add(mat.splash(rng, 0.6, 0.15), t, g)
    for t in (1.2, 1.34):
        mx.add(mat.struck("stone", 520, rng, 0.8, 0.08), t, 0.7)
    return mx.mono()


def fish() -> np.ndarray:
    """甩竿，线出去「唰」，漂落水「咚」。"""
    rng = rng_for("act_fish2")
    mx = Mix(2.6)
    mx.add(mat.whoosh(rng, 0.4, 500, 3200, 0.6), 0.02, 0.6)
    n = sec(0.7)
    k = mat.crackle(n, rng, 140, (2200, 8000), 1.0) * np.linspace(1, 0.2, n)
    mx.add(k, 0.3, 0.25), mx.add(mat.bubble(rng, 420, 0.05, 0.9), 1.05, 0.9), mx.add(mat.splash(rng, 0.4, 0.08), 1.03, 0.4)
    mx.add(mat.bubble(rng, 700, 0.03, 0.9), 1.22, 0.35)
    return mx.mono()


def row() -> np.ndarray:
    """划船：桨架「吱嘎」，桨下水，水从桨上滴下来。"""
    rng = rng_for("act_row")
    mx = Mix(3.2)
    for t in (0.02, 1.5):
        mx.add(_creak(rng, 0.35, 260), t, 0.35), mx.add(mat.splash(rng, 0.6, 0.12), t + 0.3, 0.7)
        for k in range(5):
            mx.add(mat.bubble(rng, float(rng.uniform(900, 1800)), 0.015, 0.8), t + 0.85 + k * 0.09, 0.2)
    return mx.mono()


def _creak(rng, d: float, rate: float = 180.0, body: float = 700.0) -> np.ndarray:
    """木头、铁架子吃上劲：粘一下滑一下。"""
    n = sec(d)
    r = rate * (0.6 + 0.8 * np.linspace(0, 1, n)) * (1 + 0.25 * lfo_noise(n, 12, rng))
    p = np.diff(np.floor(np.cumsum(r) / SR), prepend=0.0) * rng.uniform(0.4, 1.0, n)
    return norm(reson(p, body, 5) + 0.7 * reson(p, body * 2.3, 6) + 0.4 * reson(p, body * 4.1, 6)) * swell(n, 0.45, 0.8)


# ============================================================ 玩 ====

def rope() -> np.ndarray:
    """跳皮筋：落脚就是主题的节奏，三下一停，三下一停，四个快的接三个慢的。"""
    rng = rng_for("act_rope2")
    mx = Mix(3.6)
    spb = 60 / 150
    for b in (0, 1, 2, 4, 5, 6):
        t = 0.03 + b * spb
        mx.add(step("asphalt", int(b) % STEP_TAKES), t, 1.0), mx.add(mat.struck("card", 95, rng, 1.0, 0.12), t, 0.7)
        n = sec(0.16)
        mx.add(np.sin(TAU * np.cumsum(150 + 30 * np.sin(TAU * 13 * times(n))) / SR) * np.exp(-times(n) / 0.05), t + 0.09, 0.22)
    return mx.mono()


def hop() -> np.ndarray:
    """跳房子：扔沙包「噗」，单脚跳跳跳，双脚落。"""
    rng = rng_for("act_hop")
    mx = Mix(2.8)
    mx.add(mat.crackle(sec(0.12), rng, 2500, (500, 4000)) * np.exp(-times(sec(0.12)) / 0.03), 0.02, 0.7), mx.add(mat.struck("card", 110, rng, 0.9), 0.02, 0.6)
    for i, t in enumerate((0.6, 0.95, 1.3, 1.75, 1.77)):
        mx.add(step("asphalt", i), t, 1.0), mx.add(mat.struck("card", 90, rng, 1.0, 0.1), t, 0.6)
    return mx.mono()


def ball() -> np.ndarray:
    """带两下，一脚踢出去，滚远了。"""
    rng = rng_for("act_ball")
    mx = Mix(2.8)
    for t, g in ((0.03, 0.5), (0.5, 0.5), (1.05, 1.0)):
        mx.add(mat.ball(rng, 120 if g < 1 else 105, 0.9 * g), t, g), mx.add(mat.scrub(rng, 0.12, 700, 4500, 120), t - 0.02, 0.4)
    for i in range(4):
        mx.add(mat.ball(rng, 110, 0.4), 1.7 + i * 0.26, 0.4 * 0.7 ** i)
    return mx.mono()


def run() -> np.ndarray:
    """跑起来：脚步快，喘气跟着。"""
    rng = rng_for("act_run")
    mx = Mix(2.6)
    for i in range(7):
        t = 0.03 + i * 0.31
        mx.add(step("asphalt", i % STEP_TAKES), t, 1.0), mx.add(mat.struck("card", 85, rng, 1.0, 0.1), t, 0.5)
        if i % 2 == 0:
            n = sec(0.24)
            mx.add(reson(white(n, rng), 1300, 1.4) * swell(n, 0.4) * 0.5 + bp(white(n, rng), 2000, 6000) * swell(n, 0.4) * 0.3, t + 0.05, 0.22)
    return mx.mono()


def stroll() -> np.ndarray:
    """慢慢走几步，衣裳蹭着。"""
    rng = rng_for("act_stroll")
    mx = Mix(2.8)
    for i in range(4):
        mx.add(step("brick", i), 0.03 + i * 0.58, 1.0), mx.add(mat.cloth(rng, 0.3, 0.5), 0.0 + i * 0.58, 0.30)
    return mx.mono()


def kite() -> np.ndarray:
    """放风筝：线轴呼噜噜转，纸在风里抖。"""
    rng = rng_for("act_kite2")
    n = sec(2.8)
    g = 0.5 + 0.5 * np.abs(lfo_noise(n, 3, rng))
    flap = bp(white(n, rng), 500, 5000) * np.clip(np.sin(TAU * np.cumsum(17 + 7 * lfo_noise(n, 2, rng)) / SR), 0, 1) ** 3 * g
    reel = mat.crackle(n, rng, 60, (900, 5000), 1.0) * np.exp(-times(n) / 0.6)
    return fade(norm(flap) * 0.7 * swell(n, 0.5, 0.5) + reel * 0.5 + bp(colored(n, rng, -3), 200, 1500) * 0.04 * g, 0.02, 0.2)


def pigeons() -> np.ndarray:
    """放鸽子：笼门一开，扑棱棱一片。"""
    rng = rng_for("act_pigeons")
    mx = Mix(3.0)
    mx.add(mat.struck("tin", 420, rng, 0.7, 0.15), 0.02, 0.6)
    for b in range(5):
        t, gap = 0.18 + b * 0.13, rng.uniform(0.075, 0.095)
        for i in range(13):
            n = sec(0.05)
            y = bp(white(n, rng), 250, 3200) * np.hanning(n) ** 1.5 + lp(white(n, rng), 300) * np.hanning(n) * 0.8
            mx.add(y, t, 0.6 * np.exp(-i / 9) * rng.uniform(0.7, 1.0), float(np.clip(-0.4 + b * 0.2 + i * 0.02, -1, 1)))
            t += gap * rng.uniform(0.9, 1.1)
    return mx.buf


def chess() -> np.ndarray:
    """象棋子「啪」地拍在棋盘上，隔一会儿又一下。"""
    rng = rng_for("act_chess")
    mx = Mix(2.0)
    for t, g in ((0.03, 1.0), (1.05, 0.7), (1.12, 0.4)):
        mx.add(mat.struck("wood", 640, rng, 0.9, 0.09), t, g), mx.add(mat.struck("plank", 210, rng, 0.9, 0.2), t, g * 0.7)
    return mx.mono()


def cards() -> np.ndarray:
    """洗牌「唰啦」，甩一张。"""
    rng = rng_for("act_cards")
    mx, t = Mix(2.2), 0.02
    for i in range(26):
        mx.add(mat.struck("card", rng.uniform(700, 1000), rng, 0.6, 0.04), t, 0.5 + 0.4 * np.sin(np.pi * i / 26))
        mx.add(mat.scrub(rng, 0.02, 2500, 9000, 400), t, 0.4)
        t += 0.026
    for t in (1.1, 1.55):
        mx.add(mat.whoosh(rng, 0.10, 1200, 5000), t - 0.08, 0.3), mx.add(mat.struck("card", 420, rng, 1.0, 0.07), t, 0.9)
    return mx.mono()


def gamepad() -> np.ndarray:
    """打游戏机：手柄咔哒咔哒，电视里嘀嘀嘟嘟。"""
    rng = rng_for("act_gamepad")
    mx = Mix(2.6)
    for t in np.cumsum(rng.uniform(0.07, 0.2, 13)):
        mx.add(mat.struck("plastic", rng.uniform(700, 1200), rng, 0.8, 0.03), float(t), 0.7)
    th = [m for *_, m, _ in ((b, d, m, q) for b, d, m, q in places._theme((0, 2), 12))]
    for i, m in enumerate(th):
        mx.add(bp(places._chip(m + 12, 0.14, 0.25), 300, 6000), 0.15 + i * 0.17, 0.26)
    mx.add(bp(places._chip(98, 0.3, 0.5), 300, 6000), 0.15 + len(th) * 0.17 + 0.1, 0.22)
    return mx.mono()


def dance_pad() -> np.ndarray:
    """跳舞机：脚板咚咚咚踩着拍子。"""
    rng = rng_for("act_dance_pad")
    mx = Mix(2.6)
    for b in (0, 1, 1.5, 2, 3, 3.5, 4):
        t = 0.03 + b * 0.5
        mx.add(mat.struck("plank", 105, rng, 1.0, 0.2), t, 0.9), mx.add(mat.struck("plastic", 300, rng, 0.8, 0.06), t, 0.6)
    return mx.mono()


def claw() -> np.ndarray:
    """抓娃娃：爪子嗡嗡下去，一合，又松了。"""
    rng = rng_for("act_claw")
    mx = Mix(2.8)
    n = sec(1.1)
    mx.add(fade(mat.motor(n, rng, 150, 12, 0.7, 0.1), 0.03, 0.05), 0.02, 0.25)
    mx.add(mat.struck("tin", 700, rng, 0.8, 0.12), 1.2, 0.7), mx.add(fade(mat.motor(sec(0.7), rng, 185, 12, 0.7, 0.1), 0.03, 0.05), 1.35, 0.25)
    mx.add(mat.cloth(rng, 0.2, 0.7), 2.1, 0.8), mx.add(mat.struck("card", 100, rng, 0.8), 2.16, 0.6)
    return mx.mono()


def skate() -> np.ndarray:
    """蹬出去，轮子咕隆隆滑远。"""
    rng = rng_for("act_skate")
    mx = Mix(2.8)
    for i, t in enumerate((0.02, 0.75, 1.5)):
        n = sec(1.0)
        mx.add(mat.rolling(n, rng, 1.0 + 0.1 * i, 0.8) * swell(n, 0.25, 0.9), t, 0.7), mx.add(mat.scrub(rng, 0.14, 700, 5000, 200), t, 0.5)
    return mx.mono()


def carousel() -> np.ndarray:
    """跨上木马，杆子咯吱，铃一响，转起来。"""
    rng = rng_for("act_carousel")
    mx = Mix(3.0)
    mx.add(mat.struck("plank", 160, rng, 0.8), 0.02, 0.7), mx.add(_creak(rng, 0.4, 150, 620), 0.2, 0.3)
    for i in range(6):
        mx.add(note(0, 14, 88, 80, 0.05, 0.9), 0.75 + i * 0.09, 0.4)
    for i, m in enumerate((78, 81, 83)):
        mx.add(note(0, 20, m, 90, 0.26, 0.15), 1.6 + i * 0.36, 0.5)
    return mx.mono()


def cabin() -> np.ndarray:
    """摩天轮的座舱：小门哐地扣上，插销一别，吱扭扭离地。"""
    rng = rng_for("act_cabin")
    mx = Mix(2.8)
    mx.add(mat.struck("tin", 180, rng, 0.9, 0.4), 0.02, 0.9), mx.add(mat.struck("metal", 900, rng, 0.5, 0.2), 0.3, 0.4)
    mx.add(_creak(rng, 0.9, 120, 900), 0.8, 0.4), mx.add(_creak(rng, 0.7, 90, 1050), 1.9, 0.3)
    return mx.mono()


def rings() -> np.ndarray:
    """套圈：一个圈飞出去，在瓶口上转两转，倒了。"""
    rng = rng_for("act_rings")
    mx = Mix(2.4)
    mx.add(mat.whoosh(rng, 0.3, 700, 3000), 0.02, 0.35)
    t, gap = 0.4, 0.15
    for i in range(9):
        mx.add(mat.struck("plastic", 520, rng, 0.8, 0.06), t, 0.8 * 0.88 ** i), mx.add(mat.struck("china", 1300, rng, 0.5, 0.15), t, 0.35 * 0.85 ** i)
        t += gap
        gap *= 0.84
    return mx.mono()


def sand() -> np.ndarray:
    """堆沙子：挖一捧，拍实。"""
    rng = rng_for("act_sand")
    mx = Mix(2.6)
    for t in (0.02, 0.55):
        mx.add(mat.crackle(sec(0.4), rng, 6000, (600, 5000), 2.4) * swell(sec(0.4), 0.3), t, 0.8)
    for t in (1.15, 1.4, 1.65):
        mx.add(mat.struck("card", 110, rng, 0.9, 0.1), t, 0.9), mx.add(mat.crackle(sec(0.1), rng, 5000, (600, 5000), 2.0) * np.exp(-times(sec(0.1)) / 0.03), t, 0.5)
    return mx.mono()


# ============================================================ 干活 ====

def wrench() -> np.ndarray:
    """修车：扳手卡上，紧两下，飞轮嗒嗒嗒转起来。"""
    rng = rng_for("act_wrench")
    mx = Mix(3.0)
    for t in (0.03, 0.45):
        mx.add(mat.struck("metal", 760, rng, 0.6, 0.3), t, 0.5)
        for k in range(5):
            mx.add(mat.struck("tin", 1500, rng, 0.7, 0.04), t + 0.10 + k * 0.045, 0.45)
    t, gap = 1.15, 0.028
    while t < 2.8:
        mx.add(mat.struck("tin", 2100, rng, 0.7, 0.03), t, 0.5)
        t += gap
        gap *= 1.045
    return mx.mono()


def ignition() -> np.ndarray:
    """拧钥匙，打着火，挂挡走。"""
    rng = rng_for("act_ignition")
    mx = Mix(3.4)
    mx.add(mat.struck("tin", 900, rng, 0.7, 0.07), 0.02, 0.6)
    n = sec(0.7)
    crank = mat.motor(n, rng, 92, 18, 0.7, 0.2) * (0.65 + 0.35 * np.sin(TAU * 9 * times(n)))
    mx.add(fade(crank, 0.01, 0.04), 0.15, 0.28)
    n = sec(2.4)
    x = times(n)
    rpm = np.interp(x, [0, 0.25, 0.7, 1.4, 2.4], [700, 2100, 1000, 1300, 2300])
    mx.add(fade(hp(mat.engine(n, rng, rpm), 70), 0.03, 0.5), 0.85, 0.5)
    return mx.mono()


def heave() -> np.ndarray:
    """搬重东西：一口气憋住，撂下，「咚」。"""
    rng = rng_for("act_heave")
    mx = Mix(2.4)
    n = sec(0.3)
    mx.add((reson(white(n, rng), 700, 2) + 0.6 * reson(white(n, rng), 1500, 2)) * swell(n, 0.3), 0.02, 0.30)
    mx.add(mat.cloth(rng, 0.4, 0.8), 0.2, 0.6)
    for i, t in enumerate((0.55, 0.95)):
        mx.add(step("concrete", i), t, 0.7)
    mx.add(mat.struck("plank", 62, rng, 1.0, 0.35), 1.5, 1.2), mx.add(mat.struck("wood", 210, rng, 0.8), 1.51, 0.6)
    mx.add(mat.crackle(sec(0.3), rng, 500, (500, 4500)) * np.exp(-times(sec(0.3)) / 0.08), 1.51, 0.4)
    return mx.mono()


def hoe() -> np.ndarray:
    """锄地：一锄下去，土翻开。"""
    rng = rng_for("act_hoe")
    mx = Mix(2.6)
    for t in (0.05, 0.9, 1.75):
        mx.add(mat.struck("metal", 640, rng, 0.4, 0.12), t, 0.25), mx.add(mat.struck("card", 80, rng, 1.0, 0.15), t, 0.9)
        mx.add(mat.crackle(sec(0.35), rng, 2600, (400, 4000), 2.0) * np.exp(-times(sec(0.35)) / 0.12), t + 0.02, 0.8)
    return mx.mono()


def feed() -> np.ndarray:
    """撒一把米，鸡扑过来。"""
    rng = rng_for("act_feed")
    mx = Mix(3.2)
    for t in (0.02, 0.6):
        mx.add(mat.crackle(sec(0.35), rng, 900, (1800, 8000), 1.6) * swell(sec(0.35), 0.4), t, 0.7)
    mx.add(places.hens(), 0.8, 0.8)
    return fade(mx.mono()[: sec(3.2)], 0.001, 0.2)


def sweep() -> np.ndarray:
    """扫地，倒簸箕。"""
    rng = rng_for("act_sweep")
    mx = Mix(2.8)
    for t in (0.02, 0.6, 1.18):
        mx.add(mat.scrub(rng, 0.42, 900, 6500, 130), t, 0.8)
    mx.add(mat.struck("tin", 240, rng, 0.8, 0.3), 1.95, 0.6), mx.add(mat.struck("tin", 260, rng, 0.6, 0.3), 2.15, 0.4)
    return mx.mono()


def craft() -> np.ndarray:
    """剪子裁纸，折一道，糊上，按平。"""
    rng = rng_for("act_craft")
    mx = Mix(3.0)
    mx.add(mono(places.scissors(1))[: sec(1.3)], 0.0, 0.9), mx.add(mat.paper(rng, 0.35, 0.8), 1.4, 0.8)
    mx.add(mat.scrub(rng, 0.35, 700, 4500, 90), 1.95, 0.6), mx.add(mat.struck("card", 180, rng, 0.8), 2.45, 0.6)
    return fade(mx.mono(), 0.001, 0.1)


def shop() -> np.ndarray:
    """买卖：塑料袋哗啦撑开，装上，几个钢镚儿数过来。"""
    rng = rng_for("act_shop")
    mx = Mix(2.6)
    n = sec(1.1)
    x = np.linspace(0, 1, n)
    mx.add(mat.crackle(n, rng, 1300, (2000, 11000), 1.9) * (np.exp(-((x - 0.2) / 0.12) ** 2) + 0.7 * np.exp(-((x - 0.7) / 0.12) ** 2)), 0.02, 0.9)
    for t in (1.3, 1.42, 1.62):
        mx.add(mat.struck("glass", rng.uniform(2400, 3600), rng, 0.6, 0.3), t, 0.7), mx.add(mat.struck("wood", 420, rng, 0.6, 0.05), t, 0.4)
    return mx.mono()


def water_plants() -> np.ndarray:
    """喷壶浇花。"""
    rng = rng_for("act_water")
    n = sec(2.4)
    y = places._drops(n, rng, 1600, 1200, 8000, 2.4)
    mx = Mix(2.6)
    mx.add(mat.struck("tin", 330, rng, 0.6, 0.2), 0.02, 0.35), mx.add(norm(y) * swell(n, 0.4, 0.5), 0.1, 0.9)
    return mx.mono()


# ============================================================ 人、台上、别的 ====

def talk() -> np.ndarray:
    """站着说两句：一个问，一个答，末了乐了。"""
    rng = rng_for("act_talk")
    mx = Mix(3.2)
    mx.add(mat.talk(rng, 128, 5, 5.0, 1.0, 1.1), 0.02, 0.9), mx.add(mat.talk(rng, 215, 7, 5.4, 1.13, 1.1), 1.15, 0.8)
    mx.add(mat.laugh(rng, 170, 1.0, 4), 2.45, 0.5)
    return mx.mono()


def tea() -> np.ndarray:
    """盖碗：盖子撇一撇，嘬一口，盖上。"""
    rng = rng_for("act_tea")
    mx = Mix(2.6)
    for t in (0.02, 0.26):
        mx.add(mat.scrub(rng, 0.2, 2200, 8000, 200), t, 0.25), mx.add(mat.struck("china", 1500, rng, 0.5, 0.4), t, 0.5)
    mx.add(_sip(rng, 0.5), 0.75, 0.6), mx.add(mat.struck("china", 1180, rng, 0.7, 0.5), 1.65, 0.8), mx.add(mat.struck("china", 900, rng, 0.6, 0.3), 1.9, 0.5)
    return mx.mono()


def sit() -> np.ndarray:
    """坐下：衣服窸窣，长椅吱一声，舒一口气。"""
    rng = rng_for("act_sit")
    mx = Mix(2.2)
    mx.add(mat.cloth(rng, 0.5, 0.5), 0.02, 0.9), mx.add(mat.struck("plank", 130, rng, 0.7, 0.2), 0.42, 0.7), mx.add(_creak(rng, 0.3, 130, 560), 0.46, 0.25)
    n = sec(0.7)
    mx.add((reson(white(n, rng), 900, 1.5) + bp(white(n, rng), 1800, 5000) * 0.4) * swell(n, 0.25), 1.0, 0.16)
    return mx.mono()


def bus_seat() -> np.ndarray:
    """车上：扶手吊环一晃，座椅弹簧响，报站前「叮」一声。"""
    rng = rng_for("act_bus")
    mx = Mix(2.2)
    for t in (0.02, 0.3):
        mx.add(mat.struck("plastic", 480, rng, 0.8, 0.08), t, 0.5), mx.add(mat.struck("metal", 1300, rng, 0.4, 0.2), t, 0.2)
    mx.add(_creak(rng, 0.35, 160, 800), 0.55, 0.3), mx.add(mat.cloth(rng, 0.4, 0.6), 0.5, 0.6), mx.add(note(0, 11, 83, 76, 0.3, 0.9), 1.1, 0.5)
    return mx.mono()


def perform() -> np.ndarray:
    """上台来一段：醒木「啪」，竹板打个花点，底下叫好鼓掌（真录音）。"""
    from .amb import kuaiban
    rng = rng_for("act_perform2")
    mx = Mix(3.4)
    mx.add(mat.struck("plank", 230, rng, 1.0, 0.2), 0.02, 0.9), mx.add(mat.struck("wood", 620, rng, 1.0, 0.1), 0.02, 0.7)
    mx.add(norm(mono(np.asarray(kuaiban(0)))[: sec(1.3)]), 0.45, 0.6)
    y = note(0, 126, 60, 96, 1.3, 0.6)
    mx.add(norm(y) * np.interp(times(len(y)), [0, 0.3, 1.2, 1.9], [0, 1, 0.8, 0]), 1.6, 0.5)
    return fade(mx.mono(), 0.001, 0.2)


def mic() -> np.ndarray:
    """广播站：话筒「噗噗」试两下，喇叭轻轻啸一声，开始念。"""
    rng = rng_for("act_mic")
    mx = Mix(3.0)
    for t in (0.03, 0.28):
        n = sec(0.12)
        mx.add(lp(white(n, rng), 700) * np.exp(-times(n) / 0.02), t, 0.9)
    n = sec(0.45)
    mx.add(np.sin(TAU * 1180 * times(n)) * swell(n, 0.5), 0.55, 0.05)
    mx.add(bp(mat.talk(rng, 235, 8, 4.8, 1.15, 0.9, 0.5), 350, 4000), 1.05, 0.9)
    return mx.mono()


def piano() -> np.ndarray:
    """弹主题的头一句。"""
    mx = Mix(2.8)
    for i, (m, d) in enumerate(((78, 0.4), (81, 0.4), (83, 0.9))):
        mx.add(note(8, 0, m, 82, d, 0.6), 0.03 + i * 0.45, 0.8)
    for m in (50, 57, 62):
        mx.add(note(8, 0, m, 60, 1.6, 0.6), 0.03, 0.4)
    return mx.mono()


def huqin() -> np.ndarray:
    """胡琴拉主题的头一句。"""
    y = sung([(0.05, 0.42, 78, 0.8), (0.48, 0.42, 81, 0.8), (0.92, 1.1, 83, 0.9)], 2.4, "erhu")
    return norm(y)


def sing() -> np.ndarray:
    """跟着合唱队唱一句。"""
    mx = Mix(2.8)
    for i, (m, d) in enumerate(((66, 0.5), (69, 0.5), (71, 1.1))):
        for k in (0, -12):
            mx.add(note(0, 52, m + k, 90, d, 0.35), 0.03 + i * 0.52, 0.6)
    return mx.mono()


def claps() -> np.ndarray:
    """空地上跳舞：拍手、踏步。"""
    rng = rng_for("act_claps")
    mx = Mix(2.4)
    for b in range(4):
        t = 0.03 + b * 0.48
        mx.add(step("brick", b), t, 0.9)
        for k in range(3):
            mx.add(note(128, 8, 39, int(rng.integers(70, 100)), 0.05, 0.2), t + 0.24 + rng.uniform(0, 0.02), 0.5)
    return mx.mono()


def taiji() -> np.ndarray:
    """打太极：袖子带风，慢慢的。"""
    rng = rng_for("act_taiji")
    mx = Mix(3.0)
    for t in (0.02, 1.4):
        mx.add(mat.whoosh(rng, 1.1, 260, 1300, 0.6), t, 0.5), mx.add(mat.cloth(rng, 0.6, 0.5), t + 0.4, 0.4)
    return mx.mono()


def tv() -> np.ndarray:
    """拧开电视：咔哒，显像管「吱——嘭」，里头有人说话。"""
    rng = rng_for("act_tv")
    mx = Mix(3.0)
    mx.add(mat.struck("plastic", 380, rng, 1.0, 0.1), 0.02, 1.0)
    n = sec(0.5)
    mx.add(lp(white(n, rng), 500) * np.exp(-times(n) / 0.09), 0.10, 0.7), mx.add(bp(white(sec(0.7), rng), 1500, 8000) * swell(sec(0.7), 0.2), 0.15, 0.06)
    mx.add(bp(mat.talk(rng, 150, 9, 5.2, 1.0, 1.0, 0.4), 300, 4500), 0.85, 0.6)
    return mx.mono()


def radio() -> np.ndarray:
    """拧台：沙沙沙，一个台滑过去，停在有歌的那个上。"""
    rng = rng_for("act_radio")
    mx = Mix(3.2)
    mx.add(mat.struck("plastic", 520, rng, 0.9, 0.06), 0.02, 0.8)
    n = sec(1.3)
    x = np.linspace(0, 1, n)
    mx.add(bp(white(n, rng), 600, 5000) * (0.4 + 0.6 * np.abs(np.sin(5 * x))) * fade(np.ones(n), 0.03, 0.1), 0.1, 0.10)
    n = sec(0.5)
    mx.add(np.sin(TAU * np.cumsum(np.linspace(1700, 500, n)) / SR) * swell(n, 0.5), 0.55, 0.05)
    for i, m in enumerate((78, 81, 83, 81)):
        mx.add(bp(note(0, 21, m, 86, 0.32, 0.15), 400, 3500), 1.35 + i * 0.36, 0.5)
    return mx.mono()


def munch() -> np.ndarray:
    """大象卷起一把草，嚼。"""
    rng = rng_for("act_munch")
    mx = Mix(2.6)
    mx.add(mat.crackle(sec(0.5), rng, 1200, (900, 6000), 1.8) * swell(sec(0.5), 0.5), 0.02, 0.8)
    for t in (0.8, 1.25, 1.7):
        mx.add(mat.crackle(sec(0.28), rng, 1500, (500, 3800), 1.8) * swell(sec(0.28), 0.4), t, 0.7)
    return mx.mono()


def oh() -> np.ndarray:
    """看热闹：旁边一圈人「哦——」，笑了。"""
    rng = rng_for("act_oh")
    mx = Mix(2.6)
    for i in range(9):
        kid = i % 3 == 0
        f = rng.uniform(300, 390) if kid else rng.uniform(120, 240)
        mx.add(mat.voice([(0.02, rng.uniform(0.7, 1.0), f * 0.92, f * 1.12, "o", 1.0)], rng, 1.22 if kid else 1.05, 0.1, 0.4),
               0.02 + rng.uniform(0, 0.14), 0.35, float(rng.uniform(-0.7, 0.7)))
    for i in range(3):
        mx.add(mat.laugh(rng, float(rng.uniform(180, 380)), 1.12, 5), 1.25 + 0.12 * i, 0.4, -0.5 + 0.5 * i)
    return reverb(mx.buf, 0.4, 0.15, 4500, 151)[: sec(2.8)]


def cinema() -> np.ndarray:
    """放映机嗒嗒嗒转起来，片头的号角很远。"""
    rng = rng_for("act_cinema")
    mx = Mix(3.2)
    for i in range(72):
        mx.add(mat.struck("tin", 1300, rng, 0.7, 0.025), 0.05 + i / 24.0, 0.35 * min(1.0, i / 8))
    for i, m in enumerate((62, 66, 69, 74)):
        mx.add(lp(note(0, 61, m, 84, 1.6 - 0.25 * i, 0.4), 2600), 0.9 + 0.28 * i, 0.4)
    return fade(mx.mono(), 0.001, 0.3)


def knock() -> np.ndarray:
    """当当当，三下。"""
    rng = rng_for("act_knock2")
    mx = Mix(1.4)
    for t, g in ((0.02, 0.85), (0.22, 0.8), (0.42, 1.0)):
        mx.add(mat.struck("plank", 165, rng, 0.9, 0.2), t, g), mx.add(mat.struck("wood", 420, rng, 0.8, 0.07), t, g * 0.5)
    return mx.mono()


# 「敲三下」的每一下（docs/KNOCK.md）：一个文件只有一声，节奏是玩家自己敲的。
# 同一段暗号，小时候敲在床栏上，后来敲在门上、暖气管上、车铃上，再后来是电话响三声、手机震三下
def knock_crib() -> np.ndarray:
    """小铁床的床栏：小拳头碰一下，空心铁管短短地响。"""
    rng = rng_for("knock_crib")
    mx = Mix(1.0)
    mx.add(mat.struck("tin", 610, rng, 0.75, 0.5), 0.0, 0.55), mx.add(mat.struck("wood", 230, rng, 0.7, 0.09), 0.0, 0.7)
    return reverb(mx.buf, 0.9, 0.2, 3800, 31)


def knock_wood() -> np.ndarray:
    """指节敲木门。"""
    rng = rng_for("knock_wood")
    mx = Mix(0.6)
    mx.add(mat.struck("plank", 165, rng, 0.9, 0.2), 0.0, 0.9), mx.add(mat.struck("wood", 420, rng, 0.8, 0.07), 0.0, 0.5)
    return reverb(mx.buf, 0.5, 0.12, 3200, 33)


def knock_pipe() -> np.ndarray:
    """敲暖气管：一头敲，整栋楼的铁管子跟着嗡一声。"""
    rng = rng_for("knock_pipe")
    n = sec(1.8)
    ring = modal(n, (311, 846, 1610, 2590), (0.55, 0.34, 0.2, 0.11), (0.8, 0.6, 0.35, 0.2), rng, 0.003)
    mx = Mix(1.8)
    mx.add(ring, 0.0, 0.6), mx.add(mat.struck("stone", 520, rng, 0.8, 0.06), 0.0, 0.5)
    return reverb(mx.buf, 1.5, 0.24, 3600, 35)


def knock_bell() -> np.ndarray:
    """自行车铃拨一下：叮。"""
    rng = rng_for("knock_bell")
    n = sec(1.5)
    ding = modal(n, (2093, 2110, 4390, 6920), (0.5, 0.46, 0.22, 0.1), (0.7, 0.55, 0.3, 0.12), rng, 0.002)
    return reverb(lp(ding, 7500), 0.7, 0.12, 5200, 37)


def knock_ring() -> np.ndarray:
    """老电话机响半声：两个铃碗中间一根小锤来回打。"""
    rng = rng_for("knock_ring")
    mx = Mix(1.2)
    for i in range(11):
        f = 1180 if i % 2 else 1490
        mx.add(modal(sec(0.5), (f, f * 2.41, f * 3.9), (0.2, 0.1, 0.05), (0.7, 0.3, 0.12), rng, 0.001), i * 0.026, 0.4)
    return reverb(lp(mx.buf, 6500), 0.6, 0.14, 4200, 39)


def knock_buzz() -> np.ndarray:
    """手机扣在桌上震一下。"""
    rng = rng_for("knock_buzz")
    n = sec(0.17)
    y = mat.motor(n, rng, 158, 10, 0.8, 0.25) * np.clip(np.minimum(np.arange(n) / sec(0.018), (n - np.arange(n)) / sec(0.03)), 0, 1)
    return reverb(bp(y, 110, 2400) + 0.12 * bp(white(n, rng), 900, 3000) * np.abs(y), 0.3, 0.08, 2600, 41)


KNOCKS = {"knock_crib": knock_crib, "knock_wood": knock_wood, "knock_pipe": knock_pipe, "knock_bell": knock_bell,
          "knock_ring": knock_ring, "knock_buzz": knock_buzz}

ACTIONS = {
    "eat": eat, "feast": feast, "drink": drink, "eat_out": pancake, "cook": cook, "spoon": spoon,
    "study": study, "read": read, "newspaper": newspaper, "brush": brush, "chalk": chalk, "abacus": abacus, "typing": typing,
    "cassette": cassette, "stamp": stamp,
    "wash": wash, "bath": bath, "dish_wash": dish_wash, "swim": swim, "wade": wade, "fish": fish, "row": row,
    "play_alley": rope, "hop": hop, "ball": ball, "run": run, "stroll": stroll, "play_river": kite, "play_roof": pigeons,
    "chess": chess, "cards": cards, "gamepad": gamepad, "dance_pad": dance_pad, "claw": claw, "skate": skate, "carousel": carousel,
    "cabin": cabin, "rings": rings, "shoot": places.balloon, "sand": sand,
    "work": wrench, "ignition": ignition, "heave": heave, "hoe": hoe, "feed": feed, "sweep": sweep, "craft": craft, "shop": shop,
    "water": water_plants, "haircut": lambda: places.scissors(0), "photo": places.shutter,
    "chat": talk, "listen": tea, "sit": sit, "bus": bus_seat, "perform": perform, "mic": mic, "piano": piano, "huqin": huqin, "sing": sing,
    "claps": claps, "taiji": taiji, "tv": tv, "radio": radio, "munch": munch, "oh": oh, "cinema": cinema, "knock": knock,
    "camel": None, "slide": None, "raft": None, "groom": None, "iced": None, "catpet": None, "wipe": None, "penguin": None,      # 只有真录音（field.json）
}
STEPS = {"step_%s_%d" % (s, i): (lambda s=s, i=i: step(s, i)) for s in FLOOR for i in range(STEP_TAKES)}
